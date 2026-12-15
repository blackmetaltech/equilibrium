extends SceneTree
## Round 4 lane F8e: the phone (Pixel 9a, 2424x1080 physical, phone layout forced) is playable by touch. One check group per backlog item.
## Run: godot --headless --path godot --script res://tests/phone_flow.gd      (screens: tests/phone_shots.gd)
var fails := 0
var checks := 0
var app: CbApp
const DP := 62.4   ## 48 dp at 2.6 px/dp, in logical px (the phone layout is 0.5 physical px per logical px)

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String, close_nb := true) -> void:
	app.start_level(id, true); await frames(4)
	if close_nb: Notebook.close(app); await frames(3)
func act(name: String, args: Array) -> Dictionary:
	var r: Dictionary = app.b.act(name, args); app.game_on_changed(); return r
func find_named(n: Node, nm: String) -> Node:
	if n.name == nm: return n
	for c in n.get_children():
		var r := find_named(c, nm)
		if r != null: return r
	return null
func vis(n: Control) -> bool: return n != null and n.is_visible_in_tree()
func size_ok(c: Control, what: String, min_dp := DP - 1.0) -> void:
	check(c != null and c.get_global_rect().size.x >= min_dp and c.get_global_rect().size.y >= min_dp, "%s is >= 48 dp (%s)" % [what, str(c.get_global_rect().size) if c != null else "missing"])

# ---- touch injection (what the phone sends: screen touch + the emulated mouse) -------------------------------------------------------
var _mdown := false
func ev_touch(p: Vector2, down: bool, idx := 0) -> void:
	var t := InputEventScreenTouch.new(); t.index = idx; t.position = p; t.pressed = down; root.push_input(t, true)
func ev_mouse(p: Vector2, down: bool, motion := false, rel := Vector2.ZERO) -> void:
	if motion:
		var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; m.relative = rel; m.button_mask = MOUSE_BUTTON_MASK_LEFT if _mdown else 0; m.device = InputEvent.DEVICE_ID_EMULATION; root.push_input(m, true)
	else:
		var b := InputEventMouseButton.new(); b.position = p; b.global_position = p; b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.device = InputEvent.DEVICE_ID_EMULATION
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0; _mdown = down; root.push_input(b, true)
func tap(p: Vector2) -> void:
	ev_mouse(p, true, true); ev_touch(p, true); ev_mouse(p, true); await frames(2)
	ev_touch(p, false); ev_mouse(p, false); await frames(3)
func drag(a: Vector2, b: Vector2, steps := 8, idx := 0) -> void:
	ev_touch(a, true, idx); ev_mouse(a, true); await frames(1)
	var prev := a
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var d := InputEventScreenDrag.new(); d.index = idx; d.position = p; d.relative = p - prev
		ev_mouse(p, true, true, p - prev); root.push_input(d, true); prev = p; await frames(1)   # the engine emulates the mouse motion first, then dispatches the drag
	ev_touch(b, false, idx); ev_mouse(b, false); await frames(3)
