// Concept primers, term order (owner 11-30; the GRID rule): a technical word never reaches the player before the card that teaches it.
//  - A card may use a word only if it teaches it itself or a card it needs (directly or further back) teaches it: the gate always shows those first.
//  - A campaign stage's text (brief, goals, coach lines, Call it, stars, alarms, lesson) may use a word only if its card opens at that stage or earlier.
//  - A Chemical library stage can be opened at any time, so its words must be taught by the cards its own gate offers on a fresh save. A card is
//    offered when it opens in full or is listed on the stage's "Basics this job uses" screen (a stage that owes more than two cards lists the
//    older ones there); either way it is offered before the stage that uses its words.
// TERMS is the educator's map: word (regular expression) -> the card that first teaches it. The card text must contain the word.
import { describe, expect, it } from 'vitest';
import { en } from './locales/en';
import { SPECS } from './levels/registry';
import { CARDS, CARD_BY_ID, offerPlan } from './engine/primers/cards';

export const TERMS: [RegExp, string][] = [
  [/\bmol(e|es)?\b|\bkmol\b|\bkilomoles?\b/i, 'moles'],
  [/molar mass/i, 'moles'],
  [/\blimiting\b/i, 'recipe'],
  [/mole fraction|mole percent/i, 'air'],
  [/\bexcess\b/i, 'air'],
  [/catalyst/i, 'night'],
  [/equilibri/i, 'night'],
  [/ΔH|heat of reaction/i, 'heat'],
  [/gives? off heat|takes? (in )?heat|exotherm|endotherm/i, 'heat'],
  [/\bduty\b/i, 'duty'],
  [/adiabatic/i, 'flame'],
  [/\bHess\b/i, 'hess'],
  [/\bapproach\b/i, 'hx'],
  [/ΔU/, 'bomb'],
  [/ΔG|ΔS|entropy|Gibbs/i, 'gibbs'],
  [/\bconversion\b/i, 'ceiling'],
  [/equilibrium constant/i, 'ceiling'],
  [/partial pressure/i, 'partial'],
  [/bar\(a\)|\babsolute\b|\bgauge\b/i, 'partial'],
  [/\binerts?\b/i, 'inerts'],
  [/\bdry\b/i, 'excess'],
  [/light-?off|lights? off/i, 'night'],
  [/\bsinter/i, 'bed'],
  [/Le Chatelier/i, 'shift'],
  [/\bKp\b|\bK_p\b|K<sub>p/, 'kp'],
  // chapters 4 to 7
  [/rate constant/i, 'arrhenius'],
  [/activation energy|\bEa\b/i, 'arrhenius'],
  [/Arrhenius/i, 'arrhenius'],
  [/half-?life/i, 'halflife'],
  [/first[- ]order/i, 'halflife'],
  [/\brecycl/i, 'recycle'],
  [/overall conversion|per[- ]pass/i, 'recycle'],
  [/\bpurge/i, 'purge'],
  [/vapou?r pressure|Raoult/i, 'condense'],
  [/hot spot/i, 'tube'],
  [/stoichiometric number/i, 'sn'],
  [/relative volatility|azeotrope/i, 'column'],
  [/heat made|heat removed|runaway/i, 'runaway'],
  [/flammab/i, 'flammable'],
  [/relief capacity|relieving|set pressure|accumulation/i, 'relief'],
  [/steam[- ]to[- ]carbon(?! (mon|di)oxide)/i, 'reformer'],
  // chapters 8 to 10 and the Career
  [/\boffset\b/i, 'feedback'],
  [/\bintegral\b/i, 'feedback'],
  [/dead time|bump test|\blambda\b/i, 'tuning'],
  [/ratio station|\bfollower\b|\bleader\b/i, 'ratio'],
  [/\bcascade\b|\bslave\b|\bmaster\b/i, 'cascade'],
  [/\bvot(e|es|ing)\b|\b[0-9]oo[0-9]\b/i, 'vote'],
  [/HAZOP|guide words?/i, 'hazop'],
  [/inerting|oxygen limit|limiting oxygen/i, 'inerting'],
  [/gas test|\bLEL\b|lower explosive limit/i, 'gastest'],
  [/reconcil|gross error|normalised adjustment/i, 'balance'],
  [/critical path/i, 'critical'],
  [/system curve|pump curve|static head/i, 'pump'],
  [/operating margin|margin per tonne|rate dial/i, 'margin'],
  [/\binspections?\b|catalyst wear/i, 'upkeep'],
];

