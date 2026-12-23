class_name Knob
extends Control
## A Bakelite rotary knob: 270 degree sweep, drag to rotate (Shift or LT = fine; on a touch screen: hold the finger still on the dial for a moment, it buzzes, the dial shows FINE, then drag), mouse wheel (coarse; Ctrl/Shift = fine), arrow keys / D-pad when focused,
## tap the number for the keypad. A finger is read as a finger (`_finger`, `_finger_move`: docs/TOUCH-LESSONS.md), never through its emulated mouse. Works in display units; the owner converts to SI. Emits `committed(value)` once the player lets go (or after the wheel
## pauses), never per mouse move. Choice knobs (`choices` non-empty) step through the options and report the index.
signal committed(value: float)
signal changing(value: float)
const SWEEP := 270.0
const R := 27.0
var app = null
var label := ""
var unit := ""              # display symbol shown after the number
var lo := 0.0
var hi := 1.0
var coarse := 0.1
var fine := 0.01
var value := 0.0
var integer := false
var choices: Array = []
var editable := true
var relative := false        ## the wheel steps by a share of the value in 1/2/5 steps (log-like), not a fixed share of the range
var off_disp := NAN          ## a display value outside [lo, hi] that means "off" (an interlock set point of 0 is disarmed): committed as such, drawn as OFF
var is_off := false
var zero_text := ""        ## a knob whose lowest value means "not in use" (the flask's fixed pressure) reads this word there, never 0.000 bar
var _drag := false
var _last_ang := 0.0
var _f := 0.0
var _timer: Timer
var _hover_num := false
var _drag_acc := 0.0
const FINE_HOLD := 0.35      ## touch: a finger resting this long on the dial (seconds, moved less than FINE_SLOP px) switches the drag to fine steps for that touch
const FINE_SLOP := 10.0
var _fine_touch := false     ## the long-press fine mode of the touch in progress (drawn as an amber ring and a FINE tag)
var _press_pos := Vector2.ZERO
var _fine_t: Timer
var _drag_y := 0.0           ## relative vertical drag: pointer y at the last motion event
var _burst_st := 0.0         ## a relative knob's wheel step is fixed for the whole burst (linear notches, no acceleration while the value grows)
var lock_reason := ""      ## shown when a locked knob is pressed
var engine_steps := false     ## coarse / fine come from the engine's knob spec: the wheel and the +/- buttons move by exactly those (fine with Shift)
var tiers: Array = []         ## [[upper bound, step], ...] ascending: a pressure knob steps 0.1 under 2, 0.5 under 10, then its own coarse step (bug 59); Shift divides by 5
var nudge := true            ## a - and a + button either side of the dial (touch and fine work)
var nudge_fine := false      ## the - / + buttons move by the fine step (a temperature knob: 1 degC a click; Shift/Ctrl gives the coarse step); the wheel stays coarse
# ---- a finger on the knob ----
const TOUCH_NOTCH_DP := 8.0  ## finger travel for one step (the mouse's 6 px is 0.7 mm of glass on a phone: a lifting finger changed the value)
const TOUCH_SLOP_DP := 6.0   ## travel before a touch is a turn and not a tap
var _tid := -1               ## the finger turning this knob (-1: none). Any finger can: the emulated mouse only ever follows the first one down
var _tzone := ""             ## where it went down: "dial", "num", "dec", "inc"
var _tstart := Vector2.ZERO
var _tlast := Vector2.ZERO
var _tturn := false          ## it has moved past the slop: the touch is a turn
var _taxis := 0              ## 1: up and down turn it, 2: left and right do (the way the finger first went)

func _init() -> void:
	custom_minimum_size = Vector2(112, 132); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("own_drag", true)   # EqTouchScroll: a finger on a knob turns the knob; the list under it stays put (it used to scroll with the finger, so the knob never saw the finger move)
	_timer = Timer.new(); _timer.one_shot = true; _timer.wait_time = 0.3; add_child(_timer); _timer.timeout.connect(_flush)

func setup(p_label: String, p_unit: String, p_lo: float, p_hi: float, p_coarse: float, p_fine: float, p_value: float, p_int := false, p_choices: Array = []) -> Knob:
	label = p_label; unit = p_unit; lo = p_lo; hi = p_hi; coarse = p_coarse; fine = p_fine; integer = p_int; choices = p_choices
	set_value(p_value); return self

## On a touch layout the knob is two finger targets wide (the - half and the + half of the dial row, 48 dp each: 62.4 px on the phone).
func _min_w() -> float:
	if not (CbLayout.touch or CbLayout.phone): return 112.0
	return maxf(112.0, ceilf(2.0 * maxf(CbLayout.tap(), EqTheme.PHONE_TAP if CbLayout.phone else 48.0)))

func set_value(v: float) -> void:
	value = clampf(v, lo, hi); _f = (value - lo) / maxf(hi - lo, 1e-12); queue_redraw()
	if CbLayout.phone: _phone_width()
	elif CbLayout.touch and custom_minimum_size.x < _min_w(): custom_minimum_size.x = _min_w()

