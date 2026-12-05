// Concept primers for chapters 4 to 7 (Speed, The Loop, Containment, The Works): the live demonstrations. Like demos.ts they only call the engine's own
// functions (kinetics, equilibrium, the cooled bed, the CSTR steady states, VLE, the relief and vessel functions) and add no physics of their own; the
// small sums around them (a loop balance, kilograms per tonne) are mass balances written out. A demo is never a stage's own setup (other reaction,
// other numbers); primers.test.ts checks every readout against every Call it answer of chapters 4 to 7.
//   rate        a bed of the copper catalyst: conversion against catalyst at three temperatures, the ceiling dashed (CO2 + H2, K3)
//   arrh        the rate constant of one step against temperature, and the activation energy from two points
//   cat         the same bed with a catalyst that lowers the activation energy: faster, the same ceiling
//   halflife    first-order decay at four temperatures, the half-life
//   recycle     the demo converter in a loop: per-pass conversion sets the recycle, not the yield
//   purge       the same loop with argon in the fresh gas: the argon builds up until the purge carries it out
//   condense    the gas leaving a cold drum keeps vapour pressure over total pressure of the product
//   tube        a cooled tube: the hot spot sits near the inlet where the gas is richest
//   sn          the stoichiometric number: the hydrogen the gas has against the hydrogen its carbon needs
//   column      ethanol and water at 2 bar: stages against top purity, relative volatility, the azeotrope
//   runaway     heat made (a curve) and heat removed (a line) of a stirred reactor: the steady states
//   perton      kilograms of SO2 left unconverted per tonne of acid made, against overall conversion
//   flammable   the flammable envelope of ammonia in air against temperature
//   relief      a drum with its outlet shut: pressure against time for four relief valves
//   reformer    methane converted in a steam reformer at three steam-to-carbon ratios, and the heat the furnace adds
import { reactionOf } from '../../data/reactions';
import { lawOf } from '../../data/kinetics';
import { ORIFICE_MM2 } from '../../data/vle';
import { SPECIES } from '../../data/species';
import { arrhenius, arrheniusEa, arrheniusRatio, firstOrderHalfLife, firstOrderRemaining, isothermalConversion } from '../../sim/chem/kinetics';
import { solveEquilibrium } from '../../sim/chem/equilibrium';
import { Keq } from '../../sim/chem/reactions';
import { vesselStep, type VesselDyn } from '../../sim/dynamics/safety';
import { alphaAt, azeotrope, yOfX } from '../../sim/thermo/nrtl';
import { psatSpecies } from '../../sim/thermo/vle';
import { equilibriumStage } from '../../sim/units/rx_equil';
import { simulateBed } from '../../sim/units/rx_pfr';
import { cstrG, cstrR, cstrSteadyStates, k7Game, lawRate } from '../../sim/units/rx_cstr';
import { reliefCapacity, relievingKPa } from '../../sim/units/relief';
import { nh3Envelope } from '../../sim/units/nitric';
import { t } from '../../i18n';
import { C0, R, bad, ctl, fmt, idx, meohAt, rd, type DemoOut, type Series } from './demo_kit';

export const STOPS47 = {
  rate: { T: [210, 240, 270], W: [25, 60, 120, 240, 400], P: 50, n0: [0.2, 2.5, 7.3, 0, 0] },        // mol/s of CO, CO2, H2; kg of catalyst
  arrh: { T: [220, 240, 260, 280, 300], T0: 200, step: 20 },
  cat: { dEa: [0, 5, 10, 20], T: 230, P: 50, n0: [0.2, 2.5, 7.3, 0, 0], Wmax: 400 },                 // kJ/mol lower
  halflife: { T: [20, 30, 40, 50], tEnd: 80, at: 30 },                                                // min
  recycle: { T: [210, 240, 270], P: 50 },
  purge: { pct: [2, 5, 10, 20], T: 250, P: 60, arFresh: 1, grid: [1, 1.5, 2, 3, 4, 5, 7, 10, 14, 20, 30] },
  condense: { T: [10, 30, 50, 70], P: [30, 60, 100] },
  tube: { Tc: [215, 235, 255], Tin: 230, P: 50, W: 400, n0: [5, 10, 35, 0, 0], UaW: 30 },
  sn: { h2: [60, 70, 80], co2: [0, 5, 10] },                                                          // mole % of the gas, CO the rest
  column: { xD: [40, 60, 75, 80], P: 2, xB: 0.05 },                                                   // mole % ethanol
  runaway: { Tc: [10, 25, 40, 60], UA: 5e6 / 3600, T0: 25 },
  perton: { X: [90, 99, 99.9, 99.99] },
  flammable: { T: [20, 100, 200, 300], y: [15, 22, 30] },
  relief: { valves: ['D', 'F', 'H', 'K'], Pset: 901325, P0: 701325, V: 10, T: 300, loadKgH: 3000, k: 1.4, tEnd: 120 },
  reformer: { sc: [1, 2, 3], T: [720, 780, 830, 900], P: 8, Tin: 500 },
} as const;

