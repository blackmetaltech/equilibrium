// Bugs 145-152 (hand play 2): the text a learner reads must tell one story. Written to fail first, kept as pins.
import { describe, expect, it } from 'vitest';
import { en } from '../locales/en';

describe('L23: one purity story (bug 147)', () => {
  const brief = [en['lv.L23.note.1'], en['lv.L23.note.2']].join(' '), goal = en['lv.L23.goal.purity']!, flask = en['lv.L23.star.1']!;
  it('the brief, the goal and the flask each give Part A as 92.4 % by mass, which is 95 % by volume', () => {
    for (const [name, txt] of [['brief', brief], ['goal', goal.replace('{target}', '92.4')], ['flask', flask]] as const) {
      expect(txt, name).toContain('92.4');
      expect(txt, `${name}: names 95 % by volume`).toMatch(/95 % by volume/);
    }
  });
  it('99.5 is named only as the blenders’ number that a column cannot reach, never as the target', () => {
    expect(en['lv.L23.note.1']).toMatch(/99\.5 %.*cannot/);
    expect(goal + flask).not.toMatch(/99\.5/);
  });
});

import { Env } from '@core/kit';
import { GAME } from '../game';
import { L22_FIRST } from './l22';

describe('L22: one catalyst load, and the tube shows its catalyst (bug 146)', () => {
  const kg = (txt: string): number[] => [...txt.matchAll(/(\d[\d ]*\d|\d) kg/g)].map((m) => Number(m[1]!.replace(/ /g, '')));
  it('the build checklist, the coach and the brief name the same first load', () => {
    for (const k of ['lv.L22.build.load', 'lv.L22.coach.set_coolant.text', 'lv.L22.note.2']) {
      const loads = kg(en[k]!);
      expect(loads.length, k).toBeGreaterThan(0);
      for (const l of loads) expect(l, k).toBe(L22_FIRST.W);
    }
  });
  it('the cooled tube’s card marks the catalyst it runs, so one is lit before a click', () => {
    const e = new Env(GAME); e.reset({ seed: 1003, level: 'L22', mode: 'learner' });
    e.step({ name: 'placeUnit', args: ['tubular', 10, 0, 0] });
    const id = e.state.flowsheet.units.find((u) => u.type === 'tubular')!.id;
    const c = (e.engine.q('unitCard', [id]) as any).catalyst;
    expect(c.id).toBe('cu_zn_meoh');
    expect(c.options.some((o: any) => o.id === c.id)).toBe(true);
  });
});

import { Rng, TICK } from '@core/kit';
import { scripted } from './bench';
import { methanolScript } from './l22';

function playL22(tcC: number, w: number, callIt = true): Env<any> {
  const e = new Env(GAME); e.reset({ seed: 1003, level: 'L22', mode: 'learner' });
  const agent = scripted(methanolScript(tcC + 273.15, w, 0.2, callIt))(), rng = new Rng(1003);
  for (let t = 0; t < 40 && e.state.status === 'playing'; t++) {
    for (const a of (agent as any)(e.state, e.ctx(rng))) { e.step(a); if (e.state.status !== 'playing') break; }
    if (e.state.status === 'playing') e.step(TICK);
  }
  return e;
}

describe('L22: a loop that will not settle says what to change (bug 148)', () => {
  it('260 C coolant: the card is a solve failure whose cause names the coolant and the fix, in plain words, and the job stays open', () => {
    const e = playL22(260, 6000), c = e.engine.q('resultCard') as any;
    expect(e.state.solved && !e.state.solved.ok, 'the solve fails at 260 C').toBe(true);
    expect(c.verdictKey).toBe('solve_fail');
    expect(c.cause).toMatch(/260 °C/); expect(c.cause).toMatch(/[Ll]ower the coolant/);
    expect(c.cause).not.toMatch(/ratio|steady states|H₂O|H2O/);
    expect(c.notMet, 'the job is still open: not an abort').toBe(true);
    expect(c.abortText).toMatch(/change the plant and run again/);
  });
  it('the generic sentence is plain too: no ratio, no "steady states"', () => {
    expect(en['fail.LOOP_OSCILLATING']).not.toMatch(/ratio|steady state/);
    expect(en['fail.LOOP_OSCILLATING']).toMatch(/did not settle/);
  });
});

