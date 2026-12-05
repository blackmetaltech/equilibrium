extends SceneTree
## Bug 170 (hand play 6, L09): "-885.3" for "heat released" was refused as "outside the scale" with no word that the sign was the issue.
## Run: godot --headless --path godot --script res://tests/bug170_flow.gd     Prints BUG170-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func press(pad: Node, name: String) -> void:
	var b := pad.find_child(name, true, false) as Button
	check(b != null, "key %s exists" % name)
	if b != null: b.pressed.emit()
	await frames(1)
func entry(title: String, lo: float, digits: Array, neg: bool) -> String:
	Knob.keypad(app, title, "kJ/mol", "", lo, 2000.0, func(_v: float): pass); await frames(3)
	var pad: Node = app.root.get_node_or_null("keypad")
	check(pad != null, "the keypad opens")
	if pad == null: return ""
	for d in digits: await press(pad, "Key_" + str(d))
	if neg: await press(pad, "Key_pm")
	var enter := func() -> void:
		for c in pad.find_children("*", "Button", true, false): if (c as Button).text == PaperStrings.t("KEYPAD_OK"): (c as Button).pressed.emit(); return
	enter.call(); await frames(2)
	var reason := pad.find_child("Reason", true, false) as Label
	var txt: String = reason.text if reason != null else "(no reason label)"
	pad.queue_free(); await frames(2)
	return txt

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	var t1: String = await entry("Called it: heat released by CH4, kJ/mol", 0.0, [8, 8, 5], true)
	check(t1.to_lower().contains("positive"), "a negative heat released says it wants a positive number (got '%s')" % t1)
	var t2: String = await entry("Called it: heat released by CH4, kJ/mol", 0.0, [9, 9, 9, 9, 9], false)
	check(t2.contains("outside the scale") and not t2.to_lower().contains("positive"), "a too-big number keeps the scale message (got '%s')" % t2)
	var t3: String = await entry("Called it: pressure", 0.0, [5], true)
	check(t3.to_lower().contains("positive"), "any negative entry on a non-negative scale names the sign (got '%s')" % t3)
	print("BUG170-FLOW checks=%d" % checks)
	print("BUG170-FLOW OK" if fails == 0 else "BUG170-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
