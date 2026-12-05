extends SceneTree
## Bug 180 (hand play 8, L00): Retry after a trip left the camera on the flare and sky. Retry puts it back on the plant (the wide view).
## Hand play 8 again: the trip view itself looked up at the flare tip, so the fail card (Retry) showed sky. The trip view and the start
## view must look at the unit the player works on (the converter R-106 in the middle of the frame), not above it.
## Run: godot --headless --path godot --script res://tests/bug180_flow.gd     Prints BUG180-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

## The camera looks at the converter: it is in front of the camera, inside the middle of the frame, and the camera does not tilt up at the sky.
func _on_unit(lab, what: String) -> void:
	var cam: Camera3D = lab.cam; var vp := Vector2(root.size)
	var a: Vector3 = lab.anchors["converter"]
	var fwd := -cam.global_transform.basis.z
	check(not cam.is_position_behind(a), "%s: the converter is in front of the camera" % what)
	var s := cam.unproject_position(a)
	check(s.x > vp.x * 0.2 and s.x < vp.x * 0.8 and s.y > vp.y * 0.15 and s.y < vp.y * 0.85, "%s: the converter is in the middle of the frame (at %s of %s)" % [what, str(s), str(vp)])
	check(fwd.y < 0.35, "%s: the camera does not look up at the sky (forward y %.2f, at most 0.35)" % [what, fwd.y])
	check((lab.t_focus as Vector3).y <= a.y + 3.0, "%s: the focus is on the unit, not above it (focus y %.1f, converter %.1f)" % [what, (lab.t_focus as Vector3).y, a.y])

## A fixed-size Label3D's box on screen: fixed_size scales the quad by its depth, so its pixels are its local size times the node's scale
## times vp_h / (2 tan(fov / 2)) (fov is vertical: the camera keeps the height). Billboarded, local x is screen right and local y screen up.
## The box is the font's line box (ascent to descent plus the outline), so it is a little taller than the capitals; the shots confirm where it sits.
func _label_rect(l: Label3D, cam: Camera3D) -> Rect2:
	var k := float(root.size.y) / (2.0 * tan(deg_to_rad(cam.fov) * 0.5)) * l.global_transform.basis.get_scale().y
	var f: Font = l.font if l.font != null else ThemeDB.fallback_font
	var t := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size) + Vector2.ONE * l.outline_size
	var half := t * l.pixel_size * 0.5
	var mid := l.offset * l.pixel_size   # the text is centred on the node, moved by its offset (pixels, y up)
	var c := cam.unproject_position(l.global_position)
	return Rect2(c.x + (mid.x - half.x) * k, c.y - (mid.y + half.y) * k, half.x * 2.0 * k, half.y * 2.0 * k)

## Every HUD panel on screen: [name, rect] for the tags and cards, the command panel, the coach, the checklist dock and the alarm list.
func _hud_panels(hud: HoloHud) -> Array:
	var out: Array = []
	var named: Array = [["command panel", hud._cmd], ["coach", hud._coach], ["checklist", hud._dg_panel], ["alarms", hud._alarm]]
	for role in hud._roles: named.append([role + " tag", hud._tags[role].p]); named.append([role + " card", hud._cards[role].p])
	for n in named:
		var p = n[1]
		if p == null or not p.shown or not p.visible or p.modulate.a < 0.05: continue
		out.append([n[0], hud._rect_of(p)])
	return out

