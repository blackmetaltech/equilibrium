extends SceneTree
## Board levels' hall camera (audit 1129, bugs 4 and 75): the hero view of a board level looks at the glass wall from a low eye, not into an end-wall
## corner from high, and its subject stands left of the worksheet; a run to its result and a Retry leave the camera where it was (the result card docks
## where the worksheet stands, so it is no reason to move). L29-L33 open on the hero; L34-L38 open on the wide hall and are put on the hero here, as the
## camera keys and the look sweep do. Bug 75 on the wide view: L34-L38 open on the wide hall; a result card and a Retry leave that camera put too.
## Prints BOARD-CAM-FLOW checks=N and BOARD-CAM-FLOW OK / BOARD-CAM-FLOW FAILED n.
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
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)   # headless: a size set before the first frames is not kept
	if OS.get_environment("CB_WIDE_ONLY") != "1":
		for lid in ["L29", "L32", "L35", "L34", "L37"]: await _level(lid)
	for lid in ["L34", "L35", "L36", "L37", "L38"]: await _wide(lid)
	print("BOARD-CAM-FLOW checks=%d" % checks)
	print("BOARD-CAM-FLOW OK" if fails == 0 else "BOARD-CAM-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _gw() -> GenWorld: return app.look2.gen if app.look2 != null else null
func _cam() -> Array:
	var g := _gw()
	return [g.t_focus, g.t_yaw, g.t_dist, g.t_pitch] if g != null else [Vector3.ZERO, 0.0, 0.0, 0.0]
func _same(a: Array, b: Array) -> bool:
	return (a[0] as Vector3).distance_to(b[0]) < 0.05 and absf(float(a[1]) - float(b[1])) < 0.01 and absf(float(a[2]) - float(b[2])) < 0.05 and absf(float(a[3]) - float(b[3])) < 0.01
func _s(c: Array) -> String: return "focus %s yaw %.3f dist %.2f pitch %.3f" % [str((c[0] as Vector3).snapped(Vector3.ONE * 0.01)), float(c[1]), float(c[2]), float(c[3])]

func _settle() -> void:
	await frames(10); await create_timer(0.3).timeout; app.lvbay.refresh(true); await frames(4); app.look2.sync(); await frames(20)

func _level(lid: String) -> void:
	app.start_level(lid, true); await frames(6)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await _settle()
	var gw := _gw()
	check(gw != null and gw._board != null, "%s: the board level stands in the hall" % lid)
	if gw == null or gw._board == null: return
	if gw._preset != "plant": gw.set_camera("plant"); await _settle()
	check(gw._preset == "plant", "%s: the hero view is on" % lid)
	var c0 := _cam()
	# bug 4: a low eye that faces the glass wall
	check(float(c0[3]) >= -0.42 and float(c0[3]) <= -0.2, "%s: the hero camera looks 11-24 degrees down, not from high (%s)" % [lid, _s(c0)])
	check(absf(fposmod(float(c0[1]) + PI, TAU) - PI) <= 0.3 * PI, "%s: the hero camera faces the glass wall within 54 degrees, its own side plus the pan for the sheet, not an end-wall corner (%s)" % [lid, _s(c0)])
	# bug 4: the subject's middle is left of the worksheet once the camera is there
	await create_timer(2.0).timeout; await frames(4)
	var b: Array = gw._board._frame(lid)
	var bay: Control = app.lvbay
	if b.size() >= 2 and gw.cam != null and bay.visible:
		var mid: Vector3 = ((b[0] as Vector3) + (b[1] as Vector3)) * 0.5
		var sp: Vector2 = gw.cam.unproject_position(mid)
		var left := bay.get_global_rect().position.x
		check(not gw.cam.is_position_behind(mid) and sp.x < left - 20.0, "%s: the subject's middle is left of the worksheet (x %.0f, sheet from %.0f)" % [lid, sp.x, left])
	# bug 75: a run to its result, then a Retry: the camera stays
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await _settle()
	if app.chrome.engine_phase() == "design": app.chrome.turn_key(true)
	await frames(30); await create_timer(0.5).timeout; await _settle()
	check(app.chrome.engine_phase() != "design", "%s: the run went (phase %s)" % [lid, app.chrome.engine_phase()])
	if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app)   # the result card, as the run's end opens it
	await _settle(); await create_timer(0.5).timeout; await _settle()
	check(float(app.plant_world.end_cover) > 100.0, "%s: the result card is docked at the right (end_cover %.0f)" % [lid, float(app.plant_world.end_cover)])
	var c1 := _cam()
	check(_same(c0, c1), "%s: the run and its result card leave the camera where it was (%s -> %s)" % [lid, _s(c0), _s(c1)])
	var host: Control = app.end_ui if app.end_ui != null and is_instance_valid(app.end_ui) else Control.new()   # Retry from the result card itself, so the card goes
	if not host.is_inside_tree(): root.add_child(host)
	await Printout._retry(app, host); await frames(12); await _settle()
	check(app.chrome.engine_phase() == "design", "%s: Retry is back in design" % lid)
	var c2 := _cam()
	check(_same(c0, c2), "%s: Retry leaves the camera where it was (%s -> %s)" % [lid, _s(c0), _s(c2)])
	if is_instance_valid(host): host.queue_free()

