extends SceneTree
## Bug 209 (hand play, L10): after a solve failure (an alarm before any run) the bottom-right controls (Commission knob, speed dial) jumped left to about x=640 and the next click
## hit the log button. The keys and the dial keep their place whether the bar shows the annunciator or not, at 1280x800 and 1600x900.
## Run: godot --headless --path godot --script res://tests/keys_stay_flow.gd     Prints KEYS-STAY-FLOW checks=N, OK / FAILED n.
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
	for sz in [Vector2i(1280, 800), Vector2i(1600, 900)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		await _level("L10", sz)
	print("KEYS-STAY-FLOW checks=%d" % checks)
	print("KEYS-STAY-FLOW OK" if fails == 0 else "KEYS-STAY-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _level(lid: String, sz: Vector2i) -> void:
	BuildKeeper.run_prior.erase(lid)
	app.start_level(lid, true); await frames(8); Notebook.close(app); await frames(3)
	var ch: EqConsole = app.chrome
	var x0: float = ch.keys.get_global_rect().position.x
	var r0: float = ch.keys.get_global_rect().end.x
	check(x0 > sz.x * 0.4, "%s %s: the keys stand in the right half before the alarm (x %.0f)" % [lid, str(sz), x0])
	ch.qa_li = {"id": lid, "phase": "design", "annunciators": [{"key": "vent", "legend": "SOLVE FAIL", "state": "critical"}, {"key": "goal", "legend": "GOAL MET", "state": "off"}]}
	ch.refresh(); await frames(4)
	check(ch.annunciator.visible and not ch.recorder.visible, "%s %s: setup: the alarm is up before any run" % [lid, str(sz)])
	var x1: float = ch.keys.get_global_rect().position.x
	check(absf(x1 - x0) < 2.0 and absf(ch.keys.get_global_rect().end.x - r0) < 2.0, "%s %s: the keys stay in place when the alarm shows (x %.0f -> %.0f)" % [lid, str(sz), x0, x1])
	ch.qa_li = {}; ch.refresh(); await frames(2)
