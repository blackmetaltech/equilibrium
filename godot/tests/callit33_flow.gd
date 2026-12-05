extends SceneTree
## L33 (bug 156): a call typed before run 001 is on the run 001 result: the CALL IT line is there, answered, and it can be read without scrolling the card away from the goals
## (it lies inside the visible part of the card's scroll). 1920x1080 and 1280x800. Prints CALLIT33-FLOW checks=N and OK / FAILED n.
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
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(4)
		await _run("%dx%d" % [sz.x, sz.y])
	print("CALLIT33-FLOW checks=%d" % checks)
	print("CALLIT33-FLOW OK" if fails == 0 else "CALLIT33-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(tag: String) -> void:
	app.start_level("L33", true); await frames(6); Notebook.close(app); await frames(3)
	var r: Dictionary = app.b.act("callIt", [200.0]); app.game_on_changed(); await frames(4)
	check(bool(r.get("ok", false)), "%s: the call is taken (%s)" % [tag, str(r.get("message", ""))])
	app.chrome.turn_key(true); app.game_on_changed(); await frames(40)
	var card = app.end_ui
	check(card != null and is_instance_valid(card), "%s: run 001 shows its result card" % tag)
	if card == null or not is_instance_valid(card): return
	var ci := (card as Node).find_child("CallIt", true, false) as Label
	check(ci != null, "%s: the result has a CALL IT line" % tag)
	if ci == null: return
	var cap := (card as Node).find_child("CallItCap", true, false) as Label
	check(ci.text.contains("200") and cap != null and cap.text.contains("CALL IT"), "%s: the hero figure carries the typed call under a CALL IT caption (%s)" % [tag, ci.text])
	var chip := (card as Node).find_child("CallChip", true, false)
	check(chip != null and (chip.find_child("Word", true, false) as Label).text in ["PASS", "FAIL"], "%s: the call has a PASS or FAIL chip with the word" % tag)
	var shown := str(app.chrome.intercom.last().get("text", ""))
	check(not shown.begins_with("Goal met"), "%s: the intercom does not repeat the goal line while the card is up (%s)" % [tag, shown])
	var sc: ScrollContainer = null
	var n: Node = ci
	while n != null:
		if n is ScrollContainer: sc = n as ScrollContainer; break
		n = n.get_parent()
	check(sc != null, "%s: the card scrolls" % tag)
	if sc != null:
		sc.scroll_vertical = 0; await frames(3)
		var cy := ci.get_global_rect().get_center().y
		check(cy >= sc.get_global_rect().position.y and cy <= sc.get_global_rect().end.y, "%s: the CALL IT line is in view without scrolling (y %.0f, card %.0f..%.0f)" % [tag, cy, sc.get_global_rect().position.y, sc.get_global_rect().end.y])
