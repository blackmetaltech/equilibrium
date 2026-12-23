class_name KeySwitch
extends HBoxContainer
## The key switch and the speed selector (UI.md 6). The key has three positions, DESIGN - COMMISSION - RUN, and clunks (`app.sfx("key")`) as it turns;
## the rotary beside it picks the plant clock ‖ 1× 4× 16×. This widget only draws and asks: `step_requested` (tap, Enter, Space via the console) and
## `speed_chosen(i)` go to the console, which runs the engine action and calls `set_pos` / `set_speed_pos` with the result.
signal step_requested()
signal goto_requested(i: int)   ## a click on one of the three labelled positions: turn straight there (DESIGN from any state in one click)
signal speed_chosen(i: int)
var app: CbApp
var key: KeyDial
var speed: SpeedDial
var pos: int:
	get: return key.pos
var speed_pos: int:
	get: return speed.pos
var calm := false     ## interface pass (1223): the desktop bar shows the phase in one word, one key that says what comes next, and the clock's four speeds only while a clock can run
var clunks := 0       ## times the key clunked (tests)

func _init() -> void:
	EqStrings.load_strings()
	add_theme_constant_override("separation", 6); mouse_filter = Control.MOUSE_FILTER_IGNORE
	calm = GlassSkin.on()
	key = KeyDial.new(); key.sw = self; add_child(key)
	speed = SpeedDial.new(); speed.sw = self; add_child(speed)
	if calm: move_child(speed, 0)   # the key stands at the far right, whatever the clock shows

func set_pos(p: int, animate := true) -> void:
	p = clampi(p, 0, 2)
	if p != key.pos:
		key.pos = p; clunks += 1
		if app != null: app.sfx("key")
		if not animate: key.angle = key.target_angle()
	key.queue_redraw()

func set_speed_pos(i: int) -> void: speed.pos = clampi(i, 0, 3); speed.queue_redraw()
func set_speed_enabled(on: bool) -> void:
	speed.enabled = on; speed.queue_redraw()
	if plain(): speed.visible = on; speed.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
func plain() -> bool: return calm and not CbLayout.phone
func set_speed_note(t: String) -> void:
	if speed.note != t: speed.note = t; speed.queue_redraw()
func set_next(i: int, text: String) -> void:
	if key.next != i or key.next_text != text: key.next = i; key.next_text = text; key.queue_redraw()
	key.sync_go()
## Distance from the bottom edge to the dial centre. The phone's text floor is 19 px (14.5 dp), so its captions need two more lines of room under the labels beside the key.
static func _cy(compact: bool) -> float: return 50.0 if CbLayout.phone else (24.0 if compact else 30.0)
func set_compact(c: bool) -> void:
	var ph := CbLayout.phone
	key.custom_minimum_size = (Vector2(300, 118) if ph else Vector2(220, 76)) if c else Vector2(290, 96); speed.custom_minimum_size = (Vector2(116, 118) if ph else Vector2(100, 76)) if c else Vector2(124, 96)
	if plain(): key.custom_minimum_size = Vector2(180, 90) if c else Vector2(230, 96); speed.custom_minimum_size = Vector2(176, 90) if c else Vector2(212, 96)
	key.compact = c; speed.compact = c; key.queue_redraw(); speed.queue_redraw()