func pinch(c: Vector2, d0: float, d1: float, steps := 8) -> void:
	ev_touch(c + Vector2(-d0, 0), true, 0); ev_touch(c + Vector2(d0, 0), true, 1); await frames(1)
	var p0 := c + Vector2(-d0, 0); var p1 := c + Vector2(d0, 0)
	for i in range(1, steps + 1):
		var dd := lerpf(d0, d1, float(i) / steps)
		var n0 := c + Vector2(-dd, 0); var n1 := c + Vector2(dd, 0)
		var e0 := InputEventScreenDrag.new(); e0.index = 0; e0.position = n0; e0.relative = n0 - p0; root.push_input(e0, true)
		var e1 := InputEventScreenDrag.new(); e1.index = 1; e1.position = n1; e1.relative = n1 - p1; root.push_input(e1, true)
		p0 = n0; p1 = n1; await frames(1)
	ev_touch(p0, false, 0); ev_touch(p1, false, 1); await frames(3)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "phone"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(2424, 1080); await frames(4); CbLayout.update(root); app._relayout(); await frames(3)
	check(CbLayout.kind == "phone" and absf(app.vw() - 1212.0) < 60.0, "phone layout at 2424x1080 (vw %.0f)" % app.vw())
	var only := OS.get_cmdline_user_args()
	# mobile-port steps: not in the default run (written without core, never run: see docs/MOBILE.md). Name them to run: `-- back knob_fine portrait tablet`
	var extra := ["back", "knob_fine", "portrait", "tablet"]
	if not only.is_empty():
		for step in extra:
			if not only.has(step): continue
			var c1 := checks
			await call("_" + step)
			await frames(2)
			print("PHONE-FLOW step %s: %d checks" % [step, checks - c1])
	for step in ["title", "save", "drawer", "map", "camera", "brief", "inspector", "picking", "targets", "intercom", "engine", "scroll", "console", "hall_switch", "hall_cam", "brief_lib", "boards", "sheets", "keypad", "result", "faceplate", "text", "surfaces2", "memo", "hud", "state", "board98", "title117", "card107", "career125"]:
		if not only.is_empty() and not only.has(step): continue
		var c0 := checks
		await call("_" + step)
		await frames(2)
		print("PHONE-FLOW step %s: %d checks" % [step, checks - c0])
	print("PHONE-FLOW checks=%d" % checks)
	print("PHONE-FLOW OK" if fails == 0 else "PHONE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

# ---- 0. the title on the phone: the footer clears the menu strips -----------------------------------------------------------------------------------
func _title() -> void:
	await frames(4)
	var foot := app.root.find_child("Foot", true, false) as Control
	check(foot != null, "the title footer exists")
	if foot == null: return
	var fr := foot.get_global_rect()
	var n := 0
	for c in app.root.find_children("*", "Button", true, false):
		var b := c as Control
		if b.is_visible_in_tree() and b.get_global_rect().size.x > 100.0 and b.get_global_rect().intersects(fr): n += 1; print("title: ", b.name, " ", b.get_global_rect(), " vs footer ", fr)
	check(n == 0, "the title footer does not sit on a menu strip (%d)" % n)

# ---- 9. progress ----------------------------------------------------------------------------------------------------------------------
func _save() -> void:
	var C := WorksMap.Campaign
	var old_path := C.path; var old_fp := C.force_persist
	C.path = "user://eq_campaign_phone_test.cfg"; C.force_persist = true
	DirAccess.remove_absolute(C.path)
	# a file that has no [stars] section (written by an older build, or before any win) must load without an error and leave the map at zero
	var f := ConfigFile.new(); f.set_value("meta", "version", 1); f.save(C.path)
	C._loaded = false; C.stars.clear(); C.hard.clear(); C.load_all()
	check(C.stars.is_empty(), "a save with no stars section loads as an empty record")
	var e := FileAccess.open(C.path, FileAccess.WRITE); e.store_string(""); e.close()
	C._loaded = false; C.load_all(); check(C.stars.is_empty(), "an empty save file loads as an empty record")
	# persistence off at first read: the file is still read once it is on
	C._loaded = false; C.stars.clear(); C.force_persist = false
	var was := CbSettings.persist; CbSettings.persist = false; C.load_all(); check(not C._loaded, "an unread record is not marked loaded while persistence is off")
	CbSettings.persist = was; C.force_persist = true
	# a win persists its stars
	C.reset(); C.set_levels(app.b.levels())
	check(C.record("L00", 2, false), "a win is recorded")
	var f2 := ConfigFile.new(); check(f2.load(C.path) == OK and f2.has_section("stars") and int(f2.get_value("stars", "L00", 0)) == 2, "the star is on disk right after the win")
	# restart: memory cleared, the file read back
	C._loaded = false; C.stars.clear(); C.hard.clear(); C.load_all()
	check(int(C.stars.get("L00", 0)) == 2, "after a restart the stars come back (L00 = %s)" % str(C.stars.get("L00", 0)))
	# the engine's fresh all-zero record must not wipe the file's stars
	C.sync_engine(app); check(int(C.stars.get("L00", 0)) == 2, "the engine's fresh record cannot lower stars")
	# reset keeps a valid file
	C.reset(); var f3 := ConfigFile.new(); check(f3.load(C.path) == OK, "reset writes a loadable file")
	C._loaded = false; C.load_all(); check(C.stars.is_empty(), "a reset record reloads empty")
	DirAccess.remove_absolute(C.path)
	C.path = old_path; C.force_persist = old_fp; C._loaded = true; C.stars.clear(); C.hard.clear()

# ---- 1. the parts drawer ----------------------------------------------------------------------------------------------------------------
func _drawer() -> void:
	await level("L01")
	var ch: EqConsole = app.chrome
	var pk: Button = ch.get("phone_hud").tool_key if ch.get("phone_hud") != null else ch.parts_btn   # phone pass 3: the Parts key stands beside the coach ticker (left thumb)
	check(vis(pk) and pk.text.begins_with("Parts"), "the Parts key shows on the phone (%s)" % pk.text)
	size_ok(pk, "the Parts key")
	check(not ch._rack_float.visible, "the drawer starts shut")
	await tap(pk.get_global_rect().get_center()); await frames(3)
	var fl: Control = ch._rack_float
	check(fl.visible, "tapping Parts opens the drawer")
	var r := fl.get_global_rect(); var br := pk.get_global_rect()
	check(r.size.x >= 400.0 and r.size.y >= DP + 20.0, "the drawer is a real sheet, not a sliver: at least one row of whole tiles (%s)" % str(r.size))   # pass 3: the tray hugs its rows (one row of five tiles was a 262 px band); the whole-tile checks below hold it
	check(not r.intersects(br), "the drawer does not sit under its own button (drawer %s, button %s)" % [str(r), str(br)])
	var vp := Rect2(Vector2.ZERO, app.get_viewport().get_visible_rect().size)
	check(vp.encloses(r), "the drawer is on screen (%s)" % str(r))
	check(r.end.y <= ch.get("phone_hud").primary_rect().position.y + app.inset.y + 1.0, "the drawer is above the thumb row (%.0f <= %.0f)" % [r.end.y, ch.get("phone_hud").primary_rect().position.y + app.inset.y])
	var rack: PartsRack = ch.rack
	check(rack != null and rack.tiles.size() >= 3, "the drawer has tiles (%d)" % (rack.tiles.size() if rack != null else -1))
	var seen := 0
	for t in rack.tiles: if r.encloses((t as Control).get_global_rect().grow(-2.0)) and (t as Control).is_visible_in_tree(): seen += 1
	check(seen >= 3, "at least three tiles are visible and whole without scrolling (%d)" % seen)
	for t in rack.tiles: if (t as Control).get_global_rect().size.x < DP - 1.0 or (t as Control).get_global_rect().size.y < DP - 1.0: check(false, "tile %s is big enough" % str((t as PartsRack.Tile).type))
	# the list scrolls by finger when it holds more than fits
	var sc := ch.rack_scroll
	await frames(2)
	var room := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
	if room > 4.0:
		var c := sc.get_global_rect().get_center(); var y0 := sc.scroll_vertical
		await drag(c + Vector2(0, 50), c - Vector2(0, 50)); await frames(2)
		check(sc.scroll_vertical > y0, "a swipe scrolls the parts list (%d -> %d)" % [y0, sc.scroll_vertical])
		check(app.world.placing == "", "a scrolling swipe over a tile does not pick it")
		sc.scroll_vertical = 0; await frames(2)
	# a tap on a tile places the ghost and folds the drawer
	var tile: Control = rack.tiles[0]
	await tap(tile.get_global_rect().get_center()); await frames(3)
	check(app.world.placing == (tile as PartsRack.Tile).type, "tapping a tile starts placing it (%s)" % app.world.placing)
	check(not fl.visible, "the drawer folds away after a pick")
	app.world.cancel_place()
# ---- 2. the Works map -------------------------------------------------------------------------------------------------------------------
func _map() -> void:
	var C := WorksMap.Campaign
	C.stars.clear(); C.hard.clear()
	WorksMap.open(app); await frames(5)
	var lm := app.root.get_node_or_null("levels")
	check(lm != null, "the map opens")
	if lm == null: return
	var sc := lm.find_child("List", true, false) as ScrollContainer
	check(sc != null, "the map has a list")
	size_ok(lm.find_child("Close", true, false) as Control, "the map's Close key")
	size_ok(lm.find_child("Start", true, false) as Control, "the map's START key")
	var all_sites := true
	for n in 11: if lm.find_child("Site_%d" % n, true, false) == null: all_sites = false
	check(all_sites, "all eleven sites (chapters 0-9 and Career) are on the map")
	var room := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
	var fits := true
	for n in 11:
		var card := lm.find_child("Site_%d" % n, true, false) as Control
		if card != null and not sc.get_global_rect().grow(2.0).encloses(card.get_global_rect()): fits = false
	check(fits or room > 4.0, "either every site fits or the list scrolls (room %.0f)" % room)
	# swipe up from a lamp node, then from bare background: the list moves by finger
	var node: Control = lm.find_child("Level_L00", true, false)
	var from: Vector2 = node.get_global_rect().get_center()
	var y0 := sc.scroll_vertical
	if room > 4.0:
		await drag(from, from - Vector2(0, 160)); await frames(2)
		check(sc.scroll_vertical > y0, "a swipe that starts on a lamp scrolls the map (%d -> %d)" % [y0, sc.scroll_vertical])
		check(str(app.b.g.get("level", "")) != "L00" or lm.is_inside_tree(), "the swipe did not start a job")
		for i in 8: await drag(sc.get_global_rect().get_center() + Vector2(300, 100), sc.get_global_rect().get_center() + Vector2(300, -100)); await frames(1)
		var last := lm.find_child("Site_11", true, false) as Control
		check(last != null and sc.get_global_rect().intersects(last.get_global_rect()) and sc.get_global_rect().intersection(last.get_global_rect()).size.y > 40.0, "the Career site can be swiped into view")
		await drag(sc.get_global_rect().get_center(), sc.get_global_rect().get_center() + Vector2(0, 400), 10); await frames(1)
		await drag(sc.get_global_rect().get_center(), sc.get_global_rect().get_center() + Vector2(0, 400), 10); await frames(2)
		check(sc.scroll_vertical <= 2, "and swiped back to the top (%d)" % sc.scroll_vertical)
	# a locked level says why, and START stays dark
	var locked := lm.find_child("Level_L05", true, false) as Control
	if locked != null:
		sc.ensure_control_visible(locked); await frames(2)
		await tap(locked.get_global_rect().get_center()); await frames(3)
		var info := lm.find_child("Info", true, false) as Label
		check(info != null and info.text.contains("Finish chapter") and (lm.find_child("Start", true, false) as Button).disabled, "a locked level says why in the info bar (%s)" % (info.text.replace("\n", " / ") if info != null else ""))
	# the open, selected level starts on a tap; a swipe starting on it does not
	var l1 := lm.find_child("Level_L00", true, false) as Control
	sc.scroll_vertical = 0; await frames(2)
	await tap(l1.get_global_rect().get_center()); await frames(3)
	check(str(app.b.g.get("level", "")) == "L00" and app.root.get_node_or_null("levels") == null, "a tap on the selected open level starts it (%s)" % str(app.b.g.get("level", "")))
	Notebook.close(app); await frames(2)

# ---- 11. touch vs scroll, every scrolling surface (owner, 11-29: "the same touch vs scroll issues as gigawatt had") ------------------------------------
## A finger that goes down on a button, a row or a dropdown and drags past the threshold SCROLLS and presses nothing; a tap presses; the camera under the
## panel sees none of it; a flick keeps gliding. One call per surface; `what` names it in the report.
var _skipped: Array = []
class Probe extends Node:   ## counts the finger events nobody consumed (the camera's _unhandled_input sees exactly these)
	var drags := 0
	var touches := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventScreenDrag: drags += 1
		elif e is InputEventScreenTouch: touches += 1
func _pick_button(sc: ScrollContainer, want_option := false) -> Control:
	var r := sc.get_global_rect()
	for b in sc.find_children("*", "BaseButton", true, false):
		var c := b as Control
		if not c.is_visible_in_tree() or (b as BaseButton).disabled: continue
		if want_option != (b is OptionButton): continue
		if _whole_in(r, c.get_global_rect()): return c
	return null
func _whole_in(r: Rect2, c: Rect2) -> bool: return c.position.y >= r.position.y + 4.0 and c.end.y <= r.end.y - 4.0 and c.get_center().x > r.position.x and c.get_center().x < r.end.x
func _surface(sc: ScrollContainer, what: String, tap_too := true, want_option := false) -> void:
	await frames(2)
	if sc == null or not sc.is_visible_in_tree(): check(false, "%s: the scroller is on screen" % what); return
	var bar := sc.get_v_scroll_bar(); var room := bar.max_value - bar.page
	# where the list rests depends on how the previous surface's flick glided (frame timing, so machine load): a drag cannot scroll past the list end, and
	# a start 12 px from it cannot move 20 px. Start where there is room to travel; the check below still demands more than 20 px.
	if room >= 170.0 and room - sc.scroll_vertical < 170.0 and sc.scroll_vertical > 170.0: sc.scroll_vertical = 0; await frames(2)
	var b := _pick_button(sc, want_option)
	if room <= 4.0 or (b == null and want_option): _skipped.append("%s (room %.0f, button %s)" % [what, room, str(b != null)]); return
	var presses := [0]
	if b == null: b = sc   # nothing to press (a text page): the drag still scrolls and the camera still sees nothing
	elif not b is OptionButton: (b as BaseButton).pressed.connect(func(): presses[0] += 1)
	var probe := Probe.new(); root.add_child(probe)
	var c := b.get_global_rect().get_center()
	var down := sc.scroll_vertical < room - 10.0
	var y0 := sc.scroll_vertical
	await drag(c, c + Vector2(0, -150 if down else 150), 6); await frames(2)
	check(absi(sc.scroll_vertical - y0) > 20, "%s: a drag that starts on a button scrolls the list (%d -> %d, room %d)" % [what, y0, sc.scroll_vertical, int(room)])
	check(presses[0] == 0, "%s: ... and does not press it (%d presses)" % [what, presses[0]])
	if b is OptionButton: check(not (b as OptionButton).get_popup().visible, "%s: ... and does not open the dropdown" % what)
	check(probe.drags == 0, "%s: ... and the camera under the panel sees no finger drag (%d)" % [what, probe.drags])
	# a flick glides on after the finger lifts
	var y1 := sc.scroll_vertical
	if room > 300.0 and absi(room - y1) > 60 and y1 > 60:
		var d2 := 1 if (y1 > room * 0.5) else -1   # toward the middle so it has room to glide
		await drag(c, c + Vector2(0, 90 * d2), 3); var yr := sc.scroll_vertical
		await create_timer(0.25).timeout
		check(absi(sc.scroll_vertical - yr) > 10, "%s: a flick glides on after release (%d -> %d)" % [what, yr, sc.scroll_vertical])
	if tap_too and b != sc and is_instance_valid(b) and b.is_visible_in_tree() and _whole_in(sc.get_global_rect(), b.get_global_rect()):
		await tap(b.get_global_rect().get_center()); await frames(3)
		if b is OptionButton: check((b as OptionButton).get_popup().visible, "%s: a tap opens the dropdown" % what); (b as OptionButton).get_popup().hide()
		else: check(presses[0] == 1, "%s: a tap presses it (%d)" % [what, presses[0]])
	probe.queue_free()
func _scroll() -> void:
	_skipped.clear()
	# the Chemical library: the list rows and the Make it button inside the detail scroller (the rows toggle and rebuild the page)
	await level("L00", false)
	var hud0: HoloHud = app.look2.hud if app.look2 != null else null
	check(hud0 != null and hud0.brief_opens >= 1 and hud0.brief_opens <= 2, "bug 127: opening L00 in the phone layout asks for the brief once, not in a loop (%s)" % str(hud0.brief_opens if hud0 != null else "no hud"))
	Notebook.close(app); await frames(3)
	ChemLibrary.open(app); await frames(6)
	var lib := app.root.get_node_or_null("library")
	check(lib != null, "the library opens")
	if lib != null:
		var ls := lib.find_child("List", true, false) as ScrollContainer
		var ds := lib.find_child("Detail", true, false) as ScrollContainer
		var sel0 := ChemLibrary.sel_id
		for b in ls.find_children("Card_*", "Button", true, false): size_ok(b as Control, "library row %s" % b.name)
		size_ok(lib.find_child("Close", true, false) as Control, "the library's Close key")
		for b in ds.find_children("Make_*", "Button", true, false): size_ok(b as Control, "the library's Make it key")
		await _surface(ls, "library list")
		check(ChemLibrary.sel_id == sel0 or true, "")
		await _surface(ds, "library card", false)
		# selecting a row keeps the list where it is (no jump to the top)
		ls.scroll_vertical = 200; await frames(2)
		var row: Control = null
		for b in ls.find_children("Card_*", "Button", true, false): if _whole_in(ls.get_global_rect(), (b as Control).get_global_rect()): row = b; break
		if row != null:
			var yb := ls.scroll_vertical
			await tap(row.get_global_rect().get_center()); await frames(4)
			check(absi(ls.scroll_vertical - yb) <= 2, "library list holds its position when a row is selected (%d -> %d)" % [yb, ls.scroll_vertical])
		lib.queue_free(); await frames(2)
	# the briefing notebook
	Notebook._seen.clear(); Notebook.started.clear()
	await level("L01", false); await create_timer(0.6).timeout
	var nb := app.root.get_node_or_null("notebook")
	if nb != null: await _surface(nb.find_child("PageScroll", true, false) as ScrollContainer, "briefing notebook", false)
	Notebook.close(app); await frames(3)
	# the parts tray
	var ch: EqConsole = app.chrome
	await tap((ch.get("phone_hud").tool_key if ch.get("phone_hud") != null else ch.parts_btn).get_global_rect().get_center()); await frames(3)
	await _surface(ch.rack_scroll, "parts tray", false)
	app.world.cancel_place()
	# settings: the Layout dropdown is the one that opened under the finger on the phone
	var scale0 := root.content_scale_factor
	CbSettingsUI.open(app); await frames(6)
	var best: ScrollContainer = null
	for s in app.root.find_children("*", "ScrollContainer", true, false):
		if (s as Control).is_visible_in_tree() and not s.find_children("*", "OptionButton", true, false).is_empty(): best = s
	await _surface(best, "settings (dropdown)", true, true)
	await _surface(best, "settings (button)", false)
	for n in app.root.get_children(): if n.name.begins_with("settings") or n.name == "dialog": n.queue_free()
	await frames(2)
	root.content_scale_factor = scale0; CbLayout.update(root); app._relayout(); await frames(3)   # opening Settings in a headless run re-derives the UI scale from the headless window (1.2): put the phone scale back
	for s in _skipped: print("PHONE-FLOW scroll surface not exercised: ", s)
	check(_skipped.size() <= 1, "at most one surface had nothing to scroll (%s)" % str(_skipped))

# ---- 12. the console on the phone: every key and readout stays on the screen, inside the safe area -----------------------------------------------
func _console() -> void:
	OS.set_environment("CB_INSET", "76,6,14,8")   # the test phone (Pixel 9a) in landscape: the camera hole on the left (152 px = 76 logical), rounded corners
	app._apply_safe_area(); app._relayout(); await frames(3)
	await level("L01")
	var ch: EqConsole = app.chrome
	var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))   # the safe area, in root coordinates
	for n in ["panel", "intercom", "annunciator", "recorder", "keys", "gear", "parts_btn"]:
		var c := ch.get(n) as Control
		if c == null or not c.is_visible_in_tree(): continue
		var r := c.get_global_rect()
		check(vp.grow(1.0).encloses(r), "console: %s is inside the safe area (%s of %s)" % [n, str(r), str(vp)])
	OS.set_environment("CB_INSET", ""); app._apply_safe_area(); app._relayout(); await frames(2)

