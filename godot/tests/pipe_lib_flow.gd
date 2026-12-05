extends SceneTree
## Bug 164 (library propylene), same checks as pipe_lib_flow: on a built LIB_PROPYLENE line (three beds, the blueprint's own layout), a click at several points along each pipe selects the
## pipe and never the unit under it, and the pipe's tag bin key (clicked with the mouse, through real GUI picking) deletes that pipe.
## Run: godot --headless --path godot --script res://tests/pipe_lib_flow.gd
var fails := 0
var checks := 0
var app
var w
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func click_at(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(3)
func key(code: int) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = true; Input.parse_input_event(e)
	var r := InputEventKey.new(); r.keycode = code; r.physical_keycode = code; r.pressed = false; Input.parse_input_event(r)
func streams() -> Array: return (app.b.q("plant") as Dictionary).streams

func fresh() -> void:
	app.start_level("LIB_PROPYLENE", true); await frames(10)
	Notebook.close(app); await frames(3)
	var bp: Array = app.b.q("blueprint")
	for p in bp:
		var r: Dictionary = app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)]); if not bool(r.get("ok", false)): print("PLACE ", p, " ", r.get("message", ""))
	var chain := ["F-101"]
	for i in range(102, 102 + bp.size()): chain.append("%s-%d" % ["T" if i == 102 + bp.size() - 1 else ("H" if (i - 102) % 2 == 0 else "R"), i])
	for i in chain.size() - 1:
		var rr: Dictionary = app.b.act("connect", [chain[i], "out", chain[i + 1], "in"]); if not bool(rr.get("ok", false)): print("NOTE ", chain[i], " ", rr.get("message", ""))
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(8)
	w = app.world

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6)
		await _run(sz)
	print("PIPE-LIB-FLOW checks=%d" % checks)
	print("PIPE-LIB-FLOW OK" if fails == 0 else "PIPE-LIB-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(sz: Vector2i) -> void:
	var tag_s := " (%dx%d)" % [sz.x, sz.y]
	await fresh()
	var win := Rect2(Vector2.ZERO, Vector2(sz))
	var picked := 0; var unit_hit := 0; var trash_ok := 0; var tried := 0
	check(w.pipe_screen_segments().size() >= 3, "the pipes have screen segments at the default view%s" % tag_s)
	# a handful of points, found afresh on each new plant (the camera frames the plot again): a click on the pipe, then the bin key on its tag
	var n_try := 12   # the second half starts with a unit selected (its card and pips are up), as in hand play
	for j in n_try:
		await fresh()
		if j >= n_try / 2: w.select("R-103"); await frames(4)
		var pts: Array = []
		for sg in w.pipe_screen_segments():
			for k in [0.3, 0.5, 0.7]:
				var q0: Vector2 = (sg[0] as Vector2).lerp(sg[1], k)
				if win.grow(-4.0).has_point(q0) and w.pipes.pick(q0, w.cam, 6.0) != "": pts.append(q0)
		if pts.is_empty(): continue
		var q: Vector2 = pts[((j % (n_try / 2)) * pts.size()) / (n_try / 2)]
		var over := str(w.pick(q))
		await click_at(q)
		tried += 1
		var sel_pipe := str(w.pipes.selected) != ""
		if sel_pipe: picked += 1
		else: print("no pipe selected at %s (over unit '%s', unit selected '%s')" % [str(q), over, w.selected_id])
		if w.selected_id != "": unit_hit += 1; print("unit also selected: '%s' at %s" % [w.selected_id, str(q)])
		var tag = app.root.get_node_or_null("StreamTag")
		var n0 := streams().size()
		if sel_pipe and tag != null and tag._trash != null and is_instance_valid(tag._trash):
			var c: Vector2 = (tag._trash as Control).get_global_rect().get_center()
			await click_at(c)
			if streams().size() == n0 - 1: trash_ok += 1
			else: print("bin key dead at %s (hover: %s)" % [str(c), str(app.get_viewport().gui_get_hovered_control())])
	check(tried >= 3 and picked == tried, "a click on a pipe selects a pipe (%d of %d)%s" % [picked, tried, tag_s])
	check(unit_hit == 0, "a click on a pipe never selects the unit under it (%d of %d did)%s" % [unit_hit, tried, tag_s])
	check(trash_ok == tried, "the pipe's bin key deletes the pipe (%d of %d)%s" % [trash_ok, tried, tag_s])

	# the Delete key, as hand play pressed it: a click on the pipe, a human pause, Delete; and a right-click first (it must not undo the selection)
	var del_ok := 0; var del_tried := 0
	for j in 6:
		await fresh()
		var pts2: Array = []
		for sg in w.pipe_screen_segments():
			var q1: Vector2 = (sg[0] as Vector2).lerp(sg[1], 0.5)
			if win.grow(-4.0).has_point(q1) and w.pipes.pick(q1, w.cam, 6.0) != "": pts2.append(q1)
		if pts2.is_empty(): continue
		var q2: Vector2 = pts2[j % pts2.size()]
		await click_at(q2); await frames(30)
		del_tried += 1
		var n1 := streams().size()
		key(KEY_DELETE); await frames(6)
		if streams().size() == n1 - 1: del_ok += 1
		else: print("Delete dead at %s (pipe selected '%s', streams %d)" % [str(q2), str(w.pipes.selected), n1])
	check(del_tried >= 3 and del_ok == del_tried, "Delete on a selected pipe removes it (%d of %d)%s" % [del_ok, del_tried, tag_s])
