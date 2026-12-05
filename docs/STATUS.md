# EQUILIBRIUM build status (2026-12-05)

Branch `v0.14`, not released. The last release is 0.13.0.

## What the game is
You build a chemical plant, turn the key and read what it makes. A Godot 4.7 game with the chemistry engine in TypeScript. Equilibrium, kinetics and heat decide if the plant works.

## What is in it
- Chapters 0 to 10 and the Career (five years running the Works).
- The Chemical library: 8 stages. Pick a chemical and build its plant.
- 48 concept cards, one before each new idea (list in `docs/PRIMERS.md`). Educator 7.0 of 10 (r3).

## What 0.14 adds
- Every chapter and the Career stand in the hall; the board levels (L29-L39) show their plant behind the worksheet.
- 48 concept cards: guess first, then a demo the engine computes. Chapters 0-10, the library and the Career.
- The Chemical library grows from 2 to 8 stages, and has its own wall in the lab.
- Phone layout and quality passes (three rounds).
- The drafting table is a holo-table; the briefing, result and year-review cards are glass.
- Bug fixes from hand play (ids 134-173: pipe drops, L00 by pad, L10 window, Career stop keys, cards, text). 17 ledger rows are not closed: 2 high, 8 medium, 7 low (the high ones have fix commits; the ledger is not updated). Ledger: `docs/look2/audit-1129/BUGS.md`.
- Finish pass 2026-12-05: look sweep 5 mean 5.53, 0 of 50 jobs at 7 (target 7 not met). Phone not run (no device).
- Tests run locally; GitHub Actions only builds releases.

Where it stands: `docs/CRITIQUE-0.14.md`. What to play: `docs/PLAY-THIS.md`. Decisions: `docs/DECISIONS.md`. Bugs: `docs/look2/audit-1129/BUGS.md`.

## How to run
- `make run`: build and play in a window.
- `make test`: typecheck and unit tests.
- `make flows`: the Godot flow suite.

Gate numbers: make test 174 files, 2652 passed, 2 skipped; flows 102 of 102 pass (make flows, two at a time) at c931885; fresh save boots to the title and the first card on the GPU with no script errors.
