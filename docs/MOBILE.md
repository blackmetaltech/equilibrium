# EQUILIBRIUM on phones and tablets

Android first (Pixel 9a tested, see `docs/look2/audit-1129/PHONE.md`), iOS second. The game ships landscape only (`window/handheld/orientation=4`); `application/config/quit_on_go_back=false`.

## What the game does (BLACKMETAL kit, `godot/addons/blackmetal`)
- **Back** (`BM.back_requested`, `main.gd _on_bm_back`): means Esc: close one layer, then open the pause plate. It decides one frame later and acts only if Back changed nothing, because the shell (core) may already close its own layers on Back. Back never quits; on the title it does nothing.
- **App to the background** (`BM.focus_lost`): writes the engine autosave, the pending design edit and the Career copy, and stops the plant clock (the speed key is one tap away). The kit then snapshots the saves.
- **Knob fine adjust on touch** (`ui/knob.gd`): hold a finger still on the dial for 0.35 s (it buzzes, an amber ring and a FINE tag appear), then drag: 6 px is one fine step instead of one coarse step. Lifting the finger ends it; moving before the hold ends is a normal drag. Shift/Ctrl/wheel stay for the desktop; the - / + buttons are the other touch route.
- Insets: core's `app.inset` (CB_INSET, `DisplayServer` safe area); the kit's `BM.safe_margins()` is not read by the game.

## Tests
`godot/tests/phone_flow.gd` has four opt-in steps (not in the default run, never run: core is not in the tree where they were written): `-- back knob_fine portrait tablet`. `portrait` is 720x1280 with a status bar and a gesture bar, `tablet` is 2560x1600; both check title strips, HUD pieces, a unit plate, the pause plate and the keypad against the safe area. Run them, read the failures, then add the names to the default list and raise `flow-min.txt`. `tests/phone_shots.gd` takes the pictures (`phone|tablet`, `WxH`).
The knob's fine mode was tested apart from core in a stub project (plain drag, long press then drag, early move, mouse layout) and drawn once under xvfb.

## Portrait
Not shipped. Before orientation 4 is changed to sensor, `portrait` must be green and the shots looked at on a device: the HUD is built for the landscape thumb row.

## libnode.so is not 16 KB aligned (bug 119)
Play requires 16 KB aligned native libraries for new targets. `libcbnode.so` already is (`scripts/build-android-native.sh`). nodejs-mobile's prebuilt `libnode.so` (62 MB) is not and cannot be patched: `scripts/relink-libnode-16k.sh` builds it again with `LDFLAGS=-Wl,-z,max-page-size=16384` (NDK r25-r27, 15 GB, 90-150 min), checks `readelf -lW` for 0x4000, installs it into `~/.cache/cobanana/nodejs-mobile/bin/arm64-v8a` and prints what follows (`scripts/build-android-native.sh`, export, `zipalign -c -P 16`, one run on a device). Written, not run.

## iOS
Nothing has been done: it needs a Mac (Xcode, the Godot iOS export template, a node runtime for the engine: nodejs-mobile ships an iOS framework, `core/` would need the bridge). Enable file sharing in the export preset (kit README, "On phones and tablets", item 4).
