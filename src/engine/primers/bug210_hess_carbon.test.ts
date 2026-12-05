// Bug 210 (GPU hand play, L07): the Hess primer showed sulfur (S -> SO2 -> SO3) but the job is coke in a gasifier. The demo is carbon: C -> CO -> CO2 against C -> CO2,
// with the engine's own heats (never typed in), and the card's text talks about carbon.
import { describe, expect, it } from 'vitest';
import { findReaction } from '../../data/reactions';
import { en } from '../../locales/en';
import { rxnDH } from '../../sim/chem/reactions';
import { demo } from './demos';

const dh = (nu: Record<string, number>): number => rxnDH(nu, 298.15, 'rigorous') / 1000;

describe('the hess primer runs on carbon (bug 210)', () => {
  it('two steps are the engine heats of C -> CO and CO -> CO2, and they add to C -> CO2', () => {
    const two = demo('hess', 0), one = demo('hess', 1);
    const a = dh(findReaction('R14')!.nu), b = dh(findReaction('R15')!.nu), direct = dh({ C: -1, O2: -1, CO2: 1 });
    expect(two.read[0]!.v).toBeCloseTo(a, 6);
    expect(two.read[1]!.v).toBeCloseTo(b, 6);
    expect(two.read[2]!.v).toBeCloseTo(a + b, 6);
    expect(one.read[0]!.v).toBeCloseTo(direct, 6);
    expect(a + b).toBeCloseTo(direct, 3);
  });
  it('the ladder and the card text say carbon, not sulfur', () => {
    const labels = JSON.stringify(demo('hess', 0).scene);
    expect(labels).toMatch(/Carbon monoxide|CO\b/);
    expect(labels).not.toMatch(/Sulfur|SO2|SO3/i);
    const txt = ['s1', 's2', 's3', 'saw', 'cap', 'q', 'title', 'sum'].map((k) => String((en as Record<string, string>)[`pr.hess.${k}`])).join(' ');
    expect(txt).toMatch(/carbon/i);
    expect(txt).not.toMatch(/sulfur|SO₃|SO₂/i);
  });
});
