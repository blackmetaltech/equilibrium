// LIB_ISOBUTENE · Chemical Library stage (not in the campaign): isobutene (for synthetic rubber and fuel ethers) by dehydrogenating isobutane over a
// chromia catalyst, i-C4H10 <=> i-C4H8 + H2 (R28), gas phase at 600 C. One mole of gas becomes two, so a lower pressure moves it. The catalyst may
// not run above 620 C (a GAME limit standing in for cracking and coke) and the reactor not below 0.3 bar(a) (GAME: the vacuum train). The gas
// arrives at 2 bar; its pressure (the vacuum the plant pulls on the reactor) is the lever. Goal: 75 % of the 100 kmol/h converted.
// Numbers: docs/research/library_oracles.py 3f.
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
export const LIB_IB_ID = 'LIB_ISOBUTENE';
export const IB_SPECIES = ['C4H10', 'C4H8', 'H2'];
export const IB_C4_KMOL_H = 100;
export const IB_T_C = 600;
/** Start (supply) and reference pressures, bar(a). */
export const IB_P0_BAR = 2, IB_PREF_BAR = 0.5;
export const IB_X_MIN = 75;
/** GAME limits: catalyst ceiling, vacuum floor. */
export const IB_T_MAX_C = 620, IB_P_MIN_BAR = 0.3;
/** Star: no deeper vacuum than 0.5 bar(a) (a deeper vacuum costs more to pull). */
export const IB_P_STAR_BAR = 0.5;
export const IB_CALL_TOL = 0.02;
export const IB_UNITS: LevelSpec['units'] = { feed: { max: 1, price: 4000 }, eq_reactor: { max: 1, price: 80000 }, product: { max: 1, price: 5000 } };
export const IB_BUDGET = 95000;
const PRESETS = { eq_reactor: { reactions: 'R28', mode: 'isothermal', T: fromC(IB_T_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Equilibrium isobutane conversion (%) at 600 C and P bar (engine). */
export function ibX(Pbar: number, tC = IB_T_C): number {
  const n = IB_SPECIES.map((id) => (id === 'C4H10' ? fromKmolH(IB_C4_KMOL_H) : 0));
  const r = equilibriumStage({ n, T: fromC(tC), P: Pbar * 1e5 }, { species: IB_SPECIES, reactions: ['R28'], mode: 'isothermal', T: fromC(tC), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function ibMeasures(s: S): Measures {
  const c4 = fedKmolH(s, 'C4H10');
  const v: Record<string, number> = { c4_fed: c4, c4_out: 0, x_pct: 0, ib_kmol_h: 0, t_rx_c: 0, p_bar: 0, duty_mw: 0, hot: 0, vac: 0 };
  const st = tankStream(s);
  if (st === undefined || unitsOfType(s, 'eq_reactor').length === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.c4_out = kmolH(s, st, 'C4H10');
  v.ib_kmol_h = kmolH(s, st, 'C4H8') - fedKmolH(s, 'C4H8');
  v.x_pct = c4 > 0 ? (1 - v.c4_out! / c4) * 100 : 0;
  v.t_rx_c = rx.n > 0 ? rx.tHot : 0; v.p_bar = rx.n > 0 ? rx.pLow : 0; v.duty_mw = rx.dutyMW;
  v.hot = v.t_rx_c! > IB_T_MAX_C + 1e-9 ? 1 : 0;
  v.vac = v.p_bar! < IB_P_MIN_BAR - 1e-9 ? 1 : 0;
  return { ok: true, v };
}

/** The player's build on the pre-placed isobutane feed F-101 at `Pbar`: reactor R-102, tank T-103. */
export function ibBuild(Pbar: number): Action[] {
  return oneReactorBuild(['F-101'], 102, Pbar === IB_P0_BAR ? [] : [{ name: 'setFeed', args: ['F-101', { P: Pbar * 1e5 }] }]);
}

const has = (s: S, type: string): boolean => unitsOfType(s, type).length >= 1;
const COACH: CoachStep[] = [
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 2) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_conv', role: 'mentor', focus: 'eq_reactor', done: (s) => ['read_conv', 'vacuum'].includes(s.ui.coachStep ?? '') },
  { id: 'vacuum', role: 'mentor', focus: 'feed', done: (s) => s.ui.coachStep === 'vacuum' },
];

export const LIB_ISOBUTENE: LevelSpec = {
  id: LIB_IB_ID, firstRun: true, chapter: -1, index: 108, setter: 'mentor', budgetUSD: IB_BUDGET, units: IB_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, IB_SPECIES, IB_UNITS, PRESETS);
    putFeed(s, 0, 0, { C4H10: 1 }, IB_C4_KMOL_H, fromC(IB_T_C), IB_P0_BAR * 1e5);
    sealSetup(s);
  },
  measures: ibMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.ib_kmol_h! * 56.107 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= IB_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: IB_X_MIN },
      { key: 'hot', met: m.ok && m.v.hot === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), target: IB_T_MAX_C },
      { key: 'vac', met: m.ok && m.v.vac === 0, ...(m.ok ? { value: m.v.p_bar } : {}), target: IB_P_MIN_BAR },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, IB_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= IB_BUDGET, value: sp, target: IB_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.p_bar! >= IB_P_STAR_BAR - 1e-9, predictionOf(s, 'x_start') !== null && relErr(predictionOf(s, 'x_start')!.value, ibX(IB_P0_BAR)) <= IB_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R28'), fromC(IB_T_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_start', unit: '%', tol: IB_CALL_TOL, truth: () => ibX(IB_P0_BAR) },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: IB_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 'p_bar', unit: 'bar', value: m.v.p_bar!, limit: IB_P_MIN_BAR }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_ISOBUTENE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 60 ? 'critical' : 'high' },
      { key: 'hot', legend: t('lv.LIB_ISOBUTENE.ann.hot'), state: !m.ok ? 'off' : m.v.hot ? 'critical' : 'normal' },
      { key: 'vac', legend: t('lv.LIB_ISOBUTENE.ann.vac'), state: !m.ok ? 'off' : m.v.vac ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_ISOBUTENE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_ISOBUTENE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.hot) return { key: 'hot', cause: t('lv.LIB_ISOBUTENE.cause.hot', { T: f(s, m.v.t_rx_c!), max: IB_T_MAX_C }) };
    if (m.v.vac) return { key: 'vac', cause: t('lv.LIB_ISOBUTENE.cause.vac', { P: f(s, m.v.p_bar!), min: IB_P_MIN_BAR }) };
    return { key: 'pressure', cause: t('lv.LIB_ISOBUTENE.cause.pressure', { conv: f(s, m.v.x_pct!), P: f(s, m.v.p_bar!), want: IB_X_MIN }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.c4_fed! > 0)) return null;
    const a = shown(m.v.c4_fed!), b = shown(m.v.c4_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the isobutane converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), P: f(s, m.v.p_bar!), T: f(s, m.v.t_rx_c!), isobutene: f(s, m.v.ib_kmol_h!), duty: f(s, m.v.duty_mw!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 'p_bar', unit: 'bar', value: m.v.p_bar! },
    { key: 'duty_mw', unit: 'MW', value: m.v.duty_mw! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [ibX(IB_P0_BAR)] }, ...ibBuild(IB_PREF_BAR)]),
  /** Leaves the feed at the 2 bar it arrives at: 57 %. */
  naive: scripted(ibBuild(IB_P0_BAR)),
};