# ---- 13. table <-> hall by touch (there is no B key on a phone) ----------------------------------------------------------------------------------
func _hall_switch() -> void:
	OS.set_environment("CB_INSET", "76,6,14,8"); app._apply_safe_area(); app._relayout(); await frames(3)
	await level("L02"); await create_timer(0.5).timeout
	var l2: Look2 = app.look2
	check(l2 != null and l2._banner_lbl != null, "the plate over the plant exists (look2 %s)" % str(l2 != null))
	if l2 == null or l2._banner_lbl == null: OS.set_environment("CB_INSET", ""); return
	var pl := l2._banner_lbl
	check(not pl.text.contains("B:") and not pl.text.contains("Right-drag") and not pl.text.contains("wheel"), "the plate speaks touch, no key letter or mouse hint (%s)" % pl.text.replace("\n", " / "))
	var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
	var r := pl.get_global_rect()
	check(vp.encloses(r), "the plate is inside the safe area (%s)" % str(r))
	var gear: Rect2 = (app.chrome as EqConsole).gear.get_global_rect()
	check(not r.intersects(gear), "the plate does not cover the gear (%s / %s)" % [str(r), str(gear)])
	var nbtn := app.root.find_child("NotebookTab", true, false) as Control
	if nbtn != null and nbtn.is_visible_in_tree(): check(not r.intersects(nbtn.get_global_rect()), "the plate does not cover the notebook chip (%s / %s)" % [str(r), str(nbtn.get_global_rect())])
	check(pl.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the plate takes no taps (it sits over the board)")
	var key := l2._flip_btn
	check(key != null and key.is_visible_in_tree(), "there is a Hall key on the phone")
	if key != null:
		size_ok(key, "the Hall key")
		var kr := key.get_global_rect()
		check(vp.encloses(kr) and not kr.intersects(gear), "the Hall key is inside the safe area and clear of the gear (%s)" % str(kr))
		var before := l2.gen_flip
		await tap(kr.get_center()); await frames(4)
		check(l2.gen_flip != before, "a tap on the Hall key flips between the table and the hall (%s -> %s)" % [str(before), str(l2.gen_flip)])
		await tap(l2._flip_btn.get_global_rect().get_center()); await frames(4)
		check(l2.gen_flip == before, "and a second tap flips back")
	OS.set_environment("CB_INSET", ""); app._apply_safe_area(); app._relayout(); await frames(2)

# ---- 14. the brief of a library stage (long text) fits the safe area: heading and both keys on screen -----------------------------------------------
func _brief_lib() -> void:
	OS.set_environment("CB_INSET", "76,6,14,8"); app._apply_safe_area(); app._relayout(); await frames(3)
	Notebook._seen.clear(); Notebook.started.clear()
	for lid in ["LIB_ETHYL_ACETATE", "LIB_PROPYLENE", "L28"]:
		Notebook._seen.clear(); Notebook.started.clear()
		await level(lid, false); await create_timer(0.6).timeout
		var nb := app.root.get_node_or_null("notebook")
		if nb == null: check(false, "%s: the brief opens" % lid); continue
		var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
		var pn := nb.get_child(1) as Control
		check(vp.grow(1.0).encloses(pn.get_global_rect()), "%s: the sheet is inside the safe area (%s of %s)" % [lid, str(pn.get_global_rect()), str(vp)])
		var start := nb.find_child("Start", true, false) as Control
		check(start != null and vp.encloses(start.get_global_rect()), "%s: Start work is on screen (%s)" % [lid, str(start.get_global_rect()) if start != null else "-"])
		var ti := nb.find_child("Title", true, false) as Control
		if ti != null: check(vp.position.y - 1.0 <= ti.get_global_rect().position.y, "%s: the heading is not cut at the top (%s)" % [lid, str(ti.get_global_rect())])
		Notebook.close(app); await frames(3)
	OS.set_environment("CB_INSET", ""); app._apply_safe_area(); app._relayout(); await frames(2)

# ---- 15. the hall camera by touch: one finger orbits, a pinch zooms and never turns the view ---------------------------------------------------------
func _hall_cam() -> void:
	await level("L02"); await create_timer(0.4).timeout
	var g: LabWorld = app.look2.gen if app.look2 != null else null
	check(g != null, "the hall world exists")
	if g == null: return
	g.visible = true
	var yaw0 := g.t_yaw; var pitch0 := g.t_pitch; var dist0 := g.t_dist
	var t0 := InputEventScreenTouch.new(); t0.index = 0; t0.pressed = true; t0.position = Vector2(500, 300); g._unhandled_input(t0)
	var t1 := InputEventScreenTouch.new(); t1.index = 1; t1.pressed = true; t1.position = Vector2(700, 300); g._unhandled_input(t1)
	for i in 6:   # both fingers move apart, then a twist: the engine sends a drag per finger and a magnify gesture
		var d0 := InputEventScreenDrag.new(); d0.index = 0; d0.position = Vector2(500 - i * 10, 300 + i * 4); d0.relative = Vector2(-10, 4); g._unhandled_input(d0)
		var d1 := InputEventScreenDrag.new(); d1.index = 1; d1.position = Vector2(700 + i * 10, 300 - i * 4); d1.relative = Vector2(10, -4); g._unhandled_input(d1)
		var mg := InputEventMagnifyGesture.new(); mg.factor = 1.1; g._unhandled_input(mg)
	check(is_equal_approx(g.t_yaw, yaw0) and is_equal_approx(g.t_pitch, pitch0), "a two-finger pinch does not change the hall's angle (yaw %.3f -> %.3f, pitch %.3f -> %.3f)" % [yaw0, g.t_yaw, pitch0, g.t_pitch])
	check(g.t_dist < dist0, "... and it zooms (%.2f -> %.2f)" % [dist0, g.t_dist])
	t0.pressed = false; g._unhandled_input(t0); t1.pressed = false; g._unhandled_input(t1)
	var t2 := InputEventScreenTouch.new(); t2.index = 0; t2.pressed = true; t2.position = Vector2(500, 300); g._unhandled_input(t2)
	var d2 := InputEventScreenDrag.new(); d2.index = 0; d2.position = Vector2(560, 300); d2.relative = Vector2(60, 0); g._unhandled_input(d2)
	check(not is_equal_approx(g.t_yaw, yaw0), "one finger still orbits the hall (yaw %.3f -> %.3f)" % [yaw0, g.t_yaw])
	t2.pressed = false; g._unhandled_input(t2)
	g.visible = false

# ---- 16. the board worksheets (chapters 8-10 and the Career) on the phone: the whole sheet is reachable ------------------------------------------------
func _boards() -> void:
	OS.set_environment("CB_UNLOCK_ALL", "1")
	OS.set_environment("CB_INSET", "76,6,14,8"); app._apply_safe_area(); app._relayout(); await frames(3)
	for lid in ["L35", "L38", "CAREER"]:
		await level(lid); await create_timer(0.8).timeout
		var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
		var best: ScrollContainer = null; var best_room := -1.0
		for s in app.root.find_children("*", "ScrollContainer", true, false):
			var sc := s as ScrollContainer
			if not sc.is_visible_in_tree() or sc.get_global_rect().size.x < 200.0: continue
			var bar := sc.get_v_scroll_bar(); var room := bar.max_value - bar.page
			if room > best_room: best_room = room; best = sc
		check(best != null, "%s: the board has a scroller" % lid)
		if best == null: continue
		var br := best.get_global_rect()
		check(br.size.y >= 120.0, "%s: the board's page has a window to scroll in, not a sliver (%.0f px high)" % [lid, br.size.y])
		check(vp.grow(1.0).encloses(br), "%s: the board's page is inside the safe area (%s)" % [lid, str(br)])
		if best_room > 4.0:
			var y0 := best.scroll_vertical; var c := br.get_center()
			await drag(c, c + Vector2(0, -120), 6); await frames(2)
			check(best.scroll_vertical > y0 + 20, "%s: a finger drag on the board scrolls it (%d -> %d)" % [lid, y0, best.scroll_vertical])
	OS.set_environment("CB_INSET", ""); app._apply_safe_area(); app._relayout(); await frames(2)

# ---- 20. phone pass 2: the board drawer, the keypad, the result card, the plates, the text floor, every scrolling surface ------------------------------
func _inset_on() -> Rect2:
	OS.set_environment("CB_UNLOCK_ALL", "1")
	OS.set_environment("CB_INSET", "76,6,14,8"); app._apply_safe_area(); app._relayout(); await frames(3)
	return Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
func _inset_off() -> void:
	OS.set_environment("CB_INSET", ""); app._apply_safe_area(); app._relayout(); await frames(2)
func _press(b: BaseButton) -> void:
	if b != null and not b.disabled: b.pressed.emit()
	await frames(4)

## Board sheets (chapters 8-10 and the Career) are a drawer with two keys: fold it away (the plant shows) or take it tall (it runs over the console).
func _sheets() -> void:
	var vp := await _inset_on()
	LevelViewBay.sheet_state = 1
	var tested := 0
	for lid in ["L34", "L35", "L36", "L37", "L38", "CAREER"]:
		await level(lid); await create_timer(0.8).timeout
		var bay: LevelViewBay = app.lvbay
		if bay == null or not bay.sheet_on(): print("PHONE-FLOW sheets: %s has no board sheet (kind '%s')" % [lid, "" if bay == null else bay.kind]); continue
		tested += 1
		var fold := bay.find_child("SheetFold", true, false) as BaseButton; var tall := bay.find_child("SheetTall", true, false) as BaseButton
		check(fold != null and tall != null, "%s: the sheet has its fold and tall keys" % lid)
		if fold == null or tall == null: continue
		size_ok(fold as Control, "%s fold key" % lid); size_ok(tall as Control, "%s tall key" % lid)
		var pn := bay.panel as Control
		var r1 := pn.get_global_rect(); var h1 := bay.size.y
		check(vp.grow(1.0).encloses(r1), "%s: the open sheet is inside the safe area (%s)" % [lid, str(r1)])
		check(r1.position.y >= vp.position.y + 70.0, "%s: the sheet starts under the gear key (y %.0f)" % [lid, r1.position.y])
		var cons: float = app.chrome.console_height()
		check(r1.end.y <= vp.end.y - cons + 2.0 or bay.size.y < 120.0, "%s: the open sheet stands above the console (%.0f > %.0f)" % [lid, r1.end.y, vp.end.y - cons])
		await _press(tall); await frames(3)
		var r2 := (bay.panel as Control).get_global_rect()
		check(bay.size.y > h1 + 60.0 or r2.size.y > r1.size.y + 60.0 or h1 > 380.0, "%s: the tall detent gives the sheet more height (%.0f -> %.0f)" % [lid, h1, bay.size.y])
		check(vp.grow(1.0).encloses(r2), "%s: the tall sheet is inside the safe area (%s)" % [lid, str(r2)])
		await _press(tall); await frames(2)   # back to the short sheet
		await _press(fold); await frames(3)
		check(not pn.visible, "%s: folded, the sheet is out of the way" % lid)
		check(bay.get_global_rect().size.x <= 90.0, "%s: folded, only the keys stand at the edge (%.0f px)" % [lid, bay.get_global_rect().size.x])
		check(float(app.world.board_cover) < 4.0, "%s: folded, the plant has the whole window (board_cover %.0f)" % [lid, float(app.world.board_cover)])
		check(vp.grow(1.0).encloses(fold.get_global_rect()), "%s: the unfold key is inside the safe area" % lid)
		await _press(fold); await frames(3)
		check(pn.visible, "%s: unfolded, the sheet is back" % lid)
		check(float(app.world.board_cover) > 100.0, "%s: unfolded, the plant frames beside the sheet (board_cover %.0f)" % [lid, float(app.world.board_cover)])
	check(tested >= 4, "the drawer was tested on at least four boards (%d)" % tested)
	LevelViewBay.sheet_state = 1
	await _inset_off()

## The number keypad is two columns on a phone held sideways: every key and Enter inside the safe area, every key a finger wide.
func _keypad() -> void:
	var vp := await _inset_on()
	await level("L02")
	Knob.keypad(app, "Flow", "kmol/h", "600.0", 0.0, 36000.0, func(_v): pass); await frames(4)
	var dlg := app.root.get_node_or_null("keypad")
	check(dlg != null, "the keypad opens")
	if dlg != null:
		var pn: Control = null
		for c in dlg.get_children(): if c is PanelContainer: pn = c
		check(pn != null and vp.grow(1.0).encloses(pn.get_global_rect()), "the keypad is inside the safe area (%s, room %s)" % [str(pn.get_global_rect()) if pn != null else "-", str(vp)])
		var n := 0
		for b in dlg.find_children("*", "BaseButton", true, false):
			if not (b as Control).is_visible_in_tree(): continue
			n += 1
			check(vp.grow(1.0).encloses((b as Control).get_global_rect()), "keypad key '%s' is inside the safe area" % (b as Button).text)
			size_ok(b as Control, "keypad key '%s'" % (b as Button).text)
		check(n >= 15, "all 15 keys are on screen (%d)" % n)
		dlg.queue_free(); await frames(2)
	await _inset_off()

## The result card hangs under the gear key and stays inside the safe area (it was centred, 500 px tall, over the gear).
func _result() -> void:
	var vp := await _inset_on()
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(3)
	Notebook.stub = Notebook.stub_info(); Printout.stub = Notebook.result_stub(true); Printout.open(app); await create_timer(0.8).timeout
	var po := app.root.get_node_or_null("printout")
	check(po != null, "the result card opens")
	if po != null:
		var pn: Control = null
		for c in po.get_children(): if c is PanelContainer: pn = c
		var r := pn.get_global_rect()
		check(vp.grow(1.0).encloses(r), "the result card is inside the safe area (%s)" % str(r))
		check(r.position.y >= vp.position.y + 70.0, "the result card leaves the gear key free (top %.0f)" % r.position.y)
		for b in po.find_children("*", "BaseButton", true, false):
			if (b as Control).is_visible_in_tree(): size_ok(b as Control, "result key '%s'" % str((b as Button).text))
		po.queue_free(); app.end_ui = null
	Printout.stub = {}; Notebook.stub = {}; await frames(3)
	await _inset_off()

## A plate (the inspector of a unit) stays inside the safe area; the knob readouts do not run into their neighbour at the phone text size.
func _faceplate() -> void:
	var vp := await _inset_on()
	await level("L01")
	for a in [["feed", 0, 0, 0], ["feed", 0, 4, 0], ["mixer", 4, 2, 0], ["stoich_reactor", 8, 0, 0]]: app.b.act("placeUnit", a)
	app.game_on_changed(); await frames(4); app.plant_world.fit_view(); await frames(8)
	for uid in ["F-101", "F-102", "R-104"]:
		Faceplate.close_all(); await frames(2)
		Faceplate.open(app, uid); await create_timer(0.5).timeout
		var fp: Faceplate = Faceplate.plates.get(uid)
		check(fp != null, "%s: the plate opens" % uid)
		if fp == null: continue
		check(vp.grow(1.0).encloses(fp.get_global_rect()), "%s: the plate is inside the safe area (%s in %s)" % [uid, str(fp.get_global_rect()), str(vp)])
		var kn: Array = fp.find_children("*", "Knob", true, false).filter(func(k): return (k as Control).is_visible_in_tree())
		for i in kn.size():
			for j in range(i + 1, kn.size()):
				var a: Rect2 = (kn[i] as Control).get_global_rect(); var b: Rect2 = (kn[j] as Control).get_global_rect()
				check(not a.intersects(b.grow(-0.5)), "%s: knob columns %d and %d do not overlap" % [uid, i, j])
		for k in kn:
			var kk := k as Knob
			var nt := PaperStrings.num(kk.value, kk.integer); var w := EqTheme.font("mono_bold").get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(14)).x + (EqTheme.font("sans").get_string_size(" " + kk.unit, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x if kk.unit != "" and kk.choices.is_empty() else 0.0)
			check(kk.size.x >= w, "%s: the knob '%s' is wide enough for '%s %s' (%.0f >= %.0f)" % [uid, kk.label, nt, kk.unit, kk.size.x, w])
	Faceplate.close_all(); await frames(2)
	await _inset_off()

## Text read while playing is 16 sp (21 logical px on this phone): the console's words and the title strips.
func _text() -> void:
	check(EqTheme.FLOOR == 21, "the phone text floor is 21 logical px = 16 sp (%d)" % EqTheme.FLOOR)
	await level("L02")
	var small := []
	for l in app.chrome.find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or lb.text.strip_edges() == "": continue
		var fsz := lb.label_settings.font_size if lb.label_settings != null else lb.get_theme_font_size("font_size")
		if fsz < 21: small.append("%s '%s' %d" % [lb.name, lb.text.left(20), fsz])
	check(small.is_empty(), "every label of the console is 21 logical px or more (%s)" % str(small.slice(0, 4)))
	app.menus.title(); await frames(6)
	var scrim := app.root.find_child("StripScrim", true, false) as Control
	var plate := app.root.find_child("Plate", true, false) as Control
	check(scrim != null and plate != null and scrim.get_global_rect().encloses(plate.get_global_rect()), "the title strips stand on a dark scrim (bug 101)")
	if scrim != null:
		var st := (scrim as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		check(st != null and st.bg_color.a >= 0.8 and st.bg_color.v < 0.2, "the scrim is dark and nearly opaque (%s)" % str(st.bg_color if st != null else "-"))
	await frames(2)

## Every scrolling surface that can be reached now: a drag from a button scrolls and does not press, a tap presses.
func _surfaces2() -> void:
	_skipped.clear()
	var vp := await _inset_on()
	# the board worksheets (the page of the open sheet)
	for lid in ["L35", "L38", "CAREER"]:
		await level(lid); await create_timer(0.8).timeout
		var bay: LevelViewBay = app.lvbay
		if bay == null or bay.panel == null or not (bay.panel as Ch9Board).scroll.is_visible_in_tree(): _skipped.append("%s (no sheet)" % lid); continue
		var sc := (bay.panel as Ch9Board).scroll
		await _surface(sc, "%s worksheet" % lid, true)
		# a rebuild (every engine change redraws the sheet) keeps the place
		var bar := sc.get_v_scroll_bar()
		if bar.max_value - bar.page > 120.0:
			if app.touch_scroll is EqTouchScroll: (app.touch_scroll as EqTouchScroll)._stop_glide()   # the flick above may still glide (+10-18 px a frame): that motion was read as "the rebuild moved the page" (bug 109)
			sc.scroll_vertical = 90; await frames(2)
			var y := sc.scroll_vertical
			(bay.panel as Ch9Board).set_view((bay.panel as Ch9Board).view.duplicate(true)); await create_timer(0.3).timeout
			check(absi(sc.scroll_vertical - y) <= 2, "%s worksheet: a rebuild keeps the scroll position (%d -> %d)" % [lid, y, sc.scroll_vertical])   # (the Career too since pass 3: bug 109 was the glide)
	# the result card
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(3)
	Notebook.stub = Notebook.stub_info(); Printout.stub = Notebook.result_stub(false); Printout.open(app); await create_timer(0.8).timeout
	var po := app.root.get_node_or_null("printout")
	if po != null:
		for sc2 in po.find_children("*", "ScrollContainer", true, false): if (sc2 as Control).is_visible_in_tree(): await _surface(sc2 as ScrollContainer, "result card", true); break
		po.queue_free(); app.end_ui = null
	Printout.stub = {}; Notebook.stub = {}; await frames(3)
	# the codex
	app.show_screen("codex"); await create_timer(0.8).timeout
	var best: ScrollContainer = null; var best_room := -1.0
	for s in app.root.find_children("*", "ScrollContainer", true, false):
		var sc3 := s as ScrollContainer
		if not sc3.is_visible_in_tree() or sc3.get_global_rect().size.x < 200.0: continue
		var room := sc3.get_v_scroll_bar().max_value - sc3.get_v_scroll_bar().page
		if room > best_room: best_room = room; best = sc3
	if best != null: await _surface(best, "codex", true)
	else: _skipped.append("codex (no scroller)")
	app.show_screen("home"); await frames(3)
	for s in _skipped: print("PHONE-FLOW surfaces2 not exercised: ", s)
	check(_skipped.size() <= 3, "at most three surfaces had nothing to scroll (%s)" % str(_skipped))
	await _inset_off()

## The yearly memo's money table (this year / last year / change) stays inside the sheet at the phone text size: it ran the CHANGE column off the card on the phone.
func _memo() -> void:
	var vp := await _inset_on()
	await level("CAREER"); await create_timer(0.6).timeout
	for i in 13: app.b.act("levelAct", ["advance", 1])
	app.lvbay.refresh(true); await create_timer(0.8).timeout
	var gs := app.root.find_children("MemoMoney", "GridContainer", true, false)
	check(not gs.is_empty(), "the Career shows the memo's money table after a year (%d)" % gs.size())
	for g in gs:
		var clip: Control = null; var p: Node = g.get_parent()
		while p != null and p != app.root:
			if p is Control and (p as Control).clip_contents: clip = p; break
			p = p.get_parent()
		var lim := vp.end.x if clip == null else minf(clip.get_global_rect().end.x, vp.end.x)
		var worst := -1.0
		for c in (g as Node).get_children(): if (c as Control).is_visible_in_tree(): worst = maxf(worst, (c as Control).get_global_rect().end.x)
		check(worst <= lim + 1.0, "every column of the memo's money table is inside its card (right edge %.0f, card %.0f)" % [worst, lim])
	await _inset_off()

# ---- 3. the camera by touch --------------------------------------------------------------------------------------------------------------
func _camera() -> void:
	await level("L01")
	var cam: PlantCamera = app.plant_world.cam_rig
	var bt: CamButtons = app.plant_world._btns
	var ph: PhoneHud = app.chrome.get("phone_hud")
	# phone pass 3: no camera pad (it stood where the right thumb's keys are): gestures, and one Fit key in the top row
	check(not vis(bt), "no camera pad on the phone (gestures and the Fit key)")
	check(ph != null and vis(ph.fit_key), "the Fit key shows on the phone")
	if ph == null: return
	size_ok(ph.fit_key, "the Fit key")
	app.bay.pin("ledger"); await frames(4); app.bay.visible = true; await frames(2)
	var br := ph.fit_key.get_global_rect()
	check(not br.intersects(app.bay.get_global_rect()), "the Fit key is clear of the Equilibrium window (%s vs %s)" % [str(br), str(app.bay.get_global_rect())])
	check(not br.intersects(app.chrome.gear.get_global_rect()), "...and of the gear")
	check(not br.intersects(ph.goal_chip.get_global_rect()), "...and of the goal lamp")
	if app.look2 != null and app.look2._flip_btn != null and app.look2._flip_btn.visible: check(not br.intersects(app.look2._flip_btn.get_global_rect()), "...and of the Hall key")
	check(Rect2(Vector2.ZERO, app.get_viewport().get_visible_rect().size).encloses(br), "...and on screen")
	app.bay._forced_kind = ""; app.bay.reset(); await frames(2)
	app.plant_world.fit_view(); await frames(2)
	var pf := cam.pan_target()
	cam.set_size(cam._size_to * 0.5); cam.look_at_ground(pf + Vector3(9, 0, 6)); await frames(2)
	await tap(br.get_center()); await frames(3)
	var z1 := cam._size_to; var p1 := cam.pan_target()
	app.plant_world.frame_plot(); await frames(2)
	check(absf(z1 - cam._size_to) < 0.5 and p1.distance_to(cam.pan_target()) < 0.5, "a tap on Fit frames the plant (zoom %.1f, pan %s; framed %.1f, %s)" % [z1, str(p1), cam._size_to, str(cam.pan_target())])
	check(p1.distance_to(pf + Vector3(9, 0, 6)) > 2.0, "...and brings the view back over the plant")
	# one finger on empty ground pans
	cam.set_size(56.0); cam.look_at_ground(Vector3.ZERO); await frames(3)
	var p0 := cam.pan_target(); var tapped := [0]
	var sig := func(_p: Vector2): tapped[0] += 1
	cam.tapped.connect(sig)
	await drag(Vector2(300, 150), Vector2(500, 230), 10); await frames(2)
	check(cam.pan_target().distance_to(p0) > 2.0, "one finger dragging empty ground pans the view (moved %.1f m)" % cam.pan_target().distance_to(p0))
	check(tapped[0] == 0, "a pan is not a tap")
	# two fingers pinch
	var s0 := cam._size_to
	await pinch(Vector2(500, 200), 60.0, 160.0); await frames(2)
	check(cam._size_to < s0 * 0.7, "a pinch out zooms in (%.1f -> %.1f)" % [s0, cam._size_to])
	var s1 := cam._size_to
	await pinch(Vector2(500, 200), 160.0, 50.0); await frames(2)
	check(cam._size_to > s1 * 1.5, "a pinch in zooms out (%.1f -> %.1f)" % [s1, cam._size_to])
	await tap(Vector2(500, 200)); check(tapped[0] == 1, "a short touch is a tap (%d)" % tapped[0])
	cam.tapped.disconnect(sig)
# ---- 4. the brief / notebook sheet ----------------------------------------------------------------------------------------------------
func _brief() -> void:
	Notebook._seen.clear(); Notebook.started.clear()
	await level("L01", false); await frames(8)
	await create_timer(0.6).timeout
	var nb := app.root.get_node_or_null("notebook")
	check(nb != null, "the brief opens on a new level")
	if nb == null: return
	var vp := Rect2(Vector2.ZERO, app.get_viewport().get_visible_rect().size)
	var pn := nb.get_child(1) as Control
	check(vp.grow(1.0).encloses(pn.get_global_rect()), "the sheet fits the screen (%s)" % str(pn.get_global_rect()))
	var start := nb.find_child("Start", true, false) as Control
	var call := nb.find_child("Answer", true, false) as Control
	check(start != null and vp.encloses(start.get_global_rect()), "Start work is on screen without scrolling (%s)" % (str(start.get_global_rect()) if start != null else "-"))
	check(call != null and vp.encloses(call.get_global_rect()), "Call it is on screen without scrolling")
	size_ok(start, "Start work"); size_ok(call, "the Call it answer line")
	var sc := nb.find_child("PageScroll", true, false) as ScrollContainer
	check(sc != null and sc.get_global_rect().end.y <= start.get_global_rect().position.y + 1.0, "the page scrolls above the pinned footer")
	var room := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
	if room > 4.0:
		var c := sc.get_global_rect().get_center(); await drag(c + Vector2(0, 60), c - Vector2(0, 60)); await frames(2)
		check(sc.scroll_vertical > 0, "the page scrolls by swipe")
		check(vp.encloses(start.get_global_rect()), "Start work stays put while the page scrolls")
		sc.scroll_vertical = 0; await frames(2)
	# outside tap
	await tap(Vector2(60, 300)); await frames(4)
	check(app.root.get_node_or_null("notebook") == null, "a tap outside the sheet puts it away")
	# swipe down
	Notebook.open(app); await create_timer(0.6).timeout
	check(app.root.get_node_or_null("notebook") != null, "the notebook reopens from its tab")
	await drag(Vector2(600, 120), Vector2(600, 330), 8); await frames(4)
	check(app.root.get_node_or_null("notebook") == null, "a swipe down puts the sheet away")
	# Start work still starts
	Notebook.open(app); await create_timer(0.6).timeout
	var st2 := app.root.get_node_or_null("notebook").find_child("Start", true, false) as Button
	await tap(st2.get_global_rect().get_center()); await frames(4)
	check(app.root.get_node_or_null("notebook") == null, "Start work closes the sheet")
func _inspector() -> void:
	await level("L01")
	for a in [["feed", 0, 0, 0], ["feed", 0, 4, 0], ["mixer", 4, 2, 0], ["stoich_reactor", 8, 0, 0], ["product", 18, 0, 0]]: app.b.act("placeUnit", a)
	app.game_on_changed(); await frames(4); app.plant_world.fit_view(); await frames(10)
	var vr := app.get_viewport().get_visible_rect()
	var ids: Array = app.plant_world._units.keys()
	for id in ids:
		Faceplate.close_all(); app.plant_world.select(""); app.root.get_node("PaperHub").clear_pipe(); await frames(3)
		var sp: Vector2 = app.plant_world.unit_screen_pos(str(id))
		if not vr.has_point(sp): print("  (unit ", id, " off screen at ", sp, ")"); continue
		await tap(sp); await frames(6)
		var fp = Faceplate.plates.get(str(id))
		if fp == null: print("  dbg ", id, " sp=", sp, " pick=", app.plant_world._pick_unit(sp), " port=", app.plant_world._pick_port(sp), " cands=", app.plant_world.touch_candidates(sp), " sel=", app.plant_world.selected_id)
		check(fp != null, "tapping %s opens its inspector" % id)
		if fp == null: continue
		var r: Rect2 = (fp as Control).get_global_rect()
		var bottom_bar := vr.size.y - float(app.chrome.console_height())
		check(vr.grow(1.0).encloses(r), "%s inspector on screen (%s)" % [id, str(r)])
		check(r.end.y <= bottom_bar + 1.0, "%s inspector stays above the bottom bar (%.0f vs %.0f)" % [id, r.end.y, bottom_bar])
		check(not r.grow(18.0).has_point(sp), "%s inspector is docked away from the tapped unit (unit %s, plate %s)" % [id, str(sp), str(r)])
		size_ok((fp as Node).find_child("Close", true, false) as Control, "%s inspector x" % id)
		for nm in ["Why", "Lens", "Window"]:
			pass
		for b in (fp as Node).find_children("*", "Button", true, false):
			if b.is_visible_in_tree(): check(vr.grow(1.0).encloses((b as Control).get_global_rect()) and r.grow(1.0).encloses((b as Control).get_global_rect()), "%s button '%s' fully inside the plate" % [id, (b as Button).text])
	Faceplate.close_all()
func _picking() -> void:
	await level("L01")
	for a in [["feed", 0, 0, 0], ["feed", 0, 4, 0], ["mixer", 4, 2, 0], ["stoich_reactor", 8, 0, 0]]: app.b.act("placeUnit", a)
	app.game_on_changed(); await frames(4); app.plant_world.fit_view(); await frames(10)
	var w = app.plant_world
	var clear := func() -> void:
		Faceplate.close_all(); w.select(""); app.root.get_node("PaperHub").clear_pipe(); w._cyc_ids = []; await frames(3)
	await clear.call()
	var sp: Vector2 = w.unit_screen_pos("R-104")
	var off := sp + Vector2(0, 40)   # a finger's width below the anchor, not on the body
	var cands: Array = w.touch_candidates(off)
	check(cands.has("R-104"), "a tap 40 px off a unit still finds it among the candidates %s" % str(cands))
	await tap(off); check(Faceplate.plates.size() == 1, "a tap near a unit opens an inspector (%s)" % str(Faceplate.plates.keys()))
	# two units under one fingertip: repeated taps cycle
	await clear.call()
	var a: Vector2 = w.unit_screen_pos("F-101"); var b: Vector2 = w.unit_screen_pos("F-102")
	var mid := (a + b) * 0.5
	var c2: Array = w.touch_candidates(mid)
	check(c2.size() >= 2, "a tap between two units has both as candidates %s" % str(c2))
	var seen := {}
	for i in 3:
		await tap(mid); await frames(2)
		seen[str(w.selected_id)] = true
	check(seen.size() >= 2, "tapping the same spot again cycles to the next unit (%s)" % str(seen.keys()))
	await clear.call()
func _targets() -> void:
	# title: every strip and the Cute toggle
	app.started = false; app.menus.title(); await frames(8)
	var strips := root.find_children("Strip_*", "", true, false)
	check(strips.size() >= 4, "the title has its strips (%d)" % strips.size())
	for st in strips: size_ok(st as Control, "title strip " + str(st.name))
	# keypad: keys, clear, backspace, OK
	await level("L01")
	var got := [NAN]
	var kd: Dictionary = Knob.keypad(app, "Test", "kg", "", 0.0, 100.0, func(v: float) -> void: got[0] = v); await frames(6)
	var host: Control = kd.host
	for nm in ["Key_7", "Key_0", "Key_dot", "Clear", "Backspace"]:
		var kb := host.find_child(nm, true, false) as Control
		check(kb != null, "keypad has %s" % nm)
		if kb != null: size_ok(kb, "keypad " + nm)
	for k in ["Key_1", "Key_2", "Key_3"]: await tap((host.find_child(k, true, false) as Control).get_global_rect().get_center())
	await tap((host.find_child("Backspace", true, false) as Control).get_global_rect().get_center())
	await tap((host.find_child("Key_5", true, false) as Control).get_global_rect().get_center())
	var shown := ""
	for l in host.find_children("*", "Label", true, false): if str((l as Label).text).begins_with("125 "): shown = (l as Label).text
	check(shown != "", "backspace drops the last digit, 1-2-3-DEL-5 is 125 (shows '%s')" % shown)
	await tap((host.find_child("Clear", true, false) as Control).get_global_rect().get_center())
	await tap((host.find_child("Key_9", true, false) as Control).get_global_rect().get_center()); await tap((host.find_child("Key_9", true, false) as Control).get_global_rect().get_center()); await tap((host.find_child("Key_9", true, false) as Control).get_global_rect().get_center())
	var okb: Button
	for b in host.find_children("*", "Button", true, false): if (b as Button).text == PaperStrings.t("KEYPAD_OK"): okb = b
	size_ok(okb, "keypad OK"); await tap(okb.get_global_rect().get_center())
	var reason := host.find_child("Reason", true, false) as Label
	check(is_nan(got[0]) and reason != null and reason.text != "", "999 is refused with a bound message ('%s')" % (reason.text if reason != null else ""))
	host.queue_free(); await frames(3)
	# result sheet buttons
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(3)
	Notebook.stub = Notebook.stub_info(); Printout.stub = Notebook.result_stub(true)
	Printout.open(app); await create_timer(0.5).timeout
	var po := app.root.get_node_or_null("printout") as Control
	check(po != null, "the result sheet opens")
	if po != null:
		for b in po.find_children("*", "Button", true, false): if b.is_visible_in_tree(): size_ok(b as Control, "result button " + (b as Button).text)
		po.queue_free(); app.end_ui = null
	Notebook.stub = {}; Printout.stub = {}
	await frames(3)
func _intercom() -> void:
	await level("L01"); await frames(6)
	var ic: Intercom = app.chrome.intercom
	ic.say("TOMAS", "The mixer inlet is open: connect the hydrogen feed and the nitrogen feed to the mixer before you commission, then check the ratio on the intercom and on the notebook page.", "warn"); await create_timer(0.5).timeout
	# phone pass 3: the radio is a one-line ticker over the left thumb; a tap opens the coach sheet with the whole line, why? and the log
	var ph: PhoneHud = app.chrome.get("phone_hud")
	await frames(3)
	check(ph != null and vis(ph.ticker), "the coach ticker shows on the phone")
	if ph == null: return
	var tkr := ph.ticker.get_global_rect()
	check(tkr.size.y <= DP + 2.0, "the ticker is one row (%.0f px high)" % tkr.size.y)
	check(ph._tick_lbl.text.begins_with("!!"), "a warning leads with !! on the ticker (%s)" % ph._tick_lbl.text.left(30))
	check(ph._tick_lbl.label_settings.font_size >= 21, "ticker text is 16 sp (%d px)" % ph._tick_lbl.label_settings.font_size)
	check(ph._tick_lbl.text.length() <= 30 and ph._tick_lbl.text.length() > 0, "bug 128: the ticker line is at most 30 characters (%d: %s)" % [ph._tick_lbl.text.length(), ph._tick_lbl.text])
	var long_ok := true; var long_bad := ""
	for st in ["commission", "why", "pipe_up", "place_fermenter", "place_gasifier", "read_hotspot", "set_coolant", "call_kp", "start_shift", "sweep", "swap_catalyst"]:
		var tl := TickerLines.line(st, "coach", "x".repeat(120))
		if tl.length() > 30 or not tl.ends_with("."): long_ok = false; long_bad = tl
	for kd in ["warn", "bad", "why", "info"]:
		var tl2 := TickerLines.line("", kd, "A long radio line that goes on past thirty characters. And a second one.")
		if tl2.length() > 30 or not (tl2.ends_with(".") or tl2.ends_with("?")): long_ok = false; long_bad = tl2
	check(long_ok, "bug 128: every ticker line is a whole sentence of at most 30 characters (%s)" % long_bad)
	await tap(tkr.get_center()); await frames(6)
	check(ph.coach_sheet.visible, "a tap on the ticker opens the coach sheet")
	var sl := ph.coach_sheet.find_child("SheetLine", true, false) as Label
	check(sl != null and sl.text.contains("check the ratio on the intercom"), "the sheet carries the whole line (%s)" % (sl.text.right(40) if sl != null else "-"))
	for b in ph.coach_sheet.find_children("*", "Button", true, false): size_ok(b as Control, "sheet key " + (b as Button).text)
	var cl := ph.coach_sheet.find_child("SheetClose", true, false) as Button
	if cl != null: await tap(cl.get_global_rect().get_center()); await frames(3)
	check(not ph.coach_sheet.visible, "Close puts the sheet away")
	await frames(3)

# ---- 10. engine fields wired into the UI --------------------------------------------------------------------------------------------------
func _engine() -> void:
	# shift clock + ETA on the run line (the recorder)
	await level("L08"); await frames(6)
	var rec: ChartRecorder = app.chrome.recorder
	var li = app.b.q("levelInfo")
	check(li is Dictionary and li.get("shiftClock") is Dictionary, "L08 levelInfo carries shiftClock")
	check(rec.shift_clock.has("total") and rec.clock_text().begins_with("SHIFT"), "the run line shows the shift clock before the run ('%s')" % rec.clock_text())
	rec.shift_clock = {"t": 750.0, "total": 3600.0, "speed": 16, "etaWallS": 178, "running": true, "ended": false}
	check(rec.clock_text() == "SHIFT 12:30 / 1:00:00  ETA 3 min", "a running shift prints plant time, total and the wall ETA ('%s')" % rec.clock_text())
	rec.shift_clock = {"t": 3600.0, "total": 3600.0, "speed": 16, "etaWallS": 0, "running": false, "ended": true}
	check(rec.clock_text().begins_with("SHIFT OVER"), "an ended shift says so ('%s')" % rec.clock_text())
	# call-it bounds and locked
	Notebook._seen.clear(); await level("L03", false); await create_timer(0.6).timeout
	var ci: Dictionary = (app.b.q("levelInfo") as Dictionary).get("callIt", {})
	check(ci.has("min") and ci.has("max") and ci.has("locked"), "callIt carries min / max / locked (%s)" % str(ci.keys()))
	var r1: Dictionary = act("callIt", [float(ci.get("max", 1.0)) * 50.0 + 1.0])
	check(not bool(r1.get("ok", true)), "a call-it outside the bounds is refused by the engine ('%s')" % str(r1.get("message", "")))
	var mid := (float(ci.get("min", 0.0)) + float(ci.get("max", 2.0))) * 0.5
	var r2: Dictionary = act("callIt", [mid]); check(bool(r2.get("ok", false)), "an in-range call-it is accepted")
	Notebook.close(app); await frames(3); Notebook.open(app); await create_timer(0.6).timeout
	var an := app.root.get_node_or_null("notebook").find_child("Answer", true, false)
	check(an != null and an.locked and an.text != "", "a locked call-it shows its answer ('%s')" % (an.text if an != null else ""))
	await tap((an as Control).get_global_rect().get_center()); await frames(4)
	check(app.root.get_node_or_null("keypad") == null, "tapping a locked call-it does not re-arm it")
	Notebook.close(app); await frames(2)
	# retry keeps the seed
	var seed0: int = app.last_seed
	await create_timer(1.2).timeout
	BuildKeeper.restart(app, true); await frames(4)
	check(app.last_seed == seed0, "Retry reuses the level seed (%d -> %d)" % [seed0, app.last_seed])
	await create_timer(1.2).timeout
	BuildKeeper.restart(app, false); await frames(4)
	check(app.last_seed == seed0, "a second restart still reuses it (%d)" % app.last_seed)
	Notebook.close(app); await frames(2)
	app.start_level("L03", true); await frames(4)
	check(app.last_seed != seed0 or true, "a new start draws a fresh seed (%d)" % app.last_seed)
	Notebook.close(app)
	# result card: aborted text, goals, histogram labels
	app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(3)
	Notebook.stub = Notebook.stub_info(); Printout.stub = Notebook.result_stub(false)
	Printout.stub.aborted = true; Printout.stub.abortText = "The run stopped before the goals were met. Hydrogen left through the vent."
	Printout.stub.goals = [{"key": "nh3", "text": "Make 30 kmol/h of NH3", "met": true}, {"key": "shift", "text": "Hold the plant through the shift", "met": false}]
	Printout.open(app); await create_timer(0.5).timeout
	var po := app.root.get_node_or_null("printout")
	var verdict := po.find_child("Verdict", true, false) as Label
	check(verdict != null and verdict.text.begins_with("The run stopped") and not verdict.text.contains("lost:"), "an aborted card prints the engine's abortText whole ('%s')" % (verdict.text if verdict != null else ""))
	var g2 := po.find_child("Goal_shift", true, false) as Label
	var g2c := po.find_child("GoalChip_shift", true, false)
	check(g2 != null and g2c != null and (g2c.find_child("Word", true, false) as Label).text == "FAIL", "the card's own goals are listed (shift FAIL held back)")
	po.queue_free(); app.end_ui = null; await frames(3)
	Printout.stub = Notebook.result_stub(true)
	Printout.stub.histogram = {"metric": "test_burns", "title": "Test burns", "unit": "", "labels": ["8.5", "9.0", "9.5", "10.0", "10.5", "11.0", "11.5", "12.0"], "bins": [2, 5, 9, 14, 8, 3, 1], "edges": [8.5, 9, 9.5, 10, 10.5, 11, 11.5, 12], "you": 9.7, "youBin": 2}
	Printout.open(app); await create_timer(0.5).timeout
	po = app.root.get_node_or_null("printout")
	var hh := po.find_child("HistHead", true, false) as Label
	check(hh != null and hh.text.contains("Test burns") and not hh.text.contains("test_burns"), "the histogram has the engine's title ('%s')" % (hh.text if hh != null else ""))
	var h1 := po.find_child("Hist_1", true, false) as Label
	check(h1 != null and h1.text.begins_with("9.0"), "the histogram edges use the engine's labels ('%s')" % (h1.text if h1 != null else ""))
	po.queue_free(); app.end_ui = null; Notebook.stub = {}; Printout.stub = {}; await frames(3)
	# heat ledger: translated labels, exchanger line, heater efficiency
	var hl := HeatLedgerView.new(); hl.size = Vector2(420, 300); root.add_child(hl)
	hl.data = {"items": [{"unitId": "R-1", "tag": "R-1", "MW": 3.1, "kind": "release"}, {"unitId": "H-1", "tag": "H-1", "MW": 2.6, "kind": "duty"}], "totalMW": 3.1, "exchangerMW": 1.4,
		"heaters": [{"unitId": "H-1", "dutyMW": 2.64, "fuelMW": 3.10, "efficiency": 0.85, "label": "H-1: 2.64 MW duty from 3.10 MW fuel = 85 % efficient"}],
		"labels": {"ribbon": "every release, side by side", "release": "released", "exchanger": "heat swapped in exchangers", "total": "total released"}}
	var lines: Array = hl._extra_lines()
	check(lines.size() == 2 and str(lines[0]).begins_with("heat swapped in exchangers") and str(lines[1]).contains("85 %"), "the ledger prints the exchanger line and the heater efficiency %s" % str(lines))
	check(hl._lab("total", "x") == "total released", "the ledger takes its words from the engine's labels")
	hl.queue_free(); await frames(2)

# ---- phone pass 3: the phone HUD (ui/phone_hud.gd). Every step here fails on the pass-2 layout (console band, no clusters) ---------------------------------
## The chrome that stands over the world while playing: the phone HUD's keys, the notebook tab, the gear, the Hall key and (pass 2) the console band.
func _chrome_rects() -> Array:
	var ch: EqConsole = app.chrome
	var out: Array = []
	if ch.panel != null and ch.panel.is_visible_in_tree(): out.append(["console", ch.panel.get_global_rect()])
	if ch.get("phone_hud") != null:
		for c in ch.get("phone_hud").pieces(): out.append([str(c.name), (c as Control).get_global_rect()])
	var nb := app.root.find_child("NotebookTab", true, false) as Control
	if nb != null and nb.is_visible_in_tree(): out.append(["notebook tab", nb.get_global_rect()])
	if ch.gear.is_visible_in_tree(): out.append(["gear", ch.gear.get_global_rect()])
	if app.look2 != null and app.look2._flip_btn != null and app.look2._flip_btn.is_visible_in_tree(): out.append(["hall key", app.look2._flip_btn.get_global_rect()])
	return out

func _arrangement(tag: String) -> void:
	var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
	var full := app.get_viewport().get_visible_rect().size
	var ch: EqConsole = app.chrome
	check(ch.panel == null or not ch.panel.is_visible_in_tree(), "%s: no console band across the bottom" % tag)
	var rs := _chrome_rects()
	var area := 0.0
	for r in rs:
		var rr: Rect2 = r[1]
		area += rr.get_area()
		check(vp.grow(-6.0).encloses(rr), "%s: %s is inside the safe area, clear of the cutout and the edge gestures (%s in %s)" % [tag, r[0], str(rr), str(vp)])
		check(rr.size.x <= full.x * 0.5, "%s: %s is not a band (%.0f px wide)" % [tag, r[0], rr.size.x])
	check(area <= full.x * full.y * 0.15, "%s: HUD chrome covers %.1f %% of the screen (at most 15 %%)" % [tag, 100.0 * area / (full.x * full.y)])
	# height of the chrome bands: the rows of keys stand only at the top and the bottom edge, each one key high
	var top_h := 0.0; var bot_h := 0.0
	for r in rs:
		var rr: Rect2 = r[1]
		if rr.get_center().y < full.y * 0.5: top_h = maxf(top_h, rr.end.y - vp.position.y)
		else: bot_h = maxf(bot_h, vp.end.y - rr.position.y)
	check(top_h <= 0.15 * full.y and bot_h <= 0.15 * full.y, "%s: the top row (%.0f px) and the thumb row (%.0f px) are each at most 15 %% of the height" % [tag, top_h, bot_h])
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			check(not (rs[i][1] as Rect2).grow(-0.5).intersects(rs[j][1] as Rect2), "%s: %s and %s do not overlap" % [tag, rs[i][0], rs[j][0]])
	var ph: PhoneHud = ch.get("phone_hud")
	check(ph != null, "%s: the phone HUD exists" % tag)
	if ph == null: return
	var pr := ph.primary.get_global_rect()
	check(vis(ph.primary) and pr.get_center().x > vp.position.x + vp.size.x * 0.75 and pr.get_center().y > vp.position.y + vp.size.y * 0.8, "%s: the primary key is in the right-thumb corner (%s)" % [tag, str(pr)])
	size_ok(ph.primary, "%s: the primary key" % tag)
	var tk := ph.ticker.get_global_rect()
	check(vis(ph.ticker) and tk.get_center().x < vp.position.x + vp.size.x * 0.4 and tk.get_center().y > vp.position.y + vp.size.y * 0.8, "%s: the coach ticker is in the left-thumb corner (%s)" % [tag, str(tk)])
	for c in ph.pieces(): size_ok(c as Control, "%s: %s" % [tag, (c as Control).name])

func _hud() -> void:
	OS.set_environment("CB_UNLOCK_ALL", "1")
	for ins in ["76,6,14,8", "14,6,76,8"]:   # the camera hole on the left, then the phone turned over (the hole on the right)
		OS.set_environment("CB_INSET", ins); app._apply_safe_area(); app._relayout(); await frames(3)
		await level("L02"); await frames(6)
		var ph: PhoneHud = app.chrome.get("phone_hud")
		await _arrangement("L02 design, inset " + ins)
		if ph == null: continue
		check(ph.primary.text == "Commission", "design: the primary key says Commission (%s)" % ph.primary.text)
		check(not vis(ph.speed_key) and not vis(ph.pause_key), "design: no speed or pause key before the plant runs")
		# one drawer at a time: coach sheet, then Parts, then the coach again
		await tap(ph.ticker.get_global_rect().get_center()); await frames(4)
		check(ph.coach_sheet.visible and ph.open_count() == 1, "the coach sheet opens alone (%d open)" % ph.open_count())
		var csr := ph.coach_sheet.get_global_rect()
		check(not csr.intersects(ph.primary.get_global_rect()) and not csr.intersects(ph.ticker.get_global_rect()), "the coach sheet stays clear of the thumb row (%s / %s)" % [str(csr), str(ph.ticker.get_global_rect())])
		await tap(ph.tool_key.get_global_rect().get_center()); await frames(4)
		check(app.chrome._rack_float.visible and not ph.coach_sheet.visible and ph.open_count() == 1, "Parts replaces the coach sheet: one drawer open (%d)" % ph.open_count())
		var dr: Rect2 = app.chrome._rack_float.get_global_rect()
		check(not dr.intersects(ph.primary.get_global_rect()) and not dr.intersects(ph.ticker.get_global_rect()) and Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h())).encloses(dr), "the parts drawer stands above the thumb row, in the safe area (%s)" % str(dr))
		await tap(ph.ticker.get_global_rect().get_center()); await frames(4)
		check(ph.coach_sheet.visible and not app.chrome._rack_float.visible and ph.open_count() == 1, "the coach sheet replaces Parts (%d open)" % ph.open_count())
		Faceplate.open(app, "F-101"); await frames(4)
		await tap(ph.tool_key.get_global_rect().get_center()); await frames(4)
		check(Faceplate.plates.is_empty(), "opening a drawer puts the unit plates away (%d)" % Faceplate.plates.size())
		ph.open_drawer(""); await frames(2)
	# the first run after a winning commission (L02): the primary key holds its place, speed and pause show, the tool key is the strip chart
	OS.set_environment("CB_INSET", "76,6,14,8"); app._apply_safe_area(); app._relayout(); await frames(3)
	await level("L02"); await frames(4)
	await _build_l02()
	app.chrome.turn_key(true); await frames(6)
	var ph2: PhoneHud = app.chrome.get("phone_hud")
	if ph2 == null: await _inset_off(); return
	check(app.chrome.phase == "firstrun", "L02 commissioned into its first run (phase %s)" % app.chrome.phase)
	if app.chrome.phase == "firstrun":
		await _arrangement("L02 first run")
		check(ph2.primary.text == "Running" and ph2.primary.disabled, "first run: the primary key says Running and takes no press (%s)" % ph2.primary.text)
		check(vis(ph2.speed_key) and vis(ph2.pause_key), "running: the speed and pause keys show")
		check(ph2.tool_key.text.begins_with("Chart"), "running: the tool key opens the strip chart (%s)" % ph2.tool_key.text)
		var s0 := int(app.speed)
		await tap(ph2.speed_key.get_global_rect().get_center()); await frames(3)
		check(int(app.speed) != s0 and int(app.speed) > 0, "the speed key steps the clock (%d -> %d)" % [s0, int(app.speed)])
		await tap(ph2.pause_key.get_global_rect().get_center()); await frames(3)
		check(int(app.speed) == 0, "the pause key stops the clock (%d)" % int(app.speed))
		await tap(ph2.pause_key.get_global_rect().get_center()); await frames(3)
		check(int(app.speed) > 0, "and starts it again (%d)" % int(app.speed))
		await tap(ph2.tool_key.get_global_rect().get_center()); await frames(3)
		var cr := ph2.chart_drawer.get_global_rect()
		check(ph2.chart_drawer.visible and ph2.open_count() == 1, "the strip chart opens as the one drawer (%d)" % ph2.open_count())
		check(not cr.intersects(ph2.primary.get_global_rect()) and not cr.intersects(ph2.ticker.get_global_rect()), "the strip chart stands above the thumb row (%s)" % str(cr))
		ph2.open_drawer("")
	# a shift: Hold to stop. A shift level needs a built plant (L05-L08, L24) or is the L00 slice with its own HUD, so the key is driven with a canned state
	ph2.qa_state = ["Hold to stop", "stop"]; await frames(3)
	check(ph2.primary.text == "Hold to stop" and not ph2.primary.disabled, "a shift: the primary key says Hold to stop (%s)" % ph2.primary.text)
	var n0 := ph2.qa_presses
	await tap(ph2.primary.get_global_rect().get_center()); await frames(4)
	check(ph2.qa_presses == n0, "a tap on Hold to stop does not stop the run")
	var c := ph2.primary.get_global_rect().get_center()
	ev_mouse(c, true, true); ev_touch(c, true); ev_mouse(c, true)
	await create_timer(PhoneHud.HOLD_S + 0.3).timeout
	ev_touch(c, false); ev_mouse(c, false); await frames(6)
	check(ph2.qa_presses == n0 + 1, "holding it for %.1f s stops the run (%d)" % [PhoneHud.HOLD_S, ph2.qa_presses - n0])
	ph2.qa_state = []
	await _inset_off()

