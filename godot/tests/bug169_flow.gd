extends SceneTree
## Bug 169 (hand play 6, L07): the mixer's own inlet pip stood over the gasifier's IN; a click there with a pipe in hand from the mixer's outlet took the mixer's pip and the
## engine said "cannot start and end on the same unit". With real mouse events: the click goes to the other unit's inlet.
## Run: godot --headless --path godot --script res://tests/bug169_flow.gd     Prints BUG169-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
var w
var hub

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func click_at(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(3)
func drag(a: Vector2, b: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = a; m.global_position = a; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = a; e.global_position = a; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(2)
	var mm := InputEventMouseMotion.new(); mm.position = b; mm.global_position = b; mm.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(mm); await frames(2)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = b; r.global_position = b; r.pressed = false; Input.parse_input_event(r); await frames(3)
func streams() -> Array: return (app.b.q("plant") as Dictionary).streams
func mark_of(unit: String, port: String) -> int:
	for i in range(w._marks.size()):
		if str(w._marks[i].unit) == unit and str(w._marks[i].port) == port: return i
	return -1

func fresh() -> void:
	app.start_level("L07", true); await frames(10)
	Notebook.close(app); await frames(3)
	for a in [["placeUnit", ["mixer", 4, 2, 0]], ["placeUnit", ["gasifier", 7, 0, 0]]]:
		var r: Dictionary = app.b.act(a[0], a[1]); if not bool(r.get("ok", false)): print("PLACE ", a, " ", r.get("message", ""))
	app.game_on_changed(); await frames(6)
	w = app.world; hub = app.root.get_node("PaperHub")
	w.set_camera("far"); await frames(6)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	for mode in ["click", "drag"]:
		await fresh()
		var mix := ""; var gas := ""
		for u in app.b.g.get("units", []):
			if str(u.type) == "mixer": mix = str(u.id)
			if str(u.type) == "gasifier": gas = str(u.id)
		check(mix != "" and gas != "", "%s: setup: a mixer and a gasifier are placed" % mode)
		w.port_clicked.emit(mix, "out", false); await frames(4)
		var ig := mark_of(gas, "in"); var im := mark_of(mix, "in1")
		check(ig >= 0 and im >= 0, "%s: the gasifier's IN (%d) and the mixer's IN1 (%d) pips are on show" % [mode, ig, im])
		if ig < 0 or im < 0: continue
		# the mixer's own inlet pip stands 4 px off the gasifier's IN, so the pointer is nearer to the mixer's: the old pick took it and the engine refused
		var gp: Vector3 = (w._mark_nodes[ig] as Node3D).global_position
		var rgt: Vector3 = w.cam.global_transform.basis.x.normalized()
		var ppu: float = w.cam.unproject_position(gp + rgt).distance_to(w.cam.unproject_position(gp))
		(w._mark_nodes[im] as Node3D).global_position = gp + rgt * (4.0 / ppu)
		var p: Vector2 = w.cam.unproject_position((w._mark_nodes[im] as Node3D).global_position)
		var n0 := streams().size()
		if mode == "click": await click_at(p)
		else:
			hub.clear_pipe(); await frames(3)
			await drag(w.port_screen(mix, "out", false), p)
		var s := streams()
		var made := s.size() == n0 + 1 and str(s.back().from.unit) == mix and str(s.back().to.unit) == gas
		check(made, "%s: a pipe with the mixer's pip over the gasifier's IN connects the mixer to the gasifier (%d -> %d streams, last %s)" % [mode, n0, s.size(), str(s.back()) if s.size() > 0 else "-"])
	print("BUG169-FLOW checks=%d" % checks)
	print("BUG169-FLOW OK" if fails == 0 else "BUG169-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
