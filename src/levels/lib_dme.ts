// LIB_DME · Chemical Library stage (not in the campaign): dimethyl ether from methanol over an acid catalyst, 2 CH3OH <=> CH3OCH3 + H2O (R23), gas
// phase at 10 bar. Exothermic (about -22 kJ/mol) and two moles of gas give two: pressure does nothing, a cooler reactor goes further. The catalyst
// is asleep below 250 C (light-off, a GAME limit standing in for the rate: the equilibrium reactor passes the gas unreacted there). The lever is
// the reactor temperature, down toward the light-off. Goal: 87.5 % of the 100 kmol/h of methanol converted. Numbers: docs/research/library_oracles.py 3a.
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
export const LIB_DME_ID = 'LIB_DME';
export const DME_SPECIES = ['CH3OH', 'CH3OCH3', 'H2O'];
export const DME_MEOH_KMOL_H = 100;
export const DME_P = 10e5;
/** Start (preset) and reference reactor temperatures, deg C. */
export const DME_T0_C = 350, DME_TREF_C = 260;
/** GAME light-off: the catalyst does nothing below it. */
export const DME_TMIN_C = 250;
export const DME_X_MIN = 87.5;
/** Star: the reactor kept at least 10 K above the light-off. */
export const DME_T_STAR_C = 260;
export const DME_CALL_TOL = 0.02;
export const DME_UNITS: LevelSpec['units'] = { feed: { max: 1, price: 4000 }, eq_reactor: { max: 1, price: 60000 }, product: { max: 1, price: 5000 } };
export const DME_BUDGET = 75000;
const PRESETS = { eq_reactor: { reactions: 'R23', mode: 'isothermal', T: fromC(DME_T0_C), Tmin: fromC(DME_TMIN_C) } };

const f = (s: { region: string }, x: number): string => fmtNumber(x, s.region);

/** Equilibrium methanol conversion (%) at T (deg C) and P (Pa) for pure methanol (engine). */
export function dmeX(tC: number, P = DME_P): number {
  const n = DME_SPECIES.map((id) => (id === 'CH3OH' ? fromKmolH(DME_MEOH_KMOL_H) : 0));
  const r = equilibriumStage({ n, T: fromC(tC), P }, { species: DME_SPECIES, reactions: ['R23'], mode: 'isothermal', T: fromC(tC), detail: 'rigorous' });
  return r.ok ? (1 - r.value.out.n[0]! / n[0]!) * 100 : 0;
}

export function dmeMeasures(s: S): Measures {
  const meoh = fedKmolH(s, 'CH3OH');
  const v: Record<string, number> = { meoh_fed: meoh, meoh_out: 0, x_pct: 0, dme_kmol_h: 0, t_rx_c: 0, p_bar: 0, duty_mw: 0, asleep: 0 };
  const st = tankStream(s);
  if (st === undefined || unitsOfType(s, 'eq_reactor').length === 0) return { ok: false, v };
  const rx = reactorReads(s);
  v.meoh_out = kmolH(s, st, 'CH3OH');
  v.dme_kmol_h = kmolH(s, st, 'CH3OCH3') - fedKmolH(s, 'CH3OCH3');
  v.x_pct = meoh > 0 ? (1 - v.meoh_out! / meoh) * 100 : 0;
  v.t_rx_c = rx.n > 0 ? rx.tHot : 0; v.p_bar = rx.n > 0 ? rx.pLow : 0; v.duty_mw = rx.dutyMW;
  v.asleep = rx.n > 0 && rx.active < rx.n ? 1 : 0;
  return { ok: true, v };
}

/** The player's build on the pre-placed methanol feed F-101 (reactor R-102, tank T-103), reactor at `tC` deg C. */
export function dmeBuild(tC: number): Action[] {
  return oneReactorBuild(['F-101'], 102, [], tC === DME_T0_C ? [] : [{ name: 'setParam', args: ['R-102', 'T', fromC(tC)] }]);
}

const has = (s: S, type: string): boolean => unitsOfType(s, type).length >= 1;
const COACH: CoachStep[] = [
  { id: 'place_reactor', role: 'mentor', focus: 'eq_reactor', done: (s) => has(s, 'eq_reactor') },
  { id: 'pipe_up', role: 'mentor', done: (s) => piped(s, 2) },
  { id: 'commission', role: 'mentor', focus: 'key', done: (s) => ran(s) },
  { id: 'read_conv', role: 'mentor', focus: 'eq_reactor', done: (s) => ['read_conv', 'cool'].includes(s.ui.coachStep ?? '') },
  { id: 'cool', role: 'mentor', focus: 'eq_reactor', done: (s) => s.ui.coachStep === 'cool' },
];

