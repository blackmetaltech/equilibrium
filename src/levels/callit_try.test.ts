// Bug 136: which run does a Call-it grade? The first successful commission of each try (the engine freezes the truth then; a Retry restarts the level and
// keeps the answer, so the new try is graded on its own first run). The L02 text said "your first run", which read as the very first run ever.
import { describe, expect, it } from 'vitest';
import { t } from '../i18n';

describe('Call-it text says which run is graded', () => {
  it('L02: the star line and the given line say "the first run of each try", and that a Retry keeps the answer', () => {
    expect(t('lv.L02.star.3')).toMatch(/first run of each try/);
    expect(t('lv.L02.callit.given')).toMatch(/first run of each try/);
    expect(t('lv.L02.callit.given')).toMatch(/Retry keeps your answer/);
  });
});
