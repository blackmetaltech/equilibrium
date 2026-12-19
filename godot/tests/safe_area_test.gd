extends SceneTree
## Bug 202: "the whole UI is shifted to the right and cut off" on a phone. EqSafe (ui/eq_safe.gd) on imitated phones: window sizes, aspect ratios, UI scales
## and the safe rectangles Android really answers (a hole left or right, bars, nothing yet, the other orientation's rectangle), and a shell root that is
## off the screen. Needs neither core nor the engine sidecar:  godot --headless --path godot -s tests/safe_area_test.gd   (prints SAFE-AREA OK n, exit 1 on a failure)
const S := preload("res://ui/eq_safe.gd")

class FakeApp extends Node:
	var root: Control
	var inset := Vector4.ZERO

var _n := 0
var _bad := 0
func check(ok: bool, what: String) -> void:
	_n += 1
	if not ok: _bad += 1; print("FAIL: " + what)

## The shell's formula as GIGAWATT wrote it (main.gd _apply_safe_area) without the sanity this file is about: it trusts the rectangle.
func naive(win: Vector2, view: Vector2, sa: Rect2) -> Vector4:
	var k := win.x / view.x
	return Vector4(sa.position.x / k, sa.position.y / k, (win.x - sa.end.x) / k, (win.y - sa.end.y) / k)

