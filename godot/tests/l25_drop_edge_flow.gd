extends SceneTree
## Hand play (L25 by mouse, .qa/equilibrium/f/shots u36): "a drag from OUT to the highlighted inlet drew only a preview line and made no pipe". The lit inlet
## the pointer snaps to swells (1.9x and more when the camera is out), so its drawn square reaches well past the pip's middle. A drop anywhere on the drawn
## square of the snapped inlet pipes to it. At 1280x800, from each free outlet of the L25 blueprint to its nearest lit inlets, released at 85 % of the
## square's half-width in eight directions. Run: godot --headless --path godot --script res://tests/l25_drop_edge_flow.gd   Prints L25-DROP-EDGE-FLOW ...
var fails := 0
var checks := 0
var app
var w
var hub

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
	Input.parse_input_event(e); await frames(3)
func streams() -> Array: return (app.b.q("plant") as Dictionary).streams

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	await _run()
	print("L25-DROP-EDGE-FLOW checks=%d" % checks)
	print("L25-DROP-EDGE-FLOW OK" if fails == 0 else "L25-DROP-EDGE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _fresh() -> void:
	app.start_level("L25", true); await frames(10)
	Notebook.close(app); await frames(3)
	for p in app.b.q("blueprint"): app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
	if app.look2 != null: app.look2.sync()
	app.game_on_changed(); await frames(20)
	w = app.world; hub = app.root.get_node("PaperHub")

func _run() -> void:
	await _fresh()
	var sources: Array = []
	for u in app.b.g.get("units", []):
		var c = app.b.q("unitCard", [str(u.id)])
		if c is Dictionary: for o in c.outlets: if o.stream == null and str(o.port) == "out": sources.append(str(u.id))
	var missed: Array = []; var tried := 0
	for src in sources.slice(0, 6):
		for dir in 8:
			hub.clear_pipe(); await frames(2)
			var a: Vector2 = w.port_screen(src, "out", false)
			await move(a, false); await button(a, true)
			if str(hub.from_unit) != src: await button(a, false); continue
			var best := -1; var bd := INF   # the lit inlet nearest the source on screen
			for i in range(mini(w._mark_nodes.size(), w._marks.size())):
				var m: Dictionary = w._marks[i]
				if not bool(m.get("hot", false)) or not bool(m.inlet) or str(m.unit) == src: continue
				var d: float = w.cam.unproject_position((w._mark_nodes[i] as Node3D).global_position).distance_to(a)
				if d < bd: bd = d; best = i
			if best < 0: await button(a, false); continue
			var tgt: Dictionary = w._marks[best]; var n: Node3D = w._mark_nodes[best]
			var b: Vector2 = w.cam.unproject_position(n.global_position)
			await move(a.lerp(b, 0.5), true); await move(b, true); await frames(2)   # snapped: the square swells
			var half_w: float = (n.mesh as BoxMesh).size.x * 0.5 * n.scale.x   # world half-width of the drawn square
			var right: Vector3 = w.cam.global_transform.basis.x.normalized()
			var half_px: float = w.cam.unproject_position(n.global_position + right * half_w).distance_to(b)
			var ang := TAU * float(dir) / 8.0
			var q := b + Vector2(cos(ang), sin(ang)) * half_px * 0.85
			await move(q, true)
			var n0 := streams().size()
			await button(q, false); tried += 1
			var made := false
			for s in streams(): if str(s.from.unit) == src and str(s.to.unit) == str(tgt.unit) and str(s.to.port) == str(tgt.port): made = true
			if not made: missed.append("%s.out to %s.%s, drop %.0f px out at %d deg (square %.0f px, under '%s', toast '%s')" % [src, tgt.unit, tgt.port, half_px * 0.85, dir * 45, half_px, w.pick(q), w.last_pipe_msg])
			if streams().size() > n0:   # put the plant back as it was (a level restart leaves presses dead in this harness)
				for s2 in streams(): if str(s2.from.unit) == src: app.b.act("disconnect", [str(s2.id)])
				app.game_on_changed(); await frames(6)
	check(tried >= 24, "setup: drops tried (%d)" % tried)
	check(missed.is_empty(), "(c) a drop on the drawn square of the snapped inlet pipes to it (%d of %d missed: %s)" % [missed.size(), tried, "; ".join(PackedStringArray(missed.slice(0, 6)))])
	await _guide_edge()

## u36 itself: the checklist's next pipe (R-102 OUT to C-103 IN, F-101 to R-102 already laid) lights C-103's inlet with the build guide's larger, pulsing
## square. A drag from R-102's outlet released at the far edge of that square (its half-width at the pulse's peak, 1.4x) in eight directions pipes to C-103.
func _guide_edge() -> void:
	app.b.act("connect", ["F-101", "out", "R-102", "in"]); app.game_on_changed(); await frames(20)
	var g: Node3D = _guide("C-103", "in")
	print("NOTE guide nodes: %s" % str(w.guiding()))
	check(g != null, "(c) setup: the build guide lights C-103 IN after F-101 to R-102 (%s)" % str(w.guiding()))
	if g == null: return
	var missed: Array = []; var tried := 0
	for f in [1.0, 1.4]:
		for dir in 8:
			hub.clear_pipe(); await frames(2)
			var a: Vector2 = w.port_screen("R-102", "out", false)
			await move(a, false); await button(a, true)
			if str(hub.from_unit) != "R-102": await button(a, false); continue
			g = _guide("C-103", "in")
			if g == null: missed.append("scale %.1f at %d deg: the guide went away once the pipe was in hand" % [f, dir * 45]); await button(a, false); continue
			var b: Vector2 = w.cam.unproject_position(g.global_position)
			var right: Vector3 = w.cam.global_transform.basis.x.normalized()
			var half_px: float = w.cam.unproject_position(g.global_position + right * (g.mesh as BoxMesh).size.x * 0.5 * f).distance_to(b)
			var ang := TAU * float(dir) / 8.0
			var q := b + Vector2(cos(ang), sin(ang)) * half_px
			await move(a.lerp(q, 0.5), true); await move(q, true)
			var n0 := streams().size()
			await button(q, false); tried += 1
			var made := false
			for s in streams(): if str(s.from.unit) == "R-102" and str(s.to.unit) == "C-103": made = true
			if not made: missed.append("scale %.1f: drop %.0f px out at %d deg (under '%s', in hand '%s', toast '%s')" % [f, half_px, dir * 45, w.pick(q), str(hub.from_unit), w.last_pipe_msg])
			if streams().size() > n0:
				for s2 in streams(): if str(s2.from.unit) == "R-102": app.b.act("disconnect", [str(s2.id)])
				app.game_on_changed(); await frames(10)
	check(tried >= 12, "(c) setup: guide-edge drops tried (%d)" % tried)
	check(missed.is_empty(), "(c) a drop on the far edge of the build guide's lit inlet pipes to it (%d of %d missed: %s)" % [missed.size(), tried, "; ".join(PackedStringArray(missed.slice(0, 8)))])

func _guide(u: String, p: String) -> Node3D:
	for n in w._guide_nodes: if is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and str(n.get_meta("u", "")) == u and str(n.get_meta("p", "")) == p: return n
	return null
