extends SceneTree
## Career UI defects from a hand playtest (bugs 183-188): after the Works is sold Retry starts a fresh Career and the board is no dead end; the last review card fits the window and
## keeps its Continue key; the yearly Choose A/B card is fully in view; a refused BOOK shows its reason beside the key; the end card, the review and the alert strip say true things.
## At 1280x800 and 1920x1080. Prints CAREERUI-FLOW checks=N and CAREERUI-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String) -> void:
	app.pinned_seed = 1003; CareerSave.clear()   # a new run each time (the saved-run question is the Retry check's)
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
func act(name: String, args: Array) -> Dictionary:
	var r: Dictionary = app.b.act("levelAct", [name] + args); app.game_on_changed(); return r
func view() -> Dictionary: return app.b.q("levelView")
func refresh() -> void:
	app.lvbay.refresh(true); await frames(4)
func board() -> CareerBoard: return app.lvbay.panel as CareerBoard
func all_text(n: Node) -> String:
	var s := ""
	if n is Label: s += (n as Label).text + "\n"
	if n is Button: s += (n as Button).text + "\n"
	for c in n.get_children(): s += all_text(c)
	return s
## True when `c` lies whole inside the window and inside every scroll that holds it.
func in_view(c: Control) -> bool:
	if c == null or not c.is_visible_in_tree(): return false
	var r := c.get_global_rect()
	if not Rect2(Vector2(-1, -1), Vector2(root.size) + Vector2(2, 2)).encloses(r): return false
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer and not (p as ScrollContainer).get_global_rect().grow(1.0).encloses(r): return false
		p = p.get_parent()
	return true
