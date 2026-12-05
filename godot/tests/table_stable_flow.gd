extends SceneTree
## Holo-table stays put (audit 1129, bugs 61, 29, 65): the camera holds after Commission and after Retry unless the player moved it; Retry
## goes back to the drafting table on every job; a placed unit draws over the ghost plant still to build.
## Prints TABLE-STABLE-FLOW checks=N and TABLE-STABLE-FLOW OK / TABLE-STABLE-FLOW FAILED n.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_SEED", "1003")
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)   # headless: a size set before the first frames is not kept
	for lid in ["LIB_PROPYLENE", "LIB_STYRENE"]: await _ghosts(lid)
	for sz in [Vector2i(1600, 900), Vector2i(1280, 800)]:
		for lid in ["L24", "L25"]: await _checklist(lid, sz)
	for lid in ["L24", "L10", "LIB_PROPYLENE"]: await _job(lid)
	print("TABLE-STABLE-FLOW checks=%d" % checks)
	print("TABLE-STABLE-FLOW OK" if fails == 0 else "TABLE-STABLE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _cam() -> Array: return [app.plant_world.cam_rig._pan_to, app.plant_world.cam_rig._size_to]
func _same(a: Array, b: Array) -> bool: return (a[0] as Vector3).is_equal_approx(b[0]) and absf(float(a[1]) - float(b[1])) < 0.01

func _job(lid: String) -> void:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(4)
	var w: PlantWorld = app.plant_world
	var bp = app.b.q("blueprint")
	for p in bp: app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
	app.game_on_changed(); await frames(4); app.look2.sync(); await frames(30)
	var c0 := _cam()
	# commission by the level's own solver: the camera of the table must not move
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(6)
	app.look2.sync(); await frames(30)
	check(app.chrome.engine_phase() != "design", "%s: the plant is commissioned" % lid)
	check(_same(c0, _cam()), "%s: Commission leaves the table camera where it was (%s -> %s)" % [lid, str(c0), str(_cam())])
	# the player flips to the table during the shift, then Retries: back on the table, same camera
	app.look2.gen_flip = true; app.look2.sync(); await frames(6)
	var host := Control.new(); root.add_child(host)
	await Printout._retry(app, host); await frames(8)
	app.look2.sync(); await frames(30)
	check(app.chrome.engine_phase() == "design", "%s: Retry is back in design" % lid)
	check(not app.look2.gen_flip and w.visible, "%s: Retry shows the drafting table, not the hall (flip %s, table visible %s)" % [lid, str(app.look2.gen_flip), str(w.visible)])
	check(_same(c0, _cam()), "%s: Retry leaves the table camera where it was (%s -> %s)" % [lid, str(c0), str(_cam())])
	await _cards(lid)
	# a camera the player moved is theirs: a later change does not re-frame it
	w.cam_rig.look_at_ground(Vector3(5, 0, 5)); w.cam_rig.set_size(30.0); await frames(10)
	var c1 := _cam()
	app.look2.sync(); await frames(10)
	check(_same(c1, _cam()), "%s: a moved camera stays" % lid)

## The screen points of a unit's middle and its ports, from the table's own camera (no helper of the fix is used here).
func _points(w: PlantWorld, id: String) -> Array:
	var m: UnitModel = w.unit_node(id)
	var pts: Array = [w.unit_screen_pos(id)]
	for pn in m.ports: pts.append(w.world_to_screen(m.port_pos(str(pn))))
	return pts

func _covered(r: Rect2, pts: Array) -> int:
	var n := 0
	for q in pts: if r.has_point(q): n += 1
	return n

## Bug 64: a unit plate and a pipe tag open beside what they are about, never over the unit or its ports.
func _cards(lid: String) -> void:
	var w: PlantWorld = app.plant_world
	var vr: Rect2 = app.get_viewport().get_visible_rect()
	var ids: Array = w.unit_ids()
	var bad: Array = []; var tried := 0
	for id in ids:
		if tried >= 8: break
		var own := _points(w, str(id)).filter(func(q): return vr.has_point(q))
		if own.is_empty(): continue
		tried += 1
		var fp: Faceplate = Faceplate.open(app, str(id)); await frames(4)
		if fp == null: continue
		var n := _covered(Rect2(fp.position, fp.size), own)
		if n > 0: bad.append("%s covers %d of %d points" % [id, n, own.size()])
		fp.queue_free(); Faceplate.plates.erase(str(id)); await frames(2)
	check(tried > 0 and bad.is_empty(), "%s: a unit plate opens beside its unit and ports (%s)" % [lid, "; ".join(PackedStringArray(bad))])
	var tag := StreamTag.attach(app)
	var sbad: Array = []; var st := 0
	for s in app.b.q("plant").streams:
		if st >= 6: break
		var a := w.unit_screen_pos(str(s.from.unit)); var b2 := w.unit_screen_pos(str(s.to.unit))
		if not vr.has_point(a) or not vr.has_point(b2): continue
		st += 1
		var ends: Array = _points(w, str(s.from.unit)) + _points(w, str(s.to.unit))
		tag._pin_t = 6.0; tag.show_for(str(s.id), (a + b2) * 0.5); await frames(3)
		var n2 := _covered(Rect2(tag.position, tag.size), ends)
		if n2 > 0: sbad.append("%s covers %d of %d points" % [s.id, n2, ends.size()])
		tag.dismiss()
	check(st > 0 and sbad.is_empty(), "%s: a pipe tag opens beside the pipe's two units and ports (%s)" % [lid, "; ".join(PackedStringArray(sbad))])

## Bug 65: a unit placed over the plant still to build draws over the ghosts: every ghost that shares screen space with it fades, the others keep their glow.
func _ghost_alpha(g: Node) -> float:
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var gm = (mi as MeshInstance3D).material_override
		if gm is StandardMaterial3D: return (gm as StandardMaterial3D).albedo_color.a
	return -1.0

func _screen_box(w: PlantWorld, c: Vector3, fp: Vector2i, top: float) -> Rect2:
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			for y in [0.0, top]:
				var q := w.world_to_screen(c + Vector3(x * fp.x * PlantWorld.GRID, y, z * fp.y * PlantWorld.GRID))
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo)

