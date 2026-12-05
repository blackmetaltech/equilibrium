// Bug 179 (hand play 8, L24): the Call it names its method (heat made = heat removed, the curves touch) in the notebook, and says where the numbers are;
// the coach line follows the checklist: one step for the feed, then one for the coolant (it used to give both in one line, a step behind the rows).
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../game';
import type { EqState } from '../state';
import { L24, L24_RECIPE as R } from './l24';
import { buildGuideOf } from './build_guide';

const K = 273.15;
const mk = (): Env<EqState> => { const e = new Env(GAME); e.reset({ seed: 1003, level: 'L24', mode: 'learner' }); return e; };
const info = (e: Env<EqState>): any => e.engine.q('levelInfo');
const act = (e: Env<EqState>, name: string, args: unknown[] = []): void => { e.step({ name, args } as any); };
const guideNext = (e: Env<EqState>): string => { const rows = buildGuideOf(e.state, L24)!; const i = rows.findIndex((r) => !r.done); return i < 0 ? '' : rows[i]!.id; };

describe('L24 bug 179', () => {
  it('the notebook names the method for the call and where the numbers are', () => {
    const notes = (info(mk()).note as string[]).join(' ');
    expect(notes).toMatch(/heat made = heat removed/);
    expect(notes).toMatch(/touch/);
    expect(notes).toMatch(/under the Call it row/);
  });
  it('the coach follows the checklist: feed first, then coolant', () => {
    const e = mk();
    act(e, 'setParam', ['I-106', 'setpoint', 125 + K]); act(e, 'setParam', ['R-104', 'orifice', 'T']); act(e, 'commission'); act(e, 'startShift', ['shift']);
    expect(guideNext(e)).toBe('feed');
    expect(info(e).coach.text).toContain(`feed knob to ${R.feedKmolH} kmol/h`);
    expect(info(e).coach.text).not.toContain(`coolant to ${R.warmC} °C`);
    act(e, 'setpoint', ['F-101', 'flow', R.feedKmolH / 3.6]);
    expect(guideNext(e)).toBe('warm');
    expect(info(e).coach.text).toContain(`coolant to ${R.warmC} °C`);
    expect(info(e).coach.text).not.toContain('feed knob to');
  });
});
