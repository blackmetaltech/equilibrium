// LIB_ETHYL_ACETATE · Chemical Library stage (not in the campaign): ethyl acetate from acetic acid and ethanol over an acid catalyst, liquid phase.
// CH3COOH + C2H5OH <=> CH3COOC2H5 + H2O stops at Kx = 4 (mole fractions; R21, the measured constant with dH about 0): an equimolar feed reaches
// exactly 2/3 of the acid. The lesson: the equilibrium is moved with an excess of the cheap reagent (ethanol), not with heat. Goal: 85 kmol/h of
// ester and 85 % of the 100 kmol/h of acid converted, in a reactor held in the 40-90 C range of the Kx data. Numbers: docs/research/library_oracles.py.
import type { Action } from '@core/kit';
import { fmtNumber } from '../engine/solved';
import { t } from '../i18n';
import { scripted } from './bench';
import type { Annunciator, CoachStep, LevelSpec, Measures } from './spec';
import { baseSetup, fromKmolH, inStream, flowOf, piped, predictionOf, putFeed, ran, relErr, sealSetup, shown, spentOf, toKmolH, unitsOfType } from './util';
import type { EqState } from '../state';
import { reactionOf } from '../data/reactions';

type S = Readonly<EqState>;

export const LIB_EA_ID = 'LIB_ETHYL_ACETATE';
export const EA_SPECIES = ['CH3COOH(l)', 'C2H5OH(l)', 'CH3COOC2H5(l)', 'H2O(l)'];
export const EA_ACID_KMOL_H = 100;
export const EA_T = 60 + 273.15;
export const EA_P = 1.5e5;
/** Goals: ester made and acid converted (85 % is reached from 2.05 ethanol per acid with Kx 4; 2.3 gives 86.8 %, and still 86.1 % with the low literature Kx 3.7). */
export const EA_ESTER_MIN = 85;
export const EA_X_MIN = 85;
/** The range of the measured Kx (R21.Kx Tlo-Thi), deg C: the reactor must sit inside it. */
export const EA_T_LO_C = 40, EA_T_HI_C = 90;
/** Star: no more ethanol than 2.5 mol per mol of acid (every extra mole has to be distilled off and sent back). */
export const EA_RATIO_STAR = 2.5;
/** Call it: acid converted at equilibrium for an equimolar feed, % (Berthelot's 2/3). */
export const EA_CALL_TRUTH = 200 / 3;
export const EA_CALL_TOL = 0.02;
/** Reference (solver) and naive ethanol feeds, kmol/h. */
export const EA_REF_ETOH = 230, EA_NAIVE_ETOH = 100;
/** Bench prices (GAME numbers, UNVERIFIED) and the budget. */
export const EA_UNITS: LevelSpec['units'] = { feed: { max: 2, price: 4000 }, mixer: { max: 1, price: 3000 }, eq_reactor: { max: 2, price: 45000 }, product: { max: 1, price: 5000 } };
export const EA_BUDGET = 70000;
const PRESETS = { eq_reactor: { reactions: 'R21', mode: 'isothermal', T: EA_T } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);
/** The catalogue's measured Kx of R21 and the ethanol per acid that reaches a conversion X (closed form of X^2 / ((1 - X)(r - X)) = Kx). */
export const EA_KX = reactionOf('R21').Kx!.K;
export const ratioFor = (X: number): number => X + (X * X) / (EA_KX * (1 - X));
const C = (K: number): number => K - 273.15;

export function eaMeasures(s: S): Measures {
  const fed = (sp: string): number => { const i = s.species.indexOf(sp); let a = 0; for (const u of unitsOfType(s, 'feed')) { const fd = s.feeds[u.id]; if (fd) a += fd.flow * (fd.x[i] ?? 0); } return toKmolH(a); };
  const acid = fed('CH3COOH(l)'), etoh = fed('C2H5OH(l)');
  const rx = unitsOfType(s, 'eq_reactor');
  const v: Record<string, number> = { acid_fed: acid, etoh_fed: etoh, ratio: acid > 0 ? etoh / acid : 0, ester_kmol_h: 0, acid_out: 0, x_pct: 0, t_rx_c: 0, t_bad: 0, reactors: rx.length };
  const tank = unitsOfType(s, 'product')[0];
  if (s.solved === null || !s.solved.ok || tank === undefined || rx.length === 0) return { ok: false, v };
  const st = inStream(s, tank.id);
  if (st === undefined) return { ok: false, v };
  v.ester_kmol_h = toKmolH(flowOf(s, st, 'CH3COOC2H5(l)')) - fed('CH3COOC2H5(l)');   // ester MADE: an ester bought into a feed does not count
  v.acid_out = toKmolH(flowOf(s, st, 'CH3COOH(l)'));
  v.x_pct = acid > 0 ? (1 - v.acid_out! / acid) * 100 : 0;
  let tHot = -1e9, tCold = 1e9;
  for (const u of rx) { const T = s.solved.units[u.id]?.info?.T_out; if (T !== undefined) { tHot = Math.max(tHot, C(T)); tCold = Math.min(tCold, C(T)); } }
  v.t_rx_c = tHot > -1e8 ? (tHot > EA_T_HI_C ? tHot : tCold) : 0;
  v.t_bad = tHot > EA_T_HI_C + 1e-9 || tCold < EA_T_LO_C - 1e-9 ? 1 : 0;
  return { ok: true, v };
}

