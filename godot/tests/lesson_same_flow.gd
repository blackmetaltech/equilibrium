extends SceneTree
## Bug 137 (hand play, L05): the receipt said "10.5 % SO2 at 978 C", Mara's log line "10 % at 940.2 C" for the same run. The log must not quote the commission-time
## numbers of a shift as if they were the run's: Mara says the lesson with the printout, from the same card, so the two always match.
## Run: godot --headless --path godot --script res://tests/lesson_same_flow.gd     Prints LESSON-SAME-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func lesson_lines() -> Array:
	var out := []
	for l in app.chrome.intercom.lines:
		if str(l.text).contains("Burning sulfur is a heat source"): out.append(str(l.text))
	return out

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	app.start_level("L05", true); await frames(4)
	Notebook.close(app); await frames(3)
	var acts := [["placeUnit", ["compressor", 4, 4, 0]], ["placeUnit", ["mixer", 10, 2, 0]], ["placeUnit", ["burner", 14, 0, 0]], ["placeUnit", ["boiler", 18, 0, 0]], ["placeUnit", ["stack", 22, 2, 0]],
		["setFeed", ["F-102", {"flow": 800.0 * 1000.0 / 3600.0}]], ["setParam", ["B-106", "T", 420.0 + 273.15]],
		["connect", ["F-102", "out", "K-103", "in"]], ["connect", ["K-103", "out", "M-104", "in2"]], ["connect", ["F-101", "out", "M-104", "in1"]],
		["connect", ["M-104", "out", "R-105", "in"]], ["connect", ["R-105", "out", "B-106", "in"]], ["connect", ["B-106", "out", "Z-107", "in"]]]
	for a in acts: app.b.act(a[0], a[1])
	app.game_on_changed(); await frames(3)
	var r: Dictionary = app.b.act("commission", []); app.game_on_changed(); await frames(6)
	check(bool(r.get("ok", false)), "setup: the plant commissions (%s)" % str(r.get("message", "")))
	# the player retunes the air during the shift, then the shift runs out
	app.b.act("setFeed", ["F-102", {"flow": 1000.0 * 1000.0 / 3600.0}]); app.game_on_changed(); await frames(3)
	for i in 30:
		app.b.act("tick", [10]); app.game_on_changed(); await frames(1)
		if str(app.b.g.get("status", "playing")) != "playing": break
	await frames(6)
	var rc = PaperStrings.q(app, "resultCard")
	check(rc is Dictionary and str(rc.get("lesson", "")) != "", "the shift ended with a result card that has a lesson")
	var before := lesson_lines()
	check(before.is_empty() or before.all(func(t): return t == str(rc.lesson)), "no log line quotes commission-time numbers (%s)" % str(before))
	Printout.open(app); await frames(4)
	var ll := lesson_lines()
	check(ll.has(str(rc.lesson)), "after the printout opens the log carries the card's own lesson line (%d lesson lines)" % ll.size())
	check(ll.all(func(t): return t == str(rc.lesson)), "every lesson line in the log is the card's (%s)" % str(ll))
	print("LESSON-SAME-FLOW checks=%d" % checks)
	print("LESSON-SAME-FLOW OK" if fails == 0 else "LESSON-SAME-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
