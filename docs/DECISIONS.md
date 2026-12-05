# EQUILIBRIUM: build decisions and deviations

Deviations from `docs/BUILD-PLAN.md` / `docs/DESIGN.md` are recorded here with a reason (newest last).

- 2026-11-10 · The design docs and the research folder (`design/equilibrium/research`) are copied into `docs/` and `docs/research/`
  so fixtures can be regenerated from inside the repo (`scripts/export-fixtures.py` reads `docs/research/*.py`).
- 2026-11-10 · SI display/conversion helpers live in `src/sim/si.ts`, not `src/sim/units.ts` (BUILD-PLAN): `src/sim/units/` is the
  unit-operation folder (DESIGN §8.1) and a sibling `units.ts` would shadow it in module resolution.
- 2026-11-10 · Shared rule-code contracts (StreamState, Pipe, UnitInst, Diag, SimResult, UnitOp) are fixed by the director in
  `src/sim/types.ts` before the parallel lanes start. Rule code returns coded diagnostics; sentences come from `t('fail.<CODE>')`.
- 2026-11-10 · Task 1.2 (Haiku bulk data entry) is folded into the Sonnet lanes as **porting scripts** (`scripts/port-*.py`
  reading `docs/research/*.py` → generated `src/data/*.gen.ts`). BUILD-PLAN forbids retyping coefficients; a script is both
  cheaper and auditable. The director spot-checks rows against the research files.
- 2026-11-10 · "CI green on a push to a local bare remote": GitHub Actions cannot run locally (`act` is not installed and pushing
  is not allowed). Instead `scripts/ci-local.sh` runs the same steps as the workflow (typecheck, tests, sidecar build, Godot
  import + smoke) and must pass before every milestone commit.
- 2026-11-10 · M1.1: five JANAF Cp rows exceed the 0.1 J/(mol K) band because NIST's own Shomate fits differ from JANAF
  there (CH4, C2H4 at 1500 K; N2O4 at the 1000 K break; liquid S at 500/700 K, the λ region). They are pinned at their
  observed deviation (+3 %) in `src/oracle/janaf.test.ts` (fails if they grow or vanish); H and S stay inside the band
  everywhere. Accepted: no level runs CH4/C2H4 at 1500 K or liquid S above 450 K.
- 2026-11-10 · EQ-CE-026 / §3.3: the engine's NIST/JANAF K(700 K) for R1 is 8.75e-5 rigorous / 3.18e-4 textbook; the
  DESIGN text quotes the Smith-table row (8.56e-5 / 3.08e-4). Oracles carry their own book data; Codex numbers come from
  the engine.
