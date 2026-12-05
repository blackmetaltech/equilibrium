extends SceneTree
## Low bugs 139/140 in the L00 hall (audit 1129). Run: godot --headless --path godot --script res://tests/lowbugs_hall_flow.gd
##  140: a wheel turned twice inside the debounce window leaves the dial at the second value (it read the first, stale, until the next tick); a click on the
##       converter's vessel body picks it (not only the pip at its anchor).
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", ""); OS.set_environment("CB_LOOK2", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(6)
	app.new_game("learner"); await frames(4)
	app.start_level("L00", true); await frames(8)
	check(app.look2 != null and app.look2.on and app.look2.hud != null, "L00 runs in the hall")
	if app.look2 != null and app.look2.on and app.look2.hud != null:
		await _b140_dial()
		await _b140_body()
		await _b139_dot()
	print("LOWBUGS-HALL-FLOW checks=%d" % checks)
	print("LOWBUGS-HALL-FLOW OK" if fails == 0 else "LOWBUGS-HALL-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _b140_dial() -> void:
	var hud: HoloHud = app.look2.hud; var lab = app.look2.lab
	lab.control_changed.emit("T", 650.0); await frames(2)
	lab.control_changed.emit("T", 676.0); hud.refresh(); await frames(3)   # inside the quarter second: the commit trails
	check(absf(hud._dial.value_k - 676.0) < 0.5, "the dial holds the wheel's value while its commit trails (%.1f K, not the first 650)" % hud._dial.value_k)
	check(hud._dial.face_text() == "%d" % roundi(HoloTheme.c_of(676.0)), "the face number reads the target at once, not the eased arc ('%s', target %d)" % [hud._dial.face_text(), roundi(HoloTheme.c_of(676.0))])
	await create_timer(0.5).timeout; await frames(3)
	check(absf(hud._dial.value_k - 676.0) < 0.5, "and after the commit lands (%.1f K)" % hud._dial.value_k)

func _b140_body() -> void:
	var lab = app.look2.lab
	lab.set_camera("converter"); lab._snap_cam(); await frames(6)
	var vs := Vector2(root.size)
	var hits := 0; var tried := 0
	var ap: Vector3 = lab.anchors["converter"]
	var cam: Camera3D = lab.cam
	# points on the vessel's axis, from the foot to the top head (the anchor sits at 62 % of the height)
	var vh: float = (lab.conv_top.y - ap.y) / 0.38; var vb: float = ap.y - 0.62 * vh
	print("vessel base %.1f height %.1f; window %s" % [vb, vh, str(vs)])
	for f in [0.12, 0.3, 0.5, 0.8, 0.92]:
		var p := Vector3(ap.x, vb + f * vh, ap.z)
		if cam.is_position_behind(p): continue
		var s := cam.unproject_position(p)
		if not Rect2(Vector2.ZERO, vs).has_point(s): continue
		tried += 1
		if lab.pick(s) == "converter": hits += 1
		else: print("miss at height frac %.2f screen %s" % [f, str(s)])
	check(tried >= 3, "the vessel is on screen at the converter camera (%d points)" % tried)
	check(hits == tried, "a click on the converter body picks it (%d of %d points)" % [hits, tried])

## 139: the cooling-water pump trips mid-shift (cooler dot red); after the end card's Retry the new attempt starts clean and the cooler's dot is not red.
func _b139_dot() -> void:
	app.start_level("L00", true); await frames(6)
	var hud: HoloHud = app.look2.hud
	(hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	var seen_red := false
	for i in 30:
		app.b.act("tick", [4]); await frames(2)
		hud.refresh()
		if (hud._tags["cooler"].dot as HoloHud.Dot).state == "critical": seen_red = true; break
	check(seen_red, "precondition: the cooling-water trip turns the cooler dot red during the shift")
	app.b.act("tick", [120]); await frames(8)
	var rb := hud._end.find_child("Retry", true, false) if hud._end != null else null
	check(rb != null, "the end card has Retry")
	if rb == null: return
	(rb as Button).pressed.emit()
	await frames(10)
	var st := str((hud._tags["cooler"].dot as HoloHud.Dot).state)
	check(str(app.b.g.status) == "playing" and st != "critical", "after Retry the cooler dot is not red (%s)" % st)
