// The Chemical Library catalogue: every entry's stage exists, every route's reactions exist and balance, every block is a real unit type that the
// route's stage actually offers (in its parts rack or pre-built), the product species is made by the route, and the `library` query reads it all.
import { describe, expect, it } from 'vitest';
import { Env } from '@core/kit';
import { GAME } from '../game';
import { findReaction } from '../data/reactions';
import { SPECIES } from '../data/species';
import { UNIT_TYPES } from '../engine/registry';
import { i18n } from '../i18n';
import { SPEC_BY_ID } from '../levels/registry';
import { LIB_SPECS } from '../levels/library_stages';
import { atomBalance } from '../sim/chem/stoich';
import type { EqState } from '../state';
import { LIBRARY, LIBRARY_CUT } from './catalogue';

/** Unit types a stage offers: its parts rack plus what its setup pre-builds. */
function offered(stage: string): Set<string> {
  const env = new Env<EqState>(GAME);
  env.reset({ seed: 1, level: stage, mode: 'learner' });
  return new Set([...(env.state.palette ?? []), ...env.state.flowsheet.units.map((u) => u.type)]);
}

describe('Chemical Library catalogue', () => {
  it('ids are unique, every entry has a stage that exists and is one of its routes\' stages', () => {
    expect(new Set(LIBRARY.map((e) => e.id)).size).toBe(LIBRARY.length);
    for (const e of LIBRARY) {
      expect(SPEC_BY_ID[e.stage], e.id).toBeDefined();
      expect(e.routes.map((r) => r.stage), e.id).toContain(e.stage);
      expect(e.provenance.length, e.id).toBeGreaterThan(20);
    }
  });
  it('every route: stage exists, reactions exist and are atom-balanced, and the product species takes part (made by the last reaction or carried through)', () => {
    for (const e of LIBRARY) for (const r of e.routes) {
      expect(SPEC_BY_ID[r.stage], `${e.id}/${r.id}`).toBeDefined();
      expect(r.reactions.length, `${e.id}/${r.id}`).toBeGreaterThan(0);
      for (const id of r.reactions) {
        const rx = findReaction(id);
        expect(rx, `${e.id}/${r.id}: ${id}`).toBeDefined();
        expect(atomBalance(rx!.nu).ok, `${e.id}/${r.id}: ${id} balanced`).toBe(true);
      }
    }
    // the main route of each entry makes its product (positive nu in one of its reactions); the burner and staircase steps of the acid and the
    // shift route are upstream steps of a longer chain and are named as such
    for (const e of LIBRARY) {
      const main = e.routes.find((r) => r.stage === e.stage)!;
      const made = main.reactions.some((id) => (findReaction(id)!.nu[e.species] ?? 0) > 0) || (e.id === 'nitric_acid');   // HNO3: the absorber is a fixed-recovery block (no catalogue reaction)
      expect(made, e.id).toBe(true);
      expect(SPECIES[e.species], e.id).toBeDefined();
    }
  });
  it('every block is a real unit type and the route\'s stage offers it', () => {
    for (const e of LIBRARY) for (const r of e.routes) {
      const have = offered(r.stage);
      for (const blk of r.blocks) {
        expect(UNIT_TYPES, `${e.id}/${r.id}: ${blk.unit}`).toContain(blk.unit);
        if (blk.hall === true) {   // equipment that stands in the stage's hall plant: a library stage only, and it has a name of its own
          expect(r.stage.startsWith('LIB_'), `${e.id}/${r.id}: a hall block on a library stage`).toBe(true);
          expect(typeof blk.label === 'string' && blk.label !== '', `${e.id}/${r.id}: ${blk.unit} hall block has a label`).toBe(true);
          continue;
        }
        expect(have.has(blk.unit), `${e.id}/${r.id}: ${r.stage} offers ${blk.unit}`).toBe(true);
      }
      expect(r.blocks.some((x) => x.role === 'reactor'), `${e.id}/${r.id} has a reactor`).toBe(true);
    }
  });
  it('the campaign chemicals open campaign jobs; every LIB_ stage has exactly one Library entry', () => {
    for (const sp of LIB_SPECS) expect(LIBRARY.filter((e) => e.stage === sp.id).length, sp.id).toBe(1);
    for (const e of LIBRARY.filter((x) => !x.stage.startsWith('LIB_'))) expect(e.stage, e.id).toMatch(/^L\d\d$/);
  });
  it('every name, used-for and route line exists in the strings; cut chemicals are not on the shelf and say why', () => {
    for (const e of LIBRARY) {
      for (const k of [`lib.${e.id}.name`, `lib.${e.id}.used`, ...e.routes.map((r) => `lib.${e.id}.route.${r.id}`)]) expect(i18n.has(k), k).toBe(true);
    }
    for (const c of LIBRARY_CUT) {
      expect(LIBRARY.some((e) => e.id === c.id), c.id).toBe(false);
      expect(c.reason.length, c.id).toBeGreaterThan(40);
    }
  });
});

