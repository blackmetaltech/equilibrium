# Touch: what GIGAWATT taught and what EQUILIBRIUM got wrong

For the next game on a phone (circuits, grid). Each rule names the fault it removes; every fault here was found in EQUILIBRIUM's first APK and is reproduced by
`scripts/touch-test.sh` when the fix is taken out. The engine is Godot 4.7.

## How the engine delivers a finger
Checked on 4.7.2 by sending `InputEventScreenTouch` / `InputEventScreenDrag` through `Input.parse_input_event`:

1. **Finger 0 arrives twice.** The engine first sends a left mouse button copy (`device == InputEvent.DEVICE_ID_EMULATION`), then the touch event. A control gets BOTH in `_gui_input`.
2. **Only finger 0 has a mouse copy.** Any later finger sends touch events only. On a phone held in two hands the first finger down is often the thumb that holds it.
3. **The press picks the control; a drag does not stay with the view.** A finger that went down on a control keeps sending it drags and its lift (even outside it). A finger that went down on no control (the 3D view, `_unhandled_input`) has each later drag handed to whatever control it is over at that moment.
4. **Fingers are reported one at a time.** Two fingers moving together arrive as drag(0), drag(1), drag(0), ...: between the two events of a frame the pair is in a position no hand made.
5. **Coordinates are logical pixels.** With a content scale of 2 (a phone layout drawing 1080 px as 540), 1 logical px is 2 physical px. 48 dp on a 420 dpi phone is 63 logical px.
6. **A Button drops its press when its key loses the keyboard focus** (BaseButton, `NOTIFICATION_FOCUS_EXIT`), as it does when a list starts to scroll. A press puts the focus on the key; anything that asks for the focus between finger down and finger up (a shell that parks the focus on its own keys, a panel that grabs it every frame) leaves the key dead: down, up, nothing. Reproduced headless: press, `other.grab_focus()`, lift.

