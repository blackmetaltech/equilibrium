// LIB_PROPYLENE · Chemical Library stage (not in the campaign): propylene by dehydrogenating propane over a platinum or chromia catalyst,
// C3H8 <=> C3H6 + H2 (R26), gas phase at 2 bar. It takes in about 130 kJ/mol. The beds are adiabatic: as the gas reacts it cools, and the equilibrium
// stops after about 16 % in the first bed. A heater brings the gas back to 650 C before the next bed (the most a heater may give: above it the
// propane cracks, a GAME limit standing in for the side reactions this model does not carry); the reactors may not run below 2 bar (GAME). The
// lever: reheat and add beds. Goal: 33 % of the 100 kmol/h of propane converted. Numbers: docs/research/library_oracles.py 3d.
import type { Action } from '@core/kit';
import { dmath } from '@core/numerics';
import { fmtNumber } from '../engine/solved';
import { t } from '../i18n';
import { equilibriumStage } from '../sim/units/rx_equil';
import { lnKOfReaction } from '../sim/chem/reactions';
import { reactionOf } from '../data/reactions';
import type { EqState } from '../state';
import { scripted } from './bench';
import type { Annunciator, CoachStep, LevelSpec, Measures } from './spec';
import { baseSetup, fromKmolH, piped, predictionOf, putFeed, ran, relErr, sealSetup, shown, spentOf, unitsOfType } from './util';
import { fedKmolH, fromC, kmolH, reactorReads, tankStream, toC } from './lib_common';