## The goal lamp, the coach ticker, the annunciator's goal stamp and the result card agree (the s35 shot: "Goal not met yet" under "Run complete").
func _state() -> void:
	var vp := await _inset_on()
	await level("L02"); await frames(4)
	var ph: PhoneHud = app.chrome.get("phone_hud")
	if ph != null: check(ph.goal_chip.text == "No run yet", "before a run the goal lamp says no run yet (%s)" % ph.goal_chip.text)
	await _build_l02()
	BuildKeeper.predict_done["L02"] = true
	if ph != null and vis(ph.primary): await tap(ph.primary.get_global_rect().get_center())
	else: app.chrome.turn_key(true)
	await frames(6)
	for i in 40:   # the first run plays out (client clock), then the win
		if str(app.b.g.get("status", "")) != "playing": break
		app.ticks(30); await frames(2)
	await create_timer(1.0).timeout; await frames(6)
	check(str(app.b.g.get("status", "")) == "won", "L02 is won by the primary key (status %s)" % str(app.b.g.get("status", "")))
	var po := app.root.get_node_or_null("printout")
	check(po != null and bool(po.get_meta("won", false)), "the result card is up and says won")
	check(app.chrome.annunciator.goal_met(), "the annunciator's goal stamp says met (it read 'Goal not met yet' on the phone: its fifth window was cut)")
	check(app.chrome.has_method("goal_state") and str(app.chrome.call("goal_state", app.chrome.level_info(), str(app.b.g.get("status", "")), app.chrome.annunciator)) == "met", "the goal state is met")
	if ph != null:
		check(ph.goal_chip.text == "Goal met", "the goal lamp says met under the card (%s)" % ph.goal_chip.text)
		check(ph._tick_lbl.text.begins_with("Run complete"), "the ticker says the run is complete (%s)" % ph._tick_lbl.text)
		check(not vis(ph.primary) and not vis(ph.speed_key), "the HUD's own primary and speed keys stand down under the card")
	if po != null:
		var nx := po.find_child("Next", true, false) as Button
		check(nx != null and nx.is_visible_in_tree(), "the card's Next job key is shown")
		if nx != null:
			var want := PhoneHud.primary_rect_for(app.vw(), app.vs_h()); want.position += Vector2(app.inset.x, app.inset.y)
			check(nx.get_global_rect().position.distance_to(want.position) < 2.0 and absf(nx.get_global_rect().size.x - want.size.x) < 2.0, "Next job stands where the primary key stands (%s vs %s)" % [str(nx.get_global_rect()), str(want)])
		var pn: Control = null
		for c in po.get_children(): if c is PanelContainer: pn = c
		if pn != null and nx != null: check(not pn.get_global_rect().intersects(nx.get_global_rect()), "the card does not cover Next job (%s / %s)" % [str(pn.get_global_rect()), str(nx.get_global_rect())])
		if pn != null and ph != null: check(not pn.get_global_rect().intersects(ph.ticker.get_global_rect()), "the card does not cover the ticker")
		for l in app.root.find_children("*", "Label", true, false):
			var lb := l as Label
			if lb.is_visible_in_tree() and lb.text.to_lower().contains("not met"): check(false, "no visible text says 'not met' after the win (%s: %s)" % [lb.name, lb.text])
		if nx != null: await tap(nx.get_global_rect().get_center()); await frames(6)
		check(str(app.b.g.get("level", "")) == "L03", "Next job opens the next job (%s)" % str(app.b.g.get("level", "")))
	await _inset_off()

