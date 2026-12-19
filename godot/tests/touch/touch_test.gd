extends SceneTree
## Touch tests that need no core (scripts/touch-test.sh; docs/TOUCH-LESSONS.md). Part 1 drives EqGesture directly. Part 2 sends real InputEventScreenTouch and
## InputEventScreenDrag events through Input.parse_input_event, so the engine makes its emulated mouse and the GUI routes each event as on a phone, at a phone
## window in landscape (2400x1080, 0.5 logical px per physical px, as core's phone layout) and upright (1080x2400).
var checks := 0
var fails := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: fails += 1; print("FAIL: ", what)
func frames(n: int) -> void:
	for i in n: await process_frame

# ---- injection: positions are logical px (what a Control sees); the engine gets window px ------------------------------------------------------------
var scale := 1.0
func finger(idx: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new(); t.index = idx; t.position = p * scale; t.pressed = down
	Input.parse_input_event(t); Input.flush_buffered_events()
func slide(idx: int, a: Vector2, b: Vector2, steps := 8) -> void:
	var prev := a
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var d := InputEventScreenDrag.new(); d.index = idx; d.position = p * scale; d.relative = (p - prev) * scale
		Input.parse_input_event(d); Input.flush_buffered_events(); prev = p
func mouse_btn(p: Vector2, down: bool) -> void:
	var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = p * scale; b.global_position = b.position; b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(b); Input.flush_buffered_events()
func mouse_move(a: Vector2, b: Vector2, steps := 8) -> void:
	var prev := a
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var m := InputEventMouseMotion.new(); m.position = p * scale; m.global_position = m.position; m.relative = (p - prev) * scale; m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m); Input.flush_buffered_events(); prev = p

func window(px: Vector2i, factor: float) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS; root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(1920, 1080) if px.x > px.y else Vector2i(1080, 1920)
	root.content_scale_factor = factor
	for i in 4:   # (the headless display resets the first size it is given)
		await frames(2)
		if root.size == px: break
		root.size = px
	await frames(2)
	scale = float(root.size.y) / root.get_visible_rect().size.y
	EqGesture.dp_override = 2.625 / scale   # a Pixel 9a's density (420 dpi), whatever the test machine's screen says

class World extends Node3D:
	var blocked := false
	func input_ok() -> bool: return not blocked

func _initialize() -> void:
	EqGesture.dp_override = 1.0
	_gesture_unit()
	for mode in [["landscape", Vector2i(2400, 1080)], ["portrait", Vector2i(1080, 2400)]]:
		await window(mode[1], 2.0)
		var vr := root.get_visible_rect().size
		print("TOUCH-TEST %s: window %s, logical %s, scale %.2f, 48 dp = %.1f px" % [mode[0], str(root.size), str(vr), scale, EqGesture.dp(48.0)])
		check(absf(EqGesture.dp(48.0) - 63.0) < 0.5, "48 dp is 63 logical px on the phone")
		await _camera(mode[0]); await _knob(mode[0]); await _buttons(mode[0]); await _scroll(mode[0]); await _dial(mode[0]); await _hall(mode[0])
	await _shots()
	print("TOUCH-TEST checks=%d" % checks)
	print("TOUCH-TEST OK" if fails == 0 else "TOUCH-TEST FAILED %d" % fails)
	quit(0 if fails == 0 else 1)

