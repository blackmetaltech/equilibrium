extends SceneTree
## E2: the key switch (DESIGN - COMMISSION - RUN) turns by pad. With the key focused, D-pad right turns it forward (DESIGN -> COMMISSION -> RUN) and left turns COMMISSION back to
## DESIGN; at the ends the press is not taken (right at RUN walks on to the speed dial, left at RUN never stops a run). The focus ring is drawn. All events are real
## InputEventJoypadButton events through Input.parse_input_event. L01 is built through the engine (pad_build_flow walks the build itself by pad).
## Prints PAD-KEY-FLOW checks=N and PAD-KEY-FLOW OK / FAILED n.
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
func focus() -> Control: return root.gui_get_focus_owner()

const L01_BUILD := [["callIt", [30.24]], ["placeUnit", ["feed", 0, 0, 0]], ["placeUnit", ["feed", 0, 4, 0]], ["placeUnit", ["mixer", 4, 2, 0]], ["placeUnit", ["stoich_reactor", 8, 0, 0]],
	["placeUnit", ["nh3_sep", 14, 0, 0]], ["placeUnit", ["product", 18, 0, 0]], ["placeUnit", ["vent", 18, 4, 0]], ["setBank", ["F-101", "N2", 140.1]], ["setBank", ["F-102", "H2", 30.24]],
	["connect", ["F-101", "out", "M-103", "in1"]], ["connect", ["F-102", "out", "M-103", "in2"]], ["connect", ["M-103", "out", "R-104", "in"]], ["connect", ["R-104", "out", "D-105", "in"]],
	["connect", ["D-105", "liq", "T-106", "in"]], ["connect", ["D-105", "vap", "Y-107", "in"]]]

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbPad.enabled = true; CbLayout.forced = "desktop"
	check(Input.get_connected_joypads().is_empty(), "no machine joypad reaches this test (run via scripts/flows.sh)")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1920, 1080); await frames(4)
	app.start_level("L01", true); await frames(12)
	for i in 80:   # the notebook opens a few frames after the start; the call is made through the engine, so it is put away
		if app.modal() != null: break
		await frames(5)
	for a in L01_BUILD: app.b.act(a[0], a[1])
	app.game_on_changed()
	if app.modal() != null: Notebook.close(app)
	await frames(6)
	var ch = app.chrome
	var key: Control = ch.keys.key
	# the pad is in use: the key takes the focus (what the D-pad walk ends on; pad_build_flow walks there) and shows its ring
	CbPad.enabled = true; app.pad.set_active(true); await frames(3)
	key.grab_focus(); await frames(3)
	check(focus() == key, "the key holds the focus (%s)" % str(focus().name) if focus() != null else "none")
	check(ch.engine_phase() == "design" and ch.keys.pos == 0, "the key stands at DESIGN (phase %s)" % ch.engine_phase())
	await btn(JOY_BUTTON_DPAD_RIGHT); await frames(4)
	print("  after right 1: phase ", ch.engine_phase(), " pos ", ch.keys.pos, " status ", app.b.g.get("status", ""))
	check(ch.engine_phase() != "design" and ch.keys.pos >= 1, "D-pad right turns the key out of DESIGN (phase %s, pos %d)" % [ch.engine_phase(), ch.keys.pos])
	check(focus() == key, "the focus stays on the key after the turn")
	if ch.keys.pos == 1:   # a job with no shift stops at COMMISSION (the first run follows a winning commission): left turns it back
		await btn(JOY_BUTTON_DPAD_LEFT); await frames(4)
		print("  after left: phase ", ch.engine_phase(), " pos ", ch.keys.pos)
		check(ch.engine_phase() == "design" and ch.keys.pos == 0, "D-pad left turns the key from COMMISSION back to DESIGN (phase %s, pos %d)" % [ch.engine_phase(), ch.keys.pos])
		check(focus() == key, "the focus stays on the key after turning back")
		await btn(JOY_BUTTON_DPAD_RIGHT); await frames(4)
		check(ch.engine_phase() != "design" and ch.keys.pos >= 1, "D-pad right turns it forward again (phase %s, pos %d)" % [ch.engine_phase(), ch.keys.pos])
	var p1 := str(ch.engine_phase())
	var pos1: int = ch.keys.pos
	await btn(JOY_BUTTON_DPAD_LEFT); await frames(4)
	print("  after left 2: phase ", ch.engine_phase(), " pos ", ch.keys.pos)
	if pos1 == 2: check(ch.keys.pos == 2 and ch.engine_phase() == p1, "left at RUN does not stop the run (phase %s, pos %d)" % [ch.engine_phase(), ch.keys.pos])
	# the ends of the turn, on the widget itself (a shift job's key stands at RUN; the events are the pad's D-pad buttons): nothing is taken there, so the focus walks on
	var asked := []
	ch.keys.goto_requested.connect(func(i: int): asked.append(i))
	for case in [[2, JOY_BUTTON_DPAD_RIGHT, []], [2, JOY_BUTTON_DPAD_LEFT, []], [0, JOY_BUTTON_DPAD_LEFT, []], [0, JOY_BUTTON_DPAD_RIGHT, [1]], [1, JOY_BUTTON_DPAD_RIGHT, [2]], [1, JOY_BUTTON_DPAD_LEFT, [0]]]:
		asked.clear(); key.pos = case[0]
		var ev := InputEventJoypadButton.new(); ev.button_index = case[1]; ev.pressed = true
		key._gui_input(ev)
		check(asked == case[2], "key at pos %d, D-pad %s asks for %s (asked %s)" % [case[0], "right" if case[1] == JOY_BUTTON_DPAD_RIGHT else "left", str(case[2]), str(asked)])
	check(key.focus_mode == Control.FOCUS_ALL, "the key can take the pad focus")
	print("PAD-KEY-FLOW checks=%d" % checks)
	print("PAD-KEY-FLOW OK" if fails == 0 else "PAD-KEY-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
