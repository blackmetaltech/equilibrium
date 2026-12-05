// Bug 162 (L24): after a trip the reactor temperature shown is live. It settles between the jacket and the trip sink and follows the coolant set point;
// it is not a frozen reading. Not reproduced as a stale display: this pins the behaviour so a freeze would fail.
import { describe, expect, it } from 'vitest';
import { Env, TICK } from '@core/kit';
import { GAME } from '../game';
import type { EqState } from '../state';

const K = 273.15;
function trippedThen(coolantC: number): { e: Env<EqState>; t0: number; t1: number; t2: number } {
  const e = new Env(GAME); e.reset({ seed: 1003, level: 'L24', mode: 'learner' });
  const act = (name: string, args: unknown[] = []): void => { e.step({ name, args } as any); };
  act('setParam', ['I-106', 'setpoint', 130 + K]); act('setParam', ['R-104', 'orifice', 'T']); act('commission'); act('startShift', ['shift']);
  act('setpoint', ['R-103', 'Tc', 55 + K]);
  let n = 0;
  while (e.state.status === 'playing' && !e.state.shift!.trips['I-106'] && n++ < 2000) {
    if (e.state.shift!.dc['R-103']!.T - K > 75) act('setpoint', ['R-103', 'Tc', 25 + K]);
    e.step(TICK);
  }
  expect(e.state.shift!.trips['I-106'], 'the careless light-up trips').toBeDefined();
  act('setpoint', ['R-103', 'Tc', coolantC + K]);
  for (let i = 0; i < 400; i++) e.step(TICK);
  const t0 = e.state.shift!.dc['R-103']!.T - K;
  for (let i = 0; i < 400; i++) e.step(TICK);
  const t1 = e.state.shift!.dc['R-103']!.T - K;
  return { e, t0, t1, t2: t1 };
}

describe('L24 after a trip the reactor T is live (bug 162)', () => {
  it('the reading follows the coolant set point: a warmer jacket settles warmer', () => {
    const hot = trippedThen(65), cold = trippedThen(45);
    expect(hot.t1, 'T at coolant 65').toBeGreaterThan(cold.t1 + 1);
  });
  it('and it moves when the coolant moves after the trip (not frozen)', () => {
    const { e, t1 } = trippedThen(45);
    e.step({ name: 'setpoint', args: ['R-103', 'Tc', 65 + K] } as any);
    for (let i = 0; i < 600; i++) e.step(TICK);
    expect(e.state.shift!.dc['R-103']!.T - K, 'T after raising the coolant').toBeGreaterThan(t1 + 1);
  });
});
