// Concept primers: the card table, the text rules, the demos at every stop, the gate's order, and no demo number equal to a stage's answer.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../../game';
import { en } from '../../locales/en';
import { SPECS, SPEC_BY_ID } from '../../levels/registry';
import type { EqState } from '../../state';
import { CARDS, CARD_BY_ID, MAX_FULL_CARDS, PRIMER_CHAPTERS, cardsOfStage, dueCards, offerPlan, ownPlan } from './cards';
import { DEMOS, STOPS47, demo } from './demos';
import { ORIFICE_MM2 } from '../../data/vle';
import { Engine } from '@core/kit';

const ORDER = SPECS.map((s) => s.id);
const firstStage = (id: string): number => Math.min(...CARD_BY_ID[id]!.stages.map((s) => ORDER.indexOf(s)).filter((i) => i >= 0));
const campaignFirst = (id: string): number => { const c = CARD_BY_ID[id]!.stages.filter((s) => !s.startsWith('LIB_')).map((s) => ORDER.indexOf(s)); return c.length ? Math.min(...c) : Infinity; };
/** A unit's family (kmol and kmol/h are the same kind of number; so are kg and kg/h). */
const family = (u: string): string => u.replace(/\/h$/, '').replace(/^t$/, 'kg').replace(/^(°C|K)$/, 'T').trim();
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
    expect(dueCards('L29', [])).toEqual([]);   // chapter 8 has no cards yet (L19 used to be the example; chapter 5 has them now)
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
  });
  it('chapters four to seven: the engine’s demo gives each question the answer the card teaches', () => {
    const v = (kind: string, i: number, r: number, j = -1): number => demo(kind, i, j).read[r]!.v;
    expect(v('rate', 0, 3)).toBeGreaterThan(v('rate', 2, 3));                         // a hotter bed: a lower ceiling
    expect(v('rate', 0, 2)).toBeLessThan(v('rate', 0, 3));                            // a short bed of catalyst is far from its ceiling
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
  it('the engine hands the question and the two keys to the card', () => {
    const e = new Engine(GAME);
    const all = e.q('primers') as { cards: { id: string; question: string }[]; ui: Record<string, string> };
    expect(all.cards.every((c) => c.question.length > 0 && !c.question.startsWith('pr.'))).toBe(true);
    expect(all.ui['guess']).toBe('Guess first');
    expect(all.ui['show']).toBe('Show');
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
          expect(['amount', 'mass', 'temp', 'heat', 'pressure', 'eq', 'rate']).toContain(r.q);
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
    // loss per tonne = (1 - X) / X x M(CO) / M(CO2) x 1000
    for (const [i] of allStops('perton')) { const [X, loss] = rd('perton', i); expect(loss!).toBeCloseTo(((100 - X!) / X!) * (28.0101 / 44.0095) * 1000, 1); }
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
    for (const s of SPECS.filter((x) => x.chapter >= 0 && x.chapter <= 7 || x.id.startsWith('LIB_'))) {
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
      for (const a of answers) if (family(r.unit) === family(a.unit) && Math.abs(r.v - a.v) <= 0.005 * Math.abs(a.v)) clash.push(`${kind} ${i},${j} ${r.label} ${r.v} = ${a.id} ${a.key} ${a.v}`);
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
