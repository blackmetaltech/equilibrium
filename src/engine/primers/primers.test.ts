// Concept primers: the card table, the text rules, the demos at every stop, the gate's order, and no demo number equal to a stage's answer.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../../game';
import { en } from '../../locales/en';
import { SPECS, SPEC_BY_ID } from '../../levels/registry';
import type { EqState } from '../../state';
import { CARDS, CARD_BY_ID, MAX_FULL_CARDS, PRIMER_CHAPTERS, cardsOfStage, dueCards, offerPlan, ownPlan } from './cards';
import { DEMOS, demo } from './demos';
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
    expect(dueCards('L19', [])).toEqual([]);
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
          expect(['amount', 'mass', 'temp', 'heat', 'pressure', 'eq']).toContain(r.q);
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
  it('no demo number equals a stage’s answer (every Call it of every stage, at the stage’s own expert design)', () => {
    const answers: { id: string; key: string; v: number; unit: string }[] = [];
    for (const s of SPECS.filter((x) => x.chapter >= 0 && x.chapter <= 3 || x.id.startsWith('LIB_'))) {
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