func year_end(want_year: int) -> Node:
	for i in 80:
		var d: Dictionary = view().dashboard
		if d.decision is Dictionary and bool((d.decision as Dictionary).get("pending", false)): act("answer", [0 if i % 2 == 0 else 1])
		if bool(d.needsAck): await create_timer(1.2).timeout; board().continue_anyway()
		else: board().advance_months(3)
		await frames(14)
		var h := root.find_child("career_year_review", true, false)
		if h != null and h.is_inside_tree() and not h.is_queued_for_deletion() and all_text(h).contains("YEAR %d REVIEW" % want_year): return h
		if h != null and h.is_inside_tree() and not h.is_queued_for_deletion():
			var go := h.find_child("YearReviewContinue", true, false) as Button
			if go != null: go.pressed.emit(); await frames(4)
		if str(view().dashboard.ending) != "": break
	return null

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	var backup := ""
	if FileAccess.file_exists(CareerSave.engine_file()): backup = FileAccess.get_file_as_string(CareerSave.engine_file())
	CareerSave.force = true; CareerSave.path = "user://eq_career_resume_cui_test.json"; CareerSave.clear()   # the Career file is written as in play: a sold Works must not come back from it
	CareerIncident.path = "user://eq_career_incident_cui_test.json"; CareerIncident.clear()
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = sz; await frames(4)
		await _decision_card(sz); await _book_reason(sz); await _labels(sz); await _end_ahead(sz); await _sold(sz)
	if backup != "":
		var f := FileAccess.open(CareerSave.engine_file(), FileAccess.WRITE); f.store_string(backup); f.close()
	CareerSave.clear(); CareerIncident.clear(); CareerSave.force = false
	print("CAREERUI-FLOW checks=%d" % checks)
	print("CAREERUI-FLOW OK" if fails == 0 else "CAREERUI-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## After a yearly stop the Choose A / Choose B keys are both whole in view.
func _decision_card(sz: Vector2i) -> void:
	await level("CAREER"); await refresh()
	var tag := " (%dx%d)" % [sz.x, sz.y]
	var h := await year_end(1)
	if h != null:
		var rtxt := all_text(h)
		check(not rtxt.contains("LAST YEAR'S CARD") and rtxt.contains("This year's card"), "the year-1 review has no last year's card" + tag)
		var go := h.find_child("YearReviewContinue", true, false) as Button
		check(in_view(go), "the year-1 review's Continue is in view" + tag)
		check(h.find_child("career_year_review", true, false) == null and (h as Control).get_global_rect().size.y <= root.size.y, "the review card fits the window" + tag)
		if go != null: go.pressed.emit(); await frames(4)
	await refresh()
	var b := board()
	check(bool(view().dashboard.decision.pending), "a yearly decision waits after the stop" + tag)
	for lab in ["A", "B"]:
		var k := b.find_child("Choose_" + lab, true, false) as Button
		check(in_view(k), "Choose %s is whole in view%s: %s" % [lab, tag, str(k.get_global_rect()) if k != null else "missing"])

## BOOK without a catalyst charge: the reason is next to the key and in view.
func _book_reason(sz: Vector2i) -> void:
	await level("CAREER"); act("answer", [1]); await refresh()
	var tag := " (%dx%d)" % [sz.x, sz.y]
	var b := board(); b.open_all(); await frames(4); b = board()
	var kb := b.find_child("Book_nh3", true, false) as Button
	check(kb != null, "the Book key exists" + tag)
	if kb == null: return
	b.scroll.ensure_control_visible(kb); await frames(3)   # the player has the key on screen when it is pressed
	kb.pressed.emit(); await frames(8); b = board()
	var bm := b.find_child("BookMsg_nh3", true, false) as Label
	kb = b.find_child("Book_nh3", true, false) as Button
	check(bm != null and in_view(bm), "the BOOK refusal is in view%s: %s" % [tag, str(bm.get_global_rect()) if bm != null else "missing"])
	if bm != null and kb != null: check(absf(bm.get_global_rect().get_center().y - kb.get_global_rect().get_center().y) < 140.0, "and next to the key" + tag)

## A plant that was inspected leaves a mark where its key stood: it names the plant.
func _labels(sz: Vector2i) -> void:
	await level("CAREER"); await refresh()
	var tag := " (%dx%d)" % [sz.x, sz.y]
	var names := {"nh3": "Ammonia", "acid": "Sulfuric acid", "meoh": "Methanol", "etoh": "Ethanol"}
	for pid in names.keys():
		var l := board()._inspected_mark(pid, Vector2(150, 26)) as Label
		check(l.text.begins_with(names[pid]) and l.text.contains("inspected"), "the Inspected mark of %s names it: %s%s" % [pid, l.text, tag])
		l.free()

## A stop line that repeats the ENDING AHEAD banner says where it is: the banner stands under the action row, so "see below", not "see above".
func _end_ahead(sz: Vector2i) -> void:
	await level("CAREER"); await refresh()
	var tag := " (%dx%d)" % [sz.x, sz.y]
	for p in ["nh3", "acid", "meoh", "etoh"]: act("setRate", [p, 0.7])
	var seen := false
	for i in 40:
		var d: Dictionary = view().dashboard
		if d.decision is Dictionary and bool((d.decision as Dictionary).get("pending", false)): act("answer", [1])
		if bool(d.needsAck): board().continue_anyway()
		else: board().advance_to_decision()
		await frames(14)
		var h := root.find_child("career_year_review", true, false)
		if h != null and h.is_inside_tree(): h.queue_free()
		await frames(2)
		var ws := board().pin.find_child("WhyStopped", true, false) as Label
		var ea := board().pin.find_child("EndAhead", true, false) as Label
		if ws != null and ea != null and ws.text.to_lower().contains("ending ahead"):
			seen = true
			var below := ea.get_global_rect().position.y > ws.get_global_rect().position.y
			check(ws.text.contains("see below") == below and (below or ws.text.contains("see above")), "the stop line points %s at the ending banner%s: %s" % ["below" if below else "above", tag, ws.text])
			for ol in board().pin.find_children("Stopped", "Label", true, false):
				if (ol as Label).text.contains("ENDING AHEAD ("): check((ol as Label).text.contains("see below") == below, "and so does the open warning line" + tag)
			break
		if str(view().dashboard.ending) != "": break
	check(seen, "a stop at the ending warning was reached" + tag)

## Sell the Works (every plant at 70 %): the last review card fits and keeps Continue, the result card says "Works sold", Retry starts the Career again, and the Escape ledger offers a new Career.
func _sell() -> void:
	await level("CAREER"); BuildKeeper.clear_log(); await refresh()
	for p in ["nh3", "acid", "meoh", "etoh"]: act("setRate", [p, 0.7]); BuildKeeper.note_act("setRate", [p, 0.7])   # as the sheet's own keys log them: Retry used to replay these
	var guard := 0
	while str(view().dashboard.ending) == "" and guard < 70: act("advance", [1]); BuildKeeper.note_act("advance", [1]); guard += 1
	await frames(30)
func _sold(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	await _sell()
	check(str(view().dashboard.ending) == "sold", "the Works was sold" + tag)
	var rv := root.find_child("career_review", true, false) as Control
	check(rv != null, "the last review card opens" + tag)
	if rv != null:
		var pn := rv.get_child(1) as Control
		check(Rect2(Vector2(-1, -1), Vector2(root.size) + Vector2(2, 2)).encloses(pn.get_global_rect()), "the review card fits the window%s: %s" % [tag, str(pn.get_global_rect())])
		var go := rv.find_child("ReviewContinue", true, false) as Button
		check(in_view(go), "its Continue key is in view" + tag)
		var sc := rv.find_child("ReviewScroll", true, false) as ScrollContainer
		check(sc != null, "its memo scrolls" + tag)
		if go != null: go.pressed.emit(); await frames(6)
	var pr := root.find_child("printout", true, false) as Control
	check(pr != null, "the result card opens after Continue" + tag)
	if pr != null:
		var txt := all_text(pr)
		check(txt.contains("Works sold") and not txt.contains("Run aborted"), "the card is titled Works sold, not Run aborted%s: %s" % [tag, txt.left(120).replace("\n", " | ")])
		var rt := pr.find_child("Retry", true, false) as Button
		check(rt != null, "Retry is on the card" + tag)
		if rt != null: rt.pressed.emit(); await frames(30)
	await refresh()
	var d: Dictionary = view().dashboard
	check(not CareerSave.info().has("month") or int(CareerSave.info().month) == 0, "the saved Career is not the sold one" + tag)
	check(str(d.ending) == "" and int(d.month) == 0 and str(app.b.g.get("status", "")) == "playing", "Retry starts the Career fresh%s: ending=%s month=%d" % [tag, str(d.ending), int(d.month)])
	check(root.find_child("career_review", true, false) == null and root.find_child("printout", true, false) == null, "no old card comes back" + tag)
	# Escape from the end card: the ledger must have a way forward
	await _sell()
	app.back(); await frames(4)
	var rv2 := root.find_child("career_review", true, false) as Control
	if rv2 != null and rv2.is_inside_tree(): rv2.queue_free()
	var pr2 := root.find_child("printout", true, false) as Control
	if pr2 != null and pr2.is_inside_tree(): pr2.queue_free()
	app.end_ui = null; await frames(4); await refresh()
	var strip := all_text(board().find_child("AlertStrip", true, false))
	check(not strip.contains("ALERTS: none"), "a closed Works does not say Alerts: none%s: %s" % [tag, strip.left(60).replace("\n", " | ")])
	var nk := shown_btn("CareerNewRun")
	check(nk != null and in_view(nk), "the sold ledger offers a new Career" + tag)
	var adv := board().find_child("Advance1", true, false) as Button
	check(adv == null or not adv.is_visible_in_tree() or adv.disabled, "and no month can be advanced on it" + tag)
	if nk != null: nk.pressed.emit(); await frames(30); await refresh()
	check(str(view().dashboard.ending) == "" and int(view().dashboard.month) == 0, "pressing it starts month 1" + tag)
func shown_btn(nm: String) -> Button:
	for b in board().find_children(nm, "Button", true, false):
		if (b as Button).is_visible_in_tree(): return b as Button
	return null
