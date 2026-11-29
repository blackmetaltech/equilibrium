extends SceneTree
## Round 4 (BUGS 24, 28), the lab home. Every job's briefing card, at 1920x1080, 1600x900 and 1280x800:
##  - its title is on it and inside the window, the whole card is inside the window;
##  - a job with a Call it has the answer box on the card (and it works: the engine takes the call), so Start work does not ask "You haven't predicted yet".
## Run: godot --headless --path godot --script res://tests/fix35_flow.gd
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", ""); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	CbLayout.forced = "desktop"
	for sz in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 800)]:
		root.size = sz; await frames(10)
		await _cards(sz)
		await _answer(sz)
	print("FIX35-FLOW checks=%d" % checks)
	print("FIX35-FLOW OK" if fails == 0 else "FIX35-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _ids() -> Array:
	var out: Array = []
	for l in app.b.levels(): out.append(str((l as Dictionary).get("id", "")))
	return out

func _cards(sz: Vector2i) -> void:
	for i in 300:
		if LabHome.is_up(): break
		await frames(1)
	check(LabHome.is_up(), "the lab is up (%dx%d)" % [sz.x, sz.y])
	if not LabHome.is_up(): return
	var ids := _ids()
	check(ids.size() >= 40, "the engine lists the jobs (%d)" % ids.size())
	var with_call := 0; var win := Rect2(Vector2.ZERO, Vector2(sz))
	for id in ids:
		if id == "CAREER": continue
		var tag := " (%s %dx%d)" % [id, sz.x, sz.y]
		var ok: bool = LabHome.brief(app, null, id); await frames(4)
		var card = app.root.get_node_or_null("homecard")
		check(ok and card != null, "the card opens" + tag)
		if card == null: continue
		var title := card.find_child("CardTitle", true, false) as Label
		check(title != null and title.text != "", "the card has its title" + tag)
		if title != null: check(win.encloses(title.get_global_rect()), "the title is inside the window %s%s" % [str(title.get_global_rect()), tag])
		var panel := card.find_child("*", false, false)
		var r := (card as Control).get_global_rect()
		for c in card.find_children("*", "PanelContainer", true, false):
			r = (c as Control).get_global_rect(); break
		check(win.grow(1.0).encloses(r), "the card is inside the window %s%s" % [str(r), tag])
		var has_call := card.find_child("CardCallIt", true, false) != null
		var li: Dictionary = app.b.q("levelInfo")
		check(has_call == (li.get("callIt") is Dictionary and str((li.callIt as Dictionary).get("prompt", "")) != ""), "the Call it line is there exactly when the level has a call" + tag)
		if has_call:
			with_call += 1
			var an := card.find_child("CardAnswer", true, false) as Control
			check(an != null and an.is_visible_in_tree() and win.encloses(an.get_global_rect()), "the answer box is on the card, on screen" + tag)
		card.queue_free(); await frames(3)
	check(with_call >= 10, "enough jobs have a call to check (%d) at %dx%d" % [with_call, sz.x, sz.y])

## The box takes a call: tap it, type 70, Enter; the engine has the call (so Start work does not ask again) and the card says so.
func _answer(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	var ok: bool = LabHome.brief(app, null, "LIB_ETHYL_ACETATE"); await frames(4)
	var card = app.root.get_node_or_null("homecard")
	check(ok and card != null, "the ethyl acetate card opens" + tag)
	if card == null: return
	var an := card.find_child("CardAnswer", true, false) as Control
	check(an != null, "it has the answer box" + tag)
	if an == null: return
	an.tapped.emit(); await frames(4)
	check(app.root.get_node_or_null("keypad") != null, "tapping the box opens the keypad" + tag)
	for k in [[KEY_7, 55], [KEY_0, 48], [KEY_ENTER, 0]]:
		var e := InputEventKey.new(); e.keycode = k[0]; e.physical_keycode = k[0]; e.unicode = k[1]; e.pressed = true; Input.parse_input_event(e)
		var r := InputEventKey.new(); r.keycode = k[0]; r.physical_keycode = k[0]; r.pressed = false; Input.parse_input_event(r)
		await frames(2)
	await frames(3)
	var ci: Dictionary = (app.b.q("levelInfo") as Dictionary).get("callIt", {})
	check(bool(ci.get("answered", false)) and absf(float(ci.get("value", 0.0)) - 70.0) < 0.01, "the engine has the call (%s)%s" % [str({"answered": ci.get("answered"), "value": ci.get("value")}), tag])
	var note := card.find_child("CardCallNote", true, false) as Label
	check(note != null and note.text.begins_with("predicted"), "the card says it was taken (%s)%s" % [note.text if note != null else "-", tag])
	card.queue_free(); await frames(3)
