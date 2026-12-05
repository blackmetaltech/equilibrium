extends SceneTree
## Bug 165 (library propylene): the default layout (the blueprint, the plant the player is shown) stacked units so that a port stood behind a reactor.
## For LIB_PROPYLENE with the blueprint placed and piped as a three-bed line, at the table's default camera (at 1920x1080 and 1280x800): every port's pip projects
## on screen, and none behind another unit. Prints LIB-PORTS-FLOW checks=N and LIB-PORTS-FLOW OK / FAILED n.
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
	print("LIB-PORTS-FLOW checks=%d" % checks)
	print("LIB-PORTS-FLOW OK" if fails == 0 else "LIB-PORTS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	app.start_level("LIB_PROPYLENE", true); await frames(10)
	Notebook.close(app); await frames(3)
	var bp: Array = app.b.q("blueprint")
	for p in bp: app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
	var chain := ["F-101"]
	for i in range(102, 102 + bp.size()): chain.append("%s-%d" % ["T" if i == 102 + bp.size() - 1 else ("H" if (i - 102) % 2 == 0 else "R"), i])
	for i in chain.size() - 1: app.b.act("connect", [chain[i], "out", chain[i + 1], "in"])
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(30)
	var w: PlantWorld = app.plant_world
	check(w != null and w.visible, "the table is up%s" % tag)
	if w == null: return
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
	check(n_ports >= 8, "ports were found (%d)%s" % [n_ports, tag])
	check(bad.is_empty(), "every port is on screen and in view, none behind another unit's body (%s)%s" % ["; ".join(PackedStringArray(bad)), tag])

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
