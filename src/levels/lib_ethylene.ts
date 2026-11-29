// LIB_ETHYLENE · Chemical Library stage (not in the campaign): ethylene from ethane, C2H6 <=> C2H4 + H2 (R27), in a furnace coil at 2 bar with
// 0.5 mol of steam per mol of ethane (0.3 kg/kg). It takes in about 143 kJ/mol and makes two moles from one: it needs a hot coil. A plant cracking
// coil has no catalyst and stops short of this equilibrium (the gas spends a fraction of a second in it); the equilibrium reactor is the upper
// bound. GAME limits stand in for the coil and the plant behind it: at most 875 C, at least 1.5 bar, at most 1 mol steam per mol. The lever is
// the coil temperature. Goal: 65 % of the 100 kmol/h of ethane converted. Numbers: docs/research/library_oracles.py 3e.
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
import { fedKmolH, fromC, kmolH, oneReactorBuild, reactorReads, tankStream } from './lib_common';

type S = Readonly<EqState>;
export const LIB_ET_ID = 'LIB_ETHYLENE';
export const ET_SPECIES = ['C2H6', 'C2H4', 'H2', 'H2O'];
export const ET_C2_KMOL_H = 100, ET_STEAM_KMOL_H = 50;
export const ET_P_BAR = 2;
/** Start (preset) and reference coil temperatures, deg C. */
export const ET_T0_C = 700, ET_TREF_C = 825;
export const ET_X_MIN = 65;
/** GAME limits: coil metal, the quench and compressor behind it, the steam the plant raises. */
export const ET_T_MAX_C = 875, ET_P_MIN_BAR = 1.5, ET_STEAM_MAX = 1;
/** Star: coil no hotter than 850 C (coil life). */
export const ET_T_STAR_C = 850;
export const ET_CALL_TOL = 0.02;
export const ET_UNITS: LevelSpec['units'] = { feed: { max: 2, price: 4000 }, mixer: { max: 1, price: 3000 }, eq_reactor: { max: 1, price: 90000 }, product: { max: 1, price: 5000 } };
export const ET_BUDGET = 110000;
const PRESETS = { eq_reactor: { reactions: 'R27', mode: 'isothermal', T: fromC(ET_T0_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Equilibrium ethane conversion (%) of the stage feed at T (deg C) and 2 bar (engine). */
export function etX(tC: number): number {
  const n = ET_SPECIES.map((id) => fromKmolH(id === 'C2H6' ? ET_C2_KMOL_H : id === 'H2O' ? ET_STEAM_KMOL_H : 0));
  const r = equilibriumStage({ n, T: fromC(tC), P: ET_P_BAR * 1e5 }, { species: ET_SPECIES, reactions: ['R27'], mode: 'isothermal', T: fromC(tC), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function etMeasures(s: S): Measures {
  const c2 = fedKmolH(s, 'C2H6'), steam = fedKmolH(s, 'H2O');
  const v: Record<string, number> = { c2_fed: c2, steam_fed: steam, s_ratio: c2 > 0 ? steam / c2 : 0, c2_out: 0, x_pct: 0, et_kmol_h: 0, t_rx_c: 0, p_bar: 0, duty_mw: 0, hot: 0, lowp: 0, wet: 0 };
  v.wet = v.s_ratio! > ET_STEAM_MAX + 1e-9 ? 1 : 0;
  const st = tankStream(s);
  if (st === undefined || unitsOfType(s, 'eq_reactor').length === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.c2_out = kmolH(s, st, 'C2H6');
  v.et_kmol_h = kmolH(s, st, 'C2H4') - fedKmolH(s, 'C2H4');
  v.x_pct = c2 > 0 ? (1 - v.c2_out! / c2) * 100 : 0;
  v.t_rx_c = rx.n > 0 ? rx.tHot : 0; v.p_bar = rx.n > 0 ? rx.pLow : 0; v.duty_mw = rx.dutyMW;
  v.hot = v.t_rx_c! > ET_T_MAX_C + 1e-9 ? 1 : 0;
  v.lowp = v.p_bar! < ET_P_MIN_BAR - 1e-9 ? 1 : 0;
  return { ok: true, v };
}

/** The player's build on the pre-placed feeds (F-101 ethane, F-102 steam): mixer M-103, coil R-104 at `tC`, tank T-105. */
export function etBuild(tC: number): Action[] {
  return oneReactorBuild(['F-101', 'F-102'], 103, [], tC === ET_T0_C ? [] : [{ name: 'setParam', args: ['R-104', 'T', fromC(tC)] }]);
}

const has = (s: S, type: string): boolean => unitsOfType(s, type).length >= 1;
const COACH: CoachStep[] = [
  { id: 'place_mixer', role: 'mentor', focus: 'mixer', done: (s) => has(s, 'mixer') },
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 4) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_conv', role: 'mentor', focus: 'eq_reactor', done: (s) => ['read_conv', 'heat'].includes(s.ui.coachStep ?? '') },
  { id: 'heat', role: 'mentor', focus: 'eq_reactor', done: (s) => s.ui.coachStep === 'heat' },
];

export const LIB_ETHYLENE: LevelSpec = {
  id: LIB_ET_ID, firstRun: true, chapter: -1, index: 107, setter: 'mentor', budgetUSD: ET_BUDGET, units: ET_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, ET_SPECIES, ET_UNITS, PRESETS);
    putFeed(s, 0, 0, { C2H6: 1 }, ET_C2_KMOL_H, fromC(ET_T0_C), ET_P_BAR * 1e5);
    putFeed(s, 0, 4, { H2O: 1 }, ET_STEAM_KMOL_H, fromC(ET_T0_C), ET_P_BAR * 1e5);
    sealSetup(s);
  },
  measures: etMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.et_kmol_h! * 28.053 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= ET_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: ET_X_MIN },
      { key: 'hot', met: m.ok && m.v.hot === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), target: ET_T_MAX_C },
      { key: 'lowp', met: m.ok && m.v.lowp === 0, ...(m.ok ? { value: m.v.p_bar } : {}), target: ET_P_MIN_BAR },
      { key: 'wet', met: m.ok && m.v.wet === 0, ...(m.ok ? { value: m.v.s_ratio } : {}), target: ET_STEAM_MAX },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, ET_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= ET_BUDGET, value: sp, target: ET_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.t_rx_c! <= ET_T_STAR_C + 1e-9, predictionOf(s, 'x_start') !== null && relErr(predictionOf(s, 'x_start')!.value, etX(ET_T0_C)) <= ET_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R27'), fromC(ET_T0_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_start', unit: '%', tol: ET_CALL_TOL, truth: () => etX(ET_T0_C) },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: ET_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 't_rx_c', unit: '°C', value: m.v.t_rx_c!, limit: ET_T_MAX_C }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_ETHYLENE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 50 ? 'critical' : 'high' },
      { key: 'hot', legend: t('lv.LIB_ETHYLENE.ann.hot'), state: !m.ok ? 'off' : m.v.hot ? 'critical' : 'normal' },
      { key: 'lowp', legend: t('lv.LIB_ETHYLENE.ann.lowp'), state: !m.ok ? 'off' : m.v.lowp ? 'high' : 'normal' },
      { key: 'wet', legend: t('lv.LIB_ETHYLENE.ann.wet'), state: m.v.wet ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_ETHYLENE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_ETHYLENE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.hot) return { key: 'hot', cause: t('lv.LIB_ETHYLENE.cause.hot', { T: f(s, m.v.t_rx_c!), max: ET_T_MAX_C }) };
    if (m.v.lowp) return { key: 'lowp', cause: t('lv.LIB_ETHYLENE.cause.lowp', { P: f(s, m.v.p_bar!), min: ET_P_MIN_BAR }) };
    if (m.v.wet) return { key: 'wet', cause: t('lv.LIB_ETHYLENE.cause.wet', { ratio: f(s, m.v.s_ratio!), max: ET_STEAM_MAX }) };
    return { key: 'cold', cause: t('lv.LIB_ETHYLENE.cause.cold', { conv: f(s, m.v.x_pct!), T: f(s, m.v.t_rx_c!), want: ET_X_MIN }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.c2_fed! > 0)) return null;
    const a = shown(m.v.c2_fed!), b = shown(m.v.c2_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the ethane converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), T: f(s, m.v.t_rx_c!), duty: f(s, m.v.duty_mw!), ethylene: f(s, m.v.et_kmol_h!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 't_rx_c', unit: '°C', value: m.v.t_rx_c! },
    { key: 'duty_mw', unit: 'MW', value: m.v.duty_mw! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [etX(ET_T0_C)] }, ...etBuild(ET_TREF_C)]),
  /** Leaves the coil at the 700 C it starts at: 37 %. */
  naive: scripted(etBuild(ET_T0_C)),
};
