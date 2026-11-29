# layout_flow floor 67900 -> 67150: every check accounted for (2026-11-29)

The floor was lowered in 5e3fa24 with about 120 of 744 checks not traced. This traces all of them.

## Method
- Before: a729802 (the merge just before chapters 7-10 and the Career moved into the hall). After: 3931dda (head; same layout code as 5e3fa24).
- `layout_flow.gd` and `eq_theme.gd` are the same at both commits, and so is `core`. The only change to the flow is `CB_VERBOSE` now printing each screen's check count (3931dda); it does not change any count.
- Two full runs at each commit through `core/qa/run-flow.sh`, `CB_VERBOSE=1`. Every screen's count compared.

| Run | Before (a729802) | After (head) |
|---|---|---|
| 1 | 67966 | 67183 |
| 2 | 67902 | 67177 |

## Run-to-run noise (same commit, two runs)
Only three screens move between runs of the same commit:
- Career incident card at 1920x1080: 812 / 760 before, 782 / 743 after.
- Career incident card at 1280x800: 694 / 715 after.
- L14 opening view at 1920x1080: 98 / 86 (both commits show both values).
Everything else is identical between runs. The noise explains the "about 40 between runs" in 5e3fa24.

## Per-screen change, run 1 before vs run 1 after (both sizes)
| Screen | 1920x1080 | 1280x800 | Total |
|---|---|---|---|
| L28 level view | +18 | +18 | +36 |
| L29 level view | -48 | -48 | -96 |
| L30 level view | -44 | -44 | -88 |
| L31 level view | -42 | -42 | -84 |
| L32 level view | -38 | -38 | -76 |
| L33 level view | -56 | -56 | -112 |
| L34 level view | -16 | -16 | -32 |
| L35 level view | -6 | -20 | -26 |
| L36 level view | -20 | -20 | -40 |
| L37 level view | 0 | 0 | 0 |
| L38 level view | +2 | +2 | +4 |
| L39 level view | -22 | -22 | -44 |
| CAREER level view | -22 | -22 | -44 |
| notebook L39 | -11 | -11 | -22 |
| faceplate L39 F-101 | -11 | -11 | -22 |
| faceplate L39 T-102 | -11 | -11 | -22 |
| Career board | -33 | -30 | -63 |
| Career incident card | -30 | -32 | -62 (noise band 743-812) |
| L14 opening view | -12 | 0 | -12 (noise: 86 or 98 at both commits) |
| **All screens** | | | **-805** |
| Source scan (non-comment lines in ui/, world/, screens/, root .gd: 13159 -> 13181) | | | +22 |
| **Flow total** | | | **-783** (67966 -> 67183) |

## Cause
Every real drop is on a screen that moved into the hall: the 13 board levels (L28-L39, the Career level view), the notebook and faceplates opened on L39, and the Career board. The classic annunciator draws 8 chips and the flow checks every pair of strings drawn by one canvas item (8 + 28 checks a screen); the hall annunciator draws 2 sentences (2 + 1). No screen lost a text control, and no check was removed from the flow. L14's -12 and part of the Career incident card's -62 are run-to-run noise, not a change.

## Decision
The old floor (67900) cannot be restored: the hall screens draw fewer strings on purpose. The floor stays at 67150, under the lowest count seen at head (67156 on 11-28; 67177 and 67183 today), with room for the measured noise. Open item (not a floor matter): the Career incident card and L14 counts vary between runs; the flow should wait for a settled state there as it does for the notebook.
