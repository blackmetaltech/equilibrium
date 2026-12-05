extends SceneTree
## Hall cameras (audit 1129, sweep 2 lift 2; bugs 12, 13): the hero view of a build level is at eye level (1.4-1.9 m, round 3 rule), also when it is asked for before the plant
## stands (bug 12); the hero fills a good share of the frame height (L06 was a high, far shot); on L08 the stack does not
## stand in front of the heater (bug 13).
## Prints LOOK-CAM-FLOW checks=N and LOOK-CAM-FLOW OK / LOOK-CAM-FLOW FAILED n.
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
	await _pitch("L22")
	await _pitch("L10")
	await _hero_size("L06", "burner", 0.3)
	await _hero_size("L02", "burner", 0.3)
	await _l08()
	for lid in ["LIB_PROPYLENE", "L30"]: await _goal_fail(lid)
	await _hero_sweep()
	for lid in ["L38", "LIB_PROPYLENE", "L02", "L13", "L26", "L10"]: await _result_lens(lid)
	print("LOOK-CAM-FLOW checks=%d" % checks)
	print("LOOK-CAM-FLOW OK" if fails == 0 else "LOOK-CAM-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _play(lid: String) -> GenWorld:
	app.start_level(lid, true); await frames(4)
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(4)
	app.look2.sync(); await frames(6)
	var gw: GenWorld = app.look2.gen
	check(gw != null, "%s: the hall world is up" % lid)
	if gw != null: gw.set_snapshot(app.b.g); await frames(2)
	return gw

func _of(gw: GenWorld, ty: String) -> Array:
	var r: Array = []
	for id in gw._types: if str(gw._types[id]) == ty: r.append(id)
	return r

## Screen box of a unit's extent box from the hall camera (snapped to its target).
func _box(gw: GenWorld, id: String) -> Rect2:
	var c: Vector3 = gw._at[id]; var e: Array = gw._ext(str(gw._types[id]))
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	for x in [float(e[0]), float(e[1])]: for z in [float(e[2]), float(e[3])]: for y in [0.0, float(e[4])]:
		var q := gw.cam.unproject_position(c + Vector3(x, y, z))
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo)

func _deg(r: float) -> float: return rad_to_deg(-r)

## Hall camera rule, round 3 (DECISIONS 2026-12-05): the hero view is at eye level (eye 1.4-1.9 m above the floor at y 0) and the hero
## fills at least 35 % of the frame height; bug 12 (a view asked for before the plant stands) is checked against the same band.
func _eye_ok(y: float) -> bool: return y >= 1.4 and y <= 1.9

func _hero_share(gw: GenWorld) -> float:
	var ids: Array = gw._pick_hero().get("ids", [])
	if ids.is_empty(): return -1.0
	return _box(gw, str(ids[0])).size.y / gw.get_viewport().get_visible_rect().size.y

func _pitch(lid: String) -> void:
	var gw := await _play(lid)
	if gw == null: return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var eye := gw.cam.global_position.y
	check(_eye_ok(eye), "%s: the hero view is at eye level, eye 1.4-1.9 m (%.2f m, pitch %.1f degrees)" % [lid, eye, _deg(gw.t_pitch)])
	var sh := _hero_share(gw)
	check(sh >= 0.35, "%s: the hero fills at least 35 %% of the frame height (%.0f %%)" % [lid, sh * 100.0])
	var keep: Dictionary = gw._at
	gw._at = {}
	gw.set_camera("plant")   # bug 12: the hero asked for before the plant stands (a shot or a key at load)
	var e0 := gw.lens_eye().y
	check(_eye_ok(e0), "bug 12, %s: the hero asked for before the plant stands is still at eye level (eye %.2f m)" % [lid, e0])
	gw._at = keep
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var e1 := gw.cam.global_position.y
	check(_eye_ok(e1), "%s: once the plant stands the hero view is back at eye level (eye %.2f m)" % [lid, e1])

