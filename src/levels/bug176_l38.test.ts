// Bug 176 (L38, and L35-L37 the same way): the budget goal on the card said "Stay within the budget of 6,000,000 USD (spent 0 USD)", the generic equipment text,
// although the L38 budget is lost margin plus crane hire; the level's own line (lv.L38.goal.budget) was never used. Also: a wrong call is graded on its own and
// does not stop a plan that fits the window and the budget from passing.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../game';
import type { EqState } from '../state';
import { L38_REF_ORDER, L38_START_ORDER } from './l38';

const run = (call: number): any => {
  const e = new Env(GAME); e.reset({ seed: 1003, level: 'L38', mode: 'engineer' });
  const lact = (...a: unknown[]): void => { e.step({ name: 'levelAct', args: a } as any); };
  e.step({ name: 'callIt', args: [call] } as any);
  const cur = L38_START_ORDER.slice();
  for (let i = 0; i < L38_REF_ORDER.length; i++) { const k = cur.indexOf(L38_REF_ORDER[i]!); if (k !== i) { lact('move', k, i); const [x] = cur.splice(k, 1); cur.splice(i, 0, x!); } }
  lact('setCrane', 1); e.step({ name: 'commission' } as any);
  return e.engine.q('resultCard');
};

describe('L38 budget goal text (bug 176)', () => {
  it('says lost margin plus crane hire, not equipment spent', () => {
    const c = run(5);
    const g = c.goals.find((x: any) => x.key === 'budget');
    expect(g.text).toMatch(/Lost margin plus crane hire at most 6,000,000 USD/);
    expect(g.text).not.toMatch(/spent/);
  });
  it('a wrong call is a FAIL line on its own; the plan still passes', () => {
    const c = run(5);
    expect(c.callIt.ok).toBe(false); expect(c.won).toBe(true);
  });
});
