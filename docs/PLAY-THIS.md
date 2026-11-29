# Play this (branch v0.14, not released)

## Start
```
make run SAVE=fresh
```
This plays from the beginning on a new, separate save (`build/fresh-data`, wiped at each `SAVE=fresh` start). Your own save, settings and Career are not touched. `make run SAVE=continue` goes on with that save.
The game opens on the RTX 4090 in a 1600x900 window (`WIN=1920x1080` for more).

Other ways to start:
- `make run SAVE=tour`: a separate save with every chapter and the Career open.
- `make run LEVEL=L28`: straight into one job; it does not write any save. `LEVEL=C` opens the Career, `LEVEL=LIB_STYRENE` a library stage.
- `make run LOW=1`: the low tier on the integrated GPU. `make run CLASSIC=1`: the classic look.

## New since the last hand-over
- **Build jobs open on the holo-table.** The drafting table is the lab's glass table: the plot, the parts and pipes as before, drawn as a blueprint. The plant still to build shows as faint ghosts where the solution puts it. B still flips to the hall.
- **The kid's control lab** stands on a mezzanine along the glass wall of the hall: monitors, a holo-table with a turning molecule, neon flask and ring. It steps out of the way when it would block the camera.
- **Worksheets in glass.** Chapters 8 to 10 and the Career: the worksheet is a smoked-glass panel at the right (about a third of the screen), with the hall beside it. The notebook, result card, strip chart and instruments use the same glass. No classic view on these jobs.
- **Failed runs** frame the unit that failed and show it (glow, frost light, plume or beacon); the result card stays on the right.
- **Chemical library**: a full-window holo wall in the lab. 15 chemicals, each with its molecule; the page shows how it is made as large block tiles (feeds, reactor, separation, product, with heat and safety under the reactor) and a large Make it. Eight organic stages you can pick and build: ethyl acetate, styrene, dimethyl ether, cyclohexane, ethylbenzene, propylene, ethylene, isobutene. Each stands in the hall as its own plant (styrene's steam superheater and separator, cyclohexane's hydrogen bullets, ethylene's furnace, isobutene's vacuum skid) with its own camera.
- Lab corners for the bench jobs (L09, L18). Vessels show weld seams and nameplates.
- Fixed: L35 no longer calls a heating mistake a hydrogen release; L05's printout and heat ledger agree (8.25 MW); a part picked on the drafting table no longer leaves its name floating in the hall.

## Ten minutes
1. **Chemical library** (3 min). Title, Chemical library. Pick propylene, read the blocks, Make it. One bed stops at 16 %; heat between beds to pass 33 %.
2. **L02** (2 min). See the holo-table and the ghost plant; build it; press B for the hall.
3. **L35 Start-up** (2 min). The worksheet beside the hall. Put the cards in order and run.
4. **Career** (3 min). Advance a few months; the decision text opens under Details.

## Known to be rough
- Art target (7 or better per job): see the pass 2 scores in `docs/look2/audit-1129/AUDIT.md`.
- Open bugs: `docs/look2/audit-1129/BUGS.md`. High: in the Career a playtester did not find how to book an inspection, and the strikes ended the run at month 24 (#49); propylene's third heater could not be opened in one playtest (#48, played before a fix; not re-tested). Most visible: some hall cameras leave much empty floor or wall (L08); tags over pipes on L28 (#36); dark header chips on the glass panels turn light (#44).
- Ethyl acetate has no separation step; the ethylene stage is an equilibrium upper bound (a real cracker never reaches it, the stage text says so).
- Pad play and the low tier were not hand played this round.
- Sound: nobody has listened to it.

## Classic look
`make run CLASSIC=1` draws every job in the old look (developer switch). Inside the game, B flips a build job between the holo-table and the hall.
