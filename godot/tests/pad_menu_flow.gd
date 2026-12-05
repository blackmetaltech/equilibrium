extends SceneTree
## Bugs 143 and 144 at 1280x800 handheld with real joypad events: B in the Notebook steps back to the pause menu; D-pad presses with a menu open never
## reach the plant (the cooler wheel and the selection stay); 
## the console shows pad glyphs, not keyboard keys; the set-point hint reads the dial's number.
## Prints PAD-MENU-FLOW OK / PAD-MENU-FLOW FAILED n.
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
	await _run()
	print("PAD-MENU-FLOW checks=%d" % checks)
	print("PAD-MENU-FLOW OK" if fails == 0 else "PAD-MENU-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _fo() -> Control: return root.gui_get_focus_owner()
func _fn() -> String: return str(_fo().name) if _fo() != null else "(none)"
func _menu_open() -> bool: return app.menu_ui != null and is_instance_valid(app.menu_ui) and not app.menu_ui.is_queued_for_deletion()

func _walk_menu_to(nm: String) -> bool:
	for i in 14:
		if _fn() == nm: return true
		await btn(JOY_BUTTON_DPAD_DOWN)
	return _fn() == nm

func _run() -> void:
	app.start_level("L00", true); await frames(8)
	var hud = app.look2.hud
	if hud._brief != null and hud._brief.shown: (hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	app.pad.set_active(true); await frames(4)
	var lab = app.look2.lab
	# 144: the console's hint is the pad's
	var kh: Label = hud.find_child("KeyHint", true, false)
	check(kh != null and not kh.text.contains("X x-ray") and kh.text.contains("LB/RB"), "the console hint shows pad glyphs on a handheld (%s)" % (kh.text if kh != null else "none"))
	# 144: the wheel hint reads the dial's number
	var k0: float = lab.wheel_k
	var dial = hud._dial
	var ctl: Array = app.look2.pad_list(lab)
	for i in ctl.size():
		if str(ctl[i][0]) == "wheel": app.look2.pad_i = i
	await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await frames(40)
	var hint: String = lab.pad_value("wheel")
	var dial_txt := str(int(round(HoloTheme.c_of(dial._shown_k))))
	check(hint.begins_with("set %s " % dial_txt), "the wheel hint (%s) and the dial (%s) show the same number" % [hint, dial_txt])
	check(not hint.contains("drag"), "the pad's hint does not talk of dragging (%s)" % hint)
	# 143: Start -> Notebook -> B comes back to the pause menu
	await btn(JOY_BUTTON_START); await frames(6)
	check(_menu_open(), "Start opens the pause menu")
	# 143: with the menu open the pad never reaches the plant
	var k1: float = lab.wheel_k; var pi: int = app.look2.pad_i
	for b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_X]: await btn(b)
	check(_menu_open() and lab.wheel_k == k1 and app.look2.pad_i == pi, "D-pad on the pause menu leaves the cooler (%.0f -> %.0f) and the selection alone" % [k1, lab.wheel_k])
	check(await _walk_menu_to("Strip_notebook"), "the D-pad walks the menu to Notebook (%s)" % _fn())
	await btn(JOY_BUTTON_A); await frames(10)
	check(app.root.get_node_or_null("notebook") != null and not _menu_open(), "A on Notebook opens the notebook")
	await btn(JOY_BUTTON_B); await frames(10)
	check(app.root.get_node_or_null("notebook") == null and _menu_open(), "B in the notebook steps back to the pause menu")
	for b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]: await btn(b)
	check(lab.wheel_k == k1, "still no turn of the cooler after coming back (%.0f)" % lab.wheel_k)
