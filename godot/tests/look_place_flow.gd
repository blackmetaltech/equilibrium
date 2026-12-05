extends SceneTree
## The holo-table in a place (audit 1129, sweep 2 lift 1; bug 133): an empty table opens on its own blueprint, framed, from its own side;
## the table stands in a room (two glass walls on the hall, two lab walls), one of which is in the open frame; a big unit in hand shows one
## soft valid area with small centre marks, not a checkerboard; a taller or shorter console does not slide the table.
## Prints LOOK-PLACE-FLOW checks=N and LOOK-PLACE-FLOW OK / LOOK-PLACE-FLOW FAILED n.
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
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	var yaws := {}
	for lid in ["L01", "L02", "L03", "L04", "L05", "L06", "L22"]:
		var y = await _open(lid)
		if y != null: yaws[lid] = y
	var distinct := {}
	for k in yaws: distinct[snappedf(float(yaws[k]), 1.0)] = true
	check(distinct.size() == 1, "every job opens the table at the same, flow-checked angle (12-05: own sides are off until picking and pad focus are angle-proof): %d yaws (%s)" % [distinct.size(), str(yaws)])
	await _anchors()
	await _console()
	await _sketch()
	print("LOOK-PLACE-FLOW checks=%d" % checks)
	print("LOOK-PLACE-FLOW OK" if fails == 0 else "LOOK-PLACE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _start(lid: String) -> PlantWorld:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(30)
	return app.plant_world

## Screen box of every blueprint ghost and placed unit (foot and top corners).
func _plant_box(w: PlantWorld) -> Rect2:
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	var ms: Array = []
	var host: Node = w.get_node_or_null("HoloBlueprint")
	if host != null: for g in host.get_children(): if g is UnitModel and not g.is_queued_for_deletion(): ms.append(g)
	for id in w.unit_ids(): ms.append(w.unit_node(str(id)))
	for m in ms:
		var um := m as UnitModel
		for x in [-1.5, 1.5]: for z in [-1.5, 1.5]: for y in [0.0, um.height * um.scale.y]:
			var q := w.world_to_screen(um.position + Vector3(x, y, z))
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo)

func _open(lid: String) -> Variant:
	var w := await _start(lid)
	var vr := w.get_viewport().get_visible_rect().size
	var host: Node = w.get_node_or_null("HoloBlueprint")
	check(host != null and host.get_child_count() >= 1, "%s: the blueprint stands on the table" % lid)
	var bb := _plant_box(w)
	check(bb.position.y >= -2.0 and bb.end.y <= vr.y + 2.0 and bb.position.x >= -2.0 and bb.end.x <= vr.x + 2.0, "%s open: the whole plant to build is in the frame (%s in %s)" % [lid, str(bb), str(vr)])
	check(bb.size.y >= vr.y * 0.42 or bb.size.x >= vr.x * 0.6, "%s open: the plant fills the frame (%.0f %% of the height, %.0f %% of the width)" % [lid, bb.size.y / vr.y * 100.0, bb.size.x / vr.x * 100.0])
	var room: Node = w.get_node_or_null("HoloRoom")
	check(room != null, "%s: the table stands in a room" % lid)
	if room != null:
		var glass := 0; var seen := 0
		for c in room.get_children():
			if not str(c.name).begins_with("Wall"): continue
			if str(c.name).begins_with("WallGlass"): glass += 1
			var mi := c as MeshInstance3D
			var aabb: AABB = mi.get_aabb(); var inside := false
			for t in [0.2, 0.5, 0.8]: for s in [0.25, 0.5, 0.75]:
				var p: Vector3 = mi.global_transform * (aabb.position + Vector3(aabb.size.x * s, aabb.size.y * t, aabb.size.z * s))
				var fwd := -w.cam.global_transform.basis.z
				var n := mi.global_transform.basis.z.normalized()   # the wall's inner face looks along its local +z
				if n.dot(fwd) >= 0.0: continue   # a wall the camera sees from behind is culled (the near walls)
				var q := w.world_to_screen(p)
				if q.x > 0.0 and q.x < vr.x and q.y > 0.0 and q.y < vr.y: inside = true
			if inside: seen += 1
		check(glass >= 2, "%s: two glass walls look onto the hall (%d)" % [lid, glass])
		check(seen >= 1, "%s open: a wall of the room is in the frame (%d)" % [lid, seen])
	return w.cam_rig._yaw_to

