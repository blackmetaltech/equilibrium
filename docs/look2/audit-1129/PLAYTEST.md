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
