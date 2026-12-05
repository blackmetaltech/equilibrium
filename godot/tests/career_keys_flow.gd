extends SceneTree
## Career: the keys a stop asks for are on the screen and answer a real mouse press (bugs 153, 154). A stop for a contract offer shows Sign and Decline in the strip that stays in view;
## an argon (plant) incident shows its card with GO TO THE PLANT, CALL THE CONTRACTOR and IGNORE IT in that strip, and Jump to plant opens the plant that is named. Every key is pressed
## the way a player does: a mouse click at its centre on the window, and only when that centre lies in the visible part of its scroll. At 1920x1080 and 1280x800.
## Prints CAREER-KEYS-FLOW checks=N and CAREER-KEYS-FLOW OK / FAILED n.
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
## The first button called `nm` (or starting with `nm` when it ends in *) that is shown, or null.
func shown(nm: String) -> Button:
	for b in board().find_children(nm, "Button", true, false):
		if (b as Button).is_visible_in_tree(): return b as Button
	return null
## True when the centre of `c` is in the visible part of the scroll that holds it and inside the window.
func on_screen(c: Control) -> bool:
	var host: Control = board().pin_scroll if board().pin_scroll.is_ancestor_of(c) else board().scroll
	var p := c.get_global_rect().get_center()
	return host.get_global_rect().has_point(p) and Rect2(Vector2.ZERO, Vector2(root.size)).has_point(p)
