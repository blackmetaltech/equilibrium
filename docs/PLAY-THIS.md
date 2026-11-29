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
- **Chemical library** (title menu). Each chemical shows what it is used for, how it is made (the reaction and the blocks: feeds, reactor, separation, product) and **Make it**, which opens the stage that makes it.
  - Campaign chemicals: ammonia, sulfuric acid, nitric acid, hydrogen, methanol, ethanol, propylene glycol. Make it opens the job that makes it.
  - Two new organic stages: **ethyl acetate** (an equilibrium you push with excess alcohol) and **styrene** (an equilibrium you push with steam and low pressure).
- The plant hall at dusk, with a store along the glass wall and scanned props (shelving, drums, gas bottles, carts, extinguishers, switch boxes). Vessels in scanned brushed steel. Lower cameras.
- The lab: glassware, microscopes and carts at the benches.
- The result card sits on the right; the hall stays lit and the camera keeps the plant in the free left part.
- Keys and chips in sentence case (Design, Commission, Run, Advance 1 month, Next decision).
- Fixed: after a window resize (seen at 3840x2160) the classic plant world and its big name tags showed through the hall.

## Ten minutes
1. **Chemical library** (3 min). Title, Chemical library. Read ethyl acetate, then Make it. With equal acid and alcohol you stop at two thirds. Raise the alcohol until you pass 85 %.
2. **Styrene** (2 min). From the library. Add steam until the conversion passes the goal.
3. **L22 The Methanol Loop** (2 min). Look at the converter's inspection port and the store behind the rack.
4. **L01** from the start (3 min). The bench as a new player sees it.

## Known to be rough
- Art target (7 or better per job) is not met yet; see `docs/look2/audit-1129/AUDIT.md` for the score of every job.
- On chapters 8 to 10 and the Career, the worksheet still covers about 40 % of the screen at 1920x1080 and more at 1280x800.
- Only two new organic chemicals; six more were cut because their data could not be backed (the reasons are in `docs/research/library_oracles.md`).
- Ethyl acetate has no separation step yet (the ester-water azeotropes have no honest model in the game).
- Open bugs (none high): `docs/look2/audit-1129/BUGS.md`. Most visible: hall name tags float without hover (#27), tags drawn over pipes on L28 (#36), the L08 stack in front of the camera (#13), L35 names a hydrogen hazard with no hydrogen step (#25).
- Styrene, pad play and the low tier were not hand played this round.
- Sound: nobody has listened to it.

## Classic look
`make run CLASSIC=1` draws every job in the old look. Inside the game, B flips one job.
