class_name EqTouchScroll
extends CbTouchScroll
## Finger scrolling for the phone, the root fix for "touch vs scroll" (the core version is the first, 65-line one; this is the GIGAWATT one, a5b4ab7..afebe1c, adapted).
## core/ is a shared submodule, so the game replaces the core node with this one (main.gd `_eq_touch`); a request to take it into core is in the factory's board/core-requests.md.
## What it adds over the core node:
##  - a drag that starts on a button, a list row or a dropdown scrolls and NEVER presses it (the button's "press started inside" state is reset, and an
##    OptionButton's pop-up, which opens on touch-down, is closed again);
##  - kinetic scrolling (a flick glides and slows; a touch on a gliding list only stops it);
##  - fingers on a slider, a text field or a control marked "own_drag" work that control, not the list;
##  - every finger DRAG that starts on a scroll area is consumed, so the 3D camera under a panel never pans or rotates;
##  - the same code serves a left-button mouse drag while the touch layout is on (a phone layout on a desktop: tests, a touch laptop);
##  - `is_busy()` for rebuilds and sounds to hold off while a list is moving.

const SETTLE_MS := 350
const VEL_WINDOW_US := 100000
const STALE_US := 60000
const TAU := 0.36
const V_MAX := 9000.0
const V_MIN_START := 120.0
const V_STOP := 18.0
const V_TAP_STOPS := 250.0

static var _down := false
static var _down_ms := 0
static var _gliding := false
static var _last_end := -100000
## True while a finger scrolls a list, while it glides and for a moment after.
static func is_busy() -> bool:
	if _down and Time.get_ticks_msec() - _down_ms > 2500: _down = false
	return _down or _gliding or Time.get_ticks_msec() - _last_end < SETTLE_MS

static var modal: Node = null   ## a card that covers the whole screen (ui/eq_onboard_card.gd): only the lists inside it scroll while it is up

var _last := Vector2.ZERO
var _btn: BaseButton = null
var _pressing := false
var _axis := Vector2.ONE
var _samples: Array = []
var _vel := Vector2.ZERO
var _swallow := false
var scrolled_total := Vector2.ZERO   ## what the lists moved since the touch began (tests read it)

func _ready() -> void:
	super._ready()
	set_process(false)

func _added(n: Node) -> void:
	super._added(n)
	# A dropdown opens on touch-DOWN (OptionButton's action mode), and its open pop-up then eats the rest of the finger's events: the drag that was meant to scroll the page
	# never reaches it and the dropdown stays open. On touch screens dropdowns open on lift, like every other button.
	if n is OptionButton or n is MenuButton: (n as BaseButton).action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE

func _soften(n) -> void:
	if is_instance_valid(n) and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP and _in_scroll(n) and not n.has_meta("own_drag"): (n as Control).mouse_filter = Control.MOUSE_FILTER_PASS

func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var me := e as InputEventMouse
		if me.device == InputEvent.DEVICE_ID_EMULATION:   # a mouse event the engine made up from a touch: the touch itself drives scrolling
			if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				var mb := e as InputEventMouseButton
				if mb.pressed and _gliding and _vel.length() > V_TAP_STOPS: _swallow = true
				if _swallow: get_viewport().set_input_as_handled()
				if not mb.pressed and _swallow and not _pressing: _swallow = false
			return
		if not CbLayout.touch: return
		if e is InputEventMouseButton:
			var mb := e as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: _stop_glide(); return
			if mb.button_index != MOUSE_BUTTON_LEFT or mb.position.x < -1000.0: return   # (the synthetic let-go at -9999 that cancels a press)
			if mb.pressed:
				var stop_tap := _gliding and _vel.length() > V_TAP_STOPS
				_begin(mb.position)
				if stop_tap and not _cands.is_empty(): _swallow = true; get_viewport().set_input_as_handled()
			else:
				var sw := _swallow
				_end(mb.position)
				if sw: get_viewport().set_input_as_handled()
		elif e is InputEventMouseMotion and _pressing and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
			_move((e as InputEventMouseMotion).position)
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.index != 0:   # a second finger arrived (pinch and twist are the world's)
			if t.pressed: _cancel()
			return
		if t.pressed: _begin(t.position)
		else: _end(t.position)   # (press and lift are not consumed: taps still reach the world and the sheets that read them)
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == 0 and _pressing: _move(d.position); get_viewport().set_input_as_handled()

