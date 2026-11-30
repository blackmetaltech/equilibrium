# Play this (branch v0.14, not released)

## Start
```
make run SAVE=fresh
```
This plays from the beginning on a new, separate save (`build/fresh-data`, wiped at each `SAVE=fresh` start). Your own save, settings and Career are not touched. `make run SAVE=continue` goes on with that save.
The game opens on the RTX 4090 in a 1600x900 window (`WIN=1920x1080` for more).

Other ways to start:
- `make run SAVE=tour`: a separate save with every chapter and the Career open (chapters 9, 10 and the Career are locked behind chapter 5 on a fresh save).
- `make run LEVEL=L28`: straight into one job; it does not write any save. `LEVEL=C` opens the Career, `LEVEL=LIB_PROPYLENE` a library stage.
- `make run LOW=1`: the low tier on the integrated GPU. `make run CLASSIC=1`: the classic look.

## What to play first (about 15 minutes)
1. **Chemical library** (5 min). Title, Chemical library. Pick Propylene, read the blocks (dashed blocks stand in the hall; the others you place), Make it. One bed stops at 16 %; put a fired heater before each bed and add beds until you pass 33 % (three beds did it in our play, 34 %). Press B to see the plant in the hall.
2. **L02** (2 min). The holo-table with the ghost plant; build it; B for the hall.
3. **L35 Start-up** (3 min, `SAVE=tour`). The worksheet beside the hall. Put the cards in order and run.
4. **Career** (5 min, `SAVE=tour`). Advance a few months. When an inspection comes due the stop line has an Inspect key; a STRIKE AHEAD line has one per plant. A waiting yearly decision is never skipped silently: Advance asks once.

## New since the last hand-over
- **Concept cards (11-30).** A stage that brings in a new idea now opens a short card first: two to four steps on the right, a live diagram on the left whose numbers the engine computes as you press its chips. Each card's demo step asks a question first and shows dashes until you press a chip or Show. A stage that owes more than two cards opens one "Basics this job uses" list and two cards. 20 cards cover the night shift, chapters 1 to 3 and the eight Chemical library stages (`docs/PRIMERS.md` lists them and the stage each opens before). Skip closes it; "Concepts for this job" on the briefing card and in the notebook opens it again; the pause menu has every card under Concepts. On `SAVE=fresh` they open once each; play L00, L01, L05 and L10 to see the four kinds (molecules, bars, energy ladder, curves). Chapters 4 to 10 and the Career have no cards yet.
- **High bugs fixed.** A unit standing behind a bigger one (propylene's heaters behind their beds) is opened by a click on it. In the Career, inspections are booked from the warning itself; the run no longer ends because the key could not be found. Briefing and result cards no longer let the worksheet text show through.
- **Library cards match their stage**: heat, pressure and separation equipment of each stage (styrene's superheater, condenser and three-phase separator; cyclohexane's thick wall and relief valve; isobutene's vacuum skid ...) shows on the card, dashed, "stands in the hall". The wall fits at 1280x800.
- **Result card** is narrower (about 28 % of the window); the numbers and histogram fold under "Numbers"; CALL IT shows without scrolling. A failed run frames the unit that failed.
- Loop-tuning jobs (L29-L33) open on their vessel, close, beside the worksheet.
- Career: the review and the end card say which period their margin covers; one repeated warning no longer hides the others.

## Known to be rough
- Concept cards: a first Chemical library stage on a fresh save opens one "Basics this job uses" screen (up to nine rows, each opens its card) and two full cards. On a phone the rows scroll. No card yet for chapters 4 to 10. L00 and L14's glass briefs have no "Concepts for this job" key (use the pause menu).
- Concept cards, reviews: art director 6/10, then 7/10 after one fix round; educator 6/10 on the sequence, with text fixes made. The educator's two open gaps are now done (guess first on every demo step; the basics screen) but not re-scored by the educator or the art director. Guess first hides numbers on the demo step only: the earlier steps still show the demo's default numbers.
- Art target (7 or better per job) is not met: see the sweep 3 scores in `docs/look2/audit-1129/AUDIT.md`.
- Open bugs: `docs/look2/audit-1129/BUGS.md` (no high open). Most visible: the Career board still moves under the cursor in places (after Inspect, after a Press-again key), some Career lines are cut without "..." (#71), the holo-table re-frames after Commission and Retry (#60), the isobutene pressure knob jumps 0.1 to 5 bar (use the number keypad for the vacuum window, #58), tags over pipes on L28 (#36).
- Ethyl acetate has no separation step in the engine (its column stands in the hall); the ethylene stage is an equilibrium upper bound (the stage text says so).
- Not hand played this round: pad, touch, Cute mode off, Career years 4-5.
- Sound: nobody has listened to it.

## On the phone (debug build, landscape only)
Install and start (Pixel 9a tested; your own save is kept):
```
adb install -r EQUILIBRIUM-debug.apk          # same signature: data stays; never "adb uninstall"
```
then tap the icon. Android shows an "Android App Compatibility" box at every start of this debug build (one native library is not 16 KB aligned yet): tap OK.
To open a job without touching your save (debug build only): write a one-shot launch file, then start the app:
```
adb shell "run-as tech.blackmetal.equilibrium sh -c 'printf \"--cb-level=L35\n--cb-unlock-all\n\" > cache/cb_session.args'"
```
`--cb-level=` takes `L28`, `L35`, `C` (the Career), `LIB_PROPYLENE` ...; leave it out for the title with everything unlocked. That session writes nothing to your save, settings or Career, and the next start is normal again.
What is new (pass 3): the phone has its own HUD. No console across the bottom: your left thumb has the coach line (tap it for the whole line, Why?, the goals and the log) and Parts or Chart; your right thumb has one big key that does the next thing (Commission, Run, Hold to stop, Retry, Next job), with pause and speed while the plant runs. Top left: the job and a goal lamp; top right: Fit, Hall and the gear.
What works: a chapter 1 job end to end by touch (tile, then tap the ghost; a pipe is three taps: the unit, its port, the inlet), the keypad, the hall, the board jobs (L35's cards come first, its status is one line you can open), the Career to its year review, result cards, the chemical library. 60 frames a second, also when you do not touch the screen.
What does not yet: on the Career, the Choose A / B keys only show with the sheet taken tall (the up arrow on its left edge); coach lines are cut with "..." on the ticker (tap it for the whole line); the pad, the codex and a turned-over phone were not tried by hand. Details: `docs/look2/audit-1129/PHONE.md`.

## Classic look
`make run CLASSIC=1` draws every job in the old look (developer switch). Inside the game, B flips a build job between the holo-table and the hall.
