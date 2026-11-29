# Playtest, Lena (first-year chem eng, mouse only), 2026-11-29, branch v0.14

Verdict: I got every job to a result by mouse except the Career (stopped after the Year 1 review) and L24 (lost, my own misplay), and nothing crashed. What bothered me most is text on text in three places (Career confirm strip, the "more below" chip, the L28 heat exchanger tags) and failed runs that end without any verdict card.

Setup: desk slot f, 1280x800 for everything, then 1920x1080 for the library flow, L01 and L10; GPU shots at 2560x1440 and 3840x2160 for the title, L22, L35. All shots in scratchpad lena/. Clock times are wall clock, 14:13 to 15:27 (about 75 min). I never read code.

## Minute by minute

- 14:13 Title at 1280x800. Clicked Chemical library after one miss (the first two clicks at the wrong spot did nothing; the menu is small at this size).
- 14:15 Library: read Ammonia (three routes, each with Make it), then Ethyl acetate: "Acetic acid and ethanol, liquid phase", reaction, feeds, Make it. Clear. Make it opened the briefing card; I typed 67 as my call (I worked K = 4 on paper: 2/3).
- 14:18 Start work. Rack shows Feed bank, Mixer, Eq reactor, Tank, Stack. Dragged parts, piped outlet to inlet (the cyan hexagons). Pipe drags worked first time. Dialled nothing; commissioned with equal feed.
- 14:22 Equal feed run: acid conversion 66.67 %, alarm "Acid conversion low", goal not met. Matches my 67 call (engine 66.67). Raised ethanol to 288: 89.82 %, won. Retry kept my build. Good moment, I smiled: the number I guessed on paper was the number on the screen.
- 14:24 L01: predicted 30.2 kg/h H2 (engine 30.24). Built feeds, mixer, reactor, separator, tank, vent. Set N2 140.1 and H2 30.2. Won run 001, three flasks needed a second go (I missed the vent flask: 0.215 kg/h vent). Failure try: N2 70 (half): alarms, but no printout card appeared and the run just sat (bug 24). Retry kept the build.
- 14:33 L05: stray tank, found "delete unconnected" helper. Default air 600 aborted R-105 at 1436 C, a clear message (the fail path is good). Air 1000: won, 3 flasks, run 002. Printout 8.24 against 8.25 elsewhere (bug 26).
- 14:38 L10: called K = 4.9e-5. 200 bar, 3 stages: 40.71 % NH3, goal met, one flask. Tried 25 bar: 11.37 %, alarm "NH3 under 20", paused, no card (bug 24). Typed 925 bar by clicking the dial number: the keypad answered "outside the scale" with the range, good. 200 bar with one stage at 1920x1080 failed with "Stage 1 ... 345.6 C, above the 200 C limit. Add stages", a good message.
- 14:40 L15: called 815 K, built a heater, pipes, ran the defaults: 10.92 % NH3, hottest 527 C, two flasks. Won.
- 14:42 L19: called recycle 1892 kmol/h, built the loop with the 3-way mixer, won first run, three flasks, recycle matched my hand number.
- 14:46 L24: long. Notebook has an 11-step build order; I did steps 1-4, lit it at 65 C, then did nothing else (my mistake, I skipped the "wait, then coolant 52, feed 215" steps). Interlock tripped, 0.174 of 3.5 kmol, GOALS NOT MET, printout clear. Retry, ran again, did not finish a second time. Lost; not counted as a game bug. The build-order panel covers the parts rack (bug 23).
- 14:52 L28: opened with a ready plant. Default 800 C gave 85.74 t/d. Victor said 880 C. Set it: 33.14 GJ/t, 95+ t/d, won, one flask. The heat exchanger tags in the drafting view overlap (bug 22).
- 14:55 L29: called offset 5 %. Four tunings (Kc 3 / Ti 20, Kc 2 / Ti 50, Kc 3 / Ti 35, Kc 3 / Ti 25) failed on overshoot or worst deviation; Kc 3 / Ti 45 won, IAE 150, 3 flasks, run 005. The chart plus red alarm told me what to change.
- 15:00 L35: called 420 min. Clicked eight cards in order, 1,015 min, no hazard, three flasks. Fail: heat card first, no circulator: HAZARD row, run paused, "H2 release" alarm (bug 25), no card (bug 24).
- 15:04 L39: called 110 m. Defaults 3 in lines gave 35.9 m3/h. 4 in / 4 in: suction 2.11 m/s red. 5 in suction, 4 in discharge, P3: delivers 64.11 m3/h, 2 of 3 flasks. Won.
- 15:06 Career (C): opened, read the Year 1 decision, clicked Choose A once (nothing visible but a strip over the text), clicked Advance and the decision lapsed to B (bugs 18, 19). Month 2, then an incident card (Press again worked), warnings tripled (bug 20). Advanced to the Year 1 review dialog (revenue 329, margin 16.9). Stopped there: I did not play the 60 months.
- 15:10 1920x1080: title, Chemical library, Ethyl acetate, Make it: the card had no answer box (bug 28). Built the same plant, ran the equal feed: 66.67 %. Stopped at "Acid conversion low".
- 15:14 1920x1080 L01: predicted, built, won run 001 (feed 52.85 USD/h, 21 actions). Two feed bank pop-ups stacked; closing one left the other pinned.
- 15:18 1920x1080 L10: won after the 345.6 C message.
- 15:20 GPU shots (below).
- 15:27 Empty plant on L10 at 1280: Turn for Commission shows the "haven't predicted" dialog, Run anyway, then Tomas "Every outlet must end somewhere" and the key returns to design. Fine.

