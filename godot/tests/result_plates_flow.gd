extends SceneTree
## Bug 166 (library results): the instrument panels (unit plates) left open from the build stood over the plant behind the result card. When the game shows
## its result (game_end_screen) every unpinned plate closes and a pinned one stays. Prints RESULT-PLATES-FLOW checks=N and RESULT-PLATES-FLOW OK / FAILED n.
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
	await frames(6); CbSettings.persist = false
	for lid in ["LIB_CYCLOHEXANE", "LIB_PROPYLENE"]:
		app.start_level(lid, true); await frames(10)
		Notebook.close(app); await frames(3)
		Faceplate.attach(app)
		var bp: Array = app.b.q("blueprint")
		for p in bp: app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
		app.game_on_changed(); await frames(4)
		var uids: Array = app.plant_world.unit_ids()
		Faceplate.open(app, str(uids[0])); Faceplate.open(app, str(uids[1])); await frames(3)
		check(Faceplate.plates.size() == 2, "%s: two plates are open before the result (%d)" % [lid, Faceplate.plates.size()])
		var pin_id: String = str(uids[1])
		(Faceplate.plates[pin_id] as Faceplate).pinned = true
		app.game_end_screen(); await frames(4)
		check(Faceplate.plates.size() == 1 and Faceplate.plates.has(pin_id), "%s: the result closes the open plate and keeps the pinned one (%s)" % [lid, str(Faceplate.plates.keys())])
		Faceplate.close_all(); await frames(2)
		if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null
	print("RESULT-PLATES-FLOW checks=%d" % checks)
	print("RESULT-PLATES-FLOW OK" if fails == 0 else "RESULT-PLATES-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
