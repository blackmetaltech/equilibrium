extends SceneTree
## Bug 174: the mouse wheel over a 2D sheet or board (L29-L38 boards, the HAZOP worksheet) is the sheet's and never zooms the 3D camera behind it, at the end of its scroll too.
## The wheel is sent as a player's wheel is (a pushed InputEventMouseButton at the board's centre). Prints SHEET-WHEEL-FLOW checks=N and OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _cams() -> Array:
	var out := []
	for n in app.find_children("*", "", true, false):
		if n.get("t_dist") != null and (n.get("visible") != false): out.append(n)
	return out
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	for n in range(29, 39): await _one("L%d" % n)
	print("SHEET-WHEEL-FLOW checks=%d" % checks)
	print("SHEET-WHEEL-FLOW OK" if fails == 0 else "SHEET-WHEEL-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _one(id: String) -> void:
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.lvbay.refresh(true); await frames(4)
	var sk := app.lvbay.find_child("SheetKey", true, false) as Button
	if sk != null and sk.is_visible_in_tree():
		var p0 := sk.get_global_rect().get_center()
		for pr in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; e.position = p0; e.global_position = p0
			root.push_input(e); await frames(2)
		await frames(6)
	var pn: Control = app.lvbay.panel
	if pn == null or not pn.is_visible_in_tree(): return   # this level has no sheet panel
	var cams := _cams()
	check(not cams.is_empty(), "%s: the camera is found" % id)
	var d0 := []
	for c in cams: d0.append(c.get("t_dist"))
	var sc: ScrollContainer = pn.get("scroll") as ScrollContainer
	if sc != null: sc.scroll_vertical = 100000; await frames(3)
	var p := (sc if sc != null else pn).get_global_rect().get_center()
	for dn in [false, true, true, false, true]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN if dn else MOUSE_BUTTON_WHEEL_UP; e.pressed = true; e.position = p; e.global_position = p
		root.push_input(e); await frames(2)
	await frames(10)
	for i in cams.size(): check(is_equal_approx(float(cams[i].get("t_dist")), float(d0[i])), "%s (%s): the wheel over the sheet does not zoom the camera (%.2f -> %.2f)" % [id, pn.get_class() + ":" + str(pn.get_script().get_global_name()), d0[i], cams[i].get("t_dist")])
