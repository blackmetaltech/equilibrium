// LIB_ETHYLBENZENE · Chemical Library stage (not in the campaign): ethylbenzene, the feed of the styrene stage, from benzene and ethylene over a zeolite,
// C6H6 + C2H4 <=> C8H10 (R25), gas phase at 400 C and 20 bar. Equal moles stop at 96 % of the ethylene; every mole of ethylene left over is lost to
// the fuel gas, so 99.5 % must react. The catalyst works between 370 and 450 C and the reactor is rated for 25 bar (GAME limits). The lever is the
// benzene feed: an excess of the cheaper-to-recycle reagent takes the last of the ethylene. Plants run 5-8 mol benzene per mol for a second reason
// this model does not carry (it also stops a second ethyl group going on). Numbers: docs/research/library_oracles.py 3c.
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
export const LIB_EBZ_ID = 'LIB_ETHYLBENZENE';
export const EBZ_SPECIES = ['C6H6', 'C2H4', 'C8H10'];
export const EBZ_ET_KMOL_H = 100;
export const EBZ_T_C = 400, EBZ_P_BAR = 20;
/** Benzene feeds of the naive (equimolar) and reference (3 per ethylene) builds, kmol/h. */
export const EBZ_NAIVE_BZ = 100, EBZ_REF_BZ = 300;
export const EBZ_X_MIN = 99.5;
/** GAME limits: catalyst window and vessel rating. */
export const EBZ_T_LO_C = 370, EBZ_T_HI_C = 450, EBZ_P_MAX_BAR = 25;
/** Star: no more than 4 mol benzene per mol ethylene (the excess is distilled off and sent back). */
export const EBZ_RATIO_STAR = 4;
export const EBZ_CALL_TOL = 0.02;
export const EBZ_UNITS: LevelSpec['units'] = { feed: { max: 2, price: 4000 }, mixer: { max: 1, price: 3000 }, eq_reactor: { max: 1, price: 70000 }, product: { max: 1, price: 5000 } };
export const EBZ_BUDGET = 90000;
const PRESETS = { eq_reactor: { reactions: 'R25', mode: 'isothermal', T: fromC(EBZ_T_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Equilibrium ethylene conversion (%) at 400 C, 20 bar for `ratio` mol benzene per mol ethylene (engine). */
export function ebzX(ratio: number, tC = EBZ_T_C, Pbar = EBZ_P_BAR): number {
  const n = EBZ_SPECIES.map((id) => fromKmolH(id === 'C2H4' ? EBZ_ET_KMOL_H : id === 'C6H6' ? EBZ_ET_KMOL_H * ratio : 0));
  const r = equilibriumStage({ n, T: fromC(tC), P: Pbar * 1e5 }, { species: EBZ_SPECIES, reactions: ['R25'], mode: 'isothermal', T: fromC(tC), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[1]! / n[1]!) * 100 : 0;
}
/** Benzene per ethylene at which the conversion reaches `xPct` (bisection on the engine's conversion; memoised, the verdict reads it). */
const RATIO_MEMO = new Map<number, number>();
export function ebzRatioFor(xPct: number): number {
  const hit = RATIO_MEMO.get(xPct);
  if (hit !== undefined) return hit;
  let lo = 1, hi = 10;
  for (let i = 0; i < 60; i++) { const mid = (lo + hi) / 2; if (ebzX(mid) >= xPct) hi = mid; else lo = mid; }
  RATIO_MEMO.set(xPct, hi);
  return hi;
}

export function ebzMeasures(s: S): Measures {
  const et = fedKmolH(s, 'C2H4'), bz = fedKmolH(s, 'C6H6');
  const v: Record<string, number> = { et_fed: et, bz_fed: bz, ratio: et > 0 ? bz / et : 0, et_out: 0, x_pct: 0, eb_kmol_h: 0, t_rx_c: 0, p_bar: 0, t_bad: 0, p_bad: 0, duty_mw: 0 };
  const st = tankStream(s);
  if (st === undefined || unitsOfType(s, 'eq_reactor').length === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.et_out = kmolH(s, st, 'C2H4');
  v.eb_kmol_h = kmolH(s, st, 'C8H10') - fedKmolH(s, 'C8H10');            // made: ethylbenzene bought into a feed does not count
  v.x_pct = et > 0 ? (1 - v.et_out! / et) * 100 : 0;
  const hot = rx.tHot > EBZ_T_HI_C + 1e-9, cold = rx.tCold < EBZ_T_LO_C - 1e-9;
  v.t_rx_c = rx.n > 0 ? (hot ? rx.tHot : rx.tCold) : 0;
  v.t_bad = hot || cold ? 1 : 0;
  v.p_bar = rx.n > 0 ? rx.pHigh : 0; v.p_bad = v.p_bar! > EBZ_P_MAX_BAR + 1e-9 ? 1 : 0; v.duty_mw = rx.dutyMW;
  return { ok: true, v };
}

/** The player's build on the pre-placed feeds (F-101 ethylene, F-102 benzene at `bzKmolH`): mixer M-103, reactor R-104, tank T-105. */
export function ebzBuild(bzKmolH: number): Action[] {
  return oneReactorBuild(['F-101', 'F-102'], 103, bzKmolH === EBZ_NAIVE_BZ ? [] : [{ name: 'setFeed', args: ['F-102', { flow: fromKmolH(bzKmolH) }] }]);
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

export const LIB_ETHYLBENZENE: LevelSpec = {
  id: LIB_EBZ_ID, firstRun: true, chapter: -1, index: 105, setter: 'mentor', budgetUSD: EBZ_BUDGET, units: EBZ_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, EBZ_SPECIES, EBZ_UNITS, PRESETS);
    putFeed(s, 0, 0, { C2H4: 1 }, EBZ_ET_KMOL_H, fromC(EBZ_T_C), EBZ_P_BAR * 1e5);
    putFeed(s, 0, 4, { C6H6: 1 }, EBZ_NAIVE_BZ, fromC(EBZ_T_C), EBZ_P_BAR * 1e5);
    sealSetup(s);
  },
  measures: ebzMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.eb_kmol_h! * 106.168 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= EBZ_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: EBZ_X_MIN },
      { key: 'range', met: m.ok && m.v.t_bad === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), range: [EBZ_T_LO_C, EBZ_T_HI_C], unit: '°C' },
      { key: 'pmax', met: m.ok && m.v.p_bad === 0, ...(m.ok ? { value: m.v.p_bar } : {}), target: EBZ_P_MAX_BAR },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, EBZ_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= EBZ_BUDGET, value: sp, target: EBZ_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.ratio! <= EBZ_RATIO_STAR + 1e-9, predictionOf(s, 'x_equimolar') !== null && relErr(predictionOf(s, 'x_equimolar')!.value, ebzX(1)) <= EBZ_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R25'), fromC(EBZ_T_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_equimolar', unit: '%', tol: EBZ_CALL_TOL, truth: () => ebzX(1) },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: EBZ_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 'ratio', unit: 'mol/mol', value: m.v.ratio!, limit: EBZ_RATIO_STAR }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_ETHYLBENZENE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 98 ? 'critical' : 'high' },
      { key: 'range', legend: t('lv.LIB_ETHYLBENZENE.ann.range'), state: !m.ok ? 'off' : m.v.t_bad ? 'high' : 'normal' },
      { key: 'pmax', legend: t('lv.LIB_ETHYLBENZENE.ann.pmax'), state: !m.ok ? 'off' : m.v.p_bad ? 'critical' : 'normal' },
      { key: 'ratio', legend: t('lv.LIB_ETHYLBENZENE.ann.ratio'), state: m.v.ratio! > EBZ_RATIO_STAR + 1e-9 ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_ETHYLBENZENE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_ETHYLBENZENE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.t_bad) return { key: 'range', cause: t('lv.LIB_ETHYLBENZENE.cause.range', { T: f(s, m.v.t_rx_c!), lo: EBZ_T_LO_C, hi: EBZ_T_HI_C }) };
    if (m.v.p_bad) return { key: 'pmax', cause: t('lv.LIB_ETHYLBENZENE.cause.pmax', { P: f(s, m.v.p_bar!), max: EBZ_P_MAX_BAR }) };
    return { key: 'equilibrium', cause: t('lv.LIB_ETHYLBENZENE.cause.equilibrium', { conv: f(s, m.v.x_pct!), ratio: f(s, m.v.ratio!), want: EBZ_X_MIN, need: f(s, ebzRatioFor(EBZ_X_MIN)) }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.et_fed! > 0)) return null;
    const a = shown(m.v.et_fed!), b = shown(m.v.et_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the ethylene converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), ratio: f(s, m.v.ratio!), eb: f(s, m.v.eb_kmol_h!), left: f(s, m.v.et_out!), T: f(s, m.v.t_rx_c!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 'ratio', unit: 'mol/mol', value: m.v.ratio! },
    { key: 'et_out', unit: 'kmol/h', value: m.v.et_out! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [ebzX(1)] }, ...ebzBuild(EBZ_REF_BZ)]),
  /** Equal moles, as the equation is written: 96 % of the ethylene, short of 99.5 %. */
  naive: scripted(ebzBuild(EBZ_NAIVE_BZ)),
};
