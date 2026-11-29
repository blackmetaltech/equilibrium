// Shared reads of the Chemical Library gas stages (LIB_DME, LIB_CYCLOHEXANE, LIB_ETHYLBENZENE, LIB_PROPYLENE, LIB_ETHYLENE, LIB_ISOBUTENE): what the
// feeds bring, what reaches the product tank and what the reactors report. Every number comes from the solved plant (s.solved); nothing is typed.
import type { Action } from '@core/kit';
import type { EqState } from '../state';
import { flowOf, inStream, toKmolH, unitsOfType } from './util';

type S = Readonly<EqState>;
export const toC = (K: number): number => K - 273.15;
export const fromC = (c: number): number => c + 273.15;

/** kmol/h of a species brought in by all feeds. */
export function fedKmolH(s: S, sp: string): number {
  const i = s.species.indexOf(sp);
  let a = 0;
  for (const u of unitsOfType(s, 'feed')) { const fd = s.feeds[u.id]; if (fd) a += fd.flow * (fd.x[i] ?? 0); }
  return toKmolH(a);
}

/** The stream into the (first) product tank of a solved plant, or undefined. */
export function tankStream(s: S): ReturnType<typeof inStream> {
  if (s.solved === null || !s.solved.ok) return undefined;
  const tank = unitsOfType(s, 'product')[0];
  return tank === undefined ? undefined : inStream(s, tank.id);
}

/** kmol/h of a species in a stream. */
export const kmolH = (s: S, st: NonNullable<ReturnType<typeof inStream>>, sp: string): number => toKmolH(flowOf(s, st, sp));

/** Reactor reads over every unit of `type`: hottest and coldest outlet T (deg C), lowest and highest outlet P (bar), summed duty (MW), inlet T (deg C). */
export function reactorReads(s: S, type = 'eq_reactor'): { tHot: number; tCold: number; tInHot: number; pLow: number; pHigh: number; dutyMW: number; n: number; active: number } {
  const out = { tHot: -Infinity, tCold: Infinity, tInHot: -Infinity, pLow: Infinity, pHigh: -Infinity, dutyMW: 0, n: 0, active: 0 };
  if (s.solved === null || !s.solved.ok) return out;
  for (const u of unitsOfType(s, type)) {
    const r = s.solved.units[u.id];
    const info = r?.info ?? {};
    if (info.T_out === undefined) continue;
    out.n++;
    out.tHot = Math.max(out.tHot, toC(info.T_out)); out.tCold = Math.min(out.tCold, toC(info.T_out));
    if (info.T_in !== undefined) out.tInHot = Math.max(out.tInHot, toC(info.T_in));
    out.dutyMW += (info.Q ?? 0) / 1e6;
    if (info.active === 1) out.active++;
    const st = inStream(s, u.id);                                       // reactor pressure: inlet less its dP (equilibriumStage)
    if (st !== undefined) {
      const P = (st.P - (typeof u.params.dP === 'number' ? u.params.dP : 0)) / 1e5;
      out.pLow = Math.min(out.pLow, P); out.pHigh = Math.max(out.pHigh, P);
    }
  }
  return out;
}

/** feed(s) -> [mixer] -> reactor -> tank, the build every one-reactor Library stage shares. `feeds` are the pre-placed feed ids; the placed units take
 *  ids from `firstId` on in placement order (one feed: R, T; two feeds: M, R, T). `pre` runs first (feed edits), `post` just before commissioning. */
export function oneReactorBuild(feeds: string[], firstId: number, pre: Action[] = [], post: Action[] = []): Action[] {
  const a: Action[] = [...pre];
  let n = firstId;
  const id = (p: string): string => `${p}-${n++}`;
  if (feeds.length === 1) {
    const R = id('R'), T = id('T');
    a.push({ name: 'placeUnit', args: ['eq_reactor', 8, 0, 0] }, { name: 'placeUnit', args: ['product', 14, 0, 0] },
      { name: 'connect', args: [feeds[0]!, 'out', R, 'in'] }, { name: 'connect', args: [R, 'out', T, 'in'] });
  } else {
    const M = id('M'), R = id('R'), T = id('T');
    a.push({ name: 'placeUnit', args: ['mixer', 4, 2, 0] }, { name: 'placeUnit', args: ['eq_reactor', 8, 0, 0] }, { name: 'placeUnit', args: ['product', 14, 0, 0] },
      { name: 'connect', args: [feeds[0]!, 'out', M, 'in1'] }, { name: 'connect', args: [feeds[1]!, 'out', M, 'in2'] },
      { name: 'connect', args: [M, 'out', R, 'in'] }, { name: 'connect', args: [R, 'out', T, 'in'] });
  }
  a.push(...post, { name: 'commission' });
  return a;
}
