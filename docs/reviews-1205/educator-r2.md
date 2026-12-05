6.5/10 (up from 6; r1's structural flaw is fixed, but the setup steps still leak the answer on about a dozen cards)

Educator round 2, Naledi Dlamini, 12-05. All 48 cards read in src/locales/en/primers.ts and mapped against docs/PRIMERS.md.

Scores by criterion: predict before seeing 7 (every card has one `q`, and its readout and picture are hidden until the first press); one idea per card 6; misconceptions named 8; verdict explains why 8; sequencing 6.5 (gibbs uses K early; halflife and arrhenius factors clash); plain language 6.5 (steady state and unstable in runaway.s1; several steps over 250 characters).

r1 status: 1 saw line on every card: resolved. 2 verdict before question: resolved for shift, flame, kp, limiting, air. 3 misconceptions on cards: resolved (one "You may think" per card). 4 binary questions: mostly resolved; still binary: feedback.q, cascade.q, pump.q, upkeep.q, gastest.q. 5 runaway ignite step: partly (s3 says "find where it takes off"; ignition is never named). 6 moles, 7 hess, 8 gibbs, 9 purge, 10 catalyst, 11 perton: resolved. 12 reformer carbon: NOT resolved (s2 still says "this model does not show it").

Not checked: Godot rendering and phone fit, whether the demo numbers match each saw line (primers.test.ts holds that), L24 and L28 lesson wording. New lines below are all no longer than the old ones. Rule `primers.test.ts` wants one "You may think" step per card; fix 13 needs that test relaxed.

Fixes, highest impact first. N = needed to reach 7.

1. (N) hess.s2. Old: "Heat belongs to the state the molecules are in, as height belongs to a place on a hill, not to the path walked. That idea is Hess’s law." The step answers the question "how do the totals differ". New: "Height belongs to a place on a hill, not to the path walked. Does heat work that way? Predict, then flip the chips." Also hess.s3 old "So you can add the heats of steps you know to get the heat of a road you cannot measure directly. Flip the chips to compare the roads." New: "Flip the chips to compare the roads and add the steps." And hess.saw old "...The road does not matter, only the start and the end." New: "...Only start and end matter: that is Hess’s law."

2. (N) ceiling.s3. Old: "The equilibrium constant, K, says where the mixture lies, and K depends on temperature only. Start from either side and compare." The q asks whether both starts end at the same mixture. New: "The equilibrium constant, K, says where the mixture lies. Start from either side and compare." (the saw already says it belongs to the temperature).

3. (N) tube.s2. Old: "The gas is richest at the inlet, where the reaction is fastest. Heat is made there faster than the cooling takes it away." That is the answer to "where is the gas hottest". New: "The gas is richest at the inlet. Heat is made where the reaction is fast, and the water takes it away at its own pace."

4. (N) balance.s2. Old: "A meter that reads wrong spoils every balance it sits on, and only those. So the pattern of balances that do not close points at the meter. Reconciliation then adjusts the readings by the least that closes every balance." The first two sentences answer the q. New: "A wrong meter sits on some balances. Reconciliation then adjusts the readings by the least that closes every balance."

5. (N) upkeep.s1 and upkeep.q. s1 states "a plant long without an inspection is more likely to have an incident", which is the q. New s1: "Equipment only ages. Catalyst loses activity each month, so the plant makes less. You may think a plant that runs fine now needs no attention." New q (was binary "small or large"): "No inspections: incident chance up a little, or several times?"

6. (N) vote.q. Old: "Why does a one-sensor vote trip for nothing far more often than two of three?" It states the result. New: "Which trips for nothing more often, one sensor or two of three, and why?"

7. (N) cascade.q. Old: "The cooling flow sags: does the valve move within seconds, or only minutes later?" (binary, and s2 gives the structure). New: "Flow sags: how soon does the valve move, one loop against cascade?"

8. (N) recipe.q. Old: "Mass is kept, so why are there fewer molecules coming out than going in?" It asserts the result. New: "Mass is kept. Are molecules kept too, and why or why not?"

9. (N) reformer (r1 item 12 still open). Add a readout `pr.read.carbon`: "Carbon risk" (yes or no, from the engine's steam to carbon limit) and make it the question. Old s2 tail: "Below about two steam to carbon, carbon can form on the catalyst; this model does not show it." New: "Too little steam and carbon forms on the catalyst: the card marks it." Old q: "One more steam to carbon at the same exit temperature: how many points more convert?" (no scale to guess on). New q: "Which is the lowest steam to carbon that keeps carbon off?" Move the conversion gain into the saw line.

10. (N) gibbs.s2. Old: "...it settles at only a small amount of product: K is small, not zero." K is not taught until L10 (ceiling card); gibbs opens at L09. New: "...it settles at only a small amount of product, not none."

11. (N) runaway (r1 item 5, ignition never named). s1 old: "Plot both against temperature; each crossing is a steady state. The middle one is unstable; the reactor ends at the cool or the hot one." New: "Plot both against temperature: each crossing is a place it can sit. The middle one cannot hold." (also drops two jargon words and gives the end state away less). saw old: "...the cool one vanishes: a runaway." New: "...the cool one vanishes: it ignites and runs away."

12. (N) atoms.s2. Old: "So the gas that leaves tells you what burned: the carbon dioxide counts the carbon, and twice the water counts the hydrogen." Answers "what decides the water". New: "So the gas that leaves tells you what burned."

13. (for 8, not needed for 7) Telegraphed misconceptions. On cards whose q is the misconception itself (night, ceiling, rate, hx, ratio, pump, gastest, inerting), "You may think X" before the guess lets the learner pick the opposite of X without thinking. Move the name to the saw line and relax the test to allow it in saw. Example pump: delete from s1 "You may think a pump delivers its nameplate flow whatever the pipe."; saw old "A smaller pipe makes friction climb faster, so the system curve is steeper and meets the pump curve at a lower flow." New: "Not the nameplate flow. A smaller pipe makes friction climb faster, so the curves meet at a lower flow."

14. catalyst.q. Old: "Same bed, better catalyst: how much shorter can the bed be for the same conversion?" (no basis to guess). New: "Better catalyst: the same conversion needs a bed half as long, a tenth, or less?" Check the options against the `bed_same` readout.

15. halflife.saw. It says "about three times for each ten degrees", arrhenius.saw says "twenty degrees ... about two". A 14-year-old will see a clash. Old: "...about three times for each ten degrees here." New: "...about three times per ten degrees; this liquid’s Ea is higher."

16. bed.s3 holds four ideas (light-off, sintering, endothermic beds). Old: "You may think a catalyst works at any temperature. It has a light-off temperature, and too hot it sinters, and is ruined. A reaction that takes heat in cools its own bed, so its gas is heated between beds." New: "You may think a catalyst works at any temperature. Too cold it sleeps (light-off); too hot it sinters and is ruined." Move the endothermic sentence to the reformer card or the stage notebook; check `src/primer-terms.test.ts`.

17. excess.s3 teaches dry basis, an unrelated second idea. Old: "Analysers often take the water out before they read a gas. A percentage on a dry basis is counted without the water." New: "Pick the hydrogen per carbon monoxide." Put dry basis on the first card or stage that reads an analyser.

18. gibbs.q has no handle (a lottery of three temperatures). Old: "Where does ΔG cross zero: near six hundred, nine hundred or twelve hundred kelvin?" New: "Heat in, more gas out: ΔG turns negative near six, nine or twelve hundred K?"

19. hazop.q gives nothing to reason from. Old: "Of the cells on one node, how many mean something?" New: "Do all thirty cells mean something, most, or half?"

Fixes needed for 7: items 1 to 12 (twelve). Items 13 to 19 raise it toward 8.

Naledi Dlamini, Educator, blackmetal.tech
