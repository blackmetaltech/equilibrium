// Concept primers (owner 11-30, after GRID: "the chapters needed some theoretical understanding building before the stages introducing new concepts
// start, or maybe a popup with diagrams or demonstrations"). The live demonstrations a primer card shows. Read-only: every number a card prints is
// computed here, and here only calls the engine's own tables and solvers (species catalogue, reaction catalogue, thermo, equilibrium, the heat
// exchanger's effectiveness, the steam table). No physics of its own, no engine number changes.
// A demo is deliberately never a stage's own setup (other species, other flows, other pressures), so it never shows a stage's answer; the test
// src/engine/primers/primers.test.ts checks every readout against every Call it answer.
//
// Every demo returns the same shape (DemoOut): the controls with their stops, the readouts (a quantity key, a number, its unit, decimals) and the
// scene the card draws (one of four kinds: dots, bars, xy, ladder). Quantity keys pick the colour on the card (one colour per quantity):
//   amount (mol, kmol, mole fraction), mass (kg), temp (°C), heat (kJ/mol, MW), pressure (bar), eq (conversion and the equilibrium ceiling).
import { findCatalyst } from '../../data/catalysts';
import { reactionOf } from '../../data/reactions';
import { SPECIES } from '../../data/species';
import { BFW, STEAM } from '../../data/vle';
import { airFeed, elementsOf, limitingReagent, o2Demand, type Nu } from '../../sim/chem/stoich';
import { Keq, rxnDG, rxnDH, rxnDS } from '../../sim/chem/reactions';
import { eqCurve, solveEquilibrium } from '../../sim/chem/equilibrium';
import { equilibriumStage } from '../../sim/units/rx_equil';
import { cpFlow, enthalpyFlowAt, makeMixture, solveT } from '../../sim/thermo';
import { effCounter, U_TABLE } from '../../sim/units/hx';
import { AIR_O2 } from '../../levels/l02';
import { t } from '../../i18n';
import { speciesName } from '../solved';

export type Quantity = 'amount' | 'mass' | 'temp' | 'heat' | 'pressure' | 'eq';
export interface Readout { q: Quantity; label: string; v: number; unit: string; dp: number }
export interface Control { id: string; label: string; stops: string[]; at: number }
export interface Dot { sp: string; name: string; n: number }
export interface DotsScene { kind: 'dots'; boxes: { label: string; dots: Dot[]; note?: string; q?: Quantity }[]; arrow?: string }
export interface BarSeg { sp: string; name: string; v: number }
export interface BarsScene { kind: 'bars'; q: Quantity; unit: string; groups: { label: string; segs: BarSeg[]; total: number; q?: Quantity }[] }
/** `lq`: the quantity the series' name is (a curve of conversion named by its pressure: lq 'pressure'); defaults to q. */
export interface Series { q: Quantity; label: string; pts: [number, number][]; dash?: boolean; arrow?: boolean; lq?: Quantity }
export interface XyScene {
  kind: 'xy'; x: { label: string; min: number; max: number; unit: string; q: Quantity | 'none' }; y: { label: string; min: number; max: number; unit: string; q: Quantity | 'none' };
  series: Series[]; points: { x: number; y: number; q: Quantity; label: string }[]; bands: { x0: number; x1: number; label: string }[];
}
export interface Level { label: string; h: number }
export interface LadderScene { kind: 'ladder'; title: string; unit: string; levels: Level[]; arrows: { from: number; to: number; label: string; v: number; q: Quantity; dash?: boolean }[] }
export type Scene = DotsScene | BarsScene | XyScene | LadderScene;
export interface DemoOut { ok: boolean; kind: string; controls: Control[]; read: Readout[]; scene: Scene; reason?: string }

const R = 8.314462618;
const C0 = 273.15;
const M = (id: string): number => SPECIES[id]!.M;   // g/mol = kg/kmol
const nm = (id: string): string => speciesName(id);
const rd = (q: Quantity, key: string, v: number, unit: string, dp: number, vars: Record<string, string | number> = {}): Readout => ({ q, label: t(`pr.read.${key}`, vars), v, unit, dp });
const ctl = (id: string, stops: (string | number)[], at: number): Control => ({ id, label: t(`pr.ctl.${id}`), stops: stops.map(String), at: Math.max(0, Math.min(stops.length - 1, Math.trunc(at) || 0)) });
const pick = <T>(xs: readonly T[], i: number): T => xs[Math.max(0, Math.min(xs.length - 1, Math.trunc(i) || 0))]!;
const idx = (xs: readonly unknown[], i: number): number => Math.max(0, Math.min(xs.length - 1, Math.trunc(i) || 0));
const fmt = (x: number, dp = 0): string => x.toFixed(dp);
/** Dots for a box: one dot per `per` kmol, at least one when there is any. */
const dots = (n: Record<string, number>, per: number): Dot[] => Object.entries(n).filter(([, v]) => v > 1e-9).map(([sp, v]) => ({ sp, name: nm(sp), n: Math.max(1, Math.round(v / per)) }));