- 2026-11-10 · M0.3: `haber_loop.json` needs CoolProp (NH3 Psat) to regenerate: `PYLIB=<dir with CoolProp> python3 -I
  scripts/export-fixtures.py` (CoolProp 8.0.0 matched the research's 6.x numbers). EQ-NC-026 uses the corrected DESIGN
  statement ([H2] = 0.06754), not the research script's mislabelled HI problem. K1/K2 fixtures carry both the research's
  literature-K variant and an engine-K variant; the engine is asserted against the engine-K variant.
- 2026-11-10 · P22 round-trip tolerance is 1e-12·max(|x|, 1) (relative above 1, absolute below): °C and bar(g) near zero
  cannot round-trip to 1e-12 relative through the 273.15 / 1.01325 offsets.
- 2026-11-10 · M1.9: bounded Wegstein (q ∈ [−5, 0], DESIGN §3.6) contracts at −5 + 6s per pass, i.e. 0.94 at s = 0.99, so
  on its own it needs 338 passes at a 1 % purge — the DESIGN's "≤ 30 Wegstein passes" is not achievable with that bound.
  The solver hands off to Broyden as soon as the Wegstein contraction estimate predicts more passes than a Broyden restart
  costs (dimension + 8): 16-17 passes at 0.5-10 % purge, `method: 'broyden'`. `qMin` stays configurable. The L20
  "loop filling" animation uses the stored tear history whatever the method.

## v0.14 finish pass (2026-12-05, Ingrid; owner: "before i test, finish equilibrium completely")
- 2026-12-05 · Helpers: at most two builders at once, on disjoint named files, plus short reviewer agents (domain, educator, art). The protocol's
  usage rule ("one lead, one helper at a time") is kept as closely as the scope allows; reviewers read and score, they do not build.
- 2026-12-05 · GLM-REVIEW.md (untracked, 12-03) is read as bug reports. Taken: the design autosave that drops its dirty flag (main.gd), the
  solver's swallowed exception (developer data only), stale README / STATUS / test titles. Not taken, with reason: a push-triggered CI test
  workflow (owner rule 11-28: tests run locally, no push workflows); fast-forwarding master to v0.14 (no release before the owner plays);
  linters and a bulk rename of fix*_flow files (churn with no player value this pass; written as a note for after the owner's play).
- 2026-12-05 · Bug 74 (Career catalyst 96 -> 70 % in four months, "ordinary" wear): the domain engineer reproduced it (Learner, seed 1096): a
  catalyst poisoning event, not wear, and the stop line named only the stop month's event. Taken: the stop line names the latest catalyst event
  on that plant since its turnaround; a multi-month advance stops after a poisoning; Career-only event multipliers poisoning 0.85, ageing 0.95
  (iron catalyst lives 10-15 years; one upset costing 40 % for good is a catastrophe, not a monthly risk). Kept: monthly decay 0.014 (about
  14 %/year, a deliberate 3-5x compression so a five-year Career sees one catalyst life); src/data/events.ts unchanged (the dynamics levels pin it).
- 2026-12-05 · Owner cost rule (via the coordinator): implementers and verifiers on Sonnet for all non-graphics work (engine, primer content
  and tests, bug fixes, flows, docs, domain and educator checks); Haiku for errands (reruns, sweeps, contact sheets); the larger model only
  for graphics (look, materials, cameras, art scoring) and the lead's decisions. One narrow task per agent, fresh agent per task, reports of
  at most 15 lines. The two builders already running (concept cards ch4-7, Career board) finish their current task under the old brief.
- 2026-12-05 · fix1_flow (e45588a): "plate docked on the right half" now also passes when the plate stands beside its unit and covers none of
  its unit's points or ports. Accepted, not a weakening: bug 64's fix makes the right half wrong when the unit is there; the new check asserts
  the requirement (no plate over its unit), which the old one did not.
- 2026-12-05 · Lead change (Ingrid, second session). The three review lists (educator r1, domain r1, r2) move from the scratchpad into
  docs/reviews-1205/ so they survive. Flow slots: helpers wait until fewer than two run-flow.sh processes run before starting one (the
  machine limit of two flows holds across all helpers). Phone step: adb showed no device at 13:20; the phone pass is skipped and noted.
- 2026-12-05 · Bug 75 (board levels): the result-card pan in gen_world.gd is skipped while a board is up, instead of opening every board
  level on the plant view. Why: the wide view is the board levels' context; the defect is the pan that never comes back after Retry.
  The board builder edits gen_world.gd for this one change only.
- 2026-12-05 · hall_resize_flow (ee3cd2d): the "camera pans for the docked card" check moves from L35 to L24. Accepted, not a weakening:
  the bug 75 decision says board levels do not pan; the pan is still required and checked on a build level with the same 0.3 m
  threshold, and board_cam_flow now checks that L34-L38 do not move (75 checks, failed first on all five jobs).
- 2026-12-05 · Hand play: playtesters drive the game on the GPU through scripts/desk-gpu.sh (own virtual display, own save), one GPU
  window at a time, never the owner's screen. Tester 1 plays from an empty save through chapters 0-3; later chapters, the library and
  the Career are played on an unlocked separate save (CB_UNLOCK_ALL=1), because one agent cannot play forty jobs in order in one
  sitting. Why: same game code and the same jobs; only the unlock order is skipped, and chapter 0-3 covers the fresh-save path.
- 2026-12-05 · Bug 134/135 (pipe drops): the rule for where a drag ends. 1) A pip under the pointer wins, but if another unit's pip
  stands on it, the unit under the pointer keeps the drop when one of its own lit pips is within 30 px. 2) A drop on a unit's body takes
  its lit port when there is one, the nearest lit port when it is clearly nearest, and when the two nearest differ by less than 14 px it
  connects nothing, keeps the pipe in hand and names the ports that fit ("drop the pipe on a lit one"). 3) The success toast names the
  ports used ("Piped D-104 V to T-105 IN"). Why not match liquid or vapour: a pipe begun at an inlet has no phase yet, so the nearest
  port or a question is the only honest rule. A click on a pipe selecting only the pipe, and its bin key, pass in the headless
  hall layout (pipe_overlap_flow); the hand-play failure there is not reproduced.
