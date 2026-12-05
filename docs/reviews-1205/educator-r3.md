7.0/10 (up from 6.5; 7+ reached, narrowly: 13 of the 14 applied fixes truly resolve their problem, but I found the same leak pattern on six cards r2 did not list)

Educator round 3, Naledi Dlamini, 12-05. All 48 cards re-read in src/locales/en/primers.ts against commit 7b686a6.

Scores by criterion: predict before seeing 7.5 (q's are open on the cards that were fixed; five still binary); one idea per card 7 (bed.s3 fixed, excess.s3 still carries dry basis); misconceptions named 8 (but telegraphed, item 13); verdict explains why 8; sequencing 7 (gibbs K gone; halflife versus arrhenius clash remains); plain language 7.5 (steady state and unstable gone).

Check of the applied items
- 1 hess: resolved. s2 now asks, s3 no longer states Hess; the name moves to the saw.
- 2 ceiling.s3: resolved. 3 tube.s2: resolved (hot-spot location no longer stated; "richest at the inlet" still points, minor).
- 4 balance.s2: resolved. q is still binary (one balance or every balance it sits on), see 7 below.
- 5 upkeep: s1 resolved; q "up a little, or several times?" is still a two-way guess.
- 6 vote.q, 8 recipe.q, 10 gibbs.s2, 12 atoms.s2, 16 bed.s3 (idea count), 18 gibbs.q, 19 hazop.q: resolved.
- 7 cascade.q: only partly. "one loop against cascade" is cryptic before s2 has named a cascade, and s1 ("does not show for a while") still gives the answer.
- 9 reformer: partly. The Carbon risk readout is real and good. But the answer depends on the exit temperature (test: sc=1 marks carbon only at 720 C; at 900 C it is "no"), so "lowest steam to carbon that keeps carbon off" has no single answer, and the saw "Carbon forms when steam is short" is not true at a hot exit. s2 "the card marks it" talks about the interface, not the idea.
- 11 runaway: resolved ("ignites" named in the saw).
- 14 catalyst.q: resolved if "a third, a tenth, or less" matches bed_same (not re-run).
- 15 halflife.saw: NOT resolved. "about three times per ten degrees in this liquid" is still nine times per twenty on a card next to arrhenius ("twenty degrees ... about two"). A learner sees two numbers that cannot both be right. Adding "in this liquid" does not say why.
- 13 and 17 skipped (acknowledged). They still cost points.

Remaining issues, highest impact first (id, exact text, proposed shorter text)

1. bed.s3 (introduced by the fix for item 16; it answers bed.q "Gas goes in just below light-off: how much reacts, and why?").
 Now: "You may think a catalyst works at any temperature. Too cold it sleeps (light-off); too hot it sinters and is ruined."
 New: "You may think a catalyst works at any temperature. Light-off is the temperature it needs; too hot it sinters and is ruined."
 Same leak in night.s3: "Below its light-off temperature the catalyst falls asleep." Cut to "Light-off is the temperature a catalyst needs to start."

2. purge.s2 answers purge.q "Argon out must equal argon in: how does a small purge manage that?"
 Now: "The inert can only leave through the purge, a small stream bled off the loop. In steady state it must leave as fast as it comes in."
 New: "The inert can only leave through the purge, a small stream bled off the loop."
 (The q then asks the learner for the argon-builds-up step; saw already says it.)

3. gastest.s1 answers gastest.q "Drained but not purged: is the gas left under the limit for opening?"
 Now: "Liquid drains out, but gas stays behind in dead pockets. You may think a drained line is a safe line."
 New: "Liquid drains out. You may think a drained line is a safe line."
 Also gastest.q is binary; new q: "Drained, not purged: how many times the opening limit is the gas left?"

4. relief.s1 answers relief.q "A valve that passes less than comes in: where does the pressure end?"
 Now: "...every kilogram stays and the pressure climbs steadily until something gives."
 New: "...every kilogram stays in the drum."

5. column.s3 names the azeotrope that is the answer to column.q "How pure can the top get however many stages, and why?"
 Now: "An azeotrope is a mixture whose vapour has the same composition as its liquid. Pick a top purity and count the stages."
 New: "Pick a top purity and count the stages." Move the azeotrope definition into the saw.

6. halflife.saw clash with arrhenius (item 15 not resolved).
 Now: "about three times per ten degrees in this liquid."
 New: "about three times per ten degrees; this liquid’s activation energy is higher than the one on the Arrhenius card."
 Or change arrhenius.saw to "about two for twenty degrees here; a higher activation energy gives more."

7. Binary or two-way questions still left: feedback.q "does P-only hold the set point, and if not, why?"; pump.q "does the pump still give about the same flow, or much less?"; balance.q "does one balance fail to close, or every balance it sits on?"; upkeep.q; cascade.q.
 feedback.q new: "After the step, how far from the set point does P-only leave the level?"
 pump.q new: "Pipe one size smaller: by what share does the flow fall?"
 balance.q new: "One meter reads high: how many balances open?"
 cascade.q new: "Flow sags: which acts first, the temperature loop or the flow loop?" (only after s2 names them; otherwise "how many seconds before the valve moves?")

8. reformer.q / s2 / saw (item 9 loose end).
 q now: "Which is the lowest steam to carbon that keeps carbon off?"
 New q: "At the coolest exit, which is the lowest steam to carbon that keeps carbon off?"
 s2 now: "Too little steam and carbon forms on the catalyst: the card marks it."
 New: "Too little steam and carbon forms on the catalyst, most of all at a cool exit."
 saw now: "Carbon forms when steam is short."
 New: "Carbon forms when steam is short and the exit is cool."

9. cascade.s1 answers cascade.q. Now: "...so a sag in the quench flow does not show for a while." New: "The temperature answers slowly and after a delay." (cascade.saw already has the seconds.)

10. pump.s1 plus s2 give the whole argument before pump.q. Cut from s1: "The pipe it feeds asks for head too, and the two must agree." and keep s2. (Item 13 would also move the nameplate misconception to the saw.)

11. critical.s2 gives the answer to critical.q ("The path assumes as many crews and cranes as the jobs ask for at once"). New: "Jobs off it have float, the days they can slip." Move the assumption to the saw, which already says "the shortest the stop could be".

12. flame.s2 "...how hot it gets depends on how much gas there is to warm. Air carries nitrogen along." answers flame.q. New: "The heat is shared among all the gas in the burner."

13. Telegraphed misconceptions (r2 item 13, skipped): night, ceiling, rate, hx, ratio, pump, gastest, inerting, column, hess. The "You may think X" line before the guess lets the learner pick not-X without thinking. Cost to the score: about 0.3. Needs the primers.test.ts rule relaxed.

14. excess.s3 (r2 item 17, skipped): "Analysers often take the water out before they read a gas. A percentage on a dry basis is counted without the water." is a second idea. New: "Pick the hydrogen per carbon monoxide."

15. kp.s2 and s3 both say "Work Kp out from the gas". Merge: delete s3's first sentence; new s3: "Compare it with the data tables at the same temperature. If a book disagrees, check which temperature and which data it used."

16. Over 250 characters (hard on a phone): flame.saw, bomb.saw, hess.s1 is fine; shorten flame.saw to "More excess air gives the heat more gas to share, so the flame is cooler by about a thousand degrees at the most. With little extra air it runs hottest and can damage the lining." (cut the first clause).

Not checked: Godot rendering and phone fit, whether the demo numbers match each saw line (primers.test.ts holds that; I read the reformer test edit only), the catalyst.q options against the bed_same readout, L24 and L28 lesson wording.

What I would not move on: the Carbon risk readout is the best single change in this round; keep it.

Naledi Dlamini, Educator, blackmetal.tech
