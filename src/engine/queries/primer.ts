// The concept primer queries (src/engine/primers): the card catalogue with its text, the cards a stage should show, and one live demo.
// Pure: reads the card table, the locale and the demo functions; never touches the state except to name the stage order.
import type { QueryFn } from '@core/kit';
import { t } from '../../i18n';
import { CARDS, CARD_BY_ID, PRIMER_CHAPTERS, cardsOfStage, dueCards, offerPlan, ownPlan } from '../primers/cards';
import { STOPS, STOPS47, STOPS810, demo } from '../primers/demos';
import { SPECS } from '../../levels/registry';
import type { EqState } from '../../state';

const has = (k: string): boolean => t(k) !== k;
/** The card chrome (pr.<key>): kickers, page counters, the keys, the Concepts list. */
const UI_KEYS = ['kicker', 'kicker.basics', 'kicker.again', 'page', 'step', 'skip', 'back', 'next', 'go', 'close', 'try', 'list.title', 'list.sub', 'list.ch', 'list.ch0', 'list.lib', 'list.career', 'again', 'err.solve', 'basics.title', 'basics.sub', 'continue', 'list.unread', 'guess', 'show', 'saw'];
/** Values a card's caption may name (the demo's own setup, so no number on a card is typed in the text). */
const CAP_VARS: Record<string, Record<string, number>> = {
  night: { P: STOPS.night.P }, duty: { bar: 10 }, ceiling: { P: STOPS.both.P, T: STOPS.both.T }, partial: { T: STOPS.kp.T },
  inerts: { P: STOPS.inerts.P, T: STOPS.inerts.T }, excess: { P: STOPS.excess.P, T: STOPS.excess.T }, bed: { P: STOPS.bed.P }, kp: { T: STOPS.kp.T },
  rate: { P: STOPS47.rate.P }, arrhenius: { dT: STOPS47.arrh.step }, catalyst: { T: STOPS47.cat.T, P: STOPS47.cat.P }, recycle: { P: STOPS47.recycle.P }, purge: { P: STOPS47.purge.P, T: STOPS47.purge.T },
  tube: { P: STOPS47.tube.P, T: STOPS47.tube.Tin }, column: { P: STOPS47.column.P, xB: 100 * STOPS47.column.xB }, reformer: { P: STOPS47.reformer.P, Tin: STOPS47.reformer.Tin },
  vote: { T: STOPS810.vote.tripK }, pump: { dz: STOPS810.pump.dz },
};

function cardOut(id: string) {
  const c = CARD_BY_ID[id];
  if (c === undefined) return null;
  const steps = Array.from({ length: c.steps }, (_, i) => t(`pr.${id}.s${i + 1}`));
  const first = SPECS.find((s) => c.stages.includes(s.id));
  return {
    id, chapter: c.chapter, title: t(`pr.${id}.title`), summary: t(`pr.${id}.sum`), question: t(`pr.${id}.q`), steps, saw: has(`pr.${id}.saw`) ? t(`pr.${id}.saw`) : '', demo: c.demo, demoAt: c.demoAt ?? c.steps - 1, found: c.found === true, needs: [...c.needs],
    stages: [...c.stages], firstStage: first?.id ?? c.stages[0] ?? '',
    caption: has(`pr.${id}.cap`) ? t(`pr.${id}.cap`, CAP_VARS[id] ?? {}) : '', formula: has(`pr.${id}.f`) ? t(`pr.${id}.f`) : '',
  };
}

export const primerQueries: Record<string, QueryFn<EqState>> = {
  /** Every card in play order with its text, the chapters that have cards, and the card chrome strings. */
  primers: () => ({ cards: CARDS.map((c) => cardOut(c.id)), chapters: [...PRIMER_CHAPTERS], ui: Object.fromEntries(UI_KEYS.map((k) => [k, t(`pr.${k}`, { n: '{n}', of: '{of}' })])) }),
  /** One card (null when unknown). */
  primerCard: (_s, id: unknown) => cardOut(String(id)),
  /** The cards a stage brings in (`own`), the cards owed now given those already offered (`due`, foundations first), and how to offer them:
   *  `cards` in full and `basics` as the rows of one screen before them (when more than two are owed). */
  primerDue: (_s, stage: unknown, seen: unknown) => {
    const sn = Array.isArray(seen) ? seen.map(String) : [];
    return { own: cardsOfStage(String(stage)), due: dueCards(String(stage), sn), ...offerPlan(String(stage), sn), ownPlan: ownPlan(String(stage)) };
  },
  /** A live demo at a stop: primerDemo(kind, i, j) with control stop indices (-1 = the demo's default). */
  primerDemo: (_s, kind: unknown, i: unknown, j: unknown) => demo(String(kind), i === undefined ? -1 : Number(i), j === undefined ? -1 : Number(j)),
};
