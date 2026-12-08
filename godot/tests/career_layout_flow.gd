extends SceneTree
## Bug 201 / E3: the Career board does not reflow after an action. The global rect of every named button on the board is recorded, one key is pressed, and every other
## button that is still there must stand where it stood (both before the pressed key and below it, in the pinned strip and in the scroll). Covered: the STRIKE AHEAD panel
## (two Inspect keys, one after the other: the case from the hand play at year 4), the plant cards (Catalyst), the investments (Buy) and the contract offers (Accept).
## Prints CAREER-LAYOUT-FLOW checks=N and CAREER-LAYOUT-FLOW OK / FAILED n.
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
func dash() -> Dictionary: return app.b.q("levelView").dashboard
func board() -> CareerBoard: return app.lvbay.panel as CareerBoard
func btn(nm: String) -> Button: return board().find_child(nm, true, false) as Button
func refresh() -> void:
	app.lvbay.refresh(true); await frames(6)

## name -> global Rect2 of every visible, named button the cursor can be on: the keys of the pinned strip and the keys in view in the scroll.
func rects() -> Dictionary:
	var out := {}
	var pin_r := board().pin_scroll.get_global_rect(); var sc_r := board().scroll.get_global_rect()
	for b in board().find_children("*", "Button", true, false):
		var bb := b as Button
		if not bb.is_visible_in_tree() or str(bb.name).begins_with("@"): continue
		var r := bb.get_global_rect()
		if pin_r.encloses(r) or sc_r.encloses(r): out[str(bb.name)] = r
	return out
## Scroll the board so that key `nm` stands in the middle of the view (a key in the pinned strip is already in view).
func bring(nm: String) -> void:
	var k := btn(nm)
	if k == null or board().pin_scroll.get_global_rect().encloses(k.get_global_rect()): return
	board().scroll.scroll_vertical += int(k.get_global_rect().get_center().y - board().scroll.get_global_rect().get_center().y); await frames(3)
func moved(a: Dictionary, b: Dictionary, skip: Array) -> Array:
	var out := []
	for k in a.keys():
		if skip.has(k) or not b.has(k): continue
		var ra: Rect2 = a[k]; var rb: Rect2 = b[k]
		if absf(ra.position.x - rb.position.x) > 0.6 or absf(ra.position.y - rb.position.y) > 0.6: out.append("%s %s -> %s" % [k, str(ra.position), str(rb.position)])
	return out
## Press `nm` `times` times (an arming key asks twice); after every press no other key moved.
func press_stable(nm: String, times: int, why: String) -> void:
	for i in times:
		var k := btn(nm)
		if k == null or k.disabled: check(false, "%s: key %s is there and live (press %d)" % [why, nm, i + 1]); return
		await bring(nm)
		var a := rects(); var sv := board().scroll.scroll_vertical
		k.pressed.emit(); await frames(4); await refresh()
		var m := moved(a, rects(), [nm])
		check(m.is_empty(), "%s: press %d of %s moves no other key (%d moved: %s)" % [why, i + 1, nm, m.size(), str(m.slice(0, 4))])
		check(board().scroll.scroll_vertical == sv, "%s: the board does not scroll by itself (%d -> %d)" % [why, sv, board().scroll.scroll_vertical])

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"
	var backup := ""
	if FileAccess.file_exists(CareerSave.engine_file()): backup = FileAccess.get_file_as_string(CareerSave.engine_file())
	CareerSave.force = true; CareerSave.path = "user://eq_career_layout_test.json"; CareerSave.clear()
	CareerIncident.path = "user://eq_career_incident_layout_test.json"; CareerIncident.clear()
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(4)
	OS.set_environment("CB_NEW", "1"); app.pinned_seed = 11
	app.start_level("CAREER", true); await frames(4)
	OS.unset_environment("CB_NEW")
	Notebook.close(app); await frames(3)
	var g := 0   # a lazy line: nothing inspected, so the year-end check warns about several plants at once
	while g < 120 and (dash().strikePlants as Array).size() < 2:
		if bool(dash().decision.pending): act("answer", [1])
		if bool(dash().needsAck): act("ackWarning", [])
		act("advance", [1]); g += 1
	check((dash().strikePlants as Array).size() >= 2, "a strike warning for two plants is up (%s)" % str(dash().strikePlants))
	await refresh(); board().open_all(); await frames(4)
	# STRIKE AHEAD: Inspect asks twice; the second plant's key must not move when the first plant's row turns into its mark
	var sp: Array = dash().strikePlants
	for pid in sp.slice(0, 2): await press_stable("StrikeInspect_" + str(pid), 2, "STRIKE AHEAD " + str(pid))
	check(board().find_children("InspSettled_*", "Label", true, false).size() == 2, "two Inspected marks stand in the strike block")
	# the plant cards
	for pid in ["meoh"]:
		if btn("Catalyst_" + pid) != null and not btn("Catalyst_" + pid).disabled: await press_stable("Catalyst_" + pid, 2, "plant card " + pid)
		else: check(false, "the Catalyst key of %s is live" % pid)
	# the plant card's own Inspect key (it asks twice and changes the card's lines)
	if btn("Inspect_meoh") != null and not btn("Inspect_meoh").disabled: await press_stable("Inspect_meoh", 2, "plant card meoh inspect")
	else: check(false, "the Inspect key of meoh is live")
	# the investments
	await press_stable("Invest_heat", 2, "investments")
	# the contract offers
	var acc: Array = board().find_children("Accept_*", "Button", true, false)
	check(not acc.is_empty() and not (acc[0] as Button).disabled, "an offer can be accepted")
	if not acc.is_empty(): await press_stable(str(acc[0].name), 2, "contract offers")
	if backup != "":
		var f := FileAccess.open(CareerSave.engine_file(), FileAccess.WRITE); f.store_string(backup); f.close()
	CareerSave.clear(); CareerIncident.clear(); CareerSave.force = false
	print("CAREER-LAYOUT-FLOW checks=%d" % checks)
	print("CAREER-LAYOUT-FLOW OK" if fails == 0 else "CAREER-LAYOUT-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
