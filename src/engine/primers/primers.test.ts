// Concept primers: the card table, the text rules, the demos at every stop, the gate's order, and no demo number equal to a stage's answer.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../../game';
import { en } from '../../locales/en';
import { SPECS, SPEC_BY_ID } from '../../levels/registry';
import type { EqState } from '../../state';
import { CARDS, CARD_BY_ID, MAX_FULL_CARDS, PRIMER_CHAPTERS, cardsOfStage, dueCards, offerPlan, ownPlan } from './cards';
import { DEMOS, STOPS47, STOPS810, demo } from './demos';
import { DEFS, gasMul, initCareer } from '../../sim/career/model';
import { DEVS } from '../../sim/ops/hazop';
import { SCENARIOS } from '../../sim/control/cstr';
import { ORIFICE_MM2 } from '../../data/vle';
import { Engine } from '@core/kit';

const ORDER = SPECS.map((s) => s.id);
const firstStage = (id: string): number => Math.min(...CARD_BY_ID[id]!.stages.map((s) => ORDER.indexOf(s)).filter((i) => i >= 0));
const campaignFirst = (id: string): number => { const c = CARD_BY_ID[id]!.stages.filter((s) => !s.startsWith('LIB_')).map((s) => ORDER.indexOf(s)); return c.length ? Math.min(...c) : Infinity; };
/** A unit's family (kmol and kmol/h are the same kind of number; so are kg and kg/h). */
const family = (u: string, key = ''): string => (/rise|delta/.test(key) ? 'dT' : u.replace(/\/h$/, '').replace(/^t$/, 'kg').replace(/^(°C|K)$/, 'T').trim());   // a temperature rise (K) is not a temperature level (°C or K)
/** Every stop of a demo: the first control's stops crossed with the second's. */
function allStops(kind: string): [number, number][] {
  const d = demo(kind), a = d.controls[0]?.stops.length ?? 1, b = d.controls[1]?.stops.length ?? 1, out: [number, number][] = [];
  for (let i = 0; i < a; i++) for (let j = 0; j < b; j++) out.push([d.controls.length > 0 ? i : -1, d.controls.length > 1 ? j : -1]);
  return out;
}

describe('primer cards: the table', () => {
  it('every card has a title, its steps, a known demo and stages that exist', () => {
    for (const c of CARDS) {
      expect(en[`pr.${c.id}.title`], c.id).toBeTypeOf('string');
      for (let i = 1; i <= c.steps; i++) expect(en[`pr.${c.id}.s${i}`], `${c.id} s${i}`).toBeTypeOf('string');
      expect(en[`pr.${c.id}.s${c.steps + 1}`], `${c.id} has no step past ${c.steps}`).toBeUndefined();
      expect(c.steps).toBeGreaterThanOrEqual(2); expect(c.steps).toBeLessThanOrEqual(4);
      expect(DEMOS[c.demo], `${c.id} demo ${c.demo}`).toBeTypeOf('function');
      for (const st of c.stages) expect(SPEC_BY_ID[st], `${c.id} stage ${st}`).toBeDefined();
      for (const n of c.needs) expect(CARD_BY_ID[n], `${c.id} needs ${n}`).toBeDefined();
    }
  });
  it('foundations first: a card needs only cards that come before it in the table, and in play order', () => {
    CARDS.forEach((c, i) => {
      for (const n of c.needs) {
        expect(CARDS.findIndex((x) => x.id === n), `${c.id} needs ${n}`).toBeLessThan(i);
        expect(campaignFirst(n), `${n} opens in the campaign no later than ${c.id}`).toBeLessThanOrEqual(campaignFirst(c.id));
      }
    });
  });
  it('the table is in play order (a card never sits before one whose first stage is earlier)', () => {
    for (let i = 1; i < CARDS.length; i++) expect(firstStage(CARDS[i]!.id), CARDS[i]!.id).toBeGreaterThanOrEqual(firstStage(CARDS[i - 1]!.id));
  });
  it('every stage of a chapter with cards is covered, and the chapter list is honest', () => {
    for (const ch of PRIMER_CHAPTERS) {
      const st = SPECS.filter((s) => s.chapter === ch);
      expect(st.length, `chapter ${ch} has stages`).toBeGreaterThan(0);
      const covered = st.filter((s) => cardsOfStage(s.id).length > 0);
      expect(covered.map((s) => s.id), `chapter ${ch}: every stage brings at least one card`).toEqual(st.map((s) => s.id));
    }
    for (const c of CARDS) expect(PRIMER_CHAPTERS, `${c.id}'s chapter is listed`).toContain(c.chapter);
    for (const s of SPECS.filter((x) => x.id.startsWith('LIB_'))) expect(cardsOfStage(s.id).length, `${s.id} has cards`).toBeGreaterThan(0);
  });
});

describe('primer cards: the gate', () => {
  it('a fresh save sees a stage’s cards and every card they need, foundations first, each once', () => {
    for (const s of SPECS) {
      const due = dueCards(s.id, []);
      expect(new Set(due).size, s.id).toBe(due.length);
      for (const id of cardsOfStage(s.id)) expect(due, `${s.id} shows ${id}`).toContain(id);
      due.forEach((id, i) => { for (const n of CARD_BY_ID[id]!.needs) expect(due.indexOf(n), `${s.id}: ${n} before ${id}`).toBeLessThan(i); });
    }
  });
  it('played in order, every campaign stage shows only its own cards', () => {
    const seen: string[] = [];
    for (const s of SPECS.filter((x) => !x.id.startsWith('LIB_'))) {
      const due = dueCards(s.id, seen);
      expect(due, s.id).toEqual(cardsOfStage(s.id).filter((id) => !seen.includes(id)));
      seen.push(...due);
    }
  });
  it('a card already seen is not shown again; a stage with nothing new shows nothing', () => {
    expect(dueCards('L01', ['moles', 'recipe'])).toEqual([]);
    expect(dueCards('L29', ['feedback'])).toEqual([]);   // L29's own card, once seen, is not shown again
    expect(dueCards('L29', [])).toEqual(['feedback']);   // chapter 8 has cards now (it had none before the 0.14 cards)
  });
});