func _begin(p: Vector2) -> void:
	if OS.has_feature("debug") and OS.has_environment("CB_TAPLOG"): print("TAP ", p, " top=", _top_at(p))
	_stop_glide(); _down = false; EqGesture.scroll_holds = false
	_cands.clear(); _btn = null; _dragging = false; _pressing = false; _start = p; _last = p; _acc = Vector2.ZERO; scrolled_total = Vector2.ZERO
	_samples = [[Time.get_ticks_usec(), p]]
	var hit: Array = []
	for s in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := s as ScrollContainer
		if modal != null and is_instance_valid(modal) and modal.is_inside_tree() and not modal.is_ancestor_of(sc): continue   # an onboarding card is up: the lists under it are not the finger's (a drag over Next scrolled the title's list and let the key go)
		if sc.is_visible_in_tree() and sc.get_global_rect().has_point(p) and not _covered(sc, p):
			var depth := 0; var q: Node = sc
			while q != null: depth += 1; q = q.get_parent()
			hit.append([depth, sc])
	hit.sort_custom(func(a, b): return a[0] > b[0])
	for h in hit: _cands.append(h[1])
	if _cands.is_empty(): return
	var top := _cands[0] as ScrollContainer
	for ty in ["Slider", "SpinBox", "LineEdit", "TextEdit"]:   # a finger on these works the control
		for c in top.find_children("*", ty, true, false):
			if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p): _cands.clear(); return
	for c in top.find_children("*", "Control", true, false):
		if c.has_meta("own_drag") and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p): _cands.clear(); return
	for bt in top.find_children("*", "BaseButton", true, false):
		var c := bt as Control
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p): _btn = bt as BaseButton; break
	_pressing = true; EqGesture.scroll_holds = true   # (a press that falls through a pass-through panel to the 3D view is still the list's finger)

func _move(p: Vector2) -> void:
	if _cands.is_empty(): return
	var now := Time.get_ticks_usec(); _down_ms = Time.get_ticks_msec()
	_samples.append([now, p])
	while _samples.size() > 2 and now - int(_samples[0][0]) > VEL_WINDOW_US: _samples.pop_front()
	if not _dragging:
		if p.distance_to(_start) < THRESH: return
		_start_drag(p)
	var delta := p - _last; _last = p
	scrolled_total += _scroll_by(-delta * _axis)
	get_viewport().set_input_as_handled()

## The finger has gone far enough: this touch is a scroll, not a tap.
func _start_drag(p: Vector2) -> void:
	_dragging = true; _down = true; _down_ms = Time.get_ticks_msec()
	var d := (p - _start).abs()
	_axis = Vector2(0, 1) if d.y > d.x * 1.6 else (Vector2(1, 0) if d.x > d.y * 1.6 else Vector2.ONE)
	_last = _start
	if is_instance_valid(_btn):
		# BaseButton keeps "press started inside" until mouse MOTION clears it, so a release elsewhere still fires `pressed`. Disabling it resets that for sure.
		if not _btn.disabled: _btn.disabled = true; _btn.disabled = false
		if _btn is OptionButton: (_btn as OptionButton).get_popup().hide()   # a dropdown opens on touch-down: close it again
		elif _btn is MenuButton: (_btn as MenuButton).get_popup().hide()
		var rel := InputEventMouseButton.new(); rel.button_index = MOUSE_BUTTON_LEFT; rel.pressed = false; rel.position = Vector2(-9999, -9999); rel.global_position = rel.position
		Input.parse_input_event(rel)
	_btn = null