## L14 (hand play 8, BUG-L14-textoverlap and BUG-L14-clamp-label): the book's flask label sat under the Argon tag; the clamp's ring stayed where the
## handle was before it swung, away from the red handle; the CLAMP sign sat over the clamp's name line.
func _l14(app) -> void:
	app.start_level("L14", true); await frames(10)
	var hud: HoloHud = app.look2.hud; var lab = app.look2.lab
	check(lab is FlaskLab, "L14 shows the flask lab")
	if not (lab is FlaskLab): return
	hud._begin_shift(false); await frames(4)
	var cam: Camera3D = lab.cam
	var seen := 0
	for v in ["flask", "gauge", "wheel", "dewar"]:
		lab.set_camera(v); lab._snap_cam(); await frames(70)
		var pl: Label3D = lab.twin_plate
		if not pl.visible or cam.is_position_behind(pl.global_position): continue
		var lr := _label_rect(pl, cam)
		if not Rect2(Vector2.ZERO, Vector2(root.size)).intersects(lr): continue
		seen += 1
		check(lr.size.y > 20.0 and lr.size.x > 80.0, "%s view: the book's flask label has a size on screen (%s)" % [v, str(lr)])
		for pp in _hud_panels(hud):
			check(not lr.intersects(pp[1]), "%s view: the book's flask label %s is clear of the %s %s" % [v, str(lr), pp[0], str(pp[1])])
	check(seen >= 1, "the book's flask label was checked in at least one close view (%d)" % seen)
	# the clamp: pad cursor on it, clamp on, then released (the handle swings 90 degrees toward the room)
	var look2 = app.look2
	CbKit.pad_mode = true
	var ctl: Array = look2.pad_list(lab)
	for i in ctl.size(): if str(ctl[i][0]) == "clamp": look2.pad_i = i
	for state in ["on", "released"]:
		if state == "released":
			lab.p_own[FlaskLab.own_key(lab.flask_V, lab.flask_T)] = 9.22; lab.press_control("clamp")
			for i in 400:
				if absf(wrapf(lab.clamp_h.rotation.y + PI * 0.5, -PI, PI)) < 0.01: break
				await process_frame
			check(lab.flask_Pfix > 0.0, "the clamp released")
		for v in ["wheel", "flask"]:
			lab.set_camera(v); lab._snap_cam(); await frames(12)
			var ball: Vector2 = cam.unproject_position(lab.clamp_h.global_transform * Vector3(0.44, 0, 0))
			if not Rect2(Vector2.ZERO, Vector2(root.size)).grow(-4.0).has_point(ball) or cam.is_position_behind(lab.clamp_h.global_position): continue   # the clamp is out of this frame
			var ring: Vector2 = look2._pad_ring.position + Vector2(28, 28)
			check(look2._pad_ring.visible and ring.distance_to(ball) < 24.0, "%s, %s view: the clamp's ring is on the red handle (ring %s, handle %s)" % [state, v, str(ring), str(ball)])
			var tip := Rect2(look2._pad_lbl.position, look2._pad_lbl.size)
			check(look2._pad_lbl.text.begins_with("Piston clamp"), "%s, %s view: the name line is the clamp's (%s)" % [state, v, look2._pad_lbl.text])
			var cl: Label3D = lab._clamp_lbl
			if not cl.visible: continue
			var cr := _label_rect(cl, cam)
			check(not cr.intersects(tip), "%s, %s view: the CLAMP sign %s is clear of the clamp's name line %s" % [state, v, str(cr), str(tip)])
			check(not cr.grow(-4.0).has_point(ring), "%s, %s view: the CLAMP sign does not cover the ring" % [state, v])
			for pp in _hud_panels(hud):
				check(not cr.intersects(pp[1]), "%s, %s view: the CLAMP sign %s is clear of the %s %s" % [state, v, str(cr), pp[0], str(pp[1])])
	CbKit.pad_mode = false