export const LIB_DME: LevelSpec = {
  id: LIB_DME_ID, firstRun: true, chapter: -1, index: 103, setter: 'mentor', budgetUSD: DME_BUDGET, units: DME_UNITS, notes: 2, shiftLen: 0,
  setup: (s) => {
    baseSetup(s, DME_SPECIES, DME_UNITS, PRESETS);
    putFeed(s, 0, 0, { CH3OH: 1 }, DME_MEOH_KMOL_H, fromC(DME_T0_C), DME_P);
    sealSetup(s);
  },
  measures: dmeMeasures,
  madeKgH: (_s, m) => (m.ok ? m.v.dme_kmol_h! * 46.069 : 0),
  goals: (s, m) => {
    const g: ReturnType<LevelSpec['goals']> = [
      { key: 'conv', met: m.ok && m.v.x_pct! >= DME_X_MIN - 1e-9, ...(m.ok ? { value: m.v.x_pct } : {}), target: DME_X_MIN },
    ];
    if (s.mode === 'engineer') { const sp = spentOf(s, DME_UNITS); g.push({ key: 'budget', met: m.ok && sp > 0 && sp <= DME_BUDGET, value: sp, target: DME_BUDGET }); }
    return g;
  },
  extraStars: (s, m) => [m.ok && m.v.asleep === 0 && m.v.t_rx_c! >= DME_T_STAR_C - 1e-9, predictionOf(s, 'x_start') !== null && relErr(predictionOf(s, 'x_start')!.value, dmeX(DME_T0_C)) <= DME_CALL_TOL],
  textVars: (s) => ({ K: fmtNumber(dmath.exp(lnKOfReaction(reactionOf('R23'), fromC(DME_T0_C), 'rigorous')), s.region) }),
  callIt: { key: 'x_start', unit: '%', tol: DME_CALL_TOL, truth: () => dmeX(DME_T0_C) },
  hero: (_s, m) => ({ key: 'conv', unit: '%', value: m.v.x_pct!, lo: DME_X_MIN, hi: 100 }),
  secondary: (_s, m) => ({ key: 't_rx_c', unit: '°C', value: m.v.t_rx_c!, limit: DME_TMIN_C }),
  annunciators: (s, m, g): Annunciator[] => {
    const failed = s.solved !== null && !s.solved.ok;
    const conv = g.find((x) => x.key === 'conv')!;
    return [
      { key: 'conv', legend: t('lv.LIB_DME.ann.conv'), state: !m.ok ? 'off' : conv.met ? 'normal' : m.v.x_pct! < 80 ? 'critical' : 'high' },
      { key: 'asleep', legend: t('lv.LIB_DME.ann.asleep'), state: !m.ok ? 'off' : m.v.asleep ? 'critical' : 'normal' },
      { key: 'solve', legend: t('lv.LIB_DME.ann.solve'), state: failed ? 'critical' : 'off' },
      { key: 'goal', legend: t('lv.LIB_DME.ann.goal'), state: m.ok && g.every((x) => x.met) ? 'normal' : 'off' },
    ];
  },
  coach: COACH,
  verdict: (s, m, g) => {
    if (!m.ok) return { key: 'not_run', cause: null };
    if (g.every((x) => x.met)) return { key: 'pass', cause: null };
    if (m.v.asleep) return { key: 'asleep', cause: t('lv.LIB_DME.cause.asleep', { T: f(s, m.v.t_rx_c!), min: DME_TMIN_C }) };
    return { key: 'hot', cause: t('lv.LIB_DME.cause.hot', { conv: f(s, m.v.x_pct!), T: f(s, m.v.t_rx_c!), want: DME_X_MIN }) };
  },
  equation: (s, m) => {
    if (!m.ok || !(m.v.meoh_fed! > 0)) return null;
    const a = shown(m.v.meoh_fed!), b = shown(m.v.meoh_out!);
    return `(${f(s, a)} − ${f(s, b)}) ÷ ${f(s, a)} × 100 = ${f(s, shown(((a - b) / a) * 100))} % of the methanol converted`;
  },
  lessonVars: (s, m) => ({ conv: f(s, m.v.x_pct!), T: f(s, m.v.t_rx_c!), P: f(s, m.v.p_bar!), dme: f(s, m.v.dme_kmol_h!), duty: f(s, -m.v.duty_mw!) }),
  metrics: (_s, m) => [
    { key: 'conv', unit: '%', value: m.v.x_pct! },
    { key: 't_rx_c', unit: '°C', value: m.v.t_rx_c! },
    { key: 'dme_kmol_h', unit: 'kmol/h', value: m.v.dme_kmol_h! },
  ],
  histogram: null,
  solver: scripted([{ name: 'callIt', args: [dmeX(DME_T0_C)] }, ...dmeBuild(DME_TREF_C)]),
  /** Leaves the reactor at the 350 C it starts at: 85 %, short of the goal. */
  naive: scripted(dmeBuild(DME_T0_C)),
};