# ---- 1. the state machine, fed by hand ------------------------------------------------------------------------------------------------------------
func _gesture_unit() -> void:
	var log: Array = []
	var mk := func(twist: float) -> EqGesture:
		var g := EqGesture.new(); g.twist_deg = twist
		g.tapped.connect(func(p): log.append(["tap", p])); g.dragged.connect(func(r, p): log.append(["drag", r, p]))
		g.pinched.connect(func(f, c, pan): log.append(["pinch", f, c, pan])); g.twisted.connect(func(d): log.append(["twist", d])); g.finished.connect(func(): log.append(["end"]))
		return g
	var count := func(kind: String) -> int: return log.filter(func(x): return x[0] == kind).size()
	# a tap
	var g: EqGesture = mk.call(0.0)
	g.press(0, Vector2(100, 100)); g.move(0, Vector2(103, 102)); g.release(0, Vector2(103, 102))
	check(count.call("tap") == 1 and count.call("drag") == 0 and count.call("end") == 1, "a touch that stays inside the slop is one tap and no drag (%s)" % str(log))
	# a drag: nothing inside the slop, then everything since the press
	log.clear(); g.press(0, Vector2(100, 100)); g.move(0, Vector2(105, 100))
	check(log.is_empty(), "inside the slop a finger does nothing yet")
	g.move(0, Vector2(120, 100)); g.move(0, Vector2(150, 110)); g.release(0, Vector2(150, 110))
	var total := Vector2.ZERO
	for x in log: if x[0] == "drag": total += x[1]
	check(count.call("drag") == 2 and total.is_equal_approx(Vector2(50, 10)) and count.call("tap") == 0, "a drag hands over all the travel since the press and is no tap (%s)" % str(total))
	# a pinch that also turns a little: zoom only, never a twist; the factors multiply to the spread ratio
	log.clear(); g = mk.call(30.0)
	g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300))
	for i in range(1, 11):
		var half := 100.0 + i * 10.0; var ang := deg_to_rad(4.0 * i)   # spreads 200 -> 400 px while turning 40 degrees
		g.move(0, Vector2(500, 300) - Vector2.from_angle(ang) * half); g.move(1, Vector2(500, 300) + Vector2.from_angle(ang) * half)
	var prod := 1.0
	for x in log: if x[0] == "pinch": prod *= x[1]
	check(g.lock == "zoom" and count.call("twist") == 0 and absf(prod - 2.0) < 0.01, "a pinch that turns 40 degrees while it doubles its spread zooms x2 and never twists (lock %s, x%.3f)" % [g.lock, prod])
	g.release(1, Vector2(700, 300))
	var rest := Vector2(500, 300) - Vector2.from_angle(deg_to_rad(40.0)) * 200.0   # where finger 0 was left
	log.clear(); g.move(0, rest + Vector2(2, 1))
	check(log.is_empty(), "after a pinch the finger left down does not drag until it moves past the slop again")
	g.move(0, rest + Vector2(40, 0)); g.release(0, rest + Vector2(40, 0))
	check(count.call("drag") == 1 and count.call("tap") == 0 and count.call("end") == 1, "... then it drags, and its lift is not a tap (%s)" % str(log))
	# a twist: the fingers turn about their centre, the spread stays
	log.clear(); g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300))
	for i in range(1, 9):
		var ang2 := deg_to_rad(5.0 * i)
		g.move(0, Vector2(500, 300) - Vector2.from_angle(ang2) * 100.0); g.move(1, Vector2(500, 300) + Vector2.from_angle(ang2) * 100.0)
	check(g.lock == "twist" and count.call("twist") == 1 and count.call("pinch") == 0 and log[0][1] == 1, "a 40 degree clockwise twist is one quarter-turn request and no zoom (%s)" % str(log))
	g.cancel()
	# a twist about the thumb (one finger still): still a twist
	log.clear(); g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300))
	for i in range(1, 9): g.move(1, Vector2(400, 300) + Vector2.from_angle(deg_to_rad(-5.0 * i)) * 200.0)
	check(count.call("twist") == 1 and count.call("pinch") == 0 and log[0][1] == -1, "a twist about a resting thumb is a twist the other way (%s)" % str(log))
	g.cancel()
	# two fingers travelling together: a pan (factor 1), no twist
	log.clear(); g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300))
	for i in range(1, 6): g.move(0, Vector2(400 + i * 12, 300 + i * 6)); g.move(1, Vector2(600 + i * 12, 300 + i * 6))
	var pan_sum := Vector2.ZERO; var fprod := 1.0
	for x in log: if x[0] == "pinch": pan_sum += x[3]; fprod *= x[1]
	check(g.lock == "zoom" and pan_sum.is_equal_approx(Vector2(60, 30)) and absf(fprod - 1.0) < 0.001 and count.call("twist") == 0, "two fingers moving together carry the view (%s) and do not zoom (x%.4f)" % [str(pan_sum), fprod])
	g.cancel()
	# side by side and moving straight down, one event per finger as the engine sends them: a pan, not a twist (finger 0's first event alone looks like a turn)
	log.clear(); g = mk.call(30.0); g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300))
	for i in range(1, 9): g.move(0, Vector2(400, 300 + i * 15)); g.move(1, Vector2(600, 300 + i * 15))
	pan_sum = Vector2.ZERO
	for x in log: if x[0] == "pinch": pan_sum += x[3]
	check(g.lock == "zoom" and count.call("twist") == 0 and pan_sum.is_equal_approx(Vector2(0, 120)), "two fingers side by side moving down are a pan, never a twist (lock %s, %s)" % [g.lock, str(pan_sum)])
	g.press(1, Vector2(600, 420))   # (state for the next check: two down)
	# a third finger takes no part, and its lift does not end the gesture
	g.press(2, Vector2(900, 500)); g.release(2, Vector2(900, 500))
	check(g.state == EqGesture.TWO and count.call("end") == 0, "a third finger changes nothing")
	g.cancel(); check(g.state == EqGesture.IDLE and count.call("end") == 1 and count.call("tap") == 0, "cancel ends the gesture without a tap")
	# two fingers resting, with a little jitter: nothing
	log.clear(); g.press(0, Vector2(400, 300)); g.press(1, Vector2(600, 300)); g.move(0, Vector2(402, 301)); g.move(1, Vector2(599, 298))
	check(log.is_empty(), "two resting fingers that tremble neither zoom nor pan")
	g.cancel()
	# a lift that never arrived: the same finger pressed again starts clean
	log.clear(); g.press(0, Vector2(10, 10)); g.press(0, Vector2(500, 500)); g.release(0, Vector2(500, 500))
	check(g.state == EqGesture.IDLE and g.count() == 0, "a finger whose lift was lost starts again on its next press")
	# a handle: the owner grabs in `pressed`; the drag starts at once and the lift is no tap
	log.clear(); g = mk.call(0.0); g.pressed.connect(func(_i, _p): g.grab = true)
	g.press(0, Vector2(100, 100)); g.move(0, Vector2(101, 100)); g.move(0, Vector2(102, 100)); g.release(0, Vector2(102, 100))
	check(count.call("drag") == 2 and count.call("tap") == 0, "a finger on a handle drags from the first pixel (1 px events add up) and never taps (%s)" % str(log))
	for cn in g.pressed.get_connections(): g.pressed.disconnect(cn.callable)   # (the callable holds g)
	# a slow press is not a tap
	log.clear(); g = mk.call(0.0); g.tap_ms = -1
	g.press(0, Vector2(100, 100)); g.release(0, Vector2(100, 100))
	check(count.call("tap") == 0, "a finger that rested too long does not tap")
	# take(): only owned fingers, further fingers join, finger 0's mouse copy is swallowed
	g = mk.call(0.0)
	var t1 := InputEventScreenTouch.new(); t1.index = 1; t1.pressed = true; t1.position = Vector2(50, 50)
	check(not g.take(t1), "a view that holds no finger takes nothing in _input")
	g.press(0, Vector2(100, 100))
	check(g.take(t1) and g.count() == 2, "a view that holds a finger takes the next finger too")
	var mm := InputEventMouseMotion.new(); mm.device = InputEvent.DEVICE_ID_EMULATION
	check(g.take(mm) and EqGesture.emulated(mm), "... and finger 0's mouse copy")
	var real := InputEventMouseMotion.new()
	check(not g.take(real) and not EqGesture.emulated(real), "... but never a real mouse")
	g.cancel()

