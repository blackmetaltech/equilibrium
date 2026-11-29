# Working notes and remaining list (Ingrid, 11-29)

Done:
- layout_flow floor traced (LAYOUT-FLOOR.md); later raised to 71800 after the library pages joined the audit (green suite 71855).
- CC0 kit pass (hall store, floor dressing, dusk HDRI, brushed steel, lab genius corner); L22 + lab benchmark: Sigrid 6.5 each (target 7 missed).
- Chemical library: engine (2 new organic stages, 9 chemicals, oracles in docs/research/library_oracles.py), screen in the lab, library stages in the hall, library_flow.
- make run SAVE=fresh / SAVE=continue; default window 1600x900.
- Per-job audit (AUDIT.md): mean 4.9, none at 7.
- Gate run at 36b9034: make test 162 files / 2492 passed / 2 skipped; make flows 59/59 PASS. make run SAVE=fresh starts clean (30 s, Forward+ on the 4090, no script error).

Done since: Kofi round 3 (bug 15 resize leak fixed c91583d, result card docked 0878e50, sentence case 30b8e2f, L15-17 tags 91260ff). Lena mouse playtest: 10 chapter jobs + library flow to a result (PLAYTEST.md), 18 new rows (#18-35), three high.

Done since: Kofi round 4 (#18-22, #24, #28 fixed); bug 37 (freed-lambda errors from the round-3 re-dock) fixed by Ingrid. Gate 2 at bade40d: make test 162 files / 2492 passed / 2 skipped; make flows 62/62 PASS; after e367c3a the six flows with error lines rerun clean except phone_flow (#38, older than this branch); layout_flow 71890, fix35 798. make run SAVE=fresh: 30 s clean on the 4090.

High open: none.

Remaining, in order:
1. Re-score the look after rounds 3-4 (result frames changed for every job); AUDIT.md still holds the pre-round-3 scores.
2. Hand play not yet done: styrene, pad, low tier, Career past year 1, resize while playing, save and resume.
3. Medium bugs open: #12, #13, #23, #25, #26, #27, #36.
4. Next pass (from AUDIT.md): lab corner over the hall, worksheets as objects, empty-slab openings with a placed first unit, drawer diet.

## Pass 2 (11-29 evening)

Done: glass worksheets and HUD, holo-table with a blueprint of the plant to build (framed close per job), placed units as holograms, kid's cabin in the hall, metal vessels, failure framed at the unit, six more backed library stages (DME, cyclohexane, ethylbenzene, propylene, ethylene, isobutene), library as a full-window holo wall (molecules, brick tiles, large Make it), each library stage dressed as its own plant with its own camera and feed paint (Kofi, lib_dressing.gd), result header names the chemical, bugs 25/26/27/35/50/52 fixed. make test 163 files / 2584 passed / 2 skipped. make run SAVE=fresh: Forward+ on the 4090, no script error.

Remaining, in order:
1. Career: a player could not find how to book an inspection (#49); year 3 not reached by hand. Make BOOK visible on a folded plant card and say it in the first warning.
2. LIB_PROPYLENE re-test by hand on the fixed build (#48: heater behind its bed, pipe in hand not dropped by Esc).
3. Loop-tuning opening frames (L29-L33): hero still small and far; the panel is now content height at the right edge. Tune _pick_hero for those jobs with one shot per change.
4. L01 mid: closer, but the red posts still crowd the frame; move or thin the post rows near the bench.
5. fix11_flow flake (#45): the Open warning banner missing at month 11 in 4 of 9 runs; find the board-side cause.
6. Re-score all jobs (art director) after the holo units, library wall and library dressing; AUDIT.md scores are from before them (mean 4.9).
7. L39 CALL IT line (#51); Career reflow and lapse (#53, #54); popovers in the hall (#55).
8. Not checked: pad, low tier, 1280/2560/4K beyond the library wall, Cute mode, save and resume.

## Pass 3 (11-29 night, close-out)

Done (pushed on v0.14):
- #48 fixed at the root: the unit pick took the nearest box entry, so a unit whose screen image sat inside a bigger one in front could not be opened (propylene's heaters behind their beds; also L06, L22, L25). The unit the click is most central in now wins. The "Esc did not drop the pipe" half was a message: an inlet with nothing free dropped the pipe at once but said "No free inlet fits H-112 in" over a lit pip. fix48_flow: every unit of 34 build jobs at four yaws, Esc with a pipe in hand; failed first.
- #49 fixed: Inspect keys on the stop line and on every STRIKE AHEAD line; the warnings say "Press Inspect". fix49_flow failed first.
- #45 cause found and fixed (one repeated note hid the whole open-warning line; seed-dependent). #54 fixed. #51 fixed by the fold. #53, #55 partly.
- Library cards carry each stage's hall equipment (heat, pressure, separation) under the reactor; fit at 1280x800.
- Result card about 28 % of the window, numbers fold under one key.
- Board levels open on their hero view (L29 drum close).
- Hand play by mouse on the GPU (Mateo, two parts, PLAYTEST.md): propylene passed (3 beds, 34.03 %), cyclohexane and isobutene passed; Career to month 37 (no strike, reviews match the ledger, quit/continue held), L36 and L39 to results. One high found (briefing card see-through, #70) and fixed.
- Sizes: title, library wall, L22, L30, Career, L02 result at 1280x800, 1920x1080, 2560x1440, 3840x2160 and the low tier (runner, scratch sizes sheet). Findings went to BUGS (none high after the result-card fit fix).
- Sweep 3 (sweep3/, 150 shots, 15 sheets) scored by Sigrid: mean 5.2 over 50 jobs (sweep 2: 4.95 on the same jobs), 0 at 7. Target missed; no art round started after the score (as instructed).
- Gate at the final tree: make test 163 files / 2584 passed / 2 skipped; make flows 65/65 PASS; make run SAVE=fresh 40 s on the 4090, 0 script errors.

Remaining, in order (next pass):
1. Art (AUDIT sweep 3): holo-table in a place (cabin desk, the plant at 60 %), mid camera and materials, worksheets into the world for L29-L38 and the Career. Text under 16 px in the result card, checklist and bottom strip.
2. Career board stability: #76 (reflow after Inspect and Press-again), #71 (cut text), #72 (pin edge), #78 (stale lines after Continue), #79 (BOOK slab), #73 (decision cards name the plant).
3. #60 holo-table re-frames after Commission/Retry; #58 isobutene pressure knob steps; #36 tags over pipes on L28; #63, #64.
4. #74 catalyst wear right after a turnaround: domain engineer.
5. Not checked: pad, touch, Cute mode off, Career years 4-5, resize while playing, 3840 shots came out 3840x2054 (window height capped by the desktop), fix29_flow failed once under suite load (passed alone 4 of 4 and in the final suite).
