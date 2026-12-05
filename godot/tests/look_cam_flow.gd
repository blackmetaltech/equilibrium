extends SceneTree
## Hall cameras (audit 1129, sweep 2 lift 2; bugs 12, 13): the hero view of a build level looks 25-30 degrees down even when it is asked for before the plant
## stands (bug 12: one L22 shot came out at 8-10 degrees); the hero fills a good share of the frame height (L06 was a high, far shot); on L08 the stack does not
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

func _pitch(lid: String) -> void:
	var gw := await _play(lid)
	if gw == null: return
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	check(_deg(gw.t_pitch) >= 24.0 and _deg(gw.t_pitch) <= 31.0, "%s: the hero view looks 25-30 degrees down (%.1f)" % [lid, _deg(gw.t_pitch)])
	var keep: Dictionary = gw._at
	gw._at = {}
	gw.set_camera("plant")   # bug 12: the hero asked for before the plant stands (a shot or a key at load)
	check(_deg(gw.t_pitch) >= 24.0, "bug 12, %s: the hero asked for before the plant stands is not a low preset (%.1f degrees)" % [lid, _deg(gw.t_pitch)])
	gw._at = keep
	gw.set_camera("plant"); gw._snap_cam(); await frames(2)
	check(_deg(gw.t_pitch) >= 24.0 and _deg(gw.t_pitch) <= 31.0, "%s: once the plant stands the hero view is back (%.1f)" % [lid, _deg(gw.t_pitch)])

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
	var hb := _box(gw, str(hs[0])); var sb := _box(gw, str(ss[0]))
	var eye := gw.cam.global_position
	var nearer: bool = eye.distance_to(gw._at[ss[0]]) < eye.distance_to(gw._at[hs[0]])
	var ov := hb.intersection(sb).get_area() / maxf(hb.get_area(), 1.0) if hb.intersects(sb) else 0.0
	check(not nearer or ov < 0.2, "bug 13, L08: the stack does not stand in front of the heater (nearer %s, covers %.0f %% of it)" % [str(nearer), ov * 100.0])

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
