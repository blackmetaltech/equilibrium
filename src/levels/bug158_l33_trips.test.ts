// Bug 158 (L33): the card shows the same 28 false trips a year for 1-of-1 and 1-of-2. By design: a 1-of-N vote trips on ONE bad sensor, so the nuisance
// events (stuck-high 2/yr + noise spikes 20/yr + cooling upset 6/yr) trip both alike; the scenario table has one frequency per event, not per sensor.
// Only a 2-of-N vote (or a trip point above the upset) ignores them. This pins that claim.
import { describe, expect, it } from 'vitest';
import { SCENARIOS, evaluate } from '../sim/control/cstr';

const falseTripsPerYear = (sensors: number, k: number, tripC: number): number => {
  const ev = evaluate({ sensors, k, tripK: tripC + 273.15, action: 'dump' });
  return ev.scenarios.filter((v) => v.spurious).reduce((n, v) => n + SCENARIOS.find((s) => s.id === v.id)!.perYear, 0);
};

describe('L33 false trips a year (bug 158)', () => {
  it('1-of-1 and 1-of-2 trip on the same events (every nuisance); 2-of-3 on none', () => {
    const one = falseTripsPerYear(1, 1, 70), oneOfTwo = falseTripsPerYear(2, 1, 70);
    expect(one).toBe(oneOfTwo);
    expect(one).toBe(28);                                   // 2 + 20 + 6
    expect(falseTripsPerYear(3, 2, 89)).toBe(0);
  });
});
