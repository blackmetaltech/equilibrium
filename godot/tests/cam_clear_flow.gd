extends SceneTree
## Cameras inside geometry (sweep 5: L38 and LIB_PROPYLENE result cameras stood inside black steel). For every job (L00..L39, the eight library stages
## LIB_*, and the Career) and each of the cameras open, mid, result and fail, once the camera has settled on its target pose:
##   (a) the eye is not inside the box of any solid model (every visible MeshInstance3D, and every instance of a MultiMeshInstance3D, in its own local space);
##   (c) the eye stands inside the hall's interior box, 0.3 m off the walls and the floor and below the roof truss (exempt: an explicit outside preset, L14's room);
##   (b) a 32x18 grid of rays through the frame: at most 15 % of them meet a solid model closer than 1.0 m from the eye.
## Not solids (skipped): Label3D, sprites, decals, particles, fog, lights (they are not meshes), shadow-only meshes, meshes with no mesh, hidden ones,
## flat meshes with no thickness (quads, planes), meshes whose every surface is see-through (glass: transparency > 0.5 or an alpha-blended material with
## albedo alpha < 0.8) or additive (glow, beams), and the hall shell (a box 20 m or more across that holds both the eye and the subject point).
## The detector proves itself first: a camera placed inside a known box is reported, one 3 m clear of it is not, a see-through box is ignored.
## Phases (as scripts/sweep-shot.sh gets them): open = the job as it opens; mid = the expert run played, end card put away; result = the expert run's
## won card up; fail = the naive run's card up (the failed unit is framed). The Career has a board and no card: open and mid (6 ticks) only.
## Env: CB_CAMCLEAR_JOBS=L38,LIB_PROPYLENE limits the jobs; CB_CAMCLEAR_PHASES=result limits the phases (a sweep for debugging, not the gate).
## Prints CAM-CLEAR-FLOW checks=N and CAM-CLEAR-FLOW OK / CAM-CLEAR-FLOW FAILED n.
const RAYS_X := 32
const RAYS_Y := 18
const NEAR := 1.0
const MAX_SHARE := 0.15
## The hall's interior (lab_world.gd _build_hall): end walls' inner faces x = +-30, concrete front z = +15 (inner face), glass wall z = -15 (frame -15.2),
## floor y = 0, roof truss lower chord y = 15.0; the eye keeps 0.3 m off all of them.
const HALL_IN_MIN := Vector3(-29.7, 0.3, -14.7)
const HALL_IN_MAX := Vector3(29.7, 14.7, 14.7)
## Exemptions from the hall-box check, by name: a camera whose preset is explicitly an outside view (none of the four cameras here is), and the L14 room
## (FlaskLab is its own small room with its own bounds, not this hall).
const OUTSIDE_PRESETS := ["outside", "flare"]
const LIBS := ["LIB_CYCLOHEXANE", "LIB_DME", "LIB_ETHYL_ACETATE", "LIB_ETHYLBENZENE", "LIB_ETHYLENE", "LIB_ISOBUTENE", "LIB_PROPYLENE", "LIB_STYRENE"]
var fails := 0
var checks := 0
var jobs_run := 0
var phases_run := 0
var phases_exempt := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func _jobs() -> Array:
	var want := OS.get_environment("CB_CAMCLEAR_JOBS")
	if want != "": return Array(want.split(",", false))
	var r: Array = []
	for i in 40: r.append("L%02d" % i)
	r.append_array(LIBS); r.append("CAREER")
	return r

