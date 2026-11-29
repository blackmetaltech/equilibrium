// Chemical Library chemistry against the independent hand calculations of docs/research/library_oracles.py (fixture src/oracle/fixtures/library.json):
// R21 esterification with its measured mole-fraction K (ideal liquid solution over the reaction's species) and R22 ethylbenzene dehydrogenation
// with rigorous species thermo. The engine's extent solver and the closed form / bisection of the script must agree.
import { describe, expect, it } from 'vitest';
import lib from './fixtures/library.json';
import { solveEquilibrium } from '../sim/chem/equilibrium';
import { lnKOfReaction } from '../sim/chem/reactions';
import { reactionOf } from '../data/reactions';
import { SPECIES } from '../data/species';

const ok = (r: any): any => { expect(r.ok, r.code).toBe(true); return r.value; };
const rel = (a: number, e: number) => Math.abs(a - e) / Math.abs(e);
const EA_SP = ['CH3COOH(l)', 'C2H5OH(l)', 'CH3COOC2H5(l)', 'H2O(l)'];
const ST_SP = ['C8H10', 'C8H8', 'H2', 'H2O'];

describe('R21 esterification: Kx = 4 over one ideal liquid solution', () => {
  it('X of the acid for 1 acid : r ethanol matches the closed form (1e-9), for every r of the script', () => {
    for (const [r, X] of Object.entries(lib.EA_X_by_r)) {
      const o = ok(solveEquilibrium({ species: EA_SP, n0: [1, Number(r), 0, 0], T: 333.15, P: 1.5e5, reactions: ['R21'], detail: 'rigorous' }));
      expect(Math.abs((1 - o.n[0]) - X), `r=${r}`).toBeLessThan(1e-9);
    }
  });
  it('equimolar feed stops at exactly 2/3 (Berthelot); the limit does not move with T inside the data range or with P', () => {
    for (const T of [313.15, 333.15, 363.15]) for (const P of [1e5, 5e5]) {
      const o = ok(solveEquilibrium({ species: EA_SP, n0: [1, 1, 0, 0], T, P, reactions: ['R21'], detail: 'rigorous' }));
      expect(Math.abs(o.n[2] - 2 / 3), `T=${T} P=${P}`).toBeLessThan(1e-9);
      expect(Math.abs(o.n[2] * o.n[3] / (o.n[0] * o.n[1]) - 4)).toBeLessThan(1e-7);
    }
  });
  it('water in the feed pushes it back (Le Chatelier): 1 acid, 1 ethanol, 1 water reaches less than 2/3', () => {
    const o = ok(solveEquilibrium({ species: EA_SP, n0: [1, 1, 0, 1], T: 333.15, P: 1e5, reactions: ['R21'], detail: 'rigorous' }));
    // (x)(1+x)/(1-x)^2 = 4 -> 3x^2 - 9x + 4 = 0 -> x = (9 - sqrt(33))/6
    expect(Math.abs(o.n[2] - (9 - Math.sqrt(33)) / 6)).toBeLessThan(1e-9);
  });
  it('the measured Kx is used at every thermo detail; the pure-liquid data would give the ideal-solution K of the script (about 33)', () => {
    const r = reactionOf('R21');
    for (const d of ['rigorous', 'textbook', 'book'] as const) expect(Math.exp(lnKOfReaction(r, 333.15, d))).toBeCloseTo(4, 12);
    const g = (id: string) => SPECIES[id]!;
    const dH = g('CH3COOC2H5(l)').dHf298! + g('H2O(l)').dHf298! - g('CH3COOH(l)').dHf298! - g('C2H5OH(l)').dHf298!;
    expect(Math.abs(dH - lib.EA.dH298_liq)).toBeLessThan(0.01);
  });
});

describe('R22 ethylbenzene dehydrogenation (rigorous species thermo)', () => {
  // the engine puts every species on h(298.15) = dHf exactly (dHf stored to 1 J/mol); the script uses the raw polynomials: about 2e-5 in K
  it('K(T) matches the script at 550-640 C (1e-4 rel)', () => {
    for (const [tc, K] of Object.entries(lib.STY_K_by_C)) expect(rel(Math.exp(lnKOfReaction(reactionOf('R22'), Number(tc) + 273.15, 'rigorous')), K), tc).toBeLessThan(1e-4);
  });
  it('equilibrium conversion at 620 C, 1 bar for each steam ratio matches the script (1e-5)', () => {
    for (const [s, X] of Object.entries(lib.STY_X_by_s)) {
      const o = ok(solveEquilibrium({ species: ST_SP, n0: [1, 0, 0, Number(s)], T: lib.STY.T, P: 1e5, reactions: ['R22'], detail: 'rigorous' }));
      expect(Math.abs((1 - o.n[0]) - X), `s=${s}`).toBeLessThan(1e-5);
    }
  });
});
