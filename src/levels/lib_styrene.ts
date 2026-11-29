// LIB_STYRENE · Chemical Library stage (not in the campaign): styrene by dehydrogenation of ethylbenzene, C8H10 <=> C8H8 + H2 (R22), gas phase over an
// iron-oxide catalyst. Endothermic (about +124 kJ/mol) and one mole of gas becomes two, so the equilibrium wants heat and a low partial pressure. The
// catalyst may not run above 640 C (a GAME limit standing in for thermal cracking to benzene and toluene, which this model does not carry) and the
// reactor may not run below 0.4 bar(a) (GAME limit for a vacuum train). So the lever left is steam: an inert diluent that lowers the partial
// pressure of the hydrocarbons. The equilibrium reactor is an ideal catalyst (an upper bound: plants get less per pass).
// Goal: 75 % of the 100 kmol/h of ethylbenzene converted. Numbers: docs/research/library_oracles.py.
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
import { baseSetup, fromKmolH, inStream, flowOf, piped, predictionOf, putFeed, ran, relErr, sealSetup, shown, spentOf, toKmolH, unitsOfType } from './util';

type S = Readonly<EqState>;
export const LIB_ST_ID = 'LIB_STYRENE';
export const ST_SPECIES = ['C8H10', 'C8H8', 'H2', 'H2O'];
export const ST_EB_KMOL_H = 100;
export const ST_T = 620 + 273.15;
export const ST_P = 1e5;
export const ST_X_MIN = 75;
/** GAME limits (see the header): catalyst ceiling and vacuum floor. */
export const ST_T_MAX_C = 640;
export const ST_P_MIN_BAR = 0.4;
/** Star: at most 12 mol of steam per mol of ethylbenzene (the steam is raised and superheated for nothing beyond that). */
export const ST_STEAM_STAR = 12;
export const ST_CALL_TOL = 0.02;
/** Steam the level starts with (1 per EB) and the reference design (10 per EB), kmol/h. */
export const ST_NAIVE_STEAM = 100, ST_REF_STEAM = 1000;
/** Bench prices (GAME numbers, UNVERIFIED) and the budget. */
export const ST_UNITS: LevelSpec['units'] = { feed: { max: 2, price: 4000 }, mixer: { max: 1, price: 3000 }, eq_reactor: { max: 1, price: 90000 }, product: { max: 1, price: 5000 } };
export const ST_BUDGET = 115000;
const PRESETS = { eq_reactor: { reactions: 'R22', mode: 'isothermal', T: ST_T } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);
const C = (K: number): number => K - 273.15;

