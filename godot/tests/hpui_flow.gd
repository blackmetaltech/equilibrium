extends SceneTree
## Hand-play UI defects (BUGS rows for hand play 11-30): checks by item.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func nb() -> Node: return app.root.get_node_or_null("notebook")
func btn(root: Node, nm: String) -> Button:
	if root == null: return null
	var b = root.find_child(nm, true, false)
	return b as Button if b is Button else null
func wait_notebook() -> void:
	for i in 120:
		if nb() != null: break
		await frames(1)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	root.size = Vector2i(1280, 800)
	OS.set_environment("CB_LEVEL", "L38")   # as the desk starts a level: the level opens from the environment, its primer on top
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	PrimerCard.auto = true
	await frames(14)
	await _env_brief()
	OS.set_environment("CB_LEVEL", "")
	await _nb_fade()
	await _board_drag()
	await _passchip()
	await _flask_text()
	await _keypad()
	await _coach_follows()
	await _retry_once()
	root.size = Vector2i(1920, 1080); await frames(6)
	await _brief_top()
	print("HPUI-FLOW checks=%d" % checks)
	print("HPUI-FLOW OK" if fails == 0 else "HPUI-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## 1: a brief opened after the primer's Skip opens at its top.
func _brief_top() -> void:
	EqSettings.primers_seen.clear(); EqSettings.primers_read.clear()
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(4)
		EqSettings.primers_seen.clear(); Notebook.close(app); Notebook._seen.clear()
		app.start_level("L38", true); await frames(10)
		check(PrimerCard.is_open(), "L38 %s: the primer is up" % str(sz))
		if PrimerCard.is_open():
			var sk := btn(PrimerCard.host_node(), "PrimerSkip"); if sk != null: sk.pressed.emit()
		await frames(4); await wait_notebook()
		for i in 30: await frames(1)
		var sc := nb().find_child("PageScroll", true, false) as ScrollContainer if nb() != null else null
		check(sc != null and sc.scroll_vertical == 0, "L38 %s: the brief opens at its top after Skip (scroll %d, size %s)" % [str(sz), sc.scroll_vertical if sc != null else -1, str(sc.size) if sc != null else "-"])
		Notebook.close(app); await frames(3)

func _env_brief() -> void:
	check(PrimerCard.is_open(), "L38 from the environment: the primer is up")
	if PrimerCard.is_open():
		var sk := btn(PrimerCard.host_node(), "PrimerSkip"); if sk != null: sk.pressed.emit()
	await frames(4); await wait_notebook()
	for i in 40: await frames(1)
	var sc := nb().find_child("PageScroll", true, false) as ScrollContainer if nb() != null else null
	check(sc != null and sc.scroll_vertical == 0, "L38 from the environment: the brief opens at its top after Skip (scroll %d, size %s)" % [sc.scroll_vertical if sc != null else -1, str(sc.size) if sc != null else "-"])
	Notebook.close(app); await frames(3)

## 1 (cause): the brief was shown while it was still being sized (on a slow frame the fade ended before the layout did: only the call box showed,
## v2.png). The page stays clear until it is laid out, whatever the frame time.
func _nb_fade() -> void:
	for lid in ["L38", "L10"]:
		app.start_level(lid, true); await frames(3)
		PrimerCard.close_now(); Notebook.close(app); await frames(3)
		var host: Control = Notebook.open(app)
		var pn: Control = host.find_child("PageScroll", true, false) as Control
		while pn != null and not (pn is PanelContainer): pn = pn.get_parent() as Control
		check(pn != null, "%s: the notebook panel is found" % lid)
		if pn == null: continue
		var bad := 0
		for i in 14:
			if pn.modulate.a > 0.001 and not bool(pn.get_meta("nb_laid", false)): bad += 1
			await frames(1)
		check(bad == 0, "%s: the page is clear until it is laid out (%d frames showed it unsized)" % [lid, bad])
		check(bool(pn.get_meta("nb_laid", false)), "%s: the page is laid out and faded in" % lid)
		Notebook.close(app); await frames(3)

func _mouse(pos: Vector2, pressed: bool, mask := 0) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos; e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(e, false)
func _motion(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = pos; e.global_position = pos; e.relative = rel; e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, false)

## 2: a left drag that starts over the open planning board moves the board's own list (or nothing), never the hall camera behind it (v6.png, v7.png).
func _board_drag() -> void:
	root.size = Vector2i(1280, 800); await frames(6)
	app.start_level("L38", true); await frames(6)
	PrimerCard.close_now(); Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(30); await create_timer(1.0).timeout
	var gw: GenWorld = app.look2.gen if app.look2 != null else null
	check(gw != null, "L38: the hall is up")
	if gw == null: return
	var bay: LevelViewBay = app.lvbay
	bay.engage(true); await frames(10); bay.refresh(true); await frames(6)
	check(bay.panel != null and bay.panel.is_visible_in_tree(), "L38: the sheet is open")
	if bay.panel == null: return
	var r: Rect2 = bay.panel.get_global_rect()
	var moved := 0
	var tried := 0
	for fy in [0.04, 0.2, 0.5, 0.8, 0.97]:
		for fx in [0.03, 0.3, 0.6, 0.97]:
			var pt := r.position + Vector2(r.size.x * fx, r.size.y * fy)
			var c0 := [gw.t_focus, gw.t_yaw, gw.t_pitch, gw.t_dist]
			_mouse(pt, true); await frames(1)
			for i in 6: _motion(pt + Vector2(12.0 * (i + 1), 4.0 * (i + 1)), Vector2(12, 4)); await frames(1)
			_mouse(pt + Vector2(72, 24), false); await frames(2)
			tried += 1
			if (c0[0] as Vector3).distance_to(gw.t_focus) > 0.001 or absf(c0[1] - gw.t_yaw) > 0.0005 or absf(c0[2] - gw.t_pitch) > 0.0005:
				moved += 1; print("  camera moved by a drag starting at ", pt)
	check(tried == 20 and moved == 0, "L38: a left drag over the open board never moves the hall camera (%d of %d moved)" % [moved, tried])
	# the priority chips (the board's main control) and their arrows are in view without scrolling, the arrows whole
	var g = bay.panel
	var sc: ScrollContainer = (g as Ch9Board).scroll
	if sc != null:
		sc.scroll_vertical = 0; await frames(3)
		var vr := sc.get_global_rect()
		var chips := g.find_child("Chips", true, false) as Control
		var later := g.find_child("ChipLater", true, false) as Control
		check(chips != null and chips.get_global_rect().end.y <= vr.end.y + 1.0, "L38: the priority chips are in view at the top of the sheet (chips end %.0f, view ends %.0f)" % [chips.get_global_rect().end.y if chips != null else -1.0, vr.end.y])
		check(later != null and later.get_global_rect().end.x <= vr.end.x + 1.0, "L38: the order arrows are whole inside the sheet (right edge %.0f, sheet %.0f)" % [later.get_global_rect().end.x if later != null else -1.0, vr.end.x])
	bay.engage(false); await frames(3)

func _rect_in(c: Control, outer: Rect2) -> bool:
	var r := c.get_global_rect()
	return r.position.x >= outer.position.x - 1.0 and r.end.x <= outer.end.x + 1.0

## 3a: the PASS chip beside the call-it figure is whole inside the result card (t12.png: PASS cut at the card's edge).
func _passchip() -> void:
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(1024, 768)]:
		root.size = sz; await frames(6)
		app.new_game("sandbox"); await frames(4); Notebook.close(app); await frames(3)
		Notebook.stub = Notebook.stub_info()
		Printout.stub = Notebook.result_stub(false)
		Printout.stub.callIt = {"prompt": "NH3 out of the converter", "unit": "mol %", "value": 4.9, "answer": 4.9, "ok": true, "tol": "within ±5 %", "answered": true}
		Printout.open(app); await create_timer(0.8).timeout
		var po: Node = app.root.get_node_or_null("printout")
		var chip := po.find_child("CallChip", true, false) as Control if po != null else null
		var sc: Control = null
		var n: Node = chip
		while n != null:
			if n is ScrollContainer: sc = n as Control; break
			n = n.get_parent()
		check(chip != null and sc != null, "%s: the result card has its call-it chip inside a scroll" % str(sz))
		if chip != null and sc != null: check(_rect_in(chip, sc.get_global_rect()), "%s: the PASS chip is whole inside the card (chip %s, card %s)" % [str(sz), str(chip.get_global_rect()), str(sc.get_global_rect())])
		if po != null: po.queue_free()
		app.end_ui = null; Notebook.stub = {}; Printout.stub = {}; await frames(3)

