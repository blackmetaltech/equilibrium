// Concept primer cards: which idea opens before which stage, what each card needs first, and which live demo it carries.
// Text lives in src/locales/en/primers.ts (pr.<id>.title, pr.<id>.s1..sN, optional pr.<id>.cap and pr.<id>.f). docs/PRIMERS.md is the map for people.
//
// Rules (tested in primers.test.ts and src/primer-terms.test.ts):
//  - A card opens before the first stage that needs it, once per save; it can be opened again from the stage and from the Concepts list.
//  - Foundations first: every card a card needs opens before it (in play order, or in the same gate for a Library stage), and a technical word
//    never reaches the player, on a card or in a stage's text, before the card that teaches it (TERMS).
//  - Two to four steps; the live demo comes in at `demoAt` (default: the last step) and is shown from the first step with its controls dimmed.
//  - Every number on a card comes from the demo (src/engine/primers/demos.ts); the step text carries no digits.

export interface CardDef {
  id: string;
  chapter: number;
  /** The stages this card opens before (the first time one of them starts on this save). */
  stages: readonly string[];
  /** Cards that must have opened before this one (the gate adds any not yet seen, in order). */
  needs: readonly string[];
  demo: string;
  steps: number;
  demoAt?: number;
  /** A foundation card (kicker "The basics"). */
  found?: boolean;
}

export const CARDS: readonly CardDef[] = [
  { id: 'night', chapter: 0, stages: ['L00'], needs: [], demo: 'night', steps: 3, found: true },
  { id: 'moles', chapter: 1, stages: ['L01'], needs: [], demo: 'moles', steps: 3, found: true },
  { id: 'recipe', chapter: 1, stages: ['L01'], needs: ['moles'], demo: 'recipe', steps: 3, found: true },
  { id: 'air', chapter: 1, stages: ['L02'], needs: ['recipe'], demo: 'air', steps: 3 },
  { id: 'atoms', chapter: 1, stages: ['L03'], needs: ['air'], demo: 'atoms', steps: 3 },
  { id: 'limiting', chapter: 1, stages: ['L04'], needs: ['air'], demo: 'limiting', steps: 3 },
  { id: 'heat', chapter: 2, stages: ['L05'], needs: ['recipe'], demo: 'heat', steps: 3 },
  { id: 'duty', chapter: 2, stages: ['L05'], needs: ['heat'], demo: 'duty', steps: 3 },
  { id: 'flame', chapter: 2, stages: ['L06'], needs: ['duty', 'air'], demo: 'flame', steps: 3 },
  { id: 'hess', chapter: 2, stages: ['L07'], needs: ['heat'], demo: 'hess', steps: 3 },
  { id: 'hx', chapter: 2, stages: ['L08'], needs: ['duty'], demo: 'hx', steps: 3 },
  { id: 'bomb', chapter: 2, stages: ['L09'], needs: ['heat'], demo: 'bomb', steps: 3 },
  { id: 'gibbs', chapter: 2, stages: ['L09'], needs: ['heat'], demo: 'gibbs', steps: 3 },
  { id: 'ceiling', chapter: 3, stages: ['L10', 'LIB_ETHYL_ACETATE', 'LIB_STYRENE', 'LIB_DME', 'LIB_CYCLOHEXANE', 'LIB_ETHYLBENZENE', 'LIB_PROPYLENE', 'LIB_ETHYLENE', 'LIB_ISOBUTENE'], needs: ['night', 'recipe'], demo: 'both', steps: 3 },
  { id: 'partial', chapter: 3, stages: ['L10', 'LIB_STYRENE', 'LIB_CYCLOHEXANE', 'LIB_PROPYLENE', 'LIB_ETHYLENE', 'LIB_ISOBUTENE', 'LIB_ETHYLBENZENE'], needs: ['air', 'ceiling'], demo: 'partial', steps: 3 },
  { id: 'shift', chapter: 3, stages: ['L10', 'LIB_ETHYL_ACETATE', 'LIB_STYRENE', 'LIB_DME', 'LIB_CYCLOHEXANE', 'LIB_PROPYLENE', 'LIB_ETHYLENE', 'LIB_ISOBUTENE', 'LIB_ETHYLBENZENE'], needs: ['ceiling', 'partial', 'heat'], demo: 'equil', steps: 3 },
  { id: 'inerts', chapter: 3, stages: ['L11', 'LIB_STYRENE'], needs: ['shift'], demo: 'inerts', steps: 3 },
  { id: 'excess', chapter: 3, stages: ['L12', 'LIB_ETHYL_ACETATE', 'LIB_ETHYLBENZENE'], needs: ['ceiling'], demo: 'excess', steps: 3 },
  { id: 'kp', chapter: 3, stages: ['L12', 'L14'], needs: ['partial', 'ceiling'], demo: 'kp', steps: 3 },
  { id: 'bed', chapter: 3, stages: ['L13', 'LIB_PROPYLENE'], needs: ['shift', 'flame'], demo: 'bed', steps: 3 },
  { id: 'rate', chapter: 4, stages: ['L15'], needs: ['ceiling'], demo: 'rate', steps: 3 },
  { id: 'arrhenius', chapter: 4, stages: ['L16'], needs: ['rate'], demo: 'arrh', steps: 3 },
  { id: 'catalyst', chapter: 4, stages: ['L17'], needs: ['arrhenius', 'shift'], demo: 'cat', steps: 3 },
  { id: 'halflife', chapter: 4, stages: ['L18'], needs: ['arrhenius'], demo: 'halflife', steps: 3 },
  { id: 'recycle', chapter: 5, stages: ['L19'], needs: ['ceiling'], demo: 'recycle', steps: 3 },
  { id: 'purge', chapter: 5, stages: ['L20', 'CAREER_FIX_NH3_INERTS'], needs: ['recycle', 'inerts'], demo: 'purge', steps: 3 },
  { id: 'condense', chapter: 5, stages: ['L21'], needs: ['partial'], demo: 'condense', steps: 3 },
  { id: 'tube', chapter: 5, stages: ['L22'], needs: ['rate', 'heat', 'bed'], demo: 'tube', steps: 3 },
  { id: 'sn', chapter: 5, stages: ['L22'], needs: ['recipe'], demo: 'sn', steps: 3 },
  { id: 'column', chapter: 5, stages: ['L23'], needs: ['condense'], demo: 'column', steps: 3 },
  { id: 'runaway', chapter: 6, stages: ['L24'], needs: ['heat', 'arrhenius'], demo: 'runaway', steps: 3 },
  { id: 'relief', chapter: 6, stages: ['L24', 'L27'], needs: ['partial'], demo: 'relief', steps: 3 },
  { id: 'perton', chapter: 6, stages: ['L25'], needs: ['recycle'], demo: 'perton', steps: 3 },
  { id: 'flammable', chapter: 6, stages: ['L26'], needs: ['air'], demo: 'flammable', steps: 3 },
  { id: 'reformer', chapter: 7, stages: ['L28'], needs: ['excess', 'gibbs'], demo: 'reformer', steps: 3 },
  { id: 'feedback', chapter: 8, stages: ['L29'], needs: [], demo: 'feedback', steps: 3 },
  { id: 'tuning', chapter: 8, stages: ['L30'], needs: ['feedback'], demo: 'tuning', steps: 3 },
  { id: 'ratio', chapter: 8, stages: ['L31'], needs: ['recipe'], demo: 'ratio', steps: 3 },
  { id: 'cascade', chapter: 8, stages: ['L32'], needs: ['tuning'], demo: 'cascade', steps: 3 },
  { id: 'vote', chapter: 8, stages: ['L33'], needs: [], demo: 'vote', steps: 3 },
  { id: 'hazop', chapter: 9, stages: ['L34'], needs: [], demo: 'hazop', steps: 3 },
  { id: 'inerting', chapter: 9, stages: ['L35'], needs: ['flammable', 'purge'], demo: 'inerting', steps: 3 },
  { id: 'gastest', chapter: 9, stages: ['L36'], needs: ['flammable', 'purge'], demo: 'gastest', steps: 3 },
  { id: 'balance', chapter: 9, stages: ['L37'], needs: ['recipe'], demo: 'balance', steps: 3 },
  { id: 'critical', chapter: 9, stages: ['L38'], needs: [], demo: 'critical', steps: 3 },
  { id: 'pump', chapter: 10, stages: ['L39'], needs: [], demo: 'pump', steps: 3 },
  { id: 'margin', chapter: 11, stages: ['CAREER'], needs: ['perton'], demo: 'margin', steps: 3 },
  { id: 'upkeep', chapter: 11, stages: ['CAREER'], needs: ['margin'], demo: 'upkeep', steps: 3 },
];

