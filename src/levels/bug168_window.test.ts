// Bug 168 (L10): the Equilibrium Window plotted the conversion of N2 (31.9 % at 50 bar / 380 C) while the goal reads the NH3 mole percent at the outlet (19 %).
// Same run, two quantities. The window now also carries the product mole fraction, and the run's own point carries it too.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../game';
import type { EqState } from '../state';
import { ammoniaBuild } from './l10';

const run = (P: number): { w: any; y: number } => {
  const e = new Env(GAME); e.reset({ seed: 1003, level: 'L10', mode: 'learner' });
  for (const a of ammoniaBuild(['F-101'], 380 + 273.15, P * 1e5, 1, 102)) e.step(a);
  const m = (e.engine.q('levelInfo') as any).measures ?? {};
  const y = m.y_pct ?? (e.engine.q('levelInfo') as any).values?.y_pct;
  return { w: e.engine.q('eqBeam', ['R-103']), y };
};
const at = (T: number[], V: number[], x: number): number => { const i = T.findIndex((t) => t >= x); return V[i - 1]! + ((V[i]! - V[i - 1]!) * (x - T[i - 1]!)) / (T[i]! - T[i - 1]!); };

describe('L10 window against the run (bug 168)', () => {
  for (const [P, want] of [[50, 19.0], [25, 11.37]] as const) {
    it(`${P} bar / 380 C: the window's product curve and the run's point give the goal's NH3 % (${want})`, () => {
      const { w } = run(P);
      expect(w.prod).toBe('NH3');
      expect(w.point.Y * 100).toBeGreaterThan(want - 0.1); expect(w.point.Y * 100).toBeLessThan(want + 0.1);
      const onCurve = at(w.window.T, w.window.Y, w.point.T) * 100;
      expect(Math.abs(onCurve - w.point.Y * 100)).toBeLessThan(0.3);
      expect(w.window.Y).toHaveLength(w.window.T.length);
      expect(w.point.X).toBeGreaterThan(w.point.Y);   // conversion of N2 is not the NH3 fraction
    });
  }
});
