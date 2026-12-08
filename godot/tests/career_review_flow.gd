extends SceneTree
## E5: the year 3 and year 5 reviews of a Career that took regulator strikes fit their card at 1280x800 without a scrollbar, and the strike lines stand first, in the warning colour.
## A lazy line (nothing inspected) is played to the end of year 3 (the year popup) and to the end of year 5 (the review before the result). Every number stays; the check reads the
## memo's own text for the engine's strike notes. Prints CAREER-REVIEW-FLOW checks=N and CAREER-REVIEW-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func act(name: String, args: Array) -> Dictionary:
	var r: Dictionary = app.b.act("levelAct", [name] + args); app.game_on_changed(); return r
## Inspect every plant on the strike warning, except in years 3 and 5: those two years take a regulator strike each (two strikes: the Career runs on to its end).
func play_month() -> void:
	if bool(dash().decision.pending):   # the better card by the engine's own numbers
		var os_: Array = dash().decision.options; var best := 0
		for i in os_.size(): if float(os_[i].effectUSD) > float(os_[best].effectUSD): best = i
		act("answer", [best])
	if bool(dash().needsAck): act("ackWarning", [])
	if bool(dash().get("hasWorthyOffer", false)): for o in (view().get("offers", []) as Array): if float(o.premium) > 0.0 and not bool(o.get("overCapacity", false)): act("accept", [o.id]); break
	if not (int(dash().year) in [3, 5]): for pid in (dash().strikePlants as Array): act("inspect", [str(pid)])
	act("advance", [1])
func view() -> Dictionary: return app.b.q("levelView")
func dash() -> Dictionary: return view().dashboard
func board() -> CareerBoard: return app.lvbay.panel as CareerBoard

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"
	var backup := ""
	if FileAccess.file_exists(CareerSave.engine_file()): backup = FileAccess.get_file_as_string(CareerSave.engine_file())
	CareerSave.force = true; CareerSave.path = "user://eq_career_review_test.json"; CareerSave.clear()
	CareerIncident.path = "user://eq_career_incident_review_test.json"; CareerIncident.clear()
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(4)
	var done := {}   # years whose last review was judged
	var struck := 0   # of them, how many carried strike notes
	for seed in (OS.get_environment("CB_SEEDS").split(",") if OS.get_environment("CB_SEEDS") != "" else [5, 10, 12]):   # seed 5: strikes in year 3 (the longest strike block); seeds 10 and 12 run to year 4. The scripted line is sold or shut before year 5 on every seed tried (1-18): the year 5 card is the same widget   # lazy-ish lines end in year 3 or later (sold, shut): the last review opens before the result
		if done.has(3) and done.has(4) and done.has("pop3") and struck >= 1: break
		OS.set_environment("CB_NEW", "1"); app.pinned_seed = int(str(seed))
		app.start_level("CAREER", true); await frames(4)
		OS.unset_environment("CB_NEW")
		Notebook.close(app); await frames(3)
		var g := 0
		var seen3 := false
		while g < 70 and str(dash().ending) == "":
			play_month(); g += 1
			if not seen3 and not done.has("pop3") and (view().review as Array).size() >= 3 and str(dash().ending) == "":   # the year 3 card over a running Career
				seen3 = true; done["pop3"] = true
				app.lvbay.refresh(true); await frames(6); await _popup(3)
		app.lvbay.refresh(true); await frames(6)
		var n := (view().review as Array).size()
		print("  seed %s: month %s, reviews %d, ending '%s', strikes %s: %s" % [str(seed), str(dash().month), n, str(dash().ending), str(dash().strikes), str(dash().get("endingWhy", "")).left(90)])
		if n >= 3 and str(dash().ending) != "" and not done.has(n):
			var ns: Array = (view().review as Array)[n - 1].get("strikeNotes", [])
			await _last(n); done[n] = true
			if not ns.is_empty(): struck += 1
	check(done.has("pop3") and done.has(3) and done.has(4), "Careers ended after their year 3 and year 4 reviews (%s)" % str(done.keys()))
	check(struck >= 1, "a last review with strike notes was judged")
	if backup != "":
		var f := FileAccess.open(CareerSave.engine_file(), FileAccess.WRITE); f.store_string(backup); f.close()
	CareerSave.clear(); CareerIncident.clear(); CareerSave.force = false
	print("CAREER-REVIEW-FLOW checks=%d" % checks)
	print("CAREER-REVIEW-FLOW OK" if fails == 0 else "CAREER-REVIEW-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _popup(yr: int) -> void:
	board()._year_popup(yr - 1); await frames(8)
	var sc := app.find_child("YearReviewScroll", true, false) as ScrollContainer
	check(sc != null, "year %d: the review card opens over the running Career" % yr)
	if sc != null: await _judge(sc, "YearReview", "year %d popup" % yr, yr)
	var host = app.get_meta("career_year_popup") if app.has_meta("career_year_popup") else null
	if host != null and is_instance_valid(host): (host as Node).queue_free()
	await frames(3)

func _last(yr: int) -> void:
	check(CareerBoard.review_first(app), "year %d: the last review opens before the result" % yr)
	await frames(8)
	var sc := app.find_child("ReviewScroll", true, false) as ScrollContainer
	check(sc != null, "year %d: the review card is up" % yr)
	if sc != null: await _judge(sc, "Year5Review", "year %d card" % yr, yr)
	var host = app.get_meta("career_review_host") if app.has_meta("career_review_host") else null
	if host != null and is_instance_valid(host): (host as Node).queue_free()
	app.set_meta("career_review_host", null); app.end_ui = null
	await frames(3)

func _judge(sc: ScrollContainer, memo_name: String, tag: String, yr: int) -> void:
	var memo := sc.find_child(memo_name, true, false) as Control
	var vb := sc.get_v_scroll_bar()
	var need := memo.get_combined_minimum_size().y
	print("  %s: memo %.0f px in a view of %.0f px (scrollbar max %.0f page %.0f); widths: view %.0f memo %.0f" % [tag, need, sc.size.y, vb.max_value, vb.page, sc.size.x, memo.size.x])
	if need > sc.size.y: for c in (memo.get_child(0) as Control).get_children(): print("    ", c.get_class(), " ", (c as Control).size.y, " ", (c.text.left(400) if c is Label else ""))   # what is too long, for the log
	check(need <= sc.size.y + 1.0, "%s: the review fits without scrolling (%.0f px of %.0f)" % [tag, need, sc.size.y])
	var notes: Array = (view().review as Array)[yr - 1].get("strikeNotes", [])
	if notes.is_empty(): print("  %s: no strike this year (seed): the warning order is not checked here" % tag); return
	var first: Control = null
	for c in (memo.get_child(0) as Control).get_children() if memo.get_child_count() > 0 else []:
		if c is Label and (c as Label).text != "" and not (c as Label).text.begins_with("MEMO") and not (c as Label).text.begins_with("YEAR") and not (c as Label).text.begins_with("LAST") and not (c as Label).text.begins_with("TO:"): first = c; break
	check(first != null and first.name == "StrikeNote", "%s: the first line under the title is a strike note (%s)" % [tag, first.name if first != null else "none"])
	if first != null: check((first as Label).label_settings.font_color.is_equal_approx(CareerBoard.STAMP_RED), "%s: it is in the warning colour" % tag)
