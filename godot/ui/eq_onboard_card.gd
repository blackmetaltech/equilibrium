class_name EqOnboardCard
extends CanvasLayer
## One onboarding card over the game (ui/eq_onboard.gd): pages with Skip, Back and Next, laid out inside the phone's safe area.
## A page may point at a piece of the screen (`find`: node names): the card then sits beside it, the scrim over the game has a hole there with a teal ring,
## and the pieces of the earlier pages stay half lit, so a screen is shown one piece at a time instead of all at once.
## Nothing under the card can be touched while it is up. Esc and Android Back skip; Enter, Space and pad A press the key in focus.
## The keys are pressed HERE, from `_input`, not by the engine's Button (first phone run: the card was up and Next could not be pressed, the game was stuck).
## A finger (any finger, not only the first one down), its left-button copy or a mouse that goes down on a key and lifts on it presses it, once a tap. So a
## key works whether or not it still holds the focus when the finger lifts (the engine drops a press whose key lost the focus), whether or not the finger has
## a mouse copy, and whatever the list scroller does with the copy. The Button under it only draws.
## Free of core: it asks its owner for the safe rectangle (`safe_fn`) and for a named, visible control (`find_fn`).
signal finished(skipped: bool)

const PAD := 12.0
const GLASS := Color("#0B1A21")

var kind := ""
var pages: Array = []
var index := 0
var done := false
var touch := false
var phone := false
var safe_fn := Callable()
var find_fn := Callable()
var host: Control
var scrim: Scrim
var panel: PanelContainer
var kicker: Label
var title: Label
var scroll: ScrollContainer
var body: VBoxContainer
var count: Label
var skip_btn: Button
var back_btn: Button
var next_btn: Button
var target := Rect2()     ## the piece of the screen this page points at (empty: none)
var _settle := 0
var _body_h := -1.0
var _t := 0.0
var _font_log: Array = []   ## every text size set on this card (a test reads it against the floor)
var _fingers := {}          # finger index -> [key, where it went down]
var _mouse_key = null       # the key the left button (a mouse, or a finger's copy) went down on
var _mouse_at := Vector2.ZERO
var _spent := false         # this tap has pressed its key: its other copy (the touch after the mouse copy) presses nothing
var taps := 0               ## keys pressed (tests)

class Scrim extends Control:
	var dark := 0.8
	var hole := Rect2()
	var seen: Array = []
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_dt: float) -> void: if hole.has_area(): queue_redraw()
	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		var xs: Array = [0.0, size.x]; var ys: Array = [0.0, size.y]
		var rs: Array = []
		for r in seen + ([hole] if hole.has_area() else []):
			var c: Rect2 = (r as Rect2).intersection(full)
			if not c.has_area(): continue
			rs.append(c); xs.append(roundf(c.position.x)); xs.append(roundf(c.end.x)); ys.append(roundf(c.position.y)); ys.append(roundf(c.end.y))
		xs.sort(); ys.sort()
		var col := Color(0.01, 0.03, 0.04)
		for i in xs.size() - 1:
			for j in ys.size() - 1:
				var cell := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
				if cell.size.x < 0.5 or cell.size.y < 0.5: continue
				var a := dark; var mid := cell.get_center()
				if hole.has_area() and hole.has_point(mid): a = 0.0
				else:
					for r in seen:
						if (r as Rect2).has_point(mid): a = dark * 0.5; break
				if a > 0.0: draw_rect(cell, Color(col, a))
		if hole.has_area():
			var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
			draw_rect(hole.grow(3.0), Color(0.54, 0.95, 0.91, 0.55 + 0.45 * k), false, 3.0)

func _init() -> void:
	layer = 100; name = "EqOnboardCard"