## Rules
| Rule | GIGAWATT | EQUILIBRIUM before | The fault a player sees |
|---|---|---|---|
| Read a finger as a finger, or as its mouse copy, never both. Where a handler reads `InputEventScreenTouch`, it returns on `EqGesture.emulated(e)`. | `touch_scroll.gd` returns on `DEVICE_ID_EMULATION`; the hall takes taps from the mouse copy and gestures from touch. | Key switch, speed dial, camera buttons, annunciator, recorder and instrument papers acted on both. The hall panned on the mouse copy and orbited on the touch. | One tap turns the key twice, zooms twice, acknowledges one alarm and then all of them. One drag pans and orbits at once. |
| A control that is dragged reads touch events itself and remembers which finger holds it. | Sliders only (engine controls). | The knob and the cooler dial read the mouse only. | A knob is dead under any finger but the first one down (fact 2). |
| A control that is dragged is marked `own_drag` for the list scroller. | `set_meta("own_drag", true)`; the scroller leaves those, sliders and text fields alone. | The scroller was ported, the mark was never set on a knob. | A knob inside a scrolling panel scrolls away with the finger, so the finger never moves relative to it: "knobs don't turn". |
| A view keeps the fingers that went down on it. Take the press in `_unhandled_input`; take that finger's drags and lift in `_input`, before the GUI, and mark them handled (`EqGesture.take`). While it holds one finger, the next finger joins. | The hall returns early over a drawer; the HUD is small. | Everything in `_unhandled_input`. | A pan stops dead where the finger crosses the console. A pinch whose second finger lands on the HUD is a one-finger pan (fact 3). |
| Two fingers mean one thing until one lifts. Decide when both have moved (fact 4): spread or travel wins a zoom-and-pan, turning about each other wins a twist. | Pinch and orbit run together (a free orbit camera forgives it). | Zoom from the first event; a quarter turn as soon as the pair had turned 38 degrees, whatever else it did. | A pinch snaps the view round 90 degrees. Two fingers moving down read as a turn. |
| Zoom about the fingers, and carry the ground with them. Touch is direct: no easing between the finger and the picture. | `_zoom_at(ratio, centre)`. | Zoom about the screen centre, eased over about 0.1 s; pan eased the same. | The plant slides out from under a pinch; a drag feels like pulling on rubber. |
| After two fingers, the one that stays down is a new press that cannot tap and must pass the slop again. | Flags the lift as moved. | Same idea, but it panned at once. | Lifting two fingers a frame apart nudges the view. |
| Never round an accumulating value on each event. Keep the unrounded value, show the rounded one. | n/a | The lab's wheels did `snappedf(v + dx * k, step)` per event; the volume wheel needs 25 px for a step. | A slow finger (1 to 5 px an event) never turns the wheel at all. |
| A dragged control does not jump to the finger on the press. A tap may set it; a drag turns it from where it is. | n/a | The cooler dial set its value from the press position. | A resting thumb moves the setpoint 200 K. |
| Sizes in dp. Slop 8 dp for a view, 6 dp for a knob; one knob step per 8 dp; targets 48 dp (`EqGesture.dp`, or the layout's own tap size). | 14 logical px slop, 52 px buttons. | Knob: 6 logical px a step (0.7 mm of glass), - / + targets 23 px wide. | The value changes as the finger lifts; the - and + cannot be hit. |
| A tap on a key presses it, whatever became of the engine's press. A modal card reads its own fingers in `_input`; every other key has `EqTap` behind it. | n/a | The onboarding card's keys were plain Buttons holding the focus, on a card the shell does not know as its dialog. | First phone run of the cards: the introduction is up, Next and Skip do nothing, the game cannot be started (fact 6; the cause on the phone itself is not proven, see `EqTap`). |
| Every held finger has a way out: a cancelled touch, the app going to the background, a dialog opening, the control being hidden. A press of a finger that is already down starts it again. | `is_busy()` times out after 2.5 s. | The camera cleared its table only when blocked. | A finger that the engine never lifted leaves the view in a pinch for good. |

## The pieces (EQUILIBRIUM, all free of core)
- `godot/ui/eq_gesture.gd` `EqGesture`: the one- and two-finger state machine for a view (signals `pressed`, `tapped`, `dragged`, `pinched(factor, centre, pan)`, `twisted`, `finished`; `take()` for `_input`; `grab` for a handle in the world; `dp()`; `emulated()`). No game or core names in it: copy it as it is.
- A view: `world/camera.gd` (orthographic plot: drag pans, pinch zooms about the fingers, twist turns a quarter) and `look2/lab_world.gd` (orbit camera: drag orbits, pinch zooms and pans; `_grab_at` / `_grab_move` / `_grab_end` / `_tap_control` for wheels and switches, shared by the mouse and the finger; `look2/flask_lab.gd` fills them in).
- A dragged control: `ui/knob.gd` (`_finger`, `_finger_move`: straight drag, up or right is more, long press for fine steps, tap left or right half for one step) and `look2/holo_dial.gd` (turned by the angle the finger travels about the centre).
- `ui/eq_tap.gd` `EqTap` (attached in `main.gd`): watches fingers before the GUI; a finger that goes down and lifts on the same plain key, within the slop, while the key's own `pressed` did not fire, presses it once. A tap the engine handled is left alone. Not for drags, dropdowns, gliding lists, keys that read their own input.
- `ui/eq_onboard_card.gd`: the card's keys are pressed from the card's `_input` (finger, any finger; mouse; Enter / pad A), never by the Button's `pressed`.
- `ui/eq_touch_scroll.gd` is GIGAWATT's `game/touch_scroll.gd`: lists scroll from anywhere, a drag that starts on a button never presses it, flicks glide.

## Tests
`scripts/touch-test.sh` copies the game's `ui`, `world`, `look2` and `audio` folders next to stubs of the core classes (`godot/tests/touch/stubs`) and runs
`godot/tests/touch/touch_test.gd` headless: real touch events through `Input.parse_input_event`, at 2400x1080 and 1080x2400 with a content scale of 2.
It does not start the game (no core, no engine, no HUD layout): it proves the input code, not that a given panel leaves the knob reachable. That needs a device.
`godot/tests/phone_flow.gd` (needs core) has the in-game steps.