## The chunky key.
class KeyDial extends Control:
	var sw: KeySwitch
	var pos := 0
	var angle := -PI / 3.0
	var compact := false
	var coach := false
	var next := -1      ## the position one more turn leads to (its lamp pulses and a caption says what it does)
	var next_text := ""
	const DEG := PI / 3.0
	func _init() -> void:
		custom_minimum_size = Vector2(290, 96); mouse_filter = Control.MOUSE_FILTER_STOP; focus_mode = CbKit.focus_mode()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func target_angle() -> float: return (pos - 1) * DEG
	func _process(dt: float) -> void:
		if focus_mode != CbKit.focus_mode(): focus_mode = CbKit.focus_mode()   # built before the first pad press: a pad must still reach the key
		if absf(angle - target_angle()) > 0.003:
			angle = move_toward(angle, target_angle(), 7.0 * dt) if not CbSettings.reduced_motion else target_angle()
			queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		if e.is_action_pressed("ui_accept") and not (e is InputEventKey): sw.step_requested.emit(); accept_event(); return   # pad A on the focused key: one turn
		if EqGesture.emulated(e): accept_event(); return   # the finger itself is read below; with its mouse copy too, one tap turned the key twice
		if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: accept_event(); return   # the wheel over the key never zooms the camera
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _click(e.position); accept_event()
		elif e is InputEventScreenTouch and e.pressed: _click(e.position); accept_event()
		elif e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER): sw.step_requested.emit(); accept_event()
	var go: Button            ## the next step, a real key
	var ready_go := false     ## the plant can take the step: the key is filled
	const LAMP_X := [12.0, 34.0, 56.0]
	func sync_go() -> void:
		if not sw.plain():
			if go != null: go.visible = false
			return
		if go == null:
			go = HoloTheme.button("", "", 22); go.name = "Go"; go.focus_mode = Control.FOCUS_NONE; go.pressed.connect(func(): sw.step_requested.emit()); add_child(go)
		go.visible = next >= 0 and next_text != ""
		if go.text != next_text: go.text = next_text
		var kind := "go" if ready_go or next == 2 else ""
		if str(go.get_meta("kind", "-")) != kind: go.set_meta("kind", kind); HoloTheme.style(go, kind)
		go.position = Vector2(0, size.y - 54.0); go.size = Vector2(size.x, 52.0)
	func _notification(w: int) -> void:
		if w == NOTIFICATION_RESIZED and go != null: sync_go()
	func _click(p: Vector2) -> void:
		if sw.plain():   # a lamp turns the key straight there; the word and the key itself take one step
			if p.y < size.y - 56.0 and p.x < 70.0: sw.goto_requested.emit(clampi(int(p.x / 23.0), 0, 2))
			else: sw.step_requested.emit()
			return
		var c := Vector2(size.x * 0.5, size.y - KeySwitch._cy(compact)); var d := p - c
		if d.length() <= 26.0: sw.step_requested.emit(); return
		if d.x < -22.0: sw.goto_requested.emit(0)
		elif d.x > 22.0: sw.goto_requested.emit(2)
		elif d.y < -22.0: sw.goto_requested.emit(1)
		else: sw.step_requested.emit()
	func _draw_plain() -> void:
		var names := [EqStrings.T("KEY_DESIGN"), EqStrings.T("KEY_COMMISSION"), EqStrings.T("KEY_RUN")]
		var y := (size.y - 54.0) * 0.5 - 1.0
		for i in 3:
			draw_circle(Vector2(LAMP_X[i], y), 6.0, EqTheme.TEAL if i == pos else Color(1, 1, 1, 0.16))
		EqTheme.ds(self, HoloTheme.font(600), Vector2(76, y + 7.0), "Commissioned" if pos == 1 else str(names[pos]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 78.0, 20, EqTheme.TEXT)
		if coach: draw_style_box(HoloTheme.box(Color(0, 0, 0, 0), Color(EqTheme.TEAL, 0.45 + 0.45 * sin(Time.get_ticks_msec() * 0.006)), 3, 11, 0), Rect2(-4, size.y - 58.0, size.x + 8, 60)); queue_redraw()
		if has_focus(): draw_style_box(HoloTheme.box(Color(0, 0, 0, 0), HoloTheme.TEAL_HI, 2, 11, 0), Rect2(-3, size.y - 57.0, size.x + 6, 58))
	func _draw() -> void:
		if sw.plain(): sync_go(); _draw_plain(); return
		if go != null: go.visible = false
		var f := EqStrings.font("cap"); var sz := EqTheme.fs(EqTheme.BAR_PX)
		var cy := size.y - KeySwitch._cy(compact); var c := Vector2(size.x * 0.5, cy)
		var rr := 38.0
		if coach:   # the coach points at the key: a pulsing teal ring
			draw_arc(c, rr + 14.0, 0, TAU, 48, Color(EqTheme.TEAL, 0.45 + 0.45 * sin(Time.get_ticks_msec() * 0.006)), 4.0)
			queue_redraw()
		var names := [EqStrings.T("KEY_DESIGN"), EqStrings.T("KEY_COMMISSION"), EqStrings.T("KEY_RUN")]
		for i in 3:
			var a := (i - 1) * DEG
			var lp := c + Vector2(sin(a), -cos(a)) * rr
			var on := i == pos
			draw_circle(lp, 5.5, Color("#0E1A18")); draw_circle(lp, 4.0, EqTheme.TEAL if on else EqTheme.TEAL.darkened(0.8))
			if on: draw_circle(lp, 8.0, Color(EqTheme.TEAL, 0.2))
			if i == next and not on:   # one more turn goes here: a pulsing amber ring
				draw_arc(lp, 9.0 + 2.0 * sin(Time.get_ticks_msec() * 0.008), 0, TAU, 20, Color(EqTheme.AMBER, 0.55 + 0.4 * sin(Time.get_ticks_msec() * 0.008)), 2.5); queue_redraw()
			var col := EqTheme.TEXT if on else EqTheme.BAR_DIM
			var tw := f.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			if i == 0: EqTheme.ds(self, f, Vector2(lp.x - 10.0 - tw, lp.y + sz * 0.35 + 4.0), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
			elif i == 1: EqTheme.ds(self, f, Vector2(lp.x - tw * 0.5, lp.y - 9.0), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
			else: EqTheme.ds(self, f, Vector2(lp.x + 10.0, lp.y + sz * 0.35 + 4.0), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
		if next_text != "":   # the caption under the right-hand labels: what one more turn does (16 px; the condensed caps when the words are wider than the room beside the key)
			var cx := c.x + 32.0; var cw := size.x - cx - 2.0
			var tk: String = EqStrings.T("KH_TURN") if EqStrings.T("KH_TURN") != "KH_TURN" else PaperStrings.t("KH_TURN")
			EqTheme.ds(self, f, Vector2(cx, size.y - (26.0 if CbLayout.phone else 20.0)), tk, HORIZONTAL_ALIGNMENT_LEFT, cw, sz, EqTheme.BAR_DIM)
			EqTheme.ds(self, f, Vector2(cx, size.y - (4.0 if CbLayout.phone else 3.0)), next_text, HORIZONTAL_ALIGNMENT_LEFT, cw, sz, EqTheme.AMBER)
		# escutcheon plate and the key
		draw_circle(c, 29.0, Color("#0B1413")); draw_circle(c, 27.0, EqTheme.ENAMEL_HI); draw_circle(c, 23.0, Color("#1A2B28"))
		draw_set_transform(c, angle, Vector2.ONE)
		draw_rect(Rect2(-5, -30, 10, 30), Color("#B7BFBB")); draw_rect(Rect2(-5, -30, 3, 30), Color("#E6ECE8"))   # steel blade pointing out
		draw_rect(Rect2(-5, -30, 10, 5), Color("#7C8581"))
		draw_circle(Vector2.ZERO, 18.0, EqTheme.BAKELITE); draw_circle(Vector2.ZERO, 18.0, Color(1, 1, 1, 0.08), false, 2.0)
		draw_rect(Rect2(-3, -17, 6, 17), EqTheme.TEAL)                                                          # the pointer
		draw_circle(Vector2.ZERO, 5.0, Color("#0E0B0A"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if has_focus(): draw_rect(Rect2(Vector2.ZERO, size), EqTheme.TEAL, false, 2.0)

## The rotary speed selector: ‖ 1× 4× 16×.
class SpeedDial extends Control:
	var sw: KeySwitch
	var pos := 0
	var enabled := false
	var angle := -1.2
	var compact := false
	var note := ""      ## a line under the dial: why the clock is stopped (design) and what starts it
	const ANG := [-1.3, -0.45, 0.45, 1.3]
	func _init() -> void:
		custom_minimum_size = Vector2(124, 96); mouse_filter = Control.MOUSE_FILTER_STOP; focus_mode = CbKit.focus_mode()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func _centre() -> Vector2: return Vector2(size.x * 0.5, size.y - KeySwitch._cy(compact))
	func _process(dt: float) -> void:
		if focus_mode != CbKit.focus_mode(): focus_mode = CbKit.focus_mode()
		if absf(angle - ANG[pos]) > 0.003:
			angle = move_toward(angle, ANG[pos], 8.0 * dt) if not CbSettings.reduced_motion else ANG[pos]
			queue_redraw()
	func _pick(p: Vector2) -> void:
		if sw.plain():
			if enabled: sw.speed_chosen.emit(clampi(int(p.x / (size.x / 4.0)), 0, 3))
			return
		var d := p - _centre()
		if d.length() < 20.0: sw.speed_chosen.emit((pos + 1) % 4); return
		var a := atan2(d.x, -d.y); var best := 0; var bd := 99.0
		for i in 4:
			if absf(a - ANG[i]) < bd: bd = absf(a - ANG[i]); best = i
		sw.speed_chosen.emit(best)
	func _gui_input(e: InputEvent) -> void:
		if e.is_action_pressed("ui_accept") and not (e is InputEventKey): sw.speed_chosen.emit((pos + 1) % 4); accept_event(); return   # pad A on the focused dial: the next speed (the pause bars after 16x)
		if EqGesture.emulated(e): accept_event(); return   # (as the key: a tap on the hub stepped the speed twice)
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT: _pick(e.position); accept_event()
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP: sw.speed_chosen.emit(mini(pos + 1, 3)); accept_event()
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: sw.speed_chosen.emit(maxi(pos - 1, 0)); accept_event()
		elif e is InputEventScreenTouch and e.pressed: _pick(e.position); accept_event()
		elif e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_RIGHT: sw.speed_chosen.emit(mini(pos + 1, 3)); accept_event()
			elif e.keycode == KEY_LEFT: sw.speed_chosen.emit(maxi(pos - 1, 0)); accept_event()
	func _draw_plain() -> void:   # four cells in a row, the one in use lit; the note over them; nothing at all while no clock can run
		if not enabled: return
		var w := size.x / 4.0; var y := size.y - 54.0; var f := HoloTheme.font(600)
		for i in 4:
			var r := Rect2(i * w + 2, y, w - 4, 52); var on := i == pos
			draw_style_box(HoloTheme.box(Color(EqTheme.TEAL, 0.28) if on else Color(1, 1, 1, 0.06), HoloTheme.TEAL_HI if on else Color(1, 1, 1, 0.0), 1, 8, 0), r)
			var tc := EqTheme.TEXT if on else EqTheme.BAR_DIM; var m := r.get_center()
			if i == 0: draw_rect(Rect2(m.x - 6, m.y - 8, 4, 16), tc); draw_rect(Rect2(m.x + 2, m.y - 8, 4, 16), tc)
			else: EqTheme.ds(self, f, Vector2(r.position.x, m.y + 7), EqStrings.T("SPEED_%d" % i), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, tc)
		if note != "": EqTheme.ds(self, EqStrings.font("cap"), Vector2(0, y * 0.5 + 6.0), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, EqTheme.fs(EqTheme.BAR_PX), EqTheme.AMBER)
		if has_focus(): draw_style_box(HoloTheme.box(Color(0, 0, 0, 0), HoloTheme.TEAL_HI, 2, 10, 0), Rect2(0, y - 2, size.x, 56))
	func _draw() -> void:
		if sw.plain(): _draw_plain(); return
		var f := EqStrings.font("cap"); var sz := EqTheme.fs(EqTheme.BAR_PX)
		var msz := EqTheme.fs(22)   # 0.13: the 1x 4x 16x marks read about 12 px at 1600x900 (scale 0.83); Look 3 type pass: 22 (the condensed caps read small)
		var c := _centre()
		var dim := 1.0 if enabled else 0.9
		for i in 4:
			var a: float = ANG[i]
			var lp := c + Vector2(sin(a), -cos(a)) * 30.0
			var on := i == pos
			draw_circle(lp, 3.5, EqTheme.TEAL if on else Color("#22332F"))
			var t := EqStrings.T("SPEED_%d" % i)
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, msz).x
			var tp := c + Vector2(sin(a), -cos(a)) * 41.0
			var tc := (EqTheme.TEXT if on else EqTheme.BAR_DIM) * Color(1, 1, 1, dim)
			if i == 0:   # the pause bars are drawn: no font has the glyph everywhere
				draw_rect(Rect2(tp.x - 5.0, tp.y - 6.0, 3.5, 12.0), tc); draw_rect(Rect2(tp.x + 1.5, tp.y - 6.0, 3.5, 12.0), tc)
			else: EqTheme.ds(self, f, Vector2(tp.x - tw * 0.5, tp.y + 4.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, msz, tc)
		draw_circle(c, 20.0, Color("#0B1413")); draw_circle(c, 18.0, EqTheme.BAKELITE)
		draw_circle(c, 18.0, Color(1, 1, 1, 0.1), false, 1.5)
		draw_set_transform(c, angle, Vector2.ONE)
		draw_rect(Rect2(-2.5, -17, 5, 12), EqTheme.TEAL * Color(1, 1, 1, dim))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if note != "": EqTheme.ds(self, f, Vector2(0, size.y - 3.0), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, EqTheme.fs(EqTheme.BAR_PX), EqTheme.AMBER)
		if has_focus(): draw_rect(Rect2(Vector2.ZERO, size), EqTheme.TEAL, false, 2.0)

## The coach points at the key (pulse until the step is done).
func set_coach(on: bool) -> void:
	if key != null and key.coach != on: key.coach = on; key.queue_redraw()