func _phase_on(p: String) -> bool:
	var want := OS.get_environment("CB_CAMCLEAR_PHASES")
	return want == "" or p in want.split(",", false)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_SEED", "1003")
	CbLayout.forced = "desktop"; root.size = Vector2i(1280, 800)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1280, 800); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	var t0 := Time.get_ticks_msec()
	var selftest_done := false
	for lid in _jobs():
		await _job(str(lid), not selftest_done)
		selftest_done = true
		jobs_run += 1
		print("CAM-CLEAR job %s done (%d s)" % [lid, (Time.get_ticks_msec() - t0) / 1000])
	check(jobs_run >= 1 and phases_run >= 1, "the flow measured %d camera phases over %d jobs" % [phases_run, jobs_run])
	print("CAM-CLEAR hall-box exemptions: %d phases (L14 room)" % phases_exempt)
	print("CAM-CLEAR-FLOW checks=%d" % checks)
	print("CAM-CLEAR-FLOW OK" if fails == 0 else "CAM-CLEAR-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## The world whose camera is on: the generated hall (build levels, library, Career) or the lab (L00, L14).
func _world() -> LabWorld:
	if app.look2 == null: return null
	if app.look2.gen != null: return app.look2.gen
	return app.look2.lab

func _open_job(lid: String, autoplay: String) -> LabWorld:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(2)
	if autoplay != "": app.b.env("autoplay", [autoplay, 40]); app._on_changed(); await frames(4)
	app.look2.sync(); await frames(6)
	var w := _world()
	if w != null and w is GenWorld: (w as GenWorld).set_snapshot(app.b.g); await frames(2)
	return w

## Ask for the hero camera as the game does (CB_CAM "plant"), then wait until the camera is at its target pose and stays there.
func _settle(w: LabWorld) -> void:
	app.look2.camera("plant")
	var last := Vector3(1e9, 1e9, 1e9)
	for i in 60:
		w._snap_cam(); await process_frame
		var e: Vector3 = w.cam.global_position
		if e.distance_to(last) < 0.001 and i > 3: break
		last = e
	w._snap_cam(); await frames(2)

func _job(lid: String, selftest: bool) -> void:
	var career := lid == "CAREER"
	# open (the job as it opens) and, for the first world, the detector's own proof
	var w := await _open_job(lid, "")
	if w == null or w.cam == null: check(false, "%s: the world with its camera is up" % lid); return
	if selftest: await _selftest(w)
	if _phase_on("open"):
		await _settle(w); _measure(lid, "open", w)
	# mid and result: the expert run
	if career:
		if _phase_on("mid"):
			app.b.act("tick", [6]); app._on_changed(); await frames(4); app.look2.sync(); await frames(4)
			w = _world(); await _settle(w); _measure(lid, "mid", w)
		return
	if _phase_on("mid") or _phase_on("result"):
		w = await _open_job(lid, "expert")
		if w == null: check(false, "%s: the expert run's world is up" % lid); return
		if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null
		await frames(3)
		if _phase_on("mid"):
			await _settle(w); _measure(lid, "mid", w)
		if _phase_on("result"):
			if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app); await frames(6)
			check(app.end_ui != null, "%s result: the end card is up" % lid)
			await _settle(w); _measure(lid, "result", w)
			if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null
	# fail: the naive run
	if _phase_on("fail"):
		w = await _open_job(lid, "naive")
		if w == null: check(false, "%s: the naive run's world is up" % lid); return
		if app.end_ui == null or not is_instance_valid(app.end_ui): Printout.open(app); await frames(4)
		for i in 6: await frames(10)   # the marked failed unit and its beacon settle in
		await _settle(w); _measure(lid, "fail", w)
		if app.end_ui != null and is_instance_valid(app.end_ui): app.end_ui.queue_free(); app.end_ui = null

# --- the detector -------------------------------------------------------------------------------------------------------------------------------------

## Every solid in a world as {path, xf (world), aabb (local)}, only those whose world box grown by `near` holds the eye (the rest cannot matter).
func _solids(w: Node, eye: Vector3, focus: Vector3, near: float) -> Array:
	var out: Array = []
	for n in w.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or g.transparency > 0.5: continue
		if g is MeshInstance3D:
			var m := g as MeshInstance3D
			if m.mesh == null or not _solid_mesh(m): continue
			_add(out, n, m.global_transform, m.mesh.get_aabb(), eye, focus, near)
		elif g is MultiMeshInstance3D:
			var mmi := g as MultiMeshInstance3D; var mm := mmi.multimesh
			if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D or not _solid_multi(mmi): continue
			var wb: AABB = mmi.global_transform * mm.get_aabb()
			if not wb.grow(near).has_point(eye): continue   # no instance of it can be near the eye
			var la: AABB = mm.mesh.get_aabb()
			var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in mini(cnt, mm.instance_count): _add(out, n, mmi.global_transform * mm.get_instance_transform(i), la, eye, focus, near)
	return out

