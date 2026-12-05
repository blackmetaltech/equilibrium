extends SceneTree
## Hand play (L25 by mouse, .qa/equilibrium/f/shots u18, u24, u34): with a pipe in hand,
## (a) the port caps were huge and stacked on one another ("OUT / IN / ACID"): a cap rode on its pip, and the pip swells while it pulses, so the cap swelled
##     with it. While piping, only the caps of the unit piped from and of the lit targets near the pointer show, none larger than a name tag, and no two
##     visible tags on the table overlap.
## (b) a vessel in front hid the port of the unit behind it: every lit target's pip is either clear of other bodies or the body in front has faded.
## At the table's default camera at 1280x800 (the hand-play size), from every unit with a free outlet, the pointer held at points along the way to each lit target.
## CB_SHOT_DIR=<dir> (GPU run, not headless) saves a picture at each source's first stop.
## Run: godot --headless --path godot --script res://tests/l25_pipe_tags_flow.gd     Prints L25-PIPE-TAGS-FLOW checks=N, OK / FAILED n.
var fails := 0
var checks := 0
var app
var w
var hub
const NEAR_PX := 160.0   ## a lit target's cap may show while the pointer is this near its pip (the flow's bound; the game's is smaller)

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func move(q: Vector2, held: bool) -> void:
	var mm := InputEventMouseMotion.new(); mm.position = q; mm.global_position = q
	if held: mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(mm); await frames(2)
func button(q: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = q; e.global_position = q; e.pressed = down
	if down: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e); await frames(2)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	for sz in [Vector2i(1280, 800)]:   # the hand-play size; a headless resize to 1920x1080 leaves the visible rect at 1280x800 and the presses miss
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		await _run(sz)
	print("L25-PIPE-TAGS-FLOW checks=%d" % checks)
	print("L25-PIPE-TAGS-FLOW OK" if fails == 0 else "L25-PIPE-TAGS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(sz: Vector2i) -> void:
	var tag := " (%dx%d)" % [sz.x, sz.y]
	app.start_level("L25", true); await frames(10)
	Notebook.close(app); await frames(3)
	for p in app.b.q("blueprint"):
		var r: Dictionary = app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)]); if not bool(r.get("ok", false)): print("PLACE ", p, " ", r.get("message", ""))
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(30)
	w = app.world; hub = app.root.get_node("PaperHub")
	var sources: Array = []
	for u in app.b.g.get("units", []):
		var c = app.b.q("unitCard", [str(u.id)])
		if not (c is Dictionary): continue
		for o in c.outlets: if o.stream == null: sources.append([str(u.id), str(o.port)])
	check(sources.size() >= 6, "setup: units with a free outlet (%d)%s" % [sources.size(), tag])
	var overlaps: Array = []; var loud: Array = []; var big: Array = []; var hidden: Array = []; var stops := 0; var lit := 0
	for s in sources:
		hub.clear_pipe(); await frames(2)
		var a: Vector2 = w.port_screen(s[0], s[1], false)
		await move(a, false); await button(a, true)
		if str(hub.from_unit) != s[0]: print("NOTE no pipe from %s.%s (in hand '%s')" % [s[0], s[1], str(hub.from_unit)]); await button(a, false); continue
		var targets: Array = []
		for i in range(mini(w._mark_nodes.size(), w._marks.size())):
			var m: Dictionary = w._marks[i]
			if bool(m.get("hot", false)) and bool(m.inlet): targets.append(i)
		lit += targets.size()
		var shot := OS.get_environment("CB_SHOT_DIR")
		for ti in targets.slice(0, 3):
			var b: Vector2 = w.cam.unproject_position((w._mark_nodes[ti] as Node3D).global_position)
			for k in [0.5, 0.85, 1.0]:
				await move(a.lerp(b, k), true); await frames(2); stops += 1
				var mp: Vector2 = a.lerp(b, k)
				var why := "%s.%s, pointer %.0f%% to %s.%s%s" % [s[0], s[1], k * 100.0, str(w._marks[ti].unit), str(w._marks[ti].port), tag]
				_tags(mp, why, overlaps, loud, big)
				if k == 0.5 and ti == targets[0] and shot != "": root.get_viewport().get_texture().get_image().save_png("%s/l25-%s-%d.png" % [shot, s[0], sz.x])
			for ti2 in targets:   # (b) every lit target is in view at this stop
				var mk: Dictionary = w._marks[ti2]
				var f: Dictionary = w.port_frame(str(mk.unit), str(mk.port), true)
				var hider := _hider(w.pip_world(f), str(mk.unit))
				if hider != "" and not bool(w.unit_node(hider).get_meta("pipe_faded", false)): hidden.append("%s.%s behind %s (from %s)%s" % [mk.unit, mk.port, hider, s[0], tag])
		await move(a, true); await button(a, false)   # back on the start pip: a click, nothing connects
	hub.clear_pipe(); await frames(3)
	check(stops >= 12 and lit >= 6, "setup: pointer stops checked (%d) and lit targets seen (%d)%s" % [stops, lit, tag])
	check(overlaps.is_empty(), "(a) while piping no two visible tags overlap (%d: %s)" % [overlaps.size(), "; ".join(PackedStringArray(overlaps.slice(0, 6)))])
	check(loud.is_empty(), "(a) while piping only the start unit's caps and lit targets near the pointer show (%d: %s)" % [loud.size(), "; ".join(PackedStringArray(loud.slice(0, 6)))])
	check(big.is_empty(), "(a) no cap is drawn larger than a name tag (%d: %s)" % [big.size(), "; ".join(PackedStringArray(big.slice(0, 6)))])
	hidden = _uniq(hidden)
	check(hidden.is_empty(), "(b) every lit target's pip is in view, none behind another body that stays solid (%d: %s)" % [hidden.size(), "; ".join(PackedStringArray(hidden.slice(0, 8)))])
	var solid := 0
	for id in w.unit_ids(): if bool(w.unit_node(str(id)).get_meta("pipe_faded", false)): solid += 1
	check(solid == 0, "(b) with the pipe put down no body stays faded (%d)%s" % [solid, tag])