## Jobs

| Job | Played to result by mouse? | Won / lost | Notes |
|---|---|---|---|
| LIB_ETHYL_ACETATE | yes, 1280 and 1920 | equal feed lost at 66.67 %, ethanol 288 won at 89.82 % (1280) | bug 28 at 1920 |
| L01 | yes, 1280 and 1920 | won; fail try (N2 70) no card | about 10 min at 1280 |
| L05 | yes | won, after abort at default air | 8.24 vs 8.25 |
| L10 | yes, 1280 and 1920 | won, fail at 25 bar | no card at 25 bar |
| L15 | yes | won, 2 flasks | no fail tried |
| L19 | yes | won, 3 flasks | no fail tried |
| L24 | yes | lost (my misplay), goals not met card | retry looped |
| L28 | yes | default failed, won at 880 C | |
| L29 | yes | 4 fails, then won | |
| L35 | yes | won, 3 flasks; fail by order | no card |
| L39 | yes | won, 2 flasks | |
| Career | partly | answered one decision (lapsed), advanced 2 months and a year | year review reached, 60 months not played |

## GPU shots (no play)

- Title at 2560x1440 and 3840x2160: normal painted lab, menu readable, no overlap. A bright streak crosses the gantry behind the vessel at both sizes; not filed (looks like glare).
- L22 at 2560x1440 (endclose) and 3840x2160 (nbclose): the hall, no classic world, hero plant readable, recorder and message bar readable. At 4K the printout docks right and does not hide the plant's hero (bug 16 stays fixed).
- L35 at 2560x1440 (plant) and 3840x2160 (endclose): the SOP panel is half under the printout at 2560 (bug 35); at 4K it is readable and well placed. No classic-look leak at either size.

## What I did not do

Styrene stage; low tier; pad; the Career past Year 1; Retry on L15/L19/L28/L29/L39; fails on L15, L19; L22 by hand (GPU shot only); prediction scoring on L15, L19, L39 beyond typing the number; resize while playing; save and resume; sound.

## Would I open it again tomorrow?

Yes for the library: guess K on paper, see the same number. No for the Career until the confirm strip stops sitting on the text. Lena, playtester.

---

# Pass 2 hand-play gate (Lena, by mouse, 1600x900, NVIDIA GPU, throwaway save)

Styrene and propylene were played before the holo-overlay fix (their log has a SCRIPT ERROR in um_feed.gd:45); every later job ran with 0 script errors.

