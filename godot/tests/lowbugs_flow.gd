extends SceneTree
## Low bugs 138-140 (audit 1129). Run: godot --headless --path godot --script res://tests/lowbugs_flow.gd
##  139 cards: on every card's demo step the chips (the guess input beside Show) are visible, enabled and on the card; L05 card 2 (duty) shows only dashes before the guess;
##       the legend lists only quantities that a line, point, bar or arrow of the picture is drawn in (L06 card 1 listed "amount" for its x axis alone).
##  138: the call-it field sits at the same height in every brief that has one (1920x1080).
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
	root.size = Vector2i(1920, 1080); await frames(10)
	for i in 300:
		if LabHome.is_up(): break
		await frames(1)
	await _b138()
	await _b139_cards()
	await _b139_mara()
	print("LOWBUGS-FLOW checks=%d" % checks)
	print("LOWBUGS-FLOW OK" if fails == 0 else "LOWBUGS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _b138() -> void:
	var ys: Array = []; var ids: Array = []
	for l in app.b.levels():
		var id := str((l as Dictionary).get("id", ""))
		if id == "CAREER": continue
		LabHome.brief(app, null, id); await frames(4)
		var card = app.root.get_node_or_null("homecard")
		if card == null: continue
		var row := card.find_child("CardCallRow", true, false) as Control
		if row != null: ys.append(row.get_global_rect().position.y); ids.append(id)
		card.queue_free(); await frames(3)
	check(ys.size() >= 10, "enough briefs with a call-it row (%d)" % ys.size())
	var lo := 1e9; var hi := -1e9
	for y in ys: lo = minf(lo, y); hi = maxf(hi, y)
	print("138 spread lo=%.0f hi=%.0f n=%d" % [lo, hi, ys.size()])
	check(hi - lo <= 2.0, "the call-it row sits at one height in every brief (spread %.0f px)" % (hi - lo))

func _press(b: Button) -> void:
	if b != null and not b.disabled: b.pressed.emit()
	await frames(3)

## Quantities that something other than an axis title is drawn in: every q / lq anywhere in the scene except its two axes ("x", "y").
func _data_qs(sc: Dictionary) -> Array:
	var out: Array = []
	_walk(sc, out, true)
	return out
func _walk(v, out: Array, top: bool) -> void:
	if v is Dictionary:
		for k in v.keys():
			if top and (k == "x" or k == "y"): continue
			if (k == "q" or k == "lq") and v[k] is String:
				if not out.has(str(v[k])): out.append(str(v[k]))
			else: _walk(v[k], out, false)
	elif v is Array:
		for e in v: _walk(e, out, false)

func _b139_cards() -> void:
	PrimerCard.auto = true
	var cat: Dictionary = app.b.q("primers")
	var bad_over: Array = []
	var bad_chip: Array = []; var bad_leg: Array = []; var n := 0
	var duty_all := -1; var duty_drawn := -1
	for c in cat.cards:
		var id := str(c.id); var demo := str(c.get("demo", ""))
		if demo == "": continue
		n += 1
		PrimerCard.open(app, [id], Callable(), true); await frames(4)
		var host = PrimerCard.host_node()
		var at := int(c.get("demoAt", (c.steps as Array).size() - 1))
		for i in at: await _press(host.find_child("PrimerNext", true, false) as Button)
		host = PrimerCard.host_node()
		var chips: Array = host.find_children("PrimerChip_*", "Button", true, false)
		var win := Rect2(Vector2.ZERO, Vector2(root.size))
		var ok := not chips.is_empty()
		for b in chips:
			if not (b as Button).is_visible_in_tree() or (b as Button).disabled or not win.encloses((b as Button).get_global_rect()): ok = false
		if not ok: bad_chip.append(id)
		if id == "duty":
			var dr := host.find_children("Value", "Label", true, false)
			duty_all = dr.size(); duty_drawn = 0
			for v in dr: if (v as Label).text != "–": duty_drawn += 1
		await _press(host.find_child("PrimerShow", true, false) as Button)
		host = PrimerCard.host_node()
		var legend := host.find_child("PrimerLegend", true, false)
		var sc: Dictionary = (app.b.q("primerDemo", [demo, -1, -1]) as Dictionary).get("scene", {})
		var dq := _data_qs(sc)
		if legend != null:
			for it in legend.get_children():
				var q := str(it.name).trim_prefix("Legend_")
				if not dq.has(q): bad_leg.append("%s:%s" % [id, q])
		var pic1: PrimerPic = PrimerCard._d.pic
		var lrs: Array = pic1.label_rects()
		var names: Array = []
		for se in ((app.b.q("primerDemo", [demo, -1, -1]) as Dictionary).get("scene", {}) as Dictionary).get("series", []): names.append(str(se.get("label", "")))
		for li in lrs.size():
			if names.has(str(pic1.label_texts()[li])) and _over_curve((lrs[li] as Rect2).grow(4.0), pic1._curves): bad_over.append("%s:'%s'@%s" % [id, str(pic1.label_texts()[li]), str((lrs[li] as Rect2).position.round())])
		if id == "night":   # L00's card: every chip of its control, the series name stays off the curve (the audit's shot is the Warm chip)
			for k in 3:
				PrimerCard._pick(app, id, demo, 0, k); await frames(3)
				var pic2: PrimerPic = PrimerCard._d.pic
				var l2: Array = pic2.label_rects(); var nm2: Array = ["ceiling"]
				for li in l2.size():
					if nm2.has(str(pic2.label_texts()[li])) and _over_curve((l2[li] as Rect2).grow(4.0), pic2._curves): bad_over.append("night chip %d:'%s'@%s" % [k, str(pic2.label_texts()[li]), str((l2[li] as Rect2).position.round())])
		PrimerCard.close_now(); await frames(3)
	check(n >= 30, "cards with a demo walked (%d)" % n)
	check(bad_chip.is_empty(), "the chips are visible, enabled and on the card on every demo step (bad: %s)" % str(bad_chip))
	# L05 card 2 (duty): the gas line is the chosen chip's own state; what the question asks (steam) is a readout, dashes until the guess. primer_flow pins that the picture draws nothing that answers it.
	check(duty_all >= 3 and duty_drawn == 0, "L05 card 2 (duty): every readout (steam among them) is a dash before the guess (%d readouts, %d with numbers)" % [duty_all, duty_drawn])
	check(bad_leg.is_empty(), "every legend entry has a line, point, bar or arrow of its colour (bad: %s)" % str(bad_leg))
	var crowded := ["shift:'50 bar'", "upkeep:'every 48 months'"]   # still open (bug 139 note): two crowded multi-curve pictures where no free place is nearest its own curve
	var bad_over2: Array = bad_over.filter(func(b): return not crowded.any(func(c): return str(b).begins_with(c)))
	check(bad_over2.is_empty(), "no series name sits on a curve after the guess (bad: %s)" % str(bad_over2))
	check(bad_over.size() <= crowded.size(), "the crowded list does not grow (%d)" % bad_over.size())

func _over_curve(r: Rect2, curves: Array) -> bool:
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for pts in curves:
		for k in (pts as PackedVector2Array).size() - 1:
			var a: Vector2 = pts[k]; var b: Vector2 = pts[k + 1]
			if r.has_point(a) or r.has_point(b): return true
			for i in 4:
				if Geometry2D.segment_intersects_segment(a, b, cs[i], cs[(i + 1) % 4]) != null: return true
	return false

## 139: Mara's coach line follows the build at once: after the player does the step, the newest intercom line is the next step's (no 2.5 s log-line detour, no typewriter wait on the text).
func _b139_mara() -> void:
	app.start_level("L01", true); await frames(10)
	var li = app.b.q("levelInfo")
	check(li.get("coach") is Dictionary and str(app.chrome.intercom.last().get("text", "")) == str(li.coach.text), "L01 opens with Mara's first step on the intercom")
	var first := str(li.coach.text) if li.get("coach") is Dictionary else ""
	var r: Dictionary = app.b.act("placeUnit", ["feed", 3, 6, 0]); app.game_on_changed(); await frames(3)
	li = app.b.q("levelInfo")
	var now_txt := str(li.coach.text) if li.get("coach") is Dictionary else ""
	check(bool(r.get("ok", false)) and now_txt != first and str(app.chrome.intercom.last().get("text", "")) == now_txt, "after the first step is built the intercom shows the next step within 3 frames ('%s')" % str(app.chrome.intercom.last().get("text", "")).left(40))
