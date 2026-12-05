// Bug 173 (L08): the temperature-cross message ran past the intercom's three lines and ended in "...". A line the intercom shows must fit.
import { describe, expect, it } from 'vitest';
import { t } from '../i18n';

describe('intercom-length failure lines (bug 173)', () => {
  it('fail.TEMPERATURE_CROSS fits three intercom lines with the unit named (<= 120 characters)', () => {
    const msg = t('fail.TEMPERATURE_CROSS', { unit: 'E-103' });
    expect(msg).toContain('E-103');
    expect(msg.length).toBeLessThanOrEqual(120);
  });
});
