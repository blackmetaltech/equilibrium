extends SceneTree
## Bug 180 (hand play 8, L00): Retry after a trip left the camera on the flare and sky. Retry puts it back on the plant (the wide view).
## Run: godot --headless --path godot --script res://tests/bug180_flow.gd     Prints BUG180-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	var app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	app.new_game("learner"); await frames(4)
	app.start_level("L00", true); await frames(8)
	var hud: HoloHud = app.look2.hud; var lab = app.look2.lab
	lab.set_camera("flare"); await frames(3)
	var wide: Array = lab.PRESETS["wide"]
	check(not (lab.t_focus as Vector3).is_equal_approx(wide[0]), "the flare view is not the wide view")
	hud._retry(); await frames(40)
	check((lab.t_focus as Vector3).is_equal_approx(wide[0]) and is_equal_approx(lab.t_dist, float(wide[3])), "after Retry the camera is back on the plant (focus %s, dist %.1f)" % [str(lab.t_focus), lab.t_dist])
	print("BUG180-FLOW checks=%d" % checks)
	print("BUG180-FLOW OK" if fails == 0 else "BUG180-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