# ---- 2. the plot camera under a HUD ------------------------------------------------------------------------------------------------------------------
func _camera(tag: String) -> void:
	var vr := root.get_visible_rect().size
	var world := World.new(); root.add_child(world)
	var cam := PlantCamera.new(); cam.world = world; cam.pan_limit = Vector2(500, 500); world.add_child(cam)   # (the plot's edge is not under test)
	var hud := ColorRect.new(); hud.color = Color(0.1, 0.2, 0.3, 0.8); hud.position = Vector2(0, vr.y * 0.6); hud.size = Vector2(vr.x, vr.y * 0.4); root.add_child(hud)   # a console over the lower part (mouse filter: stop)
	var taps: Array = []
	cam.tapped.connect(func(p): taps.append(p))
	await frames(3)
	var free := Vector2(vr.x * 0.5, vr.y * 0.3)        # on the plot
	var on_hud := Vector2(vr.x * 0.5, vr.y * 0.85)     # on the console
	# a tap: once
	finger(0, free, true); finger(0, free, false)
	check(taps.size() == 1 and taps[0].distance_to(free) < 1.0, "%s: a tap on the plot is one tap at the finger (%s)" % [tag, str(taps)])
	# one finger drags the ground, across the console and back: the ground point stays under the finger all the way
	var g0: Vector3 = cam.ground_under(free)
	finger(0, free, true); slide(0, free, on_hud, 12)
	var g1 = cam.ground_under(on_hud)
	check(g1 != null and (g1 as Vector3).distance_to(g0) < 0.05, "%s: the ground stays under a finger that drags over the console (%.3f m off)" % [tag, (g1 as Vector3).distance_to(g0) if g1 != null else -1.0])
	check(cam.pan_target().distance_to(Vector3.ZERO) > 1.0, "%s: ... and the view really moved (%s)" % [tag, str(cam.pan_target())])
	finger(0, on_hud, false)
	check(taps.size() == 1 and cam.gesture.count() == 0, "%s: a drag is not a tap, and the lift over the console still ends it" % tag)
	# a touch that starts on the console is the console's
	var pan0 := cam.pan_target()
	finger(0, on_hud, true); slide(0, on_hud, free, 8); finger(0, free, false)
	check(cam.pan_target().is_equal_approx(pan0) and taps.size() == 1, "%s: a finger that went down on the console never moves the plot" % tag)
	# a pinch whose second finger lands on the console: zoom about the fingers' centre, no turn
	cam.look_at_ground(Vector3.ZERO); cam.snap(); cam.set_size(56.0); await frames(2)
	var a := Vector2(vr.x * 0.5 - 60.0, vr.y * 0.45); var b := Vector2(vr.x * 0.5 + 60.0, vr.y * 0.75)   # b is on the console
	var mid := (a + b) * 0.5
	var gm: Vector3 = cam.ground_under(mid); var s0 := cam._size_to; var yaw0 := cam.yaw_step
	finger(0, a, true); finger(1, b, true)
	check(cam.gesture.count() == 2, "%s: the second finger of a pinch joins although it landed on the console" % tag)
	var a2 := mid + (a - mid) * 1.5; var b2 := mid + (b - mid) * 1.5
	for i in range(1, 11):
		slide(0, a.lerp(a2, (i - 1) / 10.0), a.lerp(a2, i / 10.0), 1); slide(1, b.lerp(b2, (i - 1) / 10.0), b.lerp(b2, i / 10.0), 1)
	var gm2 = cam.ground_under(mid)
	check(absf(cam._size_to - s0 / 1.5) < 0.3, "%s: spreading the fingers x1.5 brings the view x1.5 closer (%.2f -> %.2f)" % [tag, s0, cam._size_to])
	check(is_equal_approx(cam._size, cam._size_to), "%s: a pinch is on screen at once, not eased (%.2f / %.2f)" % [tag, cam._size, cam._size_to])
	check(gm2 != null and (gm2 as Vector3).distance_to(gm) < 0.08, "%s: the ground under the pinch centre stays there (%.3f m off)" % [tag, (gm2 as Vector3).distance_to(gm) if gm2 != null else -1.0])
	check(cam.yaw_step == yaw0, "%s: a pinch does not turn the view" % tag)
	# one finger lifts; the other trembles and lifts: no jump, no tap
	var pan1 := cam.pan_target()
	finger(1, b2, false); slide(0, a2, a2 + Vector2(3, 2), 2); finger(0, a2 + Vector2(3, 2), false)
	check(cam.pan_target().is_equal_approx(pan1) and taps.size() == 1, "%s: fingers that do not lift together neither jump the view nor tap" % tag)
	# a twist: a quarter turn, no zoom
	var s1 := cam._size_to
	var c := Vector2(vr.x * 0.5, vr.y * 0.3); var r := 70.0
	finger(0, c - Vector2(r, 0), true); finger(1, c + Vector2(r, 0), true)
	for i in range(1, 9):
		var a0 := deg_to_rad(5.0 * (i - 1)); var a1 := deg_to_rad(5.0 * i)
		slide(0, c - Vector2.from_angle(a0) * r, c - Vector2.from_angle(a1) * r, 1); slide(1, c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r, 1)
	finger(0, c, false); finger(1, c, false)
	check(posmod(cam.yaw_step - yaw0, 4) == 3 and is_equal_approx(cam._size_to, s1), "%s: a 40 degree twist turns the view one quarter and does not zoom (step %d -> %d)" % [tag, yaw0, cam.yaw_step])
	# a thumb rests on the plot; the next finger lands on a knob on the console: the knob turns, the plot does not take that finger
	var kn := _mk_knob(Vector2(vr.x * 0.5 + 150.0, vr.y * 0.6 + 20.0)); await frames(2)
	var kc := kn.get_global_rect().position + kn._center(); var notch := EqGesture.dp(Knob.TOUCH_NOTCH_DP)
	finger(0, free, true); finger(1, kc, true); slide(1, kc, kc + Vector2(0, -notch * 2.0 - 2.0), 6)
	check(cam.gesture.count() == 1 and is_equal_approx(kn.value, 60.0), "%s: with a thumb resting on the plot a knob still turns under the next finger (%.1f, the plot holds %d)" % [tag, kn.value, cam.gesture.count()])
	finger(1, kc + Vector2(0, -notch * 2.0 - 2.0), false); finger(0, free, false)
	check(taps.size() == 2, "%s: ... and the thumb's lift in place is its tap" % tag)
	kn.queue_free(); await frames(1)
	# a dialog opens under the fingers: the gesture is dropped, and the stale finger does nothing afterwards
	finger(0, free, true); slide(0, free, free + Vector2(40, 0), 2)
	world.blocked = true; var pan2 := cam.pan_target()
	slide(0, free + Vector2(40, 0), free + Vector2(140, 0), 4); finger(0, free + Vector2(140, 0), false)
	check(cam.gesture.count() == 0 and cam.pan_target().is_equal_approx(pan2), "%s: a blocked plot drops the fingers it held" % tag)
	world.blocked = false
	world.queue_free(); hud.queue_free(); await frames(2)

