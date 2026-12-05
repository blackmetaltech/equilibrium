extends SceneTree
## A design edit made while the console is hidden (pause plate, codex, a sheet) is still autosaved once the console is back: the dirty flag must
## survive the hidden second (GLM review 12-03: main.gd cleared it before the guard, so the edit waited for the next change or for quit).
## Run through the runner (own data dir): core/qa/run-flow.sh -o <dir> autosave_hidden_flow
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOCOACH", "1")
	var app := (load("res://main.tscn") as PackedScene).instantiate() as CbApp; root.add_child(app)
	await frames(8); CbSettings.persist = false
	app.start_level("L06", true); await frames(4); Notebook.close(app); await frames(3)
	var n0: int = (app.b.q("plant").units as Array).size()
	# 1. the console is hidden while the edit is made and for longer than the one-second wait
	app.chrome.visible = false
	var r: Dictionary = app.b.act("placeUnit", ["burner", 8, 2, 0]); app.game_on_changed()
	check(bool(r.get("ok", false)), "the burner is placed")
	await create_timer(1.6).timeout; await frames(3)
	check(app._save_dirty, "the edit is still waiting to be saved while the console is hidden")
	# 2. the console comes back: the edit is written within the next second
	app.chrome.visible = true
	await create_timer(1.6).timeout; await frames(3)
	# (the flag itself may be set again by the next engine change; what counts is the save file, checked below)
	var n1: int = (app.b.q("plant").units as Array).size()
	# 3. a different state in memory ("the game was killed"), then Continue from the autosave brings the burner back
	app._save_dirty = false; app.b.act("deleteUnit", [str(r.get("id", ""))]); app._save_dirty = false
	app.load_slot("auto"); await create_timer(1.0).timeout; await frames(10)
	var n2: int = (app.b.q("plant").units as Array).size()
	check(n1 == n0 + 1, "one unit more after the edit (%d -> %d)" % [n0, n1])
	check(n2 == n1, "the autosave holds the edit made while the console was hidden (%d after load, %d before)" % [n2, n1])
	print("AUTOSAVE-HIDDEN-FLOW checks=%d" % checks)
	print("AUTOSAVE-HIDDEN-FLOW OK" if fails == 0 else "AUTOSAVE-HIDDEN-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	await frames(2)
	quit(0 if fails == 0 else 1)