func _hero_size(lid: String, ty: String, want: float) -> void:
	var gw := await _play(lid)
	if gw == null: return
	var ids := _of(gw, ty)
	check(not ids.is_empty(), "%s: a %s stands in the hall" % [lid, ty])
	if ids.is_empty(): return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var vr := gw.get_viewport().get_visible_rect().size
	var b := _box(gw, str(ids[0]))
	check(b.size.y >= vr.y * want, "%s: the %s fills at least %.0f %% of the frame height (%.0f %%)" % [lid, ty, want * 100.0, b.size.y / vr.y * 100.0])

func _l08() -> void:
	var gw := await _play("L08")
	if gw == null: return
	var hs := _of(gw, "heater"); var ss := _of(gw, "stack")
	check(not hs.is_empty() and not ss.is_empty(), "L08: the heater and the stack stand in the hall")
	if hs.is_empty() or ss.is_empty(): return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var hero: Array = gw._pick_hero().get("ids", [])   # sweep 4: L08's subject is its exchanger (the heater is the backdrop); the stack must not stand in front of the subject
	var hid: String = str(hero[0]) if not hero.is_empty() else str(hs[0])
	var hb := _box(gw, hid); var sb := _box(gw, str(ss[0]))
	var eye := gw.cam.global_position
	var nearer: bool = eye.distance_to(gw._at[ss[0]]) < eye.distance_to(gw._at[hid])
	var ov := hb.intersection(sb).get_area() / maxf(hb.get_area(), 1.0) if hb.intersects(sb) else 0.0
	check(not nearer or ov < 0.2, "bug 13, L08: the stack does not stand in front of the subject %s (nearer %s, covers %.0f %% of it)" % [hid, str(nearer), ov * 100.0])

## A run that misses a goal marks the level's subject in the hall (beacon, ring, effect) and the hero camera frames it left of the card.
func _goal_fail(lid: String) -> void:
	app.start_level(lid, true); await frames(4)
	app.b.env("autoplay", ["naive", 40]); app._on_changed(); await frames(6)
	app.look2.sync(); await frames(6)
	var gw: GenWorld = app.look2.gen
	if gw == null: check(false, "%s: the hall world is up" % lid); return
	gw.set_snapshot(app.b.g); await frames(2)
	if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app); await frames(4)   # headless: the run's end card as the player gets it
	var li = app.b.q("levelInfo"); var missed := 0
	for gl in li.get("goals", []): if not bool(gl.get("met", true)): missed += 1
	check(missed > 0 and app.end_ui != null, "%s: the naive run misses a goal and the card is up (%d missed)" % [lid, missed])
	for i in 6: await frames(10)
	check(gw._fail_id != "" and gw._fail_fx != null and is_instance_valid(gw._fail_fx), "%s: the missed goal is marked on a unit in the hall (%s)" % [lid, gw._fail_id])
	if gw._fail_id == "": return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var vr := gw.get_viewport().get_visible_rect().size
	var b := _box(gw, gw._fail_id)
	var free_r: float = vr.x - float(app.plant_world.end_cover)
	check(b.get_center().x > 0.0 and b.get_center().x < free_r and b.get_center().y > 0.0 and b.get_center().y < vr.y, "%s: the failed unit stands in the frame left of the card (centre %s, free width %.0f)" % [lid, str(b.get_center()), free_r])

## Sweep 4: own sides where two jobs shared a frame (L05/L06, L16/L17), and a won run's result frame is not the mid frame.
func _yaw_of(lid: String) -> float:
	var gw := await _play(lid)
	if gw == null: return 0.0
	if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null
	await frames(3)
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var ids: Array = gw._pick_hero().get("ids", [])
	var vr := gw.get_viewport().get_visible_rect().size
	if not ids.is_empty(): print("HERO %s %s %.2f pitch %.1f eye %.1f" % [lid, ids[0], _box(gw, str(ids[0])).size.y / vr.y, _deg(gw.t_pitch), gw.cam.global_position.y])
	return gw.t_yaw

