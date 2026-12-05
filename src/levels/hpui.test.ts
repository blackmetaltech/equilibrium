// Hand play 12-06: a brief's flask rules are short enough to read whole on the notebook page (L38's second flask was cut at the page's edge).
import { describe, expect, it } from 'vitest';
import { en } from '../locales/en';

describe('L38 flask rules', () => {
  it('each rule is short (at most 60 characters), so the flask row stays three lines high', () => {
    for (const i of [1, 2, 3]) expect(String(en[`lv.L38.star.${i}`]).length).toBeLessThanOrEqual(60);
  });
});

// Hand play 12-06 (u22.png): the shell speaks a coach line again only when its key changes; a checklist line keeps the coach step while the row moves on,
// so the line carries the row it names and the shell keys on it.
import { Env } from '@core/kit';
import { GAME } from '../game';
import type { EqState } from '../state';
import { dcdaBuild } from './l25';

describe('the coach line names the checklist row it is on', () => {
  it('L25: the row changes with every part placed, and the line carries it', () => {
    const e = new Env(GAME); e.reset({ seed: 1003, level: 'L25', mode: 'learner' }); const env = e as Env<EqState>;
    const li = (): any => env.engine.q('levelInfo');
    expect(li().coach.row).toBe('Place Packed bed 1');
    const parts = dcdaBuild().filter((a) => a.name === 'placeUnit');
    const rows = new Set<string>();
    for (const a of parts.slice(0, 8)) { env.step(a); const g = (li().buildGuide as { done: boolean; text: string }[]).find((x) => !x.done)!; expect(li().coach.row).toBe(g.text); rows.add(li().coach.row); }
    expect(rows.size).toBeGreaterThanOrEqual(6);
  });
});