describe('primer cards: the offer (no card wall)', () => {
  it('every owed card is offered exactly once, as a card or as a basics row; at most two cards; foundations first in each part', () => {
    for (const s of SPECS) {
      const due = dueCards(s.id, []), p = offerPlan(s.id, []);
      expect(p.cards.length, s.id).toBeLessThanOrEqual(MAX_FULL_CARDS);
      expect([...p.cards, ...p.basics].sort(), `${s.id}: offered = owed`).toEqual([...due].sort());
      expect(new Set([...p.cards, ...p.basics]).size, s.id).toBe(due.length);
      for (const part of [p.cards, p.basics]) expect(part, `${s.id}: play order`).toEqual(due.filter((id) => part.includes(id)));
    }
  });
  it('a stage that owes one or two cards shows them all in full and has no basics screen', () => {
    for (const s of SPECS) if (dueCards(s.id, []).length <= MAX_FULL_CARDS) expect(offerPlan(s.id, [])).toEqual({ cards: dueCards(s.id, []), basics: [] });
  });
  it('the campaign in order: every stage offers only its own cards, with a basics screen only where it owns three (L10)', () => {
    const seen: string[] = [];
    const wall: string[] = [];
    for (const s of SPECS.filter((x) => !x.id.startsWith('LIB_'))) {
      const p = offerPlan(s.id, seen);
      expect(p.cards.length, s.id).toBeLessThanOrEqual(MAX_FULL_CARDS);
      expect([...p.basics, ...p.cards].every((id) => cardsOfStage(s.id).includes(id)), `${s.id} offers only its own cards`).toBe(true);
      if (p.basics.length > 0) wall.push(s.id);
      seen.push(...p.basics, ...p.cards);
    }
    expect(wall).toEqual(['L10']);
  });
  it('a stage’s own newest cards open in full, the older ones go to the basics screen', () => {
    expect(offerPlan('L10', ['night', 'moles', 'recipe', 'air', 'heat'])).toEqual({ cards: ['partial', 'shift'], basics: ['ceiling'] });
    expect(offerPlan('LIB_PROPYLENE', [])).toEqual({ cards: ['shift', 'bed'], basics: ['night', 'moles', 'recipe', 'air', 'heat', 'duty', 'flame', 'ceiling', 'partial'] });
    expect(offerPlan('LIB_ETHYL_ACETATE', []).cards).toEqual(['shift', 'excess']);
  });
  it('opening a stage’s own cards again follows the same rule: at most two in full, the older one as a basics row', () => {
    for (const s of SPECS) { const p = ownPlan(s.id); expect(p.cards.length, s.id).toBeLessThanOrEqual(MAX_FULL_CARDS); expect([...p.basics, ...p.cards].sort(), s.id).toEqual([...cardsOfStage(s.id)].sort()); }
    expect(ownPlan('L10')).toEqual({ cards: ['partial', 'shift'], basics: ['ceiling'] });
    expect(ownPlan('L05')).toEqual({ cards: ['heat', 'duty'], basics: [] });
  });
  it('a card already offered is not offered again', () => {
    expect(offerPlan('L10', ['night', 'moles', 'recipe', 'air', 'heat', 'ceiling', 'partial', 'shift'])).toEqual({ cards: [], basics: [] });
  });
  it('every card has a one-line summary: short, plain, no digits, ends with a full stop', () => {
    for (const c of CARDS) {
      const v = en[`pr.${c.id}.sum`];
      expect(v, c.id).toBeTypeOf('string');
      expect(v!.length, `${c.id} summary is one short line`).toBeLessThanOrEqual(70);
      expect(/[0-9!]/.test(v!), c.id).toBe(false);
      expect(/\breal\s+\w+/i.test(v!), c.id).toBe(false);
      expect(v!.endsWith('.'), c.id).toBe(true);
    }
  });
});

