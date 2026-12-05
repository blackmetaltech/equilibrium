// The shared kit of the concept-primer demos (demos.ts: chapters 0-3, demos_ch47.ts: chapters 4-7): the answer shape, the quantity keys and the small helpers.
import { SPECIES } from '../../data/species';
import { solveEquilibrium } from '../../sim/chem/equilibrium';
import { t } from '../../i18n';
import { speciesName } from '../solved';

/** amount (mol, kmol, mole fraction), mass (kg), temp (deg C, K), heat (kJ/mol, MW), pressure (bar), eq (conversion and the ceiling), rate (rate constants, half-life: how fast), money (USD). */
export type Quantity = 'amount' | 'mass' | 'temp' | 'heat' | 'pressure' | 'eq' | 'rate' | 'money';
/** `words`: a yes/no readout prints words[v] (v is 0 or 1) in place of the number. */
export interface Readout { q: Quantity; label: string; v: number; unit: string; dp: number; words?: [string, string] }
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

export const R = 8.314462618;
export const C0 = 273.15;
export const M = (id: string): number => SPECIES[id]!.M;   // g/mol = kg/kmol
export const nm = (id: string): string => speciesName(id);
export const rd = (q: Quantity, key: string, v: number, unit: string, dp: number, vars: Record<string, string | number> = {}): Readout => ({ q, label: t(`pr.read.${key}`, vars), v, unit, dp });
export const ctl = (id: string, stops: (string | number)[], at: number): Control => ({ id, label: t(`pr.ctl.${id}`), stops: stops.map(String), at: Math.max(0, Math.min(stops.length - 1, Math.trunc(at) || 0)) });
export const pick = <T>(xs: readonly T[], i: number): T => xs[Math.max(0, Math.min(xs.length - 1, Math.trunc(i) || 0))]!;
export const idx = (xs: readonly unknown[], i: number): number => Math.max(0, Math.min(xs.length - 1, Math.trunc(i) || 0));
export const fmt = (x: number, dp = 0): string => x.toFixed(dp);
/** Dots for a box: one dot per `per` kmol, at least one when there is any. */
export const dots = (n: Record<string, number>, per: number): Dot[] => Object.entries(n).filter(([, v]) => v > 1e-9).map(([sp, v]) => ({ sp, name: nm(sp), n: Math.max(1, Math.round(v / per)) }));

export function bad(kind: string): DemoOut {
  return { ok: false, kind, controls: [], read: [], scene: { kind: 'bars', q: 'amount', unit: '', groups: [] }, reason: 'pr.err.solve' };
}

// ---- the demo converter (chapters 3 to 5): CO + 2 H2 <=> CH3OH, R3, with argon as the inert ----
export const MEOH = 'R3';
export const MEOH_SP = ['CO', 'H2', 'CH3OH', 'Ar'];
/** The demo converter's feed per 100 kmol/h of CO: H2 at `ratio` per CO, inert as `inertPct` % of the whole feed. */
export function meohFeed(ratio = 2, inertPct = 0): number[] {
  const co = 100, h2 = ratio * co, ar = inertPct > 0 ? ((co + h2) * inertPct) / (100 - inertPct) : 0;
  return [co, h2, 0, ar];
}
export function meohAt(TC: number, Pbar: number, n0: number[]): { X: number; y: number; n: number[]; K: number } | null {
  const r = solveEquilibrium({ species: MEOH_SP, n0, T: TC + C0, P: Pbar * 1e5, reactions: [MEOH], detail: 'rigorous', mode: 'isothermal' });
  if (!r.ok) return null;
  const n = r.value.n, tot = n.reduce((a, b) => a + b, 0);
  return { X: (n0[0]! - n[0]!) / n0[0]!, y: n[2]! / tot, n, K: r.value.K[0]! };
}
