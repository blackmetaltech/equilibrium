extends SceneTree
## Bug 142: the concept card by pad alone at 1280x800 handheld, real joypad events. On open and on every step change the focus is on an
## enabled control (the guess chip / Show / Next, never the disabled Back), A moves on at once, the focus ring is a thick bright border,
## and after a dialog closes some control holds focus. Prints PAD-PRIMER-FLOW OK / PAD-PRIMER-FLOW FAILED n.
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
	print("PAD-PRIMER-FLOW checks=%d" % checks)
	print("PAD-PRIMER-FLOW OK" if fails == 0 else "PAD-PRIMER-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _fo() -> Control: return root.gui_get_focus_owner()
func _fn() -> String: return str(_fo().name) if _fo() != null else "(none)"
func _ok_focus() -> bool:
	var f := _fo()
	return f is BaseButton and not (f as BaseButton).disabled and f.is_visible_in_tree()

func _run() -> void:
	app.start_level("L00", true); await frames(8)
	var hud = app.look2.hud
	if hud._brief != null and hud._brief.shown: (hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	app.pad.set_active(true); await frames(3)   # the first pad press switches pad mode on, as in play
	CbKit.pad_mode = true
	var id := str(PrimerCard.all_ids(app)[0])
	PrimerCard.open(app, [id], Callable(), true); await frames(6)
	check(PrimerCard.is_open(), "the card is open")
	check(_ok_focus(), "on open the focus is an enabled key (%s)" % _fn())
	var steps := PrimerCard.steps_of(app, id)
	for s in steps + 1:
		check(_ok_focus(), "step %d: the focus is an enabled control (%s)" % [PrimerCard.step, _fn()])
		if PrimerCard.is_open() and _fo() != null and PrimerCard.panel() != null:
			var sb: StyleBox = _fo().get_theme_stylebox("focus")
			check(sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_left >= 3 and (sb as StyleBoxFlat).border_color.a >= 0.99 and (sb as StyleBoxFlat).border_color.get_luminance() >= 0.6, "the focus ring is a thick, solid, bright border on %s" % _fn())
		var before := PrimerCard.step + PrimerCard.page * 100
		check(_fn() == "PrimerNext", "A goes straight to Next on step %d (%s)" % [PrimerCard.step, _fn()])
		await btn(JOY_BUTTON_A); await frames(4)
		if not PrimerCard.is_open(): break
		check(PrimerCard.step + PrimerCard.page * 100 > before, "A moved the card on (step %d)" % PrimerCard.step)
	check(not PrimerCard.is_open(), "the last Next closed the card")
	await frames(4)
	# a dialog closing: the Concepts list -> a card (A) -> B -> the list is back with a control focused; then B closes the list, leaving the pad usable
	PrimerList.open(app); await frames(6)
	check(_ok_focus(), "the Concepts list opens with a key focused (%s)" % _fn())
	await btn(JOY_BUTTON_A); await frames(6)
	check(PrimerCard.is_open() and _fn() == "PrimerNext", "A on a list row opens its card on Next (%s)" % _fn())
	await btn(JOY_BUTTON_B); await frames(8)
	check(PrimerList.is_open(), "B on the card comes back to the list")
	check(_ok_focus() and PrimerList.is_open() and app.modal().is_ancestor_of(_fo()), "back on the list a row is focused (%s)" % _fn())
