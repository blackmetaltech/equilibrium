class_name EqTap
extends Node
## A finger tap on a key always presses it (first phone run of the onboarding: "cannot press Next", the game was stuck on the first card).
## The engine's Button gives up a press that is under way when the key loses the keyboard focus (BaseButton, NOTIFICATION_FOCUS_EXIT), when a list
## starts to scroll, or when the left-button copy of the finger never reaches it. A key that holds the focus, on a screen where anything else asks for the
## focus between finger down and finger up (the shell parks a dropped focus on its own keys), is then dead: down, up, nothing.
## This node watches the fingers before the GUI does. A finger that goes down on a key and lifts on the same key within the tap slop, while the key's own
## `pressed` did not fire for that tap, presses it here, once. A tap the engine handled is left alone (one tap, one action).
## Left alone on purpose: a drag (the list scroller's), a touch that only stops a gliding list, a dropdown, a key that reads its own input, a disabled or
## hidden key, a key under an open pop-up, and the onboarding card's keys (ui/eq_onboard_card.gd reads its fingers itself).
## Free of core (docs/TOUCH-LESSONS.md). Tests: scripts/onboard-test.sh.

static var rescued := 0     ## taps pressed here because the engine dropped them (tests, a device log)
var slop_dp := 8.0
var _held := {}             # finger index -> {b, at, fired, cb}

static func attach(app: Node) -> EqTap:
	var t := app.get_node_or_null("EqTap") as EqTap
	if t != null: return t
	t = EqTap.new(); t.name = "EqTap"; t.process_mode = Node.PROCESS_MODE_ALWAYS; app.add_child(t)
	return t

## The key a press at p would go to: the topmost control there, or the key it passes the press up to. Null under an open pop-up window.
static func button_at(vp: Viewport, p: Vector2) -> BaseButton:
	for w in vp.get_embedded_subwindows():
		if (w as Window).visible: return null
	var c := EqGesture.control_at(vp, p)
	while c != null:
		if c is BaseButton: return c as BaseButton
		if c.mouse_filter == Control.MOUSE_FILTER_STOP: return null
		c = c.get_parent() as Control
	return null

## A key this node may press: a plain one, shown and enabled, that does not read the finger itself.
static func plain(b) -> bool:
	if b == null or not is_instance_valid(b) or not (b is BaseButton): return false
	var k := b as BaseButton
	if not k.is_inside_tree() or not k.is_visible_in_tree() or k.disabled: return false
	if k is OptionButton or k is MenuButton or k.has_meta("own_drag") or k.has_meta("eq_act"): return false
	return not k.has_method("_gui_input") and k.gui_input.get_connections().is_empty()

func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch): return
	var t := e as InputEventScreenTouch
	if t.pressed:
		_drop(t.index)
		if EqTouchScroll.is_busy(): return   # a touch on a moving list only stops it
		var b := EqTap.button_at(get_viewport(), t.position)
		if not EqTap.plain(b): return
		var h := {"b": b, "at": t.position, "fired": false}
		h["cb"] = func() -> void: h["fired"] = true
		b.pressed.connect(h["cb"])
		_held[t.index] = h
	elif _held.has(t.index):
		var h: Dictionary = _held[t.index]
		_held.erase(t.index)
		if t.canceled: _unhook(h)
		else: _settle.call_deferred(h, t.position)   # after the GUI has had this lift: the key's own press, if it comes, comes first

func _drop(index: int) -> void:
	if _held.has(index): _unhook(_held[index]); _held.erase(index)

func _unhook(h: Dictionary) -> void:
	var b = h.get("b")
	if b != null and is_instance_valid(b) and (b as BaseButton).pressed.is_connected(h["cb"]): (b as BaseButton).pressed.disconnect(h["cb"])

func _settle(h: Dictionary, p: Vector2) -> void:
	_unhook(h)
	if bool(h["fired"]) or not is_inside_tree(): return
	var b = h.get("b")
	if not EqTap.plain(b) or EqTouchScroll.is_busy(): return
	if p.distance_to(h["at"]) > EqGesture.dp(slop_dp): return
	if EqTap.button_at(get_viewport(), p) != b: return
	EqTap.rescued += 1
	if OS.is_debug_build(): print("EQ_TAP pressed %s for the finger (the engine dropped the press)" % str((b as Node).get_path()))
	var k := b as BaseButton
	if k.toggle_mode: k.button_pressed = not k.button_pressed
	k.pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		for i in _held.keys(): _drop(i)
