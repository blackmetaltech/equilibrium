extends SceneTree
## Career board stability (audit 11-29 bugs 53, 71, 72, 73, 76, 78, 79, 81, 82, 85): the rule is that clicking never moves what is under the cursor and no text is cut without
## its whole line being reachable. Every first-press key keeps its place and width when it asks "Press again"; an incident card arriving, an Inspect and a booking leave the keys
## where they were; the calendar keeps its full height under a tall pinned strip; Choose asks the same in every year; the card names its plant; a resumed Career has no build-grid
## hello and its brief shows cash. Prints CAREER-STABLE-FLOW checks=N and CAREER-STABLE-FLOW OK / FAILED n.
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
func view() -> Dictionary: return app.b.q("levelView")
func dash() -> Dictionary: return view().dashboard
func refresh() -> void:
	app.lvbay.refresh(true); await frames(6)
func board() -> CareerBoard: return app.lvbay.panel as CareerBoard
func btn(nm: String) -> Button: return board().find_child(nm, true, false) as Button

## name -> Rect2 of every visible, named button on the board (pinned strip and cards).
func rects() -> Dictionary:
	var out := {}
	for b in board().find_children("*", "Button", true, false):
		var bb := b as Button
		if bb.is_visible_in_tree() and not str(bb.name).begins_with("@") and board().get_global_rect().intersects(bb.get_global_rect()) and (board().pin_scroll.get_global_rect().intersects(bb.get_global_rect()) or board().scroll.get_global_rect().encloses(bb.get_global_rect())): out[str(bb.name)] = bb.get_global_rect()   # what the cursor can be on: keys in the pinned strip and keys in view
	return out
## Names present before and after whose top-left moved (or, for `same_w`, whose width changed).
func moved(a: Dictionary, b: Dictionary, skip := []) -> Array:
	var out := []
	for k in a.keys():
		if skip.has(k) or not b.has(k): continue
		var ra: Rect2 = a[k]; var rb: Rect2 = b[k]
		if absf(ra.position.x - rb.position.x) > 0.6 or absf(ra.position.y - rb.position.y) > 0.6: out.append("%s %s -> %s" % [k, str(ra.position), str(rb.position)])
	return out
## A first press on `nm` (it arms: "Press again"): it and every other key stay where they were, and it keeps its width.
func press_stays(nm: String, why: String) -> void:
	var k := btn(nm)
	if k == null: check(false, "%s: key %s is on the board" % [why, nm]); return
	var a := rects(); var w0 := k.size.x
	k.pressed.emit(); await frames(4)
	var k2 := btn(nm)
	check(k2 != null and k2.text.begins_with("Press again"), "%s: the first press arms %s (%s)" % [why, nm, k2.text if k2 != null else "gone"])
	var m := moved(a, rects())
	check(m.is_empty(), "%s: arming %s moves no key (%s)" % [why, nm, str(m).left(300)])
	check(k2 != null and absf(k2.size.x - w0) < 0.6, "%s: %s keeps its width %.0f (now %.0f)" % [why, nm, w0, k2.size.x if k2 != null else -1.0])

