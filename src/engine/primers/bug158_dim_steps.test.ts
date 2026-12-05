// Bug 158 (hand play 3): on a primer's steps before the live demo the chips are dimmed and ignore clicks (primer_card.gd: live = step >= demoAt),
// so those steps must not tell the player to use them ("Predict, then flip the chips" on hess step 2).
import { describe, expect, it } from 'vitest';
import { en } from '../../locales/en';
import { CARDS } from './cards';

describe('dimmed primer steps do not ask for the controls (bug 158)', () => {
  it('no step before demoAt says to flip, press, pick or drag the chips', () => {
    const bad: string[] = [];
    for (const c of CARDS) {
      const at = c.demoAt ?? c.steps - 1;
      for (let s = 0; s < at; s++) {
        const txt = String((en as Record<string, string>)[`pr.${c.id}.s${s + 1}`] ?? '');
        if (/\b(flip|press|pick|drag|tap|turn)\b[^.]*\b(chip|chips|slider|dial|key|keys)\b/i.test(txt)) bad.push(`${c.id}.s${s + 1}: ${txt}`);
      }
    }
    expect(bad).toEqual([]);
  });
});
