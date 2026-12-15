class_name EqSafe
## The safe area on a phone, checked by the game (bug 202: "the whole UI is shifted to the right and cut off" on a real phone).
## The shell (core) insets the UI root by `app.inset` (left, top, right, bottom, in interface pixels). This file works the same
## insets out a second time from what Android reports, with the cases a phone really produces, and repairs the root when the two
## disagree in a way that puts the interface off the screen. It names no core class, so tests/safe_area_test.gd runs without core.
##
## What Godot 4.7 returns on Android (platform/android/java/.../GodotIO.java getDisplaySafeArea, Godot.kt):
## - a rectangle in window pixels: (inset left, inset top, width - left - right, height - top - bottom);
## - (0, 0, 0, 0) until the window has its insets (the first frames of a launch);
## - the rectangle of the OTHER orientation while the phone turns (a portrait rectangle in a landscape window);
## - no resize signal when a landscape phone is turned over: only the rectangle moves.
## A formula that trusts the rectangle (right = window width - rect end) turns the second and third case into a huge or a negative
## inset: the root is then wider than the screen or starts far from its left edge.

const CORNER := Vector4(14.0, 6.0, 14.0, 8.0)   ## rounded screen corners on a phone (the shell's own minimum)
const MAX_FRAC := 0.3                           ## no notch or bar takes more than this share of a side

## The insets for a window of `win` pixels that shows `view` interface pixels, from the safe rectangle `safe` (window pixels).
## A rectangle that cannot be this window's (empty, outside the window, of the other orientation, under half the window) counts as
## "not known": the result is then `corner` alone.
static func margins(win: Vector2, view: Vector2, safe: Rect2, corner := Vector4.ZERO) -> Vector4:
	if win.x < 1.0 or win.y < 1.0 or view.x < 1.0 or view.y < 1.0: return corner
	if not usable(win, safe): return corner
	var k := win / view   # window pixels in one interface pixel
	var v := Vector4(safe.position.x / k.x, safe.position.y / k.y, (win.x - safe.end.x) / k.x, (win.y - safe.end.y) / k.y)
	return Vector4(maxf(maxf(0.0, v.x), corner.x), maxf(maxf(0.0, v.y), corner.y), maxf(maxf(0.0, v.z), corner.z), maxf(maxf(0.0, v.w), corner.w))

## Is `safe` a safe rectangle of a window `win` pixels large?
static func usable(win: Vector2, safe: Rect2) -> bool:
	if safe.size.x <= 0.0 or safe.size.y <= 0.0: return false
	if safe.position.x < -1.0 or safe.position.y < -1.0 or safe.end.x > win.x + 1.0 or safe.end.y > win.y + 1.0: return false
	if safe.size.x < win.x * (1.0 - 2.0 * MAX_FRAC) or safe.size.y < win.y * (1.0 - 2.0 * MAX_FRAC): return false
	return true

## Is `v` an inset a screen of `view` interface pixels can have?
static func sane(v: Vector4, view: Vector2) -> bool:
	for i in 4:
		var lim := (view.x if i % 2 == 0 else view.y) * MAX_FRAC
		if is_nan(v[i]) or is_inf(v[i]) or v[i] < -0.5 or v[i] > lim: return false
	return true

## The shell's insets `core`, repaired against `want` (margins() of this window): an inset the screen cannot have is replaced, and
## a side that leaves the interface under a notch or a bar is raised. A sane, larger inset of the shell is kept.
static func repair(core: Vector4, want: Vector4, view: Vector2) -> Vector4:
	if not sane(core, view): return want
	return Vector4(maxf(core.x, want.x), maxf(core.y, want.y), maxf(core.z, want.z), maxf(core.w, want.w))

## The rectangle the root has to fill: the visible rectangle less the insets.
static func room(visible: Rect2, v: Vector4) -> Rect2:
	return Rect2(visible.position + Vector2(v.x, v.y), (visible.size - Vector2(v.x + v.z, v.y + v.w)).max(Vector2.ONE))

## What the device says right now: {win, safe, known}. EQ_SAFE_AREA="left,top,right,bottom" (window pixels) imitates a phone's
## answer on a desktop; EQ_SAFE_RECT="x,y,w,h" imitates a raw rectangle (a stale or an empty one). `known` is false on a desktop.
static func device() -> Dictionary:
	var win := Vector2(DisplayServer.window_get_size())
	var fake := OS.get_environment("EQ_SAFE_AREA").split_floats(",", false)
	if fake.size() == 4: return {"win": win, "safe": Rect2(fake[0], fake[1], win.x - fake[0] - fake[2], win.y - fake[1] - fake[3]), "known": true}
	var raw := OS.get_environment("EQ_SAFE_RECT").split_floats(",", false)
	if raw.size() == 4: return {"win": win, "safe": Rect2(raw[0], raw[1], raw[2], raw[3]), "known": true}
	if OS.has_feature("android") or OS.has_feature("ios"): return {"win": win, "safe": Rect2(DisplayServer.get_display_safe_area()), "known": true}
	return {"win": win, "safe": Rect2(Vector2.ZERO, win), "known": false}

static var last_line := ""   ## the last report (tests, the on-screen note)
static var fixes := 0        ## how many times the root was repaired
static var quiet := false    ## tests: no EQ_SAFE lines

## Check `app.root` and `app.inset` against the window and repair them. True when something was changed (the caller lays out again).
## Does nothing where the device says nothing (a desktop, a headless flow with CB_INSET): the shell's insets stand there.
static func fit(app: Node, mobile: bool) -> bool:
	var d := device()
	if not bool(d.known): return false
	return fit_with(app, d.win, d.safe, mobile)

static func fit_with(app: Node, win: Vector2, safe: Rect2, mobile: bool) -> bool:
	var root := app.get("root") as Control
	if root == null or not root.is_inside_tree(): return false
	var visible := root.get_viewport().get_visible_rect()
	var view := visible.size
	if view.x < 1.0 or view.y < 1.0 or win.x < 1.0 or win.y < 1.0: return false
	var core: Vector4 = app.get("inset") if typeof(app.get("inset")) == TYPE_VECTOR4 else Vector4.ZERO
	var want := margins(win, view, safe, CORNER if mobile else Vector4.ZERO)
	var v := repair(core, want, view)
	var target := room(visible, v)
	var have := root.get_global_rect()
	var off := have.position.distance_to(target.position) > 1.0 or have.size.distance_to(target.size) > 1.0
	var line := "EQ_SAFE win=%s view=%s safe=%s usable=%s shell=%s want=%s root=%s" % [str(Vector2i(win)), str(view.round()), str(Rect2i(safe)), str(usable(win, safe)), str(core.round()), str(want.round()), str(Rect2i(have))]
	if not off and v.is_equal_approx(core):
		if line != last_line:
			last_line = line
			if not quiet: print(line)
		return false
	app.set("inset", v)
	var par := root.get_parent() as Control
	var box := par.get_global_rect() if par != null else visible   # the root is anchored to its parent (the whole viewport in the shell)
	root.anchor_left = 0.0; root.anchor_top = 0.0; root.anchor_right = 1.0; root.anchor_bottom = 1.0
	root.offset_left = target.position.x - box.position.x; root.offset_top = target.position.y - box.position.y
	root.offset_right = target.end.x - box.end.x; root.offset_bottom = target.end.y - box.end.y
	fixes += 1
	line += " FIXED inset=%s root=%s" % [str(v.round()), str(Rect2i(target))]
	if line != last_line:
		last_line = line
		if not quiet: print(line)
	return true
