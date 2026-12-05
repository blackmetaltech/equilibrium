// The blueprint query (pass 2 of the 0.14 look): the parts of the current level's own solution plant that are not placed yet, with where the solver
// puts them, so the holo-table can show the plant to build as a faint outline. Read-only: the level's solver (its expert persona) is asked once for
// its actions on the level's opening state and only its placeUnit actions are kept; the engine state is never changed. Deterministic (fixed seed).
import { Rng, type QueryFn } from '@core/kit';
import { specOf } from '../../levels/registry';
import type { EqState } from '../../state';
import { PREFIX } from '../actions/design';

export interface BlueprintPart { type: string; x: number; y: number; rot: number }

const cache = new Map<string, BlueprintPart[]>();
const linkCache = new Map<string, BlueprintLink[]>();

/** One stream of the solver's plant: each end is a solver part (index into solverPlacements) or a unit the level placed (its id). */
export interface BlueprintLink { a: number | string; b: number | string }

/** The solver's placements for a level, asked on the given (opening) state. Empty when the solver has none or needs more than a first look. */
export function solverPlacements(s: Readonly<EqState>): BlueprintPart[] {
  const spec = specOf(s);
  if (spec === undefined || s.level === null) return [];
  const hit = cache.get(s.level);
  if (hit !== undefined) return hit;
  let out: BlueprintPart[] = [];
  let links: BlueprintLink[] = [];
  try {
    const agent = spec.solver(1) as unknown as (st: Readonly<EqState>, ctx: unknown) => { name: string; args: unknown[] }[];
    const ctx = { rng: new Rng(1), legal: () => [] };
    const acts = agent(structuredClone(s) as EqState, ctx) ?? [];
    out = acts.filter((a) => a.name === 'placeUnit' && typeof a.args[0] === 'string')
      .map((a) => ({ type: String(a.args[0]), x: Number(a.args[1]), y: Number(a.args[2]), rot: Number(a.args[3] ?? 0) }))
      .filter((p) => Number.isFinite(p.x) && Number.isFinite(p.y));
    links = solverLinks(s, acts);
  } catch {
    out = [];
    links = [];
  }
  cache.set(s.level, out);
  linkCache.set(s.level, links);
  return out;
}

/** The ids the solver's parts get, as placeUnit names them (prefix-(100 + nextId), or the id a placeUnit asks for when it is free), and its connects as
 *  pairs of those parts or of units already on the plot. Mirrors design.ts nextName / takeName; a connect to an id that is neither is left out. */
function solverLinks(s: Readonly<EqState>, acts: { name: string; args: unknown[] }[]): BlueprintLink[] {
  const ids = new Map<string, number>();
  const have = new Set(s.flowsheet.units.map((u) => u.id));
  let next = s.flowsheet.nextId; let k = 0;
  for (const a of acts) {
    if (a.name !== 'placeUnit' || typeof a.args[0] !== 'string') continue;
    const p = PREFIX[a.args[0]] ?? 'U';
    const want = a.args[4]; const m = typeof want === 'string' ? /^([A-Z]+)-(\d+)$/.exec(want) : null;
    let id: string;
    if (m && m[1] === p && Number(m[2]) >= 101 && !have.has(want as string) && ![...ids.keys()].includes(want as string)) { next = Math.max(next, Number(m[2]) - 99); id = want as string; }
    else id = `${p}-${100 + next++}`;
    ids.set(id, k++);
  }
  const end = (id: unknown): number | string | undefined => (typeof id !== 'string' ? undefined : ids.has(id) ? ids.get(id) : have.has(id) ? id : undefined);
  const out: BlueprintLink[] = [];
  for (const a of acts) {
    if (a.name !== 'connect') continue;
    const ea = end(a.args[0]); const eb = end(a.args[2]);
    if (ea !== undefined && eb !== undefined && ea !== eb) out.push({ a: ea, b: eb });
  }
  return out;
}

/** blueprintLinks(): the solver plant's streams ({a, b}: a solver part's index in `parts`, or a placed unit's id), with every solver part, placed or not. */
const blueprintLinks: QueryFn<EqState> = (s) => {
  if (s.phase !== 'design' || s.level === null) return { parts: [], links: [] };
  const parts = solverPlacements(s);
  return { parts, links: linkCache.get(s.level) ?? [] };
};

/** blueprint(): the solver's parts not yet matched by a placed unit of the same type (one placed unit covers one part, in solver order). */
const blueprint: QueryFn<EqState> = (s) => {
  if (s.phase !== 'design') return [];
  const have = new Map<string, number>();
  for (const u of s.flowsheet.units) have.set(u.type, (have.get(u.type) ?? 0) + 1);
  const out: BlueprintPart[] = [];
  for (const p of solverPlacements(s)) {
    const n = have.get(p.type) ?? 0;
    if (n > 0) have.set(p.type, n - 1); else out.push(p);
  }
  return out;
};

export const blueprintQueries: Record<string, QueryFn<EqState>> = { blueprint, blueprintLinks };
