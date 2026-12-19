# EQUILIBRIUM on phones and tablets

Android first (Pixel 9a tested, see `docs/look2/audit-1129/PHONE.md`), iOS second. The game ships landscape only (`window/handheld/orientation=4`); `application/config/quit_on_go_back=false`.

## What the game does (BLACKMETAL kit, `godot/addons/blackmetal`)
- **Back** (`BM.back_requested`, `main.gd _on_bm_back`): means Esc: close one layer, then open the pause plate. It decides one frame later and acts only if Back changed nothing, because the shell (core) may already close its own layers on Back. Back never quits; on the title it does nothing.
- **App to the background** (`BM.focus_lost`): writes the engine autosave, the pending design edit and the Career copy, and stops the plant clock (the speed key is one tap away). The kit then snapshots the saves.
- **Touch input** (`docs/TOUCH-LESSONS.md`): views and dragged controls read fingers themselves (`ui/eq_gesture.gd`), never the emulated mouse. Plot: one finger pans, a pinch zooms about the fingers, a twist turns a quarter. Hall: one finger orbits, a pinch zooms and pans, a finger on a wheel turns it. Knob: drag up or right for more (one step per 8 dp), tap the left or right half of the dial row for one step, tap the number for the keypad. `scripts/touch-test.sh` runs the touch tests without core.
- **Knob fine adjust on touch** (`ui/knob.gd`): hold a finger still on the dial for 0.35 s (it buzzes, an amber ring and a FINE tag appear), then drag: each notch (8 dp of travel) is one fine step instead of one coarse step. Lifting the finger ends it; moving before the hold ends is a normal drag. Shift/Ctrl/wheel stay for the desktop; the - / + buttons are the other touch route.
- Insets: core's `app.inset` (CB_INSET, `DisplayServer` safe area); the kit's `BM.safe_margins()` is not read by the game.
- **Safe-area guard** (bug 202, "the whole UI is shifted to the right and cut off" on the owner's phone; `ui/eq_safe.gd`, `main.gd _watch_safe_area` and `game_relayout`). The cause in core was NOT found: core is not in this tree and the phone was not at hand. What is known from Godot 4.7.2's Android source: `get_display_safe_area()` answers (0,0,0,0) until the window has its insets, the other orientation's rectangle while the phone turns, and sends no resize when a landscape phone is turned over. The game stored its first reading without applying it. Now every new reading goes to the shell, and `EqSafe.fit` repairs the root when it is off the screen or the inset is one a screen cannot have (negative, over 30 % of a side), and raises a side that is under a notch. Off a device it does nothing (flows with `CB_INSET` are unchanged). A debug build prints `EQ_SAFE win=.. view=.. safe=.. shell=.. want=.. root=.. [FIXED ..]` to logcat and shows it at the bottom of the screen for 20 s: **if the UI is still shifted, a photo of that line says why**. Desktop preview: `EQ_SAFE_AREA=l,t,r,b` or `EQ_SAFE_RECT=x,y,w,h` (window pixels) with a phone layout.

## Tests
`godot --headless --path godot -s tests/safe_area_test.gd` (258 checks, needs neither core nor the sidecar): ten phone and tablet windows (16:9 to 21:9, portrait, 4:3, UI scales 1.33 to 2.67), a hole left or right, bars, no answer, the other orientation's rectangle, a root shifted right. Run under xvfb in real 2400x1080 and 1080x2400 windows as well. Not run: the real game with core, any device.

`godot/tests/phone_flow.gd` has four opt-in steps (not in the default run, never run: core is not in the tree where they were written): `-- back knob_fine portrait tablet`. `portrait` is 720x1280 with a status bar and a gesture bar, `tablet` is 2560x1600; both check title strips, HUD pieces, a unit plate, the pause plate and the keypad against the safe area. Run them, read the failures, then add the names to the default list and raise `flow-min.txt`. `tests/phone_shots.gd` takes the pictures (`phone|tablet`, `WxH`).
`scripts/onboard-test.sh` (no core needed, `docs/ONBOARDING.md`) walks the first-run cards with real taps at 2400x1080 and 1080x2400 inside a notch and a gesture bar.

`scripts/touch-test.sh` (no core needed, see `docs/TOUCH-LESSONS.md`) covers the gesture state machine, the plot and hall cameras, the lab's wheels, the knob, the cooler dial, the camera buttons and the list scroller with real touch events at phone window sizes.

## Portrait
Not shipped. Before orientation 4 is changed to sensor, `portrait` must be green and the shots looked at on a device: the HUD is built for the landscape thumb row.

## libnode.so is not 16 KB aligned (bug 119)
Play requires 16 KB aligned native libraries for new targets. `libcbnode.so` already is (`scripts/build-android-native.sh`). nodejs-mobile's prebuilt `libnode.so` (62 MB) is not and cannot be patched: `scripts/relink-libnode-16k.sh` builds it again with `LDFLAGS=-Wl,-z,max-page-size=16384` (NDK r25-r27, 15 GB, 90-150 min), checks `readelf -lW` for 0x4000, installs it into `~/.cache/cobanana/nodejs-mobile/bin/arm64-v8a` and prints what follows (`scripts/build-android-native.sh`, export, `zipalign -c -P 16`, one run on a device). Written, not run.

## iOS
Nothing has been done: it needs a Mac (Xcode, the Godot iOS export template, a node runtime for the engine: nodejs-mobile ships an iOS framework, `core/` would need the bridge). Enable file sharing in the export preset (kit README, "On phones and tablets", item 4).