# ---- 3. the knob ---------------------------------------------------------------------------------------------------------------------------------------
func _mk_knob(at: Vector2, parent: Node = null) -> Knob:
	var k := Knob.new(); k.setup("FLOW", "kmol/h", 0.0, 100.0, 5.0, 1.0, 50.0)
	(parent if parent != null else root).add_child(k); k.position = at; k.size = k.custom_minimum_size
	return k

func _knob(tag: String) -> void:
	var vr := root.get_visible_rect().size
	CbLayout.phone = true; CbLayout.touch = true
	var k := _mk_knob(Vector2(vr.x * 0.5 - 60.0, vr.y * 0.5 - 60.0))
	var commits: Array = []; var changes: Array = []
	k.committed.connect(func(v): commits.append(v)); k.changing.connect(func(v): changes.append(v))
	await frames(3)
	var org := k.get_global_rect().position; var c := org + k._center()
	var notch := EqGesture.dp(Knob.TOUCH_NOTCH_DP)
	check(k.size.x >= 2.0 * 62.4 - 0.5, "%s: on the phone the knob is two 48 dp targets wide (%.1f px)" % [tag, k.size.x])
	check(k._num_rect().position.y >= 62.0 and k.size.y - k._num_rect().position.y >= 60.0, "%s: the dial row and the number area are each a finger tall" % tag)
	# a finger drags up: one coarse step per notch, committed once on the lift
	finger(0, c, true); slide(0, c, c + Vector2(0, -notch * 4.0 - 2.0), 10)
	check(is_equal_approx(k.value, 70.0) and commits.is_empty() and not changes.is_empty(), "%s: a finger dragged up four notches turns the knob four coarse steps (%.1f)" % [tag, k.value])
	finger(0, c + Vector2(0, -notch * 4.0 - 2.0), false)
	check(commits.size() == 1 and is_equal_approx(commits[0], 70.0), "%s: ... and commits once, on the lift (%s)" % [tag, str(commits)])
	# sideways works too: right is more, left is less
	finger(0, c, true); slide(0, c, c + Vector2(-notch * 2.0 - 2.0, 0), 6); finger(0, c + Vector2(-notch * 2.0 - 2.0, 0), false)
	check(is_equal_approx(k.value, 60.0), "%s: dragged left two notches it comes down two steps (%.1f)" % [tag, k.value])
	# a slow drag (1 px an event) adds up
	k.set_value(50.0); finger(0, c, true); slide(0, c, c + Vector2(0, -notch * 3.0 - 2.0), int(notch * 3.0 + 2.0)); finger(0, c + Vector2(0, -notch * 3.0 - 2.0), false)
	check(is_equal_approx(k.value, 65.0), "%s: a slow drag, a pixel an event, turns it as far (%.1f)" % [tag, k.value])
	# the SECOND finger down turns it as well (finger 0 rests elsewhere: the thumb that holds the phone). The emulated mouse only ever follows finger 0.
	k.set_value(50.0); commits.clear()
	var thumb := Vector2(20, vr.y - 20)
	finger(0, thumb, true); finger(1, c, true); slide(1, c, c + Vector2(0, -notch * 2.0 - 2.0), 6); finger(1, c + Vector2(0, -notch * 2.0 - 2.0), false); finger(0, thumb, false)
	check(is_equal_approx(k.value, 60.0) and commits.size() == 1, "%s: a knob turns under the second finger down (%.1f)" % [tag, k.value])
	# taps: the right half of the dial row is +, the left half is -, each exactly one step although the engine also sends the tap as a mouse click
	k.set_value(50.0)
	var plus := org + Vector2(k.size.x - 8.0, 30.0); var minus := org + Vector2(8.0, 30.0)
	finger(0, plus, true); finger(0, plus, false)
	check(is_equal_approx(k.value, 55.0), "%s: a tap on + is one step up, not two (%.1f)" % [tag, k.value])
	finger(0, minus, true); finger(0, minus, false); finger(0, minus, true); finger(0, minus, false)
	check(is_equal_approx(k.value, 45.0), "%s: two taps on - are two steps down (%.1f)" % [tag, k.value])
	var half_r := c + Vector2(20, 5); var half_l := c + Vector2(-20, 5)   # on the dial itself, where a finger aimed at + or - often lands
	finger(0, half_r, true); finger(0, half_r, false)
	check(is_equal_approx(k.value, 50.0), "%s: a tap on the right half of the dial is a step up (%.1f)" % [tag, k.value])
	finger(0, half_l, true); finger(0, half_l, false)
	check(is_equal_approx(k.value, 45.0), "%s: a tap on the left half of the dial is a step down (%.1f)" % [tag, k.value])
	# hold still, then drag: fine steps; it ends with the lift
	k.set_value(50.0)
	finger(0, c, true); await create_timer(Knob.FINE_HOLD + 0.15).timeout
	check(k._fine_touch, "%s: a finger held still on the dial turns the fine mode on" % tag)
	slide(0, c, c + Vector2(0, -notch * 4.0 - 2.0), 10)
	check(is_equal_approx(k.value, 54.0), "%s: in the fine mode four notches are four fine steps (%.1f)" % [tag, k.value])
	finger(0, c + Vector2(0, -notch * 4.0 - 2.0), false)
	check(not k._fine_touch and k._tid == -1, "%s: the fine mode ends with the touch" % tag)
	# a hold that was not followed by a drag is not a tap
	k.set_value(50.0); finger(0, half_r, true); await create_timer(Knob.FINE_HOLD + 0.15).timeout; finger(0, half_r, false)
	check(is_equal_approx(k.value, 50.0), "%s: a long press without a drag changes nothing (%.1f)" % [tag, k.value])
	# the knob is hidden under the finger: the finger is dropped
	finger(0, c, true); k.visible = false; await frames(1); k.visible = true; await frames(1)
	check(k._tid == -1, "%s: hiding the knob drops the finger on it" % tag)
	finger(0, c, false)
	# a selector steps once per tap
	var sel := Knob.new(); sel.setup("MODE", "", 0.0, 2.0, 1.0, 1.0, 0.0, false, ["a", "b", "c"]); root.add_child(sel); sel.position = org + Vector2(0, 150); sel.size = sel.custom_minimum_size
	await frames(2)
	var sc := sel.get_global_rect().position + sel._center()
	finger(0, sc, true); finger(0, sc, false)
	check(is_equal_approx(sel.value, 1.0), "%s: a tap on a selector is one position on, not two (%.0f)" % [tag, sel.value])
	sel.queue_free()
	# the desktop is as it was: a real mouse drags (6 px a step) and clicks
	CbLayout.phone = false; CbLayout.touch = false
	k.set_value(50.0); commits.clear()
	mouse_btn(c, true); mouse_move(c, c + Vector2(0, -24.0 - 1.0), 5); mouse_btn(c + Vector2(0, -25.0), false)
	check(is_equal_approx(k.value, 70.0) and commits.size() == 1, "%s: a real mouse still turns the knob 6 px a step (%.1f)" % [tag, k.value])
	mouse_btn(plus, true); mouse_btn(plus, false)
	check(is_equal_approx(k.value, 75.0), "%s: ... and clicks + (%.1f)" % [tag, k.value])
	k.queue_free(); await frames(2)