func _add(out: Array, n: Node, xf: Transform3D, la: AABB, eye: Vector3, focus: Vector3, near: float) -> void:
	var ls := la.size
	if minf(ls.x, minf(ls.y, ls.z)) < 0.002: return   # a flat sheet, no inside
	var wb: AABB = xf * la
	if not wb.grow(near).has_point(eye): return
	if wb.has_point(eye) and wb.has_point(focus) and maxf(wb.size.x, maxf(wb.size.y, wb.size.z)) >= 20.0: return   # the hall shell round the whole job
	out.append({"path": str(n.get_path()), "xf": xf, "aabb": la})

func _see_through(mt: Material) -> bool:
	if mt is BaseMaterial3D:
		var b := mt as BaseMaterial3D
		if b.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: return true
		return b.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] and b.albedo_color.a < 0.8
	return false

func _solid_mesh(m: MeshInstance3D) -> bool:
	if m.mesh is QuadMesh or m.mesh is PlaneMesh or m.mesh is PointMesh or m.mesh is RibbonTrailMesh or m.mesh is TubeTrailMesh: return false
	if m.material_override != null: return not _see_through(m.material_override)
	for s in m.mesh.get_surface_count():
		var mt: Material = m.get_active_material(s)
		if mt == null or not _see_through(mt): return true
	return false

func _solid_multi(mmi: MultiMeshInstance3D) -> bool:
	if mmi.material_override != null: return not _see_through(mmi.material_override)
	var me := mmi.multimesh.mesh
	for s in me.get_surface_count():
		var mt: Material = me.surface_get_material(s)
		if mt == null or not _see_through(mt): return true
	return false

## Is the point inside this solid's local box?
func _inside(s: Dictionary, p: Vector3) -> bool:
	return (s.aabb as AABB).has_point((s.xf as Transform3D).affine_inverse() * p)

## {eye_in: [paths], share: float, top: path of the solid most rays meet, rays: n}
func _scan(w: LabWorld, focus: Vector3) -> Dictionary:
	var cam := w.cam
	var eye := cam.global_position
	var sol := _solids(w, eye, focus, NEAR)
	var eye_in: Array = []
	var invs: Array = []
	for s in sol:
		if _inside(s, eye): eye_in.append(s.path)
		invs.append((s.xf as Transform3D).affine_inverse())
	var vr := cam.get_viewport().get_visible_rect().size
	var hit_rays := 0; var per := {}
	for j in RAYS_Y: for i in RAYS_X:
		var sp := Vector2(vr.x * (i + 0.5) / RAYS_X, vr.y * (j + 0.5) / RAYS_Y)
		var o := cam.project_ray_origin(sp); var e := o + cam.project_ray_normal(sp) * NEAR
		var any := false
		for k in sol.size():
			var inv: Transform3D = invs[k]; var la: AABB = sol[k].aabb
			var ol := inv * o
			if la.has_point(ol) or la.intersects_segment(ol, inv * e):
				any = true; per[sol[k].path] = int(per.get(sol[k].path, 0)) + 1
		if any: hit_rays += 1
	var top := ""; var topn := 0
	for p in per: if int(per[p]) > topn: topn = int(per[p]); top = str(p)
	return {"eye_in": eye_in, "share": float(hit_rays) / float(RAYS_X * RAYS_Y), "top": top, "eye": eye}

