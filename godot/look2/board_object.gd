class_name BoardObject
extends Node3D
## Look 3, round 2 (AUDIT sweep 4, fix 2): a board level's worksheet stands in the hall as a thing beside its plant: the HAZOP and the turnaround plan on
## whiteboards on stands, the start-up cards on a cork notice board, the permit and the logsheet on clipboards on a lectern, the loop panel in a recorder
## case on a post, the Career's folder on a slanted desk. The page on it is a second copy of the worksheet drawn into a SubViewport (the same view, never
## clicked): the sheet the player works on is the 2D one, which slides in when they open it and goes back to the board when they put it away.
## setup(gw, view_kind) builds it; set_view(d) keeps the page in step; corners() is what the hero camera frames with the plant.

const PX := 660.0          ## the page's width in pixels (the 2D sheet's width at 1920)
var gw: GenWorld
var kind := ""             ## the view kind: control, hazop, sop, permit, reconcile, gantt, career
var obj := ""              ## the object: recorder, whiteboard, cork, lectern, desk
var w_m := 2.4             ## the page's width in metres
var vp: SubViewport
var page: Control
var quad: MeshInstance3D
var _qm: QuadMesh
var _slab: MeshInstance3D
var _posts: Array = []
var _px := Vector2.ZERO
var tilt := 0.0            ## the page leans back this much (radians) on a lectern or a desk
var base := 0.8            ## the page's lower edge above the floor (m)

static func object_for(view_kind: String) -> String:
	match view_kind:
		"control": return "recorder"
		"hazop", "gantt": return "whiteboard"
		"sop": return "cork"
		"permit", "reconcile": return "lectern"
		"career": return "desk"
	return ""

func setup(p_gw: GenWorld, view_kind: String, width_m: float) -> void:
	gw = p_gw; kind = view_kind; obj = object_for(view_kind); w_m = width_m; name = "BoardObject"
	match obj:
		"recorder": base = 1.0; tilt = 0.0
		"whiteboard": base = 0.75; tilt = 0.0
		"cork": base = 0.7; tilt = 0.0
		"lectern": base = 0.95; tilt = 0.42
		"desk": base = 0.78; tilt = 0.62
	vp = SubViewport.new(); vp.name = "PageViewport"; vp.transparent_bg = true; vp.gui_disable_input = true; vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.size = Vector2i(int(PX), 600); add_child(vp)
	page = _new_page(view_kind)
	if page == null: return
	page.name = "Page"; vp.add_child(page)
	if obj == "recorder": GlassSkin.apply(page)   # the loop panel's face is the recorder's dark glass, as on the lab's own panels
	if page is Ch9Board: (page as Ch9Board).fit(PX, 860.0, false)
	elif page.has_method("fit"): page.call("fit", 760.0, PX, false); page.custom_minimum_size = Vector2(PX, 0); page.size = Vector2(PX, 0)
	_qm = QuadMesh.new()
	quad = MeshInstance3D.new(); quad.name = "PageQuad"; quad.mesh = _qm; add_child(quad)
	var m := StandardMaterial3D.new()
	m.albedo_texture = vp.get_texture(); m.albedo_color = Color(0.8, 0.8, 0.8) if obj == "whiteboard" else Color(0.88, 0.88, 0.88); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.6
	m.roughness = 0.6 if obj == "whiteboard" else 0.95; m.metallic = 0.0
	m.emission_enabled = true; m.emission_texture = vp.get_texture(); m.emission = Color(1, 1, 1); m.emission_energy_multiplier = 0.06   # the page reads in the dusk hall without glowing
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR; m.cull_mode = BaseMaterial3D.CULL_BACK
	quad.material_override = m
	_build_stand()
	_layout()

func _new_page(k: String) -> Control:
	match k:
		"control": var cp := ControlPanel.new(); return cp
		"hazop": return Ch9Hazop.new()
		"sop", "permit": return Ch9Cards.new()
		"reconcile": return Ch9Recon.new()
		"gantt": return Ch9Gantt.new()
		"career": return CareerBoard.new()
	return null

func set_view(d: Dictionary, ran := true) -> void:
	if page == null: return
	if page is Ch9Cards: (page as Ch9Cards).ran = ran
	page.call("set_view", d)

func _process(_dt: float) -> void:
	if page == null: return
	var s := Vector2(PX, _page_h())
	if s.y < 40.0: return
	if (s - _px).length() > 1.0: _layout()