describe('the library query', () => {
  it('returns one card per entry with the fields the Library screen reads, every stage existing', () => {
    const env = new Env<EqState>(GAME);
    env.reset({ seed: 1, level: 'L01', mode: 'learner' });
    const q = env.engine.q('library') as any;
    expect(q.title).toBe('Chemical Library');
    expect(q.cards.length).toBe(LIBRARY.length);
    expect(q.cards.map((c: any) => c.family)).toEqual([...q.cards.map((c: any) => c.family)].sort((a: string, b: string) => (a === b ? 0 : a === 'inorganic' ? -1 : 1)));
    for (const c of q.cards) {
      expect(Object.keys(c).sort()).toEqual(['family', 'familyText', 'formula', 'formulaText', 'id', 'library', 'name', 'provenance', 'routes', 'species', 'stage', 'stageExists', 'stageTitle', 'usedFor']);
      expect(c.stageExists, c.id).toBe(true);
      expect(c.stageTitle.length, c.id).toBeGreaterThan(2);
      for (const r of c.routes) {
        expect(Object.keys(r).sort()).toEqual(['blocks', 'id', 'name', 'reactions', 'stage', 'stageExists', 'stageTitle']);
        for (const x of r.reactions) expect(x.equation, x.id).toMatch(/[⇌→]/);
        for (const x of r.blocks) { expect(Object.keys(x).sort()).toEqual(['hall', 'role', 'roleText', 'unit', 'unitText']); expect(x.unitText.startsWith('label.unit.')).toBe(false); expect(x.unitText.startsWith('lib.part.')).toBe(false); expect(x.roleText.startsWith('lib.role.')).toBe(false); }   // unitText: the part's name as the parts rack shows it (a missing key would print the key)
      }
    }
    const st = q.cards.find((c: any) => c.id === 'styrene');
    expect(st).toMatchObject({ formulaText: 'C₈H₈', stage: 'LIB_STYRENE', library: true, stageTitle: 'Styrene' });
    expect(st.routes[0].reactions[0].equation).toBe('C₈H₁₀ ⇌ C₈H₈ + H₂');
    const ea = q.cards.find((c: any) => c.id === 'ethyl_acetate');
    expect(ea.routes[0].reactions[0].equation).toBe('CH₃COOH(l) + C₂H₅OH(l) ⇌ CH₃COOC₂H₅(l) + H₂O(l)');
    // the second shelf (library_oracles.py section 3): each card opens its stage and shows its reaction
    const shelf2: [string, string, string, string][] = [
      ['dimethyl_ether', 'LIB_DME', 'Dimethyl ether', '2 CH₃OH ⇌ CH₃OCH₃ + H₂O'], ['cyclohexane', 'LIB_CYCLOHEXANE', 'Cyclohexane', 'C₆H₆ + 3 H₂ ⇌ C₆H₁₂'],
      ['ethylbenzene', 'LIB_ETHYLBENZENE', 'Ethylbenzene', 'C₆H₆ + C₂H₄ ⇌ C₈H₁₀'], ['propylene', 'LIB_PROPYLENE', 'Propylene', 'C₃H₈ ⇌ C₃H₆ + H₂'],
      ['ethylene', 'LIB_ETHYLENE', 'Ethylene', 'C₂H₆ ⇌ C₂H₄ + H₂'], ['isobutene', 'LIB_ISOBUTENE', 'Isobutene', 'C₄H₁₀ ⇌ C₄H₈ + H₂'],
    ];
    for (const [id, stage, title, eq] of shelf2) {
      const c = q.cards.find((x: any) => x.id === id);
      expect(c, id).toMatchObject({ stage, library: true, stageTitle: title, family: 'organic' });
      expect(c.routes[0].reactions[0].equation, id).toBe(eq);
    }
  });
  it('is deterministic and does not touch the state', () => {
    const env = new Env<EqState>(GAME);
    env.reset({ seed: 1, level: 'LIB_STYRENE', mode: 'learner' });
    const before = JSON.stringify(env.state);
    expect(JSON.stringify(env.engine.q('library'))).toBe(JSON.stringify(env.engine.q('library')));
    expect(JSON.stringify(env.state)).toBe(before);
  });
});
