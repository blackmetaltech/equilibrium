// Levels: setup, goal, failure rule and a solver bot per level (DESIGN §2.6). Chapter 1 (L00-L04) lives in src/levels/*; the rest arrives in M2/M3.
// Each level reads prices and limits only by key from `NewGameCtx.region` (src/regions/data.ts), never as numbers.
import type { Level } from '@core/kit';
import type { EqState } from './state';
import { baseState } from '@core/kit';
import { t } from './i18n';
import { blankState } from './state';
import { SPECS, levelOf } from './levels/registry';

/** The Works map shows `note.1` as the brief: its {placeholders} are filled from the level's own textVars on a design-phase state (read when the list is built, not at import). */
export const LEVELS: Level<EqState>[] = SPECS.map((spec) => {
  const lv = levelOf(spec);
  if (spec.textVars) Object.defineProperty(lv, 'brief', { enumerable: true, get: () => t(`lv.${spec.id}.note.1`, spec.textVars!(blankState(baseState('equilibrium', 0, 'learner', 'global')))) });
  return lv;
});
