// Chemical Library stages (LIB_*): the reference solver wins with every star, the naive persona fails for the reason the stage teaches (the verdict
// key), the plant numbers equal the independent hand calculation of docs/research/library_oracles.py (src/oracle/fixtures/library.json), the GAME
// limits give their own verdicts, the runs are deterministic, and the stages stay off the campaign.
import { describe, expect, it } from 'vitest';
import { Env, Rng, TICK, checkLevel, hashOf } from '@core/kit';
import type { Action, PersonaFactory } from '@core/kit';
import { GAME } from '../game';
import { LEVELS } from '../levels';
import lib from '../oracle/fixtures/library.json';
import type { EqState } from '../state';
import { SPEC_BY_ID } from './registry';
import { LIB_SPECS, LIB_CHAPTER } from './library_stages';
import { EA_CALL_TRUTH, EA_REF_ETOH, eaBuild, ratioFor } from './lib_ethyl_acetate';
import { ST_REF_STEAM, pureEbX, stBuild } from './lib_styrene';

const start = (id: string, seed = 1003, mode = 'learner'): Env<EqState> => { const env = new Env(GAME); env.reset({ seed, level: id, mode }); return env; };
function play(id: string, persona: PersonaFactory<EqState>, o: { seed?: number; mode?: string; ticks?: number } = {}): Env<EqState> {
  const seed = o.seed ?? 1003, env = start(id, seed, o.mode ?? 'learner');
  const agent = persona(seed), rng = new Rng(seed);
  for (let t = 0; t < (o.ticks ?? 40) && env.state.status === 'playing'; t++) {
    for (const a of agent(env.state, env.ctx(rng))) { env.step(a); if (env.state.status !== 'playing') break; }
    if (env.state.status === 'playing') env.step(TICK);
  }
  return env;
}
const run = (id: string, acts: Action[]): Env<EqState> => { const e = start(id); for (const a of acts) e.step(a); return e; };
const info = (e: Env<EqState>): any => e.engine.q('levelInfo');
const card = (e: Env<EqState>): any => e.engine.q('resultCard');
const m = (e: Env<EqState>) => SPEC_BY_ID[e.state.level!]!.measures(e.state);
const verdictOf = (e: Env<EqState>) => { const sp = SPEC_BY_ID[e.state.level!]!, mm = sp.measures(e.state); return sp.verdict(e.state, mm, sp.goals(e.state, mm)); };

describe('Library stages: registered, off the campaign', () => {
  it('every LIB_ spec is a level, in chapter -1, after the Career and its incidents, with no L-number', () => {
    const ids = LEVELS.map((l) => l.id);
    for (const sp of LIB_SPECS) {
      expect(sp.id).toMatch(/^LIB_[A-Z_]+$/);
      expect(sp.chapter).toBe(LIB_CHAPTER);
      expect(ids).toContain(sp.id);
      expect(ids.indexOf(sp.id)).toBeGreaterThan(ids.indexOf('CAREER'));
    }
    expect(new Set(LIB_SPECS.map((s) => s.index)).size).toBe(LIB_SPECS.length);
  });
  for (const sp of LIB_SPECS) {
    it(`${sp.id}: solvable, idle does not win, no short cheese (core checkLevel)`, () => {
      const level = LEVELS.find((l) => l.id === sp.id)!;
      const r = checkLevel(GAME, level, { seed: 1003, cheeseDepth: 2, cheeseBudget: 300, randomRollouts: 3, randomTicks: 20, solverTicks: 40, idleTicks: 20 });
      expect(r.problems).toEqual([]);
    });
    it(`${sp.id}: the solver wins with all three stars in Learner and Engineer mode; the naive persona does not win`, () => {
      for (const mode of ['learner', 'engineer']) {
        const e = play(sp.id, sp.solver, { mode });
        expect(e.state.status, mode).toBe('won');
        expect(card(e).stars, mode).toEqual({ have: 3, earned: [true, true, true] });
        expect(card(e).verdictKey, mode).toBe('pass');
        expect(GAME.invariants!(e.state, null)).toEqual([]);
      }
      const n = play(sp.id, sp.naive);
      expect(n.state.status).toBe('playing');
    });
    it(`${sp.id}: deterministic (same seed, same hash)`, () => {
      expect(hashOf(play(sp.id, sp.solver).state)).toBe(hashOf(play(sp.id, sp.solver).state));
      expect(hashOf(play(sp.id, sp.naive).state)).toBe(hashOf(play(sp.id, sp.naive).state));
    });
  }
});

