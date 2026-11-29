// The blueprint query: the solver's parts not yet placed, read-only.
import { describe, expect, it } from 'vitest';
import { Engine } from '@core/kit';
import { GAME } from '../../game';
import type { EqState } from '../../state';

const start = (id: string): Engine<EqState> => { const e = new Engine(GAME); e.act('startLevel', [id, 1003, 'learner']); return e; };
const bp = (e: Engine<EqState>) => e.q('blueprint') as { type: string; x: number; y: number; rot: number }[];

describe('blueprint', () => {
  it('L03 opens with the solver plant to build: blower, mixer, burner, boiler, stack at the solver places', () => {
    const e = start('L03');
    const parts = bp(e);
    expect(parts.map((p) => p.type)).toEqual(['compressor', 'mixer', 'burner', 'boiler', 'stack']);
    expect(parts[0]).toMatchObject({ x: 4, y: 4, rot: 0 });
  });
  it('a placed part leaves the blueprint, and the query never changes the state', () => {
    const e = start('L03');
    const before = JSON.stringify(e.state);
    bp(e);
    expect(JSON.stringify(e.state)).toBe(before);
    e.act('placeUnit', ['mixer', 10, 2, 0]);
    expect(bp(e).map((p) => p.type)).toEqual(['compressor', 'burner', 'boiler', 'stack']);
  });
  it('every campaign build level answers without throwing', () => {
    for (const id of ['L01', 'L02', 'L05', 'L10', 'L19', 'L22', 'L28', 'LIB_STYRENE']) expect(Array.isArray(bp(start(id)))).toBe(true);
  });
});
