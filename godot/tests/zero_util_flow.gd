extends SceneTree
## Bug 211 (hand play, L25): a cooler on "None (adiabatic)" showed a red "0 kW" error with no hint why. It now says in plain words that a cooler needs a utility and which ones,
## and a heater on none says the same with its own utilities.
## Run: godot --headless --path godot --script res://tests/zero_util_flow.gd     Prints ZERO-UTIL-FLOW checks=N, OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(4)
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(2)
	for spec in [["cooler", 6, 2, "cooling water"], ["heater", 12, 2, "fired"]]:
		var r: Dictionary = app.b.act("placeUnit", [spec[0], spec[1], spec[2], 0]); app.game_on_changed(); await frames(3)
		var id := str(r.get("id", ""))
		Faceplate.open(app, id); await frames(4)
		var fp = Faceplate.plates.get(id)
		check(fp != null and fp._warn != null, "%s faceplate opens" % spec[0])
		if fp == null: continue
		var t := str(fp._warn.text)
		check(t.begins_with("This %s does 0 kW" % spec[0]), "%s: the warning names the unit (%s)" % [spec[0], t])
		check(t.contains("needs a utility"), "%s: it says in plain words that the part needs a utility (%s)" % [spec[0], t])
		check(t.contains(spec[3]), "%s: it names a utility that works (%s)" % [spec[0], t])
	print("ZERO-UTIL-FLOW checks=%d" % checks)
	print("ZERO-UTIL-FLOW OK" if fails == 0 else "ZERO-UTIL-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