## Phone: the text floor is 21 px, and "600.0 kmol/h" no longer fits the 112 px column (the next knob's number ran into it). The column grows to the widest of the
## current value and the top of the range, so it does not change width while the number moves.
func _phone_width() -> void:
	var f := EqTheme.font("mono_bold"); var uf := EqTheme.font("sans")
	var worst := 0.0
	for v in [value, hi]:
		var nt := PaperStrings.num(v, integer)
		worst = maxf(worst, f.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(14)).x)
	var uw := uf.get_string_size(" " + unit, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x if unit != "" and choices.is_empty() else 0.0
	var want := maxf(_min_w(), ceilf(worst + uw) + 10.0)
	if absf(custom_minimum_size.x - want) > 0.5: custom_minimum_size.x = want

func set_off(on: bool) -> void:
	if is_off != on: is_off = on; queue_redraw()

func _zero_on() -> bool: return zero_text != "" and value <= lo + 1e-9

func value_text() -> String:
	if is_off: return "OFF"
	if _zero_on(): return zero_text
	if not choices.is_empty(): return str(choices[clampi(int(round(value)), 0, choices.size() - 1)]).to_upper() if str(choices[clampi(int(round(value)), 0, choices.size() - 1)]) != "" else "—"
	return PaperStrings.num(value, integer) + (" " + unit if unit != "" else "")

func _center() -> Vector2: return Vector2(size.x * 0.5, 4.0 + R + 4.0)
func _nudge_rect(dir: int) -> Rect2:
	var w := (size.x - (R + 6.0) * 2.0) * 0.5
	return Rect2(0.0 if dir < 0 else size.x - w, 0.0, w, 4.0 + R * 2.0 + 8.0)
func _num_rect() -> Rect2: return Rect2(0, 4.0 + R * 2.0 + 10.0, size.x, 24.0)

func _snap(v: float, step: float) -> float:
	if integer or not choices.is_empty(): return clampf(roundf(v), lo, hi)
	if step <= 0.0: return clampf(v, lo, hi)
	return clampf(roundf(v / step) * step, lo, hi)

func _fine_mod() -> bool: return _fine_touch or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4 or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4

## A round step (1, 2, 5 x 10^n) at or just under x.
static func nice(x: float) -> float:
	if x <= 0.0: return 1.0
	var e := pow(10.0, floorf(log(x) / log(10.0))); var m := x / e
	return e * (5.0 if m >= 5.0 else 2.0 if m >= 2.0 else 1.0)

## The step at v going in direction dir (a tier boundary belongs to the tier above going up and the tier below going down).
func tier_step(v: float, dir: int) -> float:
	var at := v + 1e-6 if dir >= 0 else v - 1e-6
	for t in tiers:
		if at < float(t[0]): return float(t[1])
	return coarse

func rel_step(fine_step: bool, nudge_btn := false) -> float:
	var floor_st := maxf((hi - lo) * 1e-5, 1e-9)
	return maxf(nice(absf(value) * (0.002 if fine_step else (0.01 if nudge_btn else 0.02))), nice(floor_st))   # a - / + button steps ~1 %: 130 reaches 125 in five clicks

## Press and hold on a - / + button: after a short wait the step repeats (every 70 ms) until the button comes up.
var _hold_dir := 0
var _hold_t: Timer
func _hold_start(dir: int) -> void:
	_hold_dir = dir
	if _hold_t == null: _hold_t = Timer.new(); _hold_t.one_shot = true; add_child(_hold_t); _hold_t.timeout.connect(_hold_tick)
	_hold_t.start(0.4)
func _hold_stop() -> void:
	_hold_dir = 0
	if _hold_t != null: _hold_t.stop()
func _hold_tick() -> void:
	if _hold_dir == 0 or not (_tid != -1 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)): _hold_dir = 0; return
	_step(_hold_dir, _fine_mod(), true); _hold_t.start(0.07)
func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_EXIT or what == NOTIFICATION_VISIBILITY_CHANGED: _hold_stop(); _fine_end()
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		if _tid != -1: _finger_end(false)   # the lift will never arrive: keep the value shown, drop the finger

## Touch has no Shift and no wheel: a long press on the dial (finger still for FINE_HOLD) is the fine mode. It buzzes once, the dial shows FINE, and the drag steps a sixth as fast
## (the Shift rate) until the finger lifts. Moving more than FINE_SLOP before the hold ends is an ordinary drag. Only where the layout is touch (CbLayout.touch).
func _fine_arm(finger := false) -> void:
	if not finger and not CbLayout.touch: return
	if _fine_t == null: _fine_t = Timer.new(); _fine_t.one_shot = true; add_child(_fine_t); _fine_t.timeout.connect(_fine_on)
	_fine_t.start(FINE_HOLD)
func _fine_on() -> void:
	if not _drag and _tid == -1: return
	_fine_touch = true; _drag_acc = 0.0; queue_redraw()
	if OS.has_feature("mobile"): Input.vibrate_handheld(25)