## 3b: the three flask rules are whole above the page's lower edge at 1280x800 (v13.png: flask 2's text was cut at it).
func _flask_text() -> void:
	root.size = Vector2i(1280, 800); await frames(6)
	EqSettings.primers_seen.clear(); Notebook.close(app); Notebook._seen.clear()
	app.start_level("L38", true); await frames(10)
	PrimerCard.close_now(); Notebook.close(app); await frames(3)
	Notebook.open(app); await frames(6)
	for i in 80:
		if nb() != null and bool(nb().find_child("PageScroll", true, false).get_parent().get_parent().get_meta("nb_settled", false)): break
		await frames(1)
	var sc := nb().find_child("PageScroll", true, false) as ScrollContainer if nb() != null else null
	check(sc != null, "L38 1280x800: the notebook page is up")
	if sc == null: return
	sc.scroll_vertical = 0; await frames(3)
	var st := nb().find_child("Stars", true, false) as Control
	check(st != null, "L38 1280x800: the flasks row is there")
	if st == null: return
	var vr := sc.get_global_rect()
	var cut := 0
	for cell in st.get_children():
		for c in cell.get_children():
			if c is Label and (c as Label).text != "":
				var r := (c as Label).get_global_rect()
				if r.end.y > vr.end.y + 1.0: cut += 1; print("  cut flask rule: ", (c as Label).text, " ends ", r.end.y, " page ends ", vr.end.y)
	check(cut == 0, "L38 1280x800: every flask rule is whole above the page's lower edge (%d cut)" % cut)
	Notebook.close(app); await frames(3)

