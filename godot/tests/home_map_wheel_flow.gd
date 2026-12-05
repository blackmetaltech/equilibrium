extends SceneTree
## Bug 68: (a) the mouse wheel over the title Works map must not change the chapter (it used to zoom the lab camera, the tags slid under the pointer and the hover chose a chapter);
## (b) no job card / sheet / stop tag is clipped by the visible map at 1280x800, 1920x1080 and 2424x1080. Prints HOME-MAP-WHEEL-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func hover(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(3)

func wheel(p: Vector2, up: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN; e.position = p; e.global_position = p; e.pressed = true; e.factor = 1.0
	Input.parse_input_event(e); await frames(2)
	var r := InputEventMouseButton.new(); r.button_index = e.button_index; r.position = p; r.global_position = p; r.pressed = false
	Input.parse_input_event(r); await frames(2)

func tag_at(c: Control) -> Vector2:
	return c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * Vector2(c.size.x * 0.5, c.size.y - 16.0))

func _shown(map: Node) -> Array:
	var out: Array = []
	for n in 12:
		var g: Control = map.find_child("Site_%d" % n, true, false)
		if g != null and g.visible: out.append(n)
	return out

func _open_map() -> Node:
	if app.root.get_node_or_null("levels") != null: app.root.get_node("levels").queue_free(); await frames(3)
	var sm: Control = app.root.get_node("title").find_child("Strip_map", true, false)
	await frames(20)
	var p: Vector2 = app.root.get_viewport().get_final_transform() * (sm.get_global_transform_with_canvas() * (sm.size * 0.5))
	await hover(p)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(4)
	return app.root.get_node_or_null("levels")

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", ""); OS.set_environment("CB_UNLOCK_ALL", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	await _run()
	print("HOME-MAP-WHEEL-FLOW checks=%d" % checks)
	print("HOME-MAP-WHEEL-FLOW OK" if fails == 0 else "HOME-MAP-WHEEL-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run() -> void:
	var C := WorksMap.Campaign
	C.attach(app); C.unlock_all = false; C.stars.clear()
	# (a) the wheel
	var map = await _open_map()
	check(map != null and HomeMap.model != null, "the map opens as the site model")
	if map == null or HomeMap.model == null: return
	var lab = LabHome.up.lab
	for want in [3, 1]:
		var tg: Control = map.find_child("Stop_%d" % want, true, false)
		var p := tag_at(tg)
		await hover(p)
		check(_shown(map) == [want], "hover on tag %d shows chapter %d (%s)" % [want, want, str(_shown(map))])
		var d0: float = lab.t_dist
		for up in [true, true, false, false, false, true]:
			await wheel(p, up)
			check(_shown(map) == [want], "wheel over tag %d: still chapter %d (%s)" % [want, want, str(_shown(map))])
		await frames(30)
		check(_shown(map) == [want], "wheel over tag %d, after the camera settles: still chapter %d (%s)" % [want, want, str(_shown(map))])
		check(is_equal_approx(lab.t_dist, d0), "the wheel on the title map does not zoom the lab camera (%.3f -> %.3f)" % [d0, lab.t_dist])
	# (a2) the classic (narrow) map: the wheel scrolls the list, jobs slide under a still pointer, and a hover must not choose a job (and so a chapter) without the mouse moving
	root.size = Vector2i(900, 1200); await frames(12)
	map = await _open_map()
	check(map != null and map.find_child("List", true, false) != null and _shown(map).size() >= 1, "narrow window: the classic map opens")
	if map != null:
		var list := map.find_child("List", true, false) as ScrollContainer
		var vis: Rect2 = list.get_global_rect()
		var pick: Control = null
		for nb in map.find_children("Level_*", "", true, false):
			if nb is WorksMap.NodeBtn and nb.is_visible_in_tree() and vis.encloses((nb as Control).get_global_rect()): pick = nb; break
		check(pick != null, "narrow window: a job button is visible in the list")
		if pick != null:
			var pp := tag_at(pick)
			await hover(pp)
			var before := WorksMap.sel_id
			check(before == (pick as WorksMap.NodeBtn).lid, "narrow window: hover chooses the job under the pointer (%s, wanted %s)" % [before, (pick as WorksMap.NodeBtn).lid])
			var sv0 := list.scroll_vertical
			for i in 6: await wheel(pp, false)
			await frames(20)
			check(list.scroll_vertical > sv0, "narrow window: the wheel scrolled the list (%d -> %d)" % [sv0, list.scroll_vertical])
			check(WorksMap.sel_id == before, "narrow window: the wheel did not change the chosen job (%s -> %s: chapter %s -> %s)" % [before, WorksMap.sel_id, str(C.chapter_of(before)), str(C.chapter_of(WorksMap.sel_id))])
	root.size = Vector2i(1600, 900); await frames(10)
	# (b) clipping: every stop tag and the sheet inside the window; in the classic map every card inside the visible list
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2424, 1080)]:
		root.size = sz; await frames(12)
		map = await _open_map()
		check(map != null, "%s: the map opens" % str(sz))
		if map == null: continue
		var win := Rect2(Vector2.ZERO, Vector2(root.size))
		var cards := 0
		for c in map.find_children("*", "SiteCard", true, false):
			cards += 1
			var vis := win
			var par: Node = c.get_parent()
			while par != null:
				if par is ScrollContainer: vis = vis.intersection((par as ScrollContainer).get_global_rect()); break
				par = par.get_parent()
			var r: Rect2 = (c as Control).get_global_rect()
			check(vis.encloses(r.grow(-1.0)), "%s: card %s %s is inside the visible map %s" % [str(sz), c.name, str(r), str(vis)])
		var sheet := map.find_child("List", true, false) as Control
		if sheet != null and cards == 0:
			var pn := sheet.get_parent()
			while pn != null and not (pn is PanelContainer): pn = pn.get_parent()
			if pn != null: check(win.encloses((pn as Control).get_global_rect().grow(-1.0)), "%s: the sheet %s is inside the window" % [str(sz), str((pn as Control).get_global_rect())])
		for n in 12:
			var sb := map.find_child("Stop_%d" % n, true, false) as Control
			if sb != null and sb.visible:
				var c := (sb as Control).get_global_rect().get_center()
				check(win.has_point(c), "%s: tag %d centre %s is inside the window" % [str(sz), n, str(c)])
		print("INFO %s cards=%d sheet=%s" % [str(sz), cards, str(sheet.get_global_rect()) if sheet != null else "none"])
	root.size = Vector2i(1600, 900)
	C.stars.clear()