export const CARD_BY_ID: Readonly<Record<string, CardDef>> = Object.fromEntries(CARDS.map((c) => [c.id, c]));

/** Chapters whose stages all have their cards (every chapter now; 11 is the Career, listed as "The Works" in the Concepts list). */
export const PRIMER_CHAPTERS: readonly number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];   // 11 is the Career

/** The cards a stage introduces, in card order. */
export const cardsOfStage = (stage: string): string[] => CARDS.filter((c) => c.stages.includes(stage)).map((c) => c.id);

/** The cards to show before `stage` given the cards already seen: the stage's own cards and every card they need that has not been seen,
 *  foundations first (catalogue order, which is play order). */
export function dueCards(stage: string, seen: readonly string[]): string[] {
  const want = new Set<string>();
  const add = (id: string): void => {
    if (want.has(id) || seen.includes(id)) return;
    want.add(id);
    for (const n of CARD_BY_ID[id]?.needs ?? []) add(n);
  };
  for (const id of cardsOfStage(stage)) add(id);
  return CARDS.map((c) => c.id).filter((id) => want.has(id));
}

/** Most full cards one stage opens. A stage that owes more shows its own newest cards (the last of them in play order, the ones closest to
 *  the stage) and lists the rest as one "Basics this job uses" screen before them. */
export const MAX_FULL_CARDS = 2;

/** What to offer before `stage` given the cards already offered: `cards` open in full, in play order; `basics` are listed as rows on one
 *  screen that comes first (foundations first). Every owed card is in exactly one of the two, so a card is always offered before the stage
 *  that uses its words. A stage that owes at most MAX_FULL_CARDS shows them all in full, as before. */
export function offerPlan(stage: string, seen: readonly string[]): { cards: string[]; basics: string[] } {
  return split(stage, dueCards(stage, seen));
}

/** The same split for opening a stage's own cards again ("Concepts for this job"): never more than two in full. */
export function ownPlan(stage: string): { cards: string[]; basics: string[] } {
  return split(stage, cardsOfStage(stage));
}

function split(stage: string, list: string[]): { cards: string[]; basics: string[] } {
  if (list.length <= MAX_FULL_CARDS) return { cards: list, basics: [] };
  const own = list.filter((id) => cardsOfStage(stage).includes(id));
  const cards = own.slice(-MAX_FULL_CARDS);
  return { cards, basics: list.filter((id) => !cards.includes(id)) };
}
