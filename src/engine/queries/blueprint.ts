// The blueprint query (pass 2 of the 0.14 look): the parts of the current level's own solution plant that are not placed yet, with where the solver
// puts them, so the holo-table can show the plant to build as a faint outline. Read-only: the level's solver (its expert persona) is asked once for
// its actions on the level's opening state and only its placeUnit actions are kept; the engine state is never changed. Deterministic (fixed seed).
import { Rng, type QueryFn } from '@core/kit';
import { specOf } from '../../levels/registry';
import type { EqState } from '../../state';

export interface BlueprintPart { type: string; x: number; y: number; rot: number }

const cache = new Map<string, BlueprintPart[]>();

/** The solver's placements for a level, asked on the given (opening) state. Empty when the solver has none or needs more than a first look. */
export function solverPlacements(s: Readonly<EqState>): BlueprintPart[] {
  const spec = specOf(s);
  if (spec === undefined || s.level === null) return [];
  const hit = cache.get(s.level);
  if (hit !== undefined) return hit;
  let out: BlueprintPart[] = [];
  try {
    const agent = spec.solver(1) as unknown as (st: Readonly<EqState>, ctx: unknown) => { name: string; args: unknown[] }[];
    const ctx = { rng: new Rng(1), legal: () => [] };
    const acts = agent(structuredClone(s) as EqState, ctx) ?? [];
    out = acts.filter((a) => a.name === 'placeUnit' && typeof a.args[0] === 'string')
      .map((a) => ({ type: String(a.args[0]), x: Number(a.args[1]), y: Number(a.args[2]), rot: Number(a.args[3] ?? 0) }))
      .filter((p) => Number.isFinite(p.x) && Number.isFinite(p.y));
  } catch {
    out = [];
  }
  cache.set(s.level, out);
  return out;
}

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

export const blueprintQueries: Record<string, QueryFn<EqState>> = { blueprint };
