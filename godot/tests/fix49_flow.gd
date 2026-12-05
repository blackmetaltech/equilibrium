extends SceneTree
## Bug 49 (pass-2 playtest, Career): a player did not find how to book an inspection; the overdue strikes ended the run at month 24. The INSPECT key lived
## only on the open plant card, far down the board's scroll, while the warnings said "Inspect the plant". This flow holds the fix at 1600x900 in the new look:
##  1. when an inspection comes due and stops the run, the stop line says to press Inspect, and an Inspect key for that plant stands on screen under it;
##     two presses inspect the plant (the engine's inspection clock resets) and the warning goes;
##  2. when a plant is left overdue until a strike is ahead, the STRIKE AHEAD banner has an Inspect key beside that plant's line, on screen, and two
##     presses take the plant off the strike list.
## Prints FIX49-FLOW checks=N and FIX49-FLOW OK / FIX49-FLOW FAILED n.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func act(name: String, args: Array) -> Dictionary:
	var r: Dictionary = app.b.act("levelAct", [name] + args); app.game_on_changed(); return r
func view() -> Dictionary: return app.b.q("levelView")
func refresh() -> void:
	app.lvbay.refresh(true); await frames(6)
func board(): return app.lvbay.panel

## Visible without scrolling: shown, inside its own viewport, inside the board panel and inside every clipping ancestor (the board's scroll).
func _on_screen(b: Control) -> bool:
	if b == null or not b.is_visible_in_tree(): return false
	var r := b.get_global_rect().grow(-1.0)
	if not b.get_viewport().get_visible_rect().encloses(r): return false
	var n: Node = b.get_parent()
	while n != null:
		if n is Control and ((n as Control).clip_contents or n is ScrollContainer or n == board()) and not (n as Control).get_global_rect().encloses(r): return false
		n = n.get_parent()
	return true

func _plant(id: String) -> Dictionary:
	for p in view().plants: if str(p.id) == id: return p
	return {}

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)   # headless: a size set before the first frames is not kept
	check(root.size == Vector2i(1600, 900), "the window is 1600x900 once the app is up (%s)" % str(root.size))
	app.start_level("CAREER", true); await frames(4)
	Notebook.close(app); await frames(3)
	await refresh()
	await _due_stop()
	await _strike_ahead()
	print("FIX49-FLOW checks=%d" % checks)
	print("FIX49-FLOW OK" if fails == 0 else "FIX49-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## Single months (a pending decision lapses, as Lena's did) until an inspection warning stops the run.
func _due_stop() -> void:
	var guard := 0; var pid := ""
	while guard < 30:
		var v := view(); var d: Dictionary = v.dashboard
		if bool(d.get("needsAck", false)):
			for p in v.plants: if bool(p.get("inspectionWarn", false)) and int(p.turnaroundMonth) < 0: pid = str(p.id); break
		if pid != "": break
		act("advance", [1]); guard += 1
	check(pid != "", "an inspection comes due and stops the run (month %d)" % int(view().dashboard.month))
	if pid == "": return
	await refresh()
	var notes := "; ".join(PackedStringArray(view().dashboard.get("stoppedNotes", [])))
	check(notes.contains("Press Inspect"), "the stop line says to press Inspect (%s)" % notes.left(160))
	var k: Button = board().find_child("StopInspect_" + pid, true, false)
	check(k != null and _on_screen(k), "an Inspect key for %s stands on screen under the stop line (%s)" % [pid, str(k.get_global_rect()) if k != null else "none"])
	if k == null: return
	check(not k.disabled, "...and it can be pressed")
	k.emit_signal("pressed"); await frames(3)
	k = board().find_child("StopInspect_" + pid, true, false)
	check(k != null and k.text.begins_with("Press again"), "the first press arms it: Press again (%s)" % (k.text if k != null else "gone"))
	if k == null: return
	k.emit_signal("pressed"); await frames(4); await refresh()
	check(int(_plant(pid).get("monthsSinceInspection", 99)) == 0, "the second press inspects %s: its inspection clock is back to 0 (%s)" % [pid, str(_plant(pid).get("monthsSinceInspection", "?"))])
	var notes2 := "; ".join(PackedStringArray(view().dashboard.get("stoppedNotes", [])))
	check(not notes2.contains(str(_plant(pid).get("label", pid)) + ": inspection"), "...and its warning is gone from the stop line (%s)" % notes2.left(160))

## Leave the other plants overdue (Continue anyway, single months) until a strike is ahead; the banner carries the key.
func _strike_ahead() -> void:
	var guard := 0; var sp: Array = []
	while guard < 40 and str(app.b.g.get("status", "playing")) == "playing":
		var v := view(); sp = []
		for ln in v.dashboard.get("strikeLines", []):
			var nm := str(ln).get_slice(":", 0).to_lower()
			for p in v.plants: if nm != "" and str(p.label).to_lower().contains(nm): sp.append(str(p.id))
		if not sp.is_empty(): break
		act("advance", [1]); guard += 1
	check(not sp.is_empty(), "a plant left overdue brings a STRIKE AHEAD banner (month %d)" % int(view().dashboard.month))
	if sp.is_empty(): return
	await refresh()
	var pid := str(sp[0])
	var k: Button = board().find_child("StrikeInspect_" + pid, true, false)
	check(k != null and _on_screen(k), "the strike banner has an Inspect key beside %s, on screen (%s vis %s vp %s)" % [pid, str(k.get_global_rect()) if k != null else "none", str(k.is_visible_in_tree()) if k != null else "-", str(k.get_viewport().get_visible_rect()) if k != null else "-"])
	if k == null or k.disabled: check(false, "the strike banner's key can be pressed"); return
	k.emit_signal("pressed"); await frames(3)
	k = board().find_child("StrikeInspect_" + pid, true, false)
	if k != null: k.emit_signal("pressed")
	await frames(4); await refresh()
	var lines := "; ".join(PackedStringArray(view().dashboard.get("strikeLines", [])))
	var gone := true
	for ln in view().dashboard.get("strikeLines", []): if str(_plant(pid).get("label", pid)).to_lower().contains(str(ln).get_slice(":", 0).to_lower()): gone = false
	check(gone, "two presses take %s off the strike list (%s)" % [pid, lines])
	# a handheld-size window: the remaining strike lines keep their keys on screen
	root.size = Vector2i(1280, 800); await frames(6); await refresh()
	var left: Array = []
	for n in board().find_children("StrikeInspect_*", "Button", true, false): if _on_screen(n): left.append(n.name)
	check(not left.is_empty(), "at 1280x800 the other strike lines keep an Inspect key on screen (%s)" % str(left))