describe('LIB_ETHYL_ACETATE: Kx = 4, the excess of ethanol moves it', () => {
  it('the naive equimolar feed stops at 2/3 of the acid (hand calculation) with the verdict "equilibrium", naming the ethanol needed', () => {
    const e = play('LIB_ETHYL_ACETATE', SPEC_BY_ID.LIB_ETHYL_ACETATE!.naive);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.EA.X1)).toBeLessThan(1e-6);
    const v = verdictOf(e);
    expect(v.key).toBe('equilibrium');
    expect(v.cause).toContain('2.05');                                   // ratioFor(0.85) = 2.054 (script: r_goal)
    expect(Math.abs(ratioFor(0.85) - lib.EA.r_goal)).toBeLessThan(1e-9);
  });
  it('the reference 2.3 ethanol per acid gives the hand-calculated conversion and ester rate; the Call-it truth is Berthelot\'s 2/3', () => {
    const e = play('LIB_ETHYL_ACETATE', SPEC_BY_ID.LIB_ETHYL_ACETATE!.solver);
    expect(EA_REF_ETOH / 100).toBe(lib.EA.r_ref);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.EA.X_ref)).toBeLessThan(1e-6);
    expect(Math.abs(m(e).v.ester_kmol_h! - 100 * lib.EA.X_ref)).toBeLessThan(1e-6);
    expect(Math.abs(EA_CALL_TRUTH - 100 * lib.EA.X1)).toBeLessThan(1e-6);
  });
  it('every ratio of the script gives its conversion through the whole plant (mixer, reactor, tank)', () => {
    for (const [r, X] of Object.entries(lib.EA_X_by_r)) {
      const e = run('LIB_ETHYL_ACETATE', eaBuild(100 * Number(r)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), r).toBeLessThan(1e-6);
    }
  });
  it('heating the reactor out of the data range is its own verdict, and heat inside the range does not move the equilibrium', () => {
    const hot = run('LIB_ETHYL_ACETATE', [...eaBuild(EA_REF_ETOH).slice(0, -1), { name: 'setParam', args: ['R-104', 'T', 150 + 273.15] }, { name: 'commission' }]);
    expect(verdictOf(hot).key).toBe('range');
    const warm = run('LIB_ETHYL_ACETATE', [...eaBuild(100).slice(0, -1), { name: 'setParam', args: ['R-104', 'T', 85 + 273.15] }, { name: 'commission' }]);
    expect(Math.abs(m(warm).v.x_pct! - 100 * lib.EA.X1)).toBeLessThan(1e-6);
    expect(verdictOf(warm).key).toBe('equilibrium');
  });
  it('ester put into a feed is not counted as made (no buying the product)', () => {
    const e = run('LIB_ETHYL_ACETATE', [{ name: 'setFeed', args: ['F-101', { x: [0.5, 0, 0.5, 0], flow: (200 * 1000) / 3600 }] }, ...eaBuild(1000)]);
    // 100 acid + 100 ester + 1000 ethanol: x (100 + x) / ((100 - x)(1000 - x)) = 4 -> x = 94.89 made; the tank sees 194.89
    const x = (() => { let lo = 0, hi = 100; for (let i = 0; i < 200; i++) { const mid = (lo + hi) / 2; if ((mid * (100 + mid)) / ((100 - mid) * (1000 - mid)) > 4) hi = mid; else lo = mid; } return lo; })();
    expect(Math.abs(m(e).v.ester_kmol_h! - x)).toBeLessThan(1e-6);
  });
  it('more acid with an equimolar feed makes more ester but still misses the conversion goal', () => {
    const e = run('LIB_ETHYL_ACETATE', [{ name: 'setFeed', args: ['F-101', { flow: (140 * 1000) / 3600 }] }, ...eaBuild(140)]);
    expect(m(e).v.ester_kmol_h!).toBeGreaterThan(85);
    expect(verdictOf(e).key).toBe('equilibrium');
  });
});