func _fine_end() -> void:
	if _fine_t != null: _fine_t.stop()
	if _fine_touch: _fine_touch = false; queue_redraw()

func _step(dir: int, fine_step: bool, nudge_btn := false) -> void:
	if is_finite(off_disp):   # below the bottom of the scale the knob clicks to OFF; any step up from OFF returns to the bottom
		if is_off:
			if dir > 0: is_off = false; set_value(lo); changing.emit(value); _timer.start()
			return
		if dir < 0 and value <= lo + 1e-9: is_off = true; queue_redraw(); changing.emit(off_disp); _timer.start(); return
	if nudge_btn and nudge_fine: fine_step = not fine_step   # the buttons are the fine control of a temperature knob; the modifier makes them coarse
	var st := 1.0 if (integer or not choices.is_empty()) else (fine if fine_step else coarse)
	if not tiers.is_empty() and not integer and choices.is_empty(): st = tier_step(value, dir) / (5.0 if fine_step else 1.0)
	if relative and not integer and choices.is_empty():
		if _burst_st <= 0.0 or _timer.is_stopped(): _burst_st = rel_step(fine_step, nudge_btn)
		st = _burst_st
	var v := value + dir * st
	if relative and choices.is_empty(): v = snappedf(v, st * 0.001); set_value(v); changing.emit(value); _timer.start(); return
	if not choices.is_empty(): v = wrapf(v, lo, hi + 1.0)   # options wrap around like a selector
	set_value(_snap(v, st)); changing.emit(value); _timer.start()

func _flush() -> void:
	_burst_st = 0.0
	committed.emit(off_disp if is_off else value)

## The dial row split down the middle: the - target and the + target of a finger (each at least 48 dp wide, see _min_w).
func _side(p: Vector2) -> int: return -1 if p.x < size.x * 0.5 else 1
func _in_dial_row(p: Vector2) -> bool: return p.y < _num_rect().position.y