- 2026-12-05 · Holo-table angle (22eb235): every job opens at 45 degrees again (OWN_SIDES=false). The per-job angles hid units behind
  others (L25 coolers behind the beds) and broke the pad walk (L01, L10); a picking fix for all angles broke the 45-degree case.
  Playable beats varied. Jobs get their own framing through hall angles and table zoom instead. The look_place_flow check written this
  session for distinct angles now asserts the shared angle; build_guide_flow (254) and pad_build_flow (275) are green at their floors.
- 2026-12-05 · Shared-tree rule: no helper runs git checkout, restore or stash on a file; own hunks are reverted by editing. A checkout
  at 15:00 wiped another helper's uncommitted hunks in plant_world.gd (reapplied and committed in 9619427; nothing else known lost).
- 2026-12-05 · Hall mid camera (sweep 4, lift 1): the 25-30 degree rule stays; a 1.5-1.7 m eye is not taken. At 25 degrees down the eye is
  the hero's mid-height plus 0.42 x the distance, so a 1.7 m eye frames only a unit under about 3 m from about 1 m away; at 40-45 % of
  the frame height every hero in the build jobs needs 4-14 m (measured in look_cam_flow: L01 4.1 m, L19 5.5 m, L08 13.5 m). A
  near-level lens would bring back the 11-29 problem (the plant against the glass, half the frame empty floor above it). Instead: own
  sides where two jobs shared a frame (L06 from the converter side, L16/L17 fixed apart), L27 closer and lower on the relief valve,
  and a won run's result frame 2 m back and 8 degrees round from the mid (a missed goal keeps its failed-unit frame).
- 2026-12-05 · Board levels L29-L38 (c4621f7): the worksheet stands in the hall as a board beside its plant; "Open the sheet" slides the
  16 px sheet in, "Back to the plant" returns it; the Career opens with its folder in hand. layout_flow, fix17_flow and fix9c_flow press
  "Open the sheet" before their checks, as a player now must; no check removed. Cost accepted: one press more per board job, and the
  page at rest is a 6-8 px picture (not text to read). Tester 3 judges whether the extra press confuses; if it does, the sheet opens by
  default and the board is the place it returns to.
- 2026-12-05 · L22 sintering window (bug 149): the copper window stays a flask rule (flask 2), not a goal. A goal would block the
  learner from the next job for a hot but working tube, and the level's lesson is that the same run can meet the goals and still cook the
  catalyst. What changes is the reading of that run: when every goal is met and the bed is over its limit, the result card's title line
  says "Goals met, but the copper is cooking." and the cause line (hot spot, limit, coolant) is printed on a won card too. A clean pass is
  now only goals met and the bed inside the window. Rejected: adding the window to the goal list (hides the two-part lesson), and calling
  the run failed (it is not: the plant meets the job). Pinned by ch5.test.ts and hp2bugs_flow.
