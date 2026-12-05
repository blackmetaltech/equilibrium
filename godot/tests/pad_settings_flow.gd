extends SceneTree
## Bugs 143 and 144 (Settings) at 1280x800 handheld with real joypad events: the Settings Controls tab walks to its last row by D-pad (the scroll follows) before Close;
## the dropdown pop-up wears the game's theme.
## Prints PAD-SETTINGS-FLOW OK / PAD-SETTINGS-FLOW FAILED n.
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
	print("PAD-SETTINGS-FLOW checks=%d" % checks)
	print("PAD-SETTINGS-FLOW OK" if fails == 0 else "PAD-SETTINGS-FLOW FAILED %d" % fails)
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
	CbSettingsUI.tab = "Controls"; app.open_settings(); await frames(10)
	check(app.settings_ui != null and is_instance_valid(app.settings_ui), "Settings is open")
	var sc: ScrollContainer = app.settings_ui.find_children("*", "ScrollContainer", true, false)[0]
	var last_row: Control = null
	for l in sc.find_children("*", "Label", true, false):
		if (l as Label).text == "View": last_row = l
	check(last_row != null, "the Controls tab lists the pad's View key")
	var reached := false
	for i in 60:
		if _fo() == last_row: reached = true; break
		if _fn() == "Close": break
		await btn(JOY_BUTTON_DPAD_DOWN)
	check(reached, "D-pad down reaches the last pad row before Close (stopped on %s)" % _fn())
	await frames(4)
	if last_row != null:
		var vis := sc.get_global_rect().grow(2.0).encloses(last_row.get_global_rect())
		check(vis, "the scroll followed the focus: the last row is on screen")
	# 144: a dropdown's pop-up wears the theme
	CbSettingsUI.tab = "Display"; app.menus.settings(); await frames(3); app.open_settings(); await frames(8)
	var ob: Array = app.settings_ui.find_children("*", "OptionButton", true, false)
	check(not ob.is_empty(), "the Display tab has a dropdown")
	if not ob.is_empty():
		var pm: PopupMenu = (ob[0] as OptionButton).get_popup()
		check(pm.has_theme_stylebox_override("panel") and pm.has_theme_stylebox_override("hover") and pm.has_theme_color_override("font_color"), "the dropdown pop-up carries the game's theme")