type S = Readonly<EqState>;
export const LIB_PR_ID = 'LIB_PROPYLENE';
export const PR_SPECIES = ['C3H8', 'C3H6', 'H2'];
export const PR_C3_KMOL_H = 100;
export const PR_P_BAR = 2, PR_TFEED_C = 25;
/** GAME limits: heater outlet ceiling, reactor pressure floor. */
export const PR_T_MAX_C = 650, PR_P_MIN_BAR = 2;
export const PR_X_MIN = 33;
/** Star: no more than three beds. */
export const PR_BEDS_STAR = 3;
export const PR_CALL_TOL = 0.02;
export const PR_UNITS: LevelSpec['units'] = { feed: { max: 1, price: 4000 }, heater: { max: 4, price: 15000 }, eq_reactor: { max: 4, price: 40000 }, product: { max: 1, price: 5000 } };
export const PR_BUDGET = 175000;
const PRESETS = { eq_reactor: { reactions: 'R26', mode: 'adiabatic' }, heater: { T: fromC(PR_T_MAX_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Call-it truth (engine): equilibrium conversion (%) of pure propane held at 650 C and 2 bar. */
export function prIsoX(): number {
  const n = PR_SPECIES.map((id) => (id === 'C3H8' ? fromKmolH(PR_C3_KMOL_H) : 0));
  const r = equilibriumStage({ n, T: fromC(PR_T_MAX_C), P: PR_P_BAR * 1e5 }, { species: PR_SPECIES, reactions: ['R26'], mode: 'isothermal', T: fromC(PR_T_MAX_C), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function prMeasures(s: S): Measures {
  const c3 = fedKmolH(s, 'C3H8');
  const beds = unitsOfType(s, 'eq_reactor').length;
  const v: Record<string, number> = { c3_fed: c3, c3_out: 0, x_pct: 0, pr_kmol_h: 0, beds, t_heat_c: 0, t_bed_out_c: 0, p_bar: 0, hot: 0, lowp: 0, heat_mw: 0 };
  const st = tankStream(s);
  if (st === undefined || beds === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.c3_out = kmolH(s, st, 'C3H8');
  v.pr_kmol_h = kmolH(s, st, 'C3H6') - fedKmolH(s, 'C3H6');
  v.x_pct = c3 > 0 ? (1 - v.c3_out! / c3) * 100 : 0;
  // hottest gas any bed sees: the heater outlets and the bed inlets (a hot feed straight into a bed counts too)
  let tHeat = rx.tInHot, Q = 0;
  for (const u of unitsOfType(s, 'heater')) { if (typeof u.params.T === 'number') tHeat = Math.max(tHeat, toC(u.params.T)); Q += (s.solved!.units[u.id]?.duty ?? 0) / 1e6; }
  v.t_heat_c = Number.isFinite(tHeat) ? tHeat : 0;
  v.t_bed_out_c = rx.n > 0 ? rx.tCold : 0;
  v.p_bar = rx.n > 0 ? rx.pLow : 0;
  v.hot = v.t_heat_c! > PR_T_MAX_C + 1e-9 ? 1 : 0;
  v.lowp = v.p_bar! < PR_P_MIN_BAR - 1e-9 ? 1 : 0;
  v.heat_mw = Q;
  return { ok: true, v };
}

/** Where each bed's heater and reactor stand (tiles, top-left), and the tank. Bug 165: the beds are 10 m tall and hide what is behind them from the table's
 *  camera, so a bed stands clear of the band behind the one in front of it: every port of the three-bed plant shows at the default camera (lib_ports_flow).
 *  The fourth bed is only for the limit tests (it sits in the open corner). */
export const PR_LAYOUT: ReadonlyArray<{ h: [number, number]; r: [number, number] }> = [
  { h: [2, 4], r: [1, 9] }, { h: [7, 12], r: [9, 6] }, { h: [14, 11], r: [17, 4] }, { h: [4, 1], r: [7, 0] },
];
export const PR_TANK_AT: [number, number] = [20, 12];

/** The player's build on the pre-placed propane feed F-101: `beds` x (heater at `tC`, adiabatic bed), then the tank. Every unit is placed before any
 *  pipe (pipes take ids from the same counter): heaters and beds H-102, R-103, H-104, R-105, ..., then the tank. */
export function prBuild(beds: number, tC = PR_T_MAX_C): Action[] {
  const place: Action[] = [], pipe: Action[] = [], set: Action[] = [];
  let n = 102, prev = 'F-101';
  for (let i = 0; i < beds; i++) {
    const H = `H-${n++}`, R = `R-${n++}`;
    const at = PR_LAYOUT[i]!;
    place.push({ name: 'placeUnit', args: ['heater', at.h[0], at.h[1], 0] }, { name: 'placeUnit', args: ['eq_reactor', at.r[0], at.r[1], 0] });
    pipe.push({ name: 'connect', args: [prev, 'out', H, 'in'] }, { name: 'connect', args: [H, 'out', R, 'in'] });
    if (tC !== PR_T_MAX_C) set.push({ name: 'setParam', args: [H, 'T', fromC(tC)] });
    prev = R;
  }
  const T = `T-${n++}`;
  place.push({ name: 'placeUnit', args: ['product', PR_TANK_AT[0], PR_TANK_AT[1], 0] });
  pipe.push({ name: 'connect', args: [prev, 'out', T, 'in'] });
  return [...place, ...pipe, ...set, { name: 'commission' }];
}

const has = (s: S, type: string, k = 1): boolean => unitsOfType(s, type).length >= k;
const COACH: CoachStep[] = [
  { id: 'place_heater', role: 'mentor', focus: 'heater', done: (s) => has(s, 'heater') },
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 3) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_bed', role: 'mentor', focus: 'eq_reactor', done: (s) => ['read_bed', 'reheat'].includes(s.ui.coachStep ?? '') || has(s, 'eq_reactor', 2) },
  { id: 'reheat', role: 'mentor', focus: 'heater', done: (s) => has(s, 'eq_reactor', 2) },
];

export const LIB_PROPYLENE: LevelSpec = {
  id: LIB_PR_ID, firstRun: true, chapter: -1, index: 106, setter: 'mentor', budgetUSD: PR_BUDGET, units: PR_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, PR_SPECIES, PR_UNITS, PRESETS);
    putFeed(s, 0, 0, { C3H8: 1 }, PR_C3_KMOL_H, fromC(PR_TFEED_C), PR_P_BAR * 1e5);
    sealSetup(s);
  },
  measures: prMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.pr_kmol_h! * 42.081 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= PR_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: PR_X_MIN },
      { key: 'hot', met: m.ok && m.v.hot === 0, ...(m.ok ? { value: m.v.t_heat_c } : {}), target: PR_T_MAX_C },
      { key: 'lowp', met: m.ok && m.v.lowp === 0, ...(m.ok ? { value: m.v.p_bar } : {}), target: PR_P_MIN_BAR },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, PR_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= PR_BUDGET, value: sp, target: PR_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.beds! <= PR_BEDS_STAR, predictionOf(s, 'x_iso') !== null && relErr(predictionOf(s, 'x_iso')!.value, prIsoX()) <= PR_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R26'), fromC(PR_T_MAX_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_iso', unit: '%', tol: PR_CALL_TOL, truth: () => prIsoX() },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: PR_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 't_bed_out_c', unit: '°C', value: m.v.t_bed_out_c!, limit: PR_T_MAX_C }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_PROPYLENE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 20 ? 'critical' : 'high' },
      { key: 'hot', legend: t('lv.LIB_PROPYLENE.ann.hot'), state: !m.ok ? 'off' : m.v.hot ? 'critical' : 'normal' },
      { key: 'lowp', legend: t('lv.LIB_PROPYLENE.ann.lowp'), state: !m.ok ? 'off' : m.v.lowp ? 'high' : 'normal' },
      { key: 'beds', legend: t('lv.LIB_PROPYLENE.ann.beds'), state: m.v.beds! > PR_BEDS_STAR ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_PROPYLENE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_PROPYLENE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.hot) return { key: 'hot', cause: t('lv.LIB_PROPYLENE.cause.hot', { T: f(s, m.v.t_heat_c!), max: PR_T_MAX_C }) };
    if (m.v.lowp) return { key: 'lowp', cause: t('lv.LIB_PROPYLENE.cause.lowp', { P: f(s, m.v.p_bar!), min: PR_P_MIN_BAR }) };
    if (m.v.beds === 1) return { key: 'one_bed', cause: t('lv.LIB_PROPYLENE.cause.one_bed', { conv: f(s, m.v.x_pct!), out: f(s, m.v.t_bed_out_c!), want: PR_X_MIN }) };
    return { key: 'short', cause: t('lv.LIB_PROPYLENE.cause.short', { conv: f(s, m.v.x_pct!), beds: m.v.beds!, T: f(s, m.v.t_heat_c!), want: PR_X_MIN }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.c3_fed! > 0)) return null;
    const a = shown(m.v.c3_fed!), b = shown(m.v.c3_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the propane converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), beds: m.v.beds!, out: f(s, m.v.t_bed_out_c!), heat: f(s, m.v.heat_mw!), propylene: f(s, m.v.pr_kmol_h!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 'beds', unit: '', value: m.v.beds! },
    { key: 'heat_mw', unit: 'MW', value: m.v.heat_mw! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [prIsoX()] }, ...prBuild(3)]),
  /** One heater and one bed: the bed cools itself and stops near 16 %. */
  naive: scripted(prBuild(1)),
};