func _disp(host: Node) -> String:
	var l := host.find_child("Display", true, false) as Label
	return l.text if l != null else "?"
func _tap(host: Node, k: String) -> void:
	var b := host.find_child("Key_" + k, true, false) as Button
	if b != null: b.pressed.emit()
	await frames(1)

## 4: a value the keypad refused stays on the display, and the next key replaces it: 9 6 0 refused, then 6 0 reads 60, not 96060 (t15.png read 960).
func _keypad() -> void:
	var got := [-1.0]
	var d: Dictionary = Knob.keypad(app, "Pressure (absolute)", "bar(a)", "9", 0.1, 400.0, func(v: float): got[0] = v)
	await frames(3)
	var host: Node = d.host
	await _tap(host, "6"); await _tap(host, "0")
	check(_disp(host).begins_with("60 "), "keypad open on 9: the first key replaces it (%s)" % _disp(host))
	for k in ["9", "6", "0"]: await _tap(host, k)
	await _tap(host, "9")   # 60 9 6 0 -> 60960: refused
	var ok_btn: Button = null
	for b in host.find_children("*", "Button", true, false): if (b as Button).text == PaperStrings.t("KEYPAD_OK"): ok_btn = b
	if ok_btn != null: ok_btn.pressed.emit()
	await frames(2)
	check(got[0] < 0.0 and is_instance_valid(host), "the out-of-range value is refused and the keypad stays open")
	await _tap(host, "6"); await _tap(host, "0")
	check(_disp(host).begins_with("60 "), "after a refused value the next keys replace it (%s)" % _disp(host))
	if ok_btn != null: ok_btn.pressed.emit()
	await frames(3)
	check(absf(got[0] - 60.0) < 1e-9, "OK takes 60 (%s)" % str(got[0]))

## 5: the coach line on the intercom follows the build checklist's current row (u22.png kept saying "Place Absorber 1" for several steps after it was placed).
func _coach_follows() -> void:
	root.size = Vector2i(1920, 1080); await frames(6)
	app.new_game("learner"); await frames(4); app.start_level("L25", true); await frames(10)
	PrimerCard.close_now(); Notebook.close(app); await frames(4)
	var spots := [["packed_bed", 2, 0], ["cooler", 6, 0], ["packed_bed", 8, 0], ["cooler", 12, 0], ["packed_bed", 14, 0], ["absorber", 18, 0], ["heater", 22, 0], ["packed_bed", 2, 5]]
	var stale := 0
	var seen := {}
	for sp in spots:
		app.b.act("placeUnit", [sp[0], sp[1], sp[2], 0]); app.game_on_changed(); await frames(6)
		var li := app.b.q("levelInfo") as Dictionary
		if not (li.get("coach") is Dictionary): print("  no coach: mode ", app.b.g.get("mode", "?"), " status ", app.b.g.get("status", "?"), " level ", li.get("id", "?")); continue
		var want := str(li.coach.text)
		var last: Dictionary = app.chrome.intercom.last()
		seen[want] = true
		if str(last.get("text", "")) != want: stale += 1; print("  after ", sp[0], ": engine coach '", want, "', intercom '", last.get("text", ""), "'")
	check(seen.size() >= 4, "the checklist coach names a new row as parts go down (%d different lines)" % seen.size())
	check(stale == 0, "the intercom's coach line is the engine's current one after every part (%d stale)" % stale)

## 7: one press of Retry on a result card leaves the card gone for good (no card comes back a frame later, so no second press is needed).
func _retry_once() -> void:
	for lid in ["L10", "L38"]:
		root.size = Vector2i(1280, 800); await frames(6)
		app.new_game("learner"); await frames(4)
		app.start_level(lid, true); await frames(10)
		PrimerCard.close_now(); Notebook.close(app); await frames(4)
		app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(10)
		if lid == "L10": app.b.act("callIt", [4.9])
		if app.chrome.engine_phase() == "design": app.chrome.turn_key(true)
		await frames(30); await create_timer(0.8).timeout
		if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app)
		await create_timer(0.8).timeout; await frames(10)
		var card: Node = app.end_ui
		var rb: Button = card.find_child("Retry", true, false) as Button if card != null and is_instance_valid(card) else null
		check(rb != null, "%s: a result card with Retry is up" % lid)
		if rb == null: continue
		rb.pressed.emit()
		var back := 0
		for i in 60:
			await frames(1)
			if app.end_ui != null and is_instance_valid(app.end_ui) and app.end_ui != card: back += 1
			elif app.root.get_node_or_null("printout") != null and app.root.get_node_or_null("printout") != card: back += 1
		check(back == 0, "%s: after one Retry no result card comes back (%d frames with a card)" % [lid, back])
		check(app.chrome.engine_phase() == "design", "%s: one Retry is back in design (%s)" % [lid, app.chrome.engine_phase()])
