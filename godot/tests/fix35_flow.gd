extends SceneTree
## Round 4 (BUGS 24, 28), the lab home. Every job's briefing card, at 1920x1080, 1600x900 and 1280x800:
##  - its title is on it and inside the window, the whole card is inside the window;
##  - a job with a Call it has the answer box on the card (and it works: the engine takes the call), so Start work does not ask "You haven't predicted yet".
##  #24: a commission that misses its goals on a level without a shift (L01 half N2, L10 at 25 bar, L35 heat before the circulator) shows its printout, like a lost run does.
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
	CbLayout.forced = ""; root.size = Vector2i(1600, 900); await frames(6)
	await _misses()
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

func _acts(list: Array) -> void:
	for a in list:
		var r: Dictionary = app.b.act(str(a[0]), a[1])
		if not bool(r.get("ok", false)): check(false, "setup act %s refused: %s" % [str(a[0]), str(r.get("message", ""))])

## The printout (either look: the paper dock or the lab card) is on screen: the shell holds it as end_ui, or the lab HUD shows its EndCard.
func _card_up() -> bool:
	if app.end_ui != null and is_instance_valid(app.end_ui): return true
	var l2 = app.get("look2")
	if l2 != null and l2.get("hud") != null:
		var e = l2.hud.get("_end")
		return e != null and is_instance_valid(e) and bool(e.get("shown"))
	return false

func _misses() -> void:
	var cases := {
		"L01": [["placeUnit", ["feed", 0, 0, 0]], ["placeUnit", ["feed", 0, 4, 0]], ["placeUnit", ["mixer", 4, 2, 0]], ["placeUnit", ["stoich_reactor", 8, 0, 0]], ["placeUnit", ["nh3_sep", 14, 0, 0]], ["placeUnit", ["product", 18, 0, 0]], ["placeUnit", ["vent", 18, 4, 0]],
			["setBank", ["F-101", "N2", 70.05]], ["setBank", ["F-102", "H2", 30.24]], ["connect", ["F-101", "out", "M-103", "in1"]], ["connect", ["F-102", "out", "M-103", "in2"]], ["connect", ["M-103", "out", "R-104", "in"]],
			["connect", ["R-104", "out", "D-105", "in"]], ["connect", ["D-105", "liq", "T-106", "in"]], ["connect", ["D-105", "vap", "Y-107", "in"]]],
		"L10": [["placeUnit", ["compressor", 8, 2, 0]], ["placeUnit", ["eq_reactor", 12, 0, 0]], ["placeUnit", ["nh3_sep", 17, 0, 0]], ["placeUnit", ["product", 21, 0, 0]], ["placeUnit", ["vent", 21, 4, 0]],
			["setParam", ["K-102", "P", 25.0e5]], ["setParam", ["K-102", "stages", 1]], ["setParam", ["R-103", "T", 653.15]], ["connect", ["F-101", "out", "K-102", "in"]], ["connect", ["K-102", "out", "R-103", "in"]],
			["connect", ["R-103", "out", "D-104", "in"]], ["connect", ["D-104", "liq", "T-105", "in"]], ["connect", ["D-104", "vap", "Y-106", "in"]]],
		"L35": [["levelAct", ["add", "heat_slow"]], ["levelAct", ["add", "cool_on"]]],
	}
	for id in cases:
		var tag := " (%s)" % id
		app.start_level(id, true); await frames(6); Notebook.close(app); await frames(3)
		_acts(cases[id]); app.game_on_changed(); await frames(4)
		check(not _card_up(), "no printout before the commission" + tag)
		app.chrome.turn_key(true); app.game_on_changed(); await frames(30)
		var li: Dictionary = app.b.q("levelInfo")
		check(str(app.b.g.get("status", "")) == "playing" and str(li.get("phase", "")) == "commissioned", "the miss leaves the job open, commissioned (%s/%s)%s" % [str(app.b.g.get("status", "")), str(li.get("phase", "")), tag])
		check(_card_up(), "the miss shows its printout (%s)%s" % ["paper" if app.end_ui != null else "lab card", tag])
		check(str((app.b.q("resultCard") as Dictionary).get("verdictKey", "")) != "" and bool((app.b.q("resultCard") as Dictionary).get("notMet", false)), "and it says goals not met" + tag)
