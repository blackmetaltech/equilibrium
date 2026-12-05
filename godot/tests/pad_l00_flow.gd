extends SceneTree
## Bug 141: L00 by pad alone at 1280x800 handheld, with real joypad events. D-pad left/right must walk the selection over the equipment
## (not only the cooler's handwheel), A on the converter finishes the coach step "Press A on the converter", up/down on the speed control picks 4x and 16x,
## and A there pauses. Prints PAD-L00-FLOW OK / PAD-L00-FLOW FAILED n.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func btn(b: int) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = true
	Input.parse_input_event(e); await frames(2)
	var u := InputEventJoypadButton.new(); u.button_index = b; u.pressed = false
	Input.parse_input_event(u); await frames(2)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", "")
	CbPad.enabled = true; CbLayout.forced = "handheld"
	check(Input.get_connected_joypads().is_empty(), "no machine joypad reaches this test (run via core/qa/run-flow.sh)")
	root.size = Vector2i(1280, 800)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1280, 800); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	check(CbLayout.kind == "handheld", "the layout is handheld (%s)" % CbLayout.kind)
	await _run()
	print("PAD-L00-FLOW checks=%d" % checks)
	print("PAD-L00-FLOW OK" if fails == 0 else "PAD-L00-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _sel() -> String:
	var l = app.look2; var ctl: Array = l.pad_list(l.lab)
	return str(ctl[clampi(l.pad_i, 0, ctl.size() - 1)][0])

func _walk_to(id: String) -> bool:
	for i in 24:
		if _sel() == id: return true
		await btn(JOY_BUTTON_DPAD_RIGHT)
	return _sel() == id

func _run() -> void:
	app.start_level("L00", true); await frames(8)
	var hud = app.look2.hud
	if hud._brief != null and hud._brief.shown: (hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	CbKit.pad_mode = true; await frames(3)
	var co = app.b.q("levelInfo").get("coach", null)
	check(co is Dictionary and int(co.get("step", 0)) == 1, "L00 coach is on step 1, the converter (%s)" % str(co))
	check(await _walk_to("converter"), "D-pad right walks the selection to the converter (now %s)" % _sel())
	await btn(JOY_BUTTON_A); await frames(4)
	co = app.b.q("levelInfo").get("coach", null)
	check(co is Dictionary and int(co.get("step", 0)) >= 2, "A on the converter finishes the coach step (%s)" % str(co))
	check(await _walk_to("wheel"), "the selection walks back to the cooler handwheel")
	check(await _walk_to("speed"), "the selection reaches the speed control (now %s)" % _sel())
	app.look2.hud.choose_speed(1); await frames(2)
	await btn(JOY_BUTTON_DPAD_UP); await frames(3)
	check(int(app.speed) == 2, "up on the speed control from 1x = 4x (index %d)" % int(app.speed))
	await btn(JOY_BUTTON_DPAD_UP); await frames(3)
	check(int(app.speed) == 3, "up again = 16x (index %d)" % int(app.speed))
	await btn(JOY_BUTTON_DPAD_DOWN); await frames(3)
	check(int(app.speed) == 2, "down = 4x again (index %d)" % int(app.speed))
	await btn(JOY_BUTTON_DPAD_UP); await frames(3)
	await btn(JOY_BUTTON_A); await frames(3)
	check(int(app.speed) == 0, "A on the speed control pauses (%d)" % int(app.speed))
	await btn(JOY_BUTTON_A); await frames(3)
	check(int(app.speed) > 0, "A again resumes (%d)" % int(app.speed))
