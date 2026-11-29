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
import { lnKOfReaction } from '../sim/chem/reactions';
import { reactionOf } from '../data/reactions';
import { DME_T0_C, DME_TREF_C, DME_X_MIN, dmeBuild, dmeX } from './lib_dme';
import { CY_P0_BAR, CY_PREF_BAR, CY_X_MIN, cyBuild, cyX } from './lib_cyclohexane';
import { EBZ_NAIVE_BZ, EBZ_REF_BZ, EBZ_X_MIN, ebzBuild, ebzRatioFor, ebzX } from './lib_ethylbenzene';
import { PR_X_MIN, prBuild, prIsoX } from './lib_propylene';
import { ET_T0_C, ET_TREF_C, ET_X_MIN, etBuild, etX } from './lib_ethylene';
import { IB_P0_BAR, IB_X_MIN, ibBuild, ibX } from './lib_isobutene';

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

// ------------------------------------------------------------------------------------------------ second shelf (library_oracles.py section 3)
// Conversions are compared in percentage points to 1e-3, as for the styrene stage, and lnK to 1e-6. The script follows the game data's own conventions
// (segment junctions belong to the upper segment, dHf298 stored to 0.001 kJ/mol; library_oracles.py `thermo`), so what is left between the two is the
// arithmetic of the engine's extent solver against the script's bisection (lnK agrees to about 1e-12).
describe('Second shelf: the engine K(T) is the hand calculation, and the independent checks stay inside their stated bands', () => {
  it('lnK of R23-R28 equals the script at 500, 673.15, 873.15 and 1073.15 K', () => {
    for (const [rid, rows] of Object.entries(lib.K2_by_T)) for (const [T, lnK] of Object.entries(rows as Record<string, number>)) {
      expect(Math.abs(lnKOfReaction(reactionOf(rid), Number(T), 'rigorous') - lnK), `${rid} ${T}`).toBeLessThan(1e-6);
    }
  });
  it('deviation from the independent source (NBS C461, Aguayo 2007) over each stage range is the one the provenance states', () => {
    const band: Record<string, [number, number]> = { R23: [-0.2, 24.4], R24: [-11.1, -5.8], R25: [5.5, 6.7], R26: [-7.6, -4.4], R27: [5.1, 7.9], R28: [-13.1, -8.9] };
    for (const [rid, [lo, hi]] of Object.entries(lib.XCHK as Record<string, number[]>) as [string, [number, number]][]) {
      expect(lo, rid).toBeGreaterThanOrEqual(band[rid]![0]); expect(hi, rid).toBeLessThanOrEqual(band[rid]![1]);
    }
  });
});

describe('LIB_DME: exothermic, two moles give two: cool it, pressure does nothing', () => {
  it('the naive 350 C reactor stops at the hand-calculated conversion with the verdict "hot"; the reference 260 C wins; Call-it truth is the script', () => {
    const n = play('LIB_DME', SPEC_BY_ID.LIB_DME!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.DME.X_T0)).toBeLessThan(1e-3);
    expect(verdictOf(n).key).toBe('hot');
    const e = play('LIB_DME', SPEC_BY_ID.LIB_DME!.solver);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.DME.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(dmeX(DME_T0_C) - 100 * lib.DME.X_T0)).toBeLessThan(1e-3);
  });
  it('every temperature of the script gives its conversion through the plant', () => {
    for (const [tc, X] of Object.entries(lib.DME_X_by_C)) {
      const e = run('LIB_DME', dmeBuild(Number(tc)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), tc).toBeLessThan(1e-3);
    }
  });
  it('pressure does nothing (1 bar and 10 bar give the same conversion), and below the 250 C light-off nothing reacts ("asleep")', () => {
    const lo = run('LIB_DME', [{ name: 'setFeed', args: ['F-101', { P: 1e5 }] }, ...dmeBuild(DME_T0_C)]);
    expect(Math.abs(m(lo).v.x_pct! - 100 * lib.DME.X_T0_1bar)).toBeLessThan(1e-3);
    expect(lib.DME.X_T0_1bar).toBe(lib.DME.X_T0);
    const cold = run('LIB_DME', dmeBuild(240));
    expect(m(cold).v.x_pct!).toBe(0);
    expect(verdictOf(cold).key).toBe('asleep');
  });
  it('the goal holds with the Aguayo K as well: the reference passes, the naive fails', () => {
    expect(100 * lib.DME.X_ref_aguayo).toBeGreaterThanOrEqual(DME_X_MIN);
    expect(lib.DME.T_goal_aguayo_C).toBeGreaterThan(DME_TREF_C);
    expect(lib.DME.T_goal_C).toBeLessThan(DME_T0_C);
  });
});