func _ghosts(lid: String) -> void:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(4)
	var w: PlantWorld = app.plant_world
	var host: Node = w.get_node_or_null("HoloBlueprint")
	check(host != null and host.get_child_count() >= 2, "%s: the blueprint ghosts stand on the table" % lid)
	if host == null or host.get_child_count() < 2: return
	var bp: Array = app.b.q("blueprint")
	# the biggest ghost part, and a small part of another type placed on its tile
	var big := {}; var small := {}
	for p in bp:
		var f := w.footprint_of(str(p.type), int(p.rot))
		if big.is_empty() or f.x * f.y > w.footprint_of(str(big.type), int(big.rot)).x * w.footprint_of(str(big.type), int(big.rot)).y: big = p
	for p in bp:
		if str(p.type) != str(big.type) and (small.is_empty() or w.footprint_of(str(p.type)).x * w.footprint_of(str(p.type)).y < w.footprint_of(str(small.type)).x * w.footprint_of(str(small.type)).y): small = p
	var r: Dictionary = app.b.act("placeUnit", [str(small.type), int(big.x), int(big.y), int(small.rot)])
	check(bool(r.get("ok", false)), "%s: a %s goes on the ghost %s's tile (%s)" % [lid, small.type, big.type, str(r)])
	app.game_on_changed(); await frames(4); app.look2.sync(); await frames(12)
	var id := str(r.get("id", ""))
	if id == "" or not w.unit_ids().has(id): return
	var urs: Array = []   # every placed unit (the level's own feeds too) covers the ghosts behind it
	for uid in w.unit_ids():
		var um: UnitModel = w.unit_node(str(uid)); urs.append(_screen_box(w, um.position, w.unit_footprint(str(uid)), um.height * um.scale.y))
	var faded := 0; var hidden_n := 0; var bad := []
	for g in host.get_children():
		if g.is_queued_for_deletion() or not (g is UnitModel): continue
		var gm := g as UnitModel
		var parts := str(g.name).rsplit("_", true, 3)
		var gr := _screen_box(w, gm.position, w.footprint_of(parts[0], int(parts[3])), gm.height * gm.scale.y)
		var a := _ghost_alpha(g)
		var touch := false
		for ur in urs: if gr.intersects(ur): touch = true
		if touch:
			if a < 0.1: faded += 1
			else: bad.append("%s alpha %.2f" % [g.name, a])
		elif a < 0.1: hidden_n += 1
	check(faded >= 1 and bad.is_empty(), "%s: ghosts under the placed %s fade (%d faded; still bright: %s)" % [lid, small.type, faded, ", ".join(PackedStringArray(bad))])
	check(hidden_n == 0, "%s: ghosts clear of the placed unit keep their glow (%d faded without touching it)" % [lid, hidden_n])

## Bug 23: the build order stands above the parts rack, never over its tiles.
func _checklist(lid: String, sz: Vector2i) -> void:
	root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(10)
	var bc := BuildChecklist.panel(app)
	var rack := app.root.find_child("PartsRack", true, false) as Control
	check(bc != null and bc.visible, "%s %s: the build order is on screen" % [lid, str(sz)])
	if lid == "L24": check(rack != null and rack.is_visible_in_tree(), "%s %s: the parts rack is on screen" % [lid, str(sz)])   # (L25 opens with the tray folded away)
	if bc == null or rack == null or not bc.visible or not rack.is_visible_in_tree(): return
	var br := bc.get_global_rect(); var rr := rack.get_global_rect()
	check(not br.intersects(rr), "%s %s: the build order %s clears the parts rack %s" % [lid, str(sz), str(br), str(rr)])
	check(br.end.y <= rr.position.y, "%s %s: the build order ends above the rack tiles (%.0f <= %.0f)" % [lid, str(sz), br.end.y, rr.position.y])
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