const ORDER = SPECS.filter((s) => !s.id.startsWith('LIB_')).map((s) => s.id);
const campaignAt = (card: string): number => Math.min(...CARD_BY_ID[card]!.stages.map((s) => ORDER.indexOf(s)).filter((i) => i >= 0));
const cardText = (id: string): string => Object.entries(en).filter(([k]) => k.startsWith(`pr.${id}.`)).map(([, v]) => v).join(' \n ');
/** A stage's player text, with the {placeholders} taken out (they are variable names, not words the player reads). */
const stageTexts = (id: string): [string, string][] => Object.entries(en).filter(([k]) => k.startsWith(`lv.${id}.`)).map(([k, v]) => [k, v.replace(/\{\w+\}/g, '…')]);
function closure(id: string, out = new Set<string>()): Set<string> {
  for (const n of CARD_BY_ID[id]?.needs ?? []) if (!out.has(n)) { out.add(n); closure(n, out); }
  return out;
}

describe('technical words wait for their concept card', () => {
  it('every term maps to a card, and that card uses the word', () => {
    const missing: string[] = [];
    for (const [re, card] of TERMS) {
      expect(CARD_BY_ID[card], card).toBeDefined();
      if (!re.test(cardText(card))) missing.push(`${card} does not use ${re}`);
    }
    expect(missing).toEqual([]);
  });
  it('no card uses a word before the card that teaches it (only its own words and those of the cards it needs)', () => {
    const bad: string[] = [];
    for (const c of CARDS) {
      const ok = closure(c.id).add(c.id), txt = cardText(c.id);
      for (const [re, teach] of TERMS) if (!ok.has(teach) && re.test(txt)) bad.push(`${c.id}: "${txt.match(re)![0]}" is taught by ${teach}, which ${c.id} does not need`);
    }
    expect(bad).toEqual([]);
  });
  it('no campaign stage uses a word before its card has opened', () => {
    const bad: string[] = [];
    for (const [re, card] of TERMS) {
      const at = campaignAt(card);
      for (const id of ORDER.slice(0, Math.max(0, at))) for (const [k, v] of stageTexts(id)) if (re.test(v)) bad.push(`${k}: "${v.match(re)![0]}" before the ${card} card (${ORDER[at]})`);
    }
    expect(bad).toEqual([]);
  });
  it('a card is offered (in full or as a basics row) at the stage where it first opens in the campaign, never later', () => {
    const seen: string[] = [], at: Record<string, number> = {};
    ORDER.forEach((id, i) => { const p = offerPlan(id, seen); for (const c of [...p.basics, ...p.cards]) at[c] = i; seen.push(...p.basics, ...p.cards); });
    for (const c of CARDS) expect(at[c.id], `${c.id} is offered in the campaign at ${ORDER[campaignAt(c.id)]}`).toBe(campaignAt(c.id));
  });
  it('a Chemical library stage uses only words its own gate offers (card or basics row) on a fresh save', () => {
    const bad: string[] = [];
    for (const s of SPECS.filter((x) => x.id.startsWith('LIB_'))) {
      const p = offerPlan(s.id, []);
      const due = new Set([...p.basics, ...p.cards]);
      for (const [re, card] of TERMS) if (!due.has(card)) for (const [k, v] of stageTexts(s.id)) if (re.test(v)) bad.push(`${k}: "${v.match(re)![0]}" needs the ${card} card, not offered by ${s.id}'s gate`);
    }
    expect(bad).toEqual([]);
  });
});