func _ready() -> void:
	add_to_group("bm_back_modal")   # BM.GROUP_BACK: Android Back comes here first (bm_back below)
	EqTouchScroll.modal = self
	host = Control.new(); host.name = "Host"; host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); host.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(host)
	scrim = Scrim.new(); scrim.name = "Scrim"; scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); host.add_child(scrim)
	panel = PanelContainer.new(); panel.name = "Panel"; panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", HoloTheme.box(Color(GLASS, 0.97), Color(HoloTheme.TEAL, 0.55), 1, 14, 18)); host.add_child(panel)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); panel.add_child(vb)
	kicker = _label("", 16, HoloTheme.TEAL_HI, 700); kicker.name = "Kicker"; kicker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(kicker)
	title = _label("", 28, HoloTheme.INK, 700); title.name = "Title"; title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(title)
	scroll = ScrollContainer.new(); scroll.name = "Scroll"; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb.add_child(scroll)
	body = VBoxContainer.new(); body.name = "Body"; body.add_theme_constant_override("separation", 10); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(body)
	var foot := HBoxContainer.new(); foot.name = "Foot"; foot.add_theme_constant_override("separation", 10); vb.add_child(foot)
	skip_btn = _button("Skip", ""); skip_btn.name = "Skip"; _wire(skip_btn, skip); foot.add_child(skip_btn)
	count = _label("", 16, HoloTheme.MUTED, 500); count.name = "Count"; count.size_flags_horizontal = Control.SIZE_EXPAND_FILL; count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER; foot.add_child(count)
	back_btn = _button("Back", ""); back_btn.name = "Back"; _wire(back_btn, back); foot.add_child(back_btn)
	next_btn = _button("Next", "go"); next_btn.name = "Next"; _wire(next_btn, next); foot.add_child(next_btn)
	get_viewport().size_changed.connect(_resettle)
	show_page(index)

func _label(text: String, size: int, col: Color, weight: int) -> Label:
	var l := HoloTheme.label(text, size, col, weight); _font_log.append(HoloTheme.fs(size)); return l

func _button(text: String, style: String) -> Button:
	var b := HoloTheme.button(text, style, 18); _font_log.append(HoloTheme.fs(18))
	b.custom_minimum_size = Vector2(118.0, tap())   # a 48 dp target on a phone, wide enough for a thumb
	return b

## What a key does. It is called from `_input` (below), never from the Button's own `pressed`.
func _wire(b: Button, act: Callable) -> void: b.set_meta("eq_act", act)

## The key of this card at p (the root viewport's logical pixels, as `_input` gets them), or null.
func key_at(p: Vector2) -> Button:
	if panel == null or not panel.get_global_rect().has_point(p): return null
	for k in [skip_btn, back_btn, next_btn] + body.find_children("*", "Button", true, false):
		var b := k as Button
		if not b.has_meta("eq_act") or not b.is_visible_in_tree() or b.disabled or not b.get_global_rect().has_point(p): continue
		if scroll.is_ancestor_of(b) and not scroll.get_global_rect().has_point(p): continue   # scrolled out of the page
		return b
	return null

## A finger or the button lifted at p; it went down on `k` at `from`.
func _lift(k, from: Vector2, p: Vector2) -> void:
	if _spent or done or k == null or not is_instance_valid(k): return
	var b := k as Button
	if not b.is_visible_in_tree() or b.disabled or not b.has_meta("eq_act"): return
	var slop := EqGesture.dp(8.0)
	if not b.get_global_rect().grow(slop).has_point(p): return
	if scroll.is_ancestor_of(b) and (p.distance_to(from) > slop or EqTouchScroll.is_busy()): return   # the page was dragged, not a key tapped
	_spent = true; taps += 1
	(b.get_meta("eq_act") as Callable).call()

## The smallest side of a key: 48 dp on a phone (62.4 logical px in the phone layout), 44 px with a mouse.
func tap() -> float: return 62.4 if (phone or touch) else 44.0

func _resettle() -> void: _settle = 6

