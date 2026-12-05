// The blueprint query: the solver's parts not yet placed, read-only.
import { describe, expect, it } from 'vitest';
import { Engine, Rng } from '@core/kit';
import { specOf } from '../../levels/registry';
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
  it('blueprintLinks names the solver plant\'s real streams: the solver\'s own run, replayed, pipes exactly those pairs (the level\'s own pipes aside)', () => {
    for (const id of ['L01', 'L03', 'L10', 'L22', 'LIB_PROPYLENE', 'LIB_STYRENE']) {
      const e = start(id);
      const bl = e.q('blueprintLinks') as { parts: { type: string; x: number; y: number }[]; links: { a: number | string; b: number | string }[] };
      expect(bl.links.length, id).toBeGreaterThan(0);
      const before = new Set(e.state.flowsheet.units.map((u) => u.id));
      const piped = new Set(e.state.flowsheet.streams.filter((st) => st.from && st.to).map((st) => `${st.from!.unit}>${st.to!.unit}`));   // the level's own pipes, there before the solver
      const agent = specOf(e.state)!.solver(1) as unknown as (st: EqState, ctx: unknown) => { name: string; args: unknown[] }[];
      for (const a of agent(structuredClone(e.state), { rng: new Rng(1), legal: () => [] }) ?? []) if (a.name === 'placeUnit' || a.name === 'connect') e.act(a.name, a.args);
      const end = (uid: string): string => {
        if (before.has(uid)) return uid;
        const u = e.state.flowsheet.units.find((v) => v.id === uid)!;
        return String(bl.parts.findIndex((p) => p.type === u.type && p.x === u.pos.x && p.y === u.pos.y));
      };
      const real = new Set(e.state.flowsheet.streams.filter((st) => st.from && st.to && !piped.has(`${st.from.unit}>${st.to.unit}`)).map((st) => `${end(st.from!.unit)}>${end(st.to!.unit)}`));
      expect(new Set(bl.links.map((l) => `${l.a}>${l.b}`)), id).toEqual(real);
    }
  });
  it('LIB_PROPYLENE: the links run the line in order, feed to heater to bed, not stage column to stage column', () => {
    const e = start('LIB_PROPYLENE');
    const bl = e.q('blueprintLinks') as { parts: { type: string }[]; links: { a: number | string; b: number | string }[] };
    const name = (v: number | string) => (typeof v === 'number' ? bl.parts[v].type : v);
    const pairs = bl.links.map((l) => `${name(l.a)}>${name(l.b)}`);
    expect(pairs).toContain('heater>eq_reactor');
    expect(pairs).toContain('eq_reactor>heater');
    expect(pairs.filter((p) => p === 'heater>eq_reactor').length).toBe(3);
  });
});