- 2026-12-05 · Result card on a solver failure (bug 148): a loop that will not settle (LOOP_OSCILLATING, ACCUMULATION, LOOP_GAIN_GE_1,
  no unit named) opens the result card at once, as "goals not met, the job is still open", with the reason. L22 names its own fix
  (lower the coolant). Unit-named failures keep the fail camera and the intercom line only. The generic loop sentence no longer
  quotes a ratio or "steady states".
- 2026-12-05 · Look target of 7 not met in this pass: sweep 5 (independent art director) mean 5.53, 0 of 50 jobs at 7 (sweep 3 5.2,
  sweep 4 5.42). Cut from this pass and written down: eye-height mid cameras, end-state result frames on every job, remaining overlays
  as objects, board text at rest 16 px. Why: each further round moved the mean by about 0.1; the remaining budget goes to bugs a player
  meets. The next look pass starts from the "What the next look pass should do" list in AUDIT.md sweep 5. The one regression (won-run
  camera pulling back into steel on L38 and LIB_PROPYLENE) is fixed in this pass.
- 2026-12-05 · L10 Equilibrium Window against the goal (bug 168): the window was right and the goal was right, they were two quantities. The curve
  is the equilibrium conversion of the key reactant (31.9 % of N2 at 50 bar / 380 C); the goal reads the NH3 mole percent at the outlet
  (19.0 % for the same state; 25 bar: 20.4 % conversion = 11.37 % NH3). The converter is an equilibrium unit, so the run sits on the curve;
  it is not kinetics-limited. `eqBeam` now also returns the product's mole fraction (`window.Y`, `point.Y`, `prod`), and the window draws it as
  a dashed second curve and names it in the point's tape ("NOW 380 C 31.9 %  .  NH3 19.0 %"). Rejected: replacing the conversion axis (every
  other level teaches on it). Pinned by src/levels/bug168_window.test.ts.
