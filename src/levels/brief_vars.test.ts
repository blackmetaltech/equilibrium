import { describe, it, expect } from 'vitest';
import { LEVELS } from '../levels';

describe('Works map briefs (bug 161)', () => {
  it('no level brief shown on the map still holds a {placeholder}', () => {
    const bad = LEVELS.filter((l) => /\{[A-Za-z0-9_]+\}/.test(l.brief)).map((l) => `${l.id}: ${l.brief.slice(0, 80)}`);
    expect(bad).toEqual([]);
  });
});