const memo = new Map<string, unknown>();
const once = <T>(k: string, f: () => T): T => { if (!memo.has(k)) memo.set(k, f()); return memo.get(k) as T; };
const KID = ['CO', 'CO2', 'H2', 'H2O', 'CH3OH'];   // the species of the copper-catalyst law K3 (CO2 + 3 H2 -> CH3OH + H2O and the shift)

/** CO2 converted along a bed of the copper catalyst (the engine's isothermal plug flow, law K3); `kMult` multiplies the forward rate (a catalyst's job). */
function k3Bed(T: number, P: number, n0: number[], W: number, kMult = 1): { X: number; n: number[] } | null {
  const r = isothermalConversion('K3', { speciesIds: KID, n0, T: T + C0, P: P * 1e5, W, catalystId: 'cu_zn_meoh', kMult });
  return r.ok ? { X: 1 - r.value.n[1]! / n0[1]!, n: r.value.n } : null;
}
function k3Ceiling(T: number, P: number, n0: number[]): number | null {
  const r = solveEquilibrium({ species: KID, n0, T: T + C0, P: P * 1e5, reactions: ['R4', 'R5'], detail: 'rigorous', mode: 'isothermal' });
  return r.ok ? 1 - r.value.n[1]! / n0[1]! : null;
}
const wGrid = (max: number): number[] => [0, 5, 10, 20, 35, 50, 75, 100, 150, 200, 275, 350, 400].filter((w) => w <= max);
const k3Curve = (T: number, P: number, n0: number[], max: number, kMult = 1): [number, number][] =>
  once(`k3:${T}:${P}:${max}:${kMult}`, () => wGrid(max).map((w) => [w, 100 * (k3Bed(T, P, n0, w, kMult)?.X ?? 0)] as [number, number]));
const convAxes = (xmax: number, ymax: number): { x: { label: string; min: number; max: number; unit: string; q: 'mass' }; y: { label: string; min: number; max: number; unit: string; q: 'eq' } } => ({
  x: { label: t('pr.axis.cat'), min: 0, max: xmax, unit: 'kg', q: 'mass' }, y: { label: t('pr.axis.Xco2'), min: 0, max: ymax, unit: '%', q: 'eq' },
});

// ---- chapter 4 ----
/** "rate": a bed of copper catalyst. Rate is the slope; it falls to zero at the ceiling; hotter starts faster and stops lower. */
function rateDemo(i: number, j: number): DemoOut {
  const s = STOPS47.rate, k = idx(s.T, i < 0 ? 0 : i), wi = idx(s.W, j < 0 ? 0 : j), T = s.T[k]!, W = s.W[wi]!, n0 = [...s.n0];
  const b = k3Bed(T, s.P, n0, W), cur = k3Curve(T, s.P, n0, 400), ceil = s.T.map((tt) => k3Ceiling(tt, s.P, n0));
  if (b === null || ceil.some((c) => c === null)) return bad('rate');
  const ceilLines: Series[] = s.T.map((tt, q) => ({ q: 'eq', lq: 'temp', label: `${tt} °C`, pts: [[0, 100 * ceil[q]!], [400, 100 * ceil[q]!]] as [number, number][], dash: true }));
  return { ok: true, kind: 'rate', controls: [ctl('T', s.T.map((x) => `${x} °C`), k), ctl('cat', s.W.map((x) => `${x} kg`), wi)],
    read: [rd('temp', 'gas_in', T, '°C', 0), rd('mass', 'catalyst', W, 'kg', 0), rd('eq', 'conv_co2', 100 * b.X, '%', 1), rd('eq', 'ceiling_co2', 100 * ceil[k]!, '%', 1), rd('eq', 'of_ceiling', (100 * b.X) / ceil[k]!, '%', 0)],
    scene: { kind: 'xy', ...convAxes(400, 40), series: [{ q: 'eq', label: t('pr.ser.conv'), pts: cur }, ...ceilLines], points: [{ x: W, y: 100 * b.X, q: 'eq', label: `${fmt(100 * b.X, 1)} %` }], bands: [] } };
}