func show_page(i: int) -> void:
	if pages.is_empty() or host == null: return
	index = clampi(i, 0, pages.size() - 1)
	var p: Dictionary = pages[index]
	kicker.text = str(p.get("kicker", "")); kicker.visible = kicker.text != ""
	title.text = str(p.get("title", ""))
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	var text := str(p.get("body", ""))
	var extra := str(p.get("touch" if touch else "mouse", ""))
	if extra != "": text = (text + "\n\n" + extra) if text != "" else extra
	if text != "": body.add_child(_para(text, HoloTheme.INK, 400))
	for r in p.get("rows", []):
		var row := VBoxContainer.new(); row.add_theme_constant_override("separation", 1); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_para(str(r[0]), HoloTheme.TEAL_HI, 700)); row.add_child(_para(str(r[1]), HoloTheme.INK, 400)); body.add_child(row)
	var acts: Array = p.get("actions", [])
	var grid := GridContainer.new(); grid.name = "Actions"; grid.columns = 2 if acts.size() > 3 and safe_rect().size.x >= 700.0 else 1   # a landscape phone is 540 px high: two columns, no scrolling
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not acts.is_empty(): body.add_child(grid)
	else: grid.free()
	for a in acts:
		var b := _button(str(a[0]), ""); b.name = "Act_" + str(a[2]) if a.size() > 2 else b.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var act: Callable = a[1]
		_wire(b, func(): act.call())
		grid.add_child(b)
	var last := index == pages.size() - 1
	back_btn.visible = index > 0
	skip_btn.visible = not last and pages.size() > 1
	next_btn.text = str(p.get("next", "Done" if last else "Next"))
	count.text = "%d / %d" % [index + 1, pages.size()] if pages.size() > 1 else ""
	scroll.scroll_vertical = 0
	_resettle(); _layout()
	if next_btn.is_inside_tree(): next_btn.grab_focus.call_deferred()

func _para(text: String, col: Color, weight: int) -> Label:
	var l := _label(text, 19, col, weight); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func next() -> void:
	if done: return
	if index >= pages.size() - 1: close(false)
	else: show_page(index + 1)
func back() -> void:
	if not done and index > 0: show_page(index - 1)
func skip() -> void: close(true)
func bm_back() -> void: skip()

func close(skipped: bool) -> void:
	if done: return
	done = true
	if EqTouchScroll.modal == self: EqTouchScroll.modal = null
	finished.emit(skipped)
	queue_free()

func _exit_tree() -> void:
	if EqTouchScroll.modal == self: EqTouchScroll.modal = null