func _hero_sweep() -> void:
	for pr in [["L05", "L06"], ["L16", "L17"]]:
		var y0: float = await _yaw_of(pr[0]); var y1: float = await _yaw_of(pr[1])
		check(absf(rad_to_deg(angle_difference(y0, y1))) >= 20.0, "%s and %s are seen from their own sides (%.0f and %.0f degrees)" % [pr[0], pr[1], rad_to_deg(y0), rad_to_deg(y1)])
	for lid in ["L02", "L13", "LIB_STYRENE"]:
		var gw := await _play(lid)
		if gw == null: continue
		if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null
		await frames(3); gw.set_camera("plant"); var mid := [gw.t_yaw, gw.t_dist]
		Printout.open(app); await frames(6)
		check(app.end_ui != null and bool(app.end_ui.get_meta("won", false)), "%s: the expert run is won and its card is up" % lid)
		gw.set_camera("plant"); await frames(2)
		check(gw.t_dist > float(mid[1]) + 1.0 and absf(gw.t_yaw - float(mid[0])) > 0.05, "%s: the result has its own frame, back and round from the mid (dist %.1f -> %.1f, yaw %.2f -> %.2f)" % [lid, mid[1], gw.t_dist, mid[0], gw.t_yaw])

## Sweep 5 (Sigrid: the result camera pulled back into black steel on L38 and propylene): from the result frame, no more than 3 of 25 rays across the frame
## meet a model within 1.5 m of the lens (models whose box holds the subject point, the subject, floor and shell, do not count).
func _result_lens(lid: String) -> void:
	var gw := await _play(lid)
	if gw == null: return
	if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app); await frames(6)
	if app.end_ui == null or not bool(app.end_ui.get_meta("won", false)): check(false, "%s: the expert run is won and its card is up" % lid); return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	var vr := gw.get_viewport().get_visible_rect().size
	var boxes: Array = []
	for mi in gw.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null: continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if not bb.has_point(gw.t_focus): boxes.append(bb)
	var near := 0
	for i in 5: for j in 5:
		var sp := Vector2(vr.x * (0.1 + 0.2 * i), vr.y * (0.1 + 0.2 * j))
		var o := gw.cam.project_ray_origin(sp); var n := gw.cam.project_ray_normal(sp)
		for bb in boxes:
			var hit = (bb as AABB).intersects_segment(o, o + n * 1.5)
			if hit != null or (bb as AABB).has_point(o): near += 1; break
	var eye := gw.cam.global_position
	var inside := eye.x > LabWorld.HALL_MIN.x and eye.x < LabWorld.HALL_MAX.x and eye.z > LabWorld.HALL_MIN.z and eye.z < LabWorld.HALL_MAX.z
	check(inside and near <= 3, "%s result: the lens stands inside the hall with a clear view (%d of 25 rays meet steel within 1.5 m; eye %s)" % [lid, near, str(eye)])
	if lid.begins_with("LIB_"):   # BUGS 166: a won library run shows its whole train (every reactor, furnace and the product tank) left of the result card
		var free_x: float = vr.x - float(app.plant_world.end_cover); var out: Array = []
		for id in gw._at:
			var ty := str(gw._types.get(id, ""))
			if ty in ["", "feed"]: continue
			var c: Vector3 = gw._at[id]; var e: Array = gw._ext(ty); var bad := false
			for x in [float(e[0]), float(e[1])]: for y in [0.0, float(e[4])]: for z in [float(e[2]), float(e[3])]:
				var p := c + Vector3(x, y, z)
				if gw.cam.is_position_behind(p): bad = true; continue
				var s := gw.cam.unproject_position(p)
				if s.x < 0.0 or s.x > free_x or s.y < 0.0 or s.y > vr.y: bad = true
			if bad: out.append("%s(%s)" % [id, ty])
		check(out.is_empty(), "%s result: every unit of the train is in the frame, left of the card (%d px free of %d); cut: %s" % [lid, int(free_x), int(vr.x), str(out)])