/** The player's build: mixer, reactor, tank on the two pre-placed feeds (F-101 acid, F-102 ethanol); ids follow the placement order. */
export function eaBuild(etohKmolH: number): Action[] {
  return [
    { name: 'setFeed', args: ['F-102', { flow: fromKmolH(etohKmolH) }] },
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
  { id: 'read_tank', role: 'mentor', focus: 'product', done: (s) => ['read_tank', 'excess'].includes(s.ui.coachStep ?? '') },
  { id: 'excess', role: 'mentor', focus: 'feed', done: (s) => s.ui.coachStep === 'excess' },
];

export const LIB_ETHYL_ACETATE: LevelSpec = {
  id: LIB_EA_ID, firstRun: true, chapter: -1, index: 101, setter: 'mentor', budgetUSD: EA_BUDGET, units: EA_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, EA_SPECIES, EA_UNITS, PRESETS);
    putFeed(s, 0, 0, { 'CH3COOH(l)': 1 }, EA_ACID_KMOL_H, EA_T, EA_P);
    putFeed(s, 0, 4, { 'C2H5OH(l)': 1 }, EA_NAIVE_ETOH, EA_T, EA_P);
    sealSetup(s);
  },
  measures: eaMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.ester_kmol_h! * 88.106 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'ester', met: m.ok && m.v.ester_kmol_h! >= EA_ESTER_MIN - 1e-9, ...(m.ok ? { value: m.v.ester_kmol_h } : {}), target: EA_ESTER_MIN },
      { key: 'conv', met: m.ok && m.v.x_pct! >= EA_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: EA_X_MIN },
      { key: 'range', met: m.ok && m.v.t_bad === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), range: [EA_T_LO_C, EA_T_HI_C], unit: '°C' },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, EA_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= EA_BUDGET, value: sp, target: EA_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.ratio! <= EA_RATIO_STAR + 1e-9, predictionOf(s, 'x_equimolar') !== null && relErr(predictionOf(s, 'x_equimolar')!.value, EA_CALL_TRUTH) <= EA_CALL_TOL],
  callIt: { key: 'x_equimolar', unit: '%', tol: EA_CALL_TOL, truth: () => EA_CALL_TRUTH },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: EA_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 'ratio', unit: 'mol/mol', value: m.v.ratio!, limit: EA_RATIO_STAR }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_ETHYL_ACETATE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 70 ? 'critical' : 'high' },
      { key: 'range', legend: t('lv.LIB_ETHYL_ACETATE.ann.range'), state: !m.ok ? 'off' : m.v.t_bad ? 'high' : 'normal' },
      { key: 'ratio', legend: t('lv.LIB_ETHYL_ACETATE.ann.ratio'), state: m.v.ratio! > EA_RATIO_STAR + 1e-9 ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_ETHYL_ACETATE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_ETHYL_ACETATE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.t_bad) return { key: 'range', cause: t('lv.LIB_ETHYL_ACETATE.cause.range', { T: f(s, m.v.t_rx_c!), lo: EA_T_LO_C, hi: EA_T_HI_C }) };
    if (m.v.x_pct! < EA_X_MIN - 1e-9) return { key: 'equilibrium', cause: t('lv.LIB_ETHYL_ACETATE.cause.equilibrium', { conv: f(s, m.v.x_pct!), ratio: f(s, m.v.ratio!), want: EA_X_MIN, need: f(s, ratioFor(EA_X_MIN / 100)) }) };
    return { key: 'short', cause: t('lv.LIB_ETHYL_ACETATE.cause.short', { ester: f(s, m.v.ester_kmol_h!), want: EA_ESTER_MIN, acid: f(s, m.v.acid_fed!) }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.acid_fed! > 0)) return null;
    const a = shown(m.v.acid_fed!), b = shown(m.v.acid_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the acid converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), ratio: f(s, m.v.ratio!), ester: f(s, m.v.ester_kmol_h!), T: f(s, m.v.t_rx_c!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 'ratio', unit: 'mol/mol', value: m.v.ratio! },
    { key: 'ester_kmol_h', unit: 'kmol/h', value: m.v.ester_kmol_h! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [EA_CALL_TRUTH] }, ...eaBuild(EA_REF_ETOH)]),
  /** Equimolar, as the equation is written: the reactor stops at 2/3. */
  naive: scripted(eaBuild(EA_NAIVE_ETOH)),
};