func _end(p: Vector2) -> void:
	var was_swallow := _swallow; _swallow = false
	_down = false
	EqGesture.scroll_holds = false
	if not _pressing: _cands.clear(); return
	_pressing = false
	var now := Time.get_ticks_usec()
	if not _dragging and not was_swallow and p.distance_to(_start) >= THRESH: _start_drag(p)   # a fast flick whose events were batched
	if _dragging:
		var delta := p - _last; _last = p
		if delta != Vector2.ZERO: scrolled_total += _scroll_by(-delta * _axis)
		_samples.append([now, p])
		_vel = _release_velocity(now) * _axis
		_dragging = false
		if _vel.length() >= V_MIN_START: _gliding = true; set_process(true)
		else: _vel = Vector2.ZERO; _cands.clear()
		_last_end = Time.get_ticks_msec()
	else:
		_cands.clear()
	if was_swallow: _last_end = Time.get_ticks_msec()

func _cancel() -> void:
	if _dragging or _pressing: _last_end = Time.get_ticks_msec()
	_stop_glide(); _cands.clear(); _dragging = false; _pressing = false; _down = false; EqGesture.scroll_holds = false

func _release_velocity(now: int) -> Vector2:
	if _samples.size() < 2: return Vector2.ZERO
	var last: Array = _samples[_samples.size() - 1]
	var first: Array = _samples[0]
	for s in _samples:
		if now - int(s[0]) <= VEL_WINDOW_US: first = s; break
	var dt := float(int(last[0]) - int(first[0])) / 1000000.0
	var prev: Array = _samples[_samples.size() - 2]
	if (last[1] as Vector2).distance_to(prev[1]) < 1.0 and int(last[0]) - int(prev[0]) > STALE_US: return Vector2.ZERO   # the finger rested: no fling
	if dt < 0.008: dt = 0.008
	return (-((last[1] as Vector2) - (first[1] as Vector2)) / dt).limit_length(V_MAX)

## Scroll the innermost list under the finger that can still move that way; what it cannot take goes to the next one out. Returns the distance moved.
func _scroll_by(d: Vector2) -> Vector2:
	_acc += d
	var want := Vector2(int(_acc.x), int(_acc.y))
	_acc -= want
	var done := Vector2.ZERO
	if want.y != 0.0:
		var left := int(want.y)
		for sc in _cands:
			if left == 0: break
			if not is_instance_valid(sc) or not (sc as ScrollContainer).is_visible_in_tree() or (sc as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED: continue
			var moved := _push(sc, true, left); left -= moved; done.y += moved
	if want.x != 0.0:
		var left := int(want.x)
		for sc in _cands:
			if left == 0: break
			if not is_instance_valid(sc) or not (sc as ScrollContainer).is_visible_in_tree() or (sc as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED: continue
			var moved := _push(sc, false, left); left -= moved; done.x += moved
	return done

func _push(sc: ScrollContainer, vertical: bool, delta: int) -> int:
	var bar: ScrollBar = sc.get_v_scroll_bar() if vertical else sc.get_h_scroll_bar()
	var room := int(maxf(0.0, bar.max_value - bar.page))
	var cur := sc.scroll_vertical if vertical else sc.scroll_horizontal
	var nxt := clampi(cur + delta, 0, room)
	if nxt == cur: return 0
	if vertical: sc.scroll_vertical = nxt
	else: sc.scroll_horizontal = nxt
	return nxt - cur

func _process(dt: float) -> void:
	if not _gliding: set_process(false); return
	dt = minf(dt, 0.05)
	var k := exp(-dt / TAU)
	var step := _vel * TAU * (1.0 - k)   # the exact integral of a decaying speed over this frame: frame-rate independent
	_vel *= k
	var moved := _scroll_by(step)
	if moved.y == 0.0 and absf(step.y) >= 1.0: _vel.y = 0.0
	if moved.x == 0.0 and absf(step.x) >= 1.0: _vel.x = 0.0
	if _vel.length() < V_STOP: _stop_glide()

func _stop_glide() -> void:
	if not _gliding: return
	_gliding = false; _vel = Vector2.ZERO; _acc = Vector2.ZERO; set_process(false)
	if not _pressing: _cands.clear()
	_last_end = Time.get_ticks_msec()