# ---- 4. the camera buttons: one tap, one press ------------------------------------------------------------------------------------------------------------
func _buttons(tag: String) -> void:
	var b := CamButtons.new(); b.size_px = 62.4; b.cols = 2; root.add_child(b); b.position = Vector2(40, 40); b.relayout()
	var got: Array = []
	b.pressed.connect(func(w): got.append(w))
	await frames(2)
	var z := (b.get_node("zoom_in") as Control).get_global_rect()
	check(z.size.x >= 62.0 and z.size.y >= 62.0, "%s: a camera button is 48 dp (%s)" % [tag, str(z.size)])
	finger(0, z.get_center(), true); finger(0, z.get_center(), false)
	check(got == ["zoom_in"], "%s: a tap on a camera button presses it once (%s)" % [tag, str(got)])
	got.clear(); mouse_btn(z.get_center(), true); mouse_btn(z.get_center(), false)
	check(got == ["zoom_in"], "%s: ... and so does a mouse click (%s)" % [tag, str(got)])
	b.queue_free(); await frames(1)

# ---- 5. a knob inside a list: the knob turns, the list stays; beside the knob the list scrolls -----------------------------------------------------------
func _scroll(tag: String) -> void:
	CbLayout.phone = true; CbLayout.touch = true
	var ts := EqTouchScroll.new(); root.add_child(ts)
	var sc := ScrollContainer.new(); sc.position = Vector2(100, 60); sc.size = Vector2(320, 300); root.add_child(sc)
	var vb := VBoxContainer.new(); vb.custom_minimum_size = Vector2(300, 1200); sc.add_child(vb)
	var pad := Control.new(); pad.custom_minimum_size = Vector2(300, 60); pad.mouse_filter = Control.MOUSE_FILTER_PASS; vb.add_child(pad)
	var k := Knob.new(); k.setup("FLOW", "kmol/h", 0.0, 100.0, 5.0, 1.0, 50.0); k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; vb.add_child(k)
	await frames(3)
	sc.scroll_vertical = 40; await frames(2)
	var c := k.get_global_rect().position + k._center(); var notch := EqGesture.dp(Knob.TOUCH_NOTCH_DP)
	finger(0, c, true); slide(0, c, c + Vector2(0, -notch * 4.0 - 2.0), 10); finger(0, c + Vector2(0, -notch * 4.0 - 2.0), false)
	check(is_equal_approx(k.value, 70.0) and sc.scroll_vertical == 40, "%s: a finger on a knob inside a list turns the knob and the list stays (value %.1f, scroll %d)" % [tag, k.value, sc.scroll_vertical])
	var beside := Vector2(sc.position.x + 260.0, c.y)
	finger(0, beside, true); slide(0, beside, beside + Vector2(0, -80), 8); finger(0, beside + Vector2(0, -80), false)
	check(sc.scroll_vertical > 40 and is_equal_approx(k.value, 70.0), "%s: beside the knob the same drag scrolls the list (scroll %d)" % [tag, sc.scroll_vertical])
	check(not EqGesture.scroll_holds, "%s: the list lets go of the finger on the lift" % tag)
	ts._cancel(); ts.queue_free(); sc.queue_free(); CbLayout.phone = false; CbLayout.touch = false; await frames(2)

