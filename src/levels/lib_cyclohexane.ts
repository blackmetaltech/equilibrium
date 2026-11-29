// LIB_CYCLOHEXANE · Chemical Library stage (not in the campaign): cyclohexane by hydrogenating benzene over a nickel catalyst, C6H6 + 3 H2 <=> C6H12
// (R24), gas phase at 250 C. Four moles of gas become one, so pressure moves it hard. The reactor is cooled by raising steam and may not run below
// 230 C (a GAME limit standing in for the steam system; colder would also do it). Benzene is hard to separate from cyclohexane, so 99.9 % of it
// must react. The feeds arrive at 1.5 bar; their pressure (the benzene pump and the hydrogen compressor upstream) is the lever.
// Numbers: docs/research/library_oracles.py 3b.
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
export const LIB_CY_ID = 'LIB_CYCLOHEXANE';
export const CY_SPECIES = ['C6H6', 'H2', 'C6H12'];
export const CY_BZ_KMOL_H = 100, CY_H2_KMOL_H = 330;
export const CY_T_C = 250;
/** Start (supply) and reference pressures, bar(a). */
export const CY_P0_BAR = 1.5, CY_PREF_BAR = 20;
/** Goal: benzene converted, %. */
export const CY_X_MIN = 99.9;
/** GAME floor: the steam-raising cooling. */
export const CY_T_MIN_C = 230;
/** Star: no more than 30 bar (compression costs). */
export const CY_P_STAR_BAR = 30;
export const CY_CALL_TOL = 0.02;
export const CY_UNITS: LevelSpec['units'] = { feed: { max: 2, price: 4000 }, mixer: { max: 1, price: 3000 }, eq_reactor: { max: 1, price: 80000 }, product: { max: 1, price: 5000 } };
export const CY_BUDGET = 100000;
const PRESETS = { eq_reactor: { reactions: 'R24', mode: 'isothermal', T: fromC(CY_T_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Equilibrium benzene conversion (%) of the stage feed at 250 C and P bar (engine). */
export function cyX(Pbar: number, tC = CY_T_C): number {
  const n = CY_SPECIES.map((id) => fromKmolH(id === 'C6H6' ? CY_BZ_KMOL_H : id === 'H2' ? CY_H2_KMOL_H : 0));
  const r = equilibriumStage({ n, T: fromC(tC), P: Pbar * 1e5 }, { species: CY_SPECIES, reactions: ['R24'], mode: 'isothermal', T: fromC(tC), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function cyMeasures(s: S): Measures {
  const bz = fedKmolH(s, 'C6H6');
  const pf = unitsOfType(s, 'feed').map((u) => (s.feeds[u.id]?.P ?? 0) / 1e5);
  const v: Record<string, number> = { bz_fed: bz, bz_out: 0, x_pct: 0, ch_kmol_h: 0, t_rx_c: 0, p_bar: 0, cold: 0, p_split: pf.length > 1 && Math.max(...pf) > Math.min(...pf) * (1 + 1e-9) ? 1 : 0, duty_mw: 0 };
  const st = tankStream(s);
  if (st === undefined || unitsOfType(s, 'eq_reactor').length === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.bz_out = kmolH(s, st, 'C6H6');
  v.ch_kmol_h = kmolH(s, st, 'C6H12') - fedKmolH(s, 'C6H12');
  v.x_pct = bz > 0 ? (1 - v.bz_out! / bz) * 100 : 0;
  v.t_rx_c = rx.n > 0 ? rx.tCold : 0; v.p_bar = rx.n > 0 ? rx.pLow : 0; v.duty_mw = rx.dutyMW;
  v.cold = v.t_rx_c! < CY_T_MIN_C - 1e-9 ? 1 : 0;
  return { ok: true, v };
}

/** The player's build on the pre-placed feeds (F-101 benzene, F-102 hydrogen): both feeds at `Pbar`, mixer M-103, reactor R-104, tank T-105. */
export function cyBuild(Pbar: number): Action[] {
  const pre: Action[] = Pbar === CY_P0_BAR ? [] : [{ name: 'setFeed', args: ['F-101', { P: Pbar * 1e5 }] }, { name: 'setFeed', args: ['F-102', { P: Pbar * 1e5 }] }];
  return oneReactorBuild(['F-101', 'F-102'], 103, pre);
}

const has = (s: S, type: string): boolean => unitsOfType(s, type).length >= 1;
const COACH: CoachStep[] = [
  { id: 'place_mixer', role: 'mentor', focus: 'mixer', done: (s) => has(s, 'mixer') },
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 4) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_tank', role: 'mentor', focus: 'product', done: (s) => ['read_tank', 'pressure'].includes(s.ui.coachStep ?? '') },
  { id: 'pressure', role: 'mentor', focus: 'feed', done: (s) => s.ui.coachStep === 'pressure' },
];

export const LIB_CYCLOHEXANE: LevelSpec = {
  id: LIB_CY_ID, firstRun: true, chapter: -1, index: 104, setter: 'mentor', budgetUSD: CY_BUDGET, units: CY_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, CY_SPECIES, CY_UNITS, PRESETS);
    putFeed(s, 0, 0, { C6H6: 1 }, CY_BZ_KMOL_H, fromC(CY_T_C), CY_P0_BAR * 1e5);
    putFeed(s, 0, 4, { H2: 1 }, CY_H2_KMOL_H, fromC(CY_T_C), CY_P0_BAR * 1e5);
    sealSetup(s);
  },
  measures: cyMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.ch_kmol_h! * 84.162 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= CY_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: CY_X_MIN },
      { key: 'cold', met: m.ok && m.v.cold === 0, ...(m.ok ? { value: m.v.t_rx_c } : {}), target: CY_T_MIN_C },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, CY_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= CY_BUDGET, value: sp, target: CY_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.p_bar! <= CY_P_STAR_BAR + 1e-9, predictionOf(s, 'x_start') !== null && relErr(predictionOf(s, 'x_start')!.value, cyX(CY_P0_BAR)) <= CY_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R24'), fromC(CY_T_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_start', unit: '%', tol: CY_CALL_TOL, truth: () => cyX(CY_P0_BAR) },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: CY_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 'p_bar', unit: 'bar', value: m.v.p_bar!, limit: CY_P_STAR_BAR }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_CYCLOHEXANE.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 99 ? 'critical' : 'high' },
      { key: 'cold', legend: t('lv.LIB_CYCLOHEXANE.ann.cold'), state: !m.ok ? 'off' : m.v.cold ? 'high' : 'normal' },
      { key: 'split', legend: t('lv.LIB_CYCLOHEXANE.ann.split'), state: m.v.p_split ? 'high' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_CYCLOHEXANE.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_CYCLOHEXANE.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.cold) return { key: 'cold', cause: t('lv.LIB_CYCLOHEXANE.cause.cold', { T: f(s, m.v.t_rx_c!), min: CY_T_MIN_C }) };
    if (m.v.p_split) return { key: 'split', cause: t('lv.LIB_CYCLOHEXANE.cause.split', { conv: f(s, m.v.x_pct!), P: f(s, m.v.p_bar!) }) };
    return { key: 'pressure', cause: t('lv.LIB_CYCLOHEXANE.cause.pressure', { conv: f(s, m.v.x_pct!), P: f(s, m.v.p_bar!), want: CY_X_MIN }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.bz_fed! > 0)) return null;
    const a = shown(m.v.bz_fed!), b = shown(m.v.bz_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the benzene converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), P: f(s, m.v.p_bar!), T: f(s, m.v.t_rx_c!), left: f(s, m.v.bz_out!), duty: f(s, -m.v.duty_mw!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 'p_bar', unit: 'bar', value: m.v.p_bar! },
    { key: 'bz_out', unit: 'kmol/h', value: m.v.bz_out! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [cyX(CY_P0_BAR)] }, ...cyBuild(CY_PREF_BAR)]),
  /** Leaves the feeds at the 1.5 bar they arrive at: 83 % of the benzene, far short. */
  naive: scripted(cyBuild(CY_P0_BAR)),
};