func _input(e: InputEvent) -> void:
	if done or host == null: return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_spent = false
			var k := key_at(t.position)
			if k != null: _fingers[t.index] = [k, t.position]
			else: _fingers.erase(t.index)
		elif _fingers.has(t.index):
			var f: Array = _fingers[t.index]; _fingers.erase(t.index)
			if not t.canceled: _lift(f[0], f[1], t.position)
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed: _spent = false; _mouse_key = key_at(mb.position); _mouse_at = mb.position
		else:
			var k = _mouse_key; _mouse_key = null
			_lift(k, _mouse_at, mb.position)
		return
	if e.is_action_pressed("ui_accept") and not e.is_echo():   # Enter, Space, pad A: the key in focus, or Next when the focus was taken off the card
		var fo := get_viewport().gui_get_focus_owner()
		var k: Button = fo as Button if fo is Button and (fo as Button).has_meta("eq_act") and panel.is_ancestor_of(fo) else next_btn
		get_viewport().set_input_as_handled()
		if k.is_visible_in_tree() and not k.disabled: taps += 1; (k.get_meta("eq_act") as Callable).call()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).keycode:
			KEY_ESCAPE: get_viewport().set_input_as_handled(); skip()
			KEY_PAGEDOWN: get_viewport().set_input_as_handled(); next()
			KEY_PAGEUP: get_viewport().set_input_as_handled(); back()
	elif e is InputEventJoypadButton and e.pressed and (e as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled(); skip()

func _process(dt: float) -> void:
	if done or host == null: return
	_t += dt
	if _settle > 0: _settle -= 1; _layout()
	elif _t >= 0.25: _t = 0.0; _layout()   # the safe area can arrive late and a phone can be turned over; a pointed-at panel can move

## The rectangle a card may use: the owner's safe rectangle, or the whole view.
func safe_rect() -> Rect2:
	var view := host.get_viewport_rect() if host != null else Rect2(0, 0, 1920, 1080)
	var s: Rect2 = safe_fn.call() if safe_fn.is_valid() else view
	s = s.intersection(view) if s.has_area() else view
	return s.grow(-PAD) if s.size.x > 4.0 * PAD and s.size.y > 4.0 * PAD else s

func _rect_of(names: Array) -> Rect2:
	if names.is_empty() or not find_fn.is_valid(): return Rect2()
	var c = find_fn.call(names)
	return (c as Control).get_global_rect().grow(6.0) if c is Control and is_instance_valid(c) else Rect2()

func _layout() -> void:
	if host == null or pages.is_empty(): return
	var p: Dictionary = pages[index]
	var safe := safe_rect()
	target = _rect_of(p.get("find", []))
	var seen: Array = []
	for i in index:
		var r := _rect_of((pages[i] as Dictionary).get("find", []))
		if r.has_area(): seen.append(r)
	scrim.hole = target; scrim.seen = seen
	scrim.dark = 0.93 if kind == "intro" else (0.3 if bool(p.get("light", false)) else 0.8)
	scrim.queue_redraw()
	var w := minf(safe.size.x, 540.0 if target.has_area() or bool(p.get("light", false)) else (680.0 if phone else 720.0))
	var sb := panel.get_theme_stylebox("panel")
	var inner := w - sb.get_minimum_size().x
	title.custom_minimum_size.x = inner; kicker.custom_minimum_size.x = inner; body.custom_minimum_size.x = inner
	scroll.custom_minimum_size = Vector2(inner, 0.0)
	var chrome_h := panel.get_combined_minimum_size().y   # everything but the body
	var body_h := body.get_combined_minimum_size().y
	var want_h := clampf(body_h, 0.0, maxf(60.0, safe.size.y - chrome_h))
	if absf(want_h - _body_h) > 0.5: _body_h = want_h; _settle = maxi(_settle, 3)   # a label wrapped again after its width settled: lay out until the height stands still
	scroll.custom_minimum_size.y = want_h
	panel.size = Vector2(w, 0.0); panel.reset_size()
	var sz := Vector2(maxf(w, panel.size.x), minf(panel.size.y, safe.size.y)); panel.size = sz
	panel.position = place(safe, sz, target, bool(p.get("light", false)))
	var fo := get_viewport().gui_get_focus_owner()   # keys and the pad stay on the card: a key of the HUD under it that asked for the focus (the brief's Begin) does not keep it
	if (fo == null or not panel.is_ancestor_of(fo)) and next_btn.is_inside_tree(): next_btn.grab_focus()

## Where a card of size `sz` goes inside `safe`: beside `t` on the side with the most room (never over it when a side has the room), centred with no target, and at the
## bottom for a page about the scene itself.
static func place(safe: Rect2, sz: Vector2, t: Rect2, low := false) -> Vector2:
	var centre := safe.position + (safe.size - sz) * 0.5
	if not t.has_area():
		return Vector2(centre.x, safe.end.y - sz.y) if low else centre
	var g := 14.0
	var room := {"r": safe.end.x - t.end.x - g, "l": t.position.x - safe.position.x - g, "b": safe.end.y - t.end.y - g, "t": t.position.y - safe.position.y - g}
	var need := {"r": sz.x, "l": sz.x, "b": sz.y, "t": sz.y}
	var best := ""; var best_v := -INF
	for k in ["b", "t", "r", "l"]:
		var v: float = float(room[k]) - float(need[k])
		if v > best_v: best_v = v; best = k
	var at := centre
	var along_x := clampf(t.get_center().x - sz.x * 0.5, safe.position.x, maxf(safe.position.x, safe.end.x - sz.x))
	var along_y := clampf(t.get_center().y - sz.y * 0.5, safe.position.y, maxf(safe.position.y, safe.end.y - sz.y))
	match best:
		"r": at = Vector2(t.end.x + g, along_y)
		"l": at = Vector2(t.position.x - g - sz.x, along_y)
		"b": at = Vector2(along_x, t.end.y + g)
		"t": at = Vector2(along_x, t.position.y - g - sz.y)
	return Vector2(clampf(at.x, safe.position.x, maxf(safe.position.x, safe.end.x - sz.x)), clampf(at.y, safe.position.y, maxf(safe.position.y, safe.end.y - sz.y)))