describe('LIB_STYRENE: endothermic, two moles from one, steam dilution', () => {
  it('the naive 1:1 steam stops near 59 % (hand calculation) with the verdict "dilute"', () => {
    const e = play('LIB_STYRENE', SPEC_BY_ID.LIB_STYRENE!.naive);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.STY.X_naive)).toBeLessThan(1e-3);
    expect(verdictOf(e).key).toBe('dilute');
  });
  it('the reference 10:1 steam gives the hand-calculated 82.7 %, and the Call-it truth is the script\'s pure-EB conversion', () => {
    const e = play('LIB_STYRENE', SPEC_BY_ID.LIB_STYRENE!.solver);
    expect(ST_REF_STEAM / 100).toBe(lib.STY.s_ref);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.STY.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(pureEbX() - 100 * lib.STY.X_pure)).toBeLessThan(1e-3);
    // isothermal reactor: heat in = heat of reaction x extent (feed and product both at 620 C), within the enthalpy of mixing-free ideal gas
    expect(Math.abs(m(e).v.duty_mw! - lib.STY.duty_MW) / lib.STY.duty_MW).toBeLessThan(2e-3);
  });
  it('every steam ratio of the script gives its conversion through the plant', () => {
    for (const [sr, X] of Object.entries(lib.STY_X_by_s)) {
      if (sr === '0') continue;                                           // a 0 kmol/h feed is the same as the 1:1 test of the naive
      const e = run('LIB_STYRENE', stBuild(100 * Number(sr)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), sr).toBeLessThan(1e-3);
    }
  });
  it('the GAME limits: over 640 C is "hot", under 0.4 bar is "vac", under 600 C short of the goal is "cold"', () => {
    const base = stBuild(100).slice(0, -1);
    const hot = run('LIB_STYRENE', [...base, { name: 'setParam', args: ['R-104', 'T', 700 + 273.15] }, { name: 'commission' }]);
    expect(m(hot).v.x_pct!).toBeGreaterThan(75);                         // the cheese the limit blocks: heat alone would do it
    expect(verdictOf(hot).key).toBe('hot');
    const vac = run('LIB_STYRENE', [{ name: 'setFeed', args: ['F-101', { P: 0.2e5 }] }, { name: 'setFeed', args: ['F-102', { P: 0.2e5 }] }, ...stBuild(100)]);
    expect(m(vac).v.x_pct!).toBeGreaterThan(75);
    expect(verdictOf(vac).key).toBe('vac');
    const cold = run('LIB_STYRENE', [...base, { name: 'setParam', args: ['R-104', 'T', 560 + 273.15] }, { name: 'commission' }]);
    expect(verdictOf(cold).key).toBe('cold');
  });
  it('the vacuum floor itself with 1:1 steam just reaches the goal (hand calculation 75.4 %): a second honest route', () => {
    const e = run('LIB_STYRENE', [{ name: 'setFeed', args: ['F-101', { P: 0.4e5 }] }, { name: 'setFeed', args: ['F-102', { P: 0.4e5 }] }, ...stBuild(100)]);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.STY.X_vac)).toBeLessThan(1e-3);
    expect(verdictOf(e).key).toBe('pass');
  });
  it('levelInfo carries the engine K in the Call-it given', () => {
    const e = start('LIB_STYRENE');
    expect(JSON.stringify(info(e))).toContain('K = 0.336 bar');
  });
});
