extends SceneTree
## Hand play at ad89de4 (L25 by mouse, .qa/equilibrium/f/shots): the table at 1280x800.
## (d) u8: parts landed one tile up-left of the cursor, so a click on the green hint tile said "Occupied". The pointer over the middle of a footprint puts the
##     part's footprint there: hovering the screen point of a free anchor's footprint middle sets that anchor, and a click there places on it.
## Run: godot --headless --path godot --script res://tests/l25_mouse_flow.gd     Prints L25-MOUSE-FLOW checks=N, OK / FAILED n.
var fails := 0
var checks := 0
var app
var w
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func drag(a: Vector2, b: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = a; m.global_position = a; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = a; e.global_position = a; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(2)
	for k in range(1, 6):
		var q := a.lerp(b, k / 5.0)
		var mm := InputEventMouseMotion.new(); mm.position = q; mm.global_position = q; mm.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(mm); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = b; r.global_position = b; r.pressed = false; Input.parse_input_event(r); await frames(4)
func streams() -> Array: return (app.b.q("plant") as Dictionary).streams
func has_stream(a: String, ap: String, b: String, bp: String) -> bool:
	for s in streams():
		if str(s.from.unit) == a and str(s.from.port) == ap and str(s.to.unit) == b and str(s.to.port) == bp: return true
	return false
func unit_of(type: String, nth := 0) -> String:
	var ids: Array = []
	for u in app.b.g.get("units", []): if str(u.type) == type: ids.append(str(u.id))
	ids.sort()
	return str(ids[nth]) if ids.size() > nth else ""
func mark_of(unit: String, port: String) -> int:
	for i in range(w._marks.size()):
		if str(w._marks[i].unit) == unit and str(w._marks[i].port) == port: return i
	return -1

func fresh() -> void:
	app.start_level("L25", true); await frames(10)
	Notebook.close(app); await frames(3)
	for p in app.b.q("blueprint"):
		var r: Dictionary = app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)]); if not bool(r.get("ok", false)): print("PLACE ", p, " ", r.get("message", ""))
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(10)
	w = app.world

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	await _place_under_cursor()
	print("L25-MOUSE-FLOW checks=%d" % checks)
	print("L25-MOUSE-FLOW OK" if fails == 0 else "L25-MOUSE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## (d) the pointer over a footprint's middle anchors the part there, for every part of the rack, at the open view
func _place_under_cursor() -> void:
	app.start_level("L25", true); await frames(10)
	Notebook.close(app); await frames(3)
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(10)
	w = app.world
	var off: Array = []; var tried := 0
	for p in app.b.q("blueprint"):
		var ty := str(p.type); var at := Vector2i(int(p.x), int(p.y)); var rot := int(p.rot)
		if not w.can_place(ty, at.x, at.y, rot): continue
		w.begin_place(ty, rot); await frames(2)
		var fp: Vector2i = w.footprint_of(ty, rot)
		var q: Vector2 = w.cam.unproject_position(w.to_global(w.tile_to_world(at, fp)))
		var mm := InputEventMouseMotion.new(); mm.position = q; mm.global_position = q; Input.parse_input_event(mm); await frames(3)
		tried += 1
		if w._cursor != at: off.append("%s at %s: cursor %s" % [ty, str(at), str(w._cursor)])
		var n0: int = w.unit_ids().size()
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = q; e.global_position = q; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
		var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = q; r.global_position = q; r.pressed = false; Input.parse_input_event(r); await frames(4)
		var landed := ""
		for id in w.unit_ids():
			var st: Array = w._unit_state[id]
			if str(st[0]) == ty and int(st[1]) == at.x and int(st[2]) == at.y: landed = str(id)
		if landed == "": off.append("%s: a click there did not place it at %s (%d -> %d units)" % [ty, str(at), n0, w.unit_ids().size()])
		else: app.b.act("deleteUnit", [landed]); app.game_on_changed(); await frames(4)
		w.cancel_place(); await frames(2)
	check(tried >= 4, "(d) setup: parts tried (%d)" % tried)
	check(off.is_empty(), "(d) the pointer over a footprint's middle anchors the part there (%s)" % ", ".join(PackedStringArray(off)))

