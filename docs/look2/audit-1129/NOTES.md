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