## Text that is cut: a clipped label wider than its box, or a line limit with no ellipsis and no tooltip holding the whole text.
func cut_labels() -> Array:
	var out := []
	for n in board().find_children("*", "Control", true, false):   # past the board's right edge: the scroll clips it with no mark (the heat recovery line ended at "(6", the crews header at "(")
		if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree(): continue
		if (n is Label and (n as Label).text == "") or str(n.name).begins_with("@Button"): continue
		var host: Control = board().pin_scroll if board().pin_scroll.is_ancestor_of(n) else board().scroll
		var r := (n as Control).get_global_rect()
		if r.end.x > host.get_global_rect().end.x + 1.0: out.append("beyond edge %.0f: %s" % [r.end.x - host.get_global_rect().end.x, (n.text as String).left(40)])
	for n in board().find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text == "": continue
		var f := l.get_theme_font("font"); var fs := l.get_theme_font_size("font_size")
		if l.clip_text and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x + 1.0: out.append("clip: " + l.text.left(50))
		if l.max_lines_visible > 0 and l.get_line_count() > l.max_lines_visible and (l.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS or l.tooltip_text.length() < l.text.length()): out.append("lines: " + l.text.left(50))
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not l.clip_text:
			var p := l.get_parent()
			if p is Control and (p as Control).clip_contents and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x + 1.0: out.append("overflow: " + l.text.left(50))
	return out

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"
	var backup := ""
	if FileAccess.file_exists(CareerSave.engine_file()): backup = FileAccess.get_file_as_string(CareerSave.engine_file())
	CareerSave.force = true; CareerSave.path = "user://eq_career_resume_stable_test.json"; CareerSave.clear()
	CareerIncident.path = "user://eq_career_incident_stable_test.json"; CareerIncident.clear()
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1280, 800), Vector2i(1600, 900)]:
		root.size = sz; await frames(4)
		await _run(sz)
	await _gas()
	await _resume()
	if backup != "":
		var f := FileAccess.open(CareerSave.engine_file(), FileAccess.WRITE); f.store_string(backup); f.close()
	CareerSave.clear(); CareerIncident.clear(); CareerSave.force = false
	print("CAREER-STABLE-FLOW checks=%d" % checks)
	print("CAREER-STABLE-FLOW OK" if fails == 0 else "CAREER-STABLE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func fresh(seed := 11) -> void:
	OS.set_environment("CB_NEW", "1"); app.pinned_seed = seed
	app.start_level("CAREER", true); await frames(4)
	OS.unset_environment("CB_NEW")
	Notebook.close(app); await frames(3)
	await refresh()

func _run(sz: Vector2i) -> void:
	var tag := "%dx%d" % [sz.x, sz.y]
	await fresh()
	# 73: the card names its plant; 81: Choose asks twice, in year 1 and in the next years
	var dc: Dictionary = dash().decision
	var tl := board().find_child("DecisionTitle", true, false) as Label
	check(tl != null and dc.plantName != "" and tl.text.contains(str(dc.plantName)), "%s: the decision card names its plant (%s)" % [tag, tl.text if tl != null else "none"])
	await press_stays("Choose_B", tag + " year 1")
	check(bool(dash().decision.pending), "%s: one press does not answer the year 1 decision" % tag)
	btn("Choose_B").pressed.emit(); await frames(4)
	check(not bool(dash().decision.pending), "%s: the second press answers it" % tag)
	await refresh()
	# the clock runs: an incident card arrives, a stop, the strike line and the keys
	var seen_inc := false; var seen_ack := false; var guard := 0
	while guard < 40 and not (seen_inc and seen_ack):
		var before := rects(); var sv0 := board().scroll.scroll_vertical
		await board().advance_months(1); await frames(6)
		await refresh()
		var after := rects()
		var m := moved(before, after, ["Advance1", "NextDecision", "Advance3"])
		var top_moved := []
		for k in ["Advance1", "NextDecision", "Advance3"]:
			if before.has(k) and after.has(k) and (before[k] as Rect2).position.distance_to((after[k] as Rect2).position) > 0.6: top_moved.append(k)
		check(board().scroll.scroll_vertical == sv0, "%s: month %d: the board does not scroll by itself when a card arrives in the strip (%d -> %d)" % [tag, int(dash().month), sv0, board().scroll.scroll_vertical])
		check(top_moved.is_empty(), "%s: month %d: the action row keys stay put (%s)" % [tag, int(dash().month), str(top_moved)])
		var ic = dash().incident
		if ic is Dictionary and bool((ic as Dictionary).pending) and not seen_inc:
			seen_inc = true
			check(board().find_child("IncidentCard", true, false) != null, "%s: the incident card is up" % tag)
			for nm in ["IncidentContractor", "IncidentIgnore"]:
				await press_stays(nm, tag + " incident")
				var cx := btn(nm + "Cancel"); if cx != null: cx.pressed.emit(); await frames(4)
			check(cut_labels().is_empty(), "%s: no cut text with the incident card (%s)" % [tag, str(cut_labels()).left(300)])
		if bool(dash().needsAck): seen_ack = true
		if bool(dash().decision.pending): act("answer", [1]); await refresh()
		guard += 1
	check(seen_inc and seen_ack, "%s: an incident card and a stop were met (%s %s)" % [tag, str(seen_inc), str(seen_ack)])
	# Inspect from the stop line and the strike line: the other keys do not move, the press-again key keeps its width
	guard = 0
	while guard < 30 and (board().find_children("StopInspect_*", "Button", true, false).size() + board().find_children("StrikeInspect_*", "Button", true, false).size()) < 2:
		act("advance", [1]); guard += 1
		if bool(dash().decision.pending): act("answer", [1])
		await refresh()
	var ks: Array = board().find_children("StrikeInspect_*", "Button", true, false) + board().find_children("StopInspect_*", "Button", true, false)
	var ks_names: Array = []
	for kk in ks: ks_names.append(str((kk as Button).name))
	check(ks.size() >= 2, "%s: two Inspect keys stand on the warnings (%d)" % [tag, ks.size()])
	check(cut_labels().is_empty(), "%s: no cut text on the warnings (%s)" % [tag, str(cut_labels()).left(300)])
	for kk in ks: if is_instance_valid(kk): check(not (kk as Button).text.contains("("), "%s: the Inspect key names the plant, not its formula (%s)" % [tag, (kk as Button).text])
	# the calendar keeps its whole height while the pinned strip is tall
	var cal := board().find_child("Calendar", true, false) as Control
	check(cal != null, "%s: the calendar is on the board" % tag)
	if cal != null:
		board().scroll.scroll_vertical = 0; await frames(3)
		var vis := cal.get_global_rect().intersection(board().scroll.get_global_rect())
		check(vis.size.y >= cal.size.y - 1.0 and board().pin_scroll.size.y <= board().fit_h * 0.6 + 1.0, "%s: the calendar shows its full height %.0f (visible %.0f, board %.0f, pin %.0f)" % [tag, cal.size.y, vis.size.y, board().scroll.size.y, board().pin_scroll.size.y])
	# 72: the strike text opened: the pinned strip ends clear of the board under it
	if true:
		for mk in ["StrikeWarnMore", "StoppedMore", "EndAheadMore", "WhyStoppedMore", "EmWarnMore"]:
			var mb0 := btn(mk); if mb0 != null: mb0.pressed.emit(); await frames(3)
		await frames(3)
		var ps := board().pin_scroll.get_global_rect(); var bs := board().scroll.get_global_rect()
		check(bs.position.y >= ps.end.y + 2.0, "%s: the board starts below the pinned strip (%.0f vs %.0f)" % [tag, bs.position.y, ps.end.y])
		var edge := board().pin_scroll.get_global_rect().end.y; var straddle := []
		for c in board().pin.get_children():
			if c is Control and (c as Control).visible:
				var cr := (c as Control).get_global_rect()
				if cr.size.y > 2.0 and cr.position.y < edge - 1.5 and cr.end.y > edge + 1.5 and cr.size.y < board().pin_scroll.size.y: straddle.append(str(c.name))
		check(straddle.is_empty(), "%s: no block of the pinned strip is cut through by its edge (%s; strip %.0f of %.0f, content %.0f)" % [tag, str(straddle), board().pin_scroll.size.y, board().fit_h, board().pin.get_combined_minimum_size().y])
		check(cut_labels().is_empty(), "%s: no cut text with the strike text open (%s)" % [tag, str(cut_labels()).left(300)])
		for mk in ["StrikeWarnMore", "StoppedMore", "EndAheadMore", "WhyStoppedMore", "EmWarnMore"]:
			var mb1 := btn(mk); if mb1 != null and mb1.text.begins_with("less"): mb1.pressed.emit(); await frames(3)
	await refresh()
	if ks_names.size() >= 2:
		var nm0: String = ks_names[0]
		await press_stays(nm0, tag + " inspect")
		var a := rects(); a.erase(nm0)
		var pin_h0 := board().pin.get_combined_minimum_size().y
		btn(nm0).pressed.emit(); await frames(4); await refresh()
		var b := rects()
		var mv := moved(a, b)
		check(mv.is_empty(), "%s: after Inspect no other key moved (%s)" % [tag, str(mv).left(400)])
		# bug 155: the second press (it asks twice, $150k) leaves one "Inspected" mark in the key's slot, not a stack of them, and the pinned strip does not grow a blank band
		var marks := board().find_children("InspSettled_*", "Label", true, false)
		var pid0 := nm0.get_slice("_", 1)
		check(marks.size() == 1 and str(marks[0].name) == "InspSettled_" + pid0, "%s: one Inspected mark stands where %s stood (%s)" % [tag, nm0, str(marks.map(func(m): return str(m.name)))])
		var held := 0.0
		for c in board().pin.get_children(): if str(c.name).begins_with("Held_"): held += (c as Control).size.y
		check(board().pin.get_combined_minimum_size().y <= pin_h0 + 1.0, "%s: the pinned strip does not grow after Inspect (%.0f -> %.0f, held spacers %.0f)" % [tag, pin_h0, board().pin.get_combined_minimum_size().y, held])
	await _plant_cards(tag)
	await _intercom(tag)

func _plant_cards(tag: String) -> void:
	var b := board(); b.open_all(); await frames(4)
	var pid := "nh3"
	var kc := btn("Catalyst_" + pid)
	if kc != null and not kc.disabled:
		await press_stays("Catalyst_" + pid, tag + " catalyst")
		btn("Catalyst_" + pid).pressed.emit(); await frames(4); await refresh(); board().open_all(); await frames(4)
	var bk := btn("Book_" + pid)
	check(bk != null, "%s: the Book key is on the plant card" % tag)
	if bk != null:
		check(bk.size.x < 230.0, "%s: the Book key is a key, not a slab (%.0f px)" % [tag, bk.size.x])
		var card_h := (board()._cards[pid] as Control).size.y
		await press_stays("Book_" + pid, tag + " book")
		btn("Book_" + pid).pressed.emit(); await frames(4); await refresh()
		var card := board()._cards[pid] as Control
		check(card.size.y >= card_h * 0.75, "%s: the plant card keeps its height after booking (%.0f -> %.0f)" % [tag, card_h, card.size.y])
		check(board().find_child("Booked_" + pid, true, false) != null, "%s: the card says BOOKED" % tag)
		var shown := 0
		for l in card.find_children("*", "Label", true, false): if (l as Label).is_visible_in_tree() and (l as Label).text != "": shown += 1
		check(shown >= 6, "%s: the booked card still has its text (%d labels)" % [tag, shown])
	check(cut_labels().is_empty(), "%s: no cut text on the plant cards (%s)" % [tag, str(cut_labels()).left(300)])
	# bug 71: a signed offer and the crews header wrap whole
	var acc: Array = board().find_children("Accept_*", "Button", true, false)
	if not acc.is_empty() and not (acc[0] as Button).disabled:
		var an: String = str((acc[0] as Button).name)
		btn(an).pressed.emit(); await frames(4)
		btn(an).pressed.emit(); await frames(6)
		check(board().find_child("OfferSettled", true, false) != null, "%s: a signed offer leaves its row" % tag)
	check(board().find_child("HireCrew", true, false) != null, "%s: the crews key is on the board" % tag)
	check(cut_labels().is_empty(), "%s: no cut text on the offers and crews (%s)" % [tag, str(cut_labels()).left(300)])

func _resume() -> void:
	root.size = Vector2i(1280, 800); await frames(4)
	await fresh()
	for i in 14:
		if bool(dash().decision.pending): act("answer", [1])
		act("advance", [1])
	await refresh(); await frames(4)
	var cash0 := float(dash().cashUSD)
	check(CareerSave.store(app), "the run is saved")
	var names0 := []
	for c in board().body.get_children(): names0.append(c.get_class() + ":" + str(c.name))
	# Continue with the tutorial on: no build-grid hello, the brief shows cash, the board is the one that was left
	OS.unset_environment("CB_NOCOACH"); CbSettings.tutorial = "on"; CbSettings.tutorial_step = 0
	check(CareerSave.restore(app), "the saved run comes back")
	await frames(6)
	check(not app.coach.active, "a resumed Career does not start the build-grid hello")
	await refresh()
	Notebook.open(app); await frames(6)
	var bl := app.find_child("Budget", true, false) as Label
	check(bl != null and bl.text.contains("%.1f" % (cash0 / 1e6)) and not bl.text.contains("60,000,000"), "the brief of a resumed Career shows cash %.1f MUSD (%s)" % [cash0 / 1e6, bl.text if bl != null else "none"])
	Notebook.close(app); await frames(3)
	var names1 := []
	for c in board().body.get_children(): names1.append(c.get_class() + ":" + str(c.name))
	check(names0.size() == names1.size(), "the resumed board has the cards it had (%d vs %d)" % [names0.size(), names1.size()])
	OS.set_environment("CB_NOCOACH", "1"); CbSettings.tutorial = "off"

## 86: a coach line too long for the box ends in an ellipsis with the whole text reachable.
func _intercom(tag: String) -> void:
	var ic = app.chrome.intercom
	var long_text := "Read the offers. A contract above spot with volume the plant can really make is free margin; one it cannot fill costs a penalty on every missing tonne. A contract above spot with volume the plant can really make is free margin; one it cannot fill costs a penalty on every missing tonne. And once more, so that no box holds it."
	long_text = long_text + " " + long_text   # 0.14: before a run the strip is wider (chart and alarm line hidden): the test line must still overrun it
	ic.say("MARA", long_text, "info"); await frames(40)
	var t: Label = ic._text
	var cut: bool = t.get_line_count() > t.max_lines_visible
	check(cut, "%s: the test line is too long for the intercom box (%d lines, %d fit)" % [tag, t.get_line_count(), t.max_lines_visible])
	check(not cut or (t.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and t.tooltip_text == long_text), "%s: a line that does not fit ends in an ellipsis and its whole text is in the tooltip (overrun %d)" % [tag, t.text_overrun_behavior])

## 85: a stop on a gas rise has a Rate dials key in the warning; one press puts the first gas-burning plant's rate dial on screen.
func _gas() -> void:
	root.size = Vector2i(1280, 800); await frames(4)
	var found := false
	for seed in range(1, 16):
		await fresh(seed)
		for g in 40:
			if bool(dash().decision.pending): act("answer", [1])
			if bool(dash().needsAck): act("ackWarning", [])
			act("advanceToDecision", [])
			if str(dash().whyKind) == "gas" and str(dash().whyNote).contains("is up"): found = true; break
			if str(dash().ending) != "": break
		if found: break
	check(found, "a gas rise stops the run on some seed")
	if not found: return
	await refresh()
	check(str(dash().whyNote).contains("Rate dials"), "the warning says what to do: press Rate dials (%s)" % str(dash().whyNote).left(120))
	var k := btn("RateDials")
	check(k != null and board().pin_scroll.get_global_rect().encloses(k.get_global_rect().grow(-1.0)), "the Rate dials key stands in the warning, on screen")
	if k == null: return
	k.pressed.emit(); await frames(10)
	var kn: Control = null
	for n in board()._cards["nh3"].find_children("*", "Control", true, false): if n is Knob: kn = n; break
	check(kn != null and kn.is_visible_in_tree() and board().scroll.get_global_rect().encloses(kn.get_global_rect().grow(-1.0)), "one press: the ammonia rate dial is on screen (%s in %s)" % [str(kn.get_global_rect()) if kn != null else "none", str(board().scroll.get_global_rect())])
