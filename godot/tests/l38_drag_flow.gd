extends SceneTree
## Bug 207 (hand play, L38): the hint says "Right-drag: orbit" but a left-drag on empty floor moved the camera. On a board level a left-drag on the floor leaves the camera
## where it was (a right-drag still orbits); on a build level a left-drag still pans.
## Run: godot --headless --path godot --script res://tests/l38_drag_flow.gd
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_SEED", "1003")
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	await _level("L38", true)
	await _level("L10", false)
	print("L38DRAG-FLOW checks=%d" % checks)
	print("L38DRAG-FLOW OK" if fails == 0 else "L38DRAG-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _btn(gw: GenWorld, idx: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = idx; e.pressed = pressed; e.position = Vector2(300, 500); gw._unhandled_input(e)
func _move(gw: GenWorld, rel: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.relative = rel; m.position = Vector2(300, 500) + rel; gw._unhandled_input(m)
func _level(lid: String, board: bool) -> void:
	app.start_level(lid, true); await frames(6)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(10); await create_timer(0.3).timeout; app.look2.sync(); await frames(20)
	var gw: GenWorld = app.look2.gen
	check(gw != null and (gw._board != null) == board, "%s: board level is %s" % [lid, str(board)])
	if gw == null: return
	gw.visible = true   # a build level shows the drafting table; the hall is the flip view, so stand it up for the input handler
	var f0: Vector3 = gw.t_focus; var y0: float = gw.t_yaw
	_btn(gw, MOUSE_BUTTON_LEFT, true)
	for i in 5: _move(gw, Vector2(40, 25))
	_btn(gw, MOUSE_BUTTON_LEFT, false)
	var moved: bool = not (gw.t_focus as Vector3).is_equal_approx(f0) or not is_equal_approx(gw.t_yaw, y0)
	check(moved != board, "%s: a left-drag %s the camera (focus %s -> %s)" % [lid, "leaves" if board else "moves", str(f0), str(gw.t_focus)])
	var y1: float = gw.t_yaw
	_btn(gw, MOUSE_BUTTON_RIGHT, true); _move(gw, Vector2(60, 0)); _btn(gw, MOUSE_BUTTON_RIGHT, false)
	check(not is_equal_approx(gw.t_yaw, y1), "%s: a right-drag still orbits" % lid)
