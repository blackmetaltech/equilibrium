// Bug 171 (L08): the shift goal read "FAIL ... (30 of 30 min)". By rule the shift is only held when the other goals hold at its end (heldGoals); the text now says so.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../game';
import { OPT_AREA, pinchBuild } from './l08';

const play = (area: number): any => {
  const e = new Env(GAME); e.reset({ seed: 1003, level: 'L08', mode: 'learner' });
  for (const a of pinchBuild(area)) e.step(a);
  for (let k = 0; k < 40 && e.state.shift && e.state.shift.ended === ''; k++) e.step({ name: 'tick', args: [60] } as any);
  expect(e.state.shift!.ended).toBe('time');
  return (e.engine.q('levelInfo') as any).goals.find((g: any) => g.key === 'shift');
};
describe('L08 shift goal wording (bug 171)', () => {
  it('a full-length shift with a failed goal above is not met and says why (not a bare "30 of 30")', () => {
    const g = play(50);
    expect(g.met).toBe(false);
    expect(g.text).toMatch(/30 of 30/);
    expect(g.text).toMatch(/another goal|goal above/i);
  });
  it('a full-length shift with every goal met stays met and carries no excuse', () => {
    const g = play(OPT_AREA);
    expect(g.met).toBe(true);
    expect(g.text).not.toMatch(/another goal|goal above/i);
  });
});