| Job | Result | Numbers |
|---|---|---|
| LIB_STYRENE | passed on the second run | 75.97 % converted (goal 75 %), steam 5.40 mol/mol, 3 of 3 flasks; first run 59.43 % and the card said to add steam |
| LIB_PROPYLENE | not passed | 1 bed 16.01 %, 2 beds 26.58 % (goal 33 %); heater 3 could not be opened (bug 48) |
| LIB_DME | passed | 87.90 % at 285 °C (goal 87.5 %), 3 of 3 flasks; 300 °C gave 87.25 % while the window read "87 %" (bug 52) |
| L30 Tune it | passed | IAE 410.5 K·s (target 500), overshoot 5.42 %, 3 of 3 flasks |
| L35 Start-up | passed | heat before the circulator: HAZARD, hot spots, goals not met, the card says start the circulator first; correct order 1,015 min, 3 of 3 flasks |
| L39 Size the line | goals passed, 1 of 3 flasks | 62.26 m³/h, NPSH margin 2.1 m; no CALL IT line (bug 51) |
| Career | stopped at month 24 | no way found to book an inspection; strikes ended the run (bug 49); year-2 review off-screen (bug 50, fixed) |
| B flip | works | table and hall both ways; does nothing on L39 (a hall-only job) |

Not reached: Career year 3, propylene with three beds, Cute mode, any size but 1600x900, pad and touch.

---

## Pass 3 hand play, Mateo (mouse, 1600x900, GPU), 2026-11-29

Setup: branch v0.14, desk harness on the NVIDIA RTX 4090 (Vulkan, Forward+), 1600x900, mouse only. The harness only accepts slot letters a to h, so I used slot h (not "mateo3"). The slot already held an old save (5 of 150 stars, chapters 0, 1 and 10 done), so it was not a fresh career. Screenshots are in the slot's shots folder under the names quoted below. I am a second-year chem-eng student and I called every prediction by feel, not by calculation, and got all of them wrong.

### Minute by minute (wall clock)