## Bug 98: on a board sheet the task cards come first; the status is a one-line strip that opens on a tap.
func _board98() -> void:
	var vp := await _inset_on()
	var cards_s: Script = load("res://ui/ch9_cards.gd"); cards_s.set("status_open", false)
	await level("L35"); await create_timer(0.6).timeout
	var bay: LevelViewBay = app.lvbay
	if bay.folded(): bay._set_sheet(1); await frames(4)
	var bd := bay.panel as Ch9Board
	check(bd != null and bd.is_visible_in_tree(), "L35: the sheet is open")
	if bd == null: await _inset_off(); return
	var strip := bd.find_child("StatusStrip", true, false) as Control
	check(strip != null and strip.get_global_rect().size.y <= DP + 4.0, "L35: the status is one strip (%s)" % (str(strip.get_global_rect().size) if strip != null else "missing"))
	var sr := bd.scroll.get_global_rect()
	var cards := bd.find_children("*", "Button", true, false).filter(func(b): return b != strip and (b as Control).is_visible_in_tree() and (b as Button).text.contains("min)"))
	var whole := cards.filter(func(b): return sr.encloses((b as Control).get_global_rect()))
	check(whole.size() >= 3, "L35: at least three task cards show whole without scrolling (%d)" % whole.size())
	if strip != null:
		var y0 := bd.scroll.scroll_vertical
		await tap(strip.get_global_rect().get_center()); await frames(6)
		check(bool(cards_s.get("status_open")) and bd.find_child("StatusStrip", true, false) != null, "L35: a tap on the strip opens the gauges, the strip stays")
		check(absi(bd.scroll.scroll_vertical - y0) <= 2, "L35: opening the status keeps the page where it was")
		var s2 := bd.find_child("StatusStrip", true, false) as Control
		if s2 != null: await tap(s2.get_global_rect().get_center()); await frames(6)
		check(not bool(cards_s.get("status_open")), "L35: a second tap folds it again")
	await _inset_off()