describe('LIB_CYCLOHEXANE: four moles become one: pressure', () => {
  it('the naive 1.5 bar stops at the hand-calculated 82.8 % ("pressure"); 20 bar gives 99.94 %; Call-it truth is the script', () => {
    const n = play('LIB_CYCLOHEXANE', SPEC_BY_ID.LIB_CYCLOHEXANE!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.CY.X_P0)).toBeLessThan(1e-3);
    expect(verdictOf(n).key).toBe('pressure');
    const e = play('LIB_CYCLOHEXANE', SPEC_BY_ID.LIB_CYCLOHEXANE!.solver);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.CY.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(cyX(CY_P0_BAR) - 100 * lib.CY.X_P0)).toBeLessThan(1e-3);
  });
  it('every pressure of the script gives its conversion through the plant', () => {
    for (const [p, X] of Object.entries(lib.CY_X_by_P)) {
      const e = run('LIB_CYCLOHEXANE', cyBuild(Number(p)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), p).toBeLessThan(1e-3);
    }
  });
  it('one feed raised alone leaves the mixer at the lower pressure ("split"); cooling under 230 C is "cold" even when it would pass', () => {
    const split = run('LIB_CYCLOHEXANE', [{ name: 'setFeed', args: ['F-101', { P: 20e5 }] }, ...cyBuild(CY_P0_BAR)]);
    expect(m(split).v.p_bar!).toBeCloseTo(1.5, 9);
    expect(verdictOf(split).key).toBe('split');
    const cold = run('LIB_CYCLOHEXANE', [...cyBuild(CY_PREF_BAR).slice(0, -1), { name: 'setParam', args: ['R-104', 'T', 180 + 273.15] }, { name: 'commission' }]);
    expect(m(cold).v.x_pct!).toBeGreaterThan(99.9);
    expect(verdictOf(cold).key).toBe('cold');
    const c200 = run('LIB_CYCLOHEXANE', [...cyBuild(CY_P0_BAR).slice(0, -1), { name: 'setParam', args: ['R-104', 'T', 200 + 273.15] }, { name: 'commission' }]);
    expect(Math.abs(m(c200).v.x_pct! - 100 * lib.CY.X_200_P0)).toBeLessThan(1e-3);
  });
  it('the goal holds with the NBS C461 K as well', () => {
    expect(100 * lib.CY.X_ref_461).toBeGreaterThanOrEqual(CY_X_MIN);
    expect(100 * lib.CY.X_P0_461).toBeLessThan(CY_X_MIN);
    expect(lib.CY.P_goal_461_bar).toBeLessThan(CY_PREF_BAR);
  });
});