- 2026-12-05 · Flow changes in b0547ef, accepted: fix1_flow and fix5_flow pin the unit plate they hold across a result (bug 166 closes
  unpinned plates when the result card opens, by decision; pinning is the player's way to keep one). fix20_flow: "F frames the placed
  equipment" now asserts 27 <= size < 50 instead of size > 34, because 3179f37 deliberately frames a small plant closer; the check gains an
  upper bound, so a frame that misses the plant still fails. Not a weakening of what the check protects.
- 2026-12-05 · Hall camera rule, round 3 (Ingrid): the hero view of a hall job is at eye level, not 25-30 degrees down. Eye 1.5-1.7 m,
  hero unit about 40-45 % of the frame height, nothing between the lens and the hero; the result frame is its own shot (pulled back and
  turned, collision-checked by cam_clear_flow). Why: sweep 5 named the high, wide camera as the single largest drag on ~35 jobs, and the
  L14 reference frame is at eye level. look_cam_flow's "24-31 degrees down" check (bug 12) is replaced by the new rule, checked as strictly:
  eye height in 1.4-1.9 m, hero share of frame height at least 35 %, and the old bug 12 case (a view asked before the plant stands) still
  checked against the new band. Rejected: keeping both rules (they contradict). Owner of the change: the graphics programmer in the rollout.
- 2026-12-05 · Hall look benchmark (L01) after two attempts (Ingrid): independent art director 6.0 both times (a1: open 5.5, mid 6.5,
  result 6.0; a2: open 5.5, mid 6.5, result 6.5). Target 7 not reached, so no rollout yet. What blocks it, in order: (1) the open frame is
  the classic drafting table, a separate world (plant_world + HoloTable) with cyan holograms on a black grid, a blurred photo wall and a
  framing we could not move through fit_view; it reads as another game and holds the job at 5.5; (2) the mid plant reads as loose parts:
  pipes do not run in process order between units and the floor takes the bottom third; (3) HUD text at 13-15 px and a debug-looking
  "*** RUN COMPLETE ***" banner. Approach 3, chosen: the drafting table becomes a lit object inside the dark hall (GenWorld behind it, a
  perspective camera at a seated eye height, ghosts in warm paper/brass instead of cyan, a blueprint sheet on the table); the plant gets
  process-order pipe runs and a lower camera; UI text to 16 px minimum with 4.5:1 contrast and a flask-row headline in plain words.
  Graphics (scene) and UI (bar and card) are split between two programmers on disjoint files.
- 2026-12-05 · UI type pass on the hall (Kofi): the bottom bar's text is asked for at 18 px (it was 13-16 and leaned on the 16 px floor), its quiet greys
  are #C2D2CD (4.5:1 on the glass even under the result card's 30 % dim), the strip chart's axis ink is a light blue on glass, and the bar grew 124 -> 128 px
  at most. The glass result card drops the asterisks and the word FLASKS: the headline is the flask row, "Run complete" / "Goals not met" / "Run aborted" in
  sentence case beside the flasks (classic paper keeps "*** RUN COMPLETE ***"). Checks that read the old banner text keep their strength and now match
  either look, case-blind: paper_flow ("run aborted" and the Equation line) and hp2bugs_flow ("goals not met", bug 148). New in layout_flow: type_check
  (every bar and card label and drawn string at least 16 px, the bar's at least 18, 4.5:1 against the glass counting the dim, the headline words).

- 2026-12-05 (Kofi): result card and drafting table, small type. The flask rule lines are 19 px (were 18), the notebook chip 17 (was 15), the strip chart's
  empty state 20 (was 18); it stays visible (a new player reads it first), not hidden. Measured on screen at 1920x1080 and 1280x800 they were all already
  at least 16 (18 / 21 / 18): the art director's 14-15 was a visual estimate, so the new layout_flow small_text_check pins 16 as a floor by name. Two holes
  found: type_check looked for a node "printout" under the root and found none, and Printout.open refused its own test stub on a level, so the card was never
  measured; both fixed (card_node(), stub allowed). Mara's note on the card shows its first sentence; the rest sits under Numbers (MarginRest); the full
  text still goes to the intercom log, so lesson_same_flow is unchanged. The camera hint banner hides while the result card is up and returns when it closes.

- 2026-12-05 (Kofi): result card hero and chips, tray numbers. The CALL IT number is a 56 px figure ("CallIt") under a "CallItCap" caption, with the engine value, tolerance and a coloured PASS / FAIL chip beside it; each goal row is a chip plus its text. The word stays in the chip for colour-blind players. While the card is up and the intercom's newest line is "Goal met: ...", the intercom says "See the result card." (the old line stays in the log). Changed text expectations stay as strict: callit33_flow now reads the number on "CallIt" and the words on "CallItCap" and the chip, and checks the intercom does not repeat the goal line; fix30_flow and phone_flow read the goal verdict from the chip word (GoalChip_<key>/Word) instead of the start of the goal label. layout_flow gains: parts tray slot numbers at least 18 px (they drew at the 16 floor, which reads as about 12 px of digit; the check failed at 16.0 first, now 18.0), CALL IT figure at least 48 px, every goal has a chip with its word. Mid view: "Nothing is alarming." and the chart scale labels are drawn at BAR_PX 18, measured, no change.

- 2026-12-05 · Round 4 of the finish pass, manager decisions (recorded by Ingrid). (1) The new hall look (dark hall, warm lit units, haze,
  eye-level camera) is accepted: the manager looked at attempt 4's L01 mid frame and agrees with the independent 7. It rolls out now; the
  roll-out does not wait for the drafting table. (2) The drafting table is the named blocker. Fix order: pad focus in godot/ui first, so a
  closer table view does not break pad_build_flow on L10, then the closer view. Target shot: the plant fills the frame, under the lamp, the
  hall readable behind it. (3) Commit trailers: each agent uses the Co-Authored-By line its own harness gives it (the model that really wrote
  the commit) plus the session line. No history rewrite; the attempt-3 amend to Fable stays as it is.
- 2026-12-05 · Bug 176, L34 call-it 620 K (Ingrid): closed by design. 620 K is inside the plausible 432-700 K range, so no range hint applies;
  the call is graded on its own after the run and the result card shows the engine value, the tolerance and a PASS/FAIL chip. A direction
  hint at entry would give the answer away before the run. Rejected: a "too high / too low" hint at entry.
- 2026-12-05 · phone_flow "a drag that starts on a button scrolls the list" (Ingrid): not a code fault. Two clean runs on head pass (688
  checks); PHONE.md records the same check at 13 px instead of 20 under load and passing at normal load. The core settings-pad patch
  (dc1a221) touches only settings_ui.gd focus and theme, not touch scrolling. Kept as a load-timing flake; the check is not loosened.
- 2026-12-06 · Drafting table closer view vs look_place_flow (Ingrid): the near-square view (yaw -10) gives the frame the manager asked for
  (plant fills the frame under the lamp, the hall behind; scratchpad table4/L01-open.png) but only the bottom fifth of the room's glass is in
  frame, so "a wall of the room is in the frame" fails on L01-L06 and L22. The check stays (it keeps the table in a place, not on a void).
  The scene changes: the room's glass walls are lowered so a fifth or more of a wall reads in the frame at the closer view. A job where the
  closer yaw hides ports or makes clicks open the wrong part keeps 45 (job_side; L25, LIB_PROPYLENE). Rejected: sampling the wall lower.
- 2026-12-06 · Round 4 bug calls (Ingrid). Bug 56: a long intercom tip no longer reads itself down (it showed from the middle); it stays at
  its first word, ends in an ellipsis, and the wheel and the log hold the rest. fix33_flow's "teleprinter reaches the end" now asks the
  wheel to reach the end (it still must) and adds "a long line stays at its first word"; accepted as a changed rule, not a weaker check.
  Bug 173 L07: a call-it locks when it is entered, once per attempt (engine rule, kept); the note that said it locks at commission is
  corrected. Bug 182 (new, L24): commissioning resets the coolant to 25 C by design of the start-up; the player is now told ("The coolant
  went back to 25 °C (you had set 65 °C)"). Rejected: locking the knob before commissioning (hides a control the brief teaches). The
  result card's dim is back to 25 % (hall_resize_flow), the "30 %" in the UI type pass entry above is superseded.
- 2026-12-06 · Career balance: the engineer who follows the reviews was sold at month 36 (game designer, for Ingrid). Hand playtest run 2 did what the
  year reviews named (turnarounds after buying catalyst, contracts, inspections) and was sold: margins +16.2, -5.1, -14.0 MUSD. Measured on 40 seeds with
  a scripted "levers only" engineer (`reviewLeverDecisions`: acts at months 12, 24, ... on every lever the review lists, answers the cards, inspects when the
  alert lights): 17 of 40 (42 %) lost (sold or shut) by month 36, median five-year total -28 MUSD; the reference engineer (solver): 0 lost, median 219.8.
  Cause: the reviews named one turnaround and one contract a year and no programme at all. Ablating the reference's habits one at a time on the levers-only
  engineer: contracts alone lift the median to +107 MUSD, the heat/abatement/safety programmes to +53, the two with rates and a crew to +230. Without the
  programmes the Works runs at emissions 98-100 % of the cap (strikes), with no safety programme it takes critical incidents (45 days down), with one contract
  a year it sells most of its volume at spot. Catalyst decay (0.94 to 0.83 mean activity in year two) is real but is not what sells the Works.
  Decision: the reviews name the missing levers. The Levers line now lists EVERY turnaround that pays for itself (best first, each in its own month),
  EVERY contract above spot the plant can fill (each counting the tonnes of the ones named before it), and the programme that pays back inside 30 months
  with a cash reserve (heat recovery, safety) or abatement when last year ran at 90 % of the cap or more. Result on the same 40 seeds: the levers-only engineer
  loses 3 of 40 (7.5 %) by month 36 and its median total is 111.9 MUSD, 51 % of the reference (219.8); careful and follower stay at 40 of 40 Flagship; idle,
  reckless and naive are still sold or shut on 40 of 40. The easy road stays closed: the levers still say nothing about rates, crews, a turnaround calendar
  made before the first review, or year one. Pinned: src/sim/career/balance.test.ts (at most 4 of 40 lost by month 36, median under 80 % of the reference,
  reckless still loses).
  "Worth booking" now counts the catalyst charge: `taWeigh.catUSD` is the price while the catalyst is not bought (0 once bought, because it is spent
  either way) and `netUSD` takes it off, so the BOOK line, the lever and the yearly card agree before buying (the review said +11.10, the card +10.22 because the
  review left the charge out). Two identities in fix13/fix22 that said net = save + gain - book now carry the catalyst term (changed rule, not a weaker check).
  Projection: `pace` = score so far + months left x run rate; run rate = mean over the last 18 months (every month while fewer have run) of each month's
  margin less what that month owed to the market (`Hist.mkt`: spot revenue against the long-run price and gas against the 6 USD/GJ level, on that month's
  volumes; a hedged month's gas price is a decision and stays in). Prices and gas fall back to their level within months, so a gas spike is not repeated for
  40 months; outage, penalty and fine months stay in. On quiet months (no event, penalty, incident, fine, turnaround or decision at either end of the
  window) the old 12-month mean moved the projection by up to 18.6 MUSD (90 %) and 33 at most; the new one by 8.9 and 13.4. Pinned in balance.test.ts at
  15 / 10 MUSD, with the old formula kept in the test to show it breaks the same bound. A gas spike or spot dip no longer moves the run rate at all.
  Known limit, stated: the projection is more optimistic than the old one for a Works that keeps wearing (market-neutral and 18 months of memory, median
  +20 MUSD over the final score at month 36 on the maintained runs). The text says "last 18 months"; fix22's check of the old words was changed to match.
  Rejected: slew-limiting the shown number (hides real change), a forward simulation of the Works (heavy, and jumps when a plant turns around).
- 2026-12-06 · Bisect warning (Ingrid): commits b0449d5..44070e2 (Career UI, bugs 195-198) were cut with misplaced -U0 hunks and leave
  printout.gd / career_board.gd broken on their own; d271a47 restores the tested state. No history rewrite (manager rule): skip that range
  when bisecting. Career balance (87a6014, game designer): accepted; the five changed career assertions carry the catalyst term and the
  18-month pace window and are as strict as before.
- 2026-12-06 · Drafting table scores and the empty bottom bar (Ingrid). Independent art directors on L01 open: 6.4 (closer view),
  6.9 (painted models, hall behind the glass), 6.6 (lamp on the next part, label plates); spread is scorer noise of about 0.3. All three
  named the same top drag: the bottom bar before the first run (an empty "No runs yet" chart and "Nothing is alarming" line under a
  table where nothing has run). The earlier call to keep the empty chart visible (UI type pass) is overruled: before the first run of a
  job the strip chart and the alarm line are hidden and the bar gives the space back; they appear with the first run. Rejected: more
  table lighting passes (three passes moved the score inside its noise).
- 2026-12-06 · Hess primer stays on sulfur (Ingrid). GPU hand play said "the L07 primer is about sulfur but the job is coke"; a helper
  moved the demo to C -> CO -> CO2 (5efe294) and overrode the PRIMERS.md rule "never L07's own carbon road". Reverted (5af7375): the rule
  keeps the primer from doing the job's own sum for the player; a concept primer on a parallel example is the design. Bug 210 by design.
