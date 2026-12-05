// Career text bugs from the 11-29 audit (BUGS.md 73, 83): a card names its plant, a repeated incident is counted not restacked.
import { describe, expect, it } from 'vitest';
import { careerOf, decisionView, incidentView } from './career';
import { CareerError, MONTHS, advance, decide, initCareer, pendingDecision, pendingIncident, type Career } from '../sim/career/model';
import { carefulDecisions, type Decision } from '../sim/career/policy';

const tryDo = (c: Career, d: Decision): void => { try { decide(c, d[0], ...d.slice(1)); } catch (e) { if (!(e instanceof CareerError)) throw e; } };

/** Every incident the careful player meets in one career: the card text when it first waits for an answer. */
function incidentsOf(seed: number): { month: number; view: Record<string, unknown> }[] {
  const c = initCareer(seed, 'engineer'), out: { month: number; view: Record<string, unknown> }[] = [];
  let lastM = -1;
  for (let g = 0; g < MONTHS && c.ending === ''; g++) {
    const p = pendingIncident(c);
    if (p !== null && p.m !== lastM) { out.push({ month: p.m, view: incidentView(c)! }); lastM = p.m; }
    for (const d of carefulDecisions(c)) tryDo(c, d);
    advance(c, 1);
  }
  return out;
}

describe('bug 83: the same incident again is one card that says how many times', () => {
  it('the first card says nothing about repeats; each later card carries its count and the title says so', () => {
    let seed = 0, found: { month: number; view: Record<string, unknown> }[] = [];
    for (const s of [1, 2, 3, 4, 5, 6, 7, 8]) { const l = incidentsOf(s); if (l.length >= 2) { seed = s; found = l; break; } }
    expect(found.length, 'a seed with a repeated incident').toBeGreaterThanOrEqual(2);
    expect(found[0]!.view.occurrence, `seed ${seed} first`).toBe(1);
    expect(String(found[0]!.view.title)).not.toMatch(/number \d/);
    found.slice(1).forEach((f, i) => {
      expect(f.view.occurrence).toBe(i + 2);
      expect(String(f.view.title)).toContain(`number ${i + 2} this career`);
    });
  });
});

describe('bug 73: a yearly decision card names the plant it acts on', () => {
  it('every kind of card that acts on one plant carries its name, and the answered card keeps the chosen option\'s own lines', () => {
    const kinds = new Set<string>();
    for (const seed of [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) {
      const c = initCareer(seed, 'engineer');
      for (let g = 0; g < MONTHS && c.ending === ''; g++) {
        const d = pendingDecision(c);
        if (d !== null) {
          const pend: any = decisionView(c, d);
          if (d.plant !== '') {
            expect(pend.plantName, `${d.kind} card names its plant`).toMatch(/^(Ammonia|Sulfuric acid|Methanol|Ethanol)$/);
            expect(pend.heading, `${d.kind} heading`).toContain(pend.plantName);
          } else expect(pend.plantName).toBe('');
          const pick = kinds.size % 2;
          decide(c, 'answer', pick);
          const ans: any = decisionView(c, c.decisions![c.decisions!.length - 1]!), chosen = ans.options.filter((o: any) => o.chosen);
          expect(chosen.length).toBe(1);
          expect(chosen[0].index).toBe(pick);
          expect(chosen[0].text).toBe(pend.options[pick].text);
          kinds.add(d.kind);
        }
        advance(c, 1);
      }
    }
    expect(kinds.size, 'kinds seen').toBeGreaterThanOrEqual(5);
  });
});

describe('bug 85: the gas-price warning says what to do and names the plants whose rate dial it is about', () => {
  it('a stop on a gas rise carries whyKind "gas", the gas-burning plants, and a text that points at the rate dials', async () => {
    const { Env } = await import('@core/kit'); const { GAME } = await import('../game'); const { SPEC_BY_ID, SPECS } = await import('./registry'); const { CAREER } = await import('./career');
    if (!SPECS.includes(CAREER)) { SPECS.push(CAREER); (SPEC_BY_ID as Record<string, typeof CAREER>)[CAREER.id] = CAREER; }
    const { advanceToDecision, ackWarning } = await import('../sim/career/model');
    let hit: any = null;
    for (const seed of [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]) {
      const e = new Env(GAME); e.reset({ seed, level: 'CAREER', mode: 'engineer' });
      for (let g = 0; g < 40 && hit === null; g++) {
        const c = careerOf(e.state)!;
        if (c.ending !== '') break;
        if (pendingDecision(c) !== null) decide(c, 'answer', 1);
        if ((c.stopped ?? []).length > 0) ackWarning(c);
        try { advanceToDecision(c); } catch (err) { if (!(err instanceof CareerError)) throw err; ackWarning(c); continue; }
        const d = (e.engine.q('levelView') as any).dashboard;
        if (d.whyKind === 'gas') { hit = d; }
      }
      if (hit !== null) break;
    }
    expect(hit, 'a gas stop on some seed').not.toBeNull();
    if (String(hit.whyNote).includes('is up')) {
      expect(hit.gasPlants).toEqual(['nh3', 'meoh', 'etoh']);
      expect(hit.whyNote).toContain('Rate dials');
    }
  });
});