import { purgeScript } from './l20';

describe('result flasks: a met condition is not shown as a miss (bug 150)', () => {
  it('L20 run 1: goal missed, call-it right: flask 2 is unearned but its own condition is met, and the card says so', () => {
    const e = new Env(GAME); e.reset({ seed: 1003, level: 'L20', mode: 'learner' });
    const agent = scripted(purgeScript(0.05, true))(), rng = new Rng(1003);
    for (let t = 0; t < 6 && e.state.status === 'playing'; t++) { for (const a of (agent as any)(e.state, e.ctx(rng))) e.step(a); e.step(TICK); }
    const c = e.engine.q('resultCard') as any;
    expect(c.won).toBe(false); expect(c.stars.earned).toEqual([false, false, false]);
    expect(c.starOwn, 'the card carries each flask’s own condition').toEqual([false, true, false]);
  });
  it('a won run has every earned flask as its own condition too', () => {
    const e = playL22(220, 10000), c = e.engine.q('resultCard') as any;
    expect(c.won).toBe(true);
    c.stars.earned.forEach((x: boolean, i: number) => { if (x) expect(c.starOwn[i], `flask ${i + 1}`).toBe(true); });
  });
});

import { chillScript } from './l21';
describe('result flasks: L21 flask 3 (bug 150, not reproduced)', () => {
  const play = (T: number, callIt: boolean) => {
    const e = new Env(GAME); e.reset({ seed: 1003, level: 'L21', mode: 'learner' });
    const agent = scripted(chillScript(T, callIt))(), rng = new Rng(1003);
    for (let t = 0; t < 40 && e.state.status === 'playing'; t++) {
      for (const a of (agent as any)(e.state, e.ctx(rng))) { e.step(a); if (e.state.status !== 'playing') break; }
      if (e.state.status === 'playing') e.step(TICK);
    }
    return e.engine.q('resultCard') as any;
  };
  it('a lit flask is that flask\u2019s own condition, so the card never draws it as a miss', () => {
    for (const [T, callIt] of [[253.15, true], [253.15, false], [313.15, false]] as const) {
      const c = play(T, callIt);
      c.stars.earned.forEach((x: boolean, i: number) => { if (x) expect(c.starOwn[i], `T=${T} call=${callIt} flask ${i + 1}`).toBe(true); });
    }
  });
  it('the reference run earns flask 3 and the card carries its rule', () => {
    const c = play(253.15, true);
    expect(c.stars.earned[2], 'flask 3 earned at -20 C').toBe(true);
    expect(c.starRule3).toMatch(/\S/); expect(c.starRule3).not.toMatch(/^lv\./);
  });
});

describe('the result card counts runs once (bug 145)', () => {
  it('no lesson prints its own run count: the card header (RUN 002 after a Retry) is the only count, the engine restarts at 1', () => {
    for (const [k, v] of Object.entries(en)) if (k.endsWith('.lesson')) expect(v, k).not.toMatch(/Runs tried/i);
  });
});

import { SPEC_BY_ID } from './registry';
describe('L17 failure card: the equation line says what it divides (bug 152)', () => {
  it('"0.719 ÷ 0.719 = 1" carries its meaning', () => {
    const e = new Env(GAME); e.reset({ seed: 1003, level: 'L17', mode: 'learner' });
    const eq = SPEC_BY_ID.L17!.equation(e.state, { ok: true, v: { conv: 0.719, xeq: 0.719 } } as any) as string;
    expect(eq).toMatch(/^0\.719 ÷ 0\.719 = 1(\.0+)? .*conversion.*equilibrium/);
  });
});
