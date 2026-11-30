# Concept cards (primers)

The owner, after playing GRID (11-29): "it seems like the chapters needed some theoretical understanding building before the stages introducing
new concepts start, or maybe a popup with diagrams or demonstrations". This applies to every game. This file is the map for EQUILIBRIUM: which idea
each card teaches, which stage it opens before, what it needs first, and the order in which words are introduced.

## What a card is

- A holo-table worksheet that opens over the lab **before** a stage that brings in a new idea, once per save, ahead of the briefing (the lab's
  briefing card, the notebook, or the glass brief of the slice stages L00 and L14). If the idea needs earlier cards the player has not seen
  (a Chemical library stage opened early), those open first, in play order.
- Two to four short steps on the right; a live demonstration on the left whose every number is computed by the engine (`primerDemo` query,
  `src/engine/primers/demos.ts`). Before the demo step its chips are shown dimmed, so the card keeps one size and the keys never move.
- Guess first: on the demo step the card asks one short question (`pr.<id>.q`, one per card) under the picture, and the readout values (and the
  picture's numerals: bar totals, mass notes, point and arrow values) are dashes until a chip or the Show key is pressed. After that everything
  is as before and the numbers are the engine's. What the picture itself would answer is left off until then too (`PrimerPic.GUESS`, one rule per demo):
  the curves and the point (night, flame, gibbs, shift, inerts, excess, bed's own line), the bars' heights (moles, air's gas out, limiting, partial),
  the "after" box's molecules (recipe, atoms, reactions run both ways), a ladder's later levels and its arrows (heat, hess, bomb). Axes, titles, labels
  and the start state stay; a hidden bar or level is an empty dashed outline. Duty, hx and kp keep their picture: their answer (steam, heat moved,
  Kp) is a readout only. `primer_flow` asks the node (`answer_all`, `answer_drawn`), never pixels. Skip, Back and Next do not move.
  `src/engine/primers/primers.test.ts` holds each question's answer against the demo's numbers.
- No card wall: a stage that owes more than two cards (a first Chemical library stage on a fresh save) opens its own newest two in full and,
  before them, one "Basics this job uses" screen in the same frame. It lists the other owed cards as rows (title and one-line summary,
  `pr.<id>.sum`); a row opens its card and comes back; Continue goes on. Everything owed is marked offered when the screen opens, so none comes
  up by itself again; a card that was only listed and never opened is marked "unread" in the Concepts list (`primers_read` in the settings
  file; a save from before counts every offered card as read). "Concepts for this job" follows the same rule. `offerPlan` / `ownPlan` in
  `src/engine/primers/cards.ts`; the stage's own cards kept in full are the last two in play order (the ones closest to the stage).
- Reopened (Concepts list, "Concepts for this job"): the left key says Close until the last step, where it goes and the right key says Close, so there is one Close; Back and Next keep their places.
- Skip (or Esc / pad B) closes it; Back and Next walk the steps (Left / Right, Page Up / Down, pad LB / RB). The last key says "To the job".
- Opened again from the briefing card and the notebook ("Concepts for this job") and from the pause menu (Concepts: every card, by chapter).
- Seen (offered) cards are kept with the settings (`eq_settings.cfg`, keys `primers` and `primers_read`); `make run SAVE=fresh` starts with none seen. The cards do not open by
  themselves under test scripts or shot runs (`CB_PRIMERS=1` forces them on, `CB_PRIMERS=0` off).
- Code: `src/engine/primers/cards.ts` (table), `demos.ts` (demos), `src/engine/queries/primer.ts` (queries), `src/locales/en/primers.ts` (text),
  `godot/ui/primers/primer_card.gd`, `primer_pic.gd`, `primer_list.gd`.

## The demo converter

Chapter 3 and the night-shift card use one converter throughout: carbon monoxide and hydrogen to methanol (`R3`, Cu/ZnO catalyst window from the
catalyst table). It is never a stage's own reaction in chapters 0 to 3, so its curve never shows a stage's answer, and the player meets one
converter many times instead of a new one on every card. The night-shift card says so: "Yours tonight makes ammonia; its curve has the same shape."

## One colour per quantity

The same colour means the same quantity on every card: in the picture, the readouts and the legend under the picture. Species use none of these:
four neutrals (bone, slate, sage, warm grey) with a mark (filled, ring, core dot), and always a name.

| quantity | colour | where |
|---|---|---|
| amount (mol, kmol, mole fraction) | sky `#7FD4FF` | bars of kilomoles, mole-percent readouts |
| mass (kg, t/h) | brass `#E0B05C` | mass notes under molecule boxes, steam made |
| temperature (°C, K) | coral `#FF8A65` | temperature axes, the bed's climbing line, reactor readouts |
| heat (kJ/mol, MW) | pink `#FF6FB5` | ΔH arrows, duty, ΔG |
| pressure (bar) | lavender `#B9A6FF` | partial pressures, total pressure |
| conversion and the equilibrium ceiling | teal `#3FE0CF` | the ceiling curve (the in-game Equilibrium Window's colour) |

Amber and red stay reserved for alarms.

## The cards, in play order

| # | card | title | opens before | needs | demo | the idea, and the mistake it is written against |
|---|---|---|---|---|---|---|
| 1 | `night` | A converter and its ceiling | L00 | | the demo converter's ceiling, three inlet temperatures | a converter with a catalyst; it stops at a ceiling (equilibrium) that is lower when hotter; light-off. Mistake: "more time in the converter makes more product" |
| 2 | `moles` | Count molecules, not kilograms | L01 | | same mass of five gases, kilomoles each | moles, kilomoles, molar mass. Mistake: "1 kg of hydrogen reacts with 3 kg of nitrogen" |
| 3 | `recipe` | A reaction is a recipe in moles | L01 | moles | 2 CO + O₂ → 2 CO₂ with chips for each feed | atoms and mass kept, molecules not; mole ratio; the limiting reagent. Mistake: "moles in = moles out" |
| 4 | `air` | Air, mole fractions and excess air | L02 | recipe | CO burned with 0 to 100 % excess air | air is a fifth oxygen; mole fraction; excess air dilutes. Mistake: "air is oxygen" |
| 5 | `atoms` | Atoms in, atoms out | L03 | air | five fuels (never methane or propane, L03's two) | the flue counts the fuel's C and H; O₂ used = CO₂ + ½ H₂O |
| 6 | `limiting` | Which one runs out first | L04 | air | methane and oxygen by mass | mass → moles → divide by the coefficient → smallest runs out; the excess. Mistake: "the smaller mass runs out" |
| 7 | `heat` | Reactions give off or take in heat | L05 | recipe | four reactions, three flows: ΔH and MW | ΔH per mole, sign, heat rate = moles per second × ΔH |
| 8 | `duty` | Heat duty and steam | L05 | heat | hot air cooled in a 10 bar boiler | duty in MW; steam from duty; the gas cannot go below the boiling water |
| 9 | `flame` | Where the heat goes | L06 | duty, air | methane flame, 0 to 200 % excess air | adiabatic; more gas shares the heat, so a cooler flame |
| 10 | `hess` | Heat depends only on start and end | L07 | heat | sulfur to SO₃ in one step or two | Hess's law (never L07's own carbon road) |
| 11 | `hx` | Buy the heat once | L08 | duty | counter-current exchanger, five areas | approach; heat never flows uphill; diminishing returns of area |
| 12 | `bomb` | Sealed or open: ΔU and ΔH | L09 | heat | four burnings (never methane, L09's) | ΔU = ΔH − Δn R T |
| 13 | `gibbs` | Which way a reaction wants to go | L09 | heat | steam reforming, ΔG against T | entropy; ΔG = ΔH − TΔS; where it turns |
| 14 | `ceiling` | Reactions run both ways | L10 | night, recipe | the demo converter from either side | equilibrium; conversion; K depends on temperature only. Mistake: "waiting longer raises the conversion" |
| 15 | `partial` | Partial pressure | L10 | air, ceiling | the demo converter's gas at three pressures | partial pressure = mole fraction × total; bar(a) against a gauge |
| 16 | `shift` | Heat and pressure move the ceiling | L10 | ceiling, partial, heat | ceiling curves at three pressures, six temperatures | K falls with T for heat given off; fewer gas molecules: pressure helps, equal: nothing; Le Chatelier; a catalyst never moves the ceiling |
| 17 | `inerts` | Gas that only takes up room | L11 | shift | argon in the feed, 0 to 40 % | inerts lower partial pressures; conversion against mole fraction |
| 18 | `excess` | More of one reactant | L12 | ceiling | hydrogen per carbon monoxide | excess reactant pushes the other; the two conversions part; dry basis |
| 19 | `kp` | K written with pressures | L12 (and L14) | partial, ceiling | partial pressures at three pressures, Kp from the gas against the tables | Kp; one value at one temperature; check a book against data |
| 20 | `bed` | A bed that heats itself | L13 | shift, flame | one insulated bed, four inlet temperatures (190 °C: asleep) | the adiabatic line meets the ceiling; staircase; light-off and sintering; a bed that takes heat in cools |

Played in order, each stage shows only its own cards: L00 1, L01 2, L02 1, L03 1, L04 1, L05 2, L06 1, L07 1, L08 1, L09 2, L10 3 (two in
full, the ceiling card as a basics row), L11 1, L12 2, L13 1. L14 brings nothing new (its Kp card opened at L12, where the stage's lesson first says K_p); its notebook still opens the card.

### Chemical library stages

A library stage can be opened at any time from the title, so on a fresh save it owes every card its words need, foundations first. It opens
its own newest two in full; the rest are rows on the basics screen:

| stage | in full | basics rows (fresh save) |
|---|---|---|
| Ethyl acetate | shift, excess | night, moles, recipe, air, heat, ceiling, partial (7) |
| Styrene | shift, inerts | night, moles, recipe, air, heat, ceiling, partial (7) |
| Dimethyl ether | ceiling, shift | night, moles, recipe, air, heat, partial (6) |
| Cyclohexane, Ethylene, Isobutene | partial, shift | night, moles, recipe, air, heat, ceiling (6) |
| Ethylbenzene | shift, excess | night, moles, recipe, air, heat, ceiling, partial (7) |
| Propylene | shift, bed | night, moles, recipe, air, heat, duty, flame, ceiling, partial (9) |

(The test pins the exact split: `offerPlan` in `src/engine/primers/primers.test.ts`.)

## Term order

A word never reaches the player before the card that teaches it. `src/primer-terms.test.ts` holds the map (word → card) and checks: a card uses
only its own words and those of the cards it needs; a campaign stage's text (brief, goals, coach lines, Call it, stars, alarms, lesson) uses a
word only at or after its card's stage; a card is offered at the stage where it first opens, never later; a library stage uses only words its
own fresh-save gate offers (in full or as a basics row; the test said "teaches" before the basics screen, 11-30).

| word (regular expression, abridged) | taught by |
|---|---|
| mole, kmol, kilomole; molar mass | `moles` |
| limiting | `recipe` |
| mole fraction, mole percent; excess | `air` |
| catalyst; equilibrium; light-off | `night` |
| ΔH, heat of reaction; gives off / takes in heat | `heat` |
| duty | `duty` |
| adiabatic | `flame` |
| Hess | `hess` |
| approach | `hx` |
| ΔU | `bomb` |
| ΔG, ΔS, entropy, Gibbs | `gibbs` |
| conversion; equilibrium constant | `ceiling` |
| partial pressure; bar(a), absolute, gauge | `partial` |
| Le Chatelier | `shift` |
| inert | `inerts` |
| dry | `excess` |
| Kp, K_p | `kp` |
| sinter | `bed` |

## Text rules (tested)

Sentence case; short and plain; no digits in a step (every number comes from the demo; a caption's setup numbers are filled from the demo's own
settings); no exclamation marks, no "real X", no sarcasm; a formula only on a card's last step, never in its first. No demo readout equals any
Call it answer of chapters 0 to 3 or the library stages (`src/engine/primers/primers.test.ts`, at each stage's own expert design).

## Not done

- Chapters 4 to 10 and the Career have no cards yet (kinetics, recycle and purge, safety, control, operations, line sizing). The Concepts list
  says so. A chapter gets cards whole or not at all.
- L00 and L14's glass briefs have no "Concepts for this job" key (their cards are in the Concepts list).
- Guess first hides the readouts and the picture's numerals on the demo step only. The earlier steps still show the demo's default numbers
  (chips are dimmed there), and the picture's shapes show the default state. A player who wants a blind guess still sees the first step's
  numbers. Next, if wanted: hide the numbers on every step until the first press.
- The basics screen scrolls on a phone with nine rows (the card is short there); at 1280x800 and above every row is in view.
- Species on cards use four neutrals with a mark (filled, ring, core dot), not the game's species colours, so no quantity colour means two things.

## Tests

- `src/engine/primers/primers.test.ts`: the table, the gate's order, text rules, every demo at every stop, physics checks, no answer leaks.
- `src/primer-terms.test.ts`: term order.
- `godot/tests/primer_flow.gd`: the gate on every stage in order (no stage opens more than two full cards plus one basics screen), the lab and
  library paths, the basics screen (rows, a row opens its card and returns, unread marks, fits at four sizes), keys, the Concepts list, the
  guess-first state (dashes on entry, Skip/Back/Next still, numbers the engine's after Show or a chip), every chip of every demo against the
  engine, no readout name cut, the view plate hidden under a card, and every card's every step at 1920x1080, 1280x800, 2560x1440 and the phone layout (fits, above the console band, text at
  16 px or more, picture labels apart, Skip / Back / Next in place). Minimum in `flow-min.txt`.
