extends SceneTree
## Bug 206 (hand play, L38): the call-it text says the durations and "after" links are in the job list, so the board must list every job with its days and what it waits for
## before the call is locked. Run: godot --headless --path godot --script res://tests/l38_jobs_flow.gd
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func clear_modals() -> void:
	for n in app.root.get_children(): if n.has_meta("cb_modal"): n.queue_free()
	app.end_ui = null; app.menu_ui = null; await frames(3)
func level(id: String) -> void:
	await clear_modals()
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.lvbay.refresh(true); await frames(5)
	for i in 10:   # look 3 round 2: the sheet waits on its board in the hall; the player opens it to work on it (the Open the sheet key)
		if app.lvbay.at_rest(): break
		await frames(2)
	if app.lvbay.at_rest(): app.lvbay.engage(true); await frames(4)
func lact(args: Array) -> Dictionary:
	var r: Dictionary = app.b.act("levelAct", args); app.game_on_changed(); return r
func dials(keys: Array, vals: Array) -> void:
	for i in keys.size(): lact(["setDial", keys[i], vals[i]])
	app.lvbay.refresh(true)
## Wait for a state, not a frame count: true as soon as cond holds, false after secs of real time.
func until(cond: Callable, secs := 5.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > int(secs * 1000.0): return false
		await process_frame
	return true
func phase() -> String: return str(app.b.q("levelInfo").get("phase", ""))
func all_text(n: Node) -> String:
	if n == null: return ""
	var s := ""
	if n is Label: s += (n as Label).text + "\n"
	if n is Button: s += (n as Button).text + "\n"
	for c in n.get_children(): s += all_text(c)
	return s
func click(c: Control, p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = p; c._gui_input(e)
func drag(c: Control, a: Vector2, b: Vector2) -> void:
	click(c, a, true)
	var m := InputEventMouseMotion.new(); m.position = b; c._gui_input(m)
	click(c, b, false)


func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false; CbSettings.last_mode = "learner"
	root.size = Vector2i(1280, 800); await frames(4)
	await level("L38")
	var board: Ch9Gantt = app.lvbay.panel as Ch9Gantt
	check(board != null, "L38 board exists")
	if board != null:
		var view: Dictionary = app.b.q("levelView")
		var txt := all_text(board)
		check(not txt.contains("CPM"), "the call is not locked: the CPM figure is still hidden")
		var names := {}
		for j in view.jobs: names[j.id] = str(j.label)
		for j in view.jobs:
			var row := ""
			for ln in txt.split("\n"):
				if ln.contains(str(j.label)) and ln.contains("after") or (ln.contains(str(j.label)) and j.deps.is_empty() and ln.contains("%d d" % int(j.days))): row = ln; break
			check(row != "", "job list has a row for %s" % j.label)
			check(row.contains("%d d" % int(j.days)), "%s: duration %d d visible in '%s'" % [j.label, int(j.days), row])
			if j.deps.is_empty(): check(row.contains("no predecessor") or row.contains("first"), "%s: says it has nothing before it: '%s'" % [j.label, row])
			for d in j.deps: check(row.contains(str(names[d])), "%s: predecessor %s visible in '%s'" % [j.label, names[d], row])
	print("L38JOBS-FLOW checks=%d" % checks)
	print("L38JOBS-FLOW OK" if fails == 0 else "L38JOBS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	await frames(2)
	quit(0 if fails == 0 else 1)