// ---- stops (the controls of every demo; none of them is a stage's own setup) ----
export const STOPS = {
  moles: { gases: ['H2', 'CH4', 'N2', 'O2', 'CO2'], kg: [20, 50, 100, 200] },
  recipe: { co: [2, 4, 6, 8], o2: [1, 2, 3, 4, 5] },          // 2 CO + O2 -> 2 CO2, kmol/h
  air: { excess: [0, 10, 25, 50, 100], co: 10 },               // CO burned with air, % excess
  atoms: { fuels: ['H2', 'CO', 'C2H6', 'C2H4', 'C4H10'] },     // never methane or propane (L03's two fuels)
  limiting: { ch4Kg: 40, o2Kg: [80, 120, 160, 200, 240] },     // CH4 + 2 O2 -> CO2 + 2 H2O by mass
  heat: { rx: ['R15', 'R13', 'R5', 'R6'], kmol: [10, 50, 100] },
  duty: { kmol: 1000, tin: 800, tout: [600, 450, 300, 200] },  // hot air cooled; steam at 10 bar (MP)
  flame: { excess: [0, 20, 50, 100, 200] },                    // methane burned with air, adiabatic
  hess: { roads: ['two', 'one'] },                            // S -> SO2 -> SO3 against S -> SO3
  hx: { area: [25, 50, 100, 200, 400], hot: { kmol: 120, T: 600 }, cold: { kmol: 100, T: 30 } },
  bomb: { rx: ['R15', 'H2', 'C2H6', 'R10'] },
  gibbs: { rx: 'R6', T: [500, 700, 800, 900, 1000, 1100] },   // K
  meoh: { P: [25, 50, 100], T: [200, 220, 240, 260, 275, 295] },   // the demo converter: CO + 2 H2 <=> CH3OH
  inerts: { pct: [0, 10, 20, 40], P: 50, T: 240 },
  excess: { ratio: [1.5, 2, 3, 4], P: 50, T: 240 },
  bed: { tin: [190, 200, 215, 230], P: 75, h2: 300, ar: 600 },   // an inert-rich gas, as a converter sees it
  kp: { P: [25, 50, 100], T: 250 },
  night: { at: [0, 1, 2], T: [300, 260, 230], P: 75 },
  both: { side: ['feed', 'product'], P: 50, T: 240 },
} as const;