/** "arrh": k = A exp(-Ea / R T) for one step of the copper catalyst's rate law (its own data); the ratio for 20 K and the activation energy from two points. */
function arrhDemo(i: number): DemoOut {
  const s = STOPS47.arrh, k = idx(s.T, i < 0 ? 1 : i), T = s.T[k]!, p = lawOf('K3').params;
  const A = p['k1_a']!, Ea = p['k1_b']!, Rg = p['R']!;
  const kk = (tc: number): number => arrhenius(A, Ea, tc + C0, Rg);
  const k0 = kk(s.T0), kT = kk(T), kc = kk(T - s.step);
  const ea = arrheniusEa(kc, T - s.step + C0, kT, T + C0, Rg) / 1000;
  const pts: [number, number][] = []; for (let tc = s.T0; tc <= 300; tc += 5) pts.push([tc, kk(tc) / k0]);
  return { ok: true, kind: 'arrh', controls: [ctl('T', s.T.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'temp_step', T, '°C', 0), rd('rate', 'k_rel', kT / k0, '×', 1, { T0: s.T0 }), rd('rate', 'k_ratio', kT / kc, '×', 2, { dT: s.step }), rd('heat', 'ea_two', ea, 'kJ/mol', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: s.T0, max: 300, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.k'), min: 0, max: 80, unit: '×', q: 'rate' },
      series: [{ q: 'rate', label: t('pr.ser.k'), pts }], points: [{ x: T, y: kT / k0, q: 'rate', label: `${fmt(kT / k0, 1)} ×` }], bands: [] } };
}

/** "cat": the same bed with a catalyst that lowers the activation energy by dEa: the rate constant grows by exp(dEa / R T) (the engine's arrheniusRatio, passed as
 *  the catalyst's multiplier on the forward rate); the equilibrium constant, so the ceiling, is not touched. */
function catDemo(i: number): DemoOut {
  const s = STOPS47.cat, k = idx(s.dEa, i < 0 ? 2 : i), d = s.dEa[k]!, n0 = [...s.n0], Tk = s.T + C0;
  const Ea0 = lawOf('K3').params['k1_b']!, ratio = arrheniusRatio(Ea0, Ea0 - d * 1000, Tk, R);
  const b = k3Bed(s.T, s.P, n0, s.Wmax, ratio), base = k3Bed(s.T, s.P, n0, s.Wmax), ceil = k3Ceiling(s.T, s.P, n0);
  if (b === null || base === null || ceil === null) return bad('cat');
  const cur = k3Curve(s.T, s.P, n0, s.Wmax, ratio), cur0 = k3Curve(s.T, s.P, n0, s.Wmax);
  // the bed this catalyst needs for the conversion the plain bed reaches at Wmax (bisection on the engine's own bed)
  let lo = 0, hi: number = s.Wmax;
  for (let it = 0; it < 40; it++) { const mid = (lo + hi) / 2, x = k3Bed(s.T, s.P, n0, mid, ratio); if ((x?.X ?? 0) < base.X) lo = mid; else hi = mid; }
  return { ok: true, kind: 'cat', controls: [ctl('dEa', s.dEa.map((x) => `${x}`), k)],
    read: [rd('heat', 'ea_lower', d, 'kJ/mol', 0), rd('rate', 'k_times', ratio, '×', 1), rd('eq', 'conv_co2', 100 * b.X, '%', 1), rd('eq', 'ceiling_co2', 100 * ceil, '%', 1), rd('mass', 'bed_same', hi, 'kg', 0)],
    scene: { kind: 'xy', ...convAxes(s.Wmax, 40), series: [{ q: 'eq', label: t('pr.ser.with'), pts: cur }, { q: 'eq', label: t('pr.ser.without'), pts: cur0, dash: true }, { q: 'eq', label: t('pr.ser.ceiling'), pts: [[0, 100 * ceil], [s.Wmax, 100 * ceil]], dash: true }],
      points: [{ x: s.Wmax, y: 100 * b.X, q: 'eq', label: `${fmt(100 * b.X, 1)} %` }], bands: [] } };
}

/** "halflife": first-order decay, rate = k times what is left (law K7's rate constant); the half-life ln 2 / k. */
function halflifeDemo(i: number): DemoOut {
  const s = STOPS47.halflife, k = idx(s.T, i < 0 ? 1 : i), T = s.T[k]!, lr = lawRate('K7');
  if (lr === undefined) return bad('halflife');
  const kPerS = lr.k(T + C0), kMin = kPerS * 60, tHalf = firstOrderHalfLife(kPerS) / 60;
  const left = (min: number): number => 100 * firstOrderRemaining(kPerS, min * 60);
  const pts: [number, number][] = []; for (let m = 0; m <= s.tEnd; m += 2) pts.push([m, left(m)]);
  return { ok: true, kind: 'halflife', controls: [ctl('T', s.T.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'temp_liq', T, '°C', 0), rd('rate', 'k_min', kMin, '1/min', 3), rd('rate', 'half_life', tHalf, 'min', 1), rd('amount', 'left_after', left(s.at), '%', 1, { min: s.at })],
    scene: { kind: 'xy', x: { label: t('pr.axis.time'), min: 0, max: s.tEnd, unit: 'min', q: 'rate' }, y: { label: t('pr.axis.left'), min: 0, max: 100, unit: '%', q: 'amount' },
      series: [{ q: 'amount', label: t('pr.ser.left'), pts }], points: [{ x: tHalf, y: 50, q: 'rate', label: `${fmt(tHalf, 1)} min` }], bands: [] } };
}

// ---- chapter 5 ----
/** "recycle": the demo converter in a loop with an ideal separator that takes out every kilomole of product and returns the rest. Per pass X of the carbon
 *  monoxide reacts (the engine's equilibrium); in steady state the loop flow is the fresh feed over X and nothing leaves but product. */
function recycleDemo(i: number): DemoOut {
  const s = STOPS47.recycle, k = idx(s.T, i < 0 ? 1 : i), T = s.T[k]!, fresh = 300;   // kmol/h of CO + H2 (1 : 2)
  const p = meohAt(T, s.P, [100, 200, 0, 0]);
  if (p === null) return bad('recycle');
  const loop = fresh / p.X, rec = loop - fresh, overall = (100 * (p.X * loop)) / fresh;
  return { ok: true, kind: 'recycle', controls: [ctl('T', s.T.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'temp_reactor', T, '°C', 0), rd('eq', 'per_pass', 100 * p.X, '%', 0), rd('amount', 'loop_flow', loop, 'kmol/h', 0), rd('amount', 'recycle_flow', rec, 'kmol/h', 0), rd('eq', 'overall_loop', overall, '%', 0)],
    scene: { kind: 'bars', q: 'amount', unit: 'kmol/h', groups: [
      { label: t('pr.bar.fresh'), segs: [{ sp: 'CO', name: t('pr.bar.fresh'), v: fresh }], total: fresh },
      { label: t('pr.bar.recycle'), segs: [{ sp: 'CO', name: t('pr.bar.recycle'), v: rec }], total: rec },
      { label: t('pr.bar.loop'), segs: [{ sp: 'CO', name: t('pr.bar.loop'), v: loop }], total: loop },
    ] } };
}

interface Loop { c: number; a: number; X: number; yAr: number; coLost: number; arIn: number; arOut: number }
/** The demo converter with a purge: fresh 100 kmol/h CO, 200 H2, `arFresh` Ar. A fraction `pu` of the gas leaving the separator is purged, the rest returns. Argon only
 *  leaves by the purge, so a = arFresh / pu at the converter inlet; the carbon monoxide balance fixes the loop flow c (iterated with the engine's equilibrium). */
function purgeLoop(T: number, P: number, pu: number, arFresh: number): Loop | null {
  const a = arFresh / pu;
  let c = 200;
  for (let it = 0; it < 80; it++) {
    const e = meohAt(T, P, [c, 2 * c, 0, a]);
    if (e === null) return null;
    const cn = 100 / (e.X + pu * (1 - e.X));
    const done = Math.abs(cn - c) < 1e-10 * c; c = cn;
    if (done) break;
  }
  const e = meohAt(T, P, [c, 2 * c, 0, a]);
  if (e === null) return null;
  return { c, a, X: e.X, yAr: (100 * a) / (3 * c + a), coLost: pu * (1 - e.X) * c, arIn: arFresh, arOut: pu * a };
}
/** "purge": the argon share in the converter feed against the purge. */
function purgeDemo(i: number): DemoOut {
  const s = STOPS47.purge, k = idx(s.pct, i < 0 ? 1 : i), pu = s.pct[k]! / 100;
  const L = purgeLoop(s.T, s.P, pu, s.arFresh);
  const pts = once('purge:curve', () => s.grid.map((g) => { const l = purgeLoop(s.T, s.P, g / 100, s.arFresh); return [g, l === null ? 0 : l.yAr] as [number, number]; }));
  if (L === null) return bad('purge');
  return { ok: true, kind: 'purge', controls: [ctl('purge', s.pct.map((x) => `${x} %`), k)],
    read: [rd('amount', 'purge_pct', s.pct[k]!, '%', 0), rd('amount', 'ar_feed', L.yAr, '%', 1), rd('amount', 'ar_fed', L.arIn, 'kmol/h', 2), rd('amount', 'ar_purged', L.arOut, 'kmol/h', 2), rd('amount', 'co_lost', L.coLost, '%', 1)],
    scene: { kind: 'xy', x: { label: t('pr.axis.purge'), min: 0, max: 30, unit: '%', q: 'amount' }, y: { label: t('pr.axis.arfeed'), min: 0, max: 20, unit: '%', q: 'amount' },
      series: [{ q: 'amount', label: t('pr.ser.argon'), pts }], points: [{ x: s.pct[k]!, y: L.yAr, q: 'amount', label: `${fmt(L.yAr, 1)} %` }], bands: [] } };
}

/** "condense": a drum of product liquid: the gas leaving it carries product at its vapour pressure, so its mole fraction is vapour pressure over total pressure. */
function condenseDemo(i: number, j: number): DemoOut {
  const s = STOPS47.condense, k = idx(s.T, i < 0 ? 1 : i), pk = idx(s.P, j < 0 ? 1 : j), T = s.T[k]!, P = s.P[pk]!;
  const ps = (tc: number): number => (psatSpecies('CH3OH', tc + C0)?.P ?? Number.NaN) / 1e5;
  const y = (tc: number, pp: number): number => (100 * ps(tc)) / pp;
  if (!Number.isFinite(ps(T))) return bad('condense');
  const series: Series[] = s.P.map((pp) => { const pts: [number, number][] = []; for (let tc = 10; tc <= 80; tc += 5) pts.push([tc, y(tc, pp)]); return { q: 'amount' as const, lq: 'pressure' as const, label: `${pp} bar`, pts, dash: pp !== P }; });
  return { ok: true, kind: 'condense', controls: [ctl('T', s.T.map((x) => `${x} °C`), k), ctl('P', s.P.map((x) => `${x} bar`), pk)],
    read: [rd('temp', 'temp_drum', T, '°C', 0), rd('pressure', 'pressure', P, 'bar', 0), rd('pressure', 'psat', ps(T), 'bar', 2), rd('amount', 'y_gas', y(T, P), '%', 2)],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: 10, max: 80, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.ygas'), min: 0, max: 6, unit: '%', q: 'amount' },
      series, points: [{ x: T, y: y(T, P), q: 'amount', label: `${fmt(y(T, P), 2)} %` }], bands: [] } };
}

