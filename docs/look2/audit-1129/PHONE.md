# Phone pass (2026-11-30, branch v0.14)

Test phone: Pixel 9a, 1080x2424 px, 420 dpi (2.625 px per dp), 60 / 120 Hz panel, Mali-G715. A debug APK of the v0.14 tree was built (debug keystore only, version unchanged at 0.13.0 in the preset) and installed over the existing package with `install -r` (same signature, data kept, nothing cleared or removed). Only this app was touched on the phone.

Bao Tran, QA. Verdict: the game starts and plays the build loop on the phone, but the first touch pass found a real touch-versus-scroll bug, a console that ran off the screen, no way to reach the hall without a key, and text under 14 sp; those are fixed and guarded. Chapters 8-10 and the Career were not played on the phone (locked on its save); they were checked in the phone layout on a virtual display and in headless flows. Open: frame rate below 60 on the title, the briefing and the hall; the 16 KB page-size warning; the board worksheets' phone arrangement (spec below).

## Pass 2 (2026-11-30): the jobs pass 1 could not play, the board drawer, 60 fps, 16 KB

Bao Tran, QA. Verdict: the phone now plays a chapter 1 job end to end by touch, the board sheets of chapters 8-10 and the Career are a drawer you can fold or take tall, and the frame rate holds 60 where it held 31-41; nine new bugs (two of them high: a keypad taller than the screen, plates running off the right edge) were found; seven are fixed in code and five of those have a flow step that fails on the old code; the status block of the board sheets is still too tall for the open detent, the Career page jumps on a rebuild, and `libnode.so` is still not 16 KB aligned.

### How the owner's save was kept out of it (debug builds only)
`godot/ui/eq_debug_session.gd`. A debug APK reads a one-shot launch file from the app's own cache dir (the launcher activity does not pass intent extras on, so the intent route does not work; the file is written with `run-as`, which only a debuggable build allows, and the game deletes it when it reads it):
```
adb shell "run-as <package> sh -c 'printf \"--cb-level=L35\n--cb-unlock-all\n\" > cache/cb_session.args'"     # then start the app
```
Arguments: `--cb-session`, `--cb-level=<id>` (`C` is the Career, `LIB_...` a library stage), `--cb-unlock-all`, `--env=CB_NAME=value` (any desktop switch; the phone-tier knobs use it). A session sets `CB_NOAUTOSAVE`, `CB_AUTOSTART`, `CB_LEVEL`, `CB_UNLOCK_ALL`; turns settings writing off; points the campaign stars, Cute mode, Career resume and incident marker at `cache/cb_session/` (wiped at each session start); and refuses the Career's "go to the plant" key (it writes the engine's slot). The owner's settings are still read. A release build ignores all of it (`OS.is_debug_build()`). Test: `session_flow` (19 checks).
Proof: SHA-256 of every file under the app's `files/` (the engine slot `saves/*`, `eq_campaign.cfg`, `engine/bridge.mjs`) before the first install and after the whole pass: identical. The only file that changed is `profileInstalled` (Android's own ART profile, rewritten by every `install -r`). Only `tech.blackmetal.equilibrium` was touched: `install -r` (same signature), `force-stop`, `run-as` reads and the launch file, HOME and a relaunch. No setting of the phone was changed.

