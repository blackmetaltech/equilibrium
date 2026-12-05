// Bug 158: the year 1 turnaround card never says incident cost "falls from 0 to 0 MUSD": with no incident cost either way the sentence leaves the clause out.
import { describe, expect, it } from 'vitest';
import '../locales/en';
import { CAREER, decisionView } from './career';
import { SPEC_BY_ID, SPECS } from './registry';
import { CareerError, DEC_KINDS, ackWarning, advanceToDecision, initCareer, pendingDecision } from '../sim/career/model';

if (!SPECS.includes(CAREER)) { SPECS.push(CAREER); (SPEC_BY_ID as Record<string, typeof CAREER>)[CAREER.id] = CAREER; }

describe('turnaround card text (bug 158)', () => {
  it('has no "from 0 to 0" clause on any seed', () => {
    let met = 0;
    for (let seed = 1; seed <= 40; seed++) {
      const c = initCareer(seed, 'engineer'); for (let i = 0; i < 6 && pendingDecision(c) === null; i++) { try { if ((c.stopped ?? []).length > 0) ackWarning(c); advanceToDecision(c); } catch (e) { if (!(e instanceof CareerError)) throw e; } }
      const d = pendingDecision(c);
      if (d === null || d.kind !== 'turnaround' || !DEC_KINDS.includes(d.kind)) continue;
      const v: any = decisionView(c, d);
      expect(v.options[0].text, `seed ${seed}`).not.toMatch(/falls from 0 to 0/);
      if (String(v.options[0].text).includes('No incident cost is expected')) met++;
    }
    expect(met).toBeGreaterThan(0);
  });
});