# ---- 5b. the hall's cooler dial (HoloDial): grabbed and turned by angle, never jumped to the finger ---------------------------------------------------------
func _dial(tag: String) -> void:
	var d := HoloDial.new(); root.add_child(d); d.position = Vector2(150, 150); d.size = d.custom_minimum_size; d.value_k = 600.0
	var commits: Array = []
	d.committed.connect(func(k): commits.append(k))
	await frames(2)
	var c := d.get_global_rect().position + d._centre(); var r := 55.0
	check(d.size.x >= 2.0 * 63.0 and d.size.y >= 2.0 * 63.0, "%s dial: a finger's target (%s)" % [tag, str(d.size)])
	var ang := func(deg: float) -> Vector2: return c + Vector2.from_angle(deg_to_rad(deg)) * r
	finger(0, ang.call(-90.0), true)
	check(is_equal_approx(d.value_k, 600.0), "%s dial: a finger landing on the dial does not move the value (%.0f)" % [tag, d.value_k])
	for i in range(1, 46): slide(0, ang.call(-90.0 + (i - 1)), ang.call(-90.0 + i), 1)   # 45 degrees clockwise, a degree an event
	check(absf(d.value_k - (600.0 + 45.0 / 270.0 * 400.0)) <= 2.0 and commits.is_empty(), "%s dial: turned 45 degrees clockwise it goes up 67 K (%.0f)" % [tag, d.value_k])
	finger(0, ang.call(-45.0), false)
	check(commits.size() == 1, "%s dial: one commit, on the lift (%s)" % [tag, str(commits)])
	# the second finger down turns it too, the other way
	commits.clear(); var v1 := d.value_k
	finger(0, Vector2(20, 20), true); finger(1, ang.call(0.0), true)
	for i in range(1, 28): slide(1, ang.call(-(i - 1)), ang.call(-i), 1)
	finger(1, ang.call(-27.0), false); finger(0, Vector2(20, 20), false)
	check(absf(d.value_k - (v1 - 40.0)) <= 2.0 and commits.size() == 1, "%s dial: the second finger down turns it back 40 K (%.0f -> %.0f)" % [tag, v1, d.value_k])
	# a tap sets it where it lands, once
	commits.clear(); finger(0, ang.call(-90.0), true); finger(0, ang.call(-90.0), false)
	await create_timer(0.5).timeout
	check(absf(d.value_k - 600.0) <= 1.0 and commits.size() == 1, "%s dial: a tap at the top sets 600 K and commits once (%.0f, %s)" % [tag, d.value_k, str(commits)])
	d.queue_free(); await frames(1)