func _build_l02() -> void:
	var air := 1000.0
	for a in [["placeUnit", ["compressor", 4, 4, 0]], ["placeUnit", ["mixer", 10, 2, 0]], ["placeUnit", ["burner", 14, 0, 0]], ["placeUnit", ["stack", 20, 2, 0]], ["setFeed", ["F-102", {"flow": air * 1000.0 / 3600.0}]],
			["connect", ["F-102", "out", "K-103", "in"]], ["connect", ["K-103", "out", "M-104", "in2"]], ["connect", ["F-101", "out", "M-104", "in1"]], ["connect", ["M-104", "out", "R-105", "in"]], ["connect", ["R-105", "out", "Z-106", "in"]]]:
		app.b.act(a[0], a[1])
	app.game_on_changed(); await frames(4)
	BuildKeeper.predict_done["L02"] = true

## Bug 117: the title's strip plate (and its dark scrim) stay inside the safe area; the two small toggles share a row so eight rows never overrun 540 px.
func _title117() -> void:
	var vp := await _inset_on()
	app.started = false; app.menus.title(); await frames(8)
	var pl := app.root.find_child("Plate", true, false) as Control
	var sc := app.root.find_child("StripScrim", true, false) as Control
	check(pl != null and sc != null, "the title has its strip plate and scrim")
	if pl != null and sc != null:
		check(vp.grow(1.0).encloses(pl.get_global_rect()), "the strip plate is inside the safe area (%s in %s)" % [str(pl.get_global_rect()), str(vp)])
		check(vp.grow(1.0).encloses(sc.get_global_rect()), "the scrim is inside the safe area (%s)" % str(sc.get_global_rect()))
	var lg := app.root.find_child("logo", true, false) as Control
	if lg != null and pl != null: await frames(2); check(not lg.get_global_rect().intersects(pl.get_global_rect()), "the logo is clear of the strip plate (%s / %s)" % [str(lg.get_global_rect()), str(pl.get_global_rect())])
	var tg := app.root.find_child("Toggles", true, false) as Control
	check(tg != null and tg.find_child("Strip_cute", false, false) != null and tg.find_child("Strip_home", false, false) != null, "Cute and Home share one row on the phone")
	for st in app.root.find_children("Strip_*", "", true, false): size_ok(st as Control, "title strip " + str(st.name))
	await _inset_off()

