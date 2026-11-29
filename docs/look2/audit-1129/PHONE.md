# Phone pass (2026-11-30, branch v0.14)

Test phone: Pixel 9a, 1080x2424 px, 420 dpi (2.625 px per dp), 60 / 120 Hz panel, Mali-G715. A debug APK of the v0.14 tree was built (debug keystore only, version unchanged at 0.13.0 in the preset) and installed over the existing package with `install -r` (same signature, data kept, nothing cleared or removed). Only this app was touched on the phone.

Bao Tran, QA. Verdict: the game starts and plays the build loop on the phone, but the first touch pass found a real touch-versus-scroll bug, a console that ran off the screen, no way to reach the hall without a key, and text under 14 sp; those are fixed and guarded. Chapters 8-10 and the Career were not played on the phone (locked on its save); they were checked in the phone layout on a virtual display and in headless flows. Open: frame rate below 60 on the title, the briefing and the hall; the 16 KB page-size warning; the board worksheets' phone arrangement (spec below).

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

## Open (see BUGS.md)
- 16 KB page size: the APK's native libraries (`libgodot_android.so`, `libc++_shared.so`, `libcbnode.so`, `libnode.so`) are not 16 KB aligned; Android shows "Android App Compatibility" at every launch of the debug build (11-16kb-warning.jpg). Play requires 16 KB for new targets. Needs a Godot template and a nodejs-mobile build with `-Wl,-z,max-page-size=16384`; not a layout fix (bug 99, open).
- Frame rate: 40-43 on the title and the briefing, about 41 in the hall (bug 100).
- Chapters 8-10 and the Career on the phone (bug 98); text read while playing at 16 sp (bug 102); result card, year review and codex not checked (bug 103); core `tap()` in dp (bug 104, core request).
- Not checked at all: pad on the phone, resume after a call or an app switch, portrait (the game does not rotate), the 120 Hz mode, a second phone size, battery or heat, sound.

Bao Tran, QA Engineer, blackmetal.tech