func _anchors() -> void:
	var w := await _start("L26")
	w.begin_place("gauze_burner"); await frames(3)
	check(w.anchor_count() > 0, "big unit in hand: the valid anchors are marked (%d)" % w.anchor_count())
	var a: MultiMeshInstance3D = w.get_node_or_null("Anchors")
	var bm: BoxMesh = a.multimesh.mesh as BoxMesh if a != null else null
	check(bm != null and bm.size.x <= 0.6 and bm.size.z <= 0.6, "the anchor marks are small dots, not a checkerboard of cells (%s)" % (str(bm.size) if bm != null else "none"))
	var area: Node3D = w.get_node_or_null("ValidArea")
	check(area != null and area.visible, "one soft valid area is drawn under the anchors")
	w.cancel_place(); await frames(2)
	check(area == null or not area.visible, "cancelling clears the valid area")

func _console() -> void:
	var w := await _start("L10")
	var ids: Array = w.unit_ids()
	check(ids.size() > 0, "L10: units on the table")
	if ids.is_empty(): return
	var p0 := w.unit_screen_pos(str(ids[0]))
	for i in 120:   # let the camera settle first (it eases to a new fit)
		await frames(2)
		var pn := w.unit_screen_pos(str(ids[0]))
		if pn.distance_to(p0) < 0.05: break
		p0 = pn
	var cb := w.cover_bottom
	w.set_cover_bottom(cb + 70.0); await frames(4)
	var p1 := w.unit_screen_pos(str(ids[0]))
	check(p0.distance_to(p1) < 1.5, "bug 133: a taller console leaves the table where it was (%s -> %s)" % [str(p0), str(p1)])
	w.set_cover_bottom(cb); await frames(4)
	var p2 := w.unit_screen_pos(str(ids[0]))
	check(p0.distance_to(p2) < 1.5, "bug 133: a shorter console leaves the table where it was (%s -> %s)" % [str(p0), str(p2)])
	w.fit_view(); await frames(20)
	var bb := _plant_box(w)
	check(bb.end.y <= w.get_viewport().get_visible_rect().size.y - cb + 4.0, "a fresh fit frames the plant above the console (%.0f <= %.0f)" % [bb.end.y, w.get_viewport().get_visible_rect().size.y - cb])

## Bug 67: the briefing sketch's joins break round the part names. The levels below have joins that run under a label (gaps > 0), and nothing is drawn there.
func _sketch() -> void:
	var gaps := 0
	for lid in ["LIB_PROPYLENE", "L22", "L28", "L13", "L05"]:
		app.start_level(lid, true); await frames(4)
		var sk := PlantSketch.make(app.b.q("levelInfo"), app.b.q("plant"))
		var host := Control.new(); host.size = Vector2(520, 200); root.add_child(host); host.add_child(sk)
		sk.size = Vector2(520, 200); sk._t = 10.0; sk.queue_redraw(); await frames(3)
		var drawn_over := 0
		for r in sk._labels:
			for i in sk._drawn_pts.size():
				if (r as Rect2).has_point(sk._drawn_pts[i]): drawn_over += 1
		check(drawn_over == 0, "%s: no sketch line is drawn over a part name (%d)" % [lid, drawn_over])
		gaps += sk.label_hits()
		host.queue_free()
	check(gaps > 0, "bug 67: some sketch joins run under a label and leave a gap there (%d)" % gaps)
