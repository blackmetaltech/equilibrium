extends SceneTree
## Hand play (L10, .qa/equilibrium/f/shots t8): the vent stood in front of the separator and hid its L (liquid) port. lib_ports_flow's measure on L10:
## with the blueprint placed, at the table's default camera (at 1920x1080 and 1280x800), every port's pip projects on screen and none stands behind
## another unit's body; and (t8) a vent the player stands in front of the separator fades while the separator's ports show. CB_SHOT_DIR=<dir> (GPU run) saves the view. Prints L10-PORTS-FLOW checks=N and L10-PORTS-FLOW OK / FAILED n.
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
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		await _run(sz)
	print("L10-PORTS-FLOW checks=%d" % checks)
	print("L10-PORTS-FLOW OK" if fails == 0 else "L10-PORTS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	app.start_level("L10", true); await frames(10)
	Notebook.close(app); await frames(3)
	var bp: Array = app.b.q("blueprint")
	for p in bp:
		var r: Dictionary = app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)]); if not bool(r.get("ok", false)): print("PLACE ", p, " ", r.get("message", ""))
	check(bp.size() >= 5, "setup: the blueprint has the plant's parts (%d)%s" % [bp.size(), tag])
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(30)
	var w: PlantWorld = app.plant_world
	check(w != null and w.visible, "the table is up%s" % tag)
	if w == null: return
	if OS.get_environment("CB_SHOT_DIR") != "": root.get_viewport().get_texture().get_image().save_png("%s/l10-ports-%d.png" % [OS.get_environment("CB_SHOT_DIR"), sz.x])   # GPU run: what the check measured
	var win := Rect2(Vector2(40, 40), Vector2(sz) - Vector2(80, 200))   # the bottom strip holds the rack and the console
	var bad: Array = []; var n_ports := 0
	for id in w.unit_ids():
		var m2: UnitModel = w.unit_node(str(id))
		for pn in m2.ports:
			var inlet := str(pn).begins_with("in")
			var f: Dictionary = w.port_frame(str(id), str(pn), inlet)
			if f.is_empty(): continue
			n_ports += 1
			var q: Vector2 = w.port_screen(str(id), str(pn), inlet)
			if not win.has_point(q): bad.append("%s.%s off screen at %s" % [id, pn, str(q)]); continue
			var hider := _hider(w, w.pip_world(f), str(id))
			if hider != "": bad.append("%s.%s hidden behind %s" % [id, pn, hider])
	check(n_ports >= 9, "ports were found (%d)%s" % [n_ports, tag])
	check(bad.is_empty(), "every port is on screen and in view, none behind another unit's body (%s)%s" % ["; ".join(PackedStringArray(bad)), tag])
	await _vent_spots(w, tag)


## t8: the player's own vent spot. With the vent on each free tile around the separator and the separator picked, a vent that hides one of its ports fades.
func _vent_spots(w: PlantWorld, tag: String) -> void:
	var sep := ""; var vent := ""
	for u in app.b.g.get("units", []):
		if str(u.type) == "nh3_sep": sep = str(u.id)
		if str(u.type) == "vent": vent = str(u.id)
	var sp: Array = w._unit_state[sep]
	app.b.act("deleteUnit", [vent]); app.game_on_changed(); await frames(4)
	var hub = app.root.get_node("PaperHub")
	var hid: Array = []; var solid: Array = []; var stuck: Array = []; var tried := 0
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var x := int(sp[1]) + dx; var y := int(sp[2]) + dy
			if not w.can_place("vent", x, y, 0): continue
			var r: Dictionary = app.b.act("placeUnit", ["vent", x, y, 0])
			if not bool(r.get("ok", false)): continue
			app.game_on_changed(); await frames(3); tried += 1
			var vid := ""
			for u in app.b.g.get("units", []): if str(u.type) == "vent": vid = str(u.id)
			w.select(sep); hub._refresh_ports(); await frames(3)   # the player picks the separator: its free ports show
			for pn in w.unit_node(sep).ports:
				var f: Dictionary = w.port_frame(sep, str(pn), str(pn).begins_with("in"))
				var h := _hider(w, w.pip_world(f), sep)
				if h == vid:
					hid.append("%s.%s" % [sep, pn])
					if not bool(w.unit_node(vid).get_meta("pipe_faded", false)): solid.append("vent at (%d,%d) hides %s.%s and stays solid" % [x, y, sep, pn])
			w.select(""); hub._refresh_ports(); await frames(3)
			if bool(w.unit_node(vid).get_meta("pipe_faded", false)): stuck.append("vent at (%d,%d)" % [x, y])
			app.b.act("deleteUnit", [vid]); app.game_on_changed(); await frames(2)
	check(tried >= 12 and hid.size() >= 4, "t8 setup: vent spots tried (%d) and ports the vent hides (%d)%s" % [tried, hid.size(), tag])
	check(solid.is_empty(), "t8: with the separator picked, a vent hiding one of its ports fades (%d: %s)%s" % [solid.size(), "; ".join(PackedStringArray(solid.slice(0, 6))), tag])
	check(stuck.is_empty(), "t8: with nothing picked the vent is solid again (%s)%s" % [", ".join(PackedStringArray(stuck)), tag])

## The unit whose body (its footprint box, floor to top) stands between the camera and the point, or "".
func _hider(w: PlantWorld, pt: Vector3, own: String) -> String:
	var o: Vector3 = w.cam.global_position; var d: Vector3 = pt - o; var dist := d.length(); var n := d / dist
	for id in w.unit_ids():
		if str(id) == own: continue
		var m: UnitModel = w.unit_node(str(id)); var fp: Vector2i = w.unit_footprint(str(id)); var top := m.height * m.scale.y
		var lo := Vector3(m.position.x - fp.x * PlantWorld.GRID * 0.5, 0.0, m.position.z - fp.y * PlantWorld.GRID * 0.5)
		var hi := Vector3(m.position.x + fp.x * PlantWorld.GRID * 0.5, top, m.position.z + fp.y * PlantWorld.GRID * 0.5)
		var t0 := -INF; var t1 := INF; var ok := true
		for a in range(3):
			if absf(n[a]) < 0.00001:
				if o[a] < lo[a] or o[a] > hi[a]: ok = false; break
			else:
				var ta := (lo[a] - o[a]) / n[a]; var tb := (hi[a] - o[a]) / n[a]
				t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
		if ok and t0 <= t1 and t0 > 0.0 and t0 < dist - 0.05: return str(id)
	return ""
