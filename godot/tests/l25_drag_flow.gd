extends SceneTree
## Bug 208 (hand play, L25 and L10): a part dragged out of the tray did nothing; only click-then-click worked and nothing said so. Press on a tile, drag, release on the table places
## the part where it was let go; a release on the tile itself is still a plain pick; the tiles say how it works.
## Run: godot --headless --path godot --script res://tests/l25_drag_flow.gd     Prints L25-DRAG-FLOW checks=N, OK / FAILED n.
var fails := 0
var checks := 0
var app
var w
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _mouse(pos: Vector2, pressed: bool, mask: int) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = pos; e.global_position = pos; e.pressed = pressed; e.button_mask = mask; Input.parse_input_event(e)
func _drag(a: Vector2, b: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = a; m.global_position = a; Input.parse_input_event(m); await frames(1)
	_mouse(a, true, MOUSE_BUTTON_MASK_LEFT); await frames(2)
	for k in range(1, 7):
		var q := a.lerp(b, k / 6.0)
		var mm := InputEventMouseMotion.new(); mm.position = q; mm.global_position = q; mm.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(mm); await frames(1)
	_mouse(b, false, 0); await frames(4)
func _tile(type: String) -> Control:
	var rack: PartsRack = app.root.find_child("PartsRack", true, false)
	if rack == null: return null
	for t in rack.tiles: if (t as PartsRack.Tile).type == type and (t as Control).is_visible_in_tree(): return t
	return null
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	for lid in ["L25", "L10"]: await _level(lid)
	print("L25-DRAG-FLOW checks=%d" % checks)
	print("L25-DRAG-FLOW OK" if fails == 0 else "L25-DRAG-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _level(lid: String) -> void:
	app.start_level(lid, true); await frames(10)
	Notebook.close(app); await frames(3)
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(10)
	w = app.world
	var ch = app.chrome
	if ch.rack_tab and not ch.rack_open: ch.toggle_rack(); await frames(4)
	var done := 0
	for p in app.b.q("blueprint"):
		var ty := str(p.type); var at := Vector2i(int(p.x), int(p.y)); var rot := int(p.rot)
		var tile := _tile(ty)
		if tile == null or not w.can_place(ty, at.x, at.y, rot): continue
		check(tile.tooltip_text.contains("drag") and tile.tooltip_text.contains("click"), "%s: the %s tile says how to place it ('%s')" % [lid, ty, tile.tooltip_text])
		var fp: Vector2i = w.footprint_of(ty, rot)
		var q: Vector2 = w.cam.unproject_position(w.to_global(w.tile_to_world(at, fp)))
		var n0: int = w.unit_ids().size()
		var from := tile.get_global_rect().get_center()
		await _drag(from, q)
		var landed := false
		for id in w.unit_ids():
			var st: Array = w._unit_state[id]
			if str(st[0]) == ty and int(st[1]) == at.x and int(st[2]) == at.y: landed = true
		check(landed, "%s: a drag from the %s tile to %s placed it (%d -> %d units)" % [lid, ty, str(q), n0, w.unit_ids().size()])
		# a press and release on the tile itself is a pick, not a placement
		w.cancel_place(); await frames(2)
		var n1: int = w.unit_ids().size()
		await _drag(from, from + Vector2(3, 2))
		if not (tile as PartsRack.Tile).available:
			check(w.unit_ids().size() == n1, "%s: a click on the used-up %s tile places nothing" % [lid, ty])
			done += 1
			if done >= 2: break
			continue
		check(w.placing == ty and w.unit_ids().size() == n1, "%s: a plain click on the tile only picks it (placing '%s')" % [lid, w.placing])
		w.cancel_place(); await frames(2)
		done += 1
		if done >= 2: break
	check(done >= 1, "%s setup: a part was tried (%d)" % [lid, done])