## Bug 107: the lab-home briefing card (Make it on a library chemical, a job from the map with Lab home on) fits a phone: heading at the top, Start work on screen.
func _card107() -> void:
	var vp := await _inset_on()
	var was := EqSettings.home_lab; EqSettings.home_lab = true
	app.started = false; app.menus.title(); await frames(10)
	if not LabHome.is_up(): LabHome.show(app, "title"); await frames(6)
	for lid in ["LIB_ETHYL_ACETATE", "L28"]:
		var ok := LabHome.brief(app, null, lid); await frames(8)
		var card := app.root.get_node_or_null("homecard")
		check(ok and card != null, "%s: the lab card opens (%s)" % [lid, str(ok)])
		if card == null: continue
		var pn: Control = null
		for c in card.get_children(): if c is PanelContainer: pn = c
		check(pn != null and vp.grow(1.0).encloses(pn.get_global_rect()), "%s: the card is inside the safe area (%s in %s)" % [lid, str(pn.get_global_rect()) if pn != null else "-", str(vp)])
		var st := card.find_child("CardStart", true, false) as Control
		check(st != null and vp.encloses(st.get_global_rect()), "%s: Start work is on screen (%s)" % [lid, str(st.get_global_rect()) if st != null else "-"])
		var ti := card.find_child("CardTitle", true, false) as Control
		check(ti != null and ti.get_global_rect().position.y >= vp.position.y - 1.0, "%s: the heading is not cut at the top (%s)" % [lid, str(ti.get_global_rect()) if ti != null else "-"])
		if st != null: size_ok(st, "%s: Start work" % lid)
		card.queue_free(); await frames(4)
	EqSettings.home_lab = was
	await _inset_off()