func put(app: FakeApp, v: Vector4) -> void:
	app.inset = v
	app.root.set_anchors_preset(Control.PRESET_FULL_RECT)
	app.root.offset_left = v.x; app.root.offset_top = v.y; app.root.offset_right = -v.z; app.root.offset_bottom = -v.w

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	S.quiet = true
	# ---- margins(): the pure sum --------------------------------------------------------------------------------------------------------------
	var C := S.CORNER
	# phones and tablets: [name, window, ui scale, insets in window px (l, t, r, b)]
	var devices := [
		["Pixel 9a landscape, hole left", Vector2(2424, 1080), 2.0, Vector4(152, 0, 0, 0)],
		["Pixel 9a landscape turned over, hole right", Vector2(2424, 1080), 2.0, Vector4(0, 0, 152, 0)],
		["20:9 landscape 2400x1080, hole left, 3-button bar right", Vector2(2400, 1080), 2.0, Vector4(120, 0, 126, 0)],
		["21:9 landscape 2520x1080", Vector2(2520, 1080), 2.0, Vector4(96, 0, 0, 63)],
		["QHD 3120x1440, scale 2.667", Vector2(3120, 1440), 1440.0 / 540.0, Vector4(170, 0, 0, 0)],
		["720p 1600x720", Vector2(1600, 720), 720.0 / 540.0, Vector4(80, 0, 0, 0)],
		["16:9 landscape 1920x1080, no notch", Vector2(1920, 1080), 2.0, Vector4.ZERO],
		["portrait 1080x2400, status bar and gesture bar", Vector2(1080, 2400), 2.0, Vector4(0, 96, 0, 48)],
		["tablet 2560x1600", Vector2(2560, 1600), 1.6, Vector4(0, 48, 0, 48)],
		["4:3 tablet 2048x1536", Vector2(2048, 1536), 1.5, Vector4.ZERO],
	]
	for d in devices:
		var win: Vector2 = d[1]; var k: float = d[2]; var ins: Vector4 = d[3]; var view := win / k
		var safe := Rect2(ins.x, ins.y, win.x - ins.x - ins.z, win.y - ins.y - ins.w)
		var m := S.margins(win, view, safe, C)
		var want := Vector4(maxf(ins.x / k, C.x), maxf(ins.y / k, C.y), maxf(ins.z / k, C.z), maxf(ins.w / k, C.w))
		check(m.is_equal_approx(want), "%s: margins %s, expected %s" % [d[0], str(m), str(want)])
		check(S.sane(m, view), "%s: the margins are ones a screen can have" % d[0])
		var room := S.room(Rect2(Vector2.ZERO, view), m)
		check(Rect2(Vector2.ZERO, view).encloses(room) and room.size.x > view.x * 0.4 and room.size.y > view.y * 0.4, "%s: the room %s is inside the view %s" % [d[0], str(room), str(view)])
		check(S.margins(win, view, safe).is_equal_approx(Vector4(ins.x, ins.y, ins.z, ins.w) / k), "%s: without the corner minimum the margins are the insets" % d[0])
		# the answers that are not this window's: nothing yet, and the rectangle of the other orientation
		check(S.margins(win, view, Rect2(), C) == C, "%s: (0,0,0,0) before the insets arrive is 'not known', not a full-width inset" % d[0])
		var turned := Rect2(ins.y, ins.x, win.y - ins.y - ins.w, win.x - ins.x - ins.z)
		if absf(win.x - win.y) > 200.0: check(S.margins(win, view, turned, C) == C, "%s: the other orientation's rectangle %s is not used" % [d[0], str(turned)])
		# what the trusting formula makes of them: this is the bug
		var n0 := naive(win, view, Rect2())
		check(not S.sane(n0, view), "%s: the trusting formula gives %s for (0,0,0,0)" % [d[0], str(n0)])
		check(S.repair(n0, m, view).is_equal_approx(m), "%s: repair replaces it" % d[0])
	check(S.margins(Vector2(2424, 1080), Vector2(1212, 540), Rect2(152, 0, 2272, 1080), C).is_equal_approx(Vector4(76, 6, 14, 8)), "the test phone of docs/look2/audit-1129/PHONE.md gives 76,6,14,8")
	check(not S.usable(Vector2(2424, 1080), Rect2(1600, 0, 824, 1080)), "a rectangle far under half the window is not a safe area")
	check(not S.usable(Vector2(2424, 1080), Rect2(152, 0, 2424, 1080)), "a rectangle that ends outside the window is not a safe area")
	check(S.repair(Vector4(90, 6, 14, 8), Vector4(76, 6, 14, 8), Vector2(1212, 540)) == Vector4(90, 6, 14, 8), "repair keeps a sane, larger inset of the shell")
	check(S.repair(Vector4(14, 6, 14, 8), Vector4(76, 6, 14, 8), Vector2(1212, 540)) == Vector4(76, 6, 14, 8), "repair raises a side that is under the camera hole")
	check(S.repair(Vector4(76, 6, -76, 8), Vector4(76, 6, 14, 8), Vector2(1212, 540)) == Vector4(76, 6, 14, 8), "repair replaces a negative inset")
	check(S.repair(Vector4(NAN, 0, 0, 0), Vector4(76, 6, 14, 8), Vector2(1212, 540)) == Vector4(76, 6, 14, 8), "repair replaces NaN")

	# ---- fit_with(): a shell root in a real viewport ---------------------------------------------------------------------------------------------
	var app := FakeApp.new(); root.add_child(app)
	var host := Control.new(); host.set_anchors_preset(Control.PRESET_FULL_RECT); app.add_child(host)   # the shell's UI root hangs under a full-viewport parent
	app.root = Control.new(); host.add_child(app.root)
	for d in devices:
		var win: Vector2 = d[1]; var k: float = d[2]; var ins: Vector4 = d[3]
		root.size = Vector2i(win); root.content_scale_factor = k
		await process_frame; await process_frame
		var visible := root.get_visible_rect(); var view := visible.size
		var st := minf(win.x / 1920.0, win.y / 1080.0) * k   # project.godot: canvas_items, expand, base 1920x1080, times the UI scale
		check(view.distance_to(win / st) < 1.5, "%s: the viewport shows %s interface px (expected %s)" % [d[0], str(view), str(win / st)])
		var safe := Rect2(ins.x, ins.y, win.x - ins.x - ins.z, win.y - ins.y - ins.w)
		var m := S.margins(win, view, safe, C)
		var room := S.room(visible, m)
		# 1. the shell is right: nothing is touched
		put(app, m); var f0 := S.fixes
		check(not S.fit_with(app, win, safe, true) and S.fixes == f0 and app.inset == m, "%s: a right root is left alone" % d[0])
		# 2. shifted right and cut off: the left inset moved the root, its width was not reduced (the right edge is off the screen by the same amount)
		put(app, m); app.root.offset_right = m.x
		check(not visible.grow(0.5).encloses(app.root.get_global_rect()), "%s: (setup) the shifted root %s is off the screen" % [d[0], str(app.root.get_global_rect())])
		check(S.fit_with(app, win, safe, true), "%s: the shifted root is seen" % d[0])
		check(app.root.get_global_rect().is_equal_approx(room), "%s: the shifted root is put back: %s, expected %s" % [d[0], str(app.root.get_global_rect()), str(room)])
		# 3. the trusting formula on the answers of a launch and of a turn
		for bad in [Rect2(), Rect2(ins.y, ins.x, win.y - ins.y - ins.w, win.x - ins.x - ins.z), Rect2(ins.x, ins.y, win.x, win.y)]:
			put(app, naive(win, view, bad))
			S.fit_with(app, win, safe, true)
			check(app.root.get_global_rect().is_equal_approx(room) and visible.grow(0.5).encloses(app.root.get_global_rect()), "%s: root after the shell took %s: %s, expected %s" % [d[0], str(bad), str(app.root.get_global_rect()), str(room)])
			check(app.inset.is_equal_approx(m), "%s: inset after the shell took %s: %s, expected %s" % [d[0], str(bad), str(app.inset), str(m)])
			check(not S.fit_with(app, win, safe, true), "%s: a second pass changes nothing (no layout loop)" % d[0])
		# 4. the device itself answers a rectangle that is not the window's: the corners only, and the root on the screen
		put(app, naive(win, view, Rect2()))
		S.fit_with(app, win, Rect2(), true)
		check(app.inset == C and app.root.get_global_rect().is_equal_approx(S.room(visible, C)), "%s: with no answer from the device the root has the corner margins (%s)" % [d[0], str(app.root.get_global_rect())])
		# 5. the interface under the camera hole (the shell read the area before it was known and kept the corners)
		put(app, C)
		S.fit_with(app, win, safe, true)
		check(app.inset.is_equal_approx(m) and app.root.get_global_rect().is_equal_approx(room), "%s: a root under the hole is moved out of it" % d[0])
		# 6. children anchored to the root's right edge are on the screen (what "cut off" was)
		var key := Control.new(); key.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); key.offset_left = -80; key.offset_top = -60; app.root.add_child(key)
		put(app, m); app.root.offset_right = m.x; S.fit_with(app, win, safe, true)
		check(room.grow(0.5).encloses(key.get_global_rect()), "%s: a key at the root's bottom right is inside the safe area (%s in %s)" % [d[0], str(key.get_global_rect()), str(room)])
		key.free()
	# off a device the shell's insets stand (flows with CB_INSET are not touched)
	put(app, Vector4(76, 6, 14, 8))
	check(not S.fit(app, true) and app.inset == Vector4(76, 6, 14, 8), "off a device fit() does nothing")
	print("SAFE-AREA %s %d checks, %d failed" % ["OK" if _bad == 0 else "FAILED", _n, _bad])
	quit(1 if _bad > 0 else 0)