## A player's click: press and release at the centre of the key, through the window.
func click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for pr in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; e.position = p; e.global_position = p
		root.push_input(e); await frames(2)
	await frames(4)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"
	var backup := ""
	if FileAccess.file_exists(CareerSave.engine_file()): backup = FileAccess.get_file_as_string(CareerSave.engine_file())
	CareerSave.force = true; CareerSave.path = "user://eq_career_resume_keys_test.json"; CareerSave.clear()
	CareerIncident.path = "user://eq_career_incident_keys_test.json"; CareerIncident.clear()
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(4)
		await _offer(sz)
		await _incident(sz)
		await _sheet(sz)
		await _band(sz)
	if backup != "":
		var f := FileAccess.open(CareerSave.engine_file(), FileAccess.WRITE); f.store_string(backup); f.close()
	CareerSave.clear(); CareerIncident.clear(); CareerSave.force = false
	print("CAREER-KEYS-FLOW checks=%d" % checks)
	print("CAREER-KEYS-FLOW OK" if fails == 0 else "CAREER-KEYS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func fresh(seed := 11) -> void:
	OS.set_environment("CB_NEW", "1"); app.pinned_seed = seed
	app.start_level("CAREER", true); await frames(4)
	OS.unset_environment("CB_NEW")
	Notebook.close(app); await frames(3)
	await refresh()

## Month by month until `until` says stop (the yearly decision is answered B as it comes).
func run_until(until: Callable) -> bool:
	for i in 60:
		if bool(dash().decision.pending): act("answer", [1]); await refresh()
		if bool(dash().needsAck): await board().continue_anyway()
		else: await board().advance_to_decision()
		await frames(6); await refresh()
		if until.call(): return true
	return false

func _offer(sz: Vector2i) -> void:
	var tag := "%dx%d" % [sz.x, sz.y]
	await fresh()
	var ok := await run_until(func(): return str(dash().whyKind) == "offer")
	check(ok, "%s: a stop for a contract offer comes (%s)" % [tag, str(dash().whyKind)])
	if not ok: return
	var ka := shown("StopAccept_*"); var kd := shown("StopDecline_*")
	check(ka != null and on_screen(ka), "%s: the stop for an offer shows Accept where it can be pressed (%s)" % [tag, str(ka.get_global_rect()) if ka != null else "none"])
	check(kd != null and on_screen(kd), "%s: the stop for an offer shows Decline where it can be pressed" % tag)
	if ka == null or kd == null or not on_screen(ka) or not on_screen(kd): return
	var n0: int = (view().offers as Array).size()
	await click(kd); await frames(60)
	check((view().offers as Array).size() == n0 - 1, "%s: a click on Decline answers the offer (%d -> %d)" % [tag, n0, (view().offers as Array).size()])

func _incident(sz: Vector2i) -> void:
	var tag := "%dx%d" % [sz.x, sz.y]
	await fresh()
	var ok := await run_until(func(): var ic = dash().incident; return ic is Dictionary and bool((ic as Dictionary).pending))
	check(ok, "%s: an incident comes" % tag)
	if not ok: return
	var ic: Dictionary = dash().incident
	var kp := shown("IncidentPlant"); var kc := shown("IncidentContractor"); var ki := shown("IncidentIgnore")
	for p in [["IncidentPlant", kp], ["IncidentContractor", kc], ["IncidentIgnore", ki]]:
		var k: Button = p[1]
		check(k != null and on_screen(k), "%s: %s is where it can be pressed (%s)" % [tag, p[0], str(k.get_global_rect()) if k != null else "none"])
	if kp == null or not on_screen(kp): return
	await click(kp)
	check(str(app.b.g.get("level", "")) == str(ic.get("level", "x")), "%s: GO TO THE PLANT opens the incident level %s (now %s)" % [tag, str(ic.get("level")), str(app.b.g.get("level", ""))])

## Bug 155: the sheet is not a wall of red. At the incident stop the stop lines (what stopped it, what is open) take at most a third of the board, and they do not say the incident twice;
## the wheel over the sheet scrolls the sheet (at its end too) and never the hall camera behind it.
func _cams() -> Array:
	var out := []
	for n in app.find_children("*", "", true, false):
		if n.get("t_dist") != null and n is Node and (n.get("visible") != false): out.append(n)
	return out
func _sheet(sz: Vector2i) -> void:
	var tag := "%dx%d" % [sz.x, sz.y]
	await fresh()
	var ok := await run_until(func(): var ic = dash().incident; return ic is Dictionary and bool((ic as Dictionary).pending))
	if not ok: check(false, "%s: an incident comes (sheet)" % tag); return
	var h := 0.0; var texts := []
	for nm in ["WhyStopped", "Stopped"]:
		var l := board().pin.find_child(nm, true, false) as Label
		if l != null and l.is_visible_in_tree(): h += l.size.y; texts.append(l.text)
	check(h <= board().fit_h * 0.34, "%s: the stop lines take %.0f px of a %.0f px board (%s)" % [tag, h, board().fit_h, str(texts).left(200)])
	check(texts.size() <= 1 or not str(texts[1]).contains("incident"), "%s: the open-warning line does not repeat the incident (%s)" % [tag, str(texts).left(200)])
	var cams := _cams()
	check(not cams.is_empty(), "%s: the hall camera is found" % tag)
	var d0 := []
	for c in cams: d0.append(c.get("t_dist"))
	var p := board().scroll.get_global_rect().get_center()
	board().scroll.scroll_vertical = 100000; await frames(3)
	for dn in [false, true, true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN if dn else MOUSE_BUTTON_WHEEL_UP; e.pressed = true; e.position = p; e.global_position = p
		root.push_input(e); await frames(2)
	await frames(10)
	for i in cams.size(): check(is_equal_approx(float(cams[i].get("t_dist")), float(d0[i])), "%s: the wheel over the sheet does not zoom the hall camera (%.2f -> %.2f)" % [tag, d0[i], cams[i].get("t_dist")])

## Bug 155 (re-check 12-05): no blank band above the Advance keys after a Decline or after the inspects, and the keys stay put across the inspects.
## The band is the gap between the top of the board and the Advance row (plus any slack in the pinned strip: the strip is no taller than what is in it).
var base_gap := -1.0
func _band_check(tag: String, why: String) -> void:
	var b := board(); var row := b.pin.find_child("Advance1", true, false) as Control
	var gap := row.get_global_rect().position.y - b.get_global_rect().position.y
	if base_gap < 0.0: base_gap = gap
	var slack := b.pin_scroll.size.y - b.pin.get_combined_minimum_size().y
	var held := []
	for c in b.pin.get_children(): if str(c.name).begins_with("Held_"): held.append("%s %.0f at %d" % [c.name, (c as Control).size.y, c.get_index()])
	print("BAND %s %s gap=%.0f slack=%.0f held=%s" % [tag, why, gap, slack, str(held)])
	check(gap <= base_gap + 4.0, "%s: %s: no blank band above the Advance keys (%.0f px under the board top, %.0f on a fresh sheet; held %s)" % [tag, why, gap, base_gap, str(held)])
	check(slack <= 6.0, "%s: %s: the pinned strip has no empty slack (%.0f px)" % [tag, why, slack])
func _keys_now() -> Dictionary:
	var out := {}
	for k in board().find_children("*", "Button", true, false):
		var bb := k as Button
		if bb.is_visible_in_tree() and not str(bb.name).begins_with("@") and (board().pin_scroll.get_global_rect().intersects(bb.get_global_rect()) or board().scroll.get_global_rect().intersects(bb.get_global_rect())): out[str(bb.name)] = bb.get_global_rect()
	return out
func _band(sz: Vector2i) -> void:
	var tag := "%dx%d" % [sz.x, sz.y]
	await fresh(); base_gap = -1.0
	await _band_check(tag, "fresh sheet")
	var ok := await run_until(func(): return str(dash().whyKind) == "offer")
	if not ok: check(false, "%s: an offer stop comes (band)" % tag); return
	await _band_check(tag, "offer stop")
	var kd := shown("StopDecline_*")
	if kd != null:
		await click(kd); await frames(60); await refresh()
		await _band_check(tag, "after Decline")
	# the inspects: press every Inspect key twice (it asks twice); after each the other keys stay where they were
	var guard := 0
	while guard < 40 and board().find_children("StopInspect_*", "Button", true, false).size() + board().find_children("StrikeInspect_*", "Button", true, false).size() < 1:
		act("advance", [1]); guard += 1
		if bool(dash().decision.pending): act("answer", [1])
		await refresh()
	var done := 0
	for i in 6:
		var ks: Array = board().find_children("StopInspect_*", "Button", true, false) + board().find_children("StrikeInspect_*", "Button", true, false)
		ks = ks.filter(func(k): return (k as Button).is_visible_in_tree() and not (k as Button).disabled)
		if ks.is_empty(): break
		var nm := str((ks[0] as Button).name)
		(ks[0] as Button).pressed.emit(); await frames(4)
		var a := _keys_now(); a.erase(nm)
		var k2 := board().find_child(nm, true, false) as Button
		if k2 != null: k2.pressed.emit()
		await frames(4); await refresh(); done += 1
		var b := _keys_now(); var mv := []
		for k in a.keys():
			if b.has(k) and absf((a[k] as Rect2).position.y - (b[k] as Rect2).position.y) > 0.6: mv.append("%s %.0f -> %.0f" % [k, (a[k] as Rect2).position.y, (b[k] as Rect2).position.y])
		check(mv.is_empty(), "%s: inspect %d (%s): no key moves (%s)" % [tag, done, nm, str(mv).left(300)])
		await _band_check(tag, "after inspect %d" % done)
	check(done >= 1, "%s: at least one inspect was pressed (%d)" % [tag, done])
