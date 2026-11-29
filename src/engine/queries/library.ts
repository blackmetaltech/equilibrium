// The Chemical Library query (the Library screen): one card per chemical, with its routes (reactions and lego blocks) and the stage that opens to
// make it. Pure: reads the catalogue (src/library/catalogue.ts), the reaction catalogue and the level registry; every sentence is a key.
import type { QueryFn } from '@core/kit';
import { findReaction } from '../../data/reactions';
import { t } from '../../i18n';
import { LIBRARY, type LibEntry } from '../../library/catalogue';
import { SPEC_BY_ID } from '../../levels/registry';
import type { EqState } from '../../state';
import { speciesName } from '../solved';

const SUB = '₀₁₂₃₄₅₆₇₈₉';
/** "CH3COOC2H5" -> "CH₃COOC₂H₅". */
export const subscript = (f: string): string => f.replace(/[0-9]/g, (d) => SUB[Number(d)]!);

/** A catalogue equation in player names: "C₈H₁₀ ⇌ C₈H₈ + H₂". */
function equationText(id: string): string {
  const r = findReaction(id);
  if (r === undefined) return id;
  const side = (sign: number): string => Object.entries(r.nu).filter(([, v]) => v * sign > 0).map(([k, v]) => `${Math.abs(v) === 1 ? '' : `${Math.abs(v)} `}${speciesName(k)}`).join(' + ');
  return `${side(-1)} ${r.reversible ? '⇌' : '→'} ${side(1)}`;
}

const stageOf = (id: string): { stage: string; stageExists: boolean; stageTitle: string } => {
  const exists = SPEC_BY_ID[id] !== undefined;
  return { stage: id, stageExists: exists, stageTitle: exists ? t(`lv.${id}.title`) : '' };
};

function card(e: LibEntry) {
  return {
    id: e.id, name: t(`lib.${e.id}.name`), formula: e.formula, formulaText: subscript(e.formula), family: e.family, familyText: t(`lib.family.${e.family}`),
    usedFor: t(`lib.${e.id}.used`), species: e.species, ...stageOf(e.stage), library: e.stage.startsWith('LIB_'),
    routes: e.routes.map((r) => ({
      id: r.id, name: t(`lib.${e.id}.route.${r.id}`), ...stageOf(r.stage),
      reactions: r.reactions.map((id) => ({ id, equation: equationText(id) })),
      blocks: r.blocks.map((x) => ({ role: x.role, roleText: t(`lib.role.${x.role}`), unit: x.unit, unitText: x.label !== undefined ? t(`lib.part.${x.label}`) : t(`label.unit.${x.unit}`), hall: x.hall === true })),
    })),
    provenance: e.provenance,
  };
}

export const libraryQueries: Record<string, QueryFn<EqState>> = {
  /** Every Library card, inorganic first then organic, in catalogue order. */
  library: () => ({ title: t('lib.title'), cards: [...LIBRARY.filter((e) => e.family === 'inorganic'), ...LIBRARY.filter((e) => e.family === 'organic')].map(card) }),
};
