extends SceneTree
## Round 4 (Lena's mouse playtest, BUGS 18-35). One flow, one section per bug:
##  #18 a key's tooltip wraps inside a narrow box (the Career's Choose A strip ran past both screen edges);
##  #19 an armed Choose key says so, and Advance never lapses an armed choice without saying so first.
## Run: godot --headless --path godot --script res://tests/fix34_flow.gd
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
func view() -> Dictionary: return app.b.q("levelView")
func refresh() -> void:
	app.lvbay.refresh(true); await frames(4)
func board() -> CareerBoard: return app.lvbay.panel as CareerBoard

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = sz; await frames(4)
		await _career_choose(sz)
	print("FIX34-FLOW checks=%d" % checks)
	print("FIX34-FLOW OK" if fails == 0 else "FIX34-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## #18 / #19: the decision card on the contract seed (its Choose A buys, so it asks twice).
func _career_choose(sz: Vector2i) -> void:
	app.pinned_seed = 4
	await level("CAREER"); await refresh()
	var b := board(); var tag := " (%dx%d)" % [sz.x, sz.y]
	var ka := b.find_child("Choose_A", true, false) as Button
	check(ka != null, "Choose A exists" + tag)
	if ka == null: return
	# #18: the tooltip is a wrapped box, never one line as wide as the text
	check(ka.tooltip_text.length() > 120, "the key has a long tooltip (%d chars)%s" % [ka.tooltip_text.length(), tag])
	var tip: Control = ka._make_custom_tooltip(ka.tooltip_text)
	check(tip != null, "a key makes its own wrapped tooltip" + tag)
	if tip != null:
		root.add_child(tip); await frames(3)
		var w := tip.get_combined_minimum_size().x
		check(w <= 480.0 and w < float(sz.x) * 0.5, "the tooltip is a narrow box (%.0f px)%s" % [w, tag])
		check(tip.get_combined_minimum_size().y > 60.0, "and it wrapped onto several lines (%.0f px high)%s" % [tip.get_combined_minimum_size().y, tag])
		tip.queue_free()
	# #19: first press arms, visibly
	var t0 := ka.text
	ka.pressed.emit(); await frames(4); b = board()
	ka = b.find_child("Choose_A", true, false) as Button
	check(ka != null and ka.text.begins_with("Press again"), "one press arms Choose A and the key says Press again (%s)%s" % [ka.text if ka != null else "-", tag])
	check(b.find_child("DecisionArmed", true, false) != null, "and the card says what is waiting" + tag)
	# Advance must not silently lapse the armed choice
	var m0 := int(view().dashboard.month)
	var a1 := b.find_child("Advance1", true, false) as Button
	a1.pressed.emit(); await frames(8); b = board()
	check(int(view().dashboard.month) == m0 and bool(view().dashboard.decision.pending), "Advance with an armed choice does not lapse it, the month stays (%d)%s" % [int(view().dashboard.month), tag])
	var warn := b.find_child("DecisionLapseWarn", true, false) as Label
	check(warn != null and warn.text.contains("lapse"), "and it says the choice would lapse" + tag)
	var tr := (warn.get_global_rect() if warn != null else Rect2())
	check(warn != null and tr.position.x >= 0.0 and tr.end.x <= float(sz.x), "the line sits on screen" + tag)
	a1 = b.find_child("Advance1", true, false) as Button
	a1.pressed.emit(); await frames(14); b = board()
	check(int(view().dashboard.month) == m0 + 1, "a second Advance goes through (month %d)%s" % [int(view().dashboard.month), tag])