func _uniq(a: Array) -> Array:
	var out: Array = []
	for x in a: if not out.has(x): out.append(x)
	return out

## Every visible fixed-size tag on the table as it is drawn: Tag3D's rectangle, grown by the label's world scale (a cap riding a swollen pip swells too).
func _tags(mp: Vector2, why: String, overlaps: Array, loud: Array, big: Array) -> void:
	var vr: Rect2 = Rect2(Vector2.ZERO, Vector2(root.size))
	var rects: Array = []
	for n in _labels(w):
		var lb := n as Label3D
		if not lb.is_visible_in_tree() or w.cam.is_position_behind(lb.global_position): continue
		var r: Rect2 = Tag3D.screen_rect(lb, w.cam, w.get_viewport())
		var sc: float = lb.global_transform.basis.get_scale().x
		if absf(sc - 1.0) > 0.01: r = Rect2(r.get_center() - r.size * sc * 0.5, r.size * sc)
		if not vr.intersects(r): continue
		rects.append([lb.text, r])
		var pi: int = w._mark_nodes.find(lb.get_parent())   # a port cap rides on its pip
		if pi >= 0 and pi < w._marks.size():
			var pip: Array = [str(w._marks[pi].unit), str(w._marks[pi].port)]
			if r.size.y > Tag3D.MIN_PX * 2.4: big.append("%s %.0f px tall at %s" % [lb.text, r.size.y, why])
			var mine: bool = str(pip[0]) == str(hub.from_unit)
			var near_lit := false
			for i in range(mini(w._mark_nodes.size(), w._marks.size())):
				var m: Dictionary = w._marks[i]
				if str(m.unit) == str(pip[0]) and str(m.port) == str(pip[1]) and bool(m.get("hot", false)) and w.cam.unproject_position((w._mark_nodes[i] as Node3D).global_position).distance_to(mp) < NEAR_PX: near_lit = true
			if not mine and not near_lit: loud.append("%s of %s.%s at %s" % [lb.text, pip[0], pip[1], why])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if (rects[i][1] as Rect2).intersects(rects[j][1]): overlaps.append("'%s' on '%s' at %s" % [rects[i][0], rects[j][0], why])

func _labels(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Label3D and (c as Label3D).fixed_size: out.append(c)
		out.append_array(_labels(c))
	return out

## The unit whose body (its footprint box, floor to top) stands between the camera and the point, or "" (lib_ports_flow's measure).
func _hider(pt: Vector3, own: String) -> String:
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