describe('primer cards: the guess-first question', () => {
  it('every card has one short plain question for its demo step: sentence case, ends with a question mark, no digits', () => {
    for (const c of CARDS) {
      const v = en[`pr.${c.id}.q`];
      expect(v, c.id).toBeTypeOf('string');
      expect(v!.length, `${c.id}: one line`).toBeLessThanOrEqual(90);
      expect(v![0], c.id).toBe(v![0]!.toUpperCase());
      expect(v!.endsWith('?'), c.id).toBe(true);
      expect(/[0-9!]/.test(v!), c.id).toBe(false);
      expect(/\breal\s+\w+|switch(es)? on|switch(es)? off/i.test(v!), `${c.id}: no "real X", no "switches on"`).toBe(false);
    }
  });
  it('the engine’s demo gives each question the answer the card teaches', () => {
    const v = (kind: string, i: number, r: number, j = -1): number => demo(kind, i, j).read[r]!.v;
    expect(v('night', 2, 1)).toBeGreaterThan(v('night', 0, 1));                       // a cooler converter: the ceiling goes up
    expect(v('moles', 0, 2)).toBeGreaterThan(v('moles', 4, 2));                       // the same mass: hydrogen is far more kilomoles than carbon dioxide
    for (const [i] of allStops('recipe')) expect(v('recipe', i, 1)).not.toBeCloseTo(v('recipe', i, 0), 6);   // moles out are never the moles in
    expect(v('air', 4, 2)).toBeLessThan(v('air', 0, 2));                              // more excess air: less CO2 in the gas out
    expect(v('atoms', 4, 1)).toBe(Math.max(...allStops('atoms').map(([i]) => v('atoms', i, 1))));   // butane makes the most water
    expect(v('limiting', 4, 2)).toBeCloseTo(v('limiting', 2, 2), 6);                  // past the limit, more oxygen makes no more product
    expect(allStops('heat').some(([i]) => v('heat', i, 0) > 0)).toBe(true);           // not all four give off heat
    expect(v('duty', 3, 3)).toBeGreaterThan(v('duty', 0, 3));                         // cooler gas out: more steam
    expect(v('flame', 4, 1)).toBeLessThan(v('flame', 0, 1));                          // more excess air: a cooler flame
    expect(v('hess', 0, 2)).toBeCloseTo(v('hess', 1, 0), 6);                          // one step or two: the same total
    const q = allStops('hx').map(([i]) => v('hx', i, 0)), area = [25, 50, 100, 200, 400];
    for (let k = 2; k < q.length; k++) expect((q[k]! - q[k - 1]!) / (area[k]! - area[k - 1]!)).toBeLessThan((q[k - 1]! - q[k - 2]!) / (area[k - 1]! - area[k - 2]!));   // each extra m2 moves less
    for (const [i] of allStops('bomb')) { const dn = v('bomb', i, 1); if (dn < 0) expect(v('bomb', i, 2)).toBeGreaterThan(v('bomb', i, 0)); }   // gas moles fall: the bomb gives off less heat
    expect(v('gibbs', 5, 2)).toBeLessThan(v('gibbs', 0, 2));                          // hotter: ΔG falls
    expect(v('both', 0, 3)).toBeCloseTo(v('both', 1, 3), 6);                          // either start, the same mixture
    expect(v('partial', 2, 4)).toBeGreaterThan(v('partial', 0, 4));                   // more pressure: more methanol partial pressure
    expect(v('equil', 1, 2, 5)).toBeLessThan(v('equil', 1, 2, 0));                    // hotter, the same pressure: the ceiling goes down
    expect(v('inerts', 3, 0)).toBeLessThan(v('inerts', 0, 0));                        // more argon: less conversion
    expect(v('excess', 3, 0)).toBeGreaterThan(v('excess', 0, 0));                     // more hydrogen: more CO conversion
    expect(v('kp', 2, 3)).toBeCloseTo(v('kp', 0, 3), 6);                              // Kp does not move with pressure
    expect(v('bed', 0, 2)).toBe(0);                                                   // below light-off nothing reacts
    expect(demo('bed', -1, -1).read[2]!.v, 'bed: the first picture is gas just below light-off, nothing reacts (bug 151)').toBe(0);
  });
  it('chapters four to seven: the engine’s demo gives each question the answer the card teaches', () => {
    const v = (kind: string, i: number, r: number, j = -1): number => demo(kind, i, j).read[r]!.v;
    expect(v('rate', 0, 3)).toBeGreaterThan(v('rate', 2, 3));                         // a hotter bed: a lower ceiling
    expect(v('rate', 0, 2)).toBeLessThan(v('rate', 0, 3));                            // a short bed of catalyst is far from its ceiling
    const first = demo('rate', -1, -1);                                               // bug 151: the first picture is the one the question asks about
    expect(first.read[1]!.v, 'rate: the first picture is the shortest bed').toBe(STOPS47.rate.W[0]);
    expect(first.read[4]!.v, 'rate: the shortest bed is far below its ceiling (the card says far below)').toBeLessThan(35);
    expect(v('arrh', 4, 1)).toBeGreaterThan(10 * v('arrh', 0, 1));                    // hotter: k climbs a lot, not a little
    expect(v('cat', 3, 3)).toBeCloseTo(v('cat', 0, 3), 6);                            // a better catalyst: the same ceiling
    expect(v('cat', 3, 2)).toBeGreaterThan(v('cat', 0, 2));                           // ...reached sooner
    expect(v('halflife', 3, 2)).toBeLessThan(v('halflife', 0, 2));                    // warmer: a shorter half-life
    expect(v('recycle', 2, 3)).toBeGreaterThan(v('recycle', 0, 3));                   // less per pass: a bigger recycle
    expect(v('purge', 0, 1)).toBeGreaterThan(v('purge', 3, 1));                       // a smaller purge: more argon in the loop
    expect(v('condense', 0, 3, 1)).toBeLessThan(v('condense', 3, 3, 1));              // a colder drum: less product left in the gas
    const tube = demo('tube', 1); expect(tube.read[1]!.v).toBeGreaterThan(tube.read[3]!.v);   // the hottest gas is inside the tube, not at the outlet
    expect(tube.read[2]!.v).toBeLessThan(STOPS47.tube.W / 2);                         // ...in the first half of the catalyst
    expect(v('sn', 2, 4, 0)).toBeGreaterThan(v('sn', 2, 4, 2));                       // more CO2 at the same hydrogen: SN falls
    expect(v('column', 3, 2)).toBeLessThan(v('column', 0, 2));                        // nearer the azeotrope: volatility falls toward one
    expect(Math.max(...STOPS47.column.xD)).toBeLessThan(v('column', 0, 3));           // every top the demo reaches is below the wall
    expect(v('runaway', 0, 1)).toBe(3); expect(v('runaway', 3, 1)).toBe(1);           // the curve and the line cross three times, then once
    expect(v('perton', 2, 1)).toBeLessThan(v('perton', 1, 1) / 9);                    // ten times less left: about ten times less lost
    expect(v('flammable', 3, 1, 0)).toBeLessThan(v('flammable', 0, 1, 0));            // hotter: the lower limit falls
    expect(v('flammable', 3, 2, 0)).toBeGreaterThan(v('flammable', 0, 2, 0));         // ...and the upper limit rises: a wider range
    expect(v('relief', 0, 3)).toBeGreaterThan(v('relief', 0, 2));                     // a valve too small: past the set pressure
    expect(v('relief', 3, 3)).toBeCloseTo(v('relief', 3, 2), 6);                      // a big valve: held at the set pressure
    expect(v('reformer', 1, 2, 1)).toBeGreaterThan(v('reformer', 0, 2, 1));           // more steam: more methane converted
  });
  it('chapters eight to ten and the Career: the engine’s demo gives each question the answer the card teaches', () => {
    const v = (kind: string, i: number, r: number, j = -1): number => demo(kind, i, j).read[r]!.v;
    const fb = STOPS810.feedback, step = fb.q1 - fb.q0;
    fb.kc.forEach((kc, i) => { expect(v('feedback', i, 1, 0)).toBeCloseTo(step / kc, 1); expect(v('feedback', i, 1, 1)).toBeLessThan(0.15 * v('feedback', i, 1, 0)); expect(v('feedback', i, 3, 0)).toBeCloseTo(fb.q1, 0); });   // P-only: step / Kc; with the integral: nearly none; the valve ends at the new inflow either way
    expect(v('tuning', 0, 0, 1)).toBeCloseTo(v('tuning', 2, 0, 1), 6);                // a bigger bump: the same gain
    expect(Math.abs(v('tuning', 1, 0, 1) / STOPS810.tuning.proc.K - 1)).toBeLessThan(0.05);   // and it is the plant's gain
    expect(Math.abs(v('tuning', 1, 2, 1) - STOPS810.tuning.proc.theta)).toBeLessThan(1.5);    // the dead time is read from the trace
    expect(v('tuning', 1, 3, 3)).toBeLessThan(v('tuning', 1, 3, 0));                  // a larger lambda: a lower controller gain
    STOPS810.ratio.leader.forEach((l, j) => STOPS810.ratio.ratio.forEach((r, i) => { expect(v('ratio', i, 4, j)).toBeCloseTo(r, 6); expect(v('ratio', i, 3, j)).toBeCloseTo((r * STOPS810.ratio.nominal) / l, 6); }));   // the ratio station holds the mix; the fixed flow drifts with the leader
    expect(v('cascade', 1, 0)).toBeLessThan(0.2 * v('cascade', 0, 0));               // the cascade: a far smaller error in the sag
    expect(v('cascade', 1, 1)).toBeLessThan(10); expect(v('cascade', 0, 1)).toBeGreaterThan(20);   // the valve moves within seconds, against a wait of tens of seconds
    expect(v('vote', 1, 2)).toBeGreaterThan(v('vote', 3, 2));                         // one of two trips for nothing more often than two of three
    expect(v('vote', 3, 3)).toBe(0); expect(v('vote', 0, 3)).toBeGreaterThan(0);      // two of three misses nothing here; one of one can miss with a stuck sensor
    expect(v('hazop', 0, 0)).toBe(30);                                                // five guide words over six parameters
    expect(v('hazop', 0, 2)).toBe(DEVS.length); expect(v('hazop', 0, 3)).toBe(30 - DEVS.length);
    expect(DEVS.length).toBeLessThan(30);                                             // only part of the table means something
    expect([0, 1, 2, 3, 4].reduce((a, i) => a + v('hazop', i, 1), 0)).toBe(DEVS.length);   // every meaningful pair sits under one guide word
    expect(v('inerting', 0, 0)).toBeGreaterThan(3 * v('inerting', 0, 1));             // hydrogen into air: oxygen several times the limit
    expect(v('inerting', 1, 0)).toBeLessThan(v('inerting', 1, 1) / 5);                // after the purge: far below it
    expect(v('inerting', 0, 3)).toBe(1); expect(v('inerting', 1, 3)).toBe(0);
    expect(v('gastest', 0, 0)).toBeGreaterThan(v('gastest', 0, 1));                   // drained only: gas left over the limit
    expect(v('gastest', 1, 0)).toBeLessThan(v('gastest', 1, 1));                      // purged: under it
    expect(v('gastest', 0, 2)).toBe(0); expect(v('gastest', 1, 2)).toBe(1); expect(v('gastest', 2, 2)).toBe(0);   // the test fails, passes, and was skipped
    [1, 2, 3, 4].forEach((m) => expect(v('balance', m, 4)).toBe(m));                  // the flagged meter is the biased one, at every stop
    expect([v('balance', 1, 3), v('balance', 2, 3), v('balance', 3, 3), v('balance', 4, 3)]).toEqual([1, 2, 2, 1]);   // an end meter opens one balance, a middle meter two
    expect(v('balance', 0, 3)).toBe(0);
    expect(v('critical', 0, 1, 0)).toBeGreaterThan(v('critical', 0, 0, 0) + 2);       // one crane, base crew: well over the critical path
    expect(v('critical', 1, 1, 1)).toBe(v('critical', 1, 0, 1));                      // two cranes and more crew reach the path
    expect(v('critical', 1, 1, 0)).toBeGreaterThan(v('critical', 1, 0, 0));           // a second crane alone does not
    expect(v('pump', 0, 3)).toBeLessThan(v('pump', 2, 3));                            // a smaller pipe: less flow
    expect(v('pump', 0, 2)).toBeGreaterThan(v('pump', 2, 2));                         // ...at a higher head
    const c0 = initCareer(7, 'standard');
    expect(v('margin', 2, 2, 2) - v('margin', 2, 2, 1)).toBeCloseTo(-3 * DEFS.meoh.gasGJ * gasMul(c0, 'meoh'), 6);   // three dollars on gas: tens of dollars off the tonne
    expect(v('margin', 3, 4, 1)).toBeLessThan(v('margin', 0, 4, 1));                  // a higher rate: less fixed cost per tonne
    expect(v('margin', 3, 5, 1)).toBeGreaterThan(v('margin', 0, 5, 1));               // ...and a better month
    expect(v('upkeep', 1, 4, 0)).toBeLessThan(v('upkeep', 1, 4, 1) / 2);              // inspections kept: the risk stays far lower
    expect(v('upkeep', 0, 1, 0)).toBeGreaterThan(v('upkeep', 2, 1, 0));               // a shorter cycle: more output on average
    expect(v('upkeep', 0, 3, 0)).toBeGreaterThan(v('upkeep', 2, 3, 0));               // ...at more catalyst a year
  });
  it('the retrofitted questions (chapters 0 to 7, the vote and the Career): the engine’s demo gives each its answer in a size or a reason', () => {
    const v = (kind: string, i: number, r: number, j = -1): number => demo(kind, i, j).read[r]!.v;
    expect(v('night', 2, 1) - v('night', 0, 1)).toBeGreaterThan(20);                  // the ceiling moves by tens of points across the inlets
    expect(v('moles', 0, 2) / v('moles', 4, 2)).toBeGreaterThan(10); expect(v('moles', 0, 2) / v('moles', 4, 2)).toBeLessThan(40);   // about twenty times the molecules
    for (const [i] of allStops('recipe')) expect(v('recipe', i, 1)).toBeLessThan(v('recipe', i, 0));   // fewer molecules out, the same mass
    expect(Math.min(...allStops('heat').map(([i]) => v('heat', i, 0)))).toBe(v('heat', 1, 0));          // methane burning gives off the most per mole
    expect(v('duty', 3, 3) / v('duty', 0, 3)).toBeGreaterThan(2); expect(v('duty', 3, 3) / v('duty', 0, 3)).toBeLessThan(4);   // about three times the steam
    expect(v('flame', 0, 1) - v('flame', 4, 1)).toBeGreaterThan(1000);                // about a thousand degrees across the excess air
    for (const [i] of allStops('bomb')) expect(Math.abs(v('bomb', i, 2) - v('bomb', i, 0)) / Math.abs(v('bomb', i, 0))).toBeLessThan(0.02);   // sealed and open within two percent
    expect(v('gibbs', 0, 3)).toBeGreaterThan(800); expect(v('gibbs', 0, 3)).toBeLessThan(1000);   // ΔG crosses zero near nine hundred kelvin
    expect(v('partial', 1, 4) / v('partial', 0, 4)).toBeGreaterThan(3); expect(v('partial', 1, 4) / v('partial', 0, 4)).toBeLessThan(6);   // twice the pressure, about four times the partial pressure
    const dT = Math.abs(v('equil', 1, 2, 5) - v('equil', 1, 2, 0)), dP = Math.abs(v('equil', 2, 2, 2) - v('equil', 0, 2, 2));
    expect(dT).toBeGreaterThan(dP);                                                   // over its range the temperature moves the ceiling more than the pressure does
    expect(v('inerts', 0, 0) - v('inerts', 3, 0)).toBeGreaterThan(15);                // the most argon costs over fifteen points
    expect(v('rate', 0, 4, 0)).toBeLessThan(50);                                      // the shortest bed reaches under half its ceiling
    for (const [i] of allStops('arrh')) { expect(v('arrh', i, 2)).toBeGreaterThan(1.8); expect(v('arrh', i, 2)).toBeLessThan(3); }   // twenty degrees: about twice
    expect(v('cat', 2, 4)).toBeLessThan(0.2 * 400); expect(v('cat', 0, 4)).toBeCloseTo(400, 0);   // a better catalyst: a bed far shorter for the same conversion
    for (let k = 1; k < 4; k++) { const r = v('halflife', k - 1, 2) / v('halflife', k, 2); expect(r).toBeGreaterThan(2); expect(r).toBeLessThan(4); }   // each ten degrees: about three times
    for (const [i] of allStops('recycle')) expect(v('recycle', i, 4)).toBeCloseTo(100, 6);   // only product leaves: overall is whole at every stop
    expect(v('condense', 3, 3, 1) / v('condense', 0, 3, 1)).toBeGreaterThan(10); expect(v('condense', 3, 3, 1) / v('condense', 0, 3, 1)).toBeLessThan(40);   // about twenty times
    expect(v('perton', 2, 1)).toBeLessThan(1); expect(v('perton', 1, 1)).toBeGreaterThan(1);   // the third conversion is the first under one kilogram per tonne
    expect(v('flammable', 0, 3, 0)).toBe(15);                                         // the leanest fuel share
    expect(v('flammable', 1, 1, 0)).toBeGreaterThan(15); expect(v('flammable', 2, 1, 0)).toBeLessThan(15);   // outside at a hundred degrees, inside at two hundred
    expect(v('reformer', 2, 2, 1) - v('reformer', 1, 2, 1)).toBeGreaterThan(5); expect(v('reformer', 2, 2, 1) - v('reformer', 1, 2, 1)).toBeLessThan(15);   // two to three steam to carbon: about ten points
    // carbon risk (the engine's Boudouard activity of the exit gas): too little steam marks it at the 720 and 780 exits, not at 830 and 900; two steam to carbon and more never does
    expect(demo('reformer', 0, 0).read[4]!.v).toBe(1); for (let j = 0; j < 4; j++) { expect(demo('reformer', 1, j).read[4]!.v).toBe(0); expect(demo('reformer', 2, j).read[4]!.v).toBe(0); }
    expect(demo('reformer', 0, 1).read[4]!.v).toBe(1); expect(demo('reformer', 0, 2).read[4]!.v).toBe(0); expect(demo('reformer', 0, 3).read[4]!.v).toBe(0); expect(demo('reformer', 0, 0).read[4]!.words).toEqual(['no', 'yes']);
    // the Career, the vote, the ratio, the lambda stops and the units
    expect(v('ratio', 0, 3, 1) / v('ratio', 0, 4, 1)).toBeCloseTo(STOPS810.ratio.nominal / 45, 6);   // the leader falls by a quarter: a fixed follower runs a third rich
    expect(STOPS810.ratio.leader).toContain(0.75 * STOPS810.ratio.nominal);
    expect(v('vote', 0, 2)).toBe(v('vote', 1, 2)); expect(v('vote', 2, 2)).toBe(v('vote', 3, 2));   // one of one and one of two tie; two of two and two of three tie
    expect(v('vote', 3, 2)).toBe(SCENARIOS.find((x) => x.id === 'cooling_upset')!.perYear);          // what two of three still trips for is the one cooling upset
    expect(v('vote', 1, 2)).toBeGreaterThan(3 * v('vote', 3, 2));                     // far more often with only one sensor needed
    expect(v('upkeep', 0, 2, 0)).toBeGreaterThan(v('upkeep', 2, 2, 0));               // a shorter cycle costs more turnaround days a year
    expect(demo('gastest', 0).read.slice(0, 2).map((r) => r.unit)).toEqual(['% LEL', '% LEL']);
    expect(STOPS810.tuning.lam[0]).toBe(1);                                           // lambda starts at one dead time
    expect(STOPS47.halflife.tEnd).toBeGreaterThan(65.8);                              // the axis holds the slowest half-life
  });
  it('the engine hands the question and the two keys to the card', () => {
    const e = new Engine(GAME);
    const all = e.q('primers') as { cards: { id: string; question: string }[]; ui: Record<string, string> };
    expect(all.cards.every((c) => c.question.length > 0 && !c.question.startsWith('pr.'))).toBe(true);
    expect(all.ui['guess']).toBe('Guess first');
    expect(all.ui['show']).toBe('Show');
  });
});