## Bug 75: the wide view a board level opens on stays put through a run, its result card and a Retry.
func _wide(lid: String) -> void:
	app.start_level(lid, true); await frames(6)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await _settle()
	var gw := _gw()
	if gw == null or gw._board == null: check(false, "%s: the board level stands in the hall" % lid); return
	var stands: bool = gw._board.obj_on()
	check(stands, "%s: the worksheet stands in the hall as a board (look 3 round 2)" % lid)
	check(gw._preset == ("plant" if stands else "wide"), "%s: the job opens on its plant and its board together (%s)" % [lid, gw._preset])
	var c0 := _cam()
	if stands:   # the board is in the frame, on the right of its subject; the sheet waits on it until the player opens it
		await create_timer(2.0).timeout; await frames(4)
		var vs: Vector2 = gw.get_viewport().get_visible_rect().size
		var bo: Vector3 = gw._board.obj.global_transform * Vector3(0, gw._board.obj.base + 0.5, 0)
		var sp: Vector2 = gw.cam.unproject_position(bo)
		var b: Array = gw._board._frame(lid); var mid: Vector3 = ((b[0] as Vector3) + (b[1] as Vector3)) * 0.5
		var sm: Vector2 = gw.cam.unproject_position(mid)
		check(not gw.cam.is_position_behind(bo) and sp.x > vs.x * 0.45 and sp.x < vs.x and sp.y > 0.0 and sp.y < vs.y, "%s: the board stands in the frame's right part (%.0f, %.0f)" % [lid, sp.x, sp.y])
		check(sm.x < sp.x, "%s: the subject stands left of its board (%.0f < %.0f)" % [lid, sm.x, sp.x])
		var bay: LevelViewBay = app.lvbay
		check(bay.panel != null and not bay.panel.visible, "%s: the sheet waits on its board at the start" % lid)
		var sk := bay.find_child("SheetKey", true, false) as Button
		check(sk != null and sk.is_visible_in_tree(), "%s: an Open the sheet key is up" % lid)
		if sk != null: sk.pressed.emit(); await frames(4)
		check(bay.panel != null and bay.panel.is_visible_in_tree(), "%s: the key opens the sheet" % lid)
		check(_same(c0, _cam()), "%s: opening the sheet leaves the camera put" % lid)
		if sk != null: sk.pressed.emit(); await frames(4)
		check(bay.panel != null and not bay.panel.visible, "%s: Back to the plant puts the sheet back on its board" % lid)
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await _settle()
	if app.chrome.engine_phase() == "design": app.chrome.turn_key(true)
	await frames(30); await create_timer(0.5).timeout; await _settle()
	if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app)
	await _settle(); await create_timer(0.5).timeout; await _settle()
	check(float(app.plant_world.end_cover) > 100.0, "%s wide: the result card is docked at the right (end_cover %.0f)" % [lid, float(app.plant_world.end_cover)])
	var c1 := _cam()
	check(_same(c0, c1), "%s wide: the run and its result card leave the camera where it was (%s -> %s)" % [lid, _s(c0), _s(c1)])
	var host: Control = app.end_ui if app.end_ui != null and is_instance_valid(app.end_ui) else Control.new()   # Retry from the result card itself, so the card goes
	if not host.is_inside_tree(): root.add_child(host)
	await Printout._retry(app, host); await frames(12); await _settle()
	check(float(app.plant_world.end_cover) < 1.0, "%s wide: Retry closes the result card (end_cover %.0f)" % [lid, float(app.plant_world.end_cover)])
	var c2 := _cam()
	check(_same(c0, c2), "%s wide: Retry leaves the camera where it was (%s -> %s)" % [lid, _s(c0), _s(c2)])
	if is_instance_valid(host): host.queue_free()