- 20:13:58 Game starts on the NVIDIA card. Title shows Continue shift, New works, Works map, Chemical library, Sandbox, Settings, Quit. There is no "Career" entry on the title.
- 20:14:09 Library, Propylene. Tiles: Feed, Equilibrium reactor, Product tank, Heater, "Fuel gas to the heaters". The text says "beds with reheating" but there is one reactor tile (prop1).
- 20:14:15 Make it. Paper card with a sketch of three heaters and two reactors; the words "heater" and "reactor" sit on top of the dashed lines and on each other (prop2). I called 38 %. The first "8" I typed on the keyboard was lost (only "3" showed, prop3); the on-screen pad worked (prop4).
- 20:14:32 Drafting table opens. Faint cyan towers stand on the board before I place anything; I could not tell if they were scenery or my plant (prop5, pl1). Placed a heater, a reactor, a tank, and piped them.
- 20:15 Pipe test: clicked a reactor outlet, a pipe followed the cursor (pipe1). One Esc dropped the pipe and the pause menu did NOT open (esc1). Pass. The second Esc also did nothing visible (esc2); the third opened PAUSED (esc3). So the pause menu needed three Esc, not two, when a build tool was still selected.
- 20:15 Clicked the heater that stands behind the reactor bed: the heater card H-102 opened, not the bed (heat1). Pass. It was on "NONE (ADIABATIC)" with a red line "does 0 kW"; I set FIRED (heat2).
- 20:16:05 Commission, 1 bed: 16.01 % converted, goals not met, call 38 against engine 54.14 (com1, com2). The card told me to heat again and add a bed.
- 20:16:22 Retry kept my build; the camera jumped to a different framing (retry1).
- 20:17:41 Two beds (second heater and reactor), 26.58 %, not met (com3). I had to delete a stream (trash on the pipe card) and re-pipe through the new bed; the first try put my new reactor in front of the old one and hid its ports (add1 to add3).
- 20:18:33 Three beds with a FIRED heater before each: 34.03 % converted, goal met, 2 of 3 flasks (com4, com5). The call-it flask failed (38 against 54.14).
- 20:18 Inlet test with no free outlet: I clicked the tank inlet with no pipe started and the tank card opened (inl1); with the reactor tool selected I got a red line "Occupied by R-108: nearest free spot is the green tile at column 16, row 0" (inl2). I did not find the exact "no free outlet" message.
- 20:19:33 Library, Cyclohexane: tiles Feed, Mixer, Equilibrium reactor, Product tank, "Thick wall, relief valve", "Product cooler" (cyc1). I called 50 %.
- 20:20:41 First run: 82.84 % at 1.5 bar, goal 99.9 %, not met (cyc7). Raised both feed pressures (eight clicks each, 5 bar a click, 40 bar), window read 100.0 %.
- 20:21:44 Second run: 99.99 %, goal met, 1 of 3 flasks (cyc13). The hall shows feed bottles, a mixer drum, the reactor, a green heat exchanger and the tank (esc6).
- 20:22:49 Library, Isobutene: tiles Feed, Equilibrium reactor, Product tank, "Vacuum skid" (iso2). I called 45 %.
- 20:23:26 First run 56.51 % at 2 bar, goal 75 %, not met (iso8).
- 20:23 to 20:24 Pressure knob: from 2 bar the minus button jumped to 0.1 bar, plus jumped to 5 bar (iso10 to iso14). Clicking the number opened a keypad; I typed 0.5 (iso17).
- 20:24:43 Second run: 80.77 % at 0.5 bar, goal met, 2 of 3 flasks (iso18). No Next job button here (last in the list).
- 20:24:58 Works map from the pause menu: chapters 2 to 11 are locked, 5 of 150 stars (map1, map2). Chapter 9 job 34 "HAZOP Node" says "Finish chapter 5, The Loop, first" and START is dead.
- 20:25:26 Title Works map (a 3D board): chapter 11 "Career", job "The Works: Five Years", locked with the same message (car4). No Settings switch that unlocks it (set1, set2).
- 20:26:22 Continue shift put me in the Night Shift job (cont1). Turned the dial down with [ ; the cooling water pump tripped (cont3).
- 20:27 Pause, Title (q2: a stale stream card "S-115 No flow yet" floats over the title lab), Quit. The process exited.
- 20:29 to 20:31 Restart hung: the old Xvfb kept the GPU window lock. `stop` freed it.
- 20:31:33 Started again, same slot, Continue shift: "Loaded Autosave", dial 402, pump still tripped, clock 0:30, same camera (r2). Save and resume pass for a shift.

### Table

| Job | Result | Notes |
|---|---|---|
| LIB_PROPYLENE | passed (34.03 %, 3 beds) | 16.01 % then 26.58 % then 34.03 %; heater behind bed opens the heater; Esc drops the pipe; flask 3 failed (called 38, engine 54.14) |
| LIB_CYCLOHEXANE | passed (99.99 %) | 82.84 % at 1.5 bar first; pressure is the fix; call 50 against 82.84 |
| LIB_ISOBUTENE | passed (80.77 %) | 56.51 % first; 0.5 bar by keypad; call 45 against 56.51 |
| Chapter 9 job (L34/L35/L36) | not reached | locked behind chapter 5 on this save |
| Chapter 10 job (L37/L38) | not reached | locked, same reason |
| Career, year 3 | not reached | title has no Career entry; chapter 11 locked behind chapter 5 |
| Save, quit, Continue | passed | on a Night Shift, not a Career |

Result card: it never covered the plant I needed on the three library jobs (it takes the right 30 % of the hall, the reactors and tank stayed visible). The Numbers fold opens and shows Metrics (converted, beds, heater duty or pressure). The CALL IT line shows my number, the engine number and FAIL, and sits under the metrics. Retry keeps the build and settings.

### Bug list

High
- 53. Career, chapter 9 and chapter 10 cannot be reached from a normal save: everything past chapter 1 and chapter 3 is locked behind chapter 5, and the title has no Career entry (it is chapter 11 on the Works map). Three of the five jobs on my list were blocked. This may be by design; if so the audit needs a seeded save. Evidence: map1, map2, car4.

Medium
- 54. Pressure knob steps are too big: plus and minus move between 0.1 and 5 bar in one click (mouse wheel the same). The isobutene vacuum window (0.3 to 2 bar) cannot be reached with the buttons; only the click-the-number keypad works and nothing says so. Evidence: iso10 to iso14.
- 55. The library card lists blocks that the drafting table does not offer: Cyclohexane "Thick wall, relief valve" and "Product cooler", Isobutene "Vacuum skid", Propylene "Fuel gas to the heaters" (the palette has Stack). The hall already stands with a cooler and a skid I never built. The card and the table disagree. Evidence: cyc1 against cyc3, iso2 against iso5, esc6.
- 56. The board camera reframes after Commission and Retry (zoom and pan change), so ports move under the cursor between shots. Evidence: pl3 against retry1 against r3a.
- 57. A stale stream card ("S-115 No flow yet: commission the plant") floats over the title screen after leaving a job. Evidence: q2.
- 58. Result card text is cut at the bottom: Mara's note is clipped under the Retry buttons, no "..." and no scroll hint ("go on" half cut in com5; "(the coldest" in com1). Evidence: com1, com5.
- 59. Heater and stream cards open over the plant I am editing: the H-112 card covers reactor 3, the S-xxx cards cover the tank and outlets. They need the close button to see the plant. Evidence: h3a, add4, r3b.
- 60. Ghost towers stand on the board at the start of Propylene and hide the heater I just placed. Evidence: pl1, pl2.

Low
- 61. Esc needs three presses with a tool selected (pipe, tool, menu). Evidence: esc2, esc3, esc5.
- 62. Tip text "Esc or" is cut off at the bottom of the Mara panel while a pipe is carried. Evidence: pipe4.
- 63. Propylene sketch: the words heater and reactor are struck through by the dashed lines and overlap each other. Evidence: prop2.
- 64. Equilibrium Window: the "CEILING %" tag and the "250 °C 100.0 %" tag touch at the top of the curve. Evidence: cyc12.
- 65. Clicking a locked job on the in-game Works map changes the Mara panel to Tomas with the lock message. Evidence: nav1. The in-game map also runs chapters 9 to 5 right to left on the second row and the second-row cards are clipped by the info bar (map1).
- 66. The title Works map changes the selected chapter on mouse wheel. Evidence: car2.
- 67. Typed digits can be lost when two keys come fast (38 became 3). Probably the harness; the pad works. Evidence: prop3.
- 68. Harness: after Quit the Xvfb keeps the GPU window lock; the next `start` hangs until `stop` runs. Not a game bug.

### Not reached

Chapter 9 job, chapter 10 job, the Career (year 1 to 3, inspections, incidents, year review against end card, "..." text in the Career), the "no free outlet" message exactly, B flip with a plant on the table, Cute mode off, any size but 1600x900, pad and touch.

Would I open it again tomorrow? For the library, yes: three beds and a vacuum are fun to find. I would not know about the Career at all from the title. Mateo, playtester.


## Pass 3 hand play, part 2: Career, chapter 9, chapter 10 (Mateo, mouse, 1600x900, GPU)

Setup: desk slot g, data folder deleted first, started with CB_UNLOCK_ALL=1 through the GPU wrapper at 1600x900; the log said "Using Device #0: NVIDIA GeForce RTX 4090". Real xdotool mouse, one shot per call. Branch v0.14, 2026-11-29. Shots are in the slot's shots folder under the names quoted below. Honest note: I forgot to do the Quit and Continue check after year 1, so I did it at month 37 (after the year 3 review), which is a better test anyway.

### Minute-by-minute log (wall clock, IST)

- 20:37 Start, splash, title. Title has no Continue on a fresh slot. Works map (shot m1), clicked chapter 11 label, Career card "The Works: Five Years" (c11). The map board slid about 12 px between m1 and c11, so a label moved under the cursor.
- 20:37 Start. Brief card (k1) is see-through: the Career panel text shows through it. Start work.
- 20:37 Before answering the year 1 decision I pressed Advance 1 month on purpose. It did not run and said: "Advance did not run: a decision is waiting. Choose A or B, or press Advance again and it lapses to B." (k3). Good, it warns before the lapse.
- 20:37 Year 1 decision, economy catalyst grade (A -0.07 MUSD) or standard (B 0.00). Chose B, one click (k4). Three contract offers: ammonia 4000 t/mo +12 % over spot, signed; methanol 7000 t/mo +12 %, signed; a second methanol offer at 5 % under spot, declined. Each accept needs two presses. Bought heat recovery level 1 for 8.0 MUSD (pays back in 12 months by its own card). 
- 20:39 Next decision stopped at month 7: ethanol catalyst 67 %, and "INCIDENT AHEAD, ammonia inerts" (k15). Called the contractor (0.30 MUSD, 2.61 MUSD over 3 months against 8.16 if ignored). Bought ethanol catalyst (0.5 MUSD) and booked the ethanol turnaround for month 10 (k19 to k21).
- 20:40 Stop at month 11: ammonia, sulfuric acid and methanol inspections due within two months. The stop line carries three Inspect keys (k23). Pressed each twice (150k each). The alert line then said none (k28).
- 20:41 Year 1 review (k29, k30): operating margin 39.8 MUSD, investments 8.9, net 30.8, cash 90.8. The ledger behind it said 39.8 total. Match. Course FLAGSHIP.
- 20:41 Year 2 decision (turnaround contractors or own crew). Chose B, needed two presses (k32). The line under "YOU CHOSE B" reads "OWN CREW: book it for month 15 ..." which is the other option (k33).
- 20:41 Month 15 stop: gas up 54 %, advice "take the rates down on the gas-hungry plants". I did not touch the rate dials (they are deep inside the plant cards). That was my mistake as a manager, and it cost me. Month 15 to 20: another ammonia inerts incident, called the contractor. Month 20 stop: ethanol inspection, pressed Inspect (k40). Ledger then showed this year -11.5 MUSD and gas at 8.26 per GJ (k41).
- 20:43 Opened the ammonia card (catalyst 74 %, wear 15 %). Bought catalyst (3.0 MUSD), booked the turnaround for month 22 (k44 to k47). The sulfuric acid card said "inspected month 15", so the month-15 turnaround that decision B booked went to sulfuric acid, not ammonia (see bug 72).
- 20:44 Month 21 stop: methanol inspection, pressed Inspect. Year 2 review (k49, k50): margin -10.2 MUSD (revenue -15.9, operating cost +34.0), Victor 0/100, Mara 67/100, course SOLD. Total on ledger 29.6, matches 39.8 - 10.2.
- 20:44 Year 3: STRIKE AHEAD line for month 36 on sulfuric acid, with an Inspect key inside the sentence (k51). Pressed it twice; the line disappeared (k53). Decision "lock in a long contract, or stay on spot": chose A (+7.74 MUSD, 1800 t/mo ethanol at 1008 USD/t), two presses.
- 20:45 Bought methanol catalyst and booked its turnaround for month 27 (k59). Month 29 stop: ammonia catalyst "70 %, worn under 70 %" and ethanol exchanger fouled (k60). Jump to plant worked (k63). Ammonia catalyst had fallen from 96 % at month 25 to 70 % (bug 73). Bought ammonia catalyst, booked turnaround for month 31 (k67). Offers: declined ethanol +1 % over spot; accepted methanol 3300 t/mo +13 %; declined ammonia 11900 t/mo (its own card warned that the month-31 turnaround would cost 1.02 MUSD in penalty, k69). Bought ethanol catalyst and booked its turnaround for month 32 (k73).
- 20:47 Months 29 to 34: third ammonia inerts incident (contractor again). Month 35 stop: sulfuric acid inspection, pressed Inspect (k75, k76). Pressed Continue anyway on the fouled sulfuric exchanger.
- 20:48 Year 3 review (k77): margin 47.7 MUSD, investments 6.0, net 41.7, cash 117.8, Victor 100, Noor 98, Mara 88. Ledger then: total 77.3 = 29.6 + 47.7, cash 115.5 after the 2.2 MUSD catalyst I bought for the year 4 decision (A, +5.73). "Months run: 36 of 60" so the 36-month mark is reached. Flagship ON COURSE at 173 pace. No strike in 36 months and no critical alarm.
- 20:49 Quit check. Esc gives a pause menu with Resume, Restart job, Notebook, Settings, Works map, Title, Cute mode; there is no Quit there. Title, then Quit on the title, then stop, then start with the same command and no rm. Title now offers "Continue shift" (q2). Pressed it: brief shows "36 so far" (r2), Start work, and the Career is back at month 37, year 4, cash 115.5, total 77.3, pace 173.4, decision A shown as chosen, scaffolds standing at ammonia (r3, r4). Everything I left was there.
- 20:50 In-game Works map (m2): chapter 9 holds L34 to L38, chapter 10 holds only L39. Opened L36 Permit to Work.
- 20:51 L36 first try: built blocks, bleeds, depressure, drain, purge, gas test, lock and tag, break containment without the blind. Steps 11 and 12 came back BLOCKED and HAZARD: "Refused: a side is not proved isolated", with the PASSING lamp red (j5, j6). That was my way to fail.
- 20:52 Cleared and rebuilt with the outlet blind in front of the gas test: 15 steps, all DONE (j9). Called the loss 22,260 USD in the notebook (j11). Commissioned.
- 20:52 L36 result: three flasks, "The permit worked", CALL IT 22,260 vs engine 22,020 within 5 %, PASS (j12, j13). Numbers fold opened fine and has the works histogram. Retry kept my build and said so (j14).
- 20:53 Works map, chapter 10, L39 Size the Line. Worked the head on the old 62.7 mm line by hand: about 94 m (lift 14, 3.7 from 0.35 bar g, 76 friction). Typed 94 (h2).
- 20:54 Played the dials: pump P3 gave 37 m3/h; P4 with 4 inch on both legs gave 88 m3/h off the curve with NPSH margin -2.09; suction 5 inch and trim 80 % gave 61.9 m3/h at 24.8 m, NPSH margin 1.93 m. Commissioned.
- 20:55 L39 result: one flask of three (h9, h10). CALL IT 94.00 vs engine 93.78 PASS. Stopped slot g at 20:55.

### Table

| job | result | notes |
|---|---|---|
| Career, months 1 to 37 | played to month 37, no strike, no critical alarm; margins 39.8, -10.2, 47.7 MUSD; cash 115.5 | year reviews match the ledger every time; Advance warns before a lapse; Continue restores month, cash, decisions |
| L36 Permit to Work (ch 9) | 3 flasks, call 22,260 vs 22,020 passes | first try failed on purpose (BLOCKED / HAZARD, trace says why); Retry keeps the build |
| L39 Size the Line (ch 10) | 1 of 3 flasks; goals pass, call 94.00 vs 93.78 passes | the empty second flask has no line explaining it; third flask failed (pump at 111 % of best-efficiency flow, wants 70 to 110 %) |

Result cards: L36 covers the right third and leaves the exchanger visible. L39 covers the plot but the pump and dials stay visible. The Numbers fold is closed by default on L36 and open by default on L39. CALL IT sits at the bottom of the Numbers fold on both, so on L39 I had to scroll to find it.

### Bugs

High
- 69. Brief cards are see-through. The Career brief (k1) and the L36 brief (j1, j2) let the panel behind show through the card: the year 1 decision text "economy grade, or the standard one" ghosts across the top of the Career brief, and the permit panel labels ghost across the L36 brief. The front text stays readable but it is text over text, so high by the rule.

Medium
- 70. Cut text with no "...": the signed-contract lines read "SIGNED: Ammonia 4000 t/mo @ $538/t (now under ACTIVE CONTRAC" and end at the card edge (k9, k10, k70); the crews header reads "TURNAROUND CREWS (" with nothing after it (k13); the heat recovery line ends at "(6" (k11). Each signed card is also about 160 px tall for one line.
- 71. Text over text in the stop lines: when the "Stopped" text is expanded the next block slides under it and "date is a strike (three strikes close the site)" is half hidden (k35); the turnaround advice ("Book waits for a catalyst charge") runs under the incident card (k15).
- 72. The yearly decision cards do not say which plant they act on. Year 2 B "Buys catalyst 1.2 MUSD + Books month 15" went to sulfuric acid (its card says inspected month 15, catalyst 96 %), while the year 1 review had told me to book the ammonia turnaround for month 15 (catalyst 81 %). Ammonia stayed worn and cost me (see 73). I infer the plant from the orange marker and the 1.2 MUSD price, I did not see a name. If it is ammonia and I misread, the ammonia card is wrong instead. Also, after "YOU CHOSE B" the card prints "OWN CREW: book it for month 15 with one crane and the Works' own people: out 10 days", which describes A (k33).
- 73. Ammonia catalyst fell from 96 % at month 25 (just after its turnaround, wear 2 %) to 70 % at month 29 (wear 6 %), against 81 % to 74 % over the eight months before. The stop line said "the wear is otherwise ordinary" (k56, k60, k63). Either the cause is hidden or the decay is too fast right after a change-out.
- 74. The board camera: every stop moves it. At month 11 it jumped to the ammonia vessel (k23); from month 15 to month 37 it sat on a depth-of-field-blurred shelf with no plant in it (k37 to k79, about 25 shots). In L36 the zoom changed after each click (j4, j7, j9), and after Retry. The title Works map also slid between m1 and c11. Ports and buttons moved under the cursor.
- 75. The Career panel reflows under the cursor. Pressing a first-press key turns it into "Press again..." and changes its width, and after each Inspect the whole panel moves up by about 110 px (k24 to k27), so the second click lands on another button. Inspect keys in the stop line also shift when one clears. I needed a shot between every click.
- 76. L39 result card: flask 2 is empty although the call passed and all four goals passed, and only flask 3 gets a red line (h9). I could not tell what flask 2 wants. The flask text in the card should list all three.
- 77. After Continue shift in the Career, Mara shows the build-grid lesson ("The fenced square is the build grid: every cell is 2 m. Units will snap to it.", r3), the brief shows "Budget $60,000,000, spent $0" while cash is 115.5 (r2), and an old ammonia incident card is back on top of the panel with "until month 37".
- 78. Booking layout: the Book button becomes a 300 px tall teal slab the height of the advice text with faint white "Book" on it (k19, k20, k59), and after booking the plant card is a screen of empty teal until scrolled (k21, k47, k73).

Low
- 79. Pause menu has no Quit and Title leaves without a question (q1). It saved fine here.
- 80. The year 1 decision took one click, years 2 to 4 took two (confirm). Contract accept, decline and buy all need two presses except decline, which is one; that is consistent enough but nothing says which.
- 81. Formulas in the Inspect keys are lower case: "(nh3)", "(h2so4)", "(ch3oh)", "(c2h5oh)" (k23, k51).
- 82. The same ammonia inerts incident came four times (months 7, 15, 33, 37 area) with identical text; I only ever called the contractor. "Go to the plant" not tried.
- 83. Chapter 10 has only L39 on the in-game map; L38 is in chapter 9 (m2, m3). Not a bug, but the brief from the manager assumed otherwise.
- 84. Balance, for the manager: after a gas spike of 54 % and no rate cut the year 2 margin fell from 39.8 to -10.2 MUSD and the course flipped to SOLD. The advice was on the stop line but the rate dial is three scrolls inside the ammonia card. Fair, but easy to miss.

### Year review against ledger

Year 1 review 39.8 against ledger 39.8; year 2 review -10.2, ledger total 29.6 (39.8 - 10.2); year 3 review 47.7, ledger total 77.3 (29.6 + 47.7). Investments, net and cash at year end were consistent with the cash line each time (90.8, 76.1, 117.8).

### Not reached

Year 4 and 5, any strike or critical alarm (none happened), "Go to the plant" on an incident, rate dials on a gas spike, the gas hedge card, heat recovery levels 2 and 3, own-crew option A, any chapter 10 failure and Retry, the Career at any size but 1600x900, pad and touch, the Cute mode off. Quit after year 1 was done at month 37 instead.

Would I open it again tomorrow? The Career, yes: the stop line with a key beside the warning is the first time it felt like running a plant. I would be angry once about the see-through brief and the camera sitting on a shelf. Mateo, playtester.