# ---- 6. the hall (LabWorld) and the flask lab (FlaskLab): one finger orbits, two pinch; a wheel turns under a slow finger; a switch takes one tap ------------
func _hall(tag: String) -> void:
	var vr := root.get_visible_rect().size
	var g := LabWorld.new(); root.add_child(g)
	var hud := ColorRect.new(); hud.color = Color(0.1, 0.2, 0.3, 0.8); hud.position = Vector2(0, vr.y * 0.7); hud.size = Vector2(vr.x, vr.y * 0.3); root.add_child(hud)
	await frames(4)
	var free := Vector2(vr.x * 0.5, vr.y * 0.3); var on_hud := Vector2(vr.x * 0.5 + 100.0, vr.y * 0.85)
	var yaw0 := g.t_yaw; var f0 := g.t_focus; var p0 := g.t_pitch
	finger(0, free, true); slide(0, free, free + Vector2(100, 0), 10)
	check(absf((yaw0 - g.t_yaw) - 0.6) < 0.001 and g.t_focus.is_equal_approx(f0), "%s hall: one finger 100 px sideways orbits 0.6 rad and does not also pan the floor (yaw %.3f, focus %s -> %s)" % [tag, yaw0 - g.t_yaw, str(f0), str(g.t_focus)])
	slide(0, free + Vector2(100, 0), on_hud, 10)
	check(absf((p0 - g.t_pitch) - clampf((on_hud.y - free.y) * 0.005, 0.0, 9.0)) < 0.02 or g.t_pitch <= -1.349, "%s hall: the orbit goes on while the finger crosses the console (pitch %.3f -> %.3f)" % [tag, p0, g.t_pitch])
	finger(0, on_hud, false)
	check(g._gest.count() == 0, "%s hall: the lift over the console ends the gesture" % tag)
	var yaw1 := g.t_yaw; var pitch1 := g.t_pitch; var d0 := g.t_dist
	var a := Vector2(vr.x * 0.5 - 60.0, vr.y * 0.3); var b := Vector2(vr.x * 0.5 + 60.0, vr.y * 0.3)
	finger(0, a, true); finger(1, b, true)
	for i in range(1, 7): slide(0, a - Vector2((i - 1) * 5, 0), a - Vector2(i * 5, 0), 1); slide(1, b + Vector2((i - 1) * 5, 0), b + Vector2(i * 5, 0), 1)
	finger(0, a - Vector2(30, 0), false); finger(1, b + Vector2(30, 0), false)
	check(absf(d0 / g.t_dist - 1.5) < 0.01 and is_equal_approx(g.t_yaw, yaw1) and is_equal_approx(g.t_pitch, pitch1), "%s hall: a pinch from 120 to 180 px zooms x1.5 and leaves the angle alone (x%.3f)" % [tag, d0 / g.t_dist])
	g.queue_free(); await frames(2)
	# the flask lab: its wheels and switches
	var fl := FlaskLab.new(); root.add_child(fl)
	await create_timer(0.8).timeout   # (the camera settles on its opening view)
	var at := {}
	for y in range(4, int(vr.y * 0.7), 6):
		for x in range(4, int(vr.x), 6):
			var r: String = fl.pick_control(Vector2(x, y))
			if r != "" and not at.has(r): at[r] = Vector2(x + 2, y + 2)
	if not at.has("wheel_v") or not at.has("argon_valve"):
		print("TOUCH-TEST %s: the flask lab's wheel or valve is not in view at this window (%s): its checks are skipped" % [tag, str(at.keys())])
	else:
		var got: Array = []
		fl.control_changed.connect(func(k, v): got.append([k, v]))
		var v0: float = fl.flask_V; var fy := fl.t_yaw
		var w: Vector2 = at["wheel_v"]
		finger(0, w, true); slide(0, w, w + Vector2(60, 0), 60); finger(0, w + Vector2(60, 0), false)   # a pixel an event
		var want := snappedf(v0 + 60.0 * 2.0e-6, 0.05e-3)
		check(absf(fl.flask_V - want) < 1e-9 or (got.size() == 1 and absf(float(got[0][1]) - want) < 1e-9), "%s lab: a slow finger on the volume wheel turns it (%.3f L -> %s, want %.3f L)" % [tag, v0 * 1000.0, str(got), want * 1000.0])
		check(got.size() == 1 and got[0][0] == "V", "%s lab: ... and commits once, on the lift (%s)" % [tag, str(got)])
		check(is_equal_approx(fl.t_yaw, fy), "%s lab: turning a wheel does not also orbit the camera" % tag)
		got.clear()
		var arg0: bool = fl.argon_on
		finger(0, at["argon_valve"], true); finger(0, at["argon_valve"], false)
		check(fl.argon_on != arg0 and got.size() == 1, "%s lab: a tap on the argon valve turns it once (%s)" % [tag, str(got)])
	fl.queue_free(); hud.queue_free(); await frames(2)

# ---- pictures (SHOTS=1 under a display): the knob in its fine mode, for the eye -----------------------------------------------------------------------------
func _shots() -> void:
	if OS.get_environment("SHOTS") != "1" or DisplayServer.get_name() == "headless": return
	var out := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "."
	await window(Vector2i(2400, 1080), 2.0)
	CbLayout.phone = true; CbLayout.touch = true
	var bg := ColorRect.new(); bg.color = Color("#E9E2D0"); bg.size = root.get_visible_rect().size; bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(bg)
	var k := _mk_knob(Vector2(200, 120)); var k2 := _mk_knob(Vector2(400, 120))
	await frames(3)
	var c := k.get_global_rect().position + k._center()
	finger(0, c, true); await create_timer(Knob.FINE_HOLD + 0.15).timeout; slide(0, c, c + Vector2(0, -30), 6)
	await frames(3)
	root.get_texture().get_image().save_png(out + "/knob-fine.png")
	finger(0, c + Vector2(0, -30), false); k.queue_free(); k2.queue_free(); bg.queue_free()
	CbLayout.phone = false; CbLayout.touch = false
