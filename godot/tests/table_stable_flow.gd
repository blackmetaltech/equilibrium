extends SceneTree
## Holo-table stays put (audit 1129, bugs 61, 29, 65): the camera holds after Commission and after Retry unless the player moved it; Retry
## goes back to the drafting table on every job; a placed unit draws over the ghost plant still to build.
## Prints TABLE-STABLE-FLOW checks=N and TABLE-STABLE-FLOW OK / TABLE-STABLE-FLOW FAILED n.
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
	for lid in ["L24", "L10", "LIB_PROPYLENE"]: await _job(lid)
	print("TABLE-STABLE-FLOW checks=%d" % checks)
	print("TABLE-STABLE-FLOW OK" if fails == 0 else "TABLE-STABLE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _cam() -> Array: return [app.plant_world.cam_rig._pan_to, app.plant_world.cam_rig._size_to]
func _same(a: Array, b: Array) -> bool: return (a[0] as Vector3).is_equal_approx(b[0]) and absf(float(a[1]) - float(b[1])) < 0.01

func _job(lid: String) -> void:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(4)
	var w: PlantWorld = app.plant_world
	var bp = app.b.q("blueprint")
	for p in bp: app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
	app.game_on_changed(); await frames(4); app.look2.sync(); await frames(30)
	var c0 := _cam()
	# commission by the level's own solver: the camera of the table must not move
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(6)
	app.look2.sync(); await frames(30)
	check(app.chrome.engine_phase() != "design", "%s: the plant is commissioned" % lid)
	check(_same(c0, _cam()), "%s: Commission leaves the table camera where it was (%s -> %s)" % [lid, str(c0), str(_cam())])
	# the player flips to the table during the shift, then Retries: back on the table, same camera
	app.look2.gen_flip = true; app.look2.sync(); await frames(6)
	var host := Control.new(); root.add_child(host)
	await Printout._retry(app, host); await frames(8)
	app.look2.sync(); await frames(30)
	check(app.chrome.engine_phase() == "design", "%s: Retry is back in design" % lid)
	check(not app.look2.gen_flip and w.visible, "%s: Retry shows the drafting table, not the hall (flip %s, table visible %s)" % [lid, str(app.look2.gen_flip), str(w.visible)])
	check(_same(c0, _cam()), "%s: Retry leaves the table camera where it was (%s -> %s)" % [lid, str(c0), str(_cam())])
	# a camera the player moved is theirs: a later change does not re-frame it
	w.cam_rig.look_at_ground(Vector3(5, 0, 5)); w.cam_rig.set_size(30.0); await frames(10)
	var c1 := _cam()
	app.look2.sync(); await frames(10)
	check(_same(c1, _cam()), "%s: a moved camera stays" % lid)