func _measure(lid: String, phase: String, w: LabWorld) -> void:
	phases_run += 1
	var r := _scan(w, w.t_focus)
	var eye: Vector3 = r.eye
	var eu = app.get("end_ui"); var card: String = "none" if eu == null or not is_instance_valid(eu) else ("won" if bool((eu as Node).get_meta("won", false)) else "lost")
	print("CAM-CLEAR %s %s: eye %s focus %s dist %.1f share %.0f %% card %s preset %s" % [lid, phase, str(eye.snapped(Vector3.ONE * 0.01)), str(w.t_focus.snapped(Vector3.ONE * 0.01)), w.t_dist, float(r.share) * 100.0, card, str(w.get("_preset"))])
	check((r.eye_in as Array).is_empty(), "%s %s: the eye %s stands inside a solid: %s" % [lid, phase, str(eye.snapped(Vector3.ONE * 0.01)), str((r.eye_in as Array).slice(0, 3))])
	var pre := str(w.get("_preset")) if w.get("_preset") != null else ""
	if w is FlaskLab or pre in OUTSIDE_PRESETS: phases_exempt += 1
	else: check(eye.clamp(HALL_IN_MIN, HALL_IN_MAX).is_equal_approx(eye), "%s %s: the eye %s is outside the hall's interior box %s to %s (0.3 m off the walls, below the truss at y 15)" % [lid, phase, str(eye.snapped(Vector3.ONE * 0.01)), str(HALL_IN_MIN), str(HALL_IN_MAX)])
	check(float(r.share) <= MAX_SHARE, "%s %s: %.0f %% of the frame's rays meet a solid within %.1f m of the eye %s (limit %.0f %%); most: %s" % [lid, phase, float(r.share) * 100.0, NEAR, str(eye.snapped(Vector3.ONE * 0.01)), MAX_SHARE * 100.0, str(r.top)])

# --- the detector proves itself ---------------------------------------------------------------------------------------------------------------------

func _selftest(w: LabWorld) -> void:
	var cam := w.cam
	await _settle(w)
	var base := cam.global_position; var fwd := -cam.global_transform.basis.z
	var holder := Node3D.new(); holder.name = "CamClearSelfTest"; w.add_child(holder)
	# 1. the camera inside a known 4 m box
	var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(4, 4, 4); box.mesh = bm
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.2, 0.2, 0.22); box.material_override = steel
	holder.add_child(box); box.global_transform = Transform3D(cam.global_transform.basis, base); await frames(1)
	var r := _scan(w, w.t_focus)
	check(not (r.eye_in as Array).is_empty() and str(r.eye_in[0]).ends_with("CamClearSelfTest/" + box.name), "self-test: a camera inside a known box is reported (%s)" % str(r.eye_in))
	check(float(r.share) >= 0.99, "self-test: every ray meets the box the camera stands in (%.0f %%)" % (float(r.share) * 100.0))
	# 2. a see-through box round the camera is not a solid
	var glass := StandardMaterial3D.new(); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.albedo_color = Color(0.7, 0.8, 0.9, 0.25); box.material_override = glass
	r = _scan(w, w.t_focus)
	check((r.eye_in as Array).is_empty() and float(r.share) < 0.99, "self-test: a glass box round the camera is not reported (eye_in %s, %.0f %%)" % [str(r.eye_in), float(r.share) * 100.0])
	# 3. a box 3 m clear of the eye, in front: no eye hit and no near rays
	box.material_override = steel; box.global_transform = Transform3D(cam.global_transform.basis, base + fwd * 5.0); await frames(1)
	r = _scan(w, w.t_focus)
	check((r.eye_in as Array).is_empty() and float(r.share) <= 0.0, "self-test: a box 3 m clear of the lens is not reported (eye_in %s, %.0f %%)" % [str(r.eye_in), float(r.share) * 100.0])
	# 4. a box whose face is 0.5 m in front of the lens fills the middle of the frame
	box.global_transform = Transform3D(cam.global_transform.basis, base + fwd * 2.5); await frames(1)
	r = _scan(w, w.t_focus)
	check((r.eye_in as Array).is_empty() and float(r.share) > MAX_SHARE, "self-test: a wall 0.5 m in front of the lens is over the limit (eye_in %s, %.0f %%)" % [str(r.eye_in), float(r.share) * 100.0])
	holder.queue_free(); await frames(2)