describe('LIB_ETHYLBENZENE: an excess of benzene takes the last ethylene', () => {
  it('equal moles stop at the hand-calculated 96.3 % ("equilibrium", naming the benzene needed); 3 per ethylene wins', () => {
    const n = play('LIB_ETHYLBENZENE', SPEC_BY_ID.LIB_ETHYLBENZENE!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.EBZ.X_1)).toBeLessThan(1e-3);
    const v = verdictOf(n);
    expect(v.key).toBe('equilibrium');
    expect(v.cause).toContain('1.37');                                   // r_goal = 1.366 (script)
    expect(Math.abs(ebzRatioFor(EBZ_X_MIN) - lib.EBZ.r_goal)).toBeLessThan(1e-3);
    const e = play('LIB_ETHYLBENZENE', SPEC_BY_ID.LIB_ETHYLBENZENE!.solver);
    expect(EBZ_REF_BZ / 100).toBe(lib.EBZ.r_ref);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.EBZ.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(ebzX(1) - 100 * lib.EBZ.X_1)).toBeLessThan(1e-3);
  });
  it('every ratio of the script gives its conversion through the plant', () => {
    for (const [r, X] of Object.entries(lib.EBZ_X_by_r)) {
      const e = run('LIB_ETHYLBENZENE', ebzBuild(100 * Number(r)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), r).toBeLessThan(1e-3);
    }
  });
  it('the GAME limits: outside 370-450 C is "range", over 25 bar is "pmax"; neither cheat reaches the goal at equal moles anyway', () => {
    const cold = run('LIB_ETHYLBENZENE', [...ebzBuild(EBZ_NAIVE_BZ).slice(0, -1), { name: 'setParam', args: ['R-104', 'T', 360 + 273.15] }, { name: 'commission' }]);
    expect(verdictOf(cold).key).toBe('range');
    const hp = run('LIB_ETHYLBENZENE', [{ name: 'setFeed', args: ['F-101', { P: 30e5 }] }, { name: 'setFeed', args: ['F-102', { P: 30e5 }] }, ...ebzBuild(EBZ_NAIVE_BZ)]);
    expect(verdictOf(hp).key).toBe('pmax');
    expect(100 * lib.EBZ.X_1_cold).toBeLessThan(EBZ_X_MIN);
    expect(100 * lib.EBZ.X_1_pmax).toBeLessThan(EBZ_X_MIN);
  });
  it('the goal holds with the NBS C461 K as well', () => {
    expect(100 * lib.EBZ.X_ref_461).toBeGreaterThanOrEqual(EBZ_X_MIN);
    expect(100 * lib.EBZ.X_1_461).toBeLessThan(EBZ_X_MIN);
    expect(lib.EBZ.r_goal_461).toBeLessThan(lib.EBZ.r_ref);
  });
});

describe('LIB_PROPYLENE: adiabatic beds cool themselves; reheat between them', () => {
  it('one bed stops at the hand-calculated 16 % with the gas at 520.7 C ("one_bed"); three reheated beds give 34.0 % and the script\'s heater duty', () => {
    const n = play('LIB_PROPYLENE', SPEC_BY_ID.LIB_PROPYLENE!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.PRO.X_bed1)).toBeLessThan(1e-3);
    expect(Math.abs(m(n).v.t_bed_out_c! - lib.PRO.T_bed1_C)).toBeLessThan(1e-2);
    expect(verdictOf(n).key).toBe('one_bed');
    const e = play('LIB_PROPYLENE', SPEC_BY_ID.LIB_PROPYLENE!.solver);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.PRO.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(m(e).v.heat_mw! - lib.PRO.heat_ref_MW) / lib.PRO.heat_ref_MW).toBeLessThan(1e-4);
    expect(Math.abs(prIsoX() - 100 * lib.PRO.X_iso)).toBeLessThan(1e-3);
  });
  it('each bed of a four-bed train ends at the script\'s conversion and outlet temperature', () => {
    const e = run('LIB_PROPYLENE', prBuild(4));
    lib.PRO_beds.forEach(([, T], i) => {
      expect(Math.abs(e.state.solved!.units[`R-${103 + 2 * i}`]!.info.T_out! - 273.15 - T!), `bed ${i + 1}`).toBeLessThan(1e-2);
    });
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.PRO_beds[3]![0]!)).toBeLessThan(1e-3);
  });
  it('four beds at 620 C fall short ("short"); a heater over 650 C is "hot"; a reactor under 2 bar is "lowp"', () => {
    const e620 = run('LIB_PROPYLENE', prBuild(4, 620));
    expect(Math.abs(m(e620).v.x_pct! - 100 * lib.PRO.X_4at620)).toBeLessThan(1e-3);
    expect(verdictOf(e620).key).toBe('short');
    expect(verdictOf(run('LIB_PROPYLENE', prBuild(2, 750))).key).toBe('hot');
    expect(verdictOf(run('LIB_PROPYLENE', [{ name: 'setFeed', args: ['F-101', { P: 1e5 }] }, ...prBuild(3)])).key).toBe('lowp');
  });
  it('the goal holds with the NBS C461 K as well', () => {
    expect(100 * lib.PRO.X_ref_461).toBeGreaterThanOrEqual(PR_X_MIN);
    expect(100 * lib.PRO.X_bed1).toBeLessThan(PR_X_MIN);
  });
});

