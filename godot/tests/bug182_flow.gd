extends SceneTree
## Bug 182 (QA, L24): the coolant set to 65 before commissioning showed 25.00 when the plate was opened after commissioning, with no word why. The reset is the level's rule
## (the shift starts with a cold jacket, L24 beforeCommission), so it stays; what was wrong is that it was silent. The knob is set on the plate of R-103, the plant is commissioned
## (the value typed on the keypad, and the value nudged with the - / + keys): the engine holds the value until then, the commissioning message says the coolant went back to 25 and
## from what, and the plate reopened shows the 25 the engine holds.
## Prints BUG182-FLOW checks=N and BUG182-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String) -> void:
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
func engine_tc(id: String) -> float:
	for k in app.b.q("unitCard", [id]).knobs: if str(k.key) == "Tc": return float(k.disp.value)
	return -1.0

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	for wait_commit in [true, false]:
		await _run(wait_commit)
	print("BUG182-FLOW checks=%d" % checks)
	print("BUG182-FLOW OK" if fails == 0 else "BUG182-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(wait_commit: bool) -> void:
	var tag := "%s" % ("typed on the keypad" if wait_commit else "nudged")
	await level("L24"); Faceplate.attach(app)
	var cstr := "R-103"
	var f: Faceplate = Faceplate.open(app, cstr); await frames(6)
	var kc: Knob = f.knobs.get("Tc")
	check(kc != null, "%s: the coolant knob is on the plate" % tag)
	if kc == null: return
	kc.set_value(65.0); kc.changing.emit(65.0)
	if wait_commit: kc.committed.emit(65.0)   # the keypad's path: the number typed and OK
	else: kc._timer.start()   # a nudge or a drag: the commit follows 0.3 s later
	await get_root().get_tree().create_timer(0.6).timeout; await frames(3)
	if true:
		check(absf(engine_tc(cstr) - 65.0) < 1e-6, "%s: the engine holds 65 before commissioning (%.2f)" % [tag, engine_tc(cstr)])
	Faceplate.close_all(); await frames(3)
	var r: Dictionary = app.chrome.turn_key(true); await frames(6)
	var msg := str(r.get("message", ""))
	check(app.chrome.engine_phase() == "shift", "%s: the plant commissions (%s)" % [tag, msg])
	check(msg.contains("coolant") and msg.contains("65") and msg.contains("25"), "%s: the commissioning message says the coolant went back from 65 to 25 (%s)" % [tag, msg])
	await get_root().get_tree().create_timer(0.6).timeout; await frames(3)
	check(absf(engine_tc(cstr) - 25.0) < 1e-6, "%s: the engine holds the cold jacket's 25 after commissioning (%.2f)" % [tag, engine_tc(cstr)])
	var f2: Faceplate = Faceplate.open(app, cstr); await frames(6)
	var k2: Knob = f2.knobs.get("Tc")
	check(k2 != null and absf(k2.value - 25.0) < 1e-6, "%s: the plate shows what the engine holds, 25 (%.2f)" % [tag, k2.value if k2 != null else -1.0])
	Faceplate.close_all(); await frames(2)