describe('primer cards: the card fits its job', () => {
  it("L25's card (SO2 per tonne of acid) names SO2 and the acid, not CO", () => {
    const text = Object.entries(en).filter(([k]) => k.startsWith('pr.perton.') || k === 'pr.read.left_per_t' || k === 'pr.axis.perton').map(([, x]) => String(x)).join(' ');
    expect(text).toMatch(/SO₂/); expect(text).toMatch(/acid/);
    expect(text).not.toMatch(/\bCO\b|CO₂/);
  });
});

describe('primer cards: text rules', () => {
  const steps = Object.entries(en).filter(([k]) => /^pr\.\w+\.s\d$/.test(k));
  it('steps have no digits (numbers come from the demo), no exclamation marks, no "real X", no sarcasm markers', () => {
    for (const [k, v] of steps) {
      expect(/[0-9]/.test(v), `${k} has a digit: ${v}`).toBe(false);
      expect(v.includes('!'), k).toBe(false);
      expect(/\breal\s+\w+/i.test(v), `${k}: "real X"`).toBe(false);
      expect(v.length, `${k} is short`).toBeLessThanOrEqual(230);
    }
  });
  it('titles are sentence case and short', () => {
    for (const c of CARDS) {
      const tt = en[`pr.${c.id}.title`]!;
      expect(tt.length).toBeLessThanOrEqual(40);
      expect(tt[0], c.id).toBe(tt[0]!.toUpperCase());
      const words = tt.split(/\s+/).slice(1).filter((w) => /^[A-Z][a-z]+$/.test(w) && !['Hess’s', 'Le', 'Chatelier’s', 'Gibbs'].includes(w));
      expect(words, `${c.id}: "${tt}" is sentence case`).toEqual([]);
    }
  });
  it('a formula only where the card says so, never in the first step', () => {
    for (const c of CARDS) expect(/[=×÷]/.test(en[`pr.${c.id}.s1`]!), `${c.id} s1`).toBe(false);
  });
});