const MEOH = 'R3';
const MEOH_SP = ['CO', 'H2', 'CH3OH', 'Ar'];
const meohWin = (): { lo: number; hi: number } => { const c = findCatalyst('cu_zn_meoh'); return { lo: c?.Tmin ?? 200, hi: c?.Tmax ?? 280 }; };
/** The demo converter's feed per 100 kmol/h of CO: H2 at `ratio` per CO, inert as `inertPct` % of the whole feed. */
function meohFeed(ratio = 2, inertPct = 0): number[] {
  const co = 100, h2 = ratio * co, ar = inertPct > 0 ? ((co + h2) * inertPct) / (100 - inertPct) : 0;
  return [co, h2, 0, ar];
}
function meohAt(TC: number, Pbar: number, n0: number[]): { X: number; y: number; n: number[]; K: number } | null {
  const r = solveEquilibrium({ species: MEOH_SP, n0, T: TC + C0, P: Pbar * 1e5, reactions: [MEOH], detail: 'rigorous', mode: 'isothermal' });
  if (!r.ok) return null;
  const n = r.value.n, tot = n.reduce((a, b) => a + b, 0);
  return { X: (n0[0]! - n[0]!) / n0[0]!, y: n[2]! / tot, n, K: r.value.K[0]! };
}
function meohCurve(Pbar: number, n0: number[], lo = 150, hi = 400): [number, number][] {
  const grid: number[] = []; for (let T = lo; T <= hi + 1e-9; T += 5) grid.push(T + C0);
  const c = eqCurve({ species: MEOH_SP, n0, P: Pbar * 1e5, reactions: [MEOH], detail: 'rigorous' }, grid, 'CO');
  return c.ok ? c.value.T.map((T, i) => [T - C0, 100 * c.value.X[i]!] as [number, number]) : [];
}
const meohAxes = (lo = 150, hi = 400): Pick<XyScene, 'x' | 'y'> => ({
  x: { label: t('pr.axis.T'), min: lo, max: hi, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.X'), min: 0, max: 100, unit: '%', q: 'eq' },
});

// ---- chapter 0 ----
/** "night": the demo converter on its ceiling; the chip moves the inlet temperature and the point slides along the curve. */
function night(i: number): DemoOut {
  const s = STOPS.night, k = idx(s.at, i), n0 = meohFeed(), T = s.T[k]!;
  const p = meohAt(T, s.P, n0);
  const curve = meohCurve(s.P, n0);
  if (p === null || curve.length < 3) return bad('night');
  return { ok: true, kind: 'night', controls: [ctl('night', s.at.map((j) => t(`pr.stop.night.${j}`)), k)],
    read: [rd('temp', 'temp_reactor', T, '°C', 0), rd('eq', 'conversion_eq', 100 * p.X, '%', 0)],
    scene: { kind: 'xy', ...meohAxes(), series: [{ q: 'eq', label: t('pr.ser.ceiling'), pts: curve }], points: [{ x: T, y: 100 * p.X, q: 'eq', label: t('pr.pt.converter') }], bands: [] } };
}

// ---- chapter 1 ----
/** "moles": the same mass of different gases is a different number of molecules: kmol = kg / molar mass. */
function moles(i: number, j: number): DemoOut {
  const s = STOPS.moles, gi = idx(s.gases, i), kg = pick(s.kg, j < 0 ? 2 : j), gas = s.gases[gi]!;
  const per = s.gases.map((g) => ({ g, n: kg / M(g) }));
  const mine = per[gi]!;
  return { ok: true, kind: 'moles', controls: [ctl('gas', s.gases.map(nm), gi), ctl('kg', s.kg.map((x) => `${x} kg`), idx(s.kg, j < 0 ? 2 : j))],
    read: [rd('mass', 'mass_of', kg, 'kg', 0, { sp: nm(gas) }), rd('amount', 'molar_mass', M(gas), 'kg/kmol', 2), rd('amount', 'amount_of', mine.n, 'kmol', 2, { sp: nm(gas) })],
    scene: { kind: 'bars', q: 'amount', unit: 'kmol', groups: per.map((x) => ({ label: nm(x.g), segs: [{ sp: x.g, name: nm(x.g), v: x.n }], total: x.n, q: x.g === gas ? 'amount' : undefined })) } };
}

/** "recipe": 2 CO + O2 -> 2 CO2. Atoms are kept, mass is kept, molecules are not; the reactant short of its share runs out first. */
function recipe(i: number, j: number): DemoOut {
  const s = STOPS.recipe, ci = idx(s.co, i < 0 ? 2 : i), oi = idx(s.o2, j < 0 ? 2 : j), co = s.co[ci]!, o2 = s.o2[oi]!;
  const nu: Nu = { CO: -2, O2: -1, CO2: 2 };   // R15 (CO + 0.5 O2 -> CO2) in whole numbers
  if (reactionOf('R15').nu['O2'] !== -0.5) return bad('recipe');
  const lim = limitingReagent({ CO: co, O2: o2 }, nu), xi = lim.xiMax;
  const out = { CO: co - 2 * xi, O2: o2 - xi, CO2: 2 * xi };
  const mIn = co * M('CO') + o2 * M('O2'), mOut = out.CO * M('CO') + out.O2 * M('O2') + out.CO2 * M('CO2');
  const left = out.CO > 1e-9 ? 'CO' : out.O2 > 1e-9 ? 'O2' : '';
  return { ok: true, kind: 'recipe', controls: [ctl('co_in', s.co.map((x) => `${x}`), ci), ctl('o2_in', s.o2.map((x) => `${x}`), oi)],
    read: [rd('amount', 'mol_in', co + o2, 'kmol', 1), rd('amount', 'mol_out', out.CO + out.O2 + out.CO2, 'kmol', 1), rd('mass', 'mass_in', mIn, 'kg', 1), rd('mass', 'mass_out', mOut, 'kg', 1),
      ...(left !== '' ? [rd('amount', 'left_of', left === 'CO' ? out.CO : out.O2, 'kmol', 1, { sp: nm(left) })] : [])],
    scene: { kind: 'dots', arrow: '→', boxes: [{ label: t('pr.box.in'), dots: dots({ CO: co, O2: o2 }, 1), note: `${fmt(mIn, 1)} kg`, q: 'mass' }, { label: t('pr.box.out'), dots: dots(out, 1), note: `${fmt(mOut, 1)} kg`, q: 'mass' }] } };
}

/** "air": 10 kmol/h of CO burned with air; the excess-air chip sets how much air over the oxygen the flame needs. */
function air(i: number): DemoOut {
  const s = STOPS.air, k = idx(s.excess, i < 0 ? 1 : i), ex = s.excess[k]! / 100;
  const theo = s.co * -reactionOf('R15').nu['O2']!;
  const a = airFeed(theo, ex, AIR_O2);
  const flue = { CO2: s.co, O2: a.O2 - theo, N2: a.N2 };
  const tot = flue.CO2 + flue.O2 + flue.N2;
  return { ok: true, kind: 'air', controls: [ctl('excess', s.excess.map((x) => `${x} %`), k)],
    read: [rd('amount', 'o2_needed', theo, 'kmol/h', 1), rd('amount', 'air_fed', a.air, 'kmol/h', 1), rd('amount', 'frac_of', (100 * flue.CO2) / tot, '%', 1, { sp: nm('CO2') }), rd('amount', 'frac_of', (100 * flue.O2) / tot, '%', 1, { sp: nm('O2') })],
    scene: { kind: 'bars', q: 'amount', unit: 'kmol/h', groups: [
      { label: t('pr.bar.air'), segs: [{ sp: 'O2', name: nm('O2'), v: a.O2 }, { sp: 'N2', name: nm('N2'), v: a.N2 }], total: a.air },
      { label: t('pr.bar.flue'), segs: [{ sp: 'CO2', name: nm('CO2'), v: flue.CO2 }, { sp: 'O2', name: nm('O2'), v: flue.O2 }, { sp: 'N2', name: nm('N2'), v: flue.N2 }], total: tot },
    ] } };
}

/** "atoms": 1 kmol/h of a fuel burned completely; every C ends in CO2, every H in H2O; O2 used = CO2 + H2O / 2. */
function atoms(i: number): DemoOut {
  const s = STOPS.atoms, k = idx(s.fuels, i), f = s.fuels[k]!, el = elementsOf(f);
  const co2 = el['C'] ?? 0, h2o = (el['H'] ?? 0) / 2, o2 = o2Demand(el);
  return { ok: true, kind: 'atoms', controls: [ctl('fuel', s.fuels.map(nm), k)],
    read: [rd('amount', 'flue_of', co2, 'kmol/h', 1, { sp: nm('CO2') }), rd('amount', 'flue_of', h2o, 'kmol/h', 1, { sp: nm('H2O') }), rd('amount', 'o2_used', o2, 'kmol/h', 2)],
    scene: { kind: 'dots', arrow: '→', boxes: [
      { label: t('pr.box.fuel_air'), dots: dots({ [f]: 1, O2: o2 }, 0.5) },
      { label: t('pr.box.flue'), dots: dots({ CO2: co2, H2O: h2o }, 0.5) },
    ] } };
}

/** "limiting": methane and oxygen fed by mass; turn both into moles, divide by the recipe; the smaller runs out. */
function limiting(i: number): DemoOut {
  const s = STOPS.limiting, k = idx(s.o2Kg, i < 0 ? 1 : i), o2kg = s.o2Kg[k]!;
  const nu = reactionOf('R13').nu;   // CH4 + 2 O2 -> CO2 + 2 H2O
  const n = { CH4: s.ch4Kg / M('CH4'), O2: o2kg / M('O2') };
  const lim = limitingReagent(n, nu), xi = lim.xiMax;
  const left = { CH4: n.CH4 + nu['CH4']! * xi, O2: n.O2 + nu['O2']! * xi };
  const other = lim.species === 'CH4' ? 'O2' : 'CH4';
  return { ok: true, kind: 'limiting', controls: [ctl('o2_kg', s.o2Kg.map((x) => `${x} kg`), k)],
    read: [rd('amount', 'amount_of', n.CH4, 'kmol', 2, { sp: nm('CH4') }), rd('amount', 'amount_of', n.O2, 'kmol', 2, { sp: nm('O2') }),
      rd('mass', 'made_of', xi * nu['CO2']! * M('CO2'), 'kg', 1, { sp: nm('CO2') }), rd('mass', 'left_of_kg', left[other as 'CH4' | 'O2'] * M(other), 'kg', 1, { sp: nm(other) })],
    scene: { kind: 'bars', q: 'amount', unit: t('pr.unit.shares'), groups: [
      { label: nm('CH4'), segs: [{ sp: 'CH4', name: nm('CH4'), v: lim.ratios['CH4']! }], total: lim.ratios['CH4']!, q: lim.species === 'CH4' ? 'amount' : undefined },
      { label: nm('O2'), segs: [{ sp: 'O2', name: nm('O2'), v: lim.ratios['O2']! }], total: lim.ratios['O2']!, q: lim.species === 'O2' ? 'amount' : undefined },
    ] } };
}

// ---- chapter 2 ----
const HALF: Record<string, string> = { '0.5': '½', '1.5': '1½', '2.5': '2½', '3.5': '3½' };
/** One side of an equation in player names: "CO + ½ O₂" (sg -1: the reactants, +1: the products). */
const sideText = (nu: Nu, sg: number): string => Object.entries(nu).filter(([, v]) => v * sg > 0).map(([k, v]) => { const a = Math.abs(v); return `${a === 1 ? '' : `${HALF[String(a)] ?? a} `}${nm(k)}`; }).join(' + ');
const firstReactant = (nu: Nu): string => Object.entries(nu).find(([, v]) => v < 0)![0];

/** "heat": the heat of a reaction (kJ per mole, at 25 °C, engine thermo) times the moles an hour gives the heat rate. */
function heat(i: number, j: number): DemoOut {
  const s = STOPS.heat, k = idx(s.rx, i), id = s.rx[k]!, nu = reactionOf(id).nu, kn = idx(s.kmol, j < 0 ? 1 : j), n = s.kmol[kn]!;
  const dh = rxnDH(nu, 298.15, 'rigorous') / 1000;             // kJ/mol
  const fr = firstReactant(nu), per = -nu[fr]!;
  const mw = ((n / per) * 1000 * dh) / 3600 / 1000;            // kmol/h -> mol/s, x kJ/mol = kW, /1000 = MW
  return { ok: true, kind: 'heat', controls: [ctl('reaction', s.rx.map((r) => sideText(reactionOf(r).nu, -1)), k), ctl('kmol', s.kmol.map((x) => `${x}`), kn)],
    read: [rd('heat', 'dh', dh, 'kJ/mol', 0), rd('amount', 'feed_of', n, 'kmol/h', 0, { sp: nm(fr) }), rd('heat', dh < 0 ? 'heat_out' : 'heat_in', Math.abs(mw), 'MW', 2)],
    scene: { kind: 'ladder', title: t('pr.axis.energy'), unit: 'kJ/mol', levels: [{ label: sideText(nu, -1), h: 0 }, { label: sideText(nu, 1), h: dh }], arrows: [{ from: 0, to: 1, label: 'ΔH', v: dh, q: 'heat' }] } };
}

/** "duty": hot air cooled in a boiler; the heat taken out is the duty, and it boils 10 bar steam from feed water. */
function duty(i: number): DemoOut {
  const s = STOPS.duty, k = idx(s.tout, i < 0 ? 1 : i), tout = s.tout[k]!;
  const ids = ['N2', 'O2'], mx = makeMixture(ids), n = [((1 - AIR_O2) * s.kmol * 1000) / 3600, (AIR_O2 * s.kmol * 1000) / 3600];
  const q = enthalpyFlowAt(mx, n, s.tin + C0) - enthalpyFlowAt(mx, n, tout + C0);   // W
  const st = STEAM.MP, perKg = st.hg - BFW.h;                                         // J/kg
  const tph = (q / perKg) * 3.6;                                                      // kg/s -> t/h
  const prof: [number, number][] = [[0, s.tin], [1, tout]];
  return { ok: true, kind: 'duty', controls: [ctl('gas_out', s.tout.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'gas_in', s.tin, '°C', 0), rd('temp', 'gas_out', tout, '°C', 0), rd('heat', 'duty', q / 1e6, 'MW', 2), rd('mass', 'steam', tph, 't/h', 2, { bar: 10 })],
    scene: { kind: 'xy', x: { label: t('pr.axis.along'), min: 0, max: 1, unit: '', q: 'none' }, y: { label: t('pr.axis.T'), min: 0, max: 900, unit: '°C', q: 'temp' },
      series: [{ q: 'temp', label: t('pr.ser.gas'), pts: prof, arrow: true }, { q: 'temp', label: t('pr.ser.steam_side'), pts: [[0, st.T - C0], [1, st.T - C0]], dash: true }],
      points: [{ x: 1, y: tout, q: 'temp', label: `${tout} °C` }], bands: [] } };
}

/** "flame": methane burned with air at 25 °C and no heat taken out: the gas leaves at the adiabatic temperature (enthalpy in = enthalpy out). */
function flame(i: number): DemoOut {
  const s = STOPS.flame, k = idx(s.excess, i < 0 ? 1 : i), ex = s.excess[k]! / 100;
  const nu = reactionOf('R13').nu, theo = -nu['O2']!;
  const a = airFeed(theo, ex, AIR_O2);
  const ids = ['CH4', 'O2', 'N2', 'CO2', 'H2O'], mx = makeMixture(ids);
  const nin = [1, a.O2, a.N2, 0, 0], nout = [0, a.O2 - theo, a.N2, nu['CO2']!, nu['H2O']!];
  const r = solveT(mx, enthalpyFlowAt(mx, nin, 298.15), nout);
  if (!r.ok) return bad('flame');
  const T = r.value - C0, tot = nout.reduce((x, y) => x + y, 0);
  const pts = s.excess.map((e) => { const aa = airFeed(theo, e / 100, AIR_O2); const no = [0, aa.O2 - theo, aa.N2, nu['CO2']!, nu['H2O']!]; const rr = solveT(mx, enthalpyFlowAt(mx, [1, aa.O2, aa.N2, 0, 0], 298.15), no); return [e, rr.ok ? rr.value - C0 : 0] as [number, number]; });
  return { ok: true, kind: 'flame', controls: [ctl('excess', s.excess.map((x) => `${x} %`), k)],
    read: [rd('amount', 'gas_per_fuel', tot, 'kmol', 1), rd('temp', 'flame_T', T, '°C', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.excess'), min: 0, max: 200, unit: '%', q: 'amount' }, y: { label: t('pr.axis.T'), min: 0, max: 2400, unit: '°C', q: 'temp' },
      series: [{ q: 'temp', label: t('pr.ser.flame'), pts }], points: [{ x: s.excess[k]!, y: T, q: 'temp', label: `${fmt(T)} °C` }], bands: [] } };
}

/** "hess": S -> SO2 -> SO3 in two steps against S -> SO3 in one: the heats add to the same total. */
function hess(i: number): DemoOut {
  const k = idx(STOPS.hess.roads, i);
  const a = rxnDH(reactionOf('R10').nu, 298.15, 'rigorous') / 1000, b = rxnDH(reactionOf('R2').nu, 298.15, 'rigorous') / 1000;
  const direct = rxnDH({ S: -1, O2: -1.5, SO3: 1 }, 298.15, 'rigorous') / 1000;
  const levels = [{ label: `${nm('S')} + ${nm('O2')}`, h: 0 }, { label: nm('SO2'), h: a }, { label: nm('SO3'), h: direct }];
  const arrows = k === 0 ? [{ from: 0, to: 1, label: 'ΔH₁', v: a, q: 'heat' as Quantity }, { from: 1, to: 2, label: 'ΔH₂', v: b, q: 'heat' as Quantity }]
    : [{ from: 0, to: 2, label: 'ΔH', v: direct, q: 'heat' as Quantity }];
  return { ok: true, kind: 'hess', controls: [ctl('road', STOPS.hess.roads.map((r) => t(`pr.stop.road.${r}`)), k)],
    read: k === 0 ? [rd('heat', 'step1', a, 'kJ/mol', 1), rd('heat', 'step2', b, 'kJ/mol', 1), rd('heat', 'sum', a + b, 'kJ/mol', 1)] : [rd('heat', 'direct', direct, 'kJ/mol', 1)],
    scene: { kind: 'ladder', title: t('pr.axis.energy'), unit: 'kJ/mol', levels, arrows } };
}

/** "hx": hot flue gas and cold air in a counter-current exchanger (gas-gas U from the engine table); more area moves more heat, by less each time. */
function hxDemo(i: number): DemoOut {
  const s = STOPS.hx, k = idx(s.area, i < 0 ? 2 : i), A = s.area[k]!;
  const mx = makeMixture(['N2']), nh = [(s.hot.kmol * 1000) / 3600], nc = [(s.cold.kmol * 1000) / 3600];
  const Tm = (s.hot.T + s.cold.T) / 2 + C0;
  const Ch = cpFlow(mx, nh, Tm), Cc = cpFlow(mx, nc, Tm), Cmin = Math.min(Ch, Cc), Cmax = Math.max(Ch, Cc);
  const U = U_TABLE.gas_gas!.U;
  const one = (area: number) => { const eps = effCounter((U * area) / Cmin, Cmin / Cmax); const q = eps * Cmin * (s.hot.T - s.cold.T); return { q, th: s.hot.T - q / Ch, tc: s.cold.T + q / Cc }; };
  const r = one(A);
  const appr = Math.min(s.hot.T - r.tc, r.th - s.cold.T);
  return { ok: true, kind: 'hx', controls: [ctl('area', s.area.map((x) => `${x} m²`), k)],
    read: [rd('heat', 'moved', r.q / 1e6, 'MW', 2), rd('temp', 'hot_out', r.th, '°C', 0), rd('temp', 'cold_out', r.tc, '°C', 0), rd('temp', 'approach', appr, 'K', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.along'), min: 0, max: 1, unit: '', q: 'none' }, y: { label: t('pr.axis.T'), min: 0, max: 650, unit: '°C', q: 'temp' },
      series: [{ q: 'temp', label: t('pr.ser.hot'), pts: [[0, s.hot.T], [1, r.th]], arrow: true }, { q: 'temp', label: t('pr.ser.cold'), pts: [[1, s.cold.T], [0, r.tc]], arrow: true, dash: true }],
      points: [], bands: [] } };
}

/** "bomb": the same burning in a sealed bomb (constant volume) and an open burner (constant pressure): ΔU = ΔH - Δn(gas) R T. */
function bomb(i: number): DemoOut {
  const s = STOPS.bomb, k = idx(s.rx, i), key = s.rx[k]!;
  const NU: Record<string, Nu> = { R15: reactionOf('R15').nu, H2: { H2: -1, O2: -0.5, 'H2O(l)': 1 }, C2H6: { C2H6: -1, O2: -3.5, CO2: 2, 'H2O(l)': 3 }, R10: reactionOf('R10').nu };
  const nu = NU[key]!, T = 298.15;
  const dh = rxnDH(nu, T, 'rigorous') / 1000;
  const gas = (id: string): boolean => !id.endsWith('(l)') && id !== 'S' && id !== 'C';
  const dn = Object.entries(nu).filter(([id]) => gas(id)).reduce((a, [, v]) => a + v, 0);
  const du = dh - (dn * R * T) / 1000;
  return { ok: true, kind: 'bomb', controls: [ctl('reaction', s.rx.map((r) => sideText(NU[r]!, -1)), k)],
    read: [rd('heat', 'dh_open', dh, 'kJ/mol', 1), rd('amount', 'dn_gas', dn, 'mol', 1), rd('heat', 'du_sealed', du, 'kJ/mol', 1)],
    scene: { kind: 'ladder', title: t('pr.axis.energy'), unit: 'kJ/mol', levels: [{ label: sideText(nu, -1), h: 0 }, { label: `${sideText(nu, 1)}, ${t('pr.lvl.open')}`, h: dh }, { label: `${sideText(nu, 1)}, ${t('pr.lvl.sealed')}`, h: du }],
      arrows: [{ from: 0, to: 1, label: 'ΔH', v: dh, q: 'heat' }, { from: 0, to: 2, label: 'ΔU', v: du, q: 'heat', dash: true }] } };
}

/** "gibbs": steam reforming CH4 + H2O -> CO + 3 H2: ΔG = ΔH - TΔS from the engine's thermo, and the temperature where it turns negative. */
function gibbs(i: number): DemoOut {
  const s = STOPS.gibbs, k = idx(s.T, i < 0 ? 2 : i), TK = s.T[k]!, nu = reactionOf(s.rx).nu;
  const dg = (T: number) => rxnDG(nu, T, 'rigorous') / 1000;
  let lo = 300, hi = 1500;
  for (let it = 0; it < 80; it++) { const m = (lo + hi) / 2; if (dg(m) > 0) lo = m; else hi = m; }
  const Tx = (lo + hi) / 2;
  const pts: [number, number][] = []; for (let T = 400; T <= 1200; T += 25) pts.push([T, dg(T)]);
  return { ok: true, kind: 'gibbs', controls: [ctl('TK', s.T.map((x) => `${x} K`), k)],
    read: [rd('heat', 'dh', rxnDH(nu, TK, 'rigorous') / 1000, 'kJ/mol', 0), rd('heat', 'tds', (TK * rxnDS(nu, TK, 'rigorous')) / 1000, 'kJ/mol', 0), rd('heat', 'dg', dg(TK), 'kJ/mol', 0), rd('temp', 'turns', Tx, 'K', 0)],
    scene: { kind: 'xy', x: { label: t('pr.axis.TK'), min: 400, max: 1200, unit: 'K', q: 'temp' }, y: { label: t('pr.axis.dG'), min: -150, max: 150, unit: 'kJ/mol', q: 'heat' },
      series: [{ q: 'heat', label: 'ΔG', pts }], points: [{ x: TK, y: dg(TK), q: 'temp', label: `${TK} K` }], bands: [{ x0: Tx, x1: Tx, label: `${fmt(Tx)} K` }] } };
}

// ---- chapter 3: the demo converter, CO + 2 H2 <=> CH3OH ----
/** "equil": the ceiling of the demo converter against temperature at a chosen pressure; the slider puts the reactor on it. */
function equil(i: number, j: number): DemoOut {
  const s = STOPS.meoh, pk = idx(s.P, i < 0 ? 1 : i), tk = idx(s.T, j < 0 ? 2 : j), P = s.P[pk]!, T = s.T[tk]!, n0 = meohFeed();
  const p = meohAt(T, P, n0);
  if (p === null) return bad('equil');
  const series: Series[] = s.P.map((pp) => ({ q: 'eq' as Quantity, lq: 'pressure' as Quantity, label: `${pp} bar`, pts: meohCurve(pp, n0), dash: pp !== P }));
  return { ok: true, kind: 'equil', controls: [ctl('P', s.P.map((x) => `${x} bar`), pk), ctl('T', s.T.map((x) => `${x} °C`), tk)],
    read: [rd('temp', 'temp_reactor', T, '°C', 0), rd('pressure', 'pressure', P, 'bar', 0), rd('eq', 'conversion_eq', 100 * p.X, '%', 1)],
    scene: { kind: 'xy', ...meohAxes(), series, points: [{ x: T, y: 100 * p.X, q: 'eq', label: `${fmt(100 * p.X, 1)} %` }], bands: [] } };
}

/** "both": the demo converter at 50 bar and 240 °C started from either side (carbon monoxide and hydrogen, or the same atoms as methanol): one mixture at the end. */
function both(i: number): DemoOut {
  const k = idx(STOPS.both.side, i), P = STOPS.both.P, T = STOPS.both.T;
  const n0 = k === 0 ? [10, 20, 0, 0] : [0, 0, 10, 0];
  const r = solveEquilibrium({ species: MEOH_SP, n0, T: T + C0, P: P * 1e5, reactions: [MEOH], detail: 'rigorous', mode: 'isothermal' });
  if (!r.ok) return bad('both');
  const n = r.value.n, X = (10 - n[0]!) / 10;
  const box = (v: number[]) => ({ CO: v[0]!, H2: v[1]!, CH3OH: v[2]! });
  return { ok: true, kind: 'both', controls: [ctl('side', STOPS.both.side.map((f) => t(`pr.stop.side.${f}`)), k)],
    read: [rd('amount', 'end_of', n[0]!, 'kmol', 1, { sp: nm('CO') }), rd('amount', 'end_of', n[1]!, 'kmol', 1, { sp: nm('H2') }), rd('amount', 'end_of', n[2]!, 'kmol', 1, { sp: nm('CH3OH') }), rd('eq', 'conversion_of', 100 * X, '%', 1, { sp: nm('CO') })],
    scene: { kind: 'dots', arrow: '⇌', boxes: [{ label: t('pr.box.start'), dots: dots(box(n0), 1) }, { label: t('pr.box.end'), dots: dots(box(n), 1) }] } };
}

/** "partial": the demo converter's equilibrium gas at 250 °C: each gas's partial pressure is its mole fraction times the total (absolute) pressure. */
function partial(i: number): DemoOut {
  const s = STOPS.kp, pk = idx(s.P, i < 0 ? 1 : i), P = s.P[pk]!, p = meohAt(s.T, P, meohFeed());
  if (p === null) return bad('partial');
  const tot = p.n.reduce((a, b) => a + b, 0), pp = (k: number) => (P * p.n[k]!) / tot;
  return { ok: true, kind: 'partial', controls: [ctl('P', s.P.map((x) => `${x} bar`), pk)],
    read: [rd('pressure', 'p_abs', P, 'bar', 0), rd('pressure', 'p_gauge', P - 1.01325, 'bar', 1), rd('pressure', 'p_of', pp(0), 'bar', 1, { sp: nm('CO') }), rd('pressure', 'p_of', pp(1), 'bar', 1, { sp: nm('H2') }), rd('pressure', 'p_of', pp(2), 'bar', 1, { sp: nm('CH3OH') })],
    scene: { kind: 'bars', q: 'pressure', unit: 'bar', groups: [{ label: t('pr.bar.total'), segs: [0, 1, 2].map((k) => ({ sp: MEOH_SP[k]!, name: nm(MEOH_SP[k]!), v: pp(k) })), total: P }] } };
}

/** "inerts": the same converter at 50 bar and 240 °C with argon in the feed: the reactants thin out and the ceiling drops. */
function inerts(i: number): DemoOut {
  const s = STOPS.inerts, k = idx(s.pct, i), n0 = meohFeed(2, s.pct[k]!), p = meohAt(s.T, s.P, n0);
  if (p === null) return bad('inerts');
  const pts = s.pct.map((x) => { const q = meohAt(s.T, s.P, meohFeed(2, x)); return [x, q === null ? 0 : 100 * q.X] as [number, number]; });
  return { ok: true, kind: 'inerts', controls: [ctl('inert', s.pct.map((x) => `${x} %`), k)],
    read: [rd('eq', 'conversion_of', 100 * p.X, '%', 1, { sp: nm('CO') }), rd('amount', 'frac_out', 100 * p.y, '%', 1, { sp: nm('CH3OH') })],
    scene: { kind: 'xy', x: { label: t('pr.axis.inert'), min: 0, max: 40, unit: '%', q: 'amount' }, y: { label: t('pr.axis.X'), min: 0, max: 100, unit: '%', q: 'eq' },
      series: [{ q: 'eq', label: t('pr.ser.ceiling'), pts }], points: [{ x: s.pct[k]!, y: 100 * p.X, q: 'eq', label: `${fmt(100 * p.X, 1)} %` }], bands: [] } };
}

/** "excess": more hydrogen per carbon monoxide pushes the carbon monoxide further, and less of the hydrogen reacts. */
function excess(i: number): DemoOut {
  const s = STOPS.excess, k = idx(s.ratio, i < 0 ? 1 : i), r = s.ratio[k]!, n0 = meohFeed(r), p = meohAt(s.T, s.P, n0);
  if (p === null) return bad('excess');
  const xh = (n0[1]! - p.n[1]!) / n0[1]!;
  const pts = s.ratio.map((x) => { const q = meohAt(s.T, s.P, meohFeed(x)); return [x, q === null ? 0 : 100 * q.X] as [number, number]; });
  return { ok: true, kind: 'excess', controls: [ctl('ratio', s.ratio.map((x) => `${x}`), k)],
    read: [rd('eq', 'conversion_of', 100 * p.X, '%', 1, { sp: nm('CO') }), rd('eq', 'conversion_of', 100 * xh, '%', 1, { sp: nm('H2') })],
    scene: { kind: 'xy', x: { label: t('pr.axis.ratio'), min: 1, max: 4.5, unit: '', q: 'amount' }, y: { label: t('pr.axis.X'), min: 0, max: 100, unit: '%', q: 'eq' },
      series: [{ q: 'eq', label: t('pr.ser.co_conv'), pts }], points: [{ x: r, y: 100 * p.X, q: 'eq', label: `${fmt(100 * p.X, 1)} %` }], bands: [] } };
}

/** "bed": an insulated bed of the demo converter (the engine's own equilibrium stage, light-off included): the gas warms as it reacts and climbs a
 *  straight line until it meets the ceiling; below light-off nothing happens. */
function bed(i: number): DemoOut {
  const s = STOPS.bed, k = idx(s.tin, i < 0 ? 1 : i), tin = s.tin[k]!, n0 = [100, s.h2, 0, s.ar];
  const w = meohWin();
  const r = equilibriumStage({ n: n0, T: tin + C0, P: s.P * 1e5 }, { species: MEOH_SP, reactions: [MEOH], mode: 'adiabatic', Tmin: w.lo + C0, Tmax: w.hi + C0, detail: 'rigorous', key: 'CO' });
  if (!r.ok) return bad('bed');
  const tout = r.value.out.T - C0, X = r.value.info['X'] ?? 0;
  return { ok: true, kind: 'bed', controls: [ctl('tin', s.tin.map((x) => `${x} °C`), k)],
    read: [rd('temp', 'bed_in', tin, '°C', 0), rd('temp', 'bed_out', tout, '°C', 0), rd('eq', 'conversion_of', 100 * X, '%', 1, { sp: nm('CO') })],
    scene: { kind: 'xy', x: { label: t('pr.axis.T'), min: 150, max: 400, unit: '°C', q: 'temp' }, y: { label: t('pr.axis.X'), min: 0, max: 100, unit: '%', q: 'eq' },
      series: [{ q: 'eq', label: t('pr.ser.ceiling'), pts: meohCurve(s.P, n0, 150, 400) }, { q: 'temp', label: t('pr.ser.bed_line'), pts: [[tin, 0], [tout, 100 * X]], arrow: true }],
      points: [{ x: tout, y: 100 * X, q: 'temp', label: `${fmt(tout)} °C` }], bands: [{ x0: 150, x1: w.lo, label: t('pr.band.asleep') }, { x0: w.hi, x1: 400, label: t('pr.band.sinter') }] } };
}

/** "kp": the demo converter's gas at equilibrium at 250 °C and three pressures: the partial pressures change, K worked out from them does not. */
function kp(i: number): DemoOut {
  const s = STOPS.kp, pk = idx(s.P, i < 0 ? 1 : i), P = s.P[pk]!, p = meohAt(s.T, P, meohFeed());
  if (p === null) return bad('kp');
  const tot = p.n.reduce((a, b) => a + b, 0), pp = (k: number) => (P * p.n[k]!) / tot;
  const kFromP = pp(2) / (pp(0) * pp(1) * pp(1));
  const kEng = Keq(reactionOf(MEOH).nu, s.T + C0, 'rigorous');
  return { ok: true, kind: 'kp', controls: [ctl('P', s.P.map((x) => `${x} bar`), pk)],
    read: [rd('pressure', 'p_of', pp(0), 'bar', 2, { sp: nm('CO') }), rd('pressure', 'p_of', pp(1), 'bar', 2, { sp: nm('H2') }), rd('pressure', 'p_of', pp(2), 'bar', 2, { sp: nm('CH3OH') }),
      rd('eq', 'kp_from_p', kFromP * 1e4, '× 10⁻⁴ bar⁻²', 2), rd('eq', 'kp_table', kEng * 1e4, '× 10⁻⁴ bar⁻²', 2)],
    scene: { kind: 'bars', q: 'pressure', unit: 'bar', groups: [{ label: t('pr.bar.total'), segs: [0, 1, 2].map((k) => ({ sp: MEOH_SP[k]!, name: nm(MEOH_SP[k]!), v: pp(k) })), total: P }] } };
}

function bad(kind: string): DemoOut {
  return { ok: false, kind, controls: [], read: [], scene: { kind: 'bars', q: 'amount', unit: '', groups: [] }, reason: 'pr.err.solve' };
}

export const DEMOS: Record<string, (i: number, j: number) => DemoOut> = {
  night: (i) => night(i), moles, recipe, air: (i) => air(i), atoms: (i) => atoms(i), limiting: (i) => limiting(i),
  heat, duty: (i) => duty(i), flame: (i) => flame(i), hess: (i) => hess(i), hx: (i) => hxDemo(i), bomb: (i) => bomb(i), gibbs: (i) => gibbs(i),
  equil, both: (i) => both(i), partial: (i) => partial(i), inerts: (i) => inerts(i), excess: (i) => excess(i), bed: (i) => bed(i), kp: (i) => kp(i),
};

/** One demo at a stop (i, j are control stop indices; -1 = the default). Unknown kinds answer ok: false. */
export function demo(kind: string, i = -1, j = -1): DemoOut {
  const f = DEMOS[kind];
  if (f === undefined) return { ...bad(kind), reason: 'pr.err.unknown' };
  return f(Number.isFinite(i) ? i : -1, Number.isFinite(j) ? j : -1);
}
