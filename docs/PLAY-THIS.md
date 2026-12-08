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
- Hall look on every hall job: dark hall, warm lit units, haze, eye-level camera.
- Career balance: players who follow the review levers lose 3 of 40 seeds by month 36 (was 17).
- Round 4 fixed these hand-play bugs, each with a check that failed first: 56, 152, 155, 158, 163, 173, 175, 180, 182, 188-193, 195-200, 202-204, 206-209, 211 (open and by-design ones below).

## Playing through the desk harness
`core/qa/desk.sh` and `padgame.sh` start whatever `godot/sidecar/bridge.mjs` is on disk and never rebuild it, so a desk play could run a stale engine. Start desk slots with `make desk SLOT=e` (add `PAD=1` for the pad, `ARGS="CB_LEVEL=L01"` for a job): it rebuilds the sidecar first, then calls the harness. Other commands go the same way: `make desk SLOT=e CMD="shot name"`, `CMD=stop`.

## Try these first (about 25 minutes)
1. **The table on L01** (4 min, `SAVE=fresh`). Open L01. Look at the near-square view, the painted scale models, the hall behind the glass and the lamp on the next part. Pick a part from the tray and drag it onto the table. Lay a pipe: only the useful port caps show. The bottom bar is empty until the first run.
2. **A hall mid frame on L22** (3 min, `SAVE=tour`). Dark hall, warm lit units, haze, eye-level camera. Check the floor for glare and the near units for light.
3. **L25 build by mouse** (8 min, `SAVE=tour`). Place and pipe the plant. It passed by hand with 2 flasks (all 26 steps).
4. **The L38 board** (4 min, `SAVE=tour`). The job list sits under the priority chips and shows days and what each job waits for.
5. **Career years 1-3** (8 min, `SAVE=tour`). Read the year reviews; they name every turnaround, contract and programme. Try a refused BOOK, then Retry after a sale.

## Known not to be good yet
- Look: sweep 6 mean 6.28 of 10 (sweep 5: 5.53); 9 of 50 jobs at 7 or better (sweep 5: none). The drafting table on L01 open scored 6.4, 6.9 and 6.6 from three scorers. Not at 7. Openings look alike, the control-room boards (L29-L37) are weak, the card covers the subject, and the Career and the library wall read as dashboards.
- Four result tiles in the sweep are mid frames, not end states. Not re-shot.
- Not played by hand: phone (no device attached); Career years 4-5 after the balance fix (before it, both software-desk runs were sold at month 36); Cute mode off.
- Hand play at 541c76d, mouse, GPU (RTX 4090): L25 pass with 2 flasks, L07 with 3, L10 with 2, L38 with 2.
- Frame times, integrated GPU at 1280x800: L01 open 4.31 ms on compat (budget 4.85), 9.99 ms on low (budget 14.33); L01 mid 12.46 ms compat and 25.14 ms low. Phone tier not measured.
- Sound: nobody has listened to it.
- Ethyl acetate has no separation step in the engine. The ethylene stage is an equilibrium upper bound.

## Open bugs (ledger: `docs/look2/audit-1129/BUGS.md`)
- High: none.
- Fixed this round, each with a check that failed first: 56, 152, 155, 158, 163, 173, 175, 180, 182, 188-193, 195-200, 202-204, 206-209, 211.
- Closed by design or not reproduced (reasons in BUGS.md): 150, 162, 176 (L34 hint), 194 (Retry double click), 205, 210 (the Hess primer stays on sulfur), 144 (hint bar overlap not reachable).
- Fixed on branch pad-and-career: 201 (keys shift under the cursor).
- 143 needs a core change (pad Controls tab), filed on the factory board with a patch.
