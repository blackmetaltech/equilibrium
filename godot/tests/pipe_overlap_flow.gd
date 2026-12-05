extends SceneTree
## Bug 134 (hand play): a vent standing on the separator's inlet took a drag meant for the separator. A drag released over a unit's body or its pips goes to THAT unit.
## Run: godot --headless --path godot --script res://tests/pipe_overlap_flow.gd     Prints PIPE-OVERLAP-FLOW OK / FAILED n.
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
func drag(a: Vector2, b: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = a; m.global_position = a; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = a; e.global_position = a; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(2)
	var mm := InputEventMouseMotion.new(); mm.position = b; mm.global_position = b; mm.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(mm); await frames(2)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = b; r.global_position = b; r.pressed = false; Input.parse_input_event(r); await frames(3)
func click_at(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(3)
func pip(id: String, port: String, inlet: bool) -> Vector2: return w.port_screen(id, port, inlet)
func streams() -> Array: return (app.b.q("plant") as Dictionary).streams

func fresh(vx: int, vy: int) -> void:
	app.start_level("L01", true); await frames(10)
	Notebook.close(app); await frames(3)
	for a in [["placeUnit", ["feed", 0, 0, 0]], ["placeUnit", ["feed", 0, 4, 0]], ["placeUnit", ["mixer", 4, 2, 0]], ["placeUnit", ["stoich_reactor", 8, 0, 0]],
			["placeUnit", ["nh3_sep", 14, 0, 0]], ["placeUnit", ["product", 18, 0, 0]], ["placeUnit", ["vent", vx, vy, 0]]]:
		var r: Dictionary = app.b.act(a[0], a[1]); if not bool(r.get("ok", false)): print("PLACE ", a, " ", r.get("message", ""))
	app.game_on_changed(); await frames(6)
	w = app.world; hub = app.root.get_node("PaperHub")
	w.set_camera("far"); await frames(6)

func mark_of(unit: String, port: String) -> int:
	for i in range(w._marks.size()):
		if str(w._marks[i].unit) == unit and str(w._marks[i].port) == port: return i
	return -1

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	await fresh(18, 4)
	var rx := ""; var sep := ""; var vent := ""
	for u in app.b.g.get("units", []):
		if str(u.type) == "nh3_sep": sep = str(u.id)
		if str(u.type) == "vent": vent = str(u.id)
		if str(u.type) == "stoich_reactor": rx = str(u.id)
	var sin := str((app.b.q("unitCard", [sep]) as Dictionary).inlets[0].port)
	var vin := str((app.b.q("unitCard", [vent]) as Dictionary).inlets[0].port)
	# arm a pipe from the reactor's outlet, then stand the vent's inlet pip on the separator's inlet pip (what a vent on its suggested spot did)
	w.port_clicked.emit(rx, "out", false); await frames(4)
	var isep := mark_of(sep, sin); var ivent := mark_of(vent, vin)
	check(isep >= 0 and ivent >= 0, "both inlet pips are on show (sep %d, vent %d)" % [isep, ivent])
	(w._mark_nodes[ivent] as Node3D).global_position = (w._mark_nodes[isep] as Node3D).global_position + Vector3(0.02, 0, 0)
	var p: Vector2 = w.cam.unproject_position((w._mark_nodes[isep] as Node3D).global_position)
	var t: Dictionary = w.release_target(p, {"unit": rx, "port": "out", "inlet": false})
	check(str(t.get("unit", "")) == sep, "1: a drop on the separator's inlet, with the vent's pip on it, pipes to the separator (got '%s')" % str(t.get("unit", "")))
	# and nearer the vent's pip than the separator's, still over the separator's body: the separator
	(w._mark_nodes[ivent] as Node3D).global_position = (w._mark_nodes[isep] as Node3D).global_position
	var t2: Dictionary = w.release_target(p + Vector2(3, 0), {"unit": rx, "port": "out", "inlet": false})
	check(str(t2.get("unit", "")) == sep, "2: exactly stacked pips: the unit under the drop wins (got '%s')" % str(t2.get("unit", "")))
	# the drop is 7 px from the separator's pip and right on the vent's: the unit under the drop still wins
	var sp: Vector3 = (w._mark_nodes[isep] as Node3D).global_position
	var rgt: Vector3 = w.cam.global_transform.basis.x.normalized()
	var ppu: float = w.cam.unproject_position(sp + rgt).distance_to(w.cam.unproject_position(sp))
	(w._mark_nodes[ivent] as Node3D).global_position = sp + rgt * (7.0 / ppu)
	var p3: Vector2 = w.cam.unproject_position((w._mark_nodes[ivent] as Node3D).global_position)
	check(p3.distance_to(p) > 5.0 and p3.distance_to(p) < 9.0, "3: setup: the vent's pip is 7 px from the separator's (%.1f)" % p3.distance_to(p))
	var t3: Dictionary = w.release_target(p3, {"unit": rx, "port": "out", "inlet": false})
	check(str(t3.get("unit", "")) == sep, "3: a drop on the separator, nearer the vent's pip than its own, pipes to the separator (got '%s', unit under drop '%s')" % [str(t3.get("unit", "")), w.pick(p3)])
	# a click on a pipe selects the pipe only, and the pipe's bin key deletes it
	await fresh(18, 4)
	var r1: Dictionary = app.b.act("connect", ["F-101", "out", "M-103", "in1"]); check(bool(r1.get("ok", false)), "4: setup pipe connects")
	app.game_on_changed(); await frames(6)
	var segs: Array = w.pipe_screen_segments()
	var mid := Vector2(-1, -1)
	for sg in segs:
		var q: Vector2 = (sg[0] + sg[1]) * 0.5
		if w.pipes.pick(q, w.cam, 6.0) != "": mid = q; break
	check(mid.x > 0, "4: setup: a pipe point to click (%d segments)" % segs.size())
	await click_at(mid)
	check(w.selected_id == "" and str(w.pipes.selected) != "", "4: a click on a pipe selects the pipe only (unit '%s', pipe '%s')" % [w.selected_id, str(w.pipes.selected)])
	var tag = app.root.get_node_or_null("StreamTag")
	var n0 := streams().size()
	if tag != null and tag._trash != null and is_instance_valid(tag._trash):
		await click_at((tag._trash as Control).get_global_rect().get_center())
	else: check(false, "4: the pipe's tag shows its bin key")
	check(streams().size() == n0 - 1, "4: the bin key deletes the pipe (%d -> %d streams)" % [n0, streams().size()])
	# the same where the pipe runs over a unit's body: the click picks the pipe, never the unit under it
	await fresh(18, 4)
	for a in [["connect", ["F-101", "out", "M-103", "in1"]], ["connect", ["M-103", "out", "R-104", "in"]], ["connect", ["R-104", "out", "D-105", "in"]]]:
		var rr: Dictionary = app.b.act(a[0], a[1]); if not bool(rr.get("ok", false)): print("NOTE ", a, " ", rr.get("message", ""))
	app.game_on_changed(); await frames(6)
	var over := Vector2(-1, -1)
	for sg in w.pipe_screen_segments():
		for k in range(1, 20):
			var q: Vector2 = sg[0].lerp(sg[1], k / 20.0)
			if w.pipes.pick(q, w.cam, 6.0) != "" and w.pick(q) != "": over = q; break
		if over.x > 0: break
	if over.x < 0: print("NOTE no pipe point over a unit body in this layout")
	else:
		await click_at(over)
		check(w.selected_id == "" and str(w.pipes.selected) != "", "5: a click on a pipe over a unit body selects the pipe only (unit '%s', pipe '%s')" % [w.selected_id, str(w.pipes.selected)])
	# bug 135: a pipe from the product's inlet dropped on the separator's body between its two outlets asks which; on the liquid pip it takes the liquid outlet and says so
	await fresh(18, 4)
	var prod := ""
	for u in app.b.g.get("units", []): if str(u.type) == "product": prod = str(u.id)
	w.port_clicked.emit(prod, "in", true); await frames(4)
	var iv := mark_of(sep, "vap"); var il := mark_of(sep, "liq")
	check(iv >= 0 and il >= 0, "6: both separator outlets are lit for the product's inlet (vap %d, liq %d)" % [iv, il])
	var pv: Vector2 = w.cam.unproject_position((w._mark_nodes[iv] as Node3D).global_position); var pl: Vector2 = w.cam.unproject_position((w._mark_nodes[il] as Node3D).global_position)
	var mid2 := Vector2(-1, -1)
	var c0: Vector2 = w.unit_screen_pos(sep)
	for dx in range(-90, 91, 6):
		for dy in range(-90, 91, 6):
			var q := c0 + Vector2(dx, dy)
			if w.pick(q) != sep: continue
			var dv := q.distance_to(pv); var dl := q.distance_to(pl)
			if dv > 18.0 and dl > 18.0 and absf(dv - dl) < 8.0: mid2 = q
	var n6 := streams().size()
	hub.clear_pipe(); await frames(3)
	await drag(pip(prod, "in", true), mid2)
	var on_body: bool = mid2.x > 0
	check(on_body, "6: setup: a point on the separator body about equally near both outlets")
	check(not on_body or (streams().size() == n6 and hub.from_unit == prod), "6: a drop between the two outlets connects nothing and keeps the pipe in hand (%d -> %d streams, in hand '%s', body '%s')" % [n6, streams().size(), hub.from_unit, w.pick(mid2)])
	if not on_body: print("NOTE midpoint not on separator body")
	hub.clear_pipe(); await frames(3)
	await drag(pip(prod, "in", true), pl)
	var last = streams().back() if streams().size() > n6 else {}
	check(last is Dictionary and not last.is_empty() and str(last.from.port) == "liq", "6: a drop on the liquid pip pipes the liquid outlet (got %s)" % str(last))
	print("PIPE-OVERLAP-FLOW checks=%d" % checks)
	print("PIPE-OVERLAP-FLOW OK" if fails == 0 else "PIPE-OVERLAP-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