/** "tube": a tube of the copper catalyst cooled by boiling water (the engine's cooled bed): the rate is highest at the inlet where the gas is richest, so the hot spot sits there. */
function tubeDemo(i: number): DemoOut {
  const s = STOPS47.tube, k = idx(s.Tc, i < 0 ? 1 : i), Tc = s.Tc[k]!;
  const r = once(`tube:${Tc}`, () => simulateBed({ species: KID, inlet: { n: [...s.n0], T: s.Tin + C0, P: s.P * 1e5 }, lawId: 'K3', catalystId: 'cu_zn_meoh', W: s.W, mode: 'cooled', Tc: Tc + C0, UaW: s.UaW, key: 'CO2' }));
  if (!r.ok) return bad('tube');
  const p = r.value.profile;
  let im = 0; p.T.forEach((v, q) => { if (v > p.T[im]!) im = q; });
  const hot = p.T[im]! - C0, at = p.W[im]!;
  const pts = p.W.map((w, q) => [w, p.T[q]! - C0] as [number, number]);
  return { ok: true, kind: 'tube', controls: [ctl('Tc', s.Tc.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'cool_water', Tc, '°C', 0), rd('temp', 'hot_spot', hot, '°C', 0), rd('mass', 'hot_at', at, 'kg', 0), rd('temp', 'gas_out', r.value.out.T - C0, '°C', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.cat'), min: 0, max: s.W, unit: 'kg', q: 'mass' }, y: { label: t('pr.axis.T'), min: 200, max: 320, unit: '°C', q: 'temp' },
      series: [{ q: 'temp', label: t('pr.ser.gasT'), pts }, { q: 'temp', label: t('pr.ser.coolant'), pts: [[0, Tc], [s.W, Tc]], dash: true }], points: [{ x: at, y: hot, q: 'temp', label: `${fmt(hot)} °C` }], bands: [] } };
}

/** "sn": hydrogen the gas holds against what its carbon needs (2 H2 for each CO, 3 for each CO2: the engine's own reactions R3 and R4); SN = (H2 - CO2) / (CO + CO2). */
function snDemo(i: number, j: number): DemoOut {
  const s = STOPS47.sn, hi = idx(s.h2, i < 0 ? 1 : i), ci = idx(s.co2, j < 0 ? 1 : j), h2 = s.h2[hi]!, co2 = s.co2[ci]!, co = 100 - h2 - co2;
  const need = -reactionOf('R3').nu['H2']! * co + -reactionOf('R4').nu['H2']! * co2;
  const sn = (h2 - co2) / (co + co2);
  return { ok: true, kind: 'sn', controls: [ctl('h2', s.h2.map((x) => `${x} %`), hi), ctl('co2', s.co2.map((x) => `${x} %`), ci)],
    read: [rd('amount', 'h2_in', h2, 'mol', 0), rd('amount', 'co_in', co, 'mol', 0), rd('amount', 'co2_in', co2, 'mol', 0), rd('amount', 'h2_need', need, 'mol', 0), rd('amount', 'sn', sn, '', 2)],
    scene: { kind: 'bars', q: 'amount', unit: 'mol', groups: [
      { label: t('pr.bar.h2_has'), segs: [{ sp: 'H2', name: t('pr.bar.h2_has'), v: h2 }], total: h2 },
      { label: t('pr.bar.h2_needs'), segs: [{ sp: 'H2', name: t('pr.bar.h2_needs'), v: need }], total: need },
    ] } };
}

/** "column": ethanol and water at 2 bar (the engine's NRTL): at total reflux each stage takes the vapour of the liquid below as its liquid. Stages from `xB` up to the
 *  chosen top purity, relative volatility at the top, and the azeotrope the stairs cannot pass. */
function columnDemo(i: number): DemoOut {
  const s = STOPS47.column, k = idx(s.xD, i < 0 ? 2 : i), xD = s.xD[k]! / 100, P = s.P * 1e5;
  const eq = (x: number): number => yOfX('C2H5OH', 'H2O', x, P).y;
  const curve = once('column:curve', () => { const pts: [number, number][] = [[0, 0]]; for (let x = 2; x <= 98; x += 4) pts.push([x, 100 * eq(x / 100)]); pts.push([100, 100]); return pts; });
  const az = azeotrope('C2H5OH', 'H2O', P);
  if (az === null) return bad('column');
  const stairs: [number, number][] = [[100 * s.xB, 100 * s.xB]]; let x: number = s.xB, n = 0;
  while (x < xD && n < 60) { const y = eq(x); stairs.push([100 * x, 100 * y], [100 * y, 100 * y]); n++; x = y; }
  const top = xD, aT = alphaAt('C2H5OH', 'H2O', top, yOfX('C2H5OH', 'H2O', top, P).T);
  return { ok: true, kind: 'column', controls: [ctl('xD', s.xD.map((v) => `${v} %`), k)],
    read: [rd('amount', 'top_purity', 100 * xD, '%', 0), rd('amount', 'stages', n, '', 0), rd('amount', 'alpha_top', aT, '', 2), rd('amount', 'azeotrope', 100 * az.x, '%', 1)],
    scene: { kind: 'xy', x: { label: t('pr.axis.xliq'), min: 0, max: 100, unit: '%', q: 'amount' }, y: { label: t('pr.axis.yvap'), min: 0, max: 100, unit: '%', q: 'amount' },
      series: [{ q: 'amount', label: t('pr.ser.vle'), pts: curve }, { q: 'amount', label: 'y = x', pts: [[0, 0], [100, 100]], dash: true }, { q: 'temp', label: t('pr.ser.stairs'), pts: stairs }],
      points: [{ x: 100 * az.x, y: 100 * az.x, q: 'amount', label: `${fmt(100 * az.x, 1)} %` }], bands: [] } };
}

// ---- chapter 6 ----
/** "runaway": a stirred reactor (the engine's CSTR of the propylene glycol reaction, a weaker jacket than the job's): heat made G(T), heat removed R(T) and where they cross. */
function runawayDemo(i: number): DemoOut {
  const s = STOPS47.runaway, k = idx(s.Tc, i < 0 ? 1 : i), Tc = s.Tc[k]!;
  const { model, inputs } = k7Game({ UA: s.UA, Tc: Tc + C0, T0: s.T0 + C0 });
  const st = cstrSteadyStates(model, inputs, 120);
  if (st.states.length === 0) return bad('runaway');
  const lo = st.semenov.T[0]! - C0, hi = st.semenov.T[st.semenov.T.length - 1]! - C0;
  const G = st.semenov.T.map((T, q) => [T - C0, st.semenov.G[q]! / 1e6] as [number, number]);
  const Rm = st.semenov.T.map((T, q) => [T - C0, st.semenov.R[q]! / 1e6] as [number, number]);
  const gmax = Math.max(...G.map((p) => p[1]), ...Rm.map((p) => p[1]));
  const sorted = [...st.states].sort((a, b) => a.T - b.T);
  return { ok: true, kind: 'runaway', controls: [ctl('Tc', s.Tc.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'coolant', Tc, '°C', 0), rd('amount', 'n_states', st.states.length, '', 0), rd('temp', 'lowest', sorted[0]!.T - C0, '°C', 0), rd('temp', 'highest', sorted[sorted.length - 1]!.T - C0, '°C', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: Math.floor(lo / 10) * 10, max: Math.ceil(hi / 10) * 10, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.heat'), min: 0, max: Math.ceil(gmax * 10) / 10, unit: 'MW', q: 'heat' },
      series: [{ q: 'heat', label: t('pr.ser.made'), pts: G }, { q: 'heat', label: t('pr.ser.removed'), pts: Rm, dash: true }],
      points: st.states.map((x) => ({ x: x.T - C0, y: cstrG(model, inputs, x.T) / 1e6, q: 'temp' as const, label: `${fmt(x.T - C0)} °C` })), bands: [] } };
}

/** "perton": kilograms of unconverted SO2 per tonne of sulfuric acid made (L25's job), at an overall conversion X (kmol: n (1 - X) left against n X made, times the molar masses). */
function pertonDemo(i: number): DemoOut {
  const s = STOPS47.perton, k = idx(s.X, i < 0 ? 1 : i), X = s.X[k]! / 100, rx = reactionOf('R2');
  if (rx.nu['SO2'] !== -1 || rx.nu['SO3'] !== 1) return bad('perton');
  const loss = (x: number): number => (((1 - x) / x) * SPECIES['SO2']!.M) / SPECIES['H2SO4(l)']!.M * 1000;   // one kmol of SO3 absorbed makes one kmol of H2SO4
  const pts: [number, number][] = [90, 92, 94, 95, 96, 97, 98, 99, 99.5, 99.9, 99.99].map((x) => [x, loss(x / 100)]);
  return { ok: true, kind: 'perton', controls: [ctl('X', s.X.map((x) => `${x} %`), k)],
    read: [rd('eq', 'overall', 100 * X, '%', 2), rd('mass', 'left_per_t', loss(X), 'kg/t', 2)],
    scene: { kind: 'xy', x: { label: t('pr.axis.overall'), min: 90, max: 100, unit: '%', q: 'eq' }, y: { label: t('pr.axis.perton'), min: 0, max: 100, unit: 'kg/t', q: 'mass' },
      series: [{ q: 'mass', label: t('pr.ser.loss'), pts }], points: [{ x: 100 * X, y: loss(X), q: 'mass', label: `${fmt(loss(X), 1)} kg/t` }], bands: [] } };
}

/** "flammable": the flammable limits of ammonia in air at a gas temperature (the engine's ICI-based envelope); the range widens when hotter. */
function flammableDemo(i: number, j: number): DemoOut {
  const s = STOPS47.flammable, k = idx(s.T, i < 0 ? 1 : i), yi = idx(s.y, j < 0 ? 1 : j), T = s.T[k]!, y = s.y[yi]!, e = nh3Envelope(T);
  const lo: [number, number][] = [], hi: [number, number][] = [];
  for (let tc = 20; tc <= 320; tc += 20) { const v = nh3Envelope(tc); lo.push([tc, v.lfl]); hi.push([tc, v.ufl]); }
  return { ok: true, kind: 'flammable', controls: [ctl('T', s.T.map((x) => `${x} °C`), k), ctl('fuelpct', s.y.map((x) => `${x} %`), yi)],
    read: [rd('temp', 'gas_temp', T, '°C', 0), rd('amount', 'lfl', e.lfl, '%', 1), rd('amount', 'ufl', e.ufl, '%', 1), rd('amount', 'fuel_in', y, '%', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: 0, max: 320, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.fuel'), min: 0, max: 45, unit: '%', q: 'amount' },
      series: [{ q: 'amount', label: t('pr.ser.lfl'), pts: lo }, { q: 'amount', label: t('pr.ser.ufl'), pts: hi }], points: [{ x: T, y, q: 'temp', label: `${fmt(y)} %` }], bands: [] } };
}

/** "relief": a drum of nitrogen with its outlet shut (the engine's vessel pressure step and the API 520 valve capacity): gas keeps coming in; a valve passes gas in proportion to its area. */
function reliefDemo(i: number): DemoOut {
  const s = STOPS47.relief, k = idx(s.valves, i < 0 ? 2 : i), letter = s.valves[k]!, area = ORIFICE_MM2[letter]!;
  const Mkg = SPECIES['N2']!.M / 1000, capKgH = reliefCapacity(area, relievingKPa(s.Pset), s.T, 1, SPECIES['N2']!.M, s.k);
  const nIn = s.loadKgH / 3600 / Mkg;
  const v: VesselDyn = { P: s.P0, Pss: s.P0, V: s.V, Pset: s.Pset, capKgS: capKgH / 3600, M: Mkg };
  let open: 0 | 1 = 0;
  const bar = (P: number): number => (P - 101325) / 1e5;
  const pts: [number, number][] = [[0, bar(v.P)]];
  for (let tt = 1; tt <= s.tEnd; tt++) { const o = vesselStep(v, s.T, nIn, 0, open); v.P = o.P; open = o.open; if (tt % 4 === 0) pts.push([tt, bar(v.P)]); }
  const end = bar(v.P);
  return { ok: true, kind: 'relief', controls: [ctl('valve', s.valves.map((l) => `${l} · ${ORIFICE_MM2[l]} mm²`), k)],
    read: [rd('mass', 'valve_passes', capKgH / 1000, 't/h', 2), rd('mass', 'gas_comes', s.loadKgH / 1000, 't/h', 1), rd('pressure', 'set_g', bar(s.Pset), 'bar', 1), rd('pressure', 'after', end, 'bar', 1)],
    scene: { kind: 'xy', x: { label: t('pr.axis.timeS'), min: 0, max: s.tEnd, unit: 's', q: 'rate' }, y: { label: t('pr.axis.Pg'), min: 0, max: 20, unit: 'bar', q: 'pressure' },
      series: [{ q: 'pressure', label: t('pr.ser.drum'), pts }, { q: 'pressure', label: t('pr.ser.set'), pts: [[0, bar(s.Pset)], [s.tEnd, bar(s.Pset)]], dash: true }],
      points: [{ x: s.tEnd, y: end, q: 'pressure', label: `${fmt(end, 1)} bar` }], bands: [] } };
}

// ---- chapter 7 ----
const REF_SP = ['CH4', 'H2O', 'CO', 'CO2', 'H2'];
function reform(sc: number, T: number): { X: number; kj: number; carbon: boolean } | null {
  const s = STOPS47.reformer, n0 = [100, 100 * sc, 0, 0, 0];
  const r = equilibriumStage({ n: n0, T: s.Tin + C0, P: s.P * 1e5 }, { species: REF_SP, reactions: ['R6', 'R5'], mode: 'isothermal', T: T + C0, detail: 'rigorous', key: 'CH4' } as never);
  if (!r.ok) return null;
  // carbon (graphite) forms when the exit gas is supersaturated in it: the Boudouard activity a_C = K * pCO * pCO / pCO2 (bar) of 2 CO <-> C + CO2 passes one
  const n = r.value.out.n, ntot = n.reduce((a, b) => a + b, 0), p = (k: number): number => s.P * n[k]! / ntot;
  const aC = Keq({ CO: -2, C: 1, CO2: 1 }, T + C0, 'rigorous') * p(2) * p(2) / p(3);
  return { X: 1 - n[0]! / 100, kj: (r.value.duty ?? 0) / 100 / 1000, carbon: aC > 1 };   // kJ per mol of methane fed (100 mol/s fed, W)
}
/** "reformer": steam methane reforming at equilibrium (the engine's isothermal equilibrium stage of R6 + R5): more steam and more heat convert more methane, and both cost energy. */
function reformerDemo(i: number, j: number): DemoOut {
  const s = STOPS47.reformer, k = idx(s.sc, i < 0 ? 1 : i), tk = idx(s.T, j < 0 ? 2 : j), sc = s.sc[k]!, T = s.T[tk]!;
  const r = reform(sc, T);
  if (r === null) return bad('reformer');
  const series: Series[] = s.sc.map((q) => ({ q: 'eq' as const, lq: 'amount' as const, label: `${q} : 1`, pts: once(`ref:${q}`, () => s.T.map((tt) => [tt, 100 * (reform(q, tt)?.X ?? 0)] as [number, number])), dash: q !== sc }));
  return { ok: true, kind: 'reformer', controls: [ctl('sc', s.sc.map((x) => `${x} : 1`), k), ctl('Tx', s.T.map((x) => `${x} °C`), tk)],
    read: [rd('amount', 'sc', sc, ': 1', 0), rd('temp', 'exit_temp', T, '°C', 0), rd('eq', 'ch4_conv', 100 * r.X, '%', 1), rd('heat', 'furnace_kj', r.kj, 'kJ/mol', 0), { ...rd('eq', 'carbon', r.carbon ? 1 : 0, '', 0), words: [t('pr.read.no'), t('pr.read.yes')] }],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: s.T[0]!, max: s.T[s.T.length - 1]!, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.Xch4'), min: 40, max: 100, unit: '%', q: 'eq' },
      series, points: [{ x: T, y: 100 * r.X, q: 'eq', label: `${fmt(100 * r.X, 1)} %` }], bands: [] } };
}

export const DEMOS47: Record<string, (i: number, j: number) => DemoOut> = {
  rate: rateDemo, arrh: (i) => arrhDemo(i), cat: (i) => catDemo(i), halflife: (i) => halflifeDemo(i),
  recycle: (i) => recycleDemo(i), purge: (i) => purgeDemo(i), condense: condenseDemo, tube: (i) => tubeDemo(i), sn: snDemo, column: (i) => columnDemo(i),
  runaway: (i) => runawayDemo(i), perton: (i) => pertonDemo(i), flammable: flammableDemo, relief: (i) => reliefDemo(i), reformer: reformerDemo,
};