/** Call-it truth (engine): equilibrium conversion of pure ethylbenzene at 620 C and 1 bar, %. */
export function pureEbX(): number {
  const n = ST_SPECIES.map((id) => (id === 'C8H10' ? fromKmolH(ST_EB_KMOL_H) : 0));
  const r = equilibriumStage({ n, T: ST_T, P: ST_P }, { species: ST_SPECIES, reactions: ['R22'], mode: 'isothermal', T: ST_T, detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function stMeasures(s: S): Measures {
  const fed = (sp: string): number => { const i = s.species.indexOf(sp); let a = 0; for (const u of unitsOfType(s, 'feed')) { const fd = s.feeds[u.id]; if (fd) a += fd.flow * (fd.x[i] ?? 0); } return toKmolH(a); };
  const eb = fed('C8H10'), steam = fed('H2O');
  const rx = unitsOfType(s, 'eq_reactor');
  const v: Record<string, number> = { eb_fed: eb, steam_fed: steam, s_ratio: eb > 0 ? steam / eb : 0, eb_out: 0, x_pct: 0, st_kmol_h: 0, t_rx_c: 0, p_bar: 0, duty_mw: 0, hot: 0, vac: 0 };
  const tank = unitsOfType(s, 'product')[0];
  if (s.solved === null || !s.solved.ok || tank === undefined || rx.length === 0) return { ok: false, v };
  const st = inStream(s, tank.id);
  if (st === undefined) return { ok: false, v };
  v.eb_out = toKmolH(flowOf(s, st, 'C8H10'));
  v.st_kmol_h = toKmolH(flowOf(s, st, 'C8H8'));
  v.x_pct = eb > 0 ? (1 - v.eb_out! / eb) * 100 : 0;
  v.p_bar = st.P / 1e5;
  let T = 0, Q = 0;
  for (const u of rx) { const info = s.solved.units[u.id]?.info ?? {}; T = Math.max(T, info.T_out ?? 0); Q += info.Q ?? 0; }
  v.t_rx_c = C(T); v.duty_mw = Q / 1e6;
  v.hot = v.t_rx_c! > ST_T_MAX_C + 1e-9 ? 1 : 0;
  v.vac = v.p_bar! < ST_P_MIN_BAR - 1e-9 ? 1 : 0;
  return { ok: true, v };
}

/** The player's build on the pre-placed feeds (F-101 ethylbenzene, F-102 steam); ids follow the placement order. */
export function stBuild(steamKmolH: number): Action[] {
  return [
    { name: 'setFeed', args: ['F-102', { flow: fromKmolH(steamKmolH) }] },
    { name: 'placeUnit', args: ['mixer', 4, 2, 0] }, { name: 'placeUnit', args: ['eq_reactor', 8, 0, 0] }, { name: 'placeUnit', args: ['product', 14, 0, 0] },
    { name: 'connect', args: ['F-101', 'out', 'M-103', 'in1'] }, { name: 'connect', args: ['F-102', 'out', 'M-103', 'in2'] },
    { name: 'connect', args: ['M-103', 'out', 'R-104', 'in'] }, { name: 'connect', args: ['R-104', 'out', 'T-105', 'in'] },
    { name: 'commission' },
  ];
}

const has = (s: S, type: string): boolean => unitsOfType(s, type).length >= 1;
const COACH: CoachStep[] = [
  { id: 'place_mixer', role: 'mentor', focus: 'mixer', done: (s) => has(s, 'mixer') },
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 4) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_conv', role: 'mentor', focus: 'eq_reactor', done: (s) => ['read_conv', 'steam'].includes(s.ui.coachStep ?? '') },
  { id: 'steam', role: 'mentor', focus: 'feed', done: (s) => s.ui.coachStep === 'steam' },
];

export const LIB_STYRENE: LevelSpec = {
  id: LIB_ST_ID, firstRun: true, chapter: -1, index: 102, setter: 'mentor', budgetUSD: ST_BUDGET, units: ST_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, ST_SPECIES, ST_UNITS, PRESETS);
    putFeed(s, 0, 0, { C8H10: 1 }, ST_EB_KMOL_H, ST_T, ST_P);
    putFeed(s, 0, 4, { H2O: 1 }, ST_NAIVE_STEAM, ST_T, ST_P);
    sealSetup(s);
  },
  measures: stMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.st_kmol_h! * 104.152 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= ST_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: ST_X_MIN },
      { key: 'hot', met: m.ok && m.v.hot === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), target: ST_T_MAX_C },
      { key: 'vac', met: m.ok && m.v.vac === 0, ...(m.ok ? { value: m.v.p_bar } : {}), target: ST_P_MIN_BAR },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, ST_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= ST_BUDGET, value: sp, target: ST_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.s_ratio! <= ST_STEAM_STAR + 1e-9, predictionOf(s, 'x_pure') !== null && relErr(predictionOf(s, 'x_pure')!.value, pureEbX()) <= ST_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R22'), ST_T, 'rigorous')), s.region) }),
  callIt: { key: 'x_pure', unit: '%', tol: ST_CALL_TOL, truth: () => pureEbX() },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: ST_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 't_rx_c', unit: '°C', value: m.v.t_rx_c!, limit: ST_T_MAX_C }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_STYRENE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 60 ? 'critical' : 'high' },
      { key: 'hot', legend: t('lv.LIB_STYRENE.ann.hot'), state: !m.ok ? 'off' : m.v.hot ? 'critical' : 'normal' },
      { key: 'vac', legend: t('lv.LIB_STYRENE.ann.vac'), state: !m.ok ? 'off' : m.v.vac ? 'high' : 'normal' },
      { key: 'steam', legend: t('lv.LIB_STYRENE.ann.steam'), state: m.v.s_ratio! > ST_STEAM_STAR + 1e-9 ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_STYRENE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_STYRENE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.hot) return { key: 'hot', cause: t('lv.LIB_STYRENE.cause.hot', { T: f(s, m.v.t_rx_c!), max: ST_T_MAX_C }) };
    if (m.v.vac) return { key: 'vac', cause: t('lv.LIB_STYRENE.cause.vac', { P: f(s, m.v.p_bar!), min: ST_P_MIN_BAR }) };
    if (m.v.t_rx_c! < 600 - 1e-9) return { key: 'cold', cause: t('lv.LIB_STYRENE.cause.cold', { conv: f(s, m.v.x_pct!), T: f(s, m.v.t_rx_c!), want: ST_X_MIN }) };
    return { key: 'dilute', cause: t('lv.LIB_STYRENE.cause.dilute', { conv: f(s, m.v.x_pct!), ratio: f(s, m.v.s_ratio!), want: ST_X_MIN, T: f(s, m.v.t_rx_c!) }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.eb_fed! > 0)) return null;
    const a = shown(m.v.eb_fed!), b = shown(m.v.eb_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the ethylbenzene converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), ratio: f(s, m.v.s_ratio!), T: f(s, m.v.t_rx_c!), P: f(s, m.v.p_bar!), duty: f(s, m.v.duty_mw!), styrene: f(s, m.v.st_kmol_h!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 's_ratio', unit: 'mol/mol', value: m.v.s_ratio! },
    { key: 'duty_mw', unit: 'MW', value: m.v.duty_mw! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [pureEbX()] }, ...stBuild(ST_REF_STEAM)]),
  /** Leaves the steam at the 1 per EB the stage starts with: the reactor stops near 59 %. */
  naive: scripted(stBuild(ST_NAIVE_STEAM)),
};
