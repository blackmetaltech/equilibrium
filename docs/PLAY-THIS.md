# Play this (branch v0.14, not released)

## Start
```
make run SAVE=fresh
```
This plays from the beginning on a new, separate save (`build/fresh-data`, wiped at each `SAVE=fresh` start). Your own save and settings are not touched.

```
make run SAVE=tour
```
A separate save with every chapter and the Career open. Use it for the later jobs.

Other starts: `make run LEVEL=L28` (one job, no save written), `LEVEL=C` (Career), `LEVEL=LIB_PROPYLENE` (a library stage), `make run LOW=1` (integrated GPU), `WIN=1920x1080` (bigger window).

## What is new in 0.14
- 48 concept cards: a short card before each new idea. You guess first; the demo's numbers come from the engine. List in `docs/PRIMERS.md`.
- Every chapter and the Career stand in the hall. Board jobs (L29-L39) show their worksheet as a board beside the plant; "Open the sheet" brings it in.
- The Chemical library has 8 stages and its own wall in the lab.
- The drafting table is a holo-table with the plant to build as a blueprint.
- L00 can be played by pad. Pipes drop on the port you aim at, and the toast names the ports.
- L10 window shows the product mole fraction next to the conversion, so it matches the goal.
- Career: stop lines name the latest catalyst event; a poisoning stops a multi-month advance.
- About 40 bugs from hand play are fixed (ids 134-173; list below).

## Try these first (about 20 minutes)
1. **A concept card on L01** (3 min). Open L01 on `SAVE=fresh`. Answer the card's question before you press a chip.
2. **The L10 window** (4 min). Move the point along the curve. The dashed line is NH3 in the outlet; the goal reads that number.
3. **Career contract and incident cards** (6 min, `SAVE=tour`). Advance a few months and read the contract and the incident cards. Inspect from the stop line.
4. **A board level, L35** (3 min, `SAVE=tour`). Walk to the board, open the sheet, put the start-up steps in order, run.
5. **The chemical library** (5 min). Title, Chemical library. Pick a stage, read the blocks, Make it. Propylene was built but not passed in hand play.

## Known not to be good yet
- Look: an independent art director scored the hall 5.53 of 10 on average (sweep 5), and none of 50 jobs reached 7. The target was 7. Mid cameras look down on the plant on most jobs; result frames are the mid frame with a card on it.
- Not played by hand: phone (no device was attached, nothing run), Cute mode off, Career years 3-5 beyond two year reviews.
- Sound: nobody has listened to it.
- Ethyl acetate has no separation step in the engine. The ethylene stage is an equilibrium upper bound.

## Open bugs (ledger: `docs/look2/audit-1129/BUGS.md`)
17 rows are not closed in the ledger.
- High, 2: 153, 154 (Career stop keys). Fix commits exist; the ledger rows still say open.
- Medium, 8: 55, 143, 150, 155, 156, 157, 162, 166. Of these 155, 156, 157 have fix commits (155 in part).
- Low, 7: 67, 68, 144, 152, 158, 163, 173.
- 143 and 144 need a core change (pad Controls tab and dropdown theme), filed on the factory board.
- 173 still needs a GUI session: L07 Called-it value not editable after the first entry, L07 card step 3 empty diagram, L09 call-it scroll reset.