describe('LIB_ETHYLENE: endothermic, two moles from one: a hotter coil', () => {
  it('the naive 700 C coil stops at the hand-calculated 36.9 % ("cold"); 825 C gives 72.7 %; Call-it truth is the script', () => {
    const n = play('LIB_ETHYLENE', SPEC_BY_ID.LIB_ETHYLENE!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.ETY.X_T0)).toBeLessThan(1e-3);
    expect(verdictOf(n).key).toBe('cold');
    const e = play('LIB_ETHYLENE', SPEC_BY_ID.LIB_ETHYLENE!.solver);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.ETY.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(etX(ET_T0_C) - 100 * lib.ETY.X_T0)).toBeLessThan(1e-3);
  });
  it('every temperature of the script gives its conversion through the plant', () => {
    for (const [tc, X] of Object.entries(lib.ETY_X_by_C)) {
      const e = run('LIB_ETHYLENE', etBuild(Number(tc)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), tc).toBeLessThan(1e-3);
    }
  });
  it('the GAME limits: over 875 C is "hot" (though it converts more), under 1.5 bar is "lowp", over 1 mol steam per mol is "wet"', () => {
    const hot = run('LIB_ETHYLENE', etBuild(900));
    expect(m(hot).v.x_pct!).toBeGreaterThan(ET_X_MIN);
    expect(verdictOf(hot).key).toBe('hot');
    const lowp = run('LIB_ETHYLENE', [{ name: 'setFeed', args: ['F-101', { P: 0.5e5 }] }, { name: 'setFeed', args: ['F-102', { P: 0.5e5 }] }, ...etBuild(ET_T0_C)]);
    expect(verdictOf(lowp).key).toBe('lowp');
    const wet = run('LIB_ETHYLENE', [{ name: 'setFeed', args: ['F-102', { flow: (300 * 1000) / 3600 }] }, ...etBuild(ET_T0_C)]);
    expect(verdictOf(wet).key).toBe('wet');
    expect(100 * lib.ETY.X_cheat_steam).toBeLessThan(ET_X_MIN);
  });
  it('the goal holds with the NBS C461 K as well', () => {
    expect(100 * lib.ETY.X_ref_461).toBeGreaterThanOrEqual(ET_X_MIN);
    expect(lib.ETY.T_goal_461_C).toBeLessThan(ET_TREF_C);
  });
});

describe('LIB_ISOBUTENE: one mole becomes two: a vacuum', () => {
  it('the naive 2 bar stops at the hand-calculated 56.5 % ("pressure"); 0.5 bar gives 80.8 %; Call-it truth is the script', () => {
    const n = play('LIB_ISOBUTENE', SPEC_BY_ID.LIB_ISOBUTENE!.naive);
    expect(Math.abs(m(n).v.x_pct! - 100 * lib.IBU.X_P0)).toBeLessThan(1e-3);
    expect(verdictOf(n).key).toBe('pressure');
    const e = play('LIB_ISOBUTENE', SPEC_BY_ID.LIB_ISOBUTENE!.solver);
    expect(Math.abs(m(e).v.x_pct! - 100 * lib.IBU.X_ref)).toBeLessThan(1e-3);
    expect(Math.abs(ibX(IB_P0_BAR) - 100 * lib.IBU.X_P0)).toBeLessThan(1e-3);
  });
  it('every pressure of the script gives its conversion through the plant', () => {
    for (const [p, X] of Object.entries(lib.IBU_X_by_P)) {
      const e = run('LIB_ISOBUTENE', ibBuild(Number(p)));
      expect(Math.abs(m(e).v.x_pct! - 100 * X), p).toBeLessThan(1e-3);
    }
  });
  it('the GAME limits: over 620 C is "hot" (though it converts more), under 0.3 bar is "vac"', () => {
    const hot = run('LIB_ISOBUTENE', [...ibBuild(IB_P0_BAR).slice(0, -1), { name: 'setParam', args: ['R-102', 'T', 700 + 273.15] }, { name: 'commission' }]);
    expect(m(hot).v.x_pct!).toBeGreaterThan(IB_X_MIN);
    expect(verdictOf(hot).key).toBe('hot');
    expect(verdictOf(run('LIB_ISOBUTENE', ibBuild(0.2))).key).toBe('vac');
    expect(100 * lib.IBU.X_hot_P0).toBeLessThan(IB_X_MIN);
  });
  it('the goal holds with the NBS C461 K as well', () => {
    expect(100 * lib.IBU.X_ref_461).toBeGreaterThanOrEqual(IB_X_MIN);
    expect(100 * lib.IBU.X_P0_461).toBeLessThan(IB_X_MIN);
  });
});
