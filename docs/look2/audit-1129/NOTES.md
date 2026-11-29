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