## Propylene (hand play 8, c1/q7): the guide holograms on the table looked like unlabelled real parts, and the pencilled runs paired parts by stage column and
## ran through equipment. Each ghost is see-through and carries its name; the runs are the solver plant's own streams, and none crosses a third part's slot.
func _propylene(app) -> void:
	app.start_level("LIB_PROPYLENE", true); await frames(10)
	Notebook.close(app); await frames(3)
	app.look2.sync(); await frames(20)
	var w = app.plant_world
	var host: Node3D = w.get_node_or_null("HoloBlueprint")
	check(host != null and host.get_child_count() >= 5, "propylene: the plant to build stands on the table as ghosts")
	if host == null: return
	var ghosts := 0
	for g in host.get_children():
		if not (g is UnitModel) or g.is_queued_for_deletion(): continue
		ghosts += 1
		var see_through := true
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name) == "InkSlot": continue
			var m = (mi as MeshInstance3D).material_override
			if m is StandardMaterial3D and ((m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or (m as StandardMaterial3D).albedo_color.a > 0.75): see_through = false
		check(see_through, "propylene: ghost %s is see-through, not a solid part" % g.name)
		var nm := g.get_node_or_null("InkName") as Label3D
		check(nm != null and nm.text.strip_edges() != "" and nm.visible, "propylene: ghost %s carries its name (%s)" % [g.name, nm.text if nm != null else "none"])
	# the runs: exactly the solver plant's streams, ends named as the table names them (a ghost by its node name, a placed unit by its id)
	var bl: Dictionary = app.b.q("blueprintLinks")
	var want := {}
	for ln in bl.links:
		var e := []
		for v in [ln.a, ln.b]:
			if v is String: e.append(str(v))
			else: var p: Dictionary = bl.parts[int(v)]; e.append("%s_%d_%d_%d" % [str(p.type), int(p.x), int(p.y), int(p.get("rot", 0))])
		want["%s>%s" % e] = true
	var routes: Array = w.get_meta("pencil_routes", [])
	var got := {}
	for r in routes: got["%s>%s" % [r.a, r.b]] = true
	check(want.size() >= 6 and got.keys().size() == want.size() and want.keys().all(func(k): return got.has(k)), "propylene: the pencilled runs are the plant's own streams (want %s, got %s)" % [str(want.keys()), str(got.keys())])
	# no run crosses a part other than its two ends (the slot boxes, a little inside their edges)
	var boxes := {}
	for g in host.get_children():
		if not (g is UnitModel) or g.is_queued_for_deletion(): continue
		var pr := str(g.name).rsplit("_", true, 3)
		var fp: Vector2i = w.footprint_of(pr[0], int(pr[3])); var c: Vector3 = g.position; var h := Vector2(fp.x, fp.y) * PlantWorld.GRID * 0.5 - Vector2(0.2, 0.2)
		boxes[str(g.name)] = Rect2(Vector2(c.x, c.z) - h, h * 2.0)
	for id in w.unit_ids():
		var m: UnitModel = w.unit_node(str(id)); var fp2: Vector2i = w.unit_footprint(str(id)); var h2 := Vector2(fp2.x, fp2.y) * PlantWorld.GRID * 0.5 - Vector2(0.2, 0.2)
		boxes[str(id)] = Rect2(Vector2(m.position.x, m.position.z) - h2, h2 * 2.0)
	var through: Array = []
	for r in routes:
		var pts: Array = r.pts
		for k in range(pts.size() - 1):
			for i in 40:
				var q: Vector2 = (pts[k] as Vector2).lerp(pts[k + 1], (i + 0.5) / 40.0)
				for nm2 in boxes:
					if nm2 != r.a and nm2 != r.b and (boxes[nm2] as Rect2).has_point(q) and not through.has("%s>%s through %s" % [r.a, r.b, nm2]): through.append("%s>%s through %s" % [r.a, r.b, nm2])
	check(not routes.is_empty() and through.is_empty(), "propylene: no pencilled run goes through another part (%s)" % ", ".join(PackedStringArray(through)))

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	var app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	app.new_game("learner"); await frames(4)
	app.start_level("L00", true); await frames(8)
	var hud: HoloHud = app.look2.hud; var lab = app.look2.lab
	lab._snap_cam(); await frames(2)
	_on_unit(lab, "the start view")
	lab.set_camera("flare"); lab._snap_cam(); await frames(2)
	_on_unit(lab, "the trip view (what the Retry card shows)")
	lab.set_camera("flare"); await frames(3)
	var wide: Array = lab.PRESETS["wide"]
	check(not (lab.t_focus as Vector3).is_equal_approx(wide[0]), "the flare view is not the wide view")
	hud._retry(); await frames(40)
	check((lab.t_focus as Vector3).is_equal_approx(wide[0]) and is_equal_approx(lab.t_dist, float(wide[3])), "after Retry the camera is back on the plant (focus %s, dist %.1f)" % [str(lab.t_focus), lab.t_dist])
	await _l14(app)
	await _propylene(app)
	print("BUG180-FLOW checks=%d" % checks)
	print("BUG180-FLOW OK" if fails == 0 else "BUG180-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