## A finger went down on the knob or came up.
##  - on the - / + boxes beside the dial: one step at once, repeating while held (as with the mouse);
##  - on the dial or the number: nothing yet. Moved past the slop it turns the knob (`_finger_move`); held still for FINE_HOLD the turn is fine; lifted
##    where it went down it was a tap: on the number the keypad opens, on the dial the knob steps once, down on its left half and up on its right half.
func _finger(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _tid != -1: return   # a second finger on the same knob takes no part
		_tid = e.index; _tstart = e.position; _tlast = e.position; _tturn = false; _taxis = 0; _drag_acc = 0.0; _press_pos = e.position
		grab_focus()
		if not choices.is_empty(): _tzone = "num" if not _in_dial_row(e.position) else "dial"; return   # a selector steps on the tap, wherever it lands
		if not _in_dial_row(e.position): _tzone = "num"
		elif nudge and (e.position - _center()).length() > R + 8.0: _tzone = "dec" if _side(e.position) < 0 else "inc"
		else: _tzone = "dial"
		if _tzone == "dec" or _tzone == "inc": _step(_side(e.position), _fine_mod(), true); _hold_start(_side(e.position)); return
		_fine_arm(true)
	elif e.index == _tid:
		_finger_end(not e.canceled, e.position)

func _finger_end(lifted: bool, p := Vector2.ZERO) -> void:
	var zone := _tzone; var turned := _tturn; var was_fine := _fine_touch
	_tid = -1; _tzone = ""; _tturn = false
	_hold_stop(); _fine_end()
	if turned:
		_drag = false; set_value(value if relative else _snap(value, fine)); queue_redraw(); _timer.stop(); committed.emit(value)
	elif lifted and not was_fine and p.distance_to(_tstart) <= EqGesture.dp(TOUCH_SLOP_DP) * 2.0:
		if not choices.is_empty(): _step(1, false)
		elif zone == "num": _tap_number()
		elif zone == "dial" and nudge: _step(_side(_tstart), false, true)
	queue_redraw()

## The finger moved. One step per TOUCH_NOTCH_DP of travel along the way it first went: up or to the right is more. In the fine mode a step is the fine step.
func _finger_move(e: InputEventScreenDrag) -> void:
	if e.index != _tid or _tzone == "dec" or _tzone == "inc" or not choices.is_empty(): return
	var p := e.position
	if not _tturn:
		var d := p - _tstart
		if d.length() <= EqGesture.dp(TOUCH_SLOP_DP): return   # still a hold (the fine mode may yet come on) or a tap
		if _fine_t != null: _fine_t.stop()   # (a hold that has already turned fine stays fine)
		_tturn = true; _drag = true; _taxis = 1 if absf(d.y) >= absf(d.x) else 2; _tlast = _tstart; _drag_acc = 0.0
	var dv := (_tlast.y - p.y) if _taxis == 1 else (p.x - _tlast.x)
	_tlast = p; _drag_acc += dv
	var px := EqGesture.dp(TOUCH_NOTCH_DP)
	var n := int(_drag_acc / px)
	if n != 0:
		_drag_acc -= n * px
		var cont := integer
		var st := 1.0 if cont else (fine if _fine_touch else coarse)
		if relative and not integer: st = rel_step(_fine_touch)
		elif not tiers.is_empty() and not integer: st = tier_step(value, 1 if n > 0 else -1) / (5.0 if _fine_touch else 1.0)
		var v := clampf(value + n * st, lo, hi)
		if relative: v = snappedf(v, st * 0.001)
		if v != value:
			value = v; _f = (value - lo) / maxf(hi - lo, 1e-12); changing.emit(_snap(value, 0.0) if not relative else value)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if not editable:
		if ((e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not EqGesture.emulated(e)) or (e is InputEventScreenTouch and e.pressed)) and lock_reason != "" and app != null: app.toast(lock_reason, "warn")
		return
	if e is InputEventScreenTouch: _finger(e); accept_event(); return
	if e is InputEventScreenDrag: _finger_move(e); accept_event(); return
	if EqGesture.emulated(e): accept_event(); return   # finger 0's mouse copy: the finger itself was read above
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				if _num_rect().has_point(mb.position): _tap_number(); accept_event(); return
				if nudge and choices.is_empty():
					for dd in [-1, 1]:
						if _nudge_rect(dd).has_point(mb.position): _step(dd, _fine_mod(), true); _hold_start(dd); accept_event(); return
				if (mb.position - _center()).length() <= R + 8.0:
					_drag = true; _last_ang = _angle(mb.position); _drag_y = mb.position.y; _drag_acc = 0.0; _press_pos = mb.position; _fine_arm()
					if not choices.is_empty(): _step(1, false); _drag = false
					accept_event()
			else:
				_hold_stop(); _fine_end()
				if _drag: _drag = false; set_value(value if relative else _snap(value, fine)); queue_redraw(); _timer.stop(); committed.emit(value)
				accept_event()
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_step(1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1, _fine_mod()); accept_event()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		_hover_num = _num_rect().has_point(mm.position)
		if _drag:
			if _fine_t != null and not _fine_t.is_stopped() and (mm.position - _press_pos).length() > FINE_SLOP: _fine_t.stop()   # it moved before the hold ended: a plain drag
			# relative vertical drag: every 6 px up or down is one step (a tenth of that with Shift), however wide the scale; the pointer's angle about the dial is ignored
			var dy := _drag_y - mm.position.y; _drag_y = mm.position.y; _drag_acc += dy
			var cont := integer or not choices.is_empty()
			var px := 6.0 * (6.0 if _fine_mod() and (cont or not _fine_touch) else 1.0)   # Shift slows the pointer six-fold; the touch fine mode keeps the 6 px notch and takes the fine step instead
			var n := int(_drag_acc / px)
			if n != 0:
				_drag_acc -= n * px
				var st := 1.0 if cont else (fine if _fine_touch else coarse)
				if relative and not integer and choices.is_empty(): st = rel_step(_fine_mod())
				elif not tiers.is_empty() and not integer and choices.is_empty(): st = tier_step(value, 1 if n > 0 else -1) / (5.0 if _fine_touch else 1.0)
				var v := clampf(value + n * st, lo, hi)
				if relative and choices.is_empty(): v = snappedf(v, st * 0.001)
				value = v; _f = (value - lo) / maxf(hi - lo, 1e-12); changing.emit(_snap(value, 0.0) if not relative else value); queue_redraw()
		queue_redraw()
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("ui_up"): _step(1, _fine_mod()); accept_event()
	elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_down"): _step(-1, _fine_mod()); accept_event()
	elif e.is_action_pressed("ui_accept"): _tap_number(); accept_event()

func _angle(p: Vector2) -> float:
	var d := p - _center()
	return rad_to_deg(atan2(d.x, -d.y))

func _tap_number() -> void:
	if not choices.is_empty(): _step(1, false); return
	if app == null: return
	var shown := PaperStrings.num(value, integer)
	Knob.keypad(app, label, unit, shown, lo, hi, func(v: float) -> void: set_value(_snap(v, 0.0)); changing.emit(value); committed.emit(value), integer)

## Round two (1224): on the glass the knob keeps its dial and loses its frames: no boxes round the signs, the number large, the name in plain words under it.
static func plain() -> bool: return GlassSkin.on() and not CbLayout.phone
static func say(t: String) -> String: return t if t.length() < 2 or t.left(2) == t.left(2).to_upper() else t.left(1).to_upper() + t.substr(1)
static func two_lines(f: Font, t: String, fs: int, w: float) -> Array:
	var words := t.split(" ", false)
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w or words.size() < 2: return [t]
	var best := 1; var bd := 1e9
	for i in range(1, words.size()):
		var d := absf(f.get_string_size(" ".join(words.slice(0, i)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - f.get_string_size(" ".join(words.slice(i)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if d < bd: bd = d; best = i
	return [" ".join(words.slice(0, best)), " ".join(words.slice(best))]
static func plain_caption(ci: Control, t: String) -> void:
	var f := EqTheme.font("sans"); var fs := EqTheme.fs(16); var col := EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.22); var lines := two_lines(f, say(t), fs, ci.size.x)
	for i in lines.size():
		var s := fs
		while s > 13 and f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > ci.size.x: s -= 1
		EqTheme.ds(ci, f, Vector2(0, ci.size.y - 7.0 - (lines.size() - 1 - i) * 18.0 - (9.0 if lines.size() == 1 else 0.0)), lines[i], HORIZONTAL_ALIGNMENT_CENTER, ci.size.x, s, col)

func _draw() -> void:
	var c := _center(); var pl := plain()
	var vf := Vector2(0, 0)
	# scale ticks
	for i in range(0, 11):
		if pl and i % 5 != 0: continue
		var a := deg_to_rad(-SWEEP * 0.5 + SWEEP * i / 10.0); var dir := Vector2(sin(a), -cos(a))
		draw_line(c + dir * (R + 4.0), c + dir * (R + (9.0 if i % 5 == 0 else 7.0)), EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.22), 2.0 if i % 5 == 0 else 1.0, true)
	# body
	draw_circle(c + Vector2(0, 2.5), R, Color(0, 0, 0, 0.22))
	var lit := pl and use_parent_material   # under the glass skin near-white comes out dark and ink light: a dark dial with a light pointer
	draw_circle(c, R, EqTheme.BAKELITE if not lit else Color.WHITE)
	if lit: draw_arc(c, R - 0.5, 0.0, TAU, 48, Color(EqTheme.INK, 0.45), 1.5, true)
	if not lit: draw_arc(c, R - 1.0, deg_to_rad(200.0), deg_to_rad(320.0), 18, Color(1, 1, 1, 0.16), 2.0, true); draw_circle(c, R * 0.62, EqTheme.BAKELITE.lightened(0.07))   # moulded highlight
	for k in range(12 if not pl else 0):   # knurled skirt
		var ka := TAU * k / 12.0; draw_line(c + Vector2.from_angle(ka) * (R - 4.0), c + Vector2.from_angle(ka) * (R - 1.0), EqTheme.BAKELITE.lightened(0.18), 1.5, true)
	var a := deg_to_rad(-SWEEP * 0.5 + SWEEP * _f); var pd := Vector2(sin(a), -cos(a))
	draw_line(c + pd * (R * 0.18), c + pd * (R - 2.0), Color("#F4EEE2") if not lit else EqTheme.INK, 3.5, true)
	if not lit: draw_circle(c, 3.0, EqTheme.BAKELITE.darkened(0.2))
	if has_focus():   # a pad ring that reads on the dark dial and the light plate alike: dark under, bright over, and the whole control boxed
		draw_arc(c, R + 4.0, 0.0, TAU, 48, Color(0, 0, 0, 0.75), 6.0, true)
		draw_arc(c, R + 4.0, 0.0, TAU, 48, Color(1, 0.9, 0.25), 3.5, true)
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(1, 0.9, 0.25, 0.9), false, 2.0)
	if is_off: draw_arc(c, R + 2.0, 0.0, TAU, 48, EqTheme.RED, 2.0, true)
	if _drag or _fine_touch: draw_arc(c, R + 12.0, deg_to_rad(-SWEEP * 0.5 - 90.0), deg_to_rad(-SWEEP * 0.5 - 90.0 + SWEEP * _f), 40, EqTheme.TEAL, 3.0, true)
	if nudge and choices.is_empty() and editable:
		for dd in [-1, 1]:
			var nr2: Rect2 = _nudge_rect(dd); var bc := nr2.get_center(); var br := Rect2(bc - Vector2(11, 14), Vector2(22, 28))
			if not pl: draw_rect(br, EqTheme.PORCELAIN.darkened(0.08)); draw_rect(br, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.4), false, 1.0)
			draw_line(bc + Vector2(-5, 0), bc + Vector2(5, 0), EqTheme.INK, 2.0)
			if dd > 0: draw_line(bc + Vector2(0, -5), bc + Vector2(0, 5), EqTheme.INK, 2.0)
	if _fine_touch:   # the long-press fine mode: an amber ring and a tag, so the player knows the drag is slow now
		draw_arc(c, R + 7.0, 0.0, TAU, 48, Color(0, 0, 0, 0.6), 5.0, true); draw_arc(c, R + 7.0, 0.0, TAU, 48, EqTheme.AMBER, 3.0, true)
	if _drag or _fine_touch:   # the readout above the dial while a finger or the pointer covers the number
		var bf := EqTheme.font("mono_bold"); var bt := value_text(); var bs := EqTheme.fs(18)
		var bw := bf.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x + 16.0
		var brc := Rect2(c.x - bw * 0.5, -26.0, bw, 26.0)
		if _fine_touch: bt = "FINE  " + bt; bw = bf.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x + 16.0; brc = Rect2(c.x - bw * 0.5, -26.0, bw, 26.0)
		draw_rect(brc, EqTheme.INK); EqTheme.ds(self, bf, brc.position + Vector2(8, 19), bt, HORIZONTAL_ALIGNMENT_LEFT, bw, bs, EqTheme.AMBER if _fine_touch else EqTheme.PORCELAIN)
	# number, then the unit in a smaller hand beside it
	var nr := _num_rect(); var f := EqTheme.font("mono_bold" if not pl else "semi"); var fs := EqTheme.fs(14 if not pl else 21)
	var num_t := _num_text(); var uf := EqTheme.font("sans"); var us := EqTheme.fs(13)
	var nw := f.get_string_size(num_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; var uw := uf.get_string_size(" " + unit, HORIZONTAL_ALIGNMENT_LEFT, -1, us).x if unit != "" and choices.is_empty() and not is_off and not _zero_on() else 0.0
	while pl and fs > 14 and nw + uw > size.x: fs -= 1; nw = f.get_string_size(num_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tx := maxf(0.0, (size.x - nw - uw) * 0.5)
	EqTheme.ds(self, f, Vector2(tx, nr.position.y + 17.0), num_t, HORIZONTAL_ALIGNMENT_LEFT, size.x, fs, EqTheme.INK)
	if uw > 0.0: EqTheme.ds(self, uf, Vector2(tx + nw, nr.position.y + 17.0), " " + unit, HORIZONTAL_ALIGNMENT_LEFT, size.x, us, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.22))
	if pl:
		if _hover_num: draw_line(Vector2(tx, nr.position.y + 22.0), Vector2(tx + minf(nw + uw, size.x), nr.position.y + 22.0), EqTheme.TEAL, 1.5)
		plain_caption(self, label); return
	draw_line(Vector2(tx, nr.position.y + 21.0), Vector2(tx + minf(nw + uw, size.x), nr.position.y + 21.0), EqTheme.TEAL if _hover_num else EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.6), 1.5)
	# Dymo label: one or two strips of tape
	var lf := EqTheme.font("dymo"); var ls := EqTheme.fs(13)
	var words := label.to_upper().split(" ", false); var lines: Array = [label.to_upper()]
	if lf.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x + 10.0 > size.x and words.size() > 1:
		var best := 1; var bd := 1e9
		for i in range(1, words.size()):
			var l1 := " ".join(words.slice(0, i)); var l2 := " ".join(words.slice(i))
			var d := absf(lf.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x - lf.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x)
			if d < bd: bd = d; best = i
		lines = [" ".join(words.slice(0, best)), " ".join(words.slice(best))]
	for i in lines.size():
		var lt: String = lines[i]
		var lw := minf(lf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x + 10.0, size.x)
		var lr := Rect2((size.x - lw) * 0.5, size.y - 23.0 - (lines.size() - 1 - i) * 22.0, lw, 21.0)
		draw_rect(lr, EqTheme.DYMO_TAPE); EqTheme.ds(self, lf, lr.position + Vector2(5, 16.0), lt, HORIZONTAL_ALIGNMENT_LEFT, lw - 6.0, ls, EqTheme.DYMO_TEXT)

func _num_text() -> String:
	if not choices.is_empty() or is_off or _zero_on(): return value_text()
	return PaperStrings.num(value, integer)

# ---- keypad (also used by the notebook's Call-it answer line) ----------------------------------------------------------------
class KeyCatcher extends Control:
	var on_key: Callable
	var on_pad: Callable   ## 0.13: pad shortcuts on the keypad: X delete, Y clear, RB OK (button index -> bool)
	func _init() -> void: focus_mode = Control.FOCUS_NONE; mouse_filter = Control.MOUSE_FILTER_IGNORE; custom_minimum_size = Vector2(1, 1)
	## `_input`, not unhandled input: a focused keypad button would otherwise swallow Enter, and synthetic key events carry a keycode but no unicode.
	var _last_ms := {}   # keycode -> msec of the last accepted press
	func _input(e: InputEvent) -> void:
		if e is InputEventJoypadButton and e.pressed and on_pad.is_valid() and bool(on_pad.call((e as InputEventJoypadButton).button_index)): get_viewport().set_input_as_handled(); return
		if e is InputEventKey and e.pressed and on_key.is_valid():
			# a held key repeats only after ~400 ms: an "echo" that arrives within 200 ms of the same key's last press is a fast second tap ("66"), not a repeat, so it counts
			var code: int = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
			var now := Time.get_ticks_msec()
			if e.echo and now - int(_last_ms.get(code, -100000)) > 200: return
			_last_ms[code] = now
			if bool(on_key.call(e)): get_viewport().set_input_as_handled()

static func keypad(app, title: String, unit: String, initial: String, lo: float, hi: float, on_ok: Callable, integer := false, allow_range := true) -> Dictionary:
	var two: bool = CbLayout.phone and app.vs_h() < 640.0   # a phone held sideways is 526 px of room: the keys stand beside the display, not under it (the one-column pad was 650 px tall and ran off both edges)
	var d: Dictionary = app.dialog("keypad", 660.0 if two else (400.0 if CbKit.pad_mode else 340.0), 0.0, EqTheme.TEAL, 0.5)   # 0.13: a pad's hint line needs the room
	var host: Control = d.host; var pn: PanelContainer = d.panel; var vb: VBoxContainer = d.vb
	pn.add_theme_stylebox_override("panel", EqTheme.porcelain_sb(6, 18.0))
	vb.add_theme_constant_override("separation", 10)
	var lv: VBoxContainer = vb
	var rv: VBoxContainer = vb
	if two:
		var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 20); vb.add_child(cols)
		lv = VBoxContainer.new(); lv.add_theme_constant_override("separation", 10); lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(lv)
		rv = VBoxContainer.new(); rv.add_theme_constant_override("separation", 8); cols.add_child(rv)
	var head := HBoxContainer.new(); head.name = "Head"; head.custom_minimum_size = Vector2(0, 60); head.clip_contents = true; lv.add_child(head); var ttl := EqTheme.dymo(title if title != "" else "VALUE", 14); ttl.name = "Title"; ttl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; head.add_child(ttl)
	var ttl_l := ttl.get_child(0) as Label; ttl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ttl_l.custom_minimum_size = Vector2(minf(280.0, 24.0 + 9.0 * title.length()), 0)   # a long title wraps on the tape, never truncates
	var disp := Label.new(); disp.name = "Display"; disp.label_settings = EqTheme.settings(30, EqTheme.INK, "mono_bold"); disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var field := PanelContainer.new(); var fsb := StyleBoxFlat.new(); fsb.bg_color = Color("#FFFFFF"); fsb.border_color = EqTheme.INK; fsb.set_border_width_all(2); fsb.set_corner_radius_all(3); fsb.set_content_margin_all(8)
	field.add_theme_stylebox_override("panel", fsb); field.add_child(disp); lv.add_child(field)
	var absurd := hi >= 1.0e6 or lo <= -1.0e6   # a bound nobody could type: say only what the number is in
	var hint_t := (PaperStrings.t("KEYPAD_IN") % unit if unit != "" else "") if absurd else (PaperStrings.t("KEYPAD_RANGE") % [PaperStrings.num(lo, integer or lo == roundf(lo)), PaperStrings.num(hi, integer or hi == roundf(hi))]) + (" " + unit if unit != "" else "")
	var hint := EqTheme.label(hint_t, 14, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.35), "sans")
	hint.name = "Hint"; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hint.clip_text = true; hint.custom_minimum_size = Vector2(300, 3.0 * ceilf(EqTheme.font("sans").get_height(EqTheme.fs(14))) + 2.0)   # three lines at 16 px: every keypad is the same size
	if not allow_range: hint.text = ""
	lv.add_child(hint)   # always there (empty when no range is shown): same height, so the pad never changes size
	var reason := EqTheme.label("", 14, EqTheme.RED, "semi"); reason.autowrap_mode = TextServer.AUTOWRAP_OFF; reason.clip_text = true; reason.custom_minimum_size = Vector2(300, ceilf(EqTheme.font("semi").get_height(EqTheme.fs(14))) + 2.0); reason.name = "Reason"; lv.add_child(reason)   # the line is always there (empty until needed): the pad never shifts when a refusal appears
	var padhint := EqTheme.label(PaperStrings.t("KEYPAD_PAD") if CbKit.pad_mode else "", 14, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.2), "sans"); padhint.name = "PadHint"; padhint.autowrap_mode = TextServer.AUTOWRAP_OFF; padhint.clip_text = true
	padhint.custom_minimum_size = Vector2(300, ceilf(EqTheme.font("sans").get_height(EqTheme.fs(14))) + 2.0)   # the same height with or without a pad
	lv.add_child(padhint)
	var buf := [initial if initial != "" else ""]
	var upd := func() -> void: disp.text = (buf[0] if buf[0] != "" else "0") + (" " + unit if unit != "" else "")
	upd.call()
	var fresh := [true]   # the first key replaces the shown value (again after a value was refused: typing the right one must not append to the wrong one, "960" for 60)
	var press := func(ch: String) -> void:
		if fresh[0]: buf[0] = ""; fresh[0] = false
		match ch:
			"C": buf[0] = ""
			"B": buf[0] = (buf[0] as String).left(maxi(0, (buf[0] as String).length() - 1))
			"±": buf[0] = (buf[0] as String).substr(1) if (buf[0] as String).begins_with("-") else "-" + buf[0]
			".": if not (buf[0] as String).contains(".") and not integer: buf[0] += ("0." if buf[0] == "" else ".")
			_: buf[0] += ch
		hint.label_settings = EqTheme.settings(14, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.35), "sans"); reason.text = ""; upd.call()
	var enter := func() -> void:
		var s: String = buf[0]
		if s == "" or not s.is_valid_float():
			reason.text = PaperStrings.t("KEYPAD_NONUM"); return
		var v := s.to_float()
		if v < lo - 1e-9 or v > hi + 1e-9:
			hint.label_settings = EqTheme.settings(14, EqTheme.RED, "semi")
			if v < 0.0 and lo >= 0.0:   # bug 170: the sign is the issue ("heat released" wants the positive value), not the size
				reason.text = PaperStrings.t("KEYPAD_NEG_HEAT" if title.to_lower().contains("heat released") else "KEYPAD_NEG"); fresh[0] = true; return
			reason.text = (PaperStrings.t("KEYPAD_REJECT1") % (PaperStrings.num(v, integer) + (" " + unit if unit != "" else "")) if allow_range else PaperStrings.t("KEYPAD_REJECT") % [PaperStrings.num(v, integer), PaperStrings.num(lo, integer or lo == roundf(lo)), PaperStrings.num(hi, integer or hi == roundf(hi))]); fresh[0] = true; return
		host.queue_free(); on_ok.call(v)
	var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); rv.add_child(grid)
	for k in ["7", "8", "9", "4", "5", "6", "1", "2", "3", "±", "0", "."]:
		var kb := EqTheme.key_button(k, false, 22); kb.name = "Key_" + (k if k.is_valid_int() else ("dot" if k == "." else "pm")); kb.custom_minimum_size = Vector2(88, 63 if two else 52); kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb.pressed.connect(func(): press.call(k)); grid.add_child(kb)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); (lv if two else vb).add_child(row)
	if two: row.custom_minimum_size = Vector2(0, 63); lv.move_child(row, lv.get_child_count() - 1)
	var kc := EqTheme.key_button(PaperStrings.t("KEYPAD_CLEAR"), false, 18); kc.name = "Clear"; kc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; kc.pressed.connect(func(): press.call("C")); row.add_child(kc)
	var kbk := EqTheme.key_button("DEL", false, 18); kbk.name = "Backspace"; kbk.tooltip_text = "Backspace"; kbk.size_flags_horizontal = Control.SIZE_EXPAND_FILL; kbk.pressed.connect(func(): press.call("B")); row.add_child(kbk)
	var ko := EqTheme.key_button(PaperStrings.t("KEYPAD_OK"), true, 18); ko.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ko.pressed.connect(func(): enter.call()); row.add_child(ko)
	# 0.13: the D-pad walks the keys as a grid, row by row and column by column, wrapping at the edges, and the bottom row hands over to Clear / DEL / OK; the pad starts on 5
	var keys: Array = grid.get_children()
	for i in keys.size():
		var r := i / 3; var c := i % 3; var kk: Control = keys[i]
		kk.focus_neighbor_left = keys[r * 3 + posmod(c - 1, 3)].get_path(); kk.focus_neighbor_right = keys[r * 3 + posmod(c + 1, 3)].get_path()
		kk.focus_neighbor_top = keys[posmod(r - 1, 4) * 3 + c].get_path() if r > 0 else row.get_child(c).get_path()
		kk.focus_neighbor_bottom = keys[(r + 1) * 3 + c].get_path() if r < 3 else row.get_child(c).get_path()
	for c in 3:
		var rb: Control = row.get_child(c)
		rb.focus_neighbor_top = keys[9 + c].get_path(); rb.focus_neighbor_bottom = keys[c].get_path()
		rb.focus_neighbor_left = row.get_child(posmod(c - 1, 3)).get_path(); rb.focus_neighbor_right = row.get_child(posmod(c + 1, 3)).get_path()
	var catcher := KeyCatcher.new(); host.add_child(catcher)
	catcher.on_pad = func(b: int) -> bool:
		match b:
			JOY_BUTTON_X: press.call("B"); return true
			JOY_BUTTON_Y: press.call("C"); return true
			JOY_BUTTON_RIGHT_SHOULDER: enter.call(); return true
		return false
	catcher.on_key = func(e: InputEventKey) -> bool:
		if e.ctrl_pressed or e.alt_pressed or e.meta_pressed: return false
		var u := e.unicode
		var code: int = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
		if u >= 48 and u <= 57: press.call(char(u)); return true
		if code >= KEY_0 and code <= KEY_9: press.call(char(48 + code - KEY_0)); return true
		if code >= KEY_KP_0 and code <= KEY_KP_9: press.call(char(48 + code - KEY_KP_0)); return true
		if u == 46 or u == 44 or code == KEY_PERIOD or code == KEY_COMMA or code == KEY_KP_PERIOD: press.call("."); return true
		if u == 45 or code == KEY_MINUS or code == KEY_KP_SUBTRACT: press.call("±"); return true
		match code:
			KEY_BACKSPACE, KEY_DELETE: press.call("B"); return true
			KEY_ENTER, KEY_KP_ENTER: enter.call(); return true   # commits and closes (a value out of range stays open and says so)
		return false
	app.focus_dialog()
	if CbKit.pad_mode: (func() -> void: if is_instance_valid(keys[4]) and (keys[4] as Control).is_visible_in_tree(): (keys[4] as Control).grab_focus()).call_deferred()   # after the shell's own focus pick
	return d
