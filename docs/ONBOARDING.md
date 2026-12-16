# Onboarding: what a new player is told, and when

Owner, first phone build: "The game begins too abruptly, like here is an entire setup. We need to give context on what is going on and how to play: what the stage is,
what is being manufactured, so the player can build a model in their head, and only then can they play."

## What a new player gets
| When | What | Pages |
|---|---|---|
| New works on a save that has not seen it (or the first job entered any other way) | **The introduction**: the Works, what it makes and why (ammonia, fertiliser), why it is hard (equilibrium), what a job is (brief, build, key, result), the four things to read on a plant, tonight's job | 6 |
| The start of every job, once | **The stage card**: chapter and place, what is made here and why, your job, what winning is, the one thing to watch | 2 |
| The first night shift (L00) and the first build screen, once each | **The tour**: the screen one piece at a time. The scrim over the game has a hole on the piece being told, the pieces already told stay half lit, the rest is dark | 7 |
| Any time | **Help**: About this stage, How to play (7 pages: the job, the view, knobs, parts, the key, the gauges, winning), Tour of this screen, The introduction, Stage cards on/off | |

Help is the **?** key during a job, **Help: how to play** on the pause plate, and **How to play** on the title. Every card has Skip; Esc and Android Back skip too. A skipped card counts as seen.
The introduction's last page is the first job's card, so L00 does not show a second one. A new game is: 6 pages, the job loads, 7 tour steps, Begin.

## Where it lives
- `godot/ui/eq_onboard.gd` `EqOnboard`: what has been seen, which card a screen is owed (`Watch`, four times a second: introduction, then stage card, then tour; one at a time; never over a dialog of the shell), Help, the ? key.
- `godot/ui/eq_onboard_card.gd` `EqOnboardCard`: the card. It blocks everything under it, sits beside the piece it points at (`place`), and keeps inside the safe rectangle it is given. Its keys are pressed from the card's own `_input` (a finger, any finger, a mouse, Enter or pad A), not by the engine's Button: a key works whether or not it still holds the focus when the finger lifts (first phone run: Next could not be pressed; `docs/TOUCH-LESSONS.md` fact 6). `ui/eq_tap.gd` is the same net under every other key (the pause plate, Saves, the ? key, the title).
- `godot/ui/eq_onboard_data.gd` `EqOnboardData`: the words. `STAGES` has one entry per job in `src/levels/registry.ts`, written from the engine's briefs and goals. A new job needs an entry (the test lists the ids); without one the card falls back to the engine's title and first note.
- Hooks: `main.gd` (`EqOnboard.attach`, `hold_clock`: a card is read with the plant clock stopped), `ui/title_screen.gd` (`gate_intro` in New works, the title's key), `ui/pause_menu.gd`.
- Remembered in `user://eq_onboard.cfg`, written through `BmSave` (atomic, backups, part of export and snapshots). A debug session writes nothing of the owner's.
- Off by itself under `--script`, `*_flow.gd`, `CB_SMOKE`, `CB_SHOT`, `CB_LEVEL` and `CB_AUTOSTART` (the flow tests and captures see the screens they always saw); `EQ_ONBOARD=1` forces it on, `=0` off.

## Phone rules it keeps
- Inside the safe area: the shell's root rectangle (core's insets, repaired by `ui/eq_safe.gd`), read again four times a second, so a late inset or a turned phone moves the card.
- Keys 48 dp (62.4 logical px) high and at least 118 wide; text through `HoloTheme.fs`, so 21 logical px = 16 sp on the phone.
- No page over 75 words; on a 540 px high landscape phone no page scrolls (Help lays its keys out in two columns).
- The ? key takes the first of five places that is clear of the HUD on the screen now, and stays there while it is free.

## Tests
`scripts/onboard-test.sh` (headless, no core): every job has a stage card; what is seen survives a relaunch and is not written when settings do not persist; the full
first-run sequence by real `InputEventScreenTouch` taps at 2400x1080, 1080x2400 (with a notch and a gesture bar) and 1920x1080; every page inside the safe area with
full-size keys and text at the floor; taps under a card press nothing; the hole is on the named piece. `SHOTS=1` under a display writes a picture of every page.

**Not covered:** the HUD under the tours is a stand-in with the real node names. Where the real panels are, whether a card covers something it should not, and the order
against the concept cards and the notebook have not been seen in the game (core is not in this tree) or on a device.