### Played on the device (phone/)
| What | Result |
|---|---|
| Chapter 1, L02 "Air Is Mostly Nitrogen", end to end (s02-s35) | briefing, parts tray, five parts placed by tile pick + tap on the ghost, five pipes by touch (select unit, tap its port, tap the inlet: 3 taps a pipe; a drag from a port pans the table, it does not pipe), keypad, commission, two failed runs (600 and 800 kmol/h of air: the card says why, 476 kmol/h at the least), a pass at 1000: result card with two flasks. The Predict-first dialog works; Retry keeps the plant |
| Chapter 8, L35 start-up SOP (c01-c04) | sheet open, tall, folded; a tap on a rack card adds it to the sequence; a swipe that starts on a card scrolls |
| Chapter 9, L36 / L38 (d-L36-open, d-L38-open) | sheets open; the planning board's Gantt reads |
| Career (d-C-open, e02, e05) | sheet at 764+ px, decision card, Choose B, four months by "+3 months", warnings with Inspect keys, a year review reached |
| Pause (g01), Settings (g02), HOME and back (g05) | fit; the game resumed on the same table, no crash, no ANR, no script error in logcat |
| Not played / not seen | the codex on the device (flow only), the pad, a rotation (the phone's auto-rotate would have to be changed: not allowed; a physical 180-degree turn was not done), portrait, a second phone size, a result card after the pass-2 layout (flow only), battery and heat |
The game still runs as `tech.blackmetal.equilibrium` 0.13.0 debug (the preset's version is untouched).

### Layout changes (phone, landscape only; desktop and handheld unchanged)
- **Board sheet drawer** (`level_view_bay.gd`): chapters 8-10 and the Career. Two 63 px keys on the sheet's left edge: fold (only the keys stay, the plant has the whole window, `board_cover` goes to 0) and tall (the sheet runs from under the gear to the bottom edge, over the console). Open, it stands between the gear and the console. Width 600 px, or what the page asks for (the Career about 764, the planning board 700+) when the window has it. The state is kept for the session. SOP cards: the missing-steps text shows two items and "... and N more"; the sequence card puts its move keys on a row of its own.
- **Number keypad** (`knob.gd`): two columns when the room is under 640 px.
- **Result card** (`printout.gd`): hangs from under the gear, fitted to the safe area.
- **Plates and stream tags** (`faceplate.gd`, `stream_tag.gd`): laid out in the safe area, not the viewport.
- **Text floor** 21 logical px = 16 sp (`EqTheme.FLOOR`): intercom, annunciator, key captions, tags and everything else. Knob columns widen to their widest value. Desktop and handheld stay 16.
- **Title** (`title_screen.gd`): a dark scrim plate under the strips (bug 101). It overruns the screen by a few px at the 21 px floor (bug 117).
- **Primary keys** keep their own colours on glass sheets (bug 110).
- Year review: the money table's name column wraps (bug 116).

### Touch versus scroll, per surface (flow `phone_flow`: 433 checks, was 271)
| Surface | Flow | Device |
|---|---|---|
| Board worksheets L35, L38, Career (step `surfaces2`) | drag from a button scrolls, no press; a tap presses; a rebuild keeps the position (L35, L38: yes; Career: no, bug 109, printed as KNOWN OPEN) | swipe on a rack card scrolled (c04) |
| Result card | same (a stub card, scroller if it has room) | not seen after the change |
| Codex | same (the longest scroller of the screen) | not seen |
| Parts tray | five tiles, nothing to scroll: reported, not exercised | |
| Camera under a panel | a probe node counts finger drags that reach the camera: 0 on every surface | |
New steps and what failed before the fix: `sheets` (no keys on the old code), `keypad` (keys outside the safe area), `result` (card over the gear), `faceplate` (plate outside the safe area; knob columns overlapping), `text` (floor 19; no scrim). `memo` guards the inline memo only; it does not fail on the old code (the review dialog is not reproduced headless): the year-review fix is a device fix without a failing test.

### Frame rate (Pixel 9a, Mali-G715, 60 Hz mode; `FpsLog` now also prints `gpu_ms`, `cpu_ms`, the worst frame of two seconds, objects and video memory)
Cause: GPU bound (title: GPU 18.5 ms, CPU 5 ms). Switches `CB_P_*` in a debug session isolated it: all spot and omni lights off 8.7 ms (from 17.8), render scale 0.6 13.0, glow off 14.5, the glass wall panes off no gain, MSAA/FXAA and particles not the cost. On the Career (GPU 26.7 ms): 4 lights 22.6, scale 0.65 17.0, glow off 22.1, all three 14.8.
Fix (`look2/phone_tier.gd`, runs only on Android/iOS): the 8 strongest lights stay (energy x reach, nearer counts more; re-ranked twice a second because the plant rebuilds its lights), and a governor steps level 0 (scale 0.8, glow on, 8 lights) to level 1 (0.65, glow off, 4 lights) when the measured GPU time averages over 12.5 ms, and to level 2 (level 1 at a locked 30) if that is not enough. Level 2 was never needed. The desktop tiers never reach the file.
| Screen | before (fps / GPU ms) | after (fps / GPU ms) |
|---|---|---|
| Title | 40-43 / 18.5 | 60 / 8-10 (level 1) |
| Holo-table (L02, Styrene) | 58-60 / 7.5-9 | 60 / 5.6 |
| Hall, ghost plant (L02, Styrene; 437 draw calls) | 60 / 12.8-14.4 | 60 / 7.6-9.2 |
| L35 board hall (2140 draw calls, 341k primitives) | 40-41 / 17-19 | 59-60 / 9.3-10.5 |
| Career (2000 draw calls, 399k primitives) | 31-33 / 27-30 | 59-60 / 11.1 |
| Briefing, resumed game, any static screen | 30 | 30 (see below) |
The pass-1 hall figure (41 fps, 2000 draw calls) was a built plant in the hall: the ghost-plant halls above are lighter, and a fully built, running plant in the hall was NOT re-measured after the tier (the replay script lost its place; the board halls above are the comparable heavy scenes). The 30 on static screens is Android's, not the game's: after about five seconds without touch the panel drops to 30 Hz (GPU 10 ms at that moment); swipes bring 60 back at once (bug 118). Locked 30 / 60: 60 holds on every scene measured. Look: lights beyond the strongest eight are off and the scale is 0.65-0.8 on a phone; the screenshots (t02, c01-c03) read as before to the eye, nobody compared them against the old tier pixel by pixel.

### 16 KB page alignment: what is needed (bug 119)
Found out exactly, tried the cheap part:
- `libcbnode.so` (ours): relinked with `-Wl,-z,max-page-size=16384` in `scripts/build-android-native.sh`: LOAD align 0x4000. Done.
- `libgodot_android.so`, `libc++_shared.so`: ELF LOAD align is already 0x4000, and `zipalign -c -P 16` passes for all four libraries in the APK (stored, 16 KB aligned: AGP 8.6.1). The compatibility box still lists both with "Unknown error"; I could not explain that from here (the box text is Android's; a release build was not tried).
- `libnode.so` (nodejs-mobile v18.20.4 prebuilt, 62 MB): LOAD align 0x1000 and the segment offsets are not congruent to their addresses modulo 16 KB, so `patchelf --page-size` does nothing. It has to be linked again. Upstream fixed it in November 2025 (nodejs-mobile PR 154: `LDFLAGS=-Wl,-z,max-page-size=16384` for `tools/android_build.sh`) but has published no release since v18.20.4 (issues 155 and 161 ask for one), and its CI artifacts have expired.
Steps (not started; about 90-150 minutes of a 12-core machine, 15 GB of disk): clone `nodejs-mobile/nodejs-mobile` at v18.20.4 (or main) with submodules; install NDK r25-r27 and the Android SDK platform; `export LDFLAGS='-Wl,-z,max-page-size=16384'`; `./tools/android_build.sh $ANDROID_NDK_HOME 30 arm64` (add `x86_64` for emulators); take `out_android/arm64/libnode.so` and `include/node`; drop them into `~/.cache/cobanana/nodejs-mobile/bin/arm64-v8a` and `.../include`; run `scripts/build-android-native.sh`; check `readelf -lW libnode.so | grep LOAD` shows 0x4000; export, `zipalign -c -P 16`. Then one run on the phone to see the box go (or its remaining lines).
A cheaper route to try before that: rewrite the ELF in place (pad the file so every LOAD offset is congruent to its address modulo 0x4000, then fix `e_shoff`, `sh_offset`s and the program headers): a short script, but it touches a 62 MB library and needs a device run to trust.

### Tests (run at the end of pass 2, load 5-9)
- `make flows` (JOBS=2): 65 of 66 flows passed; `fix29_flow` failed once under load ("a stopped engine answers with nothing and no error") and passed alone (57 checks, 10 s) and in the earlier gate runs: a timing flake in the engine start, not touched by this pass. `phone_flow` 433 checks (floor raised to 433 in `flow-min.txt`), `session_flow` 19, `layout_flow`, `console_flow`, `campaign_flow`, `look2_ui_flow` and the rest pass.
- `make test`: `tsc --noEmit` clean, vitest (2 workers) 163 files, 2584 passed, 2 skipped.
- Known noise in `phone_flow`: four `Lambda capture ... was freed` ERROR lines (the forced Career rebuild of bug 109); the runner counts them as "other ERROR lines", not as a failure.

### Open after pass 2
- Board sheets: the status block above the cards (about 310 px on L35) fills the open detent; compact headers per board (bug 98, open part).
- Career page jumps on a rebuild (bug 109); year-review fix has no failing test (bug 116); title strips overrun a few px (bug 117); 30 Hz idle (bug 118); `libnode.so` 16 KB (bug 119).
- Not checked: codex on the device, pad, rotation, portrait, a second phone size, the 120 Hz mode, battery and heat, sound, a built running plant in the hall after the tier, the result card and primary-key colours on the device after the change.
- Core requests still pending (bug 104; EqTouchScroll into core).

## How the engine runs on Android
The TypeScript engine is bundled, not a sidecar process: `core/android/build-native.sh` compiles `libcbnode.so` against nodejs-mobile, the Gradle template (`godot/android/build`, ignored by git) carries the Java `NodeRunner`, and `godot/sidecar/bridge.mjs` is exported inside the APK (`include_filter="sidecar/*"`). It worked: the Chemical library (an engine query), a library stage, a Methanol Loop job and the commission key all ran on the phone.
Build: `scripts/build-android-native.sh`, then `godot --headless --path godot --export-debug Android ../build/android/EQUILIBRIUM-debug.apk` (throwaway `XDG_DATA_HOME` with the export templates and the debug keystore linked in), then `adb install -r`. The game is landscape only (`window/handheld/orientation=4`, sensor landscape); there is no portrait layout.

## What was tested on the phone (touch, `adb shell input`, `screencap`)
Shots are in `docs/look2/audit-1129/phone/` (JPEG, about 1400 px wide).

| Screen | Result |
|---|---|
| Boot: splash, title (01, 16) | starts in about 12 s. Renderer: Vulkan 1.4, Forward Mobile (the `mobile` method, as set in project.godot). Title strips are 48 dp or more. After the fix the footer sits under the logo (it was over the last strip) |
| Chemical library: list, card, Make it (02, 03, 13, 17) | works. Rows were 28 dp (fixed: 51 dp). A swipe that started on a row selected it (fixed, bug 90) |
| Library stage (Ethyl acetate, then Methanol Loop) briefing, build, commission key (04, 05, 18, 19, 22, 25) | briefing, holo-table, parts tray, checklist, Hall/Table flip and key switch all run by touch. Console overflow and the build checklist overflow fixed (bugs 92, 96). Placing a part and piping by touch were not repeated on the phone this round (phone_flow covers the tray, tile pick and the ghost) |
| Hall view (20, 21) | one-finger orbit works. Two-finger pinch could not be driven with `adb shell input` (no multi-touch): covered by flow `hall_cam` only |
| Works map (09, 10) | swipe from a lamp node scrolls the map without starting the job |
| Settings, pause (07, 08, 14) | the Layout dropdown opened under a swipe and ate it (fixed, bug 91). Pause plate fits |
| Chapter 1 job, chapter 8 board job, Career, result card, year review, codex | NOT played on the phone (the phone save has 0 stars; chapters 5-10 and the Career are locked and I did not touch its save). The board jobs and the Career were run in the phone layout on a virtual display (23, 24) and in headless flows (`phone_flow` step `boards`) |

### Frame rate
Read with the debug-only `FpsLog` (prints `Engine.get_frames_per_second()` every 2 s; `adb logcat`; debug APK on Android only).

| Screen | fps | draw calls | note |
|---|---|---|---|
| Title (the lab behind the menu) | 40-43 | 1035 | 263k primitives; below 60 |
| Chemical library | 50-60 | 634 | |
| Briefing sheet | 40-45 | 521 | below 60 (the lab shows behind the sheet) |
| Holo-table | 58-60 | 500-760 | |
| Hall (not commissioned) | 41-42 | 2000 | 383k primitives, frame time spikes to 50-70 ms. Open (bug 100) |
`dumpsys gfxinfo` and `SurfaceFlinger --latency` do not see the Vulkan surface, hence the in-game counter. No crash, no ANR, no script error in logcat over all runs; PSS about 1.5 GB.

## Touch versus scroll (owner flag, first-class)
Root cause, found on the phone: core's `CbTouchScroll` is the first 65-line version (GIGAWATT a5b4ab7). (1) A drag that starts on a button lets the button press (Godot keeps "press started inside" until mouse motion clears it, and the content follows the finger, so the lift lands on the same row). (2) An `OptionButton` opens on touch-down (its action mode is press): its pop-up then takes every later event, so the drag never scrolls and the dropdown stays open. (3) No kinetic scrolling. (4) The drag is not consumed for the camera.
Fix, in the game (core is a shared submodule): `godot/ui/eq_touch_scroll.gd` (`EqTouchScroll extends CbTouchScroll`), ported from GIGAWATT (a5b4ab7, c34090c, 161273a, afebe1c, 0b81a2d, da13936) plus the dropdown fix (action mode set to release on touch screens). `main.gd _eq_touch()` swaps it in for core's node and keeps its place in the tree (input goes to the last node first; the notebook's swipe-down handler must see the finger before it). A request to take it into core is in the factory's `board/core-requests.md` (4f7396d).
Per surface, with the flow `phone_flow` step `scroll` (emulated touch: down on a button, drag past 14 px, lift: scroll offset changed, no press, no dropdown, the camera under the panel saw no drag; tap: press; flick: keeps gliding):

| Surface | Flow | Phone |
|---|---|---|
| Library list and card (Make it) | yes, list holds its position when a row is selected | swipe on a row scrolls, selection unchanged (13) |
| Briefing notebook | yes | seen |
| Settings (dropdown and buttons) | yes | swipe from the Layout dropdown scrolls, no pop-up (14) |
| Works map | existing check (swipe from a lamp) | yes |
| Parts tray | nothing to scroll with five tiles (reported as not exercised) | |
| Board worksheets and the Career board | `boards`: a finger drag scrolls the main page | virtual display only |
| Result card, year review, codex | not covered by a flow yet | not checked |
Before the fix the new flow failed (no glide; later surfaces aborted on freed rows); after it, 271 checks pass. Not done: nested scrollers on the Career (cards with an own 63 px scroller, room 0, harmless) were left; "one scroller per touch screen" is the design but is not enforced for the board sheets.

## Measures and rules (what the phone layout is)
Scale: the phone layout draws 540 logical px across the short side (`CbLayout.TARGET_SHORT`), so on the test phone 1 logical px = 2 physical px = 0.762 dp, and 48 dp = 63 logical px (the code's `PHONE_TAP` 62.4 is right; core's `CbLayout.tap()` returns 52, which is 40 dp: request filed). The rule keyed to density is: logical px per dp = (dpi / 160) / total_scale, with total_scale = short side / 540. Nothing uses density yet; the 540 target is fixed and `detect()` uses dpi only to tell phone from handheld.
Text: the old floor was 16 logical px = 12.2 dp. The phone floor is now 19 logical px = 14.5 dp (`EqTheme.FLOOR`, desktop and handheld stay 16). Text read while playing (intercom, annunciator, key captions, tags) should be 16 sp = 21 logical px: not done (see "remains").
Targets: every button, key, row and tile at least 63 logical px in both directions (flow `size_ok`).
Safe area: root is inset by the camera hole (left 76 logical px on this phone, landscape) plus a rounded-corner margin (14 / 6 / 14 / 8). Flows that look at layout now run with `CB_INSET=76,6,14,8` (the test phone) and compare against the inset rectangle.
Camera: one finger pans (table) or orbits (hall); a two-finger twist over 38 degrees turns the table by a quarter; a pinch only zooms (hall: the angle stays, flow `hall_cam`). Keys: + / - / turn left / turn right / frame in a 3x2 pad bottom right above the console.

## Layout spec per screen (phone, landscape, 1212x540 logical, 76 px notch on the left)
- Title: logo left, strips right (48 dp+), footer bottom left. Contrast of strips over the bright lab is thin ("Sandbox", "Settings" over the chalkboard): add a darker scrim behind the strip column (open, bug 101).
- Library: full-window glass wall; list 250 px wide, rows 63 px; card scrolls; Make it 63 px high. The card is long: put the route chain in a horizontally scrolled strip (as the map does) so Make it and the first tiles show together (open).
- Briefing: a centred paper sheet, Start work pinned at the bottom (inside the safe area). Fine.
- Build screen: top left Notebook chip (inside the notch), plate (state only, passive) beside it, gear top right, Hall/Table key under the gear, camera pad bottom right, Parts key bottom left, console strip 130 px along the bottom (intercom, alarms, recorder, key switch with its speed dial). The build checklist is a left column under the chip, at most 46 % of the width, and never over the Parts key.
- Hall: same chrome; the plate says "Your plant in the hall / Drag: orbit, pinch: zoom".
- Board jobs (chapters 8-10) and the Career: the sheet is a right-hand panel 644-784 px wide and only about 285 px high between the chip and the console. Phone arrangement (NOT built): a bottom sheet that takes the full height above the console when opened, with the hall dimmed behind; a handle to fold it; cards in one column; the pinned strip (Career) capped at 45 %. Today the sheet scrolls (flow `boards`), and the Career main page keeps at least 120 px (fixed), but a 285 px window for a card worksheet is poor play (bug 98).
- Result card and year review: not looked at on the phone.

## Fixed in this pass (each with a flow that fails on the old code)
Bugs 90-97, 105 and 106 (see `BUGS.md`): touch scroll, dropdown, console safe area, Hall key and touch plate, library sizes, title footer, build checklist, hall camera pinch, phone text floor with the key-switch captions, Career pinned strip. Flows: `phone_flow` steps `title`, `scroll`, `console`, `hall_switch`, `hall_cam`, `brief_lib`, `boards` (271 checks). `make test` 2584 passed; `layout_flow` 83580 (floor 71800), `library_flow`, `console_flow`, `campaign_flow`, `home_map_flow`, `look2_ui_flow`, `speed_label_flow`, `levelview_flow`, `instruments_flow`, `paper_flow` pass. The whole `make flows` suite was not run (the machine was at load 20-30 for most of the pass).

## Open after pass 1 (superseded by "Open after pass 2" above)
- 16 KB page size: the APK's native libraries (`libgodot_android.so`, `libc++_shared.so`, `libcbnode.so`, `libnode.so`) are not 16 KB aligned; Android shows "Android App Compatibility" at every launch of the debug build (11-16kb-warning.jpg). Play requires 16 KB for new targets. Needs a Godot template and a nodejs-mobile build with `-Wl,-z,max-page-size=16384`; not a layout fix (bug 99, open).
- Frame rate: 40-43 on the title and the briefing, about 41 in the hall (bug 100).
- Chapters 8-10 and the Career on the phone (bug 98); text read while playing at 16 sp (bug 102); result card, year review and codex not checked (bug 103); core `tap()` in dp (bug 104, core request).
- Not checked at all: pad on the phone, resume after a call or an app switch, portrait (the game does not rotate), the 120 Hz mode, a second phone size, battery or heat, sound.

Bao Tran, QA Engineer, blackmetal.tech