## The page's size in pixels sets the quad (width w_m, height in proportion), the backing slab and the posts that hold it.
func _layout() -> void:
	if page == null: return
	var s := Vector2(PX, maxf(_page_h(), 120.0))
	_px = s
	vp.size = Vector2i(int(s.x), int(s.y))
	var h := w_m * s.y / s.x
	_qm.size = Vector2(w_m, h)
	var up := Vector3(0, cos(tilt), -sin(tilt)); var nrm := Vector3(0, sin(tilt), cos(tilt))
	var ctr := Vector3(0, base, 0) + up * (h * 0.5)
	quad.position = ctr + nrm * 0.012; quad.rotation = Vector3(-tilt, 0, 0)
	_slab.mesh = _slab_mesh(Vector3(w_m + 0.04, h + 0.04, 0.03)); _slab.position = ctr - nrm * 0.006; _slab.rotation = Vector3(-tilt, 0, 0)
	var top_y := ctr.y + up.y * h * 0.5
	match obj:
		"whiteboard", "cork":
			for i in _posts.size():
				var p: MeshInstance3D = _posts[i]; var sx := -1.0 if i == 0 else 1.0
				(p.mesh as BoxMesh).size = Vector3(0.06, top_y + 0.1, 0.06); p.position = Vector3(sx * (w_m * 0.5 + 0.02), (top_y + 0.1) * 0.5, -0.04)
		"recorder":
			var p0: MeshInstance3D = _posts[0]; (p0.mesh as BoxMesh).size = Vector3(w_m + 0.12, h + 0.14, 0.32); p0.position = Vector3(0, ctr.y, -0.17)   # the case
		_: pass

func _page_h() -> float:
	return page.size.y if page is Ch9Board else page.get_combined_minimum_size().y

func _slab_mesh(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = sz; return b

func _build_stand() -> void:
	var dark := gw._flat(Color(0.16, 0.17, 0.18), 0.4, 0.5)
	match obj:
		"whiteboard": dark = gw._flat(Color(0.62, 0.64, 0.66), 0.8, 0.35)
		"cork", "desk": dark = gw._flat(Color(0.3, 0.2, 0.12), 0.0, 0.7)
		"lectern": dark = gw._flat(Color(0.36, 0.23, 0.13), 0.0, 0.6)
	_slab = MeshInstance3D.new(); _slab.material_override = dark; add_child(_slab)
	var steel: Material = gw.M.get("steel_dull", gw._flat(Color(0.5, 0.52, 0.54), 0.5, 0.5))
	match obj:
		"whiteboard", "cork":   # two posts with feet
			for sx in [-1.0, 1.0]:
				var p := MeshInstance3D.new(); p.mesh = BoxMesh.new(); p.material_override = steel if obj == "whiteboard" else dark; add_child(p); _posts.append(p)
				gw._box(Vector3(0.08, 0.05, 0.7), Vector3(sx * (w_m * 0.5 + 0.02), 0.025, -0.04), steel if obj == "whiteboard" else dark, self)
			if obj == "cork": gw._box(Vector3(w_m + 0.5, 0.06, 0.3), Vector3(0, base + w_m * 1.2 + 0.2, -0.06), dark, self).visible = false   # (the page sets its own height)
		"recorder":   # the case on a post with a foot
			var c := MeshInstance3D.new(); c.mesh = BoxMesh.new(); c.material_override = gw._enamel(Color(0.56, 0.6, 0.56)); add_child(c); _posts.append(c)
			gw._box(Vector3(0.12, base - 0.1, 0.12), Vector3(0, (base - 0.1) * 0.5, -0.17), steel, self)
			gw._box(Vector3(0.6, 0.04, 0.6), Vector3(0, 0.02, -0.17), steel, self)
		"lectern":   # a post and a slanted top
			gw._box(Vector3(0.12, base, 0.12), Vector3(0, base * 0.5, -0.1), dark, self)
			gw._box(Vector3(0.7, 0.04, 0.6), Vector3(0, 0.02, -0.1), dark, self)
		"desk":   # a slanted drafting desk on four legs
			for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]:
				gw._box(Vector3(0.06, base, 0.06), Vector3(sx * (w_m * 0.5 - 0.05), base * 0.5, sz * 0.35 - 0.2), dark, self)
			gw._box(Vector3(w_m + 0.1, 0.05, 0.9), Vector3(0, base - 0.02, -0.2), dark, self)

## World-space corners of the object (for the hero camera's box).
func corners() -> Array:
	var out: Array = []
	var h := _qm.size.y if _qm != null else w_m
	var up := Vector3(0, cos(tilt), -sin(tilt))
	for sx in [-0.5, 0.5]:
		for t in [0.0, 1.0]:
			out.append(global_transform * (Vector3(sx * w_m, base, 0) + up * h * t))
	out.append(global_transform * Vector3(0, 0, 0))
	return out