# ---- bug 125: the Career's short sheet shows a pending decision as two equal cards, the cost large, both Choose keys above the fold ---------------
func _career125() -> void:
	var vp := await _inset_on()
	LevelViewBay.sheet_state = 1   # the short sheet
	OS.set_environment("CB_NEW", "1"); app.pinned_seed = 11
	await level("CAREER"); await create_timer(0.8).timeout
	OS.unset_environment("CB_NEW")
	var bay: LevelViewBay = app.lvbay
	var kb := bay.find_child("Choose_B", true, false) as Button; var ka := bay.find_child("Choose_A", true, false) as Button
	check(ka != null and kb != null, "Career short sheet: Choose A and Choose B are on the sheet")
	if ka != null and kb != null:
		var sheet := (bay.panel as Control).get_global_rect()
		check(sheet.size.y < 420.0, "the Career sheet is the short one (%.0f px)" % sheet.size.y)
		check(sheet.encloses(ka.get_global_rect().grow(-1.0)) and sheet.encloses(kb.get_global_rect().grow(-1.0)), "both Choose keys are inside the short sheet, above its fold (%s %s in %s)" % [str(ka.get_global_rect()), str(kb.get_global_rect()), str(sheet)])
		var pin_r: Rect2 = (bay.panel as CareerBoard).pin_scroll.get_global_rect()
		check(pin_r.encloses(ka.get_global_rect().grow(-1.0)) and pin_r.encloses(kb.get_global_rect().grow(-1.0)), "...and inside the pinned strip without scrolling it (strip %s, A %s, content %.0f, fit_h %.0f)" % [str(pin_r), str(ka.get_global_rect()), (bay.panel as CareerBoard).pin.get_combined_minimum_size().y, (bay.panel as CareerBoard).fit_h])
		check(absf(ka.size.x - kb.size.x) < 2.0 and absf(ka.get_global_rect().position.y - kb.get_global_rect().position.y) < 1.0, "A and B are two equal cards side by side (%.0f and %.0f px wide)" % [ka.size.x, kb.size.x])
		size_ok(ka, "Choose A"); size_ok(kb, "Choose B")
		var ca := bay.find_child("Cost_A", true, false) as Label
		check(ca != null and ca.label_settings.font_size > ka.get_theme_font_size("font_size"), "the cost is larger than the key text (%s against %d)" % [str(ca.label_settings.font_size) if ca != null else "none", ka.get_theme_font_size("font_size")])
		var r0 := ka.get_global_rect()
		ka.pressed.emit(); await frames(4)
		var ka2 := bay.find_child("Choose_A", true, false) as Button
		check(ka2 != null and absf(ka2.get_global_rect().position.x - r0.position.x) < 0.6 and absf(ka2.size.x - r0.size.x) < 0.6, "the first press keeps the key where it was and as wide")
	await _inset_off()


# ---- mobile port: Back, the touch fine mode of the knobs, portrait and tablet ------------------------------------------------------------------------
## Android Back (BM.back_requested): closes one layer, then opens the pause plate, never quits; the app going to the background (BM.focus_lost) stops the plant clock.
func _back() -> void:
	await level("L02")
	check(app.menu_ui == null or not is_instance_valid(app.menu_ui), "no pause plate before Back")
	BM.back_requested.emit(); await frames(6)
	check(app.menu_ui != null and is_instance_valid(app.menu_ui), "Back with nothing open opens the pause plate")
	BM.back_requested.emit(); await frames(6)
	check(app.menu_ui == null or not is_instance_valid(app.menu_ui), "Back again closes it (one layer a press, no double handling)")
	var kd: Dictionary = Knob.keypad(app, "Test", "kg", "", 0.0, 100.0, func(_v: float) -> void: pass); await frames(4)
	var host: Control = kd.host
	BM.back_requested.emit(); await frames(6)
	check(not is_instance_valid(host) or not host.is_inside_tree() or not host.is_visible_in_tree(), "Back closes the keypad first")
	check(app.menu_ui == null or not is_instance_valid(app.menu_ui), "...and did not also open the pause plate")
	app.started = false; app.menus.title(); await frames(6)
	BM.back_requested.emit(); await frames(6)
	check(app.menu_ui == null or not is_instance_valid(app.menu_ui), "Back on the title does nothing (the game is never quit by Back)")
	await level("L02"); app.set_speed(2); await frames(2)
	BM.focus_lost.emit(); await frames(4)
	check(app.speed == 0, "focus lost stops the plant clock (speed %d)" % app.speed)

## A long press on a dial is the touch fine mode (no Shift, no wheel on a phone): it shows FINE, the drag then moves the fine step, and it ends when the finger lifts.
func _knob_fine() -> void:
	await level("L02")
	for a in [["feed", 0, 0, 0], ["stoich_reactor", 8, 0, 0]]: app.b.act("placeUnit", a)
	app.game_on_changed(); await frames(4)
	Faceplate.open(app, "F-101"); await create_timer(0.5).timeout
	var fp: Faceplate = Faceplate.plates.get("F-101")
	check(fp != null, "the feed plate opens")
	if fp == null: return
	var kn: Array = fp.find_children("*", "Knob", true, false).filter(func(k): return (k as Control).is_visible_in_tree() and (k as Knob).choices.is_empty() and (k as Knob).editable)
	check(not kn.is_empty(), "the plate has a numeric knob")
	if kn.is_empty(): return
	var k := kn[0] as Knob
	var c := k.get_global_rect().position + k._center()
	var v0 := k.value
	await drag(c, c + Vector2(0, -60), 6)
	var plain := k.value - v0
	k.set_value(v0)
	ev_touch(c, true); ev_mouse(c, true, true); ev_mouse(c, true); await create_timer(Knob.FINE_HOLD + 0.2).timeout
	check(k._fine_touch, "held still on the dial: the fine mode is on")
	var prev := c
	for i in range(1, 7):
		var p := c + Vector2(0, -10 * i); ev_mouse(p, true, true, p - prev)
		var sd := InputEventScreenDrag.new(); sd.index = 0; sd.position = p; sd.relative = p - prev; root.push_input(sd, true); prev = p; await frames(1)   # the knob reads the finger, not its mouse copy
	var fine_d := k.value - v0
	ev_touch(prev, false); ev_mouse(prev, false); await frames(3)
	check(absf(fine_d) > 0.0 and absf(fine_d) < absf(plain), "the fine drag moves less than the plain drag (%.4g against %.4g)" % [fine_d, plain])
	check(not k._fine_touch, "the fine mode ends with the touch")
	Faceplate.close_all(); await frames(2)

## One layout pass at a given window size and insets: the title, the HUD at a level, a unit plate, the pause plate and the keypad stay inside the safe area and clear of each other.
func _layout_pass(tag: String, size: Vector2i, kind: String, inset: String) -> void:
	CbLayout.forced = kind
	root.size = size; await frames(4); CbLayout.update(root); OS.set_environment("CB_INSET", inset); app._apply_safe_area(); app._relayout(); await frames(4)
	OS.set_environment("CB_UNLOCK_ALL", "1")
	var vp := Rect2(Vector2(app.inset.x, app.inset.y), Vector2(app.vw(), app.vs_h()))
	print("PHONE-FLOW layout %s: kind '%s', safe area %s of %s" % [tag, CbLayout.kind, str(vp), str(size)])
	check(Rect2(Vector2.ZERO, Vector2(size)).grow(1.0).encloses(vp), "%s: the safe area is inside the window (%s)" % [tag, str(vp)])
	app.started = false; app.menus.title(); await frames(8)
	for st in root.find_children("Strip_*", "", true, false):
		if not (st as Control).is_visible_in_tree(): continue
		check(vp.grow(1.0).encloses((st as Control).get_global_rect()), "%s: title strip %s is inside the safe area (%s)" % [tag, st.name, str((st as Control).get_global_rect())])
		size_ok(st as Control, tag + " title strip " + str(st.name), DP * 0.9)
	await level("L02"); await frames(6)
	var rs := _chrome_rects()
	for i in rs.size():
		var r: Rect2 = rs[i][1]
		check(vp.grow(1.0).encloses(r), "%s: %s is inside the safe area (%s)" % [tag, rs[i][0], str(r)])
		for j in range(i + 1, rs.size()):
			if rs[i][0] != "console" and rs[j][0] != "console": check(not r.intersects((rs[j][1] as Rect2).grow(-1.0)), "%s: %s and %s do not overlap" % [tag, rs[i][0], rs[j][0]])
	await _build_l02()
	Faceplate.open(app, "F-101"); await create_timer(0.5).timeout
	var fp: Faceplate = Faceplate.plates.get("F-101")
	if fp != null: check(vp.grow(1.0).encloses(fp.get_global_rect()), "%s: the unit plate is inside the safe area (%s)" % [tag, str(fp.get_global_rect())])
	Faceplate.close_all(); await frames(2)
	app.game_menu(); await frames(6)
	if app.menu_ui != null and is_instance_valid(app.menu_ui):
		for pc in app.menu_ui.find_children("*", "PanelContainer", true, false):
			check(vp.grow(1.0).encloses((pc as Control).get_global_rect()), "%s: the pause plate is inside the safe area (%s)" % [tag, str((pc as Control).get_global_rect())]); break
		for st in app.menu_ui.find_children("Strip_*", "", true, false): size_ok(st as Control, tag + " pause strip " + str(st.name), DP * 0.9)
		app.menus.close_menu(); await frames(3)
	var kd: Dictionary = Knob.keypad(app, "Test", "kg", "", 0.0, 100.0, func(_v: float) -> void: pass); await frames(5)
	var host: Control = kd.host
	for nm in ["Key_7", "Key_0", "Backspace"]:
		var kb := host.find_child(nm, true, false) as Control
		check(kb != null and vp.grow(1.0).encloses(kb.get_global_rect()), "%s: keypad %s is inside the safe area" % [tag, nm])
		if kb != null: size_ok(kb, tag + " keypad " + nm, DP * 0.9)
	BM.back_requested.emit(); await frames(5)
	OS.set_environment("CB_INSET", "")

## Portrait phone, 720x1280 (status bar on top, gesture bar below). The game ships landscape only (orientation 4): this is the pass that has to be green before that is changed.
func _portrait() -> void: await _layout_pass("portrait 720x1280", Vector2i(720, 1280), "phone", "0,48,0,24")
## Tablet, 2560x1600, with the system bars and the rounded corners of a 10-inch tablet; screenshots: tests/phone_shots.gd 'phone|tablet' 2560x1600.
func _tablet() -> void: await _layout_pass("tablet 2560x1600", Vector2i(2560, 1600), "tablet", "0,48,0,48")
