extends SceneTree
## Bug 163 (audit 1129): on L27 the Relief slot had the teal frame of a selected slot while nothing was armed (no placement tile under the mouse).
## A tile looks selected exactly when the world is placing its part: a tile that only has keyboard or mouse focus, or whose part was clicked off again, does not.
## Run: godot --headless --path godot --script res://tests/bug163_flow.gd
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(6)
	app.start_level("L27", true); await frames(8); Notebook.close(app); await frames(3)
	var rack: PartsRack = app.chrome.rack_slot.get_child(0)
	var relief: PartsRack.Tile = null
	for t in rack.tiles: if (t as PartsRack.Tile).type == "relief": relief = t
	check(relief != null, "L27 has a Relief tile")
	if relief == null: quit(1); return
	_agree("fresh L27", rack)
	rack.pick_index(rack.tiles.find(relief)); await frames(3)
	check(app.world.placing == "relief" and relief.looks_selected(), "an armed Relief tile looks selected (placing '%s')" % str(app.world.placing))
	_agree("armed", rack)
	rack.pick_index(rack.tiles.find(relief)); await frames(3)   # the same slot again: disarmed
	relief.grab_focus(); await frames(3)
	check(app.world.placing == "", "the second pick disarms (placing '%s')" % str(app.world.placing))
	check(not relief.looks_selected(), "a focused tile that is not armed does not look selected")
	check(relief.has_focus() and relief.frame_style() != [EqTheme.ENAMEL_LO, 1.5], "...but focus still shows (pad and keyboard players need to see where they are)")
	_agree("disarmed with focus", rack)
	print("BUG163-FLOW checks=%d" % checks)
	print("BUG163-FLOW OK" if fails == 0 else "BUG163-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _agree(tag: String, rack: PartsRack) -> void:
	for t in rack.tiles:
		var armed: bool = app.world.placing == (t as PartsRack.Tile).type and app.world.placing != ""
		check((t as PartsRack.Tile).looks_selected() == armed, "%s: tile %s looks selected only while armed (looks %s, armed %s)" % [tag, (t as PartsRack.Tile).type, str((t as PartsRack.Tile).looks_selected()), str(armed)])