describe('primer cards: the verdict comes after the guess', () => {
  it('every card (all 48): one step names the misconception, the question asks for a size or a reason, and “what you saw” gives the verdict after the first press', () => {
    for (const c of CARDS) {
      const steps = Array.from({ length: c.steps }, (_, i) => en[`pr.${c.id}.s${i + 1}`]!);
      expect(steps.filter((x) => /You may think/.test(x)).length, `${c.id}: exactly one step starts the misconception with "You may think"`).toBe(1);
      expect(/\b(up or down|higher or lower|rise or fall|go up|go down)\b/i.test(en[`pr.${c.id}.q`]!), `${c.id}: the question is not an up/down guess`).toBe(false);
      const saw = en[`pr.${c.id}.saw`];
      expect(saw, `${c.id} has a "saw" sentence`).toBeTypeOf('string');
      expect(/[0-9!]/.test(saw!), `${c.id}: no digits in "saw"`).toBe(false);
      expect(/\breal\s+\w+/i.test(saw!), `${c.id}: no "real X" in "saw"`).toBe(false);
      expect(saw!.length, `${c.id}: "saw" is short`).toBeLessThanOrEqual(260);
      for (const [i, st] of steps.entries()) expect(st.includes(saw!.slice(0, 40)), `${c.id} s${i + 1} does not repeat the verdict`).toBe(false);
    }
  });
  it('the question is a size or a reason: no yes/no pair of directions, and the steps before the demo never say what the question asks', () => {
    for (const c of CARDS) {
      expect(/\b(more or less|longer or shorter|wider or narrower|hotter or cooler|grow or shrink|rises? or falls?)\b/i.test(en[`pr.${c.id}.q`]!), `${c.id}: not a two-way direction guess`).toBe(false);
      const before = Array.from({ length: c.steps - 1 }, (_, i) => en[`pr.${c.id}.s${i + 1}`]!);
      for (const st of before) expect(/\b(so a cooler flame|ceiling is lower when hotter|widens the range|climbs steeply|all the feed ends up|add up to the same total|same mixture)\b/i.test(st), `${c.id}: a step before the demo gives the verdict`).toBe(false);
    }
  });
});

