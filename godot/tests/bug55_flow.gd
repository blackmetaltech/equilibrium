extends SceneTree
## Bug 55 (playtest): a unit popover opened on the drafting table must not carry into the hall. Flipping to the hall (B) closes the open unit plates that are not pinned;
## a pinned plate stays (the player asked for it). Flipping back does not bring them back.
## Run: godot --headless --path godot --script res://tests/bug55_flow.gd     Prints BUG55-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _open_count() -> int:
	var n := 0
	for k in Faceplate.plates.keys():
		var fp = Faceplate.plates.get(k)
		if fp != null and is_instance_valid(fp) and (fp as Faceplate).is_visible_in_tree(): n += 1
	return n

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	app.start_level("L22", true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(6)
	var r: Dictionary = app.b.act("placeUnit", ["tubular", 10, 0, 0]); app.game_on_changed()
	var id := str(r.get("id", "R-118"))
	var r2: Dictionary = app.b.act("placeUnit", ["heater", 6, 0, 0]); app.game_on_changed()
	var id2 := str(r2.get("id", ""))
	Faceplate.attach(app)
	Faceplate.open(app, id); await frames(6)
	check(_open_count() == 1, "a unit plate is open on the table (%d)" % _open_count())
	app.look2.gen_flip = true; app.look2.sync(); await frames(8)
	check(app.look2.gen != null and app.look2.gen.visible, "B shows the hall")
	check(_open_count() == 0, "the unpinned plate does not stand over the hall (%d open)" % _open_count())
	app.look2.gen_flip = false; app.look2.sync(); await frames(6)
	check(_open_count() == 0, "flipping back does not reopen it (%d)" % _open_count())
	# a pinned plate stays
	var fp: Faceplate = Faceplate.open(app, id2 if id2 != "" else id); await frames(6)
	fp.pinned = true
	app.look2.gen_flip = true; app.look2.sync(); await frames(8)
	check(_open_count() == 1, "a pinned plate stays over the hall (%d)" % _open_count())
	print("BUG55-FLOW checks=%d" % checks)
	print("BUG55-FLOW OK" if fails == 0 else "BUG55-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
