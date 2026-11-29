extends SceneTree
## Round 4 (Lena's mouse playtest, BUGS 18-35). One flow, one section per bug:
##  #18 a key's tooltip wraps inside a narrow box (the Career's Choose A strip ran past both screen edges);
##  #21 the notebook's "more below" tag has its own strip: it never overlaps the page scroll or its text;
##  #22 name tags and exchanger nozzle tags never overlap on screen (Tag3D.declutter);
##  #20 one warning is drawn once (Stopped / Open warning / the banner itself carry the same text);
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
		await _notebook_hint(sz)
		await _tags(sz)
		await _one_warning(sz)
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

## #21: on every level whose page needs scrolling, the tag sits under the scroll area, not on it, and no label of the page is under it.
func _notebook_hint(sz: Vector2i) -> void:
	var seen := 0
	for id in ["L15", "L28", "L39", "L33", "L01", "L24"]:
		app.start_level(id, true); await frames(10)
		Notebook.close(app); await frames(3); Notebook.open(app); await frames(12)
		var nb := app.root.get_node_or_null("notebook"); var tag := " (%s %dx%d)" % [id, sz.x, sz.y]
		check(nb != null, "the notebook opens" + tag)
		if nb == null: continue
		var sc := nb.find_child("PageScroll", true, false) as ScrollContainer
		var hint := nb.find_child("ScrollHint", true, false) as Control
		if hint == null or not hint.visible: continue
		seen += 1
		var hr := hint.get_global_rect(); var sr := sc.get_global_rect()
		check(not hr.intersects(sr), "the more-below tag is outside the scroll area (%s vs %s)%s" % [str(hr), str(sr), tag])
		var under := 0
		for c in nb.find_children("*", "Label", true, false):
			var lc := c as Label
			if lc == hint.get_child(0) or not lc.is_visible_in_tree() or sc.is_ancestor_of(lc): continue   # (the page's own labels are clipped to the scroll area)
			if lc.get_global_rect().intersects(hr): under += 1
		check(under == 0, "no label is under the tag (%d)%s" % [under, tag])
		check(hr.end.y <= float(sz.y) and hr.position.x >= 0.0 and hr.end.x <= float(sz.x), "the tag is on screen" + tag)
	check(seen >= 1 or sz.y > 1000, "at least one of the levels needs the tag at %dx%d (%d)" % [sz.x, sz.y, seen])

## #22: a crowded sandbox (two exchangers side by side, a splitter, a stack, a vent): no two visible tags share a pixel.
func _tags(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(2)
	app.b.act("setSpecies", [["N2", "H2", "Ar", "NH3"]])
	for u in [["hx", 6, 6, 0], ["hx", 10, 6, 0], ["hx", 8, 9, 0], ["splitter", 13, 6, 0], ["stack", 14, 9, 0], ["mixer", 4, 9, 0], ["feed", 2, 6, 0]]:
		app.b.act("placeUnit", u)
	app.game_on_changed(); await frames(6); app.plant_world.fit_view(); await frames(8)
	var w: PlantWorld = app.plant_world; var cam := w.cam
	var tags: Array = []
	for n in root.get_tree().get_nodes_in_group(Tag3D.GROUP):
		var lb := n as Label3D
		if lb != null and lb.is_visible_in_tree() and not cam.is_position_behind(lb.global_position): tags.append(lb)
	check(tags.size() >= 8, "the crowded scene has tags to test (%d)%s" % [tags.size(), tag])
	var bad := 0; var first := ""
	for i in tags.size():
		var ri := Tag3D.screen_rect(tags[i], cam, root)
		for j in range(i + 1, tags.size()):
			if ri.intersects(Tag3D.screen_rect(tags[j], cam, root)):
				bad += 1
				if first == "": first = "%s / %s" % [(tags[i] as Label3D).text, (tags[j] as Label3D).text]
	check(bad == 0, "no two tags overlap on screen (%d pairs, first: %s)%s" % [bad, first, tag])


## #20: the same warning text under three headings is drawn once. Unit check on the banner (the real board needs a year-end emissions warning, which no short script reaches: not covered).
func _one_warning(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	app.pinned_seed = 4
	await level("CAREER"); await refresh()
	var b := board()
	var t := "EMISSIONS AHEAD: at today's run rate the year ends at 1652 kt, 100 % of the 1650 kt cap. Over the cap at the year-end check."
	b._shown_warn.clear(); b._shown_warn.append(t)   # (what _build does for the engine's emWarn: the named banner stays)
	var one: Control = b._banner("WhyStopped", "Stopped: " + t, Color.RED)
	var two: Control = b._banner("Stopped", "Open warning: " + t + " Deal with it.", Color.RED)
	var three: Control = b._banner("EmWarn", t, Color.RED)
	check(not one.visible and not two.visible and three.visible, "the same warning under three headings is drawn once, as the named banner (%s %s %s)%s" % [str(one.visible), str(two.visible), str(three.visible), tag])
	var other: Control = b._banner("Other", "STRIKE AHEAD: a different warning about an inspection that is due next month at the ammonia plant.", Color.RED)
	check(other.visible, "a different warning is still drawn" + tag)