describe('primer demos', () => {
  it('every demo answers at every stop with finite readouts, labelled, with a unit and a quantity', () => {
    for (const kind of Object.keys(DEMOS)) {
      for (const [i, j] of allStops(kind)) {
        const d = demo(kind, i, j);
        expect(d.ok, `${kind} ${i},${j}: ${d.reason ?? ''}`).toBe(true);
        expect(d.read.length).toBeGreaterThan(0);
        for (const r of d.read) {
          expect(Number.isFinite(r.v), `${kind} ${r.label}`).toBe(true);
          expect(r.label.startsWith('pr.'), `${kind}: label key ${r.label} has text`).toBe(false);
          expect(['amount', 'mass', 'temp', 'heat', 'pressure', 'eq', 'rate', 'money']).toContain(r.q);
        }
        for (const c of d.controls) expect(c.label.startsWith('pr.'), `${kind} control ${c.id}`).toBe(false);
      }
    }
  });
  it('the physics holds: mass in = mass out, K from the gas = K from the tables, both sides meet, more area moves more heat', () => {
    for (const [i, j] of allStops('recipe')) { const r = demo('recipe', i, j).read; expect(r[2]!.v).toBeCloseTo(r[3]!.v, 6); }
    for (const [i] of allStops('kp')) { const r = demo('kp', i).read; expect(r[3]!.v).toBeCloseTo(r[4]!.v, 6); }
    const a = demo('both', 0).read, b = demo('both', 1).read;
    a.forEach((x, k) => expect(x.v).toBeCloseTo(b[k]!.v, 4));
    const q = allStops('hx').map(([i]) => demo('hx', i).read[0]!.v);
    for (let k = 1; k < q.length; k++) { expect(q[k]!).toBeGreaterThan(q[k - 1]!); if (k > 1) expect(q[k]! - q[k - 1]!).toBeLessThan((q[k - 1]! - q[k - 2]!) * 2.01); }
    const f = allStops('flame').map(([i]) => demo('flame', i).read[1]!.v);
    for (let k = 1; k < f.length; k++) expect(f[k]!).toBeLessThan(f[k - 1]!);
    const e = allStops('equil').filter(([, j]) => j === 2).map(([i, j]) => demo('equil', i, j).read[2]!.v);
    for (let k = 1; k < e.length; k++) expect(e[k]!).toBeGreaterThan(e[k - 1]!);   // fewer molecules: higher pressure, higher ceiling
    expect(demo('bed', 0).read[2]!.v).toBe(0);   // below light-off the catalyst is asleep
  });
  it('chapters four to seven: the physics holds (Arrhenius from two points, balances, vapour pressure over pressure, SN, area, equilibrium)', () => {
    const R = 8.314462618, rd = (kind: string, i: number, j = -1): number[] => demo(kind, i, j).read.map((x) => x.v);
    // Arrhenius: one Ea from every pair, and the ratio matches the law
    const ea = allStops('arrh').map(([i]) => rd('arrh', i)[3]!);
    for (const e of ea) expect(e).toBeCloseTo(ea[0]!, 3);
    const T = STOPS47.arrh.T;
    allStops('arrh').forEach(([i]) => { const want = Math.exp((ea[0]! * 1000) / R * (1 / (STOPS47.arrh.T0 + 273.15) - 1 / (T[i]! + 273.15))); expect(Math.abs(rd('arrh', i)[1]! / want - 1)).toBeLessThan(1e-3); });   // the law carries its own R, a hair off the CODATA one
    // a catalyst never moves the ceiling, and never lowers conversion
    const cat = allStops('cat').map(([i]) => rd('cat', i));
    cat.forEach((r, k) => { expect(r[3]).toBeCloseTo(cat[0]![3]!, 6); expect(r[1]!).toBeGreaterThanOrEqual(1); if (k) expect(r[2]!).toBeGreaterThanOrEqual(cat[k - 1]![2]! - 1e-9); expect(r[2]!).toBeLessThanOrEqual(r[3]! + 1e-6); });
    // first order: half-life = ln 2 / k, left = exp(-k t)
    for (const [i] of allStops('halflife')) { const [, k, h, left] = rd('halflife', i); expect(h).toBeCloseTo(Math.LN2 / k!, 2); expect(left).toBeCloseTo(100 * Math.exp(-k! * STOPS47.halflife.at), 2); }
    // the loop: fresh feed = into the converter - recycle, whatever the conversion per pass; all of it ends up as product
    for (const [i] of allStops('recycle')) { const r = rd('recycle', i); expect(r[2]! - r[3]!).toBeCloseTo(300, 3); expect(r[4]).toBeCloseTo(100, 6); }
    // the purge: argon in = argon out; a bigger purge loses more CO
    const pg = allStops('purge').map(([i]) => rd('purge', i));
    pg.forEach((r, k) => { expect(r[2]).toBeCloseTo(r[3]!, 6); if (k) { expect(r[4]!).toBeGreaterThan(pg[k - 1]![4]!); expect(r[1]!).toBeLessThan(pg[k - 1]![1]!); } });
    // a cold drum: y = psat / P, and psat climbs with temperature
    for (const [i, j] of allStops('condense')) { const r = rd('condense', i, j); expect(r[3]!).toBeCloseTo((100 * r[2]!) / r[1]!, 3); if (i) expect(r[2]!).toBeGreaterThan(rd('condense', i - 1, j)[2]!); }
    // the tube: the hot spot is above the coolant and above the outlet; cooler water, cooler hot spot
    const tb = allStops('tube').map(([i]) => rd('tube', i));
    tb.forEach((r, k) => { expect(r[1]!).toBeGreaterThan(r[0]!); expect(r[1]!).toBeGreaterThan(r[3]!); if (k) expect(r[1]!).toBeGreaterThan(tb[k - 1]![1]!); });
    // SN = (H2 - CO2) / (CO + CO2); the gas adds to a hundred; SN is two exactly when the hydrogen is what the carbon needs
    for (const [i, j] of allStops('sn')) { const [h, co, c2, need, sn] = rd('sn', i, j); expect(h! + co! + c2!).toBeCloseTo(100, 6); expect(sn!).toBeCloseTo((h! - c2!) / (co! + c2!), 6); expect(need).toBeCloseTo(2 * co! + 3 * c2!, 6); expect(Math.sign(sn! - 2)).toBe(Math.sign(h! - need!)); }
    // the column: stages never fall as the top gets purer; volatility stays above one below the wall
    const cl = allStops('column').map(([i]) => rd('column', i));
    cl.forEach((r, k) => { expect(r[2]!).toBeGreaterThan(1); expect(r[0]!).toBeLessThan(r[3]!); if (k) expect(r[1]!).toBeGreaterThanOrEqual(cl[k - 1]![1]!); });
    // the runaway picture: never more than three states; lowest is at most highest
    for (const [i] of allStops('runaway')) { const r = rd('runaway', i); expect([1, 3]).toContain(r[1]); expect(r[2]!).toBeLessThanOrEqual(r[3]! + 1e-9); }
    // loss per tonne = (1 - X) / X x M(SO2) / M(H2SO4) x 1000 (L25's own gas: the card follows the job it opens before, hand play 12-06)
    for (const [i] of allStops('perton')) { const [X, loss] = rd('perton', i); expect(loss!).toBeCloseTo(((100 - X!) / X!) * (64.058 / 98.072) * 1000, 1); }
    // flammable range: the lower limit is below the upper
    for (const [i, j] of allStops('flammable')) { const r = rd('flammable', i, j); expect(r[1]!).toBeLessThan(r[2]!); }
    // relief capacity goes with orifice area; a valve that passes at least the inflow holds the set pressure
    const area = STOPS47.relief.valves.map((l) => (ORIFICE_MM2 as Record<string, number>)[l]!), cap = allStops('relief').map(([i]) => rd('relief', i));
    cap.forEach((r, k) => { expect(r[0]! / cap[0]![0]!).toBeCloseTo(area[k]! / area[0]!, 3); if (k) expect(r[3]!).toBeLessThanOrEqual(cap[k - 1]![3]! + 1e-9); if (r[0]! >= r[1]!) expect(r[3]).toBeCloseTo(r[2]!, 6); else expect(r[3]!).toBeGreaterThan(r[2]!); });
    // reformer: more steam and more heat each convert more methane, and cost more furnace heat
    for (const [i, j] of allStops('reformer')) { const r = rd('reformer', i, j); if (i) expect(r[2]!).toBeGreaterThan(rd('reformer', i - 1, j)[2]!); if (j) { expect(r[2]!).toBeGreaterThan(rd('reformer', i, j - 1)[2]!); expect(r[3]!).toBeGreaterThan(rd('reformer', i, j - 1)[3]!); } }
  });
  it('no demo number equals a stage’s answer (every Call it of every stage, at the stage’s own expert design)', () => {
    const answers: { id: string; key: string; v: number; unit: string }[] = [];
    for (const s of SPECS.filter((x) => x.chapter >= 0 && x.chapter <= 11 || x.id.startsWith('LIB_'))) {
      const env = new Env(GAME); env.reset({ seed: 7, level: s.id });
      const agent = s.solver?.(7);
      if (agent) for (let k = 0; k < 60 && env.state.status === 'playing'; k++) { for (const a of agent(env.state, env.ctx({} as never))) env.step(a); if (env.state.status === 'playing') env.step({ name: 'tick' }); }
      const st = env.state as EqState, m = s.measures(st);
      for (const c of [s.callIt, ...(s.callIts ?? [])]) {
        if (!c) continue;
        let v: number | null = null;
        try { v = c.truth(st, m); } catch { v = null; }
        if (v !== null && Number.isFinite(v) && Math.abs(v) > 1e-9) answers.push({ id: s.id, key: c.key, v, unit: c.unit });
      }
    }
    expect(answers.length, 'answers collected').toBeGreaterThan(10);
    const clash: string[] = [];
    for (const kind of Object.keys(DEMOS)) for (const [i, j] of allStops(kind)) for (const r of demo(kind, i, j).read) {
      if (r.dp === 0 && Math.abs(r.v) < 10) continue;   // a small whole number (a count, a stop) is not an answer
      for (const a of answers) if (!(a.unit === '' && Number.isInteger(a.v) && Math.abs(a.v) < 10) && family(r.unit) === family(a.unit, a.key) && Math.abs(r.v - a.v) <= 0.005 * Math.abs(a.v)) clash.push(`${kind} ${i},${j} ${r.label} ${r.v} = ${a.id} ${a.key} ${a.v}`);
    }
    expect(clash).toEqual([]);
  });
});

describe('primer queries', () => {
  it('the engine answers primers, primerCard, primerDue and primerDemo', () => {
    const e = new Engine(GAME);
    const all = e.q('primers') as { cards: { id: string; steps: string[]; title: string }[] };
    expect(all.cards.map((c) => c.id)).toEqual(CARDS.map((c) => c.id));
    expect(all.cards.every((c) => c.steps.every((x) => !x.startsWith('pr.')))).toBe(true);
    expect((e.q('primerDue', ['L01', []]) as { due: string[] }).due).toEqual(['moles', 'recipe']);
    const lib = e.q('primerDue', ['LIB_STYRENE', []]) as { due: string[]; cards: string[]; basics: string[] };
    expect(lib.cards).toEqual(['shift', 'inerts']);
    expect([...lib.basics, ...lib.cards].sort()).toEqual([...lib.due].sort());
    expect((e.q('primerDemo', ['moles', 0, 2]) as { ok: boolean }).ok).toBe(true);
    expect((e.q('primerDemo', ['nope']) as { ok: boolean }).ok).toBe(false);
    const cap = (e.q('primerCard', ['ceiling']) as { caption: string }).caption;
    expect(cap).not.toMatch(/\{\w+\}/);
  });
});
