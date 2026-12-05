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
| rate (rate constants, speed-up factors) | lime `#C9E85A` | k and its ratios (chapter 4 cards) |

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
| 10 | `hess` | Heat depends only on start and end | L07 | heat | carbon to CO₂ in one step or two (bug 210: the job's own road, heats from the engine) | Hess's law |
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
| 21 | `rate` | How fast, and where it stops | L15 | ceiling | copper-catalyst methanol bed, three temperatures, five amounts of catalyst | the rate falls to zero at the ceiling; more catalyst only gets nearer it; hotter is faster but lower. Not L15's ammonia |
| 22 | `arrhenius` | How rate climbs with temperature | L16 | rate | the copper catalyst's rate constant, five temperatures | k climbs steeply; the ratio of k at two temperatures gives Ea, the same from any pair |
| 23 | `catalyst` | A catalyst lowers the hill | L17 | arrhenius, shift | the same bed with Ea lowered by 0 to 20 kJ/mol | k grows by exp(ΔEa / R T); the ceiling does not move; a colder start is what raises it |
| 24 | `halflife` | Half-life of a first-order reaction | L18 | arrhenius | a first-order liquid reaction, four temperatures | half-life = ln 2 / k, the same wherever you start; warmer is shorter |
| 25 | `recycle` | Send the rest round again | L19 | ceiling | the demo converter in a loop, three temperatures | low conversion per pass, high overall; the loop's size is set by the per-pass conversion |
| 26 | `purge` | A way out for what cannot react | L20 (and the Career's fix stage) | recycle, inerts | the loop with argon in the fresh gas, purge 2 to 20 % | an inert gathers until the purge carries out what comes in; the purge also loses CO |
| 27 | `condense` | What a cold drum leaves in the gas | L21 | partial | methanol drum, four temperatures, three pressures | y = vapour pressure / total pressure over nearly pure liquid (Raoult) |
| 28 | `tube` | A cooled tube and its hot spot | L22 | rate, heat, bed | copper catalyst in a cooled tube, three water temperatures | the hot spot is near the inlet, then the gas cools; sintering; not L22's feed or coolant |
| 29 | `sn` | Is there enough hydrogen? | L22 | recipe | fresh gas of H₂, CO, CO₂ in moles per hundred | SN = (H₂ − CO₂) / (CO + CO₂); two is exactly enough |
| 30 | `column` | Stages, volatility and the azeotrope | L23 | condense | ethanol and water at 2 bar (L23 is at 1 atm), four tops | relative volatility falls toward one; an azeotrope is a wall no stage count passes |
| 31 | `runaway` | Heat made, heat removed | L24 | heat, arrhenius | a stirred reactor with a weak jacket, four coolant temperatures | line against S-curve: three crossings, then one; the cool state vanishes: the jump |
| 32 | `relief` | A shut outlet and a relief valve | L24 (and L27) | partial | nitrogen drum, outlet shut, four valves | capacity goes with orifice area; a valve that passes less than comes in lets pressure climb past the set pressure. Moved from L27 to L24 on 12-05: L24 already asks the player to pick a relief orifice |
| 33 | `perton` | Small leftovers, big numbers per tonne | L25 | recycle | CO burned to CO₂, 90 to 99.99 % overall | loss per tonne = (1 − X)/X × M ratio × 1000; each step of nines cuts the loss about ten times |
| 34 | `flammable` | The flammable range | L26 | air | ammonia in air, four temperatures, three fuel shares | LFL and UFL in mole percent; hotter widens the range |
| 35 | `reformer` | Steam to carbon | L28 | excess, gibbs | methane and steam at equilibrium, three ratios, four exit temperatures | more steam and more heat convert more and cost furnace heat; carbon forms on little steam |
| 36 | `feedback` | Feedback: gain and the offset | L29 | | a level tank, gain 1.5 / 3 / 6 against no, slow, fast integral | a P-only loop holds the valve open only by leaving an error (the offset); integral action removes it. Mistake: "the valve can hold the level exactly on the set point". Not L29's rig (own tank, step 40 to 46) |
| 37 | `tuning` | Tune from a bump test | L30 | feedback | a bump test of 2 / 4 / 8 percent on a heated line (K 0.8, tau 60, dead time 15), lambda as a multiple of the dead time | gain, time constant, dead time read from a bump; the gain is the same for any bump; IMC sets Kc and tauI. Mistake: "a bigger bump gives a bigger gain" |
| 38 | `ratio` | A ratio station | L31 | recipe | follower flow on a ratio station against a fixed flow, leader 30 to 90 | follower set point = ratio x leader; a fixed flow drifts the mix. Mistake: "hold the second flow steady" |
| 39 | `cascade` | Cascade: a fast loop inside a slow one | L32 | tuning | the engine's L32 rig, one loop against cascade | the inner (slave) loop corrects a quench-flow sag in seconds, the master only after the bed has warmed. Mistake: "a good temperature loop alone catches it" |
| 40 | `vote` | Trip voting | L33 | | 1 of 1, 1 of 2, 2 of 2, 2 of 3 on the engine's five L33 scenarios, one trip point | k of n trades false trips against misses; a stuck sensor and spikes are what the vote must survive. Mistake: "more sensors always make it safer" |
| 41 | `hazop` | HAZOP: guide words and parameters | L34 | | the five guide words (one chip each) against the six parameters of the E-102 node: how many pairs mean something | the table is systematic; cause, consequence, safeguard for each deviation that matters. Shows structure only (counts), never a deviation's class |
| 42 | `inerting` | Inerting before hydrogen | L35 | flammable, purge | hydrogen into air against after a nitrogen purge (the engine's start-up cards) | below the oxygen limit nothing burns; purge before hydrogen. Mistake: "a little air is harmless if hydrogen goes in slowly" |
| 43 | `gastest` | A gas test before you open | L36 | flammable, purge | drain only, purge then test, purge and no test (the engine's permit cards) | gas left is measured as a share of the lower limit; a drained line is not a safe line |
| 44 | `balance` | A balance that does not close | L37 | recipe | one stream, four meters, three nodes; one meter reads high | the pattern of open balances names the meter; reconciliation. Mistake: "the biggest reading is the one at fault". Not L37's loop |
| 45 | `critical` | The critical path | L38 | | the Career's turnaround jobs: path length against days with 1 or 2 cranes and the base or more crew | the longest chain sets the length; crews and a crane stretch it. Mistake: "the stop lasts as long as the biggest job" |
| 46 | `pump` | Pump curve and system curve | L39 | | one catalogue pump, cold water, three pipe sizes | the pump runs where its curve meets static head plus friction (rises with flow squared). Mistake: "a pump gives its nameplate flow" |
| 47 | `margin` | Margin per tonne and the rate dial | CAREER | perton | the methanol plant: price, feed and energy per tonne, rate 0.6 to 1.1, gas 4 / 6 / 9 USD per GJ | price less feed and energy pays the fixed costs; a higher rate spreads them. Mistake: "the price is what the plant earns" |
| 48 | `upkeep` | Upkeep: wear, inspections, downtime | CAREER | margin | the ammonia plant over 60 months, turnaround every 24 / 36 / 48 months, inspections kept or not | catalyst decay and wear against turnaround days and catalyst spend; lapsed inspections raise the incident risk. Mistake: "it runs fine, so it needs nothing" |

Played in order, each stage shows only its own cards: L00 1, L01 2, L02 1, L03 1, L04 1, L05 2, L06 1, L07 1, L08 1, L09 2, L10 3 (two in
full, the ceiling card as a basics row), L11 1, L12 2, L13 1, L15 to L21 1 each, L22 2 (tube, sn), L23 1, L24 2 (runaway, relief), L25 1, L26 1, L27 none (its relief card moved to L24), L28 1, L29 to L39 1 each, the Career 2 (margin, upkeep). L14 brings nothing new (its Kp card opened at L12, where the stage's lesson first says K_p); its notebook still opens the card.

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
| rate constant; activation energy, Ea; Arrhenius | `arrhenius` |
| half-life; first order | `halflife` |
| recycle; overall conversion, per pass | `recycle` |
| purge | `purge` |
| vapour pressure; Raoult | `condense` |
| hot spot | `tube` |
| stoichiometric number | `sn` |
| relative volatility; azeotrope | `column` |
| heat made, heat removed; runaway | `runaway` |
| flammable | `flammable` |
| relief capacity, relieving, set pressure, accumulation | `relief` |
| steam to carbon (not "steam to carbon monoxide") | `reformer` |
| offset; integral | `feedback` |
| dead time; bump test; lambda | `tuning` |
| ratio station; follower; leader | `ratio` |
| cascade; master; slave | `cascade` |
| vote, voting; 1oo2 style | `vote` |
| HAZOP; guide word | `hazop` |
| inerting; oxygen limit | `inerting` |
| gas test; LEL | `gastest` |
| reconcile, reconciliation; gross error; normalised adjustment | `balance` |
| critical path | `critical` |
| system curve; pump curve; static head | `pump` |
| operating margin; margin per tonne; rate dial | `margin` |
| inspection; catalyst wear | `upkeep` |

## Text rules (tested)

Sentence case; short and plain; no digits in a step (every number comes from the demo; a caption's setup numbers are filled from the demo's own
settings); no exclamation marks, no "real X", no sarcasm; a formula only on a card's last step, never in its first. No demo readout equals any
Call it answer of any chapter, the Career or the library stages (`src/engine/primers/primers.test.ts`, at each stage's own expert design; a temperature rise in K is not compared with a temperature level, and an answer that is a small whole count or a meter number is not compared with a plain number).

## Chapters 4 to 7: what changed from the proposal, and why

- `halflife` split from `catalyst`: half-life is a different idea (first order, time) from lowering the hill, and L18 uses "half-life" and "first order" while L17 does not.
- `sn` split from `tube`: L22 owes two ideas; SN is a mole count check (needs only `recipe`), the hot spot needs rate, heat and the bed. Two full cards fit the offer plan.
- `reformer` kept: L28's "steam to carbon" and the energy cost of steam are new; it needs `excess` and `gibbs`.
- `rate` is a new quantity (lime) so a rate constant is never drawn in the ceiling's teal.
- Demo numbers differ from each job's: copper catalyst instead of L15's ammonia; the tube has its own feed, pressure and water; ethanol-water at 2 bar and mole percent; a stirred reactor with a weak jacket; the reformer at 8 bar. The no-clash test covers chapters 0 to 7.
- Two words in stage text moved: L13's lesson says "Total conversion" (the `recycle` card owns "overall conversion").

## Chapters 8 to 10 and the Career: what changed from the proposal, and why (12-05)

- `relief` moved from L27 to stages L24 and L27. L24 asks the player to pick an orifice, so the sizing words (capacity, relieving, set pressure, accumulation) are now legal there; L24 opens runaway and relief (two full cards), L27 opens none.
- `inerting` shows the oxygen against the limit only. The proposal's heat ramp is left out: the Call it of L35 is the minutes at the ramp, and the engine has only the stage's own start-up cards, so a ramp readout would be the answer. The ramp stays the stage's own coach line.
- `gastest` shows the gas left against the limit for opening. Isolation (blocks, bleed, blind) is left to the stage: the outlet pair of L36 has a passing valve and the blind is the stage's own puzzle.
- `hazop` shows structure (how many guide word and parameter pairs mean something on the node), never a deviation's consequence class: those are L34's worksheet.
- `cascade`, `inerting` and `gastest` have to use the engine's one model for their idea (the L32 rig, the L35 start-up cards, the L36 permit cards), so they are not other setups. Their readouts are not the stages' Call it answers (24 K, 420 min, USD); the no-clash test covers them.
- `feedback` and `tuning` have no formula line: the offset formula and the IMC gain are the Call it answers of L29 and L30.
- `balance` uses a four-meter chain, not L37's loop. `critical` uses the Career's own turnaround jobs, not L38's eight.
- The Career's `margin` and `upkeep` open at the stage CAREER. The Career's fix stage (a purge loop) opens the `purge` card, so every stage of chapter 11 has a card.
- New quantity: money (USD), jade `#6FE39B` (margin, catalyst spend). Everything else reuses the table above: levels, fractions and counts are amount; times (seconds, days, months) are rate; heads are pressure; tonnes a month are mass.
- Old demos used by new tests did not change. Chapter 11 is the Career; the Concepts list shows it as "The Works".

## What you saw (the verdict after the guess)

The educator's review (12-05): a card must not state the result beside its question. Cards of chapters 8 to 11 keep the demo step's text and the steps before it to the setup and the mechanism; the verdict is one sentence, `pr.<id>.saw` ("What you saw"), drawn only after the first press (a chip or Show), and absent before it. It takes the place of the question under the picture (left column), not the right column under the step: on a phone the right column had no room left and the keys moved. Each of these cards also names its misconception in one step ("You may think ..."), and asks for a size or a reason, never up or down. `primers.test.ts` holds the rules (one "You may think" step, no up/down question, a `saw` with no digits, the engine's demo gives the answer the question asks for); `primer_flow.gd` checks `PrimerSaw` is absent before the first press and present after it, at all four sizes, and that the card still fits. Chapters 0 to 7 were retrofitted the same way (12-05, second pass): all 48 cards now follow the rule and `primers.test.ts` holds it for every card.

## Retrofit of chapters 0 to 7 and the second domain list (12-05)

Applied from the educator's list (6 of 10) and the domain engineer's lists for chapters 4 to 7 and 8 to 11: every card has a `saw` line, one "You may think" step, a question for a size or a reason, and steps before the demo that give mechanism only. Each question's answer is held against the demo's numbers (`the retrofitted questions` test). Demo changes: halflife axis to 80 minutes (the slowest half-life, 65.8, was off the 60 minute axis); flammable fuel shares 15, 22 and 30 percent so a stop flips with temperature (lean, inside, rich: 15 is outside at 20 and 100, inside at 200); catalyst gets a readout "bed for the same conversion" (bisection on the engine's own bed) to hold its question; tuning lambda stops 1, 2, 4, 8; upkeep's turnaround readout is days a year (the days per turnaround were the same at every stop); gastest in % LEL; a leader stop of three quarters for the ratio question.

Items not applied as written, with the reason:

- (Reformer "carbon risk": applied in round 2, see below.)
- Recycle caption "No purge here; see the next card." and the label "(nothing purged)": "purge" is the next card's word, and the term-order test forbids it on this card. Caption: "Nothing leaves but product here; the next card changes that."; label: "Overall conversion (only product leaves)".
- Flammable caption with handbook range 15 to 28 % and the game's 16.6 to 27.2 %: digits in a caption need to be filled from the demo's settings, and the limits move with the temperature stop. Caption without digits: handbooks give a slightly different range at room temperature; the game uses its own table.
- Perton: the question asks for the conversion that first keeps the loss under "one kilogram per tonne" (spelled out; no digits in a question).
- Gibbs.s2 uses "settles at only a small amount of product" for "small equilibrium amount": "equilibrium" belongs to the night card, which gibbs does not need.
- Vote: the label reads "Trips a year (no demand)", since the six that two of three still has are the cooling upset; "real" is not allowed in a step, so s3 says "the one cooling upset that every sensor reads". The question was shortened to fit the 90 character limit.
- Upkeep: "Highest risk" is now "Risk index, worst month" (the engine's risk is an index; incidents start above about a third), and the caption says the Career wears catalyst faster than a plant does on purpose (decay kept at 0.014 a month, decision 12-05).
- The catalyst card says "Only a colder bed raises it" in its `saw` line, not in s3, because s3 is before the demo and the sentence is about the ceiling the demo draws.
- The cat picture also hides its faster curve before the first press (`GUESS`), because the curve answers "how much shorter a bed".

## Not done

- "relief" alone is not a term (L10 and L24 say a relief valve lifts); only the sizing words (capacity, relieving, set pressure, accumulation) wait for the `relief` card, which now opens at L24.
- The `column` demo draws the azeotrope as a point on the curve; the vapour curve is the engine's NRTL curve and is not forced through the wall exactly.
- Board stages (chapters 8 to 10, the Career) open their cards through the notebook gate and the lab briefing card, like every campaign stage; `primer_flow` plays each in order. The glass brief (L00, L14) is unchanged.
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

## Educator round 2 (12-05)

Applied items 1 to 12, 14, 15, 16, 18 and 19: setup steps no longer give the answer (hess, ceiling, tube, balance, upkeep, atoms), questions reworded (vote, cascade, recipe, upkeep, catalyst, gibbs, hazop), gibbs.s2 drops K, runaway names ignition, halflife and arrhenius no longer clash, bed.s3 holds one idea. The reformer card now has a "Carbon risk" yes/no readout: the engine's Boudouard carbon activity of the exit equilibrium gas (2 CO to C and CO2, graphite, rigorous K) passes one. Steam to carbon stops are now one, two, three (carbon shows at one and a cool exit; never at two and more). Not applied: 13 (needs the one-"You may think" test relaxed), 17 (the term-order test teaches dry basis on this card).

## Educator round 3 (12-05)

Applied items 1, 2 and 3 and the domain-engineer note: the answer is out of bed.s3, purge.s2, gastest.s1, relief.s1, column.s3 and cascade.s1; halflife says about two and a half times per ten degrees and arrhenius names the copper catalyst; reformer.q asks at the coolest exit, the saw says carbon forms when steam is short and the exit is cool, and s2 says the mark is for the exit gas at 8 bar while plants run at 2.5 to 3.5. Tests pin carbon at 720 and 780 C, none at 830 C.
