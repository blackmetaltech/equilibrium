class_name GenWorld
extends LabWorld
## Chapter 3 build levels (L10-L13) in the new look (docs/LOOK2.md, phase B, D-B4). The player draws the plant on the drafting table (the classic build view)
## and, once commissioned, it stands here in the process hall, generated from the engine's own flowsheet: one model per unit type, pipes on a rack, live state
## from the snapshot (outlet temperatures make converters and beds glow, cold beds stay dark, boilers raise steam, vents plume). Same contract as LabWorld.
const GRID := 1.35            ## m per flowsheet grid cell
const ORIGIN := Vector3(-14.0, 0, -9.0)
var plant: Node3D
var _sig := ""
var _out := {}                ## unit id -> outlet stream id
var _glow := {}               ## unit id -> {mat, light, kind}
var _steam := {}
var _kind := {}   ## steam id -> "boiler" (plume by the engine's steam kg/s) or "vent"
var _duty := {}   ## boiler id -> steam kg/s from the engine (the plume follows it)              ## unit id -> particles
var _preset := "wide"
var _cam_lid := ""          ## the level the camera last opened on
var _ctr := Vector3.ZERO   ## plant centre (m)
var _span := 4.0          ## plant extent (m)
var _stack_at := Vector3.ZERO   ## the flue analyser cabinet (the "stack" camera)
var _analyser := {}   ## stack id -> Label3D (the flue analyser screen)
var _types := {}              ## unit id -> type
var _tmax := {}               ## unit id -> sinter limit K (beds), 0 if none
var _tmin := {}               ## unit id -> light-off K, 0 if none
var _at := {}                 ## unit id -> floor position (m)
var _lid := ""                ## the level id (the hero camera and the exam props follow it)
var _hov: Label3D            ## the one screen-space label: only the hovered or selected unit gets it
var _board: HallBoards = null   ## 0.14: the board level's subject props and their live state (null on build levels)
var _lib: LibDressing = null    ## 11-29: a Chemical Library stage's own props, feed paint and hero (lib_dressing.gd); null elsewhere
var _feed_cols: Array = []      ## the paint of each feed rack, in unit order
var _port_at := Vector3.ZERO   ## L22: the inspection port's centre (QA camera 'port')
var _y_lo := 2.38             ## the two pipe levels on the rack and the rack's height (a board level keeps these; a build level lifts them to an overhead rack, 11-29 round 2)
var _y_hi := 3.28
var _rack_h := 2.2
var _sight := {}              ## the hero's line of sight {eye: Vector2, c: Vector2, r: float} (plan view): a pipe run must not cross it
var _rack_z := -11.0          ## the pipe rack's z: BEHIND the plant, so the front cameras never look through its beams
const LADDER := {"ladder": true, "ladder_ang": PI * 0.17, "manway_ang": PI * 0.5 + 0.12}   ## ladders and manways face the front cameras (+z, a little +x)

func _ready() -> void:
	_build_env(); _build_hall(); _build_outside()
	for l in get_children():   # 0.13 (Sigrid: "warm pools on the floor with no visible source"): the roof high-bays' specular glints on the damp floor; their fixtures are out of every build view
		if l is SpotLight3D and (l as SpotLight3D).position.y > 16.0:   # the shafts' feet glowed on the floor: flatter, wider, a little dimmer, no glint
			var hb := l as SpotLight3D; hb.light_specular = 0.1; hb.light_volumetric_fog_energy = 1.2; hb.spot_attenuation = 0.4; hb.spot_angle = 48.0; hb.light_energy = 4.5
		if l is MeshInstance3D and absf((l as MeshInstance3D).position.y - 16.38) < 0.05 and (l as MeshInstance3D).material_override is StandardMaterial3D:   # and their lenses: at 14x they mirrored in the damp floor as orange blobs (SSR)
			var lm := ((l as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D; lm.emission_energy_multiplier = 3.0; lm.emission = Color(1.0, 0.9, 0.75); (l as MeshInstance3D).material_override = lm
	if flare_light != null: flare_light.visible = false   # 0.13: the outside flare's light (range 160 m, shadowed) came through a window gap as an orange patch on the hall floor (Sigrid's "pool with no source"; found by hiding light groups)
	_hall_mood()
	floor_wet = 0.4   # a drier floor in the build hall: fewer mirror patches (set_quality applies it)
	cam = Camera3D.new(); cam.fov = 50.0; cam.near = 0.05; cam.far = 3000.0; add_child(cam)
	_fill = SpotLight3D.new(); _fill.name = "CamFill"; _fill.light_color = Color(1.0, 0.8, 0.62); _fill.light_energy = FILL_E; _fill.spot_range = 30.0; _fill.spot_angle = 40.0
	_fill.spot_attenuation = 1.0; _fill.spot_angle_attenuation = 1.2; _fill.light_specular = 0.15; _fill.light_volumetric_fog_energy = 0.0; _fill.shadow_enabled = false
	_fill.position = Vector3(0.4, 1.1, 0.6); _fill.rotation = Vector3(-0.1, 0.0, 0.0); cam.add_child(_fill)   # roll-out fix: rides with the lens (orbit and zoom too)
	plant = Node3D.new(); plant.name = "player_plant"; add_child(plant)
	_hov = Label3D.new(); _hov.name = "HoverTag"; _hov.font_size = 36; _hov.pixel_size = 0.0009; _hov.fixed_size = true; _hov.no_depth_test = true; _hov.render_priority = 10
	_hov.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _hov.modulate = Color(0.9, 0.95, 1.0, 0.95); _hov.outline_size = 12; _hov.outline_modulate = Color(0, 0, 0, 0.85); _hov.visible = false; add_child(_hov)
	set_camera("wide"); _snap_cam()
	if OS.get_environment("CB_FRAMETIME") == "1": _ft_start()

func setup(role_ids: Dictionary) -> void: ids = role_ids; rebuild()

## Hall look pass (12-05): the build hall after hours, like the L14 lab. Little ambient light, the dusk low through the glass, haze, and each unit a lit
## island under its own lamp (_unit_keys). The storage shelving along the glass wall goes: drums and gas bottles were the backdrop of every hero frame.
func _hall_mood() -> void:
	env.ambient_light_energy = 0.14
	if env.sky != null and env.sky.sky_material is PanoramaSkyMaterial: (env.sky.sky_material as PanoramaSkyMaterial).energy_multiplier = 0.1   # late dusk: the glass glows, it does not light the hall
	for g in get_children():   # the LED strip on the glass wall's head beam: at eye level it was a white line across the top of every frame
		if g is MeshInstance3D and absf((g as MeshInstance3D).position.y - 14.9) < 0.01 and absf((g as MeshInstance3D).position.z + 14.9) < 0.01 and (g as MeshInstance3D).material_override is StandardMaterial3D:
			var lm := ((g as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D; lm.emission_energy_multiplier = 0.06; (g as MeshInstance3D).material_override = lm
	for g in get_children():   # smoked glazing on the glass wall only (M.glass is also every gauge's cover): the plant outside is a dim shape, the lamps mirror in it
		if g is MeshInstance3D and (g as MeshInstance3D).material_override == M.glass and absf((g as MeshInstance3D).position.z + 15.2) < 0.05:
			var sg := (M.glass as ShaderMaterial).duplicate() as ShaderMaterial; sg.set_shader_parameter("tint", Color(0.07, 0.1, 0.16, 0.55)); (g as MeshInstance3D).material_override = sg
	env.tonemap_exposure = 1.45
	M.clad.set_shader_parameter("metallic", 0.3); M.clad.set_shader_parameter("rough", 0.5)   # jacketing reads as dull aluminium, not a mirror of the dark roof
	env.sdfgi_energy = 0.55
	env.volumetric_fog_density = 0.018; env.volumetric_fog_albedo = Color(0.74, 0.77, 0.82); env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_ambient_inject = 0.0; env.volumetric_fog_emission = Color(0.045, 0.036, 0.028); env.volumetric_fog_emission_energy = 1.0   # a faint warm haze: the dark is air, not void
	env.ssao_radius = 0.9; env.ssao_intensity = 2.8; env.ssao_detail = 0.6
	env.adjustment_contrast = 1.12; env.adjustment_saturation = 1.08
	env.glow_intensity = 0.7; env.glow_bloom = 0.08
	var st := get_node_or_null("Store")
	if st != null: remove_child(st); st.queue_free()
	for l in get_children():
		if l is DirectionalLight3D: (l as DirectionalLight3D).light_energy = 0.42; (l as DirectionalLight3D).light_volumetric_fog_energy = 2.6   # the low dusk sun: shafts through the glazing bars
		elif l is Light3D and l.has_meta("fill"): (l as Light3D).light_energy *= 0.22
		elif l is SpotLight3D and (l as SpotLight3D).position.y > 16.0: (l as SpotLight3D).light_energy = 0.9; (l as SpotLight3D).light_volumetric_fog_energy = 0.7   # the roof high-bays: faint shafts, not the light the plant is seen by
	for x in [-18.0, -6.0, 6.0, 18.0]:   # the cold counter-light: blue-grey dusk spilling in through the glazing, rimming the units' backs. Roll-out fix: no specular (at 0.5 it glinted toward the lens on the damp floor, the hard white-blue blobs of the board and library-result views)
		var cw := SpotLight3D.new(); cw.light_color = Color(0.55, 0.68, 0.92); cw.light_energy = 2.4; cw.spot_range = 22.0; cw.spot_angle = 55.0; cw.spot_attenuation = 0.6
		cw.light_specular = 0.04; cw.light_volumetric_fog_energy = 1.2; cw.shadow_enabled = false; cw.set_meta("fill", true); cw.set_meta("cold", true); cw.position = Vector3(x, 9.0, -14.6); add_child(cw); cw.look_at(Vector3(x, 0.0, -2.0), Vector3.UP)

func _pos(u: Dictionary) -> Vector3:
	var p: Dictionary = u.get("pos", {})
	return ORIGIN + Vector3(float(p.get("x", 0)) * GRID, float(u.get("lift", 0.0)), float(p.get("y", 0)) * GRID)   # 0.14: "lift" stands a board level's unit on a deck (L39's deaerator)

## Rebuild the plant when the flowsheet changes (units or pipes). Cheap: a few dozen meshes.
func rebuild() -> void:
	var p = app.b.q("plant") if app != null and app.b != null else null
	if not (p is Dictionary): return
	_lid = str(app.b.g.get("level", "")) if app != null and app.b != null else ""
	if DisplayScene.UNITS.has(_lid): p = board_plant(_lid)   # 0.14 (D-14-1): a board level's plant is display only (the engine carries a placeholder feed and tank)
	var sig := _lid + ";"
	for u in p.get("units", []): sig += "%s:%s:%s:%s:%s;" % [u.id, u.get("type", ""), str(u.get("pos", {})), str(u.get("catalystId", "")), str((u.get("params", {}) as Dictionary).get("W", "")) if u.get("params", {}) is Dictionary else ""]
	for s in p.get("streams", []): sig += "%s>%s;" % [s.get("from", {}).get("unit", ""), s.get("to", {}).get("unit", "")]
	if sig == _sig: return
	_sig = sig
	for c in plant.get_children(): c.queue_free()
	_feed_cols.clear(); _out.clear(); _glow.clear(); _analyser.clear(); _steam.clear(); _types.clear(); anchors.clear(); radius.clear(); _tmax.clear(); _tmin.clear(); _beds.clear(); _kettles.clear(); _bench = {}; _levels.clear(); _tub.clear(); _towers.clear(); _reliefs.clear(); _cstr.clear(); _lamps.clear()
	var at := {}
	var feeds := 0
	var tys: Array = []
	for u0 in p.get("units", []): tys.append(str(u0.get("type", "")))
	_loop = tys.has("compressor") and tys.has("mixer3") and (tys.has("flash") or tys.has("nh3_sep"))   # chapter 5: a recycle loop
	for u in p.get("units", []):
		var id := str(u.id); var ty := str(u.get("type", "")); var c := _pos(u)
		at[id] = c; _types[id] = ty
		var pr: Dictionary = u.get("params", {})
		_tmax[id] = float(pr.get("Tmax", 0.0)); _tmin[id] = float(pr.get("Tmin", 0.0))
		match ty:
			"stoich_reactor" when _lid == "L09": _calorimeter_bench(id, c)   # 0.13: the L09 exam is a bench of calorimeters, not a reactor
			"stack" when _lid == "L09": _lab_furnace(id, c)
			"feed": _feed(c, feeds, LibDressing.feed_color(_lid, feeds, Color(0, 0, 0, 0))); feeds += 1   # 11-29: a library stage paints each rack by its chemical
			"mixer", "mixer3": _mixer(c)
			"compressor": _recycle_compressor(c) if _loop else _compressor(c)
			"eq_reactor": _converter(id, c)
			"eq_bed": _bed(id, c)
			"boiler": _boiler(id, c)
			"nh3_sep": _separator(c)
			"product": _tank(c)
			"vent", "flare": _vent(id, c)
			"stack": _stack(id, c)
			"stoich_reactor": _vessel(c, 0.55, 1.5, _shader("steel", {"rough_base": 0.42, "metallic": 0.6, "blotch": 0.1}), plant, {"legs": true, "base": 0.6, "clad": true})   # the bench reactor (L01, L04), jacketed
			"burner": _burner(id, c)
			"splitter": _splitter(id, c)
			"cooler": _exchanger(c, 3.2, 0.42, M.enamel_green, true)    # 0.12 (chapter 2): CW cooler
			"hx": _exchanger(c, 5.2, 0.62, M.heat_paint, false)          # feed-effluent exchanger (L08)
			"heater": _heater(id, c)
			"gasifier": _gasifier(id, c)
			"co_burner": _burner(id, c)
			"packed_bed": _packed_bed(id, c, u)
			"batch": _kettle(id, c, u)
			"flash": _flash(id, c, u)
			"tubular": _tubular(id, c, u)
			"fermenter": _fermenter(id, c)
			"column": _column(id, c, u)
			"absorber": _absorber(id, c, false)
			"hno3_absorber": _absorber(id, c, true)
			"gauze_burner": _gauze_burner(id, c)
			"n2o_abater": _abater(c)
			"cstr": _cstr_unit(id, c)
			"relief": _relief(id, c)
			"interlock": _interlock(id, c)
			"sink": _sink(c)
			"reformer": _reformer(id, c)          # 0.14 (L28): the primary steam reformer
			"co2_removal": _co2_removal(id, c)    # 0.14 (L28): absorber and regenerator
			"methanator": _methanator(id, c)      # 0.14 (L28)
			"valve": _valve(c + Vector3(0, 0.9, 0), Vector3(1, 0, 0), 0.14, plant); _box(Vector3(0.5, 0.9, 0.4), c + Vector3(0, 0.45, 0), M.paint_grey, plant)   # 0.14: a control valve on a plinth (board levels)
			_: _box(Vector3(1.0, 1.0, 1.0), c + Vector3(0, 0.5, 0), M.steel_dull, plant)
		_plate(id, c, ty)
		_dress_unit(id, c, ty)
		anchors[id] = c + Vector3(0, _height(ty) * 0.6, 0); radius[id] = 1.0
	_at = at
	var minz := 1e9
	for id3 in at: minz = minf(minz, (at[id3] as Vector3).z)
	_rack_z = clampf(minz - 3.1, HALL_MIN.z + 1.1, HALL_MAX.z - 8.0) if not at.is_empty() else -11.0   # behind the plant (a converter's platform reaches 2 m back)
	if _lid == "L18":   # pass 2: the catalyst-screening rigs are bench work: they stand in a lab corner
		var kc := Vector3.ZERO; var kn := 0; var kz := 1e9
		for idk in at: if str(_types[idk]) == "cstr" or _kettles.has(idk): kc += at[idk]; kn += 1; kz = minf(kz, (at[idk] as Vector3).z)
		if kn > 0: kc /= float(kn); _lab_corner(Vector3(kc.x - 0.6, 0.0, kz - 0.4), 12.0)
	if _lid == "L04":   # the exam bridge: an inspector's stand and a sample bomb by the reactor
		for id4 in at: if str(_types[id4]) == "stoich_reactor": _exam_props(at[id4])
	_ctr = Vector3.ZERO; _span = 4.0
	if not at.is_empty():   # the cameras frame the plant the player drew, wherever it sits on the grid
		var lo := Vector3(1e9, 0, 1e9); var hi := Vector3(-1e9, 0, -1e9)
		for id2 in at: var v: Vector3 = at[id2]; lo = Vector3(minf(lo.x, v.x), 0, minf(lo.z, v.z)); hi = Vector3(maxf(hi.x, v.x), 0, maxf(hi.z, v.z))
		_ctr = (lo + hi) * 0.5; _span = maxf(hi.x - lo.x, hi.z - lo.z) + 4.0
	var is_board := DisplayScene.UNITS.has(_lid)
	_y_lo = 2.38 if is_board else 3.18; _y_hi = 3.28 if is_board else 4.08; _rack_h = 2.2 if is_board else 3.0   # 11-29 (Sigrid): a build level's pipes ride an overhead rack at 3-4 m
	if not is_board: _board = null   # a stale board from the last level must not pick this level's hero
	_sight = {} if is_board or at.is_empty() else _hero_sight()
	var rk := {}   # 0.14 (L28): the recycle compressor is the one fed from the purge splitter or the separator; the syngas compressor of the Works is not
	for s0 in p.get("streams", []):
		var f0 := str(s0.get("from", {}).get("unit", "")); var t0 := str(s0.get("to", {}).get("unit", ""))
		if str(_types.get(t0, "")) == "compressor" and str(_types.get(f0, "")) in ["splitter", "flash", "nh3_sep"]: rk[t0] = true
	var k := 0
	for s in p.get("streams", []):
		var fu := str(s.get("from", {}).get("unit", "")); var tu := str(s.get("to", {}).get("unit", ""))
		if not at.has(fu) or not at.has(tu): continue
		if not _out.has(fu): _out[fu] = str(s.id)
		if _lid == "L09" and (str(_types[fu]) in ["stoich_reactor", "stack"] or str(_types[tu]) in ["stoich_reactor", "stack"]): continue   # 0.13: the bench has its own tubing; a rack pipe rose out of the bomb cabinet
		var a: Vector3 = at[fu]; var b: Vector3 = at[tu]
		var recyc: bool = _loop and ((rk.has(fu) or rk.has(tu)) if not rk.is_empty() else (str(_types.get(fu, "")) == "compressor" or str(_types.get(tu, "")) == "compressor"))
		var y := _y_lo if k % 2 == 0 else _y_hi   # phase C: every run lies on one of the rack's two levels
		var zr := _rack_z
		var pts: Array = [] if is_board or recyc else _direct_run(a, b, DIRECT_Y[k % 2], [fu, tu])   # hall look 3: a run goes straight from unit to unit where it can
		var on_rack := pts.is_empty()
		if not on_rack: y = (pts[1] as Vector3).y
		for ep in [[a, 0.6], [b, -0.6]]:   # look pass: each riser's foot turns into its unit through a flanged nozzle (it stood in the air beside it)
			var uc: Vector3 = ep[0]; var sx: float = ep[1]
			var ft := uc + Vector3(sx, 0.9, 0)
			_sph(0.092, ft, M.steel_dull, plant); _seg(ft, uc + Vector3(sx * 0.35, 0.9, 0), 0.09, M.steel_dull, plant); _flange(uc + Vector3(sx * 0.62, 0.9, 0) - Vector3(signf(sx) * 0.12, 0, 0), Vector3(signf(sx), 0, 0), 0.09, plant)
		if on_rack:
			var xa := _corridor(a.x + 0.6, a.z, zr, y, [fu, tu]); var xb := _corridor(b.x - 0.6, b.z, zr, y, [fu, tu])   # 0.14: a run to the rack goes round the units in its way, never through them
			pts = [a + Vector3(0.6, 0.9, 0), a + Vector3(0.6, y, 0)]
			if absf(xa - (a.x + 0.6)) > 0.01: pts.append(Vector3(xa, y, a.z))
			pts.append_array([Vector3(xa, y, zr), Vector3(xb, y, zr)])
			if absf(xb - (b.x - 0.6)) > 0.01: pts.append(Vector3(xb, y, b.z))
			pts.append_array([Vector3(b.x - 0.6, y, b.z), b + Vector3(-0.6, 0.9, 0)])
		if OS.get_environment("CB_CAMDBG") == "1": print("PIPEDBG %s>%s %s %s" % [fu, tu, "rack" if on_rack else "direct", str(pts)])
		_pipe(pts, 0.09 if not recyc else 0.13, (M.clad if k % 2 == 0 else M.steel_dull) if not recyc else _loop_paint(), plant, true)
		if recyc:   # chapter 5: the recycle line is the loop's own colour, with flow arrows stencilled along its rack run
			var a0: Vector3 = pts[2]; var a1: Vector3 = pts[3]; var dd := (a1 - a0)
			for q in 3: if dd.length() > 1.0: var cone := _cyl(0.0, 0.28, a0 + dd * (0.25 + 0.25 * q) + Vector3(0, 0.2, 0), _flat(Color(0.78, 0.74, 0.66), 0.0, 0.5), plant, 0.12, 12); cone.look_at(cone.position + dd.normalized(), Vector3.UP); cone.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
		for qi in pts.size() - 1:   # a run longer than 3 m that is not on the rack is carried on T-posts every 4 m, never left hanging in the air
			var q0: Vector3 = pts[qi]; var q1: Vector3 = pts[qi + 1]
			if absf(q0.y - y) < 0.01 and absf(q1.y - y) < 0.01 and q0.distance_to(q1) > 3.0 and absf(q0.z - zr) > 0.5 and absf(q1.z - zr) > 0.5: _tposts(q0, q1, y)
		if on_rack and absf(b.x - a.x) > 2.2: _valve(Vector3((a.x + b.x) * 0.5, y, zr), Vector3(signf(b.x - a.x), 0, 0), 0.09, plant)   # a block valve on each line
		elif not on_rack:   # a direct run: the block valve sits on its longest level leg, near the upstream unit (the leg's middle put its wheel in the frame's corner)
			var li := 1; var ll := 0.0
			for qi in range(1, pts.size() - 2): if (pts[qi] as Vector3).distance_to(pts[qi + 1]) > ll: ll = (pts[qi] as Vector3).distance_to(pts[qi + 1]); li = qi
			if ll > 2.2: _valve((pts[li] as Vector3).lerp(pts[li + 1], 0.3), ((pts[li + 1] as Vector3) - (pts[li] as Vector3)).normalized(), 0.09, plant)
		k += 1
	# pipe rack posts along the main run
	if at.size() > 1:   # phase C: a two-level pipe rack under the pipe runs, spanning the plant only
		var x0 := 1e9; var x1 := -1e9
		for id2 in at: x0 = minf(x0, (at[id2] as Vector3).x); x1 = maxf(x1, (at[id2] as Vector3).x)
		_rack(Vector3(x0 + 0.6, 0, _rack_z), Vector3(x1 - 0.6, 0, _rack_z), _rack_h, plant, 4.0)
	if not is_board and not at.is_empty() and _lid != "L09" and _rich(): _back_clutter()   # set dressing: the GPU tiers only
	var hb := 0
	for id5 in at:   # warm high-bay spots over the converters and beds, so the row is lit from above and not only glowing
		if str(_types[id5]) in ["eq_bed", "eq_reactor"] and hb < 3:
			var hc: Vector3 = at[id5]; hb += 1
			var hs := SpotLight3D.new(); hs.light_color = Color(1.0, 0.82, 0.6); hs.light_energy = 20.0 if tier != "compat" else 2.5; hs.spot_range = 17.0; hs.spot_angle = 26.0; hs.light_specular = 0.0
			hs.position = Vector3(hc.x + 1.5, 12.5, hc.z + 5.5); plant.add_child(hs); hs.look_at(hc + Vector3(0, 3.5, 0), Vector3.UP); hs.spot_angle = 16.0; hs.light_energy *= 0.6   # 0.13: aimed at the shell from the front, so its pool lands on the vessel and behind it, not on bare floor beside it (Sigrid's L10-L12 "pool with no source")
			_cyl(0.4, 0.2, Vector3(hc.x, 12.6, hc.z + 0.6), M.paint_grey, plant, 0.3); _cyl(0.34, 0.02, Vector3(hc.x, 12.49, hc.z + 0.6), _flat(Color(0.8, 0.8, 0.8), 0, 0.3, Color(1.0, 0.85, 0.65), 3.0), plant)
	_board = null
	if DisplayScene.UNITS.has(_lid): _board = HallBoards.new(); _board.build(self, _lid)   # 0.14: each board level's subject (gauges, sensors, cards, blinds, meters, crane, pump legs)
	var has_tub := false
	for id6 in _types: if str(_types[id6]) == "tubular": has_tub = true
	if _lid == "L22" and not has_tub and _types.values().has("heater"): _reactor_pad(_pad_at())   # the checklist still needs the reactor: show where it goes
	if _lid == "L22": _hall_props()   # 11-29: the floor in front of the plant is dressed (Sigrid)
	_lib = null
	if _lid.begins_with("LIB_"): _lib = LibDressing.new(); _lib.build(self, _lid)   # 11-29: each library stage stands as its own plant (lib_dressing.gd)
	_unit_keys()
	print("LOOK2 gen: %d units, %d pipes" % [at.size(), k])
	if _lid != _cam_lid:   # pass 3: a board level opens on its hero (its subject left of the worksheet), not on the wide hall where it stood small and far (L29-L33)
		_cam_lid = _lid
		if _board != null and _preset == "wide" and (_lid in ["L29", "L30", "L31", "L32", "L33"] or _board.obj_on()): _preset = "plant"   # the loop-tuning jobs (their subject is one small vessel); look 3 round 2: every board level whose worksheet stands in the hall opens on the two together
	set_camera(_preset)   # re-frame the new plant

## 11-29 (Sigrid, L22 wide): the empty floor in front of the plant is a working hall's floor: pallets and totes along the walkways, a spill pallet of drums, a pallet jack,
## bollards at the rack corners, a trench drain, oil stains. A prop that would stand in a unit's footprint (or a walkway pipe's corridor) is skipped.
const ROOF_Y := 18.05   ## the build hall's roof underside (lab_world.gd: the cladding box at 18.2, 0.3 thick)
## 11-29 (Sigrid round 2: "no smoke or plume inside the hall"): a vent or stack leaves the hall through the roof. A duct runs from `from` up to the roof with clamp rings every
## 3 m and a flashing collar where it goes through; the rain cap and the plume are above the roof. Returns where the plume starts (just above the roof).
func _roof_vent(from: Vector3, r: float) -> Vector3:
	var h := ROOF_Y + 0.25 - from.y
	if h < 0.5: return Vector3(from.x, ROOF_Y + 0.6, from.z)
	_cyl(r, h, Vector3(from.x, from.y + h * 0.5, from.z), M.steel_dull, plant, -1.0, 20)
	var y := from.y + 2.0
	while y < ROOF_Y - 1.0: _torus(r + 0.012, 0.016, Vector3(from.x, y, from.z), M.galv, plant); y += 3.0
	_cyl(r * 1.9, 0.28, Vector3(from.x, ROOF_Y - 0.1, from.z), M.paint_grey, plant, r * 1.15, 20)   # the roof flashing collar
	_cyl(r * 1.55, 0.05, Vector3(from.x, ROOF_Y + 0.3, from.z), M.steel_dull, plant, -1.0, 20)   # the rain cap, on the roof's outside
	return Vector3(from.x, ROOF_Y + 0.6, from.z)

func _free(p: Vector3, pad: float) -> bool:
	for id in _at:
		var e := _ext(str(_types[id])); var c: Vector3 = _at[id]
		if p.x > c.x + float(e[0]) - pad and p.x < c.x + float(e[1]) + pad and p.z > c.z + float(e[2]) - pad and p.z < c.z + float(e[3]) + pad: return false
	return true

func _pallet(p: Vector3, yaw: float, parent: Node, plastic := false) -> Node3D:
	var n := Node3D.new(); n.position = p; n.rotation.y = yaw; parent.add_child(n)
	var wood: Material = _flat(Color(0.34, 0.25, 0.16) if not plastic else Color(0.16, 0.2, 0.34), 0.0, 0.85)
	for sx in [-0.5, 0.0, 0.5]: _box(Vector3(0.1, 0.1, 0.8), Vector3(sx, 0.05, 0), wood, n)   # stringers
	for k in 5: _box(Vector3(1.2, 0.022, 0.1), Vector3(0, 0.111, -0.34 + k * 0.17), wood, n)   # top boards
	for k in 3: _box(Vector3(1.2, 0.022, 0.12), Vector3(0, 0.011, -0.34 + k * 0.34), wood, n)   # bottom boards
	return n

func _ibc(p: Vector3, yaw: float, parent: Node, liquid := true) -> void:
	var n := _pallet(p, yaw, parent, true)
	var tank := StandardMaterial3D.new(); tank.albedo_color = Color(0.82, 0.86, 0.88, 0.5) if liquid else Color(0.82, 0.84, 0.84, 0.35); tank.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tank.roughness = 0.3
	_box(Vector3(1.0, 1.0, 0.98), Vector3(0, 0.67, 0), tank, n)
	if liquid: _box(Vector3(0.96, 0.62, 0.94), Vector3(0, 0.5, 0), _flat(Color(0.7, 0.6, 0.3, 1.0), 0.0, 0.3), n)   # the fill, a pale amber liquid
	var cage := _flat(Color(0.62, 0.64, 0.66), 0.85, 0.4)
	for k in 6: var y := 0.17 + k * 0.2; _box(Vector3(1.2, 0.014, 0.014), Vector3(0, y, 0.55), cage, n); _box(Vector3(1.2, 0.014, 0.014), Vector3(0, y, -0.55), cage, n); _box(Vector3(0.014, 0.014, 1.1), Vector3(0.55, y, 0), cage, n); _box(Vector3(0.014, 0.014, 1.1), Vector3(-0.55, y, 0), cage, n)
	for k in 7: var x := -0.5 + k * 0.167; _box(Vector3(0.014, 1.05, 0.014), Vector3(x, 0.66, 0.55), cage, n); _box(Vector3(0.014, 1.05, 0.014), Vector3(x, 0.66, -0.55), cage, n)
	_cyl(0.08, 0.06, Vector3(0.2, 1.2, 0.2), _flat(Color(0.1, 0.1, 0.12), 0.0, 0.7), n); _cyl(0.05, 0.14, Vector3(0.0, 0.2, 0.58), M.steel_dull, n)   # the fill cap and the outlet valve

func _pallet_jack(p: Vector3, yaw: float, parent: Node) -> void:
	var n := Node3D.new(); n.position = p; n.rotation.y = yaw; parent.add_child(n)
	var red := _paint(Color(0.62, 0.1, 0.07))
	for sz in [-0.26, 0.26]: _box(Vector3(1.1, 0.06, 0.16), Vector3(0.0, 0.07, sz), red, n)   # the forks
	_box(Vector3(0.3, 0.2, 0.7), Vector3(-0.6, 0.18, 0), red, n)   # the pump housing
	_seg(Vector3(-0.6, 0.25, 0), Vector3(-1.0, 1.0, 0), 0.02, M.steel_dull, n); _seg(Vector3(-1.0, 1.0, -0.1), Vector3(-1.0, 1.0, 0.1), 0.018, M.black, n)   # the tiller and its grip
	for sz in [-0.26, 0.26]: _cyl(0.04, 0.06, Vector3(0.5, 0.04, sz), M.black, n).rotation_degrees.x = 90

func _bollard(p: Vector3, parent: Node) -> void:
	_cyl(0.11, 1.0, p + Vector3(0, 0.5, 0), _flat(Color(0.78, 0.6, 0.1), 0.1, 0.5), parent, -1.0, 16)
	_cyl(0.112, 0.12, p + Vector3(0, 0.7, 0), M.black, parent, -1.0, 16)
	_cyl(0.16, 0.02, p + Vector3(0, 0.01, 0), M.steel_dull, parent, -1.0, 16)

func _grate(a: Vector3, b: Vector3, w: float, parent: Node) -> void:
	var L := a.distance_to(b); var mid := (a + b) * 0.5; var d := (b - a).normalized()
	var n := Node3D.new(); n.position = mid + Vector3(0, 0.004, 0); n.rotation.y = atan2(-d.z, d.x); parent.add_child(n)
	_box(Vector3(L, 0.012, w + 0.08), Vector3.ZERO, M.steel_dull, n)   # the frame
	_box(Vector3(L - 0.04, 0.014, w - 0.04), Vector3(0, 0.001, 0), _flat(Color(0.02, 0.02, 0.025), 0.0, 0.9), n)   # the dark trench
	for k in int(L / 0.05): _box(Vector3(0.012, 0.018, w - 0.05), Vector3(-L * 0.5 + 0.05 + k * 0.05, 0.006, 0), M.steel_dull, n)   # the bars

var _stain_tex: Texture2D
func _stain(p: Vector3, size: float, parent: Node, seed_i: int) -> void:   # a dark oil stain: a decal (Forward+ and Mobile only; the low tier has no decals)
	if not _rich(): return
	if _stain_tex == null:
		var nz := FastNoiseLite.new(); nz.frequency = 0.035; nz.fractal_octaves = 4; nz.seed = 11
		var img := nz.get_image(128, 128); img.convert(Image.FORMAT_RGBA8)
		for y in 128: for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var v := img.get_pixel(x, y).r
			var a := clampf((1.0 - d - 0.25 + (v - 0.5) * 0.9) * 2.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.03, 0.025, 0.02, a * 0.85))
		_stain_tex = ImageTexture.create_from_image(img)
	var dc := Decal.new(); dc.size = Vector3(size, 1.0, size); dc.texture_albedo = _stain_tex; dc.position = p + Vector3(0, 0.3, 0); dc.rotation.y = float(seed_i) * 1.7; dc.cull_mask = 1
	parent.add_child(dc)

func _hall_props() -> void:
	var pr := Node3D.new(); pr.name = "FloorProps"; plant.add_child(pr)
	var rk := _rack_z
	var x0 := 1e9; var x1 := -1e9
	for id in _at: x0 = minf(x0, (_at[id] as Vector3).x); x1 = maxf(x1, (_at[id] as Vector3).x)
	for q in [[x0 + 0.6, rk + 0.7], [x1 - 0.6, rk + 0.7], [x0 + 0.6, rk - 0.7], [x1 - 0.6, rk - 0.7], [(x0 + x1) * 0.5, rk + 0.7]]:   # bollards at the rack's corners and its middle
		_bollard(Vector3(q[0], 0, q[1]), pr)
	var spots := [   # [kind, x, z, yaw]
		["ibc", -17.5, 1.0, 0.1], ["ibc", -16.3, 1.1, -0.05], ["ibc", -15.1, 0.9, 0.12], ["pallet_boxes", -12.4, 2.4, 0.2], ["pallet_boxes", -11.1, 2.6, -0.1],
		["spill", -8.0, 6.4, 0.0], ["jack", -6.0, 7.6, 0.6], ["pallet_empty", -4.6, 8.4, 0.3], ["pallet_stack", -4.6, 8.4, 0.3],
		["ibc", 3.0, 3.6, 0.05], ["ibc", 4.2, 3.7, -0.1], ["pallet_boxes", 7.0, 4.2, 0.15], ["crates", 9.2, 5.4, 0.3],
		["spill", 12.5, 5.8, 0.1], ["truck", 15.5, 3.0, -0.6], ["sign", -1.5, 7.0, 0.4], ["sign", 6.0, 1.6, -0.5],
		["ibc", -19.5, 6.0, 0.3], ["pallet_boxes", -14.0, 8.8, 0.0], ["crates", -11.0, 9.6, 0.5], ["jack", 8.0, 9.4, -0.8], ["pallet_boxes", 10.5, 9.0, 0.2]]
	var n := 0
	for s in spots:
		var p := Vector3(float(s[1]), 0.0, float(s[2])); var yaw := float(s[3])
		if not _free(p, 1.4): continue
		match str(s[0]):
			"ibc": _ibc(p, yaw, pr, n % 2 == 0)
			"pallet_boxes":
				_pallet(p, yaw, pr)
				for k in 2:
					for j in 2:
						var bx := Kit.prop("cardboard_box_01", pr, p + Basis(Vector3.UP, yaw) * Vector3(-0.28 + j * 0.56, 0.0, 0.0), 0.42, yaw + j * 0.2)
						if bx != null: bx.position.y = 0.122 + k * 0.42
			"pallet_empty": _pallet(p, yaw, pr)
			"pallet_stack": for k in 3: _pallet(p + Vector3(0.0, 0.133 * (k + 1), 0.0), yaw + k * 0.1, pr)
			"spill":
				_box(Vector3(1.4, 0.16, 1.4), p + Vector3(0, 0.08, 0), _flat(Color(0.72, 0.58, 0.08), 0.1, 0.6), pr)   # a yellow sump pallet
				_box(Vector3(1.28, 0.06, 1.28), p + Vector3(0, 0.17, 0), _flat(Color(0.06, 0.06, 0.07), 0.2, 0.6), pr)
				for k in 4: Kit.prop("barrel_03", pr, p + Vector3(-0.32 + (k % 2) * 0.64, 0.18, -0.32 + (k / 2) * 0.64), 0.88, k * 0.9)
			"jack": _pallet_jack(p, yaw, pr)
			"crates":
				for k in 3: Kit.prop("plastic_crate_01", pr, p + Vector3(0.0, 0.0 + k * 0.3, 0.0), 0.3, yaw + k * 0.15)
				Kit.prop("plastic_crate_03", pr, p + Vector3(0.6, 0, 0.2), 0.3, yaw)
			"truck": Kit.prop("hand_truck", pr, p, 1.2, yaw)
			"sign": Kit.prop("WetFloorSign_01", pr, p, 0.62, yaw)
		n += 1
	_grate(Vector3(-20.0, 0, 3.0), Vector3(15.0, 0, 3.0), 0.3, pr)   # a trench drain along the walkway in front of the plant
	_grate(Vector3(-6.5, 0, 3.0), Vector3(-6.5, 0, 9.5), 0.3, pr)
	for q in [[-3.2, 4.5], [10.3, 2.4], [-8.6, -4.6], [6.25, -5.0], [-9.0, 1.0], [4.0, 6.0], [-1.0, 1.4], [12.0, -3.0]]: _stain(Vector3(q[0], 0.0, q[1]), 1.6 + fmod(abs(q[0]), 1.4), pr, n); n += 1

## 11-29 (Sigrid, L22 open): before the reactor is placed, the pad where it goes: an empty plinth with its anchor bolts, two capped pipe stubs, and a translucent cyan
## outline of the reactor and its drum (a plan drawing, not a machine). It is drawn only while the level's checklist still needs the tubular reactor.
func _pad_at() -> Vector3:
	var h := Vector3.ZERO; var k := Vector3.ZERO; var hh := false; var kk := false
	for id in _types:
		if str(_types[id]) == "heater": h = _at[id]; hh = true
		elif str(_types[id]) == "cooler": k = _at[id]; kk = true
	if not (hh and kk): return Vector3(_ctr.x, 0, _ctr.z)
	var x := (h.x + k.x) * 0.5
	return Vector3(ORIGIN.x + roundf((x - ORIGIN.x) / GRID) * GRID, 0.0, h.z)

func _holo_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled;\nuniform vec3 col : source_color = vec3(0.25, 0.85, 1.0);\nvarying vec3 lp;\nvoid vertex() { lp = VERTEX; }\nvoid fragment() {\n\tfloat f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);\n\tfloat ln = smoothstep(0.95, 1.0, abs(sin(lp.y * 11.0))) * 0.3;\n\tfloat sc = 0.5 + 0.5 * sin(TIME * 1.4 + lp.y * 2.0);\n\tALBEDO = col * (0.35 + f * 1.1 + ln + sc * 0.12);\n\tALPHA = clamp(0.07 + f * 0.6 + ln * 0.45 + sc * 0.03, 0.0, 0.9);\n}\n"
	var m := ShaderMaterial.new(); m.shader = sh; return m

func _reactor_pad(c: Vector3) -> void:
	var pad := Node3D.new(); pad.name = "ReactorPad"; plant.add_child(pad)
	_plinth(c, 1.75, 0.3, 12, 1.2)
	var zn := _flat(Color(0.5, 0.5, 0.52), 0.85, 0.4)
	for sx in [-1.0, 1.0]:   # the capped stubs: the inlet from the heater on the left, the outlet to the cooler on the right
		var p := c + Vector3(sx * 2.3, 0.0, 0.0)
		_seg(p + Vector3(0, 0.0, 0), p + Vector3(0, 0.95, 0), 0.09, M.steel_dull, plant); _flange(p + Vector3(0, 0.95, 0), Vector3.UP, 0.09, plant)
		_cyl(0.17, 0.04, p + Vector3(0, 1.0, 0), M.steel_dull, plant, -1.0, 20)
		_cyl(0.2, 0.04, p + Vector3(0, 0.02, 0), M.steel_dull, plant, -1.0, 20)
	# 11-29 (Sigrid round 2): the ghost is a drafting-table drawing, not a sci-fi hologram: a faint wash for the fill, ink outlines (an inverted hull), chain-dotted centre lines
	# and dimension lines drawn on the plinth. No halo, no rings, no stripes.
	var ink := ShaderMaterial.new(); var ish := Shader.new()
	ish.code = "shader_type spatial;\nrender_mode unshaded, blend_mix, cull_front, depth_draw_never;\nuniform vec4 ink : source_color = vec4(0.14, 0.24, 0.62, 1.0);\nvoid vertex() { VERTEX += NORMAL * 0.03; }\nvoid fragment() { ALBEDO = ink.rgb; ALPHA = ink.a; }\n"
	ink.shader = ish; ink.render_priority = 1   # drawn after the wash: the wash's depth hides the hull's back faces inside the silhouette, leaving only the outline
	var fill := StandardMaterial3D.new(); fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fill.albedo_color = Color(0.62, 0.72, 0.9, 0.09); fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fill.cull_mode = BaseMaterial3D.CULL_DISABLED; fill.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS; fill.render_priority = 0
	var line := StandardMaterial3D.new(); line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; line.albedo_color = Color(0.82, 0.88, 1.0)
	var gh := Node3D.new(); gh.name = "Ghost"; plant.add_child(gh)
	_cyl(1.0, 5.0, c + Vector3(0, 3.5, 0), fill, gh, -1.0, 40)
	_dished(1.0, c + Vector3(0, 6.0, 0), fill, gh, true); _dished(1.0, c + Vector3(0, 1.0, 0), fill, gh, false)
	_cyl(0.98, 1.0, c + Vector3(0, 0.5, 0), fill, gh, -1.0, 40)   # the skirt
	var dn := _cyl(0.55, 3.2, c + Vector3(0, 8.4, 0), fill, gh, -1.0, 36); dn.rotation_degrees.z = 90
	for sg in [-1.0, 1.0]:
		var hd := Node3D.new(); hd.position = c + Vector3(sg * 1.6, 8.4, 0); hd.rotation_degrees.z = -90.0 * sg; gh.add_child(hd); _dished(0.55, Vector3.ZERO, fill, hd, true)
	for rp in [Vector2(-0.8, 0.3), Vector2(-0.3, -0.3), Vector2(0.3, 0.3), Vector2(0.8, -0.3)]: _seg(c + Vector3(rp.x, 6.3, rp.y), c + Vector3(rp.x, 7.9, rp.y), 0.08, fill, gh, 10)
	for sx in [-1.0, 1.0]: _seg(c + Vector3(sx * 1.45, 7.9, -0.4), c + Vector3(sx * 1.45, 2.7, -0.4), 0.1, fill, gh, 10)
	for mi in gh.find_children("*", "MeshInstance3D", true, false):   # the ink outline: the same mesh, inflated, back faces only
		var m0 := mi as MeshInstance3D; var o := MeshInstance3D.new(); o.mesh = m0.mesh; o.material_override = ink; o.transform = m0.transform; m0.get_parent().add_child(o)
	var dash := func(a2: Vector3, b2: Vector3, t: float) -> void:   # a chain-dotted line (long dash, gap, dot, gap) of rods t m thick, along one axis
		var L := a2.distance_to(b2); var dd := (b2 - a2) / L; var pos := 0.0; var long := true
		while pos < L:
			var seglen := minf(0.5 if long else 0.1, L - pos)
			var mid := a2 + dd * (pos + seglen * 0.5)
			var sz := Vector3(t + absf(dd.x) * seglen, t + absf(dd.y) * seglen, t + absf(dd.z) * seglen)
			_box(sz, mid, line, gh)
			pos += seglen + 0.1; long = not long
	var solid := func(a2: Vector3, b2: Vector3, t: float) -> void:
		var mid := (a2 + b2) * 0.5; var dd := (b2 - a2)
		_box(Vector3(t + absf(dd.x), t + absf(dd.y), t + absf(dd.z)), mid, line, gh)
	var arrow := func(tip: Vector3, dir: Vector3, side: Vector3) -> void:   # an arrowhead: two short strokes back from the tip
		for sg2 in [-1.0, 1.0]:
			var back: Vector3 = (-dir * 0.16 + side * sg2 * 0.045)
			_seg(tip, tip + back, 0.008, line, gh, 4)
	dash.call(c + Vector3(0, 0.3, 0), c + Vector3(0, 9.4, 0), 0.012)          # the vessel's axis, past the drum
	dash.call(c + Vector3(-1.6, 8.4, 0), c + Vector3(1.6, 8.4, 0), 0.012)        # the drum's axis
	dash.call(c + Vector3(-1.7, 0.31, 0), c + Vector3(1.7, 0.31, 0), 0.012)      # the centre lines on the plinth
	dash.call(c + Vector3(0, 0.31, -1.7), c + Vector3(0, 0.31, 1.7), 0.012)
	solid.call(c + Vector3(-1.0, 0.31, 1.3), c + Vector3(1.0, 0.31, 1.3), 0.012)   # the diameter dimension on the plinth, with its extension lines and arrowheads
	solid.call(c + Vector3(-1.0, 0.31, 0.5), c + Vector3(-1.0, 0.31, 1.45), 0.008); solid.call(c + Vector3(1.0, 0.31, 0.5), c + Vector3(1.0, 0.31, 1.45), 0.008)
	arrow.call(c + Vector3(-1.0, 0.31, 1.3), Vector3(-1, 0, 0), Vector3(0, 0, 1)); arrow.call(c + Vector3(1.0, 0.31, 1.3), Vector3(1, 0, 0), Vector3(0, 0, 1))
	solid.call(c + Vector3(2.7, 0.3, 0), c + Vector3(2.7, 9.0, 0), 0.012)             # the height dimension beside the vessel
	solid.call(c + Vector3(1.2, 0.3, 0), c + Vector3(2.85, 0.3, 0), 0.008); solid.call(c + Vector3(1.7, 9.0, 0), c + Vector3(2.85, 9.0, 0), 0.008)
	arrow.call(c + Vector3(2.7, 0.3, 0), Vector3(0, -1, 0), Vector3(1, 0, 0)); arrow.call(c + Vector3(2.7, 9.0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0))

## Phase D (art pass): a unit's name is a small stamped plate on its skirt, leg or saddle (a plate and a Label3D that is part of the world, facing front), not a
## billboard floating over it; the screen-space label is _hov, for the hovered or selected unit only.
func _plate_at(ty: String) -> Array:   # [x, y, z, half-width of a tie bar between legs (0 = none)] from the unit's floor centre; the unit's front is +z
	match ty:
		"eq_reactor": return [0.0, 0.55, 0.985, 0.0]
		"gasifier": return [0.0, 0.7, 0.835, 0.0]
		"eq_bed": return [0.0, 0.42, 0.54, 0.54]
		"stoich_reactor": return [0.0, 0.38, 0.33, 0.33]
		"product": return [0.0, 0.4, 0.72, 0.72]
		"nh3_sep": return [0.0, 0.5, 0.59, 0.0]
		"burner", "co_burner": return [0.5, 0.78, 0.93, 0.0]
		"heater": return [0.0, 0.5, 0.9, 1.1]
		"tubular": return [0.0, 0.62, 0.985, 0.0]
		"boiler": return [0.0, 0.62, 0.53, 0.0]
		"compressor": return [-0.8, 0.12, 0.605, 0.0]
		"mixer", "mixer3": return [0.0, 0.62, 0.29, 0.0]
		"feed": return [0.0, 0.05, 0.455, 0.0]
		"stack": return [0.0, 0.4, 0.74, 0.0]
		"vent", "flare": return [0.0, 0.15, 0.46, 0.0]
		"hx": return [0.0, 0.94, 0.45, 0.0]
		"cooler": return [0.0, 0.88, 0.31, 0.0]
		"splitter": return [0.0, 0.45, 0.0, 0.7]
		"batch": return [0.0, 0.55, 0.652, 0.0]
	return [0.0, 0.4, 0.5, 0.0]

func _plate(id: String, c: Vector3, ty: String) -> void:
	var o := _plate_at(ty)
	if ty == "packed_bed" and _beds.has(id): o = [0.0, 0.5, float(_beds[id].r) * 0.98 + 0.004, 0.0]   # on the skirt, under the window
	if _lid == "L09" and ty == "stoich_reactor": o = [0.6, 0.82, 0.556, 0.0]   # on the bench's front edge
	if _lid == "L09" and ty == "stack": o = [0.0, 1.0, 0.03, 0.0]
	var p := c + Vector3(o[0], o[1], o[2])
	if float(o[3]) > 0.0: _box(Vector3(float(o[3]) * 2.0 + 0.1, 0.05, 0.02), p + Vector3(0, -0.02, -0.004), M.paint_grey, plant)   # a tie bar between the legs carries the plate
	_box(Vector3(0.34, 0.13, 0.012), p + Vector3(0, 0, 0.006), _flat(Color(0.74, 0.75, 0.76), 0.85, 0.35), plant)   # the stamped plate
	var l := Label3D.new(); l.text = id; l.font = load("res://ui/fonts/Archivo-Variable.ttf"); l.font_size = 40; l.pixel_size = 0.0016; l.outline_size = 0; l.shaded = true; l.double_sided = false
	l.modulate = Color(0.08, 0.09, 0.1); l.position = p + Vector3(0, 0, 0.0128); plant.add_child(l)

## Hall look pass: what every unit gets. A dark contact shadow on the floor at its foot, and a local instrument post beside it (a pressure gauge and a
## status lamp: amber at design, green while it runs, red when it is the unit that failed; set in _lamps_live).
var _lamps := {}   ## unit id -> StandardMaterial3D of its status lamp lens
var _ao_mat: StandardMaterial3D
const NO_POST := ["sink", "valve", "interlock", "splitter"]
func _dress_unit(id: String, c: Vector3, ty: String) -> void:
	var e := _ext(ty)
	var rr := maxf(maxf(-float(e[0]), float(e[1])), maxf(-float(e[2]), float(e[3])))
	if _ao_mat == null:
		var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0.78)); g.set_color(1, Color(0, 0, 0, 0)); g.add_point(0.45, Color(0, 0, 0, 0.55)); g.add_point(0.8, Color(0, 0, 0, 0.12))   # alpha, not a multiply: the GL renderer drew the multiply as a black square
		var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 128; gt.height = 128
		_ao_mat = StandardMaterial3D.new(); _ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _ao_mat.albedo_texture = gt
		_ao_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE * (rr * 2.0 + 1.4)
	var ao := _mi(pm, c + Vector3(0, 0.012, 0), _ao_mat, plant); ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ty in NO_POST or (_lid == "L09" and ty in ["stoich_reactor", "stack"]) or (not _rich() and ty in ["feed", "mixer", "mixer3"]): return
	var p := c + Vector3(float(e[1]) * 0.35, 0.0, float(e[3]) + 0.5)   # in front of the unit, a little right (the pipe riser stands at +0.6 x on the unit's centre line)
	_box(Vector3(0.24, 0.02, 0.24), p + Vector3(0, 0.01, 0), M.steel_dull, plant)
	_seg(p, p + Vector3(0, 1.45, 0), 0.03, M.paint_grey, plant, 10)
	var jb := _enamel(Color(0.3, 0.34, 0.33))
	_box(Vector3(0.2, 0.24, 0.12), p + Vector3(0, 1.2, 0.07), jb, plant)   # the junction box
	_cyl(0.062, 0.03, p + Vector3(0, 1.24, 0.145), M.steel_dull, plant, -1.0, 16).rotation_degrees.x = 90   # the lamp bezel
	_box(Vector3(0.15, 0.012, 0.07), p + Vector3(0, 1.31, 0.18), M.steel_dull, plant)   # its hood
	var lens := StandardMaterial3D.new(); lens.albedo_color = Color(0.3, 0.2, 0.05); lens.emission_enabled = true; lens.emission = Color(1.0, 0.62, 0.12); lens.emission_energy_multiplier = 2.5; lens.roughness = 0.2
	_sph(0.05, p + Vector3(0, 1.24, 0.165), lens, plant)
	_lamps[id] = lens
	_cyl(0.012, 0.3, p + Vector3(0, 1.5, 0.0), M.steel_dull, plant, -1.0, 8)   # the gauge siphon
	var gm := _gauge(p + Vector3(0, 1.68, 0.0), Vector3(0, 0, 1), plant, 0.35 + 0.3 * float(absi(id.hash()) % 7) / 7.0, 0.085)
	gm.set_shader_parameter("face", Color(0.95, 0.93, 0.86)); gm.set_shader_parameter("lit", 0.55 if _rich() else 0.3)   # a backlit dial: it reads in the dark hall
	gauge_mats.erase(gm)
func _lamps_live(running: bool) -> void:
	for id in _lamps:
		var m := _lamps[id] as StandardMaterial3D
		var col := Color(1.0, 0.55, 0.08); var en := 1.4
		if id == _fail_id: col = Color(1.0, 0.08, 0.04); en = 2.6
		elif running: col = Color(0.12, 1.0, 0.3); en = 1.8
		m.emission = col; m.emission_energy_multiplier = en; m.albedo_color = col * 0.3

## Look pass: the strip between the pipe rack and the glazing is a working hall's back wall, in shadow: small tanks on legs, drum clusters and a
## valve manifold, seen as dark shapes against the dusk behind every eye-level hero frame. Nothing stands in a unit's footprint.
func _back_clutter() -> void:
	var x0 := 1e9; var x1 := -1e9
	for id in _at: x0 = minf(x0, (_at[id] as Vector3).x); x1 = maxf(x1, (_at[id] as Vector3).x)
	var z := -13.55; var k := 0
	var tank := _coat(Color(0.34, 0.4, 0.38), 0.4, 0.7)
	var x := x0 - 4.0
	while x < x1 + 4.0:
		var p := Vector3(x, 0, z)
		var col := absf(fposmod(x + 3.0, 6.0) - 3.0) < 0.9   # a crane column every 6 m
		if not col and _free(p, 0.8) and p.x > HALL_MIN.x + 0.8 and p.x < HALL_MAX.x - 0.8:
			match k % 3:
				0:
					_vessel(p, 0.5, 1.6, tank, plant, {"legs": true, "base": 0.5})
				1:
					for j in 3: Kit.prop("barrel_03", plant, p + Vector3(-0.62 + j * 0.62, 0, (j % 2) * 0.12), 0.88, j * 0.8 + x)
				2:
					_seg(p + Vector3(-1.1, 1.1, 0.1), p + Vector3(1.1, 1.1, 0.1), 0.08, M.steel_dull, plant)
					for sx in [-0.9, 0.9]: _seg(p + Vector3(sx, 0, 0.1), p + Vector3(sx, 1.05, 0.1), 0.04, M.paint_grey, plant, 8)
					for vx in [-0.5, 0.0, 0.5]: _valve(p + Vector3(vx, 1.1, 0.1), Vector3(1, 0, 0), 0.07, plant, Color(0.3, 0.32, 0.3)); _seg(p + Vector3(vx, 1.1, 0.1), p + Vector3(vx, 0.15, 0.1), 0.05, M.steel_dull, plant)
			k += 1
		x += 3.3

## Each unit's key light: a pendant lamp (a rod from the roof, an enamel shade with a lit lens) hung over the unit a little to its front, its warm spot
## on the unit. The hero's is shadowed on the GPU tiers. Converters and beds keep the warm spots of rebuild().
const NO_KEY := ["sink", "valve", "interlock", "eq_reactor", "eq_bed"]
func _unit_keys() -> void:
	if _fill != null: _fill.visible = _rich()   # the low tier has its flat ambient and CompatFill (lab_world.gd); a hidden light costs nothing on GL
	if _at.is_empty(): return
	var hero: Array = []
	if _board == null and _lid != "L09": hero = _pick_hero().get("ids", [])
	var keyed: Array = hero if _lid != "L09" or _board != null or not _rich() else _pick_hero().get("ids", [])   # L09: the bench gets the key, not a pendant in the lab corner (GPU tiers: the low tier had no light for it and gets none)
	var shade := _enamel(Color(0.3, 0.38, 0.33))
	var lensm := _flat(Color(1, 0.9, 0.7), 0.0, 0.4, Color(1.0, 0.7, 0.4), 2.2)
	var bulb := _flat(Color(1, 0.95, 0.85), 0.0, 0.3, Color(1.0, 0.85, 0.6), 9.0)
	var rod: Material = M.black
	var nsh := 0
	_key = null
	var klo := Vector3(1e9, 1e9, 1e9); var khi := -klo
	for hid in keyed:   # roll-out fix (L22 black and blue, L10 unlit, L03 a dark drum end): the hero's key comes from the lens side, not from straight above
		if not _at.has(hid): continue
		var hc: Vector3 = _at[hid]; var he := _ext(str(_types[hid]))
		klo = Vector3(minf(klo.x, hc.x + float(he[0])), 0.0, minf(klo.z, hc.z + float(he[2]))); khi = Vector3(maxf(khi.x, hc.x + float(he[1])), maxf(khi.y, float(he[4])), maxf(khi.z, hc.z + float(he[3])))
	if _board != null and _rich():   # a board level (L29-L39, Career): its subject's box (hall_boards.gd) gets the same warm key (GPU tiers: no new light on the low tier)
		var bh: Dictionary = _board.hero(self, _lid)
		if bh.has("box"): klo = (bh.box as Array)[0]; khi = (bh.box as Array)[1]
	if klo.x < khi.x and _rich():   # the GPU tiers: on the low tier the key from the front touched more pixels than the overhead lamp it replaced (L22 low +1.5 ms GPU), so there the hero keeps its lamp
		_key_c = (klo + khi) * 0.5; _key_r = maxf((khi - klo).length() * 0.5, 1.0)
		_key = SpotLight3D.new(); _key.name = "HeroKey"; _key.light_color = Color(1.0, 0.8, 0.58); _key.spot_attenuation = 0.7; _key.spot_angle_attenuation = 1.4
		_key.light_specular = 0.25; _key.light_volumetric_fog_energy = 1.0; _key.light_size = 0.35   # a soft-edged shadow: the manway's was a hard black blade across the shell
		_key.shadow_enabled = tier in ["ultra", "high"]; if _key.shadow_enabled: nsh += 1
		plant.add_child(_key)
	for id in _at:
		var ty := str(_types[id])
		if ty in NO_KEY: continue
		var c: Vector3 = _at[id]; var e := _ext(ty); var top := float(e[4])
		var rr := maxf(maxf(-float(e[0]), float(e[1])), maxf(-float(e[2]), float(e[3])))
		var small := ty in ["feed", "mixer", "mixer3", "splitter"]
		var ly := clampf(top + (2.2 if not small else 2.6), 4.2, 14.5)
		var is_hero := hero.has(id)
		if is_hero: ly = clampf(top + 1.6, 4.0, 14.5)
		var lp := c + (Vector3(0.0, ly, minf(rr * 0.5 + 0.6, 1.6)) if not is_hero else Vector3(0.0, ly, rr + 2.0))   # the hero's lamp hangs in front and to the right: the side the camera stands
		_seg(lp + Vector3(0, 0.3, 0), Vector3(lp.x, ROOF_Y, lp.z), 0.012, rod, plant, 6)
		_cyl(0.42, 0.3, lp + Vector3(0, 0.15, 0), shade, plant, 0.12, 24)   # the shade, wide end down
		_cyl(0.36, 0.01, lp + Vector3(0, 0.06, 0), lensm, plant, -1.0, 24)   # the reflector, recessed in the shade
		_sph(0.09, lp + Vector3(0, 0.05, 0), bulb, plant)
		_cyl(0.43, 0.025, lp + Vector3(0, 0.0, 0), M.steel_dull, plant, -1.0, 24)   # the rolled rim
		if not is_hero and not _rich(): continue   # the low tier: the fixture only (each spot is another light pass on GL)
		var sp := SpotLight3D.new(); sp.light_color = Color(1.0, 0.8, 0.58)
		sp.light_energy = (12.0 if _rich() else 10.0) if is_hero else (5.0 if small else 9.0)   # GPU tiers: the hero's lamp is its top light, the key is _key; the low tier as before (20 x 0.5)
		sp.spot_range = ly + 4.0; sp.spot_attenuation = 0.7; sp.spot_angle_attenuation = 1.6
		sp.spot_angle = clampf(rad_to_deg(atan((rr + 1.2) / ly)) + 4.0, 16.0, 44.0)
		sp.light_specular = 0.6; sp.light_volumetric_fog_energy = 3.0 if is_hero else 2.0
		sp.shadow_enabled = tier == "ultra" and nsh < 3 and not is_hero   # the hero's shadow comes from its key
		if sp.shadow_enabled: nsh += 1
		sp.position = lp - Vector3(0, 0.05, 0); plant.add_child(sp)
		sp.look_at(c + Vector3(0, top * 0.4, 0), Vector3.UP if absf(lp.z - c.z) > 0.05 else Vector3.FORWARD)

## Roll-out fix (L03, L12, L17, L21, L24: the units nearest the lens were black cut-outs): a dim warm fill carried by the camera, a little above and behind the
## lens. It falls off with distance, so the near units read as forms and the far hall stays dark; it puts nothing in the haze.
const FILL_E := 1.6
var _fill: SpotLight3D = null
var _key: SpotLight3D = null   ## the hero's key light (_unit_keys), set on the lens side by _aim_key
var _key_c := Vector3.ZERO      ## the hero's box centre (m) and half-diagonal
var _key_r := 1.0
const KEY_E := 5.0              ## the key's light at the hero, in energy at 1 m (the energy grows with the distance to keep it)
## The hero's key: 38 degrees round from the lens and 34 degrees up, so the faces the camera sees are lit and the shadow falls to one side.
## Set with each framing (set_camera), not while the player orbits.
func _aim_key() -> void:
	if _key == null or not is_instance_valid(_key) or not _key.is_inside_tree(): return
	var fl := lens_eye() - _key_c; fl.y = 0.0
	fl = (fl.normalized() if fl.length() > 0.1 else Vector3(0, 0, 1)).rotated(Vector3.UP, deg_to_rad(38.0))
	var dd := clampf(_key_r * 1.8 + 3.0, 5.0, 13.0)
	var p := _key_c + (fl * cos(0.6) + Vector3.UP * sin(0.6)) * dd
	p = Vector3(clampf(p.x, HALL_MIN.x + 0.5, HALL_MAX.x - 0.5), minf(p.y, ROOF_Y - 1.5), clampf(p.z, HALL_MIN.z + 0.5, HALL_MAX.z - 0.5))
	_key.global_position = p; _key.look_at(_key_c, Vector3.UP)
	dd = p.distance_to(_key_c)
	_key.spot_range = dd + _key_r + 1.0   # just past the hero's far side: a longer reach only lights floor and costs on the low tier
	_key.spot_angle = clampf(rad_to_deg(atan(_key_r * 1.15 / dd)) + 3.0, 12.0, 60.0)
	_key.light_energy = KEY_E * pow(dd, 0.7) * (1.0 if _rich() else 0.6)

## The hovered unit's name (or the selected one's) as a screen-space label; nothing else in the hall is a billboard.
func _hover_id() -> String:
	if app == null or cam == null or not visible: return ""
	var pw = app.get("plant_world")
	if pw != null and str(pw.get("selected_id")) != "" and _at.has(str(pw.get("selected_id"))): return str(pw.get("selected_id"))
	var vp := get_viewport()
	if vp == null or vp.gui_get_hovered_control() != null: return ""
	var hv := pick(vp.get_mouse_position())
	return hv if _at.has(hv) else ""

func _height(ty: String) -> float:
	match ty:
		"reformer": return 9.0
		"co2_removal": return 9.5
		"methanator": return 4.6
		"packed_bed": return 3.6
		"batch": return 2.3
		"column": return 12.0
		"fermenter": return 7.0
		"tubular": return 10.9
		"cstr": return 5.0
		"relief": return 2.7
		"absorber": return 9.0
		"hno3_absorber": return 12.5
		"gauze_burner": return 3.7
		"flash": return 4.6
		"interlock": return 1.6
		"sink": return 0.3
		"n2o_abater": return 2.4
		"splitter": return 1.6
		"cooler": return 2.0
		"hx": return 2.6
		"heater": return 8.8
		"gasifier": return 6.2
		"co_burner": return 2.6
		"eq_reactor": return 7.0
		"eq_bed": return 3.4
		"compressor": return 1.6
		"boiler": return 2.6
		"nh3_sep": return 4.2
		"product": return 3.4
		"vent", "flare": return 6.0
		"stack": return 9.4
		"burner": return 2.5
		"stoich_reactor": return 2.9
		"feed": return 1.8
	return 1.2

## 0.14: the x of a clear corridor for a pipe run from (x, z0) to the rack at z1 at height y: the nearest offset whose path crosses no other unit's footprint
## (a unit lower than the run does not block it). Falls back to x when nothing within 5 m is clear.
func _corridor(x: float, z0: float, z1: float, y: float, skip: Array) -> float:
	var lo := minf(z0, z1); var hi := maxf(z0, z1)
	var fallback := NAN
	for off in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 2.8, -2.8, 3.6, -3.6, 4.5, -4.5, 5.4, -5.4, 6.5, -6.5, 8.0, -8.0]:
		var xc := x + float(off); var clear := true
		for id in _at:
			if skip.has(id): continue
			var e := _ext(str(_types[id])); var u: Vector3 = _at[id]
			if float(e[4]) < y - 0.3: continue
			if xc > u.x + float(e[0]) - 0.35 and xc < u.x + float(e[1]) + 0.35 and hi > u.z + float(e[2]) - 0.2 and lo < u.z + float(e[3]) + 0.2: clear = false; break
		if clear and _crosses_sight(xc, lo, hi):   # clear of the units but in front of the hero: take it only if nothing better turns up
			if is_nan(fallback): fallback = xc
			continue
		if clear: return xc
	return x if is_nan(fallback) else fallback

## Hall look attempt 3 (art director, L01 mid: "no pipe visibly connects one vessel to the next"): a stream runs from A's outlet nozzle straight to B's
## inlet nozzle at height y, about the height of a bench unit, so the flowsheet's order reads from the floor. Empty (the run goes by the rack, as before)
## when B does not stand downstream in x (a recycle runs back), when a leg would pass through another unit taller than the run, or when a leg would
## stand in front of the hero in the hero view.
const DIRECT_Y := [2.25, 2.6]
func _direct_run(a: Vector3, b: Vector3, y: float, skip: Array) -> Array:
	var xa := a.x + 0.6; var xb := b.x - 0.6
	if xb < xa + 0.4: return []
	var routes: Array = []
	if absf(a.z - b.z) < 0.05: routes.append([Vector3(xa, y, a.z), Vector3(xb, y, b.z)])
	else:
		routes.append([Vector3(xa, y, a.z), Vector3(xb, y, a.z), Vector3(xb, y, b.z)])   # along x, then into B along z
		routes.append([Vector3(xa, y, a.z), Vector3(xa, y, b.z), Vector3(xb, y, b.z)])   # out of A along z, then along x
	if not _sight.is_empty() and skip.size() == 2:   # a dog-leg behind both units, on the side away from the hero lens: a line that would pass by the lens runs there
		var ea := _ext(str(_types.get(skip[0], ""))); var eb := _ext(str(_types.get(skip[1], "")))
		var back := -1.0 if float((_sight.eye as Vector2).y) > (a.z + b.z) * 0.5 else 1.0
		var zb := (minf(a.z + float(ea[2]), b.z + float(eb[2])) - 0.7) if back < 0.0 else (maxf(a.z + float(ea[3]), b.z + float(eb[3])) + 0.7)
		routes.append([Vector3(xa, y, a.z), Vector3(xa, y, zb), Vector3(xb, y, zb), Vector3(xb, y, b.z)])
	for r in routes:
		var ok := true
		for i in (r as Array).size() - 1:
			if not _leg_clear(r[i], r[i + 1], y, skip, [Vector2(xa, a.z), Vector2(xb, b.z)]): ok = false; break
		if ok: return [a + Vector3(0.6, 0.9, 0)] + r + [b + Vector3(-0.6, 0.9, 0)]
	return []

func _leg_clear(p: Vector3, q: Vector3, y: float, skip: Array, risers: Array) -> bool:
	var lo := Vector2(minf(p.x, q.x), minf(p.z, q.z)); var hi := Vector2(maxf(p.x, q.x), maxf(p.z, q.z))
	for id in _at:
		if skip.has(id): continue
		var e := _ext(str(_types[id])); var u: Vector3 = _at[id]
		if float(e[4]) < y - 0.3: continue   # a unit lower than the run does not block it
		if hi.x > u.x + float(e[0]) - 0.35 and lo.x < u.x + float(e[1]) + 0.35 and hi.y > u.z + float(e[2]) - 0.2 and lo.y < u.z + float(e[3]) + 0.2: return false
	var n := maxi(1, int(p.distance_to(q) / 0.5))
	for i in n + 1:
		var f := float(i) / float(n)
		var pp := Vector2(lerpf(p.x, q.x, f), lerpf(p.z, q.z, f)); var at_riser := false
		for rs in risers: if pp.distance_to(rs) < 0.6: at_riser = true   # the risers stand at the nozzles whatever the route (the rack's too)
		if _before_hero(pp, at_riser): return false
	return true

## Does a point (plan) stand between the hero view's lens and the hero, inside the hero's silhouette? An angular test: a pipe beside the hero, or
## leaving it toward the lens's side, is in the frame but not in front of the hero.
func _before_hero(p: Vector2, at_riser := false) -> bool:
	if _sight.is_empty(): return false
	var eye: Vector2 = _sight.eye; var c: Vector2 = _sight.c; var rh := maxf(float(_sight.r) - 0.8, 0.4)
	if p.distance_to(eye) < 3.5 and not at_riser: return true   # a line passing by the lens fills a corner of the frame (attempt 3, first try: the valve wheel over the top right)
	var d := c - eye; var L := d.length()
	if L < 0.5: return false
	if p.distance_to(c) < rh + 1.5: return false   # the hero's own nozzle and the first metres of its line belong to the hero
	var q := p - eye; var f := q.dot(d) / L
	if f < 0.3 or f > L - rh: return false
	return atan2(absf(q.cross(d)) / L, f) < atan(rh / L) + 0.05

## The hero's line of sight in plan: where the hero view's lens stands and the footprint it looks at (hero ids or the board box), from the same framing the camera uses.
func _hero_sight() -> Dictionary:
	var h := _pick_hero(); var lo := Vector3(1e9, 0, 1e9); var hi := Vector3(-1e9, 0, -1e9)
	if h.has("box"):
		var bx: Array = h.box; lo = Vector3(bx[0].x, 0, bx[0].z); hi = Vector3(bx[1].x, 0, bx[1].z)
	else:
		for id in h.ids:
			if not _at.has(id): continue
			var c: Vector3 = _at[id]; var e := _ext(str(_types[id]))
			lo = Vector3(minf(lo.x, c.x + e[0]), 0, minf(lo.z, c.z + e[2])); hi = Vector3(maxf(hi.x, c.x + e[1]), 0, maxf(hi.z, c.z + e[3]))
	if lo.x > hi.x: return {}
	_frame_hero()
	var dir := Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1)
	var eye := t_focus + dir * t_dist
	return {"eye": Vector2(eye.x, eye.z), "c": Vector2((lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5), "r": maxf(hi.x - lo.x, hi.z - lo.z) * 0.5 + 0.8}

## Does a run along z at x = xc (from z0 to z1) stand between the hero view's lens and the hero?
func _crosses_sight(xc: float, z0: float, z1: float) -> bool:
	if _sight.is_empty(): return false
	var eye: Vector2 = _sight.eye; var c: Vector2 = _sight.c; var r: float = _sight.r
	var d := c - eye; var L2 := d.length_squared()
	if L2 < 1e-4: return false
	var n := maxi(2, int(absf(z1 - z0) / 0.5))
	for i in n + 1:
		var q := Vector2(xc, z0 + (z1 - z0) * float(i) / float(n)) - eye
		var t := q.dot(d) / L2
		if t > 0.0 and t < 1.0 and absf(q.cross(d)) / sqrt(L2) < r + 1.0: return true
	return false

## T-posts under a long pipe run a to b at height y: a column with a base plate and a cross arm under the pipe, one every ~4 m.
func _tposts(a: Vector3, b: Vector3, y: float) -> void:
	var L := a.distance_to(b); var d := (b - a) / L
	var n := maxi(1, int(round(L / 4.0)))
	for i in n:
		var q := a + d * (L * (float(i) + 0.5) / float(n))
		_ibeam(Vector3(q.x, 0.03, q.z), Vector3(q.x, y - 0.2, q.z), 0.2, 0.2, 0.018, M.oxide, plant, Vector3(0, 0, 1))
		_box(Vector3(0.4, 0.03, 0.4), Vector3(q.x, 0.015, q.z), M.oxide, plant)
		for bx in [-0.15, 0.15]: for bz in [-0.15, 0.15]: _cyl(0.02, 0.025, Vector3(q.x + bx, 0.043, q.z + bz), M.black, plant, -1.0, 8)
		var side := Vector3(-d.z, 0, d.x)
		_ibeam(q - side * 0.5 + Vector3(0, y - 0.19, 0), q + side * 0.5 + Vector3(0, y - 0.19, 0), 0.16, 0.1, 0.012, M.galv, plant)

## 0.14 (D-14-1): the display plant of a board level, in the engine's plant format, from DisplayScene.UNITS: the classic scene's types mapped to the hall's
## models; consecutive units joined by a pipe (the Career joins only the units of one plant).
const BOARD_TYPE := {"converter": "eq_reactor"}
## Hall positions (tiles) that differ from the classic scene: the Career's four plants in a tight 2x2, so the hero view holds all four inside the hall's walls.
const BOARD_POS := {"CAREER": [[3, 0], [5, 0], [7, 0], [11, 0], [13, 0], [3, 5], [5, 5], [7, 5], [11, 5], [13, 5], [15, 5]]}
const BOARD_LINKS := {"L31": [["H2", "M-103"], ["N2", "M-103"], ["M-103", "T-104"]]}   ## a scene whose pipes are not a chain (L31: two feeds into the mixer)
static func board_plant(lid: String) -> Dictionary:
	var units: Array = []; var streams: Array = []; var seen := {}
	var prev := ""; var prev_tag := ""
	for e in DisplayScene.UNITS[lid]:
		var tag := str(e[4]); var id := tag
		if lid == "CAREER" or seen.has(id):
			seen[tag] = int(seen.get(tag, 0)) + 1; id = "%s-%d" % [tag, int(seen[tag])]
		else: seen[id] = 1
		var ty: String = BOARD_TYPE.get(str(e[0]), str(e[0]))
		if lid == "L39" and ty == "compressor": ty = "pump"   # L39's pump is drawn by hall_boards.gd (a placeholder box stands in the units block)
		var tp: Array = BOARD_POS[lid][units.size()] if BOARD_POS.has(lid) else [e[1], e[2]]
		units.append({"id": id, "type": ty, "pos": {"x": tp[0], "y": tp[1]}, "params": {}, "lift": HallBoards.DECK_H if (lid == "L39" and ty == "flash") else 0.0})
		if prev != "" and (lid != "CAREER" or tag == prev_tag) and not BOARD_LINKS.has(lid): streams.append({"id": "S%d" % streams.size(), "from": {"unit": prev}, "to": {"unit": id}})
		prev = id; prev_tag = tag
	for ln in BOARD_LINKS.get(lid, []): streams.append({"id": "S%d" % streams.size(), "from": {"unit": ln[0]}, "to": {"unit": ln[1]}})
	return {"units": units, "streams": streams}

# ---- models -------------------------------------------------------------------------------------------------------------------------------------
func _feed(c: Vector3, i: int, col := Color(0, 0, 0, 0)) -> void:   # col: the chemical's paint (a library stage); alpha 0 = the rack's default by index
	var cols := [Color(0.25, 0.45, 0.32), Color(0.62, 0.62, 0.6), Color(0.6, 0.2, 0.15), Color(0.2, 0.3, 0.55)]
	var pc: Color = col if col.a > 0.0 else cols[i % cols.size()]
	_feed_cols.append(pc)
	var m := _paint(pc)
	for k in 6:
		var p := c + Vector3((k % 3) * 0.32 - 0.32, 0, (k / 3) * 0.32 - 0.16)
		_cyl(0.13, 1.5, p + Vector3(0, 0.75, 0), m, plant); _sph(0.13, p + Vector3(0, 1.5, 0), m, plant, true); _cyl(0.04, 0.12, p + Vector3(0, 1.68, 0), M.brass, plant)
	_seg(c + Vector3(-0.5, 1.8, 0), c + Vector3(0.6, 1.8, 0), 0.04, M.brass, plant)
	_box(Vector3(1.3, 0.1, 0.9), c + Vector3(0, 0.05, 0), M.plate, plant)

func _mixer(c: Vector3) -> void:
	var pm := _paint(Color(0.55, 0.56, 0.56))
	var cy := _cyl(0.4, 1.6, c + Vector3(0, 0.9, 0), pm, plant); cy.rotation_degrees.z = 90
	for x in [-0.8, 0.8]: _sph(0.4, c + Vector3(x, 0.9, 0), pm, plant)
	for x in [-0.5, 0.5]: _box(Vector3(0.12, 0.7, 0.6), c + Vector3(x, 0.35, 0), M.yellow, plant)

func _compressor(c: Vector3) -> void: _skid(c, 0.72, false)

## 0.14 (Sigrid: "the same toy compressor": a beige box plinth, a yellow cube and green rings): a machine train on a skid. A grout pad, a dark painted steel
## baseplate of two channel rails with cross members and bolt heads, a horizontally split barrel casing on pedestals with its split-flange bolts, a coupling
## guard, and a finned TEFC motor with a fan cowl and a terminal box. k scales it (the chapter 5 recycle machine is the big one, k = 1).
func _skid(c: Vector3, k: float, loop: bool) -> void:
	var base := _coat(Color(0.16, 0.17, 0.18), 0.25, 0.35, 0.6, 0.2)
	var grout := _flat(Color(0.42, 0.41, 0.39), 0.0, 0.92)
	_box(Vector3(4.9, 0.18, 2.1) * Vector3(k, 1, k), c + Vector3(0, 0.09, 0), grout, plant)   # grout pad
	for sz in [-0.85, 0.85]:   # channel rails (web and flanges)
		_box(Vector3(4.6 * k, 0.32, 0.05), c + Vector3(0, 0.34, sz * k), base, plant)
		for fy in [0.19, 0.49]: _box(Vector3(4.6 * k, 0.03, 0.2 * k), c + Vector3(0, fy, sz * k - signf(sz) * 0.08 * k), base, plant)
	for xi in 5: _box(Vector3(0.12, 0.26, 1.7 * k), c + Vector3((-2.1 + 1.05 * xi) * k, 0.33, 0), base, plant)   # cross members
	var bolt := _flat(Color(0.3, 0.3, 0.31), 0.85, 0.45)
	for xi in 10: for sz in [-0.95, 0.95]: _cyl(0.025, 0.05, c + Vector3((-2.2 + 0.49 * xi) * k, 0.52, sz * k), bolt, plant, -1.0, 8)
	_box(Vector3(4.6 * k, 0.04, 1.8 * k), c + Vector3(0, 0.505, 0), _flat(Color(0.2, 0.21, 0.22), 0.5, 0.7), plant)   # deck plate
	var casing := _coat(Color(0.27, 0.34, 0.41), 0.2, 0.25, 0.5, 0.25)
	var r := 0.7 * k; var cy := 0.52 + r + 0.28 * k
	for px in [-1.75, -0.05]: _box(Vector3(0.3 * k, cy - 0.52, 0.9 * k), c + Vector3(px * k, (cy + 0.52) * 0.5 - 0.1, 0), base, plant)   # pedestals
	var cs := _cyl(r, 1.8 * k, c + Vector3(-0.9 * k, cy, 0), casing, plant, -1.0, 40); cs.rotation_degrees.z = 90
	_box(Vector3(1.8 * k, 0.06, r * 2.08), c + Vector3(-0.9 * k, cy, 0), casing, plant)   # the horizontal split flange
	for xi in 9: for sz in [-1.0, 1.0]: _cyl(0.022, 0.07, c + Vector3((-1.7 + 0.2 * xi) * k, cy + 0.04, sz * r * 1.0), bolt, plant, -1.0, 8)
	for sx in [-1.8, 0.0]: var fl := _cyl(r * 1.12, 0.1, c + Vector3(sx * k, cy, 0), M.steel_dull, plant, -1.0, 40); fl.rotation_degrees.z = 90   # end covers
	for nx in [-1.4, -0.4]:   # suction and discharge nozzles up
		_seg(c + Vector3(nx * k, cy + r * 0.8, 0), c + Vector3(nx * k, cy + r + 0.55 * k, 0), 0.19 * k, _loop_paint() if loop else M.steel_dull, plant); _flange(c + Vector3(nx * k, cy + r + 0.55 * k, 0), Vector3.UP, 0.19 * k, plant)
	var guard := _coat(Color(0.74, 0.58, 0.14), 0.15, 0.2, 0.55, 0.1)
	var gd := _cyl(0.3 * k, 0.75 * k, c + Vector3(0.45 * k, cy - 0.05 * k, 0), guard, plant, -1.0, 24); gd.rotation_degrees.z = 90   # coupling guard
	_box(Vector3(0.75 * k, 0.03, 0.64 * k), c + Vector3(0.45 * k, cy - 0.33 * k, 0), guard, plant)
	var motor := _coat(Color(0.2, 0.3, 0.27), 0.18, 0.2, 0.5, 0.2)
	var mr := 0.58 * k; var mx := 1.55 * k
	var mo := _cyl(mr, 1.3 * k, c + Vector3(mx, cy - 0.05 * k, 0), motor, plant, -1.0, 36); mo.rotation_degrees.z = 90
	for f in 16:   # cooling fins along the frame
		var a := TAU * float(f) / 16.0
		var fin := _box(Vector3(1.2 * k, 0.03, 0.08 * k), c + Vector3(mx, cy - 0.05 * k + sin(a) * (mr + 0.03 * k), cos(a) * (mr + 0.03 * k)), motor, plant); fin.rotation.x = -a
	var cowl := _cyl(mr * 1.02, 0.3 * k, c + Vector3(mx + 0.78 * k, cy - 0.05 * k, 0), _flat(Color(0.12, 0.13, 0.13), 0.6, 0.55), plant, -1.0, 36); cowl.rotation_degrees.z = 90   # fan cowl
	_box(Vector3(0.36 * k, 0.26 * k, 0.32 * k), c + Vector3(mx - 0.1 * k, cy + mr + 0.1 * k, 0), motor, plant)   # terminal box
	for sz in [-0.5, 0.5]: _box(Vector3(1.0 * k, cy - mr - 0.5, 0.16 * k), c + Vector3(mx, (cy - mr + 0.52) * 0.5 - 0.02, sz * k), base, plant)   # motor feet

## The band you read the unit's temperature on. Cold it is bare steel (it was near-black: a hole in the shell), hot it is a blackbody (see _blackbody).
func _glowmat(window := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.1, 0.11) if window else Color(0.5, 0.52, 0.55); m.metallic = 0.55; m.roughness = 0.42 if not window else 0.25
	m.emission_enabled = true; m.emission = Color(1.0, 0.4, 0.1); m.emission_energy_multiplier = 0.0
	return m

## Blackbody glow of a steel surface at T (K): invisible below ~450 C, dull red at 450 C to orange at 650 C; the emission energy is capped at 1.5 so it never blows to white.
func _blackbody(T: float) -> Array:   # [colour, emission energy]
	var t := clampf((T - 273.15 - 450.0) / 200.0, 0.0, 1.0)
	if T <= 0.0 or T - 273.15 <= 450.0: return [Color(0.55, 0.07, 0.02), 0.0]
	return [Color(0.55, 0.07, 0.02).lerp(Color(1.0, 0.42, 0.08), t), 0.2 + 1.3 * t]

func _converter(id: String, c: Vector3) -> void:   # phase C: a real pressure vessel (dished heads, clad with seams, nozzles, manway, caged ladder, platform)
	var sh := _shader("steel", {"rough_base": 0.3, "metallic": 0.8, "blotch": 0.15, "streak": Vector3(140.0, 6.0, 140.0)})
	_vessel(c, 1.0, 5.6, sh, plant, LADDER.merged({"clad": true, "base": 0.9}))
	var gm := _glowmat(); var w := _cyl(1.03, 0.3, c + Vector3(0, 2.4, 0), gm, plant, -1.0, 40); w.name = "window"   # sweep 4: 0.3 m (was 0.5)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 3.2; l.position = c + Vector3(0, 2.4, 1.2); plant.add_child(l)   # close to the shell: the pool it throws is under its own glow
	_glow[id] = {"mat": gm, "light": l, "kind": "converter", "lampk": 0.6}

func _bed(id: String, c: Vector3) -> void:
	var sh := _shader("steel", {"rough_base": 0.32, "metallic": 0.8, "blotch": 0.2})
	_vessel(c, 0.9, 2.4, sh, plant, {"legs": true, "base": 0.7})
	var gm := _glowmat(); _cyl(0.92, 0.3, c + Vector3(0, 1.9, 0), gm, plant, -1.0, 36)   # sweep 4: a 0.3 m sight band (was 0.9 m, a toy stripe); the catalyst band you can read: dark when cold, orange when working, red-white when sintering
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 4.0; l.position = c + Vector3(0, 1.9, 1.3); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "bed"}

func _boiler(id: String, c: Vector3) -> void:
	# waste-heat boiler: clad horizontal shell with dished ends on saddles, a steam drum above with risers, a safety valve
	_drum(c + Vector3(0, 1.1, 0), 0.7, 2.6, M.clad, plant, true)
	_drum(c + Vector3(0, 2.45, 0), 0.32, 1.8, _paint(Color(0.32, 0.42, 0.36)), plant)
	for x in [-0.5, 0.0, 0.5]: _seg(c + Vector3(x, 1.75, 0), c + Vector3(x, 2.15, 0), 0.06, M.steel_dull, plant)
	_seg(c + Vector3(0.6, 2.75, 0), c + Vector3(0.6, 3.25, 0), 0.08, M.steel_dull, plant); _flange(c + Vector3(0.6, 3.25, 0), Vector3.UP, 0.08, plant)
	for sg in [-1.0, 1.0]:   # bolted channel heads at both ends: a flange pair and a ring of bolt heads where each dished head meets the barrel
		var ff := _cyl(0.8, 0.14, c + Vector3(sg * 1.3, 1.1, 0), M.steel_dull, plant, -1.0, 36); ff.rotation_degrees.z = 90
		for i in 18:
			var a := i * TAU / 18.0
			var bh := _cyl(0.028, 0.06, c + Vector3(sg * 1.3 + sg * 0.09, 1.1 + sin(a) * 0.74, cos(a) * 0.74), M.black, plant, -1.0, 8); bh.rotation_degrees.z = 90
	for sa in [0.9, -0.9]:   # two long cladding seams, and the straps over the bands
		_box(Vector3(2.6, 0.022, 0.022), c + Vector3(0, 1.1 + cos(sa) * 0.712, sin(sa) * 0.712), M.steel_dull, plant)
	var brass := _flat(Color(0.78, 0.6, 0.3), 1.0, 0.3)
	_seg(c + Vector3(-0.5, 2.7, 0), c + Vector3(-0.5, 2.85, 0), 0.05, M.steel_dull, plant); _flange(c + Vector3(-0.5, 2.85, 0), Vector3.UP, 0.05, plant)   # safety valve on the steam drum: base, body, spring bonnet, lever, tail pipe
	_cyl(0.06, 0.2, c + Vector3(-0.5, 3.0, 0), brass, plant); _cyl(0.04, 0.28, c + Vector3(-0.5, 3.24, 0), M.steel_dull, plant); _sph(0.035, c + Vector3(-0.5, 3.4, 0), brass, plant)
	_seg(c + Vector3(-0.5, 3.12, 0), c + Vector3(-0.15, 3.3, 0), 0.01, M.steel_dull, plant); _seg(c + Vector3(-0.44, 3.02, 0), c + Vector3(-0.2, 3.02, 0), 0.02, M.steel_dull, plant); _seg(c + Vector3(-0.2, 3.02, 0), c + Vector3(-0.2, 2.6, 0.0), 0.02, M.steel_dull, plant)
	var glass := _flat(Color(0.75, 0.88, 0.95), 0.0, 0.1); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.albedo_color.a = 0.35   # the gauge glass on the steam drum's front
	for gy in [2.28, 2.62]: _seg(c + Vector3(0.55, gy, 0.27), c + Vector3(0.55, gy, 0.38), 0.02, brass, plant); _cyl(0.04, 0.06, c + Vector3(0.55, gy, 0.38), brass, plant)
	_seg(c + Vector3(0.55, 2.28, 0.38), c + Vector3(0.55, 2.62, 0.38), 0.018, glass, plant); _seg(c + Vector3(0.55, 2.28, 0.38), c + Vector3(0.55, 2.5, 0.38), 0.012, _flat(Color(0.2, 0.45, 0.65), 0.0, 0.2), plant)
	_kind[id] = "boiler"
	_steam[id] = _particles(_roof_vent(c + Vector3(0.6, 3.4, 0), 0.1), 30, 3.0, Vector3(0, 1.6, 0), 12.0, 0.6, Color(0.92, 0.94, 0.96, 0.4), plant, 3.0)

func _separator(c: Vector3) -> void:
	_vessel(c, 0.6, 3.0, _shader("steel", {"rough_base": 0.4, "frost": 0.3, "frost_h": 1.2, "metallic": 0.6}), plant, {"base": 0.8})

func _tank(c: Vector3) -> void:
	_vessel(c, 1.2, 2.4, _coat(Color(0.4, 0.45, 0.43), 0.5, 0.75, 0.5, 0.2), plant, {"legs": true, "base": 0.6})   # pass 2: a painted grey-green tank, not a white toy

func _vent(id: String, c: Vector3) -> void:
	_cyl(0.25, 6.0, c + Vector3(0, 3.0, 0), M.rust, plant)
	_cyl(0.45, 0.3, c + Vector3(0, 0.15, 0), M.paint_grey, plant)
	for k in 3: _seg(c + Vector3(0, 6.0, 0), c + Vector3(cos(k * TAU / 3.0) * 2.0, 0.05, sin(k * TAU / 3.0) * 2.0), 0.01, M.steel_dull, plant, 4)   # guy wires
	_steam[id] = _particles(_roof_vent(c + Vector3(0, 6.0, 0), 0.25), 20, 4.0, Vector3(0, 1.2, 0), 10.0, 0.8, Color(0.7, 0.7, 0.72, 0.3), plant, 3.0)

## Phase C (chapter 1): the stack with its flue analyser. A tapered brick-red stack with a sampling platform; at the base, the analyser cabinet
## whose screen reads the engine's stack composition (y_O2, y_CO2, y_SO2, y_CO, y_H2O) in mol %.
## 0.12 (chapter 2, L07/L08): a horizontal shell-and-tube exchanger on two saddles: a flanged channel head with a pass-partition bonnet, a dished rear head, shell
## nozzles top and bottom with flanges, channel nozzles, a nameplate. Green enamel with CW stubs for a cooler; grey heat paint for a process exchanger.
func _exchanger(c: Vector3, L: float, r: float, paint: Material, cw: bool) -> void:
	var y := r + 0.75
	var sh := _cyl(r, L, c + Vector3(0, y, 0), paint, plant, -1.0, 36); sh.rotation_degrees.z = 90
	_cyl(r + 0.12, 0.12, c + Vector3(-L * 0.5, y, 0), M.steel_dull, plant, -1.0, 36).rotation_degrees.z = 90   # girth flange
	var ch := _cyl(r, 0.7, c + Vector3(-L * 0.5 - 0.41, y, 0), paint, plant, -1.0, 36); ch.rotation_degrees.z = 90   # channel
	_cyl(r + 0.12, 0.1, c + Vector3(-L * 0.5 - 0.8, y, 0), M.steel_dull, plant, -1.0, 36).rotation_degrees.z = 90   # cover flange
	for i in 16: var a := i * TAU / 16.0; _cyl(0.025, 0.2, c + Vector3(-L * 0.5 - 0.8, y + sin(a) * (r + 0.07), cos(a) * (r + 0.07)), M.steel_dull, plant).rotation_degrees.z = 90   # cover bolts
	_sph(r, c + Vector3(L * 0.5, y, 0), paint, plant, true).rotation_degrees.z = -90   # rear head
	for sx in [-L * 0.3, L * 0.3]:   # saddles with a wear plate and a base plate
		_box(Vector3(0.25, y - 0.15, r * 1.6), c + Vector3(sx, (y - 0.15) * 0.5, 0), M.paint_grey, plant)
		_box(Vector3(0.4, 0.03, r * 1.9), c + Vector3(sx, 0.015, 0), M.steel_dull, plant)
	for nz in [[-L * 0.32, 1.0], [L * 0.32, -1.0]]:   # shell nozzles: in at the top, out at the bottom
		_seg(c + Vector3(nz[0], y + nz[1] * r * 0.9, 0), c + Vector3(nz[0], y + nz[1] * (r + 0.35), 0), 0.09, M.steel_dull, plant)
		_cyl(0.17, 0.05, c + Vector3(nz[0], y + nz[1] * (r + 0.35), 0), M.steel_dull, plant)
	for nz2 in [0.35, -0.35]:   # channel nozzles (the tube side)
		var cp := c + Vector3(-L * 0.5 - 0.41, y + nz2 * r * 1.5, 0)
		_seg(cp, cp + Vector3(0, 0, 0.5 + r), 0.08, M.paint_green if cw else M.steel_dull, plant)
		var f := _cyl(0.15, 0.05, cp + Vector3(0, 0, 0.5 + r), M.steel_dull, plant); f.rotation_degrees.x = 90
	_box(Vector3(0.28, 0.18, 0.01), c + Vector3(0.0, y, r + 0.005), _flat(Color(0.8, 0.72, 0.45), 0.8, 0.35), plant)   # nameplate

## A peep window recessed in a short open tube: the sleeve out from the wall to `len`, a black liner, the glass set back at the wall. `dir` is the wall's outward axis.
func _peep(p: Vector3, dir: Vector3, r: float, len: float, glass: Material) -> void:
	var q := Basis(Quaternion(Vector3.UP, dir))
	var tube := _lathe(PackedVector2Array([Vector2(r + 0.04, 0.0), Vector2(r + 0.04, len), Vector2(r, len), Vector2(r, 0.0)]), 24, M.steel_dull, p, plant, false); tube.basis = q
	var liner := _lathe(PackedVector2Array([Vector2(r - 0.004, len), Vector2(r - 0.004, 0.0)]), 24, _flat(Color(0.03, 0.03, 0.03), 0.0, 0.9), p, plant, false); liner.basis = q
	var gl := _cyl(r * 0.99, 0.02, p + dir * 0.02, glass, plant, -1.0, 24); gl.basis = q

## 0.12 (chapter 2): a box fired heater: a radiant firebox in heat paint on legs with a peep window that glows with the fire, a convection section above it with
## a header box, a stack with a damper, a ladder and a platform at the convection level. Its fire follows the outlet temperature, like the burner.
func _heater(id: String, c: Vector3) -> void:
	# art pass: a radiant box of grey panels (world-space noise, soot toward the top), L-angle stiffener ribs every 0.8 m, a tapered breeching into the stack, a rain
	# hood on three struts, peepholes recessed in tubes with a flickering light, and three floor burner throats under the box with faint glowing rings.
	var panel := _shader("panel", {"soot_y0": 3.2, "soot_y1": 5.8})
	for lx in [-1.1, 1.1]: for lz in [-0.9, 0.9]: _box(Vector3(0.2, 1.0, 0.2), c + Vector3(lx, 0.5, lz), M.paint_grey, plant)   # legs
	_box(Vector3(2.6, 3.2, 2.2), c + Vector3(0, 2.6, 0), panel, plant)   # radiant box
	for k in 4:   # horizontal L-angle ribs every 0.8 m, one leg on the wall and one standing out, on all four faces
		var ry := 1.4 + 0.8 * float(k)
		for sz in [-1.0, 1.0]:
			_box(Vector3(2.62, 0.08, 0.012), c + Vector3(0, ry, sz * 1.106), M.steel_dull, plant); _box(Vector3(2.62, 0.012, 0.07), c + Vector3(0, ry - 0.034, sz * 1.135), M.steel_dull, plant)
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.012, 0.08, 2.22), c + Vector3(sx * 1.306, ry, 0), M.steel_dull, plant); _box(Vector3(0.07, 0.012, 2.22), c + Vector3(sx * 1.335, ry - 0.034, 0), M.steel_dull, plant)
	for x in [-1.3, 1.3]: for z in [-1.1, 1.1]: _box(Vector3(0.07, 3.24, 0.07), c + Vector3(x, 2.6, z), M.steel_dull, plant)   # corner buckstays
	_box(Vector3(2.0, 1.2, 1.6), c + Vector3(0, 4.8, 0), panel, plant)   # convection section
	for k in 2:
		for sz in [-1.0, 1.0]: _box(Vector3(2.02, 0.08, 0.012), c + Vector3(0, 4.4 + 0.8 * float(k), sz * 0.806), M.steel_dull, plant)
	_box(Vector3(2.1, 0.3, 0.3), c + Vector3(0, 4.8, 0.95), M.steel_dull, plant)   # header box
	_cyl(0.92, 0.9, c + Vector3(0, 5.85, 0), panel, plant, 0.42, 32)   # the breeching: a frustum from the box to the stack
	# 11-29 (Sigrid: the cone hood read as a kitchen extractor): a tapered open stack in three courses, steel discolouring to straw and blue-black toward the hot top,
	# a sampling platform with rails and a short ladder, no hood
	var st0 := _coat(Color(0.5, 0.52, 0.54), 0.5, 0.5, 0.45, 0.5)
	var st1 := _flat(Color(0.5, 0.42, 0.32), 0.7, 0.5)
	var st2 := _flat(Color(0.27, 0.27, 0.33), 0.75, 0.45)
	_cyl(0.42, 0.8, c + Vector3(0, 6.7, 0), st0, plant, 0.37, 32)
	_cyl(0.37, 0.8, c + Vector3(0, 7.5, 0), st1, plant, 0.32, 32)
	_cyl(0.32, 0.8, c + Vector3(0, 8.3, 0), st2, plant, 0.29, 32)
	_roof_vent(c + Vector3(0, 8.7, 0), 0.29)   # 11-29: the flue goes through the roof (it ended in an open rim, inside the hall)
	for ry in [6.9, 7.7]: _torus(0.4 - (ry - 6.9) * 0.1, 0.012, c + Vector3(0, ry, 0), M.steel_dull, plant)   # stiffening rings
	_lathe(PackedVector2Array([Vector2(0.36, 0), Vector2(1.0, 0), Vector2(1.0, 0.04), Vector2(0.36, 0.04)]), 24, M.plate, c + Vector3(0, 7.3, 0), plant, false)   # the sampling platform
	_torus(1.0, 0.016, c + Vector3(0, 8.35, 0), M.steel_dull, plant); _torus(1.0, 0.014, c + Vector3(0, 7.85, 0), M.steel_dull, plant)
	for k in 8: var pa := k * TAU / 8.0; _seg(c + Vector3(cos(pa), 7.3, sin(pa)), c + Vector3(cos(pa), 8.35, sin(pa)), 0.014, M.steel_dull, plant)
	for sx3 in [-0.15, 0.15]: _seg(c + Vector3(0.9 + sx3, 5.0, 0.4), c + Vector3(0.9 + sx3, 7.3, 0.4), 0.018, M.steel_dull, plant)   # the stack ladder, from the convection deck
	for i in 8: _seg(c + Vector3(0.75, 5.1 + i * 0.28, 0.4), c + Vector3(1.05, 5.1 + i * 0.28, 0.4), 0.01, M.steel_dull, plant)
	_box(Vector3(2.8, 0.05, 0.8), c + Vector3(0, 4.2, 1.5), M.plate, plant)   # platform
	for sx in [-1.4, 1.4]: _seg(c + Vector3(sx, 4.2, 1.9), c + Vector3(sx, 5.2, 1.9), 0.02, M.steel_dull, plant)
	_seg(c + Vector3(-1.4, 5.2, 1.9), c + Vector3(1.4, 5.2, 1.9), 0.02, M.steel_dull, plant)
	for sx2 in [-0.2, 0.2]: _seg(c + Vector3(1.6 + sx2, 0, 1.4), c + Vector3(1.6 + sx2, 4.2, 1.4), 0.02, M.yellow, plant)   # ladder
	for i in 13: _seg(c + Vector3(1.4, 0.3 + i * 0.3, 1.4), c + Vector3(1.8, 0.3 + i * 0.3, 1.4), 0.012, M.yellow, plant)
	var gm := _glowmat(true)
	var zn := _flat(Color(0.5, 0.5, 0.52), 0.85, 0.4)
	var door := _coat(Color(0.34, 0.35, 0.37), 0.7, 0.5, 0.5, 0.3)
	for dx in [-0.6, 0.6]:   # two hinged peep doors on the front face: a latch, hinge knuckles, bolts, and the peephole recessed in the door
		var dc := c + Vector3(dx, 2.6, 1.1)
		_box(Vector3(0.56, 0.58, 0.05), dc + Vector3(0, 0, 0.02), door, plant)
		_box(Vector3(0.62, 0.64, 0.02), dc + Vector3(0, 0, -0.005), M.steel_dull, plant)   # the frame it closes on
		for hy in [-0.2, 0.2]: _cyl(0.022, 0.09, dc + Vector3(-signf(dx) * 0.3, hy, 0.05), zn, plant, -1.0, 8)
		_box(Vector3(0.05, 0.18, 0.04), dc + Vector3(signf(dx) * 0.24, 0.0, 0.07), M.black, plant)   # the latch handle
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: _bolt(dc + Vector3(q.x * 0.23, q.y * 0.24, 0.045), Vector3.BACK, 0.016, plant, zn)
		_peep(dc + Vector3(0, 0.05, 0.045), Vector3(0, 0, 1), 0.05, 0.08, gm)   # 11-29: a small flame peephole, the only glow on the front (the burners' flame-eyes are dark)
	for sg in [-1.0]: _peep(c + Vector3(0, 1.6, sg * 1.1), Vector3(0, 0, sg), 0.12, 0.2, gm)   # one at the back, for the operator on the far side
	for bx in [-0.75, 0.0, 0.75]:   # three burner fronts low on the front face: a plate, an air register with louvres, a gas gun and a flame-eye
		var bc := c + Vector3(bx, 1.8, 1.1)
		_box(Vector3(0.5, 0.5, 0.035), bc + Vector3(0, 0, 0.02), door, plant)
		_box(Vector3(0.36, 0.3, 0.2), bc + Vector3(0, -0.04, 0.13), M.steel_dull, plant)   # 11-29 (Sigrid round 2: the round louvred register read as a fan grille): a square windbox with a hinged lid and a slotted damper arm
		_box(Vector3(0.38, 0.03, 0.22), bc + Vector3(0, 0.125, 0.13), M.paint_grey, plant)
		_box(Vector3(0.05, 0.16, 0.03), bc + Vector3(0.12, -0.04, 0.24), M.black, plant)
		var gun := _cyl(0.025, 0.28, bc + Vector3(0, 0, 0.22), zn, plant, -1.0, 10); gun.rotation_degrees.x = 90
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: _bolt(bc + Vector3(q.x * 0.21, q.y * 0.21, 0.04), Vector3.BACK, 0.014, plant, zn)
		_peep(bc + Vector3(0.0, 0.2, 0.04), Vector3(0, 0, 1), 0.035, 0.05, _flat(Color(0.03, 0.03, 0.03), 0.0, 0.2))   # the flame-eye (dark glass: it does not glow; the peep doors show the fire)
	var ring := _flat(Color(0.2, 0.08, 0.04), 0.3, 0.5, Color(1.0, 0.4, 0.1), 0.0)
	for bx in [-0.7, 0.0, 0.7]:   # floor burner throats under the box
		_cyl(0.2, 0.4, c + Vector3(bx, 0.2, 0.0), M.steel_dull, plant, 0.17, 20)
		_torus(0.19, 0.018, c + Vector3(bx, 0.41, 0.0), ring, plant)
		_cyl(0.16, 0.02, c + Vector3(bx, 0.42, 0.0), ring, plant, -1.0, 20)   # the glowing throat itself
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 5.0; l.position = c + Vector3(0, 0.6, 1.3); plant.add_child(l)   # at the base: the glow lands on the floor and the legs
	_glow[id] = {"mat": gm, "light": l, "kind": "burner", "window": true, "extra": [ring], "flick": true, "lampk": 2.2, "ringk": 1.1}

## 0.12 (chapter 2, L07): a moving-bed coke gasifier: a refractory-lined shell in heat paint on a skirt, a coke hopper and lock on top, a cone bottom to an ash
## lock, air tuyeres round the base, a sight glass that glows with the bed, a gas offtake near the top, a caged ladder and a top platform.
func _gasifier(id: String, c: Vector3) -> void:
	_vessel(c, 0.85, 3.6, M.heat_paint, plant, LADDER.merged({"base": 1.4}))
	_lathe(PackedVector2Array([Vector2(0.85, 0), Vector2(0.25, -0.8), Vector2(0.25, -1.0), Vector2(0.0, -1.0)]), 32, M.heat_paint, c + Vector3(0, 1.4, 0), plant, true)   # cone bottom
	_box(Vector3(0.5, 0.5, 0.5), c + Vector3(0, 0.25, 0), M.steel_dull, plant)   # ash lock
	_lathe(PackedVector2Array([Vector2(0.0, 0), Vector2(0.2, 0), Vector2(0.6, 0.9), Vector2(0.6, 1.2), Vector2(0.0, 1.2)]), 24, M.steel_dull, c + Vector3(0, 5.6, 0), plant, true)   # coke hopper
	_cyl(0.22, 0.4, c + Vector3(0, 5.4, 0), M.steel_dull, plant)   # coal lock
	for i in 8: var a := i * TAU / 8.0; _seg(c + Vector3(cos(a) * 0.86, 1.9, sin(a) * 0.86), c + Vector3(cos(a) * 1.15, 1.75, sin(a) * 1.15), 0.05, M.steel_dull, plant)   # air tuyeres
	_lathe(PackedVector2Array([Vector2(1.0, 0), Vector2(1.18, 0), Vector2(1.18, 0.18), Vector2(1.0, 0.18)]), 32, M.steel_dull, c + Vector3(0, 1.7, 0), plant, false)   # bustle main
	_seg(c + Vector3(0.85, 4.6, 0), c + Vector3(1.5, 4.6, 0), 0.16, M.steel_dull, plant)   # gas offtake
	var gm := _glowmat(true); _peep(c + Vector3(0, 2.4, 0.84), Vector3(0, 0, 1), 0.12, 0.2, gm)   # sight glass on the bed, recessed in a tube
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 3.5; l.position = c + Vector3(0, 2.4, 1.6); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "burner", "window": true, "flick": true}

## 0.12 (chapter 2, L06): a flow splitter as it stands in a plant: a header on two stanchions, an equal tee, a block valve on each leg and a flow-control
## valve with a diaphragm actuator on the bypass leg (the split fraction is that valve's opening).
func _splitter(id: String, c: Vector3) -> void:
	var y := 1.0
	_seg(c + Vector3(-0.9, y, 0), c + Vector3(0.9, y, 0), 0.11, M.steel_dull, plant)   # header
	_seg(c + Vector3(0.0, y, 0), c + Vector3(0.0, y, 0.9), 0.11, M.steel_dull, plant)  # tee leg
	_sphere_or_box(c + Vector3(0, y, 0))
	_valve(c + Vector3(0.55, y, 0), Vector3(1, 0, 0), 0.11, plant)
	_valve(c + Vector3(0.0, y, 0.55), Vector3(0, 0, 1), 0.11, plant, Color(0.2, 0.35, 0.6))   # control valve body (blue)
	_seg(c + Vector3(0.0, y + 0.2, 0.55), c + Vector3(0.0, y + 0.5, 0.55), 0.025, M.steel_dull, plant)   # yoke
	var dome := _cyl(0.2, 0.16, c + Vector3(0.0, y + 0.6, 0.55), M.yellow, plant, 0.06); dome.name = "Actuator"   # diaphragm actuator
	for sx in [-0.7, 0.7]:
		_box(Vector3(0.08, y - 0.1, 0.08), c + Vector3(sx, (y - 0.1) * 0.5, 0), M.paint_grey, plant)   # stanchion
		_box(Vector3(0.3, 0.02, 0.3), c + Vector3(sx, 0.01, 0), M.steel_dull, plant)   # base plate
func _sphere_or_box(p: Vector3) -> void: _cyl(0.15, 0.3, p, M.steel_dull, plant)   # the tee's body

func _stack(id: String, c: Vector3) -> void:
	# 0.12 (Sigrid: "the stack reads as red cloth"): a tapered steel stack. Weathered plate (rust deepest at the base), circumferential weld seams every 1.2 m, staggered
	# vertical plate seams, a heat-tinted band under the top, soot at the lip, and a base ring with anchor bolts
	var shell := _pbr("rusty_metal_02", 0.5, Color(0.72, 0.62, 0.55), true)
	_lathe(PackedVector2Array([Vector2(0.75, 0), Vector2(0.45, 9.0), Vector2(0.5, 9.0), Vector2(0.5, 9.4), Vector2(0.0, 9.4)]), 40, shell, c, plant, true)
	var r_at := func(y: float) -> float: return 0.75 - y * 0.30 / 9.0
	_lathe(PackedVector2Array([Vector2(0.765, 0), Vector2(r_at.call(1.1) + 0.012, 1.1), Vector2(r_at.call(1.1), 1.1), Vector2(0.75, 0)]), 40, _flat(Color(0.52, 0.33, 0.22), 0.3, 0.8), c, plant, false)   # rust at the base (0.13: lighter, it read as a black hole under the work light)
	_lathe(PackedVector2Array([Vector2(r_at.call(7.6) + 0.006, 7.6), Vector2(r_at.call(8.6) + 0.006, 8.6), Vector2(r_at.call(8.6), 8.6), Vector2(r_at.call(7.6), 7.6)]), 40, _flat(Color(0.36, 0.33, 0.42), 0.6, 0.5), c, plant, false)   # heat tint
	_lathe(PackedVector2Array([Vector2(r_at.call(8.6) + 0.008, 8.6), Vector2(0.508, 9.0), Vector2(0.508, 9.42), Vector2(0.5, 9.42), Vector2(0.5, 9.0), Vector2(r_at.call(8.6), 8.6)]), 40, _flat(Color(0.05, 0.05, 0.05), 0.0, 1.0), c, plant, false)   # soot
	var yy := 1.2
	while yy < 8.9: _torus(r_at.call(yy) + 0.005, 0.014, c + Vector3(0, yy, 0), M.steel_dull, plant); yy += 1.2   # weld seams
	for k in 7:
		var a0 := float(k % 2) * PI / 3.0 + float(k / 2) * TAU / 3.0; var y0 := float(k) * 1.2
		_seg(c + Vector3(cos(a0) * (r_at.call(y0) + 0.004), y0, sin(a0) * (r_at.call(y0) + 0.004)), c + Vector3(cos(a0) * (r_at.call(y0 + 1.2) + 0.004), y0 + 1.2, sin(a0) * (r_at.call(y0 + 1.2) + 0.004)), 0.01, M.steel_dull, plant, 6)   # vertical seams, staggered
	_lathe(PackedVector2Array([Vector2(0.75, 0), Vector2(1.0, 0), Vector2(1.0, 0.06), Vector2(0.75, 0.06)]), 40, M.steel_dull, c, plant, false)   # base ring
	for i in 12: _cyl(0.03, 0.12, c + Vector3(cos(i * TAU / 12.0) * 0.9, 0.1, sin(i * TAU / 12.0) * 0.9), M.steel_dull, plant)   # anchor bolts
	_lathe(PackedVector2Array([Vector2(0.62, 0), Vector2(1.5, 0), Vector2(1.5, 0.05), Vector2(0.62, 0.05)]), 32, M.plate, c + Vector3(0, 4.0, 0), plant, false)
	_torus(1.5, 0.025, c + Vector3(0, 5.05, 0), M.steel_dull, plant); _torus(1.5, 0.02, c + Vector3(0, 4.55, 0), M.steel_dull, plant)
	for i in 10: _seg(c + Vector3(cos(i * TAU / 10.0) * 1.5, 4.05, sin(i * TAU / 10.0) * 1.5), c + Vector3(cos(i * TAU / 10.0) * 1.5, 5.05, sin(i * TAU / 10.0) * 1.5), 0.018, M.steel_dull, plant)   # Sigrid: handrail stanchions, steel not UI halos
	for sx in [-0.8, -0.4]: _seg(c + Vector3(sx, 0, 0.95), c + Vector3(sx, 5.0, 0.95), 0.02, M.yellow, plant)   # the ladder faces the front cameras (+z)
	for i in 13: _seg(c + Vector3(-0.8, 0.3 + i * 0.3, 0.95), c + Vector3(-0.4, 0.3 + i * 0.3, 0.95), 0.012, M.yellow, plant)
	var ss: Material = M.ss   # stainless
	_flange(c + Vector3(0.65, 4.3, 0), Vector3.RIGHT, 0.04, plant); _seg(c + Vector3(0.55, 4.3, 0), c + Vector3(0.7, 4.3, 0), 0.025, ss, plant)   # the probe flange on the stack wall
	_pipe([c + Vector3(0.7, 4.3, 0), c + Vector3(1.1, 4.3, 0.5), c + Vector3(1.2, 2.6, 1.0), c + Vector3(1.2, 1.72, 1.0)], 0.018, ss, plant, false)   # 0.13: 0.018 so it reads at the analyser view   # the 0.02 m stainless sample line down to the cabinet
	var cab := c + Vector3(1.5, 0, 1.1)
	_box(Vector3(0.9, 1.7, 0.6), cab + Vector3(0, 0.85, 0), _enamel(Color(0.36, 0.38, 0.4)), plant)   # grey matte instrument enamel analyser cabinet
	_box(Vector3(0.82, 0.72, 0.03), cab + Vector3(0, 1.25, 0.3), _flat(Color(0.15, 0.16, 0.17), 0.3, 0.4), plant)   # recessed bezel
	_seg(cab + Vector3(-0.3, 1.7, 0), cab + Vector3(-0.3, 2.6, 0), 0.03, M.steel_dull, plant)   # conduit up to the sample line
	var scr := _flat(Color(0.015, 0.02, 0.02), 0.0, 0.15); scr.emission_enabled = true; scr.emission = Color(0.05, 0.16, 0.12); scr.emission_energy_multiplier = 0.6   # a dark LCD that glows faintly, not a teal slab
	_box(Vector3(0.74, 0.62, 0.02), cab + Vector3(0, 1.25, 0.31), scr, plant)
	_box(Vector3(0.86, 0.03, 0.3), cab + Vector3(0, 1.62, 0.43), _flat(Color(0.5, 0.52, 0.54), 0.4, 0.5), plant).rotation_degrees.x = 12.0   # the sun hood over the screen
	for sx in [-0.42, 0.42]: _box(Vector3(0.025, 0.2, 0.28), cab + Vector3(sx, 1.53, 0.43), _flat(Color(0.5, 0.52, 0.54), 0.4, 0.5), plant)
	var seam := _flat(Color(0.08, 0.08, 0.09), 0.3, 0.6)   # the door: its seam, a handle and two hinges
	for sx2 in [-0.4, 0.4]: _box(Vector3(0.012, 1.5, 0.006), cab + Vector3(sx2, 0.85, 0.303), seam, plant)
	for sy in [0.12, 1.6]: _box(Vector3(0.8, 0.012, 0.006), cab + Vector3(0, sy, 0.303), seam, plant)
	_box(Vector3(0.03, 0.18, 0.03), cab + Vector3(0.32, 0.8, 0.32), M.steel_dull, plant)
	var cl := SpotLight3D.new(); cl.light_color = Color(0.9, 0.95, 1.0); cl.light_energy = 3.0 if tier != "compat" else 1.2; cl.spot_range = 6.0; cl.spot_angle = 50.0; cl.light_specular = 0.2   # the work light over the cabinet: it lights the stack base and the sample line
	cl.position = cab + Vector3(0.2, 3.2, 1.4); plant.add_child(cl); cl.look_at(cab + Vector3(-0.8, 0.6, -0.4), Vector3.UP)
	var t := Label3D.new(); t.name = "analyser"; t.text = "FLUE ANALYSER\n--"; t.font_size = 40; t.pixel_size = 0.0016; t.modulate = Color(0.62, 1.0, 0.72)
	t.outline_size = 0; t.position = cab + Vector3(0, 1.25, 0.33); t.width = 180.0; t.autowrap_mode = TextServer.AUTOWRAP_OFF; plant.add_child(t)
	_analyser[id] = t; _stack_at = cab   # 0.13 (Sigrid): the first line was too long for the screen (the cabinet side cut "FLUE"); it is shorter now, at full size
	_steam[id] = _particles(_roof_vent(c + Vector3(0, 9.4, 0), 0.45), 24, 5.0, Vector3(0, 1.4, 0), 10.0, 1.0, Color(0.75, 0.74, 0.72, 0.28), plant, 3.5)

## Phase C (chapter 1), rebuilt for the art pass: a fired sulfur burner as a plant has it. A horizontal refractory-lined drum on two saddles (aluminium heat paint,
## circumferential seams every 1.2 m, a brown-blue temper tint toward the flame end), a flanged burner front plate at the -x end with a sulfur gun (a thin pipe and a
## small handwheel) and an air register ring, the forced-draft fan set ducted into the register, and a peep window recessed in a short tube whose warm light lands on the
## floor. The flame and the peep glow follow the outlet temperature (_glow), as the beds do.
func _burner(id: String, c: Vector3) -> void:
	var R := 1.1; var AY := 1.4; var L := 4.4; var XC := 0.5   # shell radius, axis height, length, centre offset
	var x0 := XC - L * 0.5; var x1 := XC + L * 0.5
	var paint := _flat(Color(0.6, 0.61, 0.6), 0.45, 0.6)   # aluminium heat-resistant paint, roughness 0.6
	var sh := _cyl(R, L, c + Vector3(XC, AY, 0), paint, plant, -1.0, 40); sh.rotation_degrees.z = 90
	var temper := [Color(0.56, 0.54, 0.5), Color(0.5, 0.44, 0.36), Color(0.42, 0.34, 0.3), Color(0.3, 0.31, 0.4)]   # straw, brown, then blue where the flame ends
	for k in 4:
		var tb := _cyl(R + 0.004, 0.3, c + Vector3(x1 - 1.05 + 0.3 * k, AY, 0), _flat(temper[k], 0.45, 0.6), plant, -1.0, 40); tb.rotation_degrees.z = 90
	var hd := Node3D.new(); hd.position = c + Vector3(x1, AY, 0); hd.rotation_degrees.z = -90.0; plant.add_child(hd)
	_dished(R, Vector3.ZERO, _flat(temper[3], 0.45, 0.6), hd, true)   # the dished end at the flame end
	for i in 3:   # circumferential seams every 1.2 m
		var sm := _cyl(R + 0.012, 0.035, c + Vector3(x0 + 1.2 * float(i + 1), AY, 0), M.steel_dull, plant, -1.0, 40); sm.rotation_degrees.z = 90
	for sx in [XC - 1.3, XC + 1.3]:   # two saddles on base plates with anchor bolts
		_box(Vector3(0.3, 1.1, 1.9), c + Vector3(sx, 0.55, 0), M.paint_grey, plant)
		_box(Vector3(0.55, 0.04, 2.2), c + Vector3(sx, 0.02, 0), M.steel_dull, plant)
		for bz in [-0.95, 0.95]: for bx in [-0.2, 0.2]: _cyl(0.025, 0.05, c + Vector3(sx + bx, 0.06, bz), M.black, plant)
	# the burner front plate: the girth flange with its bolts, the mounting plate, the air register (a wind box and its ring) and the sulfur gun
	var fl0 := _cyl(R + 0.12, 0.12, c + Vector3(x0 - 0.02, AY, 0), M.steel_dull, plant, -1.0, 40); fl0.rotation_degrees.z = 90
	for i in 16:
		var a := i * TAU / 16.0
		var bh := _cyl(0.028, 0.05, c + Vector3(x0 - 0.1, AY + sin(a) * (R + 0.05), cos(a) * (R + 0.05)), M.black, plant); bh.rotation_degrees.z = 90
	var plate := _cyl(0.8, 0.12, c + Vector3(x0 - 0.14, AY, 0), M.steel_dull, plant, -1.0, 32); plate.rotation_degrees.z = 90
	for i in 8:
		var a2 := i * TAU / 8.0 + 0.2
		var bh2 := _cyl(0.026, 0.04, c + Vector3(x0 - 0.22, AY + sin(a2) * 0.68, cos(a2) * 0.68), M.black, plant); bh2.rotation_degrees.z = 90
	var wb := _cyl(0.5, 0.34, c + Vector3(x0 - 0.38, AY, 0), M.steel, plant, -1.0, 32); wb.rotation_degrees.z = 90   # wind box
	var ring := _torus(0.5, 0.04, c + Vector3(x0 - 0.56, AY, 0), M.steel_dull, plant); ring.rotation_degrees.z = 90   # air register ring
	for i in 8:
		var a3 := i * TAU / 8.0
		_box(Vector3(0.05, 0.1, 0.06), c + Vector3(x0 - 0.56, AY + sin(a3) * 0.5, cos(a3) * 0.5), M.black, plant).rotation_degrees.x = rad_to_deg(a3)   # register vanes
	var gx := x0 - 1.5
	_seg(c + Vector3(x0 - 0.3, AY, 0), c + Vector3(gx, AY, 0), 0.035, M.steel_dull, plant)   # the sulfur gun, along the burner axis
	_flange(c + Vector3(gx, AY, 0), Vector3(-1, 0, 0), 0.035, plant)
	_seg(c + Vector3(gx, AY, 0), c + Vector3(gx, AY + 0.9, 0), 0.03, M.steel_dull, plant); _sph(0.05, c + Vector3(gx, AY, 0), M.steel_dull, plant)   # the sulfur line leaves upward
	_seg(c + Vector3(gx, AY + 0.9, 0), c + Vector3(gx, AY + 0.9, -1.8), 0.03, M.steel_dull, plant); _sph(0.05, c + Vector3(gx, AY + 0.9, 0), M.steel_dull, plant)
	_seg(c + Vector3(gx + 0.4, AY, 0), c + Vector3(gx + 0.4, AY + 0.34, 0), 0.02, M.steel_dull, plant); _seg(c + Vector3(gx + 0.4, AY, 0), c + Vector3(gx + 0.55, AY, 0), 0.055, M.black, plant)   # gun valve: stem and body
	_torus(0.1, 0.014, c + Vector3(gx + 0.4, AY + 0.36, 0), M.red, plant)   # the small handwheel
	# the forced-draft fan set (kept from 0.12), moved out to the front and ducted into the register's wind box
	var fo := Vector3(-0.95, 0.0, 0.95)
	var mach := _paint(Color(0.30, 0.36, 0.34))
	_box(Vector3(1.5, 0.14, 1.4), c + fo + Vector3(-2.35, 0.07, 0.25), M.paint_grey, plant)   # fan skid
	var vo := _cyl(0.55, 0.42, c + fo + Vector3(-2.35, 0.75, 0.0), mach, plant, -1.0, 40); vo.rotation_degrees.x = 90   # volute
	_box(Vector3(0.42, 0.42, 0.42), c + fo + Vector3(-2.35, 1.17, 0.0), mach, plant)   # scroll outlet, rising
	var duct_end := c + Vector3(x0 - 0.38, AY, 0.5)   # the wind box's side
	_seg(c + fo + Vector3(-2.35, 1.36, 0.0), duct_end, 0.2, mach, plant); _sph(0.2, c + fo + Vector3(-2.35, 1.36, 0.0), mach, plant)   # duct into the wind box
	_flange(c + Vector3(x0 - 0.38, AY, 0.5) + (c + fo + Vector3(-2.35, 1.36, 0.0) - duct_end).normalized() * 0.1, (duct_end - (c + fo + Vector3(-2.35, 1.36, 0.0))).normalized(), 0.2, plant)
	_box(Vector3(0.95, 0.1, 0.1), c + fo + Vector3(-2.35, 0.32, -0.24), mach, plant)   # volute feet
	var bell := _cyl(0.32, 0.12, c + fo + Vector3(-2.35, 0.75, -0.27), M.steel_dull, plant, 0.24); bell.rotation_degrees.x = -90   # inlet bell
	var scr := _cyl(0.31, 0.01, c + fo + Vector3(-2.35, 0.75, -0.34), _flat(Color(0.12, 0.12, 0.12), 0.6, 0.5), plant); scr.rotation_degrees.x = 90   # inlet screen
	var mo := _cyl(0.26, 0.55, c + fo + Vector3(-2.35, 0.62, 0.68), mach, plant); mo.rotation_degrees.x = 90   # motor
	for k in 7: var fin := _cyl(0.29, 0.025, c + fo + Vector3(-2.35, 0.62, 0.47 + k * 0.07), mach, plant); fin.rotation_degrees.x = 90   # cooling fins
	_box(Vector3(0.18, 0.14, 0.22), c + fo + Vector3(-2.35, 0.94, 0.68), mach, plant)   # terminal box
	_box(Vector3(0.3, 0.24, 0.2), c + fo + Vector3(-2.35, 0.62, 0.3), M.yellow, plant)   # coupling guard
	# the peep window, recessed in a short tube on each side (the hero view may stand on either); the lamp on the front one lands warm light on the floor
	var gm := _glowmat(true)
	for sg in [1.0, -1.0]: _peep(c + Vector3(XC + 0.1, AY, sg * (R - 0.02)), Vector3(0, 0, sg), 0.16, 0.3, gm)   # glass set back 0.3 m in a short tube
	var fl := _particles(c + Vector3(x0 + 0.4, AY, 0), 60, 0.5, Vector3(2.4, 0.2, 0), 8.0, 0.35, Color(1.0, 0.55, 0.15, 0.7), plant, 2.0)
	fl.emitting = false
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 5.5; l.position = c + Vector3(XC + 0.1, 1.0, R + 0.8); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "burner", "flame": fl, "window": true, "flick": true}

## The exam bridge (L04): a clipboard stand for the inspector, an inspection tag wired to the reactor's leg, a sample bomb on a stand with its two needle valves.
func _exam_props(c: Vector3) -> void:
	var sx := c.x - 1.9; var sz := c.z + 0.9   # the clipboard stand
	_seg(Vector3(sx, 0.02, sz), Vector3(sx, 1.25, sz), 0.018, M.steel_dull, plant)
	_box(Vector3(0.5, 0.025, 0.06), Vector3(sx, 0.015, sz), M.steel_dull, plant); _box(Vector3(0.06, 0.025, 0.5), Vector3(sx, 0.015, sz), M.steel_dull, plant)
	var cb := _box(Vector3(0.34, 0.44, 0.02), Vector3(sx, 1.4, sz + 0.03), _flat(Color(0.45, 0.3, 0.18), 0.0, 0.85), plant); cb.rotation_degrees.x = -12.0
	var sheet := _box(Vector3(0.28, 0.36, 0.006), Vector3(sx, 1.4, sz + 0.044), _flat(Color(0.74, 0.74, 0.7), 0.0, 0.9), plant); sheet.rotation_degrees.x = -12.0
	_box(Vector3(0.12, 0.04, 0.03), Vector3(sx, 1.62, sz + 0.04), M.steel_dull, plant).rotation_degrees.x = -12.0   # the clip
	var t := Label3D.new(); t.text = "INSPECTION\nREPORT"; t.font_size = 48; t.pixel_size = 0.0012; t.modulate = Color(0.1, 0.1, 0.12); t.outline_size = 0; t.shaded = true
	t.position = Vector3(sx, 1.46, sz + 0.05); t.rotation_degrees.x = -12.0; plant.add_child(t)
	var leg := c + Vector3(0.55 * cos(PI * 0.75), 0.0, 0.55 * sin(PI * 0.75))   # the inspection tag on the front-left leg
	_seg(leg + Vector3(0, 0.75, 0), leg + Vector3(0.1, 0.62, 0.12), 0.004, M.black, plant)
	_box(Vector3(0.1, 0.16, 0.006), leg + Vector3(0.1, 0.52, 0.14), _flat(Color(0.8, 0.12, 0.08), 0.0, 0.5), plant)
	_box(Vector3(0.07, 0.06, 0.007), leg + Vector3(0.1, 0.55, 0.14), _flat(Color(0.76, 0.74, 0.68), 0.0, 0.7), plant)
	var bx := c.x + 1.2; var bz := c.z + 0.8   # the sample bomb on a stand, tapped off the reactor
	_seg(Vector3(bx, 0.0, bz), Vector3(bx, 0.95, bz), 0.02, M.paint_grey, plant); _box(Vector3(0.3, 0.02, 0.3), Vector3(bx, 0.01, bz), M.steel_dull, plant)
	_seg(c + Vector3(0.5, 0.95, 0.4), Vector3(bx, 1.0, bz), 0.015, M.steel_dull, plant)   # the sample line from the shell
	_cyl(0.07, 0.5, Vector3(bx, 1.3, bz), M.steel, plant); _sph(0.07, Vector3(bx, 1.55, bz), M.steel, plant, true); _sph(0.07, Vector3(bx, 1.05, bz), M.steel, plant, true).rotation_degrees.x = 180
	for vy in [1.55, 1.05]:
		_seg(Vector3(bx, vy, bz), Vector3(bx + 0.18, vy + (0.1 if vy > 1.2 else -0.1), bz), 0.012, M.steel_dull, plant)
		_torus(0.04, 0.008, Vector3(bx + 0.18, vy + (0.1 if vy > 1.2 else -0.1) + 0.03, bz), M.red, plant)   # needle-valve handwheel
	_box(Vector3(0.12, 0.05, 0.005), Vector3(bx, 1.3, bz + 0.072), _flat(Color(0.8, 0.72, 0.45), 0.8, 0.35), plant)   # the bomb's nameplate

# ---- 0.13: chapter 4 (kinetics) and the L09 bench ---------------------------------------------------------------------------------------------------
var _beds := {}      ## packed_bed id -> {mats: [StandardMaterial3D per slice, top to bottom], tags: [Label3D], light: OmniLight3D, cat: String}
var _kettles := {}   ## batch id -> {bub: GPUParticles3D, foam: MeshInstance3D, act: float (0..1, by catalyst), liq: StandardMaterial3D}
var _bench := {}     ## L09: {furnace: StandardMaterial3D, light: OmniLight3D, needle: Node3D, ...}
const BULK := {"fe_ammonia": 2500.0, "v2o5": 550.0}   ## kg/m3 of the catalyst as loaded (game numbers: iron ammonia catalyst ~2.5 t/m3, V2O5 rings ~0.55 t/m3)
const CAT_COL := {"fe_ammonia": Color(0.3, 0.3, 0.32), "v2o5": Color(0.46, 0.31, 0.12)}

## A shell of revolution over part of the circle only (a0..a1, radians, a = 0 on +x, PI/2 on +z): the bed's shell around its window. `inward` flips it to face the axis.
func _arc(r: float, y0: float, y1: float, a0: float, a1: float, seg: int, mat: Material, pos: Vector3, parent: Node, inward := false) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for s in seg:
		var b0 := a0 + (a1 - a0) * s / seg; var b1 := a0 + (a1 - a0) * (s + 1) / seg
		var p00 := Vector3(r * cos(b0), y0, r * sin(b0)); var p01 := Vector3(r * cos(b1), y0, r * sin(b1))
		var p10 := Vector3(r * cos(b0), y1, r * sin(b0)); var p11 := Vector3(r * cos(b1), y1, r * sin(b1))
		var u0 := float(s) / seg; var u1 := float(s + 1) / seg
		if not inward:   # 0.14: Godot's front faces wind clockwise as seen; the two orders were swapped, so "outward" faced in (and its normals too)
			st.set_uv(Vector2(u0, 0)); st.add_vertex(p00); st.set_uv(Vector2(u1, 1)); st.add_vertex(p11); st.set_uv(Vector2(u0, 1)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, 0)); st.add_vertex(p00); st.set_uv(Vector2(u1, 0)); st.add_vertex(p01); st.set_uv(Vector2(u1, 1)); st.add_vertex(p11)
		else:
			st.set_uv(Vector2(u0, 0)); st.add_vertex(p00); st.set_uv(Vector2(u0, 1)); st.add_vertex(p10); st.set_uv(Vector2(u1, 1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, 0)); st.add_vertex(p00); st.set_uv(Vector2(u1, 1)); st.add_vertex(p11); st.set_uv(Vector2(u1, 0)); st.add_vertex(p01)
	st.generate_normals(); st.generate_tangents()
	return _mi(st.commit(), pos, mat, parent)

## Pellets (or ceramic balls) packed against the inside of the window: a MultiMesh of small spheres in the window's arc, between heights y0 and y1.
func _pellets(c: Vector3, r: float, y0: float, y1: float, a0: float, a1: float, pr: float, mat: Material, seed_i: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7331 + seed_i
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true   # each pellet its own shade, so the charge reads as pellets and not a smooth wall
	var sm := SphereMesh.new(); sm.radius = pr; sm.height = pr * 2.0; sm.radial_segments = 10; sm.rings = 6; mm.mesh = sm
	var rows := maxi(1, int((y1 - y0) / (pr * 1.7))); var cols := maxi(2, int(r * (a1 - a0) / (pr * 1.8)))
	mm.instance_count = rows * cols * 2
	var i := 0
	for layer in 2:
		var rr := r - pr * (1.0 + 1.8 * layer)
		for ri in rows:
			for ci in cols:
				var a := a0 + (a1 - a0) * (float(ci) + 0.5 * float(ri % 2) + rng.randf_range(-0.2, 0.2)) / float(cols)
				var y := y0 + pr + (y1 - y0 - 2.0 * pr) * (float(ri) + rng.randf_range(-0.15, 0.15)) / float(maxi(1, rows - 1))
				var sc := rng.randf_range(0.8, 1.1)
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.0), sc)), Vector3(rr * cos(a), y, rr * sin(a))))
				var v := rng.randf_range(0.55, 1.25); mm.set_instance_color(i, Color(v, v * rng.randf_range(0.93, 1.03), v * rng.randf_range(0.9, 1.0))); i += 1
	if mat is StandardMaterial3D: (mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; n.position = c; plant.add_child(n)

## The bed's slice material: the catalyst's own colour, a blackbody emission set from the temperature at that depth (set_snapshot).
func _pellet_mat(col: Color) -> StandardMaterial3D:
	var m := _flat(col, 0.25, 0.55); m.emission_enabled = true; m.emission = Color(0.55, 0.07, 0.02); m.emission_energy_multiplier = 0.0
	return m

## 0.13 (chapter 4, kinetics): the catalyst bed you can see into. A pilot converter on a skirt with a tall bolted quartz window on its front (+z): through it the
## bed shows, ceramic balls over and under the catalyst, the pellets in the catalyst's colour (iron black, V2O5 brown-orange). The vessel is sized from the catalyst
## mass the engine holds (W over the loaded bulk density, three bores deep), so a bigger load is a bigger vessel. The pellets glow by the temperature down the bed
## (the engine's T_in at the top, T_out at the bottom, most of the adiabatic rise near the inlet), and five thermowells down the side read it in degrees C.
func _packed_bed(id: String, c: Vector3, u: Dictionary) -> void:
	var cat := str(u.get("catalystId", "")) if u.get("catalystId") != null else ""
	var pr: Dictionary = u.get("params", {}) if u.get("params", {}) is Dictionary else {}
	var vol := float(pr.get("W", 500.0)) / float(BULK.get(cat, 1000.0))
	var r := 0.55   # drawn, not to scale: the game's beds hold 0.1 to 0.6 m3; the depth grows with the catalyst volume (cube root) so more catalyst shows as a deeper bed
	var depth := clampf(0.9 * pow(vol / 0.08, 1.0 / 3.0), 0.6, 3.2)
	var base := 1.0; var ib := 0.18   # skirt height; ceramic-ball layer under and over the bed
	var h := depth + 2.0 * ib + 0.7   # shell: the bed, the ball layers, a disengaging space over the top
	var y0 := base; var yb0 := y0 + 0.1; var yb1 := yb0 + ib + depth   # bed from yb0 + ib to yb1
	var shell := _shader("steel", {"rough_base": 0.32, "metallic": 0.8, "blotch": 0.18})
	var wa := 0.62   # the window's half-angle round +z
	var wy0 := yb0 - 0.02; var wy1 := yb1 + ib + 0.06   # the window shows the whole charge
	_arc(r, y0, y0 + h, PI * 0.5 + wa, PI * 2.5 - wa, 40, shell, c, plant)
	_arc(r, y0, wy0, PI * 0.5 - wa, PI * 0.5 + wa, 10, shell, c, plant); _arc(r, wy1, y0 + h, PI * 0.5 - wa, PI * 0.5 + wa, 10, shell, c, plant)
	var lin := _flat(Color(0.2, 0.19, 0.18), 0.0, 0.9); lin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arc(r - 0.03, y0, y0 + h, PI * 0.5 + wa, PI * 2.5 - wa, 30, lin, c, plant, true)   # the liner on the far side, seen through the window above the bed
	_dished(r, Vector3(c.x, y0 + h, c.z), shell, plant, true); _dished(r, Vector3(c.x, y0, c.z), shell, plant, false)
	_cyl(r * 0.98, base - r * 0.25, Vector3(c.x, (base - r * 0.25) * 0.5, c.z), M.paint_grey, plant, -1.0, 40); _cyl(r * 1.14, 0.06, Vector3(c.x, 0.03, c.z), M.paint_grey, plant, -1.0, 40)
	# the bed: a dark core so nothing shows through gaps, ceramic balls below and above, the catalyst in slices that glow on their own
	_arc(r - 0.1, yb0, yb1 + ib, PI * 0.5 - wa - 0.1, PI * 0.5 + wa + 0.1, 12, _flat(Color(0.03, 0.03, 0.03), 0.0, 0.9), c, plant)   # the voids between pellets
	var ball := _flat(Color(0.76, 0.74, 0.68), 0.0, 0.45)
	_pellets(c, r - 0.04, yb0, yb0 + ib, PI * 0.5 - wa, PI * 0.5 + wa, 0.034, ball, 1)
	_pellets(c, r - 0.04, yb1, yb1 + ib, PI * 0.5 - wa, PI * 0.5 + wa, 0.034, ball, 2)
	var mats: Array = []; var n := clampi(int(depth / 0.18), 3, 10)
	for k in n:   # top (inlet) to bottom
		var m := _pellet_mat(CAT_COL.get(cat, Color(0.3, 0.32, 0.28)))
		_pellets(c, r - 0.03, yb1 - depth * float(k + 1) / n, yb1 - depth * float(k) / n, PI * 0.5 - wa, PI * 0.5 + wa, 0.026, m, 10 + k)
		mats.append(m)
	_box(Vector3(2.0 * r * sin(wa), 0.03, 0.04), c + Vector3(0, yb0 - 0.015, r * cos(wa) - 0.05), M.steel_dull, plant)   # the support grid's edge
	# the window: quartz in a bolted frame, two vertical bars and two curved rails
	var glass := _flat(Color(0.85, 0.92, 0.95, 0.1), 0.0, 0.04); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.metallic_specular = 0.7
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED   # 0.13 (Sigrid: "no glass in the window"): _arc's outward winding faced away, so the quartz was culled
	_arc(r + 0.012, wy0, wy1, PI * 0.5 - wa, PI * 0.5 + wa, 12, glass, c, plant)
	for sg in [-1.0, 1.0]:
		var a: float = PI * 0.5 + sg * wa
		var bar := _box(Vector3(0.09, wy1 - wy0 + 0.12, 0.05), c + Vector3(cos(a) * (r + 0.03), (wy0 + wy1) * 0.5, sin(a) * (r + 0.03)), M.steel_dull, plant); bar.rotation.y = -a + PI * 0.5
		var yy := wy0 + 0.05
		while yy < wy1: _cyl(0.012, 0.03, c + Vector3(cos(a) * (r + 0.06), yy, sin(a) * (r + 0.06)), M.black, plant, -1.0, 6).rotation = Vector3(PI * 0.5, -a + PI * 0.5, 0); yy += 0.16
	for yy2 in [wy0 - 0.03, wy1 + 0.03]: _arc(r + 0.035, yy2 - 0.035, yy2 + 0.035, PI * 0.5 - wa - 0.05, PI * 0.5 + wa + 0.05, 12, M.steel_dull, c, plant)
	# nozzles: feed in at the top head, product out of the bottom through the skirt's side
	_seg(Vector3(c.x, y0 + h + r * 0.45, c.z), Vector3(c.x, y0 + h + r * 0.45 + 0.35, c.z), 0.07, M.steel_dull, plant); _flange(Vector3(c.x, y0 + h + r * 0.45 + 0.35, c.z), Vector3.UP, 0.07, plant)
	# thermowells down the far side of the window, each with a small readout plate: the bed's profile in numbers
	var tags: Array = []; var plates: Array = []
	for k in 5:
		var ty := yb1 - depth * (0.1 + 0.9 * float(k) / 4.0)   # wells from 10 % depth down to the outlet; the last reads T_out, as the recorder does
		var a2 := PI * 0.5 + wa + 0.32
		var p0 := c + Vector3(cos(a2) * r, ty, sin(a2) * r); var d := Vector3(cos(a2), 0, sin(a2))
		_seg(p0, p0 + d * 0.16, 0.018, M.steel_dull, plant, 8); _cyl(0.035, 0.05, p0 + d * 0.19, M.brass, plant, -1.0, 12).rotation = Vector3(0, 0, PI * 0.5)
		var t := Label3D.new(); t.text = "--"; t.font = load("res://ui/fonts/Archivo-Variable.ttf"); t.font_size = 48; t.pixel_size = 0.0026; t.outline_size = 10; t.outline_modulate = Color(0, 0, 0, 0.9)
		t.pixel_size = 0.0026 if tier != "compat" else 0.0036   # 0.13 (Sigrid): compat tags were 12 px
		t.modulate = Color(1.0, 0.86, 0.6); t.position = p0 + d * 0.48 + Vector3(0, 0.0, 0.02); t.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; t.double_sided = true; t.sorting_offset = 0.05; plant.add_child(t); tags.append(t)
		_seg(p0 + d * 0.21, p0 + d * 0.36, 0.01, M.steel_dull, plant, 6)   # the lead to the readout, ending short of the plate
		var pq := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.34, 0.15) * (1.0 if tier != "compat" else 1.35); pq.mesh = qm
		var pm := _flat(Color(0.05, 0.05, 0.06, 0.8), 0.0, 0.6); pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pq.material_override = pm; pq.position = t.position; plant.add_child(pq); plates.append(pq); t.visible = false; pq.visible = false   # round 3: the thermowell numbers show only on hover or selection, like the name tags   # the readout plate: dark, so the number reads against the shell and the glow
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 2.5; l.position = c + Vector3(0, (yb0 + yb1) * 0.5, r + 0.7); plant.add_child(l)
	# the sight-glass lamp: a small flood on a bracket over the window, lighting the charge from outside, as plants light their sight glasses
	var lp := c + Vector3(0, wy1 + 0.25, r + 0.45)
	_seg(c + Vector3(0, wy1 + 0.25, r), lp, 0.015, M.steel_dull, plant, 8); _cyl(0.07, 0.1, lp, M.black, plant, 0.05, 16)
	var sl := SpotLight3D.new(); sl.light_color = Color(1.0, 0.94, 0.85); sl.light_energy = 2.2 if tier != "compat" else 1.2; sl.spot_range = wy1 - wy0 + 1.2; sl.spot_angle = 26.0; sl.light_specular = 0.2; sl.spot_attenuation = 0.4
	# 0.13 (Sigrid): the lamp washed the cold top layer brighter than the hot ones below; it is dimmer now and aimed at the lower part, so the glow sets the brightness
	sl.position = lp + Vector3(0, -0.05, 0); plant.add_child(sl); sl.look_at(c + Vector3(0, wy0 + (wy1 - wy0) * 0.3, 0.0), Vector3.UP)
	_beds[id] = {"mats": mats, "tags": tags, "plates": plates, "light": l, "depth": depth, "h": y0 + h + r * 0.45 + 0.4, "r": r}

## The bed's temperatures from the engine: T(depth) from T_in to T_out, the steep part near the inlet (an adiabatic bed converts most where it is coldest and
## the rate is still far from the ceiling). Below 450 C the pellets show their own colour; above it they glow (the hall's blackbody ramp).
func _beds_live(info: Dictionary, running: bool) -> void:
	for id in _beds:
		var b: Dictionary = _beds[id]; var inf: Dictionary = info.get(id, {})
		var ti := float(inf.get("T_in", 0.0)); var to := float(inf.get("T_out", 0.0))
		var ok := running and ti > 0.0 and to > 0.0
		var emax := 0.0
		var n: int = (b.mats as Array).size()
		for k in n:
			var z := (float(k) + 0.5) / float(n); var T := ti + (to - ti) * (1.0 - exp(-3.0 * z)) / (1.0 - exp(-3.0))
			var bb: Array = _blackbody(T) if ok else [Color(0.55, 0.07, 0.02), 0.0]
			var m: StandardMaterial3D = b.mats[k]; m.emission = bb[0]; m.emission_energy_multiplier = float(bb[1]) * 0.75; emax = maxf(emax, float(bb[1]))
		for k2 in (b.tags as Array).size():
			var z2 := 0.1 + 0.9 * float(k2) / 4.0; var T2 := ti + (to - ti) * (1.0 - exp(-3.0 * z2)) / (1.0 - exp(-3.0))
			(b.tags[k2] as Label3D).text = ("%d °C" % roundi(T2 - 273.15)) if ok else "--"
		(b.light as OmniLight3D).light_energy = emax * 1.6

## 0.13 (L18, the oxygen rig): a jacketed glass batch reactor on a steel frame. Through the glass: the hydrogen peroxide (clear, faintly blue), and the oxygen the
## catalyst frees as bubbles and a foam head; no catalyst barely fizzes, iodide fizzes, catalase foams. A stirrer motor on the lid, a vent line for the oxygen.
const KETTLE_ACT := {"none": 0.04, "iodide": 0.45, "catalase": 1.0}
func _kettle(id: String, c: Vector3, u: Dictionary) -> void:
	var cat := str(u.get("catalystId", "none")) if u.get("catalystId") != null else "none"
	var r := 0.42; var y0 := 0.85; var h := 1.0
	for lx in [-1.0, 1.0]: for lz in [-1.0, 1.0]: _box(Vector3(0.06, 2.3, 0.06), c + Vector3(lx * 0.62, 1.15, lz * 0.62), M.steel_dull, plant)   # the frame
	for yy in [0.75, 2.0]:
		for sg in [-1.0, 1.0]: _box(Vector3(1.3, 0.05, 0.05), c + Vector3(0, yy, sg * 0.62), M.steel_dull, plant); _box(Vector3(0.05, 0.05, 1.3), c + Vector3(sg * 0.62, yy, 0), M.steel_dull, plant)
	var glass := _flat(Color(0.82, 0.9, 0.94, 0.16), 0.0, 0.05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cyl(r + 0.06, h, c + Vector3(0, y0 + h * 0.5, 0), glass, plant, -1.0, 40)   # the jacket
	_cyl(r, h + 0.08, c + Vector3(0, y0 + h * 0.5 + 0.04, 0), glass, plant, -1.0, 40)   # the vessel wall
	_sph(r, c + Vector3(0, y0, 0), glass, plant, true).rotation_degrees.x = 180   # its round bottom
	var liq := _flat(Color(0.32, 0.5, 0.62, 0.62), 0.0, 0.08); liq.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lh := h * 0.62
	_cyl(r - 0.012, lh, c + Vector3(0, y0 + lh * 0.5, 0), liq, plant, -1.0, 32); _sph(r - 0.012, c + Vector3(0, y0, 0), liq, plant, true).rotation_degrees.x = 180
	# the foam head: dense white over the darker liquid, lit from inside a little so it reads through the glass; its height is the reaction rate (Sigrid 0.13)
	var fm := _flat(Color(0.78, 0.79, 0.79, 0.94), 0.0, 0.95, Color(0.9, 0.93, 0.95), 0.35); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var foam := _cyl(r - 0.03, 0.02, c + Vector3(0, y0 + lh + 0.01, 0), fm, plant, -1.0, 32)
	fm.albedo_color.a = 0.55
	# the foam's skin: bubbles of mixed size against the glass and over the top, revealed from the liquid line up as the head grows (Sigrid 0.13: a smooth cylinder read as a plastic tub)
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var sm := SphereMesh.new(); sm.radius = 0.02; sm.height = 0.04; sm.radial_segments = 8; sm.rings = 5; mm.mesh = sm
	var nb := 900; mm.instance_count = nb
	for i in nb:
		var fy := float(i) / float(nb) * 0.32; var a := rng.randf() * TAU; var sc := rng.randf_range(0.5, 1.6)
		var rr := r - 0.02 - (0.0 if rng.randf() < 0.75 else rng.randf_range(0.0, r - 0.05))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), Vector3(cos(a) * rr, fy, sin(a) * rr)))
		var v := rng.randf_range(0.82, 1.0); mm.set_instance_color(i, Color(v, v, v * 1.02))
	var bm := _flat(Color(0.8, 0.8, 0.8, 0.85), 0.0, 0.15); bm.vertex_color_use_as_albedo = true; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.metallic_specular = 0.8
	var froth := MultiMeshInstance3D.new(); froth.multimesh = mm; froth.material_override = bm; froth.position = c + Vector3(0, y0 + lh, 0); plant.add_child(froth)
	mm.visible_instance_count = 0
	_cyl(r + 0.1, 0.06, c + Vector3(0, y0 + h + 0.1, 0), M.steel, plant, -1.0, 40)   # the lid flange and the clamp ring
	_cyl(r + 0.12, 0.03, c + Vector3(0, y0 - 0.02, 0), M.steel_dull, plant, -1.0, 40)
	_cyl(0.12, 0.3, c + Vector3(0, y0 + h + 0.3, 0), M.enamel_blue, plant); _cyl(0.09, 0.12, c + Vector3(0, y0 + h + 0.5, 0), M.steel_dull, plant)   # stirrer motor
	_seg(c + Vector3(0, y0 + 0.15, 0), c + Vector3(0, y0 + h + 0.15, 0), 0.012, M.steel, plant)   # the shaft
	for k in 3: var a := k * TAU / 3.0; _box(Vector3(0.22, 0.02, 0.05), c + Vector3(cos(a) * 0.1, y0 + 0.2, sin(a) * 0.1), M.steel, plant).rotation.y = -a   # impeller
	_pipe([c + Vector3(0.22, y0 + h + 0.13, 0), c + Vector3(0.22, y0 + h + 0.55, 0), c + Vector3(0.8, y0 + h + 0.55, 0)], 0.025, M.steel, plant, false)   # the oxygen line
	for sg2 in [-1.0, 1.0]: _seg(c + Vector3(sg2 * (r + 0.06), y0 + 0.2 + (0.6 if sg2 > 0 else 0.0), 0), c + Vector3(sg2 * (r + 0.3), y0 + 0.2 + (0.6 if sg2 > 0 else 0.0), 0), 0.02, M.paint_green, plant)   # jacket water in and out
	var lbl := Label3D.new(); lbl.text = {"none": "NO CATALYST", "iodide": "IODIDE", "catalase": "CATALASE"}.get(cat, cat.to_upper()); lbl.font = load("res://ui/fonts/Archivo-Variable.ttf")
	lbl.font_size = 40; lbl.pixel_size = 0.0016; lbl.outline_size = 0; lbl.modulate = Color(0.08, 0.09, 0.1); lbl.shaded = true; lbl.position = c + Vector3(0, 0.75, 0.66); plant.add_child(lbl)
	_box(Vector3(0.42, 0.09, 0.01), c + Vector3(0, 0.75, 0.652), _flat(Color(0.76, 0.72, 0.5), 0.2, 0.5), plant)
	var bub := _particles(c + Vector3(0, y0 + 0.08, 0), 220, 1.2, Vector3(0, 0.5, 0), 8.0, 0.05, Color(1.0, 1.0, 1.0, 0.95), plant, 1.4)
	(bub.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; (bub.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(r * 0.6, 0.05, r * 0.6)
	(bub.process_material as ParticleProcessMaterial).gravity = Vector3.ZERO; bub.emitting = false
	var rim := SpotLight3D.new(); rim.light_color = Color(0.85, 0.92, 1.0); rim.light_energy = 6.0 if tier != "compat" else 3.0; rim.spot_range = 4.0; rim.spot_angle = 22.0; rim.light_specular = 1.0
	rim.position = c + Vector3(-1.2, y0 + h + 1.4, -1.0); plant.add_child(rim); rim.look_at(c + Vector3(0, y0 + h * 0.7, 0), Vector3.UP)   # the rim light that draws the glass edge
	var key := SpotLight3D.new(); key.light_color = Color(1.0, 0.95, 0.88); key.light_energy = 4.0 if tier != "compat" else 2.0; key.spot_range = 5.0; key.spot_angle = 30.0; key.light_specular = 0.6; key.shadow_enabled = tier != "compat"
	key.position = c + Vector3(1.0, y0 + h + 1.8, 1.6); plant.add_child(key); key.look_at(c + Vector3(0, y0 + h * 0.6, 0), Vector3.UP)
	_kettles[id] = {"bub": bub, "foam": foam, "froth": mm, "act": float(KETTLE_ACT.get(cat, 0.3)), "top": y0 + lh, "c": c}

func _kettles_live(info: Dictionary, running: bool) -> void:
	for id in _kettles:
		var k: Dictionary = _kettles[id]; var x := float((info.get(id, {}) as Dictionary).get("X", 0.0))
		var act: float = float(k.act) * clampf(x * 1.2, 0.0, 1.0) if running else 0.0
		var bub := k.bub as GPUParticles3D; bub.emitting = act > 0.02; bub.amount_ratio = clampf(act, 0.05, 1.0)
		var f := k.foam as MeshInstance3D; var th := 0.008 + 0.3 * act
		(f.mesh as CylinderMesh).height = th; f.position = (k.c as Vector3) + Vector3(0, float(k.top) + th * 0.5, 0)
		var fmm := k.froth as MultiMesh; fmm.visible_instance_count = int(float(fmm.instance_count) * clampf(th / 0.32, 0.0, 1.0)) if act > 0.02 else 0

## 0.13 (L09, the exam bench), rebuilt after Sigrid's 0.13 score ("a school desk, a stovepipe through a paint tin"): a laboratory bench in the hall under its
## own lamp, with the three fixtures the exam compares. Left: the flow calorimeter (the engine's isothermal reactor: CH4 and O2 burn at 25 C and its duty is the
## heat at constant pressure): a silvered Dewar in a clear water jacket with a stirrer, a thermometer and the small gas flame in its glass chimney. Middle: the bomb
## calorimeter (constant volume): the instrument cabinet with its lid and screen, the steel oxygen bomb in its stand beside it, the O2 cylinder with a regulator.
## Right: a clamshell tube furnace on the bench; the quartz work tube's ends glow with the furnace temperature the level reports, its controller reads it.
## Pass 2 (AUDIT step 3): a bench job is lab work, so the bench stands in the kid's lab corner, not loose in the plant hall: a partition behind it with a
## whiteboard of working (an axis, a curve, lines of sums), a shelf of glassware and a microscope, a warm pendant lamp and a lab floor mat. Procedural + CC0 kit.
func _lab_corner(c: Vector3, w := 9.0) -> void:
	var zb := c.z - 2.1
	var panel := _flat(Color(0.3, 0.34, 0.37), 0.1, 0.7)
	var xl := c.x + 0.6 - w * 0.5; var xm := c.x + 0.2; var xr := c.x + 0.6 + w * 0.5
	_box(Vector3(xm - xl, 3.3, 0.12), Vector3((xl + xm) * 0.5, 1.65, zb), panel, plant)   # partition behind the whiteboard
	_box(Vector3(xr - xm, 0.9, 0.12), Vector3((xm + xr) * 0.5, 0.45, zb), panel, plant)   # sweep 4 (Sigrid: the bench stood before a flat grey wall): the rest is glazed onto the hall, a kick panel under the glass
	_box(Vector3(xr - xm, 2.4, 0.02), Vector3((xm + xr) * 0.5, 2.1, zb), M.glass, plant)
	var nm := int((xr - xm) / 1.2)
	for k in nm + 1: _box(Vector3(0.06, 2.4, 0.1), Vector3(xm + (xr - xm) * float(k) / float(nm), 2.1, zb), M.black, plant)   # mullions
	_box(Vector3(xr - xm, 0.06, 0.1), Vector3((xm + xr) * 0.5, 0.92, zb), M.black, plant)   # sill
	var win := SpotLight3D.new(); win.light_color = Color(0.78, 0.86, 1.0); win.light_energy = 3.0; win.spot_range = 7.0; win.spot_angle = 55.0; win.shadow_enabled = false   # light through the glass from the hall side: the bench's key light
	var wp := Vector3((xm + xr) * 0.5, 2.6, zb - 1.6); win.transform = Transform3D(Basis.looking_at(Vector3(c.x, 0.9, c.z) - wp, Vector3.UP), wp); plant.add_child(win)
	_box(Vector3(w, 0.1, 0.16), Vector3(c.x + 0.6, 3.3, zb), M.black, plant)   # its head rail
	for k in 2: _box(Vector3(0.08, 3.3, 0.16), Vector3(c.x + 0.6 - w * 0.5 + k * w, 1.65, zb + 0.02), M.black, plant)   # end posts
	for bx in [1.6, 3.6]: _box(Vector3(0.04, 0.25, 0.28), Vector3(c.x + bx, 1.56, zb + 0.16), M.black, plant)   # shelf brackets
	var wb := Vector3(c.x - 1.6, 1.95, zb + 0.08)
	_box(Vector3(2.6, 1.3, 0.03), wb, _flat(Color(0.92, 0.93, 0.92), 0.0, 0.35), plant)   # whiteboard
	_box(Vector3(2.7, 0.04, 0.06), wb + Vector3(0, -0.67, 0.02), M.steel_dull, plant)   # pen tray
	var ink := _flat(Color(0.08, 0.2, 0.45), 0.0, 0.5); var red := _flat(Color(0.6, 0.1, 0.08), 0.0, 0.5)
	_box(Vector3(0.012, 0.9, 0.005), wb + Vector3(-1.05, -0.05, 0.02), ink, plant); _box(Vector3(1.0, 0.012, 0.005), wb + Vector3(-0.55, -0.49, 0.02), ink, plant)   # axes
	for i in 12:   # a rising curve that levels off (the approach to equilibrium)
		var x0 := -1.0 + i * 0.08; var x1 := x0 + 0.08
		var y0 := -0.48 + 0.8 * (1.0 - exp(-float(i) / 3.5)); var y1 := -0.48 + 0.8 * (1.0 - exp(-float(i + 1) / 3.5))
		_seg(wb + Vector3(x0, y0, 0.022), wb + Vector3(x1, y1, 0.022), 0.006, red, plant, 4)
	for j in 6: _box(Vector3(0.9 - (j % 3) * 0.15, 0.012, 0.005), wb + Vector3(0.6 - (j % 3) * 0.07, 0.45 - j * 0.15, 0.02), ink, plant)   # lines of working
	_box(Vector3(2.4, 0.04, 0.32), Vector3(c.x + 2.6, 1.7, zb + 0.18), M.steel_dull, plant)   # shelf
	Kit.prop("chemistry_set", plant, Vector3(c.x + 2.1, 1.72, zb + 0.2), 0.45, 0.2)
	Kit.prop("industrial_microscope", plant, Vector3(c.x + 3.3, 1.72, zb + 0.22), 0.48, -0.3)
	_box(Vector3(w - 0.4, 0.008, 4.4), Vector3(c.x + 0.6, 0.004, c.z + 0.1), _flat(Color(0.16, 0.2, 0.24), 0.0, 0.6), plant)   # lab floor mat
	var lamp := SpotLight3D.new(); lamp.light_color = Color(1.0, 0.86, 0.66); lamp.light_energy = 5.0; lamp.spot_range = 6.0; lamp.spot_angle = 50.0
	lamp.position = Vector3(c.x + 0.6, 3.4, c.z + 0.3); lamp.rotation_degrees = Vector3(-90, 0, 0); lamp.shadow_enabled = true; plant.add_child(lamp)
	_cyl(0.3, 0.18, Vector3(c.x + 0.6, 3.5, c.z + 0.3), M.black, plant); _seg(Vector3(c.x + 0.6, 3.6, c.z + 0.3), Vector3(c.x + 0.6, 6.0, c.z + 0.3), 0.01, M.black, plant, 4)

func _calorimeter_bench(id: String, c: Vector3) -> void:
	_lab_corner(c)
	var top := 0.92
	var resin := _flat(Color(0.2, 0.22, 0.23), 0.0, 0.45)   # epoxy resin top
	var frame := _coat(Color(0.52, 0.54, 0.56), 0.35, 0.5, 0.5, 0.3)   # powder-coated steel frame
	_box(Vector3(3.6, 0.05, 1.0), c + Vector3(0.6, top, 0), resin, plant)
	_box(Vector3(3.6, 0.012, 0.02), c + Vector3(0.6, top + 0.026, 0.5), _flat(Color(0.3, 0.32, 0.33), 0.0, 0.3), plant)   # the drip lip
	for lx in [-1.15, 2.35]: for lz in [-0.45, 0.45]: _box(Vector3(0.05, top - 0.03, 0.05), c + Vector3(lx, (top - 0.03) * 0.5, lz), frame, plant)
	for lx2 in [-1.15, 2.35]: _box(Vector3(0.05, 0.05, 0.95), c + Vector3(lx2, 0.15, 0), frame, plant)
	_box(Vector3(3.5, 0.05, 0.05), c + Vector3(0.6, 0.15, -0.45), frame, plant)
	_box(Vector3(3.6, 0.9, 0.04), c + Vector3(0.6, top + 0.45, -0.52), _flat(Color(0.42, 0.44, 0.45), 0.0, 0.7), plant)   # the backboard: mid grey, so the lamp does not make it the brightest thing (Sigrid 0.13)
	_box(Vector3(3.6, 0.03, 0.22), c + Vector3(0.6, top + 0.62, -0.4), frame, plant)   # a shelf with reagent bottles
	var amber := _flat(Color(0.42, 0.22, 0.06, 0.85), 0.0, 0.12); amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var clear := _flat(Color(0.88, 0.93, 0.95, 0.35), 0.0, 0.08); clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 9:
		var bx := -0.9 + i * 0.36
		_cyl(0.045, 0.16, c + Vector3(bx, top + 0.715, -0.4), amber if i % 3 != 1 else clear, plant, -1.0, 16); _cyl(0.025, 0.03, c + Vector3(bx, top + 0.81, -0.4), M.black, plant, -1.0, 12)
	# the bench lamp: an angled arm and a shade, its spot the scene's key light
	var lb := c + Vector3(-0.85, top + 0.03, 0.25)
	_cyl(0.08, 0.03, lb, M.black, plant); _seg(lb, lb + Vector3(0.0, 0.55, -0.15), 0.012, M.black, plant); _seg(lb + Vector3(0.0, 0.55, -0.15), lb + Vector3(0.35, 0.75, 0.0), 0.012, M.black, plant)
	_cyl(0.12, 0.14, lb + Vector3(0.4, 0.7, 0.0), _flat(Color(0.2, 0.32, 0.26), 0.3, 0.4), plant, 0.04, 20)
	var key := SpotLight3D.new(); key.light_color = Color(1.0, 0.92, 0.8); key.light_energy = 3.0 if tier != "compat" else 1.5; key.spot_range = 3.5; key.spot_angle = 55.0; key.light_specular = 0.3; key.shadow_enabled = tier != "compat"
	key.position = lb + Vector3(0.4, 0.66, 0.0); plant.add_child(key); key.look_at(c + Vector3(0.6, top, 0.05), Vector3.UP)
	# 1. the flow calorimeter
	var dw := c + Vector3(-0.35, top + 0.025, 0.05)
	var jacket := _flat(Color(0.8, 0.9, 0.95, 0.22), 0.0, 0.04); jacket.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cyl(0.19, 0.4, dw + Vector3(0, 0.2, 0), jacket, plant, -1.0, 32)
	_cyl(0.13, 0.36, dw + Vector3(0, 0.19, 0), _flat(Color(0.78, 0.8, 0.82), 1.0, 0.14), plant, -1.0, 32)   # the silvered Dewar
	_cyl(0.2, 0.025, dw + Vector3(0, 0.41, 0), M.black, plant, -1.0, 32)
	var ther := _seg(dw + Vector3(0.08, 0.3, 0), dw + Vector3(0.08, 0.55, 0), 0.0045, _flat(Color(0.75, 0.08, 0.06), 0.0, 0.4, Color(0.6, 0.05, 0.03), 0.4), plant, 8)
	_seg(dw + Vector3(0.08, 0.3, 0), dw + Vector3(0.08, 0.85, 0), 0.008, clear, plant, 8)   # the thermometer
	_cyl(0.045, 0.1, dw + Vector3(-0.07, 0.62, 0), M.enamel_blue, plant); _seg(dw + Vector3(-0.07, 0.57, 0), dw + Vector3(-0.07, 0.15, 0), 0.004, M.steel, plant)   # stirrer
	_seg(dw + Vector3(0.0, 0.42, 0.0), dw + Vector3(0.0, 0.62, 0.0), 0.022, clear, plant, 16)   # the glass chimney over the burner jet
	var fl := _flat(Color(0.3, 0.5, 1.0), 0.0, 0.5, Color(0.35, 0.55, 1.0), 2.5); fl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fl.albedo_color.a = 0.7
	var flame := _cyl(0.0, 0.05, dw + Vector3(0, 0.47, 0), fl, plant, 0.012, 12)   # the small blue methane flame
	_pipe([dw + Vector3(0.0, 0.62, 0.0), dw + Vector3(0.0, 0.7, 0.0), dw + Vector3(-0.5, 0.7, 0.3), dw + Vector3(-0.75, 0.0, 0.3)], 0.006, M.brass, plant, false)
	# 2. the bomb calorimeter: the cabinet, its lid and screen, the bomb in its stand, the O2 cylinder and regulator
	var bc := c + Vector3(0.6, top + 0.025, 0.0)
	_box(Vector3(0.55, 0.34, 0.45), bc + Vector3(0, 0.17, 0), _enamel(Color(0.36, 0.42, 0.46)), plant)
	_cyl(0.13, 0.04, bc + Vector3(-0.1, 0.36, 0.0), M.steel, plant, -1.0, 28)   # the bucket lid
	var scr := _box(Vector3(0.2, 0.13, 0.015), bc + Vector3(0.15, 0.3, 0.2), _flat(Color(0.03, 0.05, 0.06), 0.2, 0.2, Color(0.15, 0.45, 0.6), 0.6), plant); scr.rotation_degrees.x = -25.0
	var bomb := c + Vector3(1.0, top + 0.025, 0.15)
	_cyl(0.09, 0.02, bomb, M.steel_dull, plant); _cyl(0.06, 0.2, bomb + Vector3(0, 0.12, 0), M.ss, plant, -1.0, 24); _cyl(0.07, 0.04, bomb + Vector3(0, 0.24, 0), M.ss, plant, -1.0, 24)
	_cyl(0.012, 0.04, bomb + Vector3(0.025, 0.28, 0), M.brass, plant); _cyl(0.012, 0.04, bomb + Vector3(-0.025, 0.28, 0), M.brass, plant)   # the valve and the electrode
	var oc := c + Vector3(1.0, 0.0, -0.75)   # the oxygen cylinder by the bench, chained
	_cyl(0.11, 1.3, oc + Vector3(0, 0.65, 0), M.paint_green, plant); _sph(0.11, oc + Vector3(0, 1.3, 0), M.paint_green, plant, true); _cyl(0.03, 0.08, oc + Vector3(0, 1.43, 0), M.brass, plant)
	var gm := _gauge(oc + Vector3(0.0, 1.5, 0.06), Vector3(0, 0, 1), plant, 0.0, 0.05)
	_pipe([oc + Vector3(0, 1.47, 0), oc + Vector3(0.0, 1.47, 0.4), bomb + Vector3(0.025, 0.32, 0)], 0.005, M.steel, plant, false)
	# 3. the tube furnace: a clamshell body on feet, the split line and hinges, the quartz work tube through it, the controller
	var tf := c + Vector3(1.85, top + 0.025, 0.0)
	var body: Material = _enamel(Color(0.4, 0.4, 0.37))
	for sgx in [-0.18, 0.18]: _box(Vector3(0.06, 0.12, 0.3), tf + Vector3(sgx, 0.06, 0), M.black, plant)
	var sh1 := _cyl(0.2, 0.5, tf + Vector3(0, 0.3, 0), body, plant, -1.0, 32); sh1.rotation_degrees.z = 90
	_box(Vector3(0.5, 0.012, 0.42), tf + Vector3(0, 0.3, 0), M.black, plant)   # the split line
	for hx in [-0.15, 0.15]: _cyl(0.015, 0.06, tf + Vector3(hx, 0.3, -0.2), M.steel_dull, plant).rotation_degrees.z = 90
	_box(Vector3(0.08, 0.04, 0.05), tf + Vector3(0, 0.5, 0.0), M.black, plant)   # the latch handle
	var tube := _cyl(0.045, 1.0, tf + Vector3(0, 0.3, 0), clear, plant, -1.0, 20); tube.rotation_degrees.z = 90
	var bore := _flat(Color(0.25, 0.1, 0.05), 0.0, 0.8); bore.emission_enabled = true; bore.emission = Color(0.55, 0.07, 0.02); bore.emission_energy_multiplier = 0.0
	for sgx2 in [-1.0, 1.0]:
		var e := _cyl(0.043, 0.02, tf + Vector3(sgx2 * 0.252, 0.3, 0), bore, plant, -1.0, 20); e.rotation_degrees.z = 90   # the glowing core seen down the tube
		var ec := _torus(0.05, 0.01, tf + Vector3(sgx2 * 0.26, 0.3, 0), bore, plant); ec.rotation_degrees.z = 90
	var ctl := tf + Vector3(0.48, 0.0, 0.1)
	_box(Vector3(0.24, 0.3, 0.28), ctl + Vector3(0, 0.15, 0), _flat(Color(0.25, 0.27, 0.3), 0.3, 0.45), plant)
	_box(Vector3(0.16, 0.06, 0.01), ctl + Vector3(0, 0.22, 0.142), _flat(Color(0.02, 0.02, 0.02), 0.2, 0.3), plant)
	var rd := Label3D.new(); rd.text = "25 °C"; rd.font_size = 40; rd.pixel_size = 0.0012; rd.modulate = Color(1.0, 0.3, 0.15); rd.outline_size = 0; rd.position = ctl + Vector3(0, 0.22, 0.149); plant.add_child(rd)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 0.9; l.position = tf + Vector3(0.0, 0.3, 0.0); plant.add_child(l)
	_bench = {"ther": ther, "dw": dw, "gauge": gm, "furnace": bore, "flight": l, "fread": rd, "flame": flame}

## L09's furnace unit (the engine's stack) stands on the bench above (_calorimeter_bench), so its own place in the hall stays empty: a duct there fell through the bench.
func _lab_furnace(_id: String, _c: Vector3) -> void:
	pass

func _bench_live(running: bool) -> void:
	if _bench.is_empty() or app == null or app.b == null: return
	var li = app.b.q("levelInfo"); var T := 298.15
	if li is Dictionary and li.get("secondary") is Dictionary and str(li.secondary.get("key", "")) == "furnace_k" and not bool(li.secondary.get("pending", true)): T = float(li.secondary.get("value", 298.15))
	var fr = li.get("firstRun") if li is Dictionary else null   # while the first run replays, the furnace climbs with the recorder's clock (the engine's ramp is linear), not at its end value
	if fr is Dictionary and float(fr.get("len", 0.0)) > 0.0: T = 298.15 + (T - 298.15) * clampf(float(fr.get("t", 0.0)) / float(fr.len), 0.0, 1.0)
	if _bench.has("furnace"):
		var bb := _blackbody(T) if running else [Color(0.55, 0.07, 0.02), 0.0]
		var t := clampf((T - 900.0) / 1500.0, 0.0, 1.0)
		var col: Color = (bb[0] as Color).lerp(Color(1.0, 0.85, 0.55), t)   # past orange it goes yellow-white: 2400 K is a white heat
		(_bench.furnace as StandardMaterial3D).emission = col; (_bench.furnace as StandardMaterial3D).emission_energy_multiplier = float(bb[1]) * (1.0 + t)
		(_bench.flight as OmniLight3D).light_energy = float(bb[1]) * 0.5
		(_bench.fread as Label3D).text = "%d °C" % roundi(T - 273.15)
	if _bench.has("gauge"): (_bench.gauge as ShaderMaterial).set_shader_parameter("value", 0.75 if running else 0.0)

# ---- 0.14: chapter 5 (the loop) and chapter 6 (containment) ---------------------------------------------------------------------------------------
var _levels := {}    ## unit id -> {liq: MeshInstance3D, y0, h, kind} a gauge glass whose liquid column follows the engine (flash: 1 - beta; fermenter, column sump: level)
var _towers := {}    ## column / absorber id -> {tags: [Label3D], mats: [...], kind}
var _reliefs := {}   ## relief id -> {jet: GPUParticles3D}
var _cstr := {}      ## cstr id -> {dial: ShaderMaterial, glow: StandardMaterial3D, light: OmniLight3D, jet: GPUParticles3D}

## A level gauge: a glass tube on two isolation valves beside a vessel wall, the liquid column inside set by set_level (0..1 of the span). Faces +z.
func _gauge_glass(p: Vector3, h: float, liq_col: Color) -> MeshInstance3D:
	var glass := _flat(Color(0.85, 0.92, 0.95, 0.22), 0.0, 0.05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for yy in [0.0, h]:
		_seg(p + Vector3(0, yy, -0.18), p + Vector3(0, yy, 0.0), 0.022, M.steel_dull, plant, 8); _cyl(0.04, 0.07, p + Vector3(0, yy, 0.0), M.brass, plant, -1.0, 12)
	_box(Vector3(0.09, h, 0.02), p + Vector3(0, h * 0.5, -0.04), M.steel_dull, plant)   # the backing strip
	_cyl(0.028, h, p + Vector3(0, h * 0.5, 0.0), glass, plant, -1.0, 12)
	var lm := _flat(liq_col, 0.0, 0.1); lm.emission_enabled = true; lm.emission = liq_col * 0.35; lm.emission_energy_multiplier = 0.4   # a lit glass reads at hall distance
	var liq := _cyl(0.022, h, p + Vector3(0, h * 0.5, 0.0), lm, plant, -1.0, 10)
	return liq

func _set_level(e: Dictionary, f: float) -> void:
	var liq := e.liq as MeshInstance3D; var h := float(e.h) * clampf(f, 0.02, 0.98)
	(liq.mesh as CylinderMesh).height = h; liq.position.y = float(e.y0) + h * 0.5

## 0.14 (chapters 5-6): a vertical flash drum (the loop's ammonia catch pot, L22's methanol separator, L27's knock-out drum): a shell on a skirt with a gauge
## glass whose liquid column is the liquid fraction the engine reports (1 - beta), frost on the shell when it runs below 0 C, a demister pad nozzle on top.
func _flash(id: String, c: Vector3, u: Dictionary) -> void:
	var pr: Dictionary = u.get("params", {}) if u.get("params", {}) is Dictionary else {}
	var cold := float(pr.get("T", 300.0)) < 273.15
	var sh := _shader("steel", {"rough_base": 0.4, "frost": 0.55 if cold else 0.0, "frost_h": 1.6, "metallic": 0.6}) if cold else _shader("steel", {"rough_base": 0.36, "metallic": 0.75, "blotch": 0.15})
	_vessel(c, 0.75, 3.2, sh, plant, {"base": 0.9, "manway_ang": PI * 0.85})
	var liq := _gauge_glass(c + Vector3(0.0, 1.3, 0.95), 2.4, Color(0.75, 0.86, 0.95) if cold else Color(0.7, 0.62, 0.35))
	_levels[id] = {"liq": liq, "y0": 1.3, "h": 2.4, "kind": "flash"}

## 0.14 (L22): the methanol converter as plants build it: a vertical multitubular reactor (catalyst in the tubes, boiling water round them) under its steam drum.
## 11-29 (Sigrid): the shell is jacketed insulation with band straps on a concrete plinth with anchor bolts; a bolted inspection port shows a 30-tube bundle lit by a
## lamp (the tubes run at 250-280 C: they do not glow, so the port is lit by the lamp and not by false heat); the steam drum is dark painted steel on a stand, tied to
## the shell by four risers and two downcomers, with a safety valve and vent stack, a level glass and a pressure gauge; thermowells run impulse lines to a transmitter
## box with a dial. The two dials read the engine (tube peak and the coolant's saturation pressure); the steam plume follows the duty the engine reports.
var _tub := {}   ## tubular id -> {"tw": ShaderMaterial (tube peak dial), "drum": ShaderMaterial (steam pressure dial), "Tc": coolant K}
func _rich() -> bool: return tier != "compat" and tier != "low"

## A hex bolt head standing on a face; `dir` is the face normal.
func _bolt(p: Vector3, dir: Vector3, r: float, parent: Node, mat: Material) -> void:
	var b := _cyl(r, r * 0.9, p + dir * r * 0.45, mat, parent, -1.0, 6)
	b.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))

## A concrete plinth with a steel bearing ring and `nb` anchor bolts (stud, washer, nut, a thread's worth showing); the vessel's skirt sinks into it.
func _plinth(c: Vector3, r: float, h: float, nb: int, ring_r: float) -> void:
	var conc := _pbr("concrete_floor_worn_02", 0.5, Color(0.5, 0.54, 0.6))
	_cyl(r, h, c + Vector3(0, h * 0.5, 0), conc, plant, r - 0.05, 48)
	_cyl(r - 0.05, 0.015, c + Vector3(0, h + 0.002, 0), conc, plant, r - 0.09, 48)
	_lathe(PackedVector2Array([Vector2(ring_r - 0.3, 0.0), Vector2(ring_r + 0.16, 0.0), Vector2(ring_r + 0.16, 0.04), Vector2(ring_r - 0.3, 0.04)]), 40, M.steel_dull, c + Vector3(0, h, 0), plant, false)
	var zn := _flat(Color(0.5, 0.5, 0.52), 0.85, 0.4)
	for i in nb:
		var a := TAU * (float(i) + 0.5) / float(nb)
		var p := c + Vector3(cos(a) * ring_r, h + 0.04, sin(a) * ring_r)
		_cyl(0.022, 0.2, p + Vector3(0, 0.1, 0), zn, plant, -1.0, 8)
		_cyl(0.05, 0.03, p + Vector3(0, 0.015, 0), zn, plant, -1.0, 6)
		_cyl(0.045, 0.035, p + Vector3(0, 0.05, 0), zn, plant, -1.0, 6)

## Dark soot and drip streaks over the bottom `frac` of a shell (a thin alpha skin just proud of it).
func _grime(c: Vector3, r: float, y0: float, h: float) -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode blend_mix, depth_draw_never;\nuniform vec3 ctr;\nuniform float y0;\nuniform float h;\nvarying vec3 wp;\nvoid vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() {\n\tfloat ang = atan(wp.x - ctr.x, wp.z - ctr.z);\n\tfloat s = fract(sin(floor(ang * 34.0) * 12.9898) * 43758.5453);\n\tfloat s2 = fract(sin(floor(ang * 9.0 + 3.0) * 78.233) * 12543.17);\n\tfloat t = (wp.y - y0) / h;\n\tfloat a = 1.0 - smoothstep(0.0, 0.45 + 0.55 * s, t);\n\ta *= 0.55 + 0.45 * s2;\n\tALBEDO = vec3(0.06, 0.05, 0.045);\n\tROUGHNESS = 0.95;\n\tMETALLIC = 0.0;\n\tALPHA = clamp(a * 0.85, 0.0, 0.85);\n}\n"
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("ctr", c); m.set_shader_parameter("y0", y0); m.set_shader_parameter("h", h)
	_cyl(r + 0.008, h, Vector3(c.x, y0 + h * 0.5, c.z), m, plant, -1.0, 48)

func _tubular(id: String, c: Vector3, u := {}) -> void:
	var pr: Dictionary = u.get("params", {}) if u.get("params", {}) is Dictionary else {}
	var Tc := float(pr.get("Tc", 523.15))
	var y0 := c.y + 1.0; var H := 5.0; var R := 1.0
	_vessel(c, R, H, M.steel, plant, LADDER.merged({"base": 1.0, "clad": true, "manway_ang": 2.05}))   # jacketed: seams every 0.9 m and a band strap on each
	_plinth(c, 1.75, 0.3, 12, 1.2)
	_grime(c, R, y0, H * 0.15)
	var zn := _flat(Color(0.5, 0.5, 0.52), 0.85, 0.4)
	var dark := _coat(Color(0.2, 0.22, 0.25), 0.22, 0.55, 0.5, 0.25)   # dark painted steel with edge wear: the drum
	# ---- shell nozzles (flanged, some blind), thermowells and the impulse lines to a transmitter box
	for nz in [[0.2, 5.3, false], [1.6, 5.5, true], [3.0, 4.9, false], [3.9, 2.2, true], [5.3, 4.9, false], [4.6, 1.7, false]]:
		var d := Vector3(cos(float(nz[0])), 0.0, sin(float(nz[0])))
		var a0 := Vector3(c.x, c.y + float(nz[1]), c.z) + d * (R - 0.02)
		_seg(a0, a0 + d * 0.42, 0.1, M.steel_dull, plant); _flange(a0 + d * 0.42, d, 0.1, plant)
		if bool(nz[2]): _seg(a0 + d * 0.43, a0 + d * 0.5, 0.17, M.steel_dull, plant, 20)   # a blind cover
	var ta := 2.8
	var td := Vector3(cos(ta), 0.0, sin(ta)); var tt := Vector3(-td.z, 0.0, td.x)
	var bpos := c + td * 1.8 + Vector3(0, 1.5, 0)
	var box := Node3D.new(); box.position = bpos; box.basis = Basis(Quaternion(Vector3.BACK, td)) if absf(td.z - 1.0) > 0.01 else Basis(); plant.add_child(box)
	_seg(c + td * 1.8 + Vector3(0, 0.3, 0), c + td * 1.8 + Vector3(0, 1.35, 0), 0.035, M.steel_dull, plant); _box(Vector3(0.3, 0.03, 0.3), c + td * 1.8 + Vector3(0, 0.315, 0), M.steel_dull, plant)
	var tb := _box(Vector3(0.3, 0.34, 0.2), Vector3.ZERO, _enamel(Color(0.3, 0.32, 0.36)), box)
	for sy in [-1.0, 1.0]: for sx in [-1.0, 1.0]: _bolt(Vector3(sx * 0.12, sy * 0.13, 0.1), Vector3.BACK, 0.014, box, zn)
	_box(Vector3(0.32, 0.03, 0.22), Vector3(0, 0.185, 0), M.paint_grey, box)   # a weather hood
	var dial := _gauge(bpos + td * 0.11 + Vector3(0, 0.02, 0), td, plant, 0.5, 0.075)
	for tw in [[2.9, 0.07], [4.4, -0.07]]:
		var ty: float = tw[0]; var off: float = tw[1]
		var base := c + Vector3(0, ty, 0) + td * (R - 0.02) + tt * off
		_seg(base, base + td * 0.3, 0.035, M.steel_dull, plant); _flange(base + td * 0.3, td, 0.04, plant)
		_seg(base + td * 0.3, base + td * 0.5, 0.022, M.steel_dull, plant)   # the thermowell's head
		var tube := _flat(Color(0.74, 0.74, 0.76), 0.9, 0.3)
		var q0 := base + td * 0.5; var q1 := c + td * 1.62 + tt * off + Vector3(0, ty, 0); var q2 := Vector3(q1.x, bpos.y + 0.16, q1.z); var q3 := bpos + td * 0.0 + tt * off * 0.9 + Vector3(0, 0.17, 0)
		for pq in [[q0, q1], [q1, q2], [q2, Vector3(q3.x, q2.y, q3.z)]]: _seg(pq[0], pq[1], 0.011, tube, plant, 8)
	# ---- the inspection port: a thick bolted frame, a 30-tube bundle, a lamp, tinted rough glass, boiling coolant
	var pang := 1.25   # polar angle of the port: clear of the ladder (0.53), the manway (2.05) and the thermowells (2.8)
	var fz := Vector3(cos(pang), 0, sin(pang))
	var port := Node3D.new(); port.position = c + fz * 0.97 + Vector3(0, 3.4, 0); _port_at = port.position; port.rotation.y = atan2(fz.x, fz.z); plant.add_child(port)
	var W := 0.86; var PH := 2.8
	_box(Vector3(W, PH, 0.02), Vector3(0, 0, -0.1), _flat(Color(0.025, 0.026, 0.03), 0.1, 0.85), port)   # 11-29 (Sigrid round 2): a near-black back plate, so the tubes read as shiny stripes with dark gaps
	var tube_m: Material = _flat(Color(0.82, 0.84, 0.88), 1.0, 0.16)   # polished stainless: the spot's highlight runs down each tube
	for row in 3:   # 3 x 10 staggered tubes
		for i in 10:
			var tx := -0.369 + float(i) * 0.082 + (0.041 if row == 1 else 0.0)
			_cyl(0.027, PH - 0.1, Vector3(tx, 0, 0.03 - float(row) * 0.045), tube_m, port, -1.0, 12)
	for by in [-0.9, 0.0, 0.9]: _box(Vector3(W - 0.04, 0.03, 0.2), Vector3(0, by, -0.01), M.steel_dull, port)   # baffle plates
	for sy in [-1.0, 1.0]: _box(Vector3(W, 0.07, 0.2), Vector3(0, sy * (PH * 0.5 - 0.06), 0.0), M.steel_dull, port)   # tube sheets
	var fr := _coat(Color(0.32, 0.34, 0.37), 0.8, 0.4, 0.5, 0.3)
	for sx in [-1.0, 1.0]: _box(Vector3(0.16, PH + 0.3, 0.22), Vector3(sx * (W * 0.5 + 0.08), 0, 0.0), fr, port)   # the frame: thick, proud of the cladding
	for sy in [-1.0, 1.0]: _box(Vector3(W + 0.32, 0.16, 0.22), Vector3(0, sy * (PH * 0.5 + 0.08), 0.0), fr, port)
	for sx in [-1.0, 1.0]:   # 22 bolt heads on the frame's face
		for k in 7: _bolt(Vector3(sx * (W * 0.5 + 0.08), -PH * 0.5 + 0.1 + float(k) * (PH - 0.2) / 6.0, 0.11), Vector3.BACK, 0.032, port, zn)
	for sy in [-1.0, 1.0]: for k in 4: _bolt(Vector3(-0.3 + float(k) * 0.2, sy * (PH * 0.5 + 0.08), 0.11), Vector3.BACK, 0.032, port, zn)
	var gl := StandardMaterial3D.new(); gl.albedo_color = Color(0.5, 0.58, 0.6, 0.07); gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gl.roughness = 0.4; gl.metallic_specular = 0.25; gl.metallic = 0.0; gl.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(Vector3(W, PH, 0.012), Vector3(0, 0, 0.1), gl, port)   # glass, tinted and a little rough
	# 11-29 (Sigrid round 2: "the port glass reads as an emissive fridge light"): the glass emits nothing. A small caged lamp sits on the top flange bar and hangs a bulb in front
	# of the glass; ONE warm (3200 K) spot from the top inside edge lights the tubes and falls to dark in the lower third. Only the bulb blooms. A cable runs to a junction box.
	var lamp_y := PH * 0.5 + 0.2
	var cage := _flat(Color(0.2, 0.21, 0.23), 0.8, 0.45)
	_box(Vector3(0.2, 0.03, 0.2), Vector3(0, lamp_y - 0.09, 0.12), M.steel_dull, port)    # the lamp's bracket plate on the top flange bar
	_cyl(0.05, 0.03, Vector3(0, lamp_y - 0.07, 0.2), cage, port, -1.0, 16)               # the lamp holder
	for k in 6:   # the guard cage: ring bars round the bulb
		var ca := k * TAU / 6.0
		_seg(Vector3(cos(ca) * 0.06, lamp_y - 0.06, 0.2 + sin(ca) * 0.06), Vector3(cos(ca) * 0.045, lamp_y + 0.16, 0.2 + sin(ca) * 0.045), 0.005, cage, port, 6)
	_torus(0.05, 0.005, Vector3(0, lamp_y + 0.02, 0.2), cage, port); _torus(0.045, 0.005, Vector3(0, lamp_y + 0.15, 0.2), cage, port)
	var bulb := StandardMaterial3D.new(); bulb.albedo_color = Color(1.0, 0.8, 0.55); bulb.emission_enabled = true; bulb.emission = Color(1.0, 0.76, 0.5); bulb.emission_energy_multiplier = 7.0
	_sph(0.03, Vector3(0, lamp_y + 0.04, 0.2), bulb, port)   # the bulb: the only emissive thing here
	var jb := Node3D.new(); jb.position = Vector3(-(W * 0.5 + 0.62), PH * 0.5 - 0.35, -0.14); port.add_child(jb)   # junction box on a bracket arm off the frame
	_seg(Vector3(-(W * 0.5 + 0.16), PH * 0.5 - 0.35, 0.0), Vector3(-(W * 0.5 + 0.55), PH * 0.5 - 0.35, -0.1), 0.014, M.steel_dull, port, 8)
	_seg(Vector3(-(W * 0.5 + 0.16), PH * 0.5 - 0.55, 0.0), Vector3(-(W * 0.5 + 0.55), PH * 0.5 - 0.55, -0.1), 0.014, M.steel_dull, port, 8)
	_box(Vector3(0.2, 0.26, 0.11), Vector3.ZERO, _enamel(Color(0.3, 0.32, 0.36)), jb)
	_box(Vector3(0.22, 0.03, 0.13), Vector3(0, 0.145, 0), M.paint_grey, jb)
	for gx in [-0.05, 0.05]: _cyl(0.014, 0.05, Vector3(gx, 0.16 - 0.3, 0.0), cage, jb, -1.0, 8)   # two cable glands underneath
	var wire := _flat(Color(0.03, 0.03, 0.035), 0.0, 0.7)
	var cab := [Vector3(0, lamp_y - 0.07, 0.2), Vector3(0, lamp_y - 0.1, 0.28), Vector3(-0.12, PH * 0.5 + 0.05, 0.27), Vector3(-(W * 0.5 + 0.18), PH * 0.5 + 0.0, 0.22), Vector3(-(W * 0.5 + 0.42), PH * 0.5 - 0.1, 0.12), Vector3(-(W * 0.5 + 0.62), PH * 0.5 - 0.2, -0.08), jb.position + Vector3(0, -0.13, 0.04)]
	for ci in cab.size() - 1: _seg(cab[ci], cab[ci + 1], 0.011, wire, port, 6)
	for ci in [2, 4]: _box(Vector3(0.025, 0.012, 0.04), cab[ci], M.black, port)   # cable ties
	var sp := SpotLight3D.new(); sp.light_color = Color(1.0, 0.76, 0.5); sp.light_energy = 9.0 if tier != "compat" else 2.0; sp.spot_range = 2.2; sp.spot_angle = 24.0; sp.spot_attenuation = 1.6; sp.light_specular = 1.0
	sp.position = Vector3(0, PH * 0.5 - 0.02, 0.16); port.add_child(sp); sp.rotation_degrees = Vector3(-90.0 + 6.0, 0, 0)   # from the top inside edge, straight down the glass, a hair toward the tubes
	if _rich():
		var bub := _particles(Vector3(0, -PH * 0.5 + 0.2, 0.0), 70, 4.4, Vector3(0, 0.55, 0), 3.0, 0.035, Color(0.95, 0.98, 1.0, 0.9), port, 1.0)   # the coolant boils round the tubes
		var bpm := bub.process_material as ParticleProcessMaterial
		bpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; bpm.emission_box_extents = Vector3(0.38, 0.04, 0.04); bpm.gravity = Vector3(0, 0.05, 0); bpm.damping_min = 0.0; bpm.damping_max = 0.0
	# ---- the steam drum on its stand, risers and downcomers, safety valve and vent stack, level glass, pressure gauge
	var dy := 8.4; var dr := 0.55; var dl := 3.2
	var dn := _cyl(dr, dl, c + Vector3(0, dy, 0), dark, plant, -1.0, 36); dn.rotation_degrees.z = 90
	for sg in [-1.0, 1.0]:
		var hd := Node3D.new(); hd.position = c + Vector3(sg * dl * 0.5, dy, 0); hd.rotation_degrees.z = -90.0 * sg; plant.add_child(hd); _dished(dr, Vector3.ZERO, dark, hd, true)
		_cyl(dr + 0.025, 0.05, c + Vector3(sg * (dl * 0.5 - 0.5), dy, 0), M.steel_dull, plant, -1.0, 36).rotation_degrees.z = 90   # girth bands
	for sx in [-1.0, 1.0]:   # the stand: four legs off the platform, a cross beam and a saddle under each end
		for sz in [-1.0, 1.0]: _box(Vector3(0.12, 1.5, 0.12), c + Vector3(sx * 1.05, 6.85, sz * 0.5), M.paint_grey, plant)
		_box(Vector3(0.14, 0.14, 1.3), c + Vector3(sx * 1.05, 7.55, 0), M.paint_grey, plant)
		_box(Vector3(0.22, 0.3, 0.8), c + Vector3(sx * 1.05, 7.77, 0), dark, plant)
	_box(Vector3(2.3, 0.1, 0.1), c + Vector3(0, 6.5, 0.5), M.paint_grey, plant); _box(Vector3(2.3, 0.1, 0.1), c + Vector3(0, 6.5, -0.5), M.paint_grey, plant)
	for rp in [Vector2(-0.8, 0.3), Vector2(-0.3, -0.3), Vector2(0.3, 0.3), Vector2(0.8, -0.3)]:   # four risers: steam and water up from the shell's head to the drum
		var yh := c.y + 6.0 + 0.5 * sqrt(maxf(0.0, 1.0 - rp.length_squared())) - 0.03
		_seg(c + Vector3(rp.x, yh - c.y, rp.y), c + Vector3(rp.x, 7.95, rp.y), 0.1, M.clad, plant, 20)
		_flange(c + Vector3(rp.x, yh - c.y + 0.2, rp.y), Vector3.UP, 0.1, plant)
	for sx in [-1.0, 1.0]:   # two downcomers: cold water from the drum down outside the platform and back into the shell low down
		var dxp: float = sx * 1.45
		var pts := [c + Vector3(dxp, 7.9, -0.4), c + Vector3(dxp, 2.7, -0.4), c + Vector3(sx * 0.95, 2.7, -0.2)]
		_pipe(pts, 0.13, M.clad, plant, true)
	# safety valve with its vent stack
	var vx := -0.6
	_seg(c + Vector3(vx, dy + dr - 0.05, 0), c + Vector3(vx, dy + dr + 0.2, 0), 0.07, M.steel_dull, plant); _flange(c + Vector3(vx, dy + dr + 0.2, 0), Vector3.UP, 0.07, plant)
	_cyl(0.085, 0.24, c + Vector3(vx, dy + dr + 0.38, 0), M.brass, plant); _cyl(0.055, 0.32, c + Vector3(vx, dy + dr + 0.66, 0), M.steel_dull, plant); _sph(0.04, c + Vector3(vx, dy + dr + 0.85, 0), M.brass, plant)
	_seg(c + Vector3(vx + 0.08, dy + dr + 0.4, 0), c + Vector3(vx + 0.34, dy + dr + 0.4, 0), 0.05, M.steel_dull, plant)   # the outlet
	_pipe([c + Vector3(vx + 0.34, dy + dr + 0.4, 0), c + Vector3(vx + 0.34, dy + dr + 1.9, 0)], 0.075, M.steel_dull, plant, false)   # the vent stack
	_torus(0.085, 0.012, c + Vector3(vx + 0.34, dy + dr + 1.9, 0), M.steel_dull, plant)
	_seg(c + Vector3(vx + 0.34, dy + dr + 0.5, 0), c + Vector3(vx + 0.34, dy + dr + 0.5, 0.15), 0.014, M.steel_dull, plant)
	# level glass at the right end, pressure gauge on a tapping at the front
	var liq := _gauge_glass(c + Vector3(1.15, dy - 0.3, dr + 0.09), 0.6, Color(0.6, 0.82, 0.92))
	(liq.mesh as CylinderMesh).height = 0.33; liq.position.y = c.y + dy - 0.3 + 0.165
	_seg(c + Vector3(0.25, dy, dr - 0.05), c + Vector3(0.25, dy, dr + 0.3), 0.03, M.steel_dull, plant)
	var pg := _gauge(c + Vector3(0.25, dy + 0.31, dr + 0.3), Vector3(0, 0, 1), plant, clampf((Tc - 273.15 - 150.0) / 200.0, 0.0, 1.0), 0.13)
	_tub[id] = {"tw": dial, "drum": pg, "Tc": Tc}
	# the band on the shell keeps the blackbody ramp, which stays steel-dark at the tube temperatures (250-280 C): it only glows if the engine reports a real overheat
	var gm := _glowmat(); _cyl(1.03, 0.6, c + Vector3(0, 4.9, 0), gm, plant, -1.0, 40)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 3.0; l.position = c + Vector3(0, 4.9, 1.4); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "converter", "lampk": 0.6}
	_steam[id] = _particles(_roof_vent(c + Vector3(1.2, 9.2, 0), 0.1), 30, 3.0, Vector3(0, 1.6, 0), 12.0, 0.6, Color(0.92, 0.94, 0.96, 0.4), plant, 3.0)

## 0.14 (L23): the fermenter. A tall stainless tank with a cone bottom on legs, a manway, an agitator drive on the roof, a CO2 vent, and a wide sight glass with
## the beer inside at the engine's level, frothing with CO2 (gas) and turning (spin).
func _fermenter(id: String, c: Vector3) -> void:
	var ss := _flat(Color(0.72, 0.74, 0.76), 0.9, 0.3); ss.cull_mode = BaseMaterial3D.CULL_DISABLED
	var r := 1.3; var y0 := 1.4; var h := 4.2
	var wa0 := 0.35; var wb0 := y0 + 0.4; var wb1 := y0 + h - 0.4   # the shell leaves the sight window open (the glass and the beer fill it)
	_arc(r, y0, y0 + h, PI * 0.5 + wa0, PI * 2.5 - wa0, 44, ss, c, plant)
	_arc(r, y0, wb0, PI * 0.5 - wa0, PI * 0.5 + wa0, 8, ss, c, plant); _arc(r, wb1, y0 + h, PI * 0.5 - wa0, PI * 0.5 + wa0, 8, ss, c, plant)
	_cyl(0.15, 1.1, c + Vector3(0, y0 - 0.55, 0), ss, plant, r, 48).position = c + Vector3(0, y0 - 0.55, 0)   # the cone
	_dished(r, c + Vector3(0, y0 + h, 0), ss, plant, true)
	for a in 4: var ang := TAU * a / 4.0 + PI / 4.0; _seg(c + Vector3(cos(ang) * r * 0.95, 0, sin(ang) * r * 0.95), c + Vector3(cos(ang) * r * 0.95, y0 + 0.4, sin(ang) * r * 0.95), 0.06, ss, plant)
	for k in 3: _torus(r + 0.02, 0.03, c + Vector3(0, y0 + 0.9 + k * 1.3, 0), _flat(Color(0.5, 0.55, 0.6), 0.6, 0.4), plant)   # cooling jacket bands
	_cyl(0.22, 0.5, c + Vector3(0, y0 + h + r * 0.4 + 0.25, 0), M.enamel_blue, plant)   # agitator drive
	var glass := _flat(Color(0.85, 0.92, 0.95, 0.15), 0.0, 0.05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var wa := 0.35; var wy0 := y0 + 0.4; var wy1 := y0 + h - 0.4
	var beer := _flat(Color(0.7, 0.48, 0.14, 0.92), 0.0, 0.25); beer.emission_enabled = true; beer.emission = Color(0.5, 0.32, 0.08); beer.emission_energy_multiplier = 0.35; beer.cull_mode = BaseMaterial3D.CULL_DISABLED; beer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var liq := _arc(r - 0.03, 0.0, 1.0, PI * 0.5 - wa, PI * 0.5 + wa, 10, beer, c + Vector3(0, wy0, 0), plant)
	_arc(r + 0.005, wy0, wy1, PI * 0.5 - wa, PI * 0.5 + wa, 10, glass, c, plant)
	for yy in [wy0, wy1]: _arc(r + 0.03, yy - 0.04, yy + 0.04, PI * 0.5 - wa - 0.04, PI * 0.5 + wa + 0.04, 10, M.steel_dull, c, plant)
	var dark := _flat(Color(0.05, 0.04, 0.03), 0.0, 0.9); dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arc(r - 0.25, wy0, wy1, PI * 0.5 - wa - 0.2, PI * 0.5 + wa + 0.2, 10, dark, c, plant)   # the inside behind the beer
	var bub := _particles(c + Vector3(0, wy0 + 0.1, r - 0.15), 120, 2.2, Vector3(0, 0.6, 0), 6.0, 0.05, Color(1.0, 0.95, 0.8, 0.9), plant, 1.3)
	(bub.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; (bub.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.4, 0.05, 0.05)
	(bub.process_material as ParticleProcessMaterial).gravity = Vector3.ZERO; bub.emitting = false
	_seg(c + Vector3(0.6, y0 + h + 0.4, 0), c + Vector3(0.6, y0 + h + 1.6, 0), 0.06, M.steel_dull, plant)   # the CO2 vent
	_levels[id] = {"liq": liq, "y0": wy0, "h": wy1 - wy0, "kind": "fermenter", "bub": bub, "arc": true}

## 0.14 (L23): the distillation column. A tall shell on a skirt with a platform every few metres, an overhead line to a condenser and a reflux drum, a
## kettle reboiler at the foot with its steam (the engine's steam kg/s), and eight thermometer tags down the side that read the engine's tray temperatures:
## cool at the top (the light key) to hot at the bottom (water). A row of tray windows shows froth on each tray.
func _column(id: String, c: Vector3, u: Dictionary) -> void:
	var r := 0.75; var y0 := 1.2; var h := 10.0
	var sh := _shader("steel", {"rough_base": 0.36, "metallic": 0.75, "blotch": 0.12})
	_cyl(r, h, c + Vector3(0, y0 + h * 0.5, 0), M.clad, plant, -1.0, 40)
	for i in int(h / 0.9): _cyl(r + 0.012, 0.03, c + Vector3(0, y0 + 0.45 + i * 0.9, 0), M.steel_dull, plant, -1.0, 40)
	_dished(r, c + Vector3(0, y0 + h, 0), M.clad, plant, true); _dished(r, c + Vector3(0, y0, 0), M.clad, plant, false)
	_cyl(r * 0.98, y0 - r * 0.25, c + Vector3(0, (y0 - r * 0.25) * 0.5, 0), M.paint_grey, plant, -1.0, 40)
	for py in [4.2, 8.0, y0 + h + 0.2]:   # platforms with rails
		_lathe(PackedVector2Array([Vector2(r + 0.05, 0), Vector2(r + 0.9, 0), Vector2(r + 0.9, 0.05), Vector2(r + 0.05, 0.05)]), 40, M.plate, c + Vector3(0, py, 0), plant, false)
		_torus(r + 0.9, 0.018, c + Vector3(0, py + 1.0, 0), M.steel_dull, plant)
	for sx in [-0.22, 0.22]: _seg(c + Vector3(sx, 0, -(r + 0.35)), c + Vector3(sx, y0 + h + 1.2, -(r + 0.35)), 0.022, M.yellow, plant)   # ladder at the back
	# the overhead: vapour line over to a condenser and a reflux drum, a reflux line back
	_pipe([c + Vector3(0, y0 + h + r * 0.5, 0), c + Vector3(0, y0 + h + 1.2, 0), c + Vector3(2.4, y0 + h + 1.2, 0), c + Vector3(2.4, 1.6, -0.6)], 0.12, M.clad, plant, true)
	_exchanger(c + Vector3(2.4, 0, -0.6), 2.4, 0.38, M.enamel_green, true)   # the condenser at grade
	_drum(c + Vector3(2.6, 1.0, 1.4), 0.42, 1.8, _paint(Color(0.55, 0.56, 0.56)), plant)   # the reflux drum
	_pipe([c + Vector3(1.7, 1.0, 1.4), c + Vector3(1.2, 1.0, 1.4), c + Vector3(1.2, y0 + h - 0.6, 0.6), c + Vector3(0.6, y0 + h - 0.6, 0.3)], 0.05, M.steel_dull, plant, false)
	# the reboiler: a kettle on saddles by the foot, with the steam supply and its plume at the trap
	_drum(c + Vector3(-2.2, 1.0, 0.4), 0.55, 2.2, M.clad, plant, true)
	_pipe([c + Vector3(-1.4, 1.5, 0.4), c + Vector3(-0.6, 1.5, 0.4), c + Vector3(-0.6, 1.8, 0.2)], 0.1, M.clad, plant, false)
	_kind[id] = "boiler"; _steam[id] = _particles(_roof_vent(c + Vector3(-3.4, 0.5, 0.9), 0.1), 26, 2.5, Vector3(0, 1.4, 0), 14.0, 0.5, Color(0.92, 0.94, 0.96, 0.4), plant, 3.0)
	# tray windows: a column of small round sight glasses, each showing a lit froth layer
	var froth := _flat(Color(0.78, 0.73, 0.56), 0.0, 0.6, Color(1.0, 0.9, 0.6), 0.5)
	var tags: Array = []
	var nt := 8
	for k in nt:
		var yy := y0 + h - 0.8 - (h - 1.6) * float(k) / float(nt - 1)
		var p := c + Vector3(0, yy, r)
		var sg := _cyl(0.13, 0.08, p + Vector3(0, 0, 0.03), M.steel_dull, plant, -1.0, 20); sg.rotation_degrees.x = 90
		var fr := _cyl(0.1, 0.02, p + Vector3(0, -0.02, 0.075), froth, plant, -1.0, 20); fr.rotation_degrees.x = 90
		var t := Label3D.new(); t.text = "--"; t.font = load("res://ui/fonts/Archivo-Variable.ttf"); t.font_size = 48; t.pixel_size = 0.0028; t.outline_size = 10; t.outline_modulate = Color(0, 0, 0, 0.9)
		t.modulate = Color(0.85, 0.95, 1.0); t.position = p + Vector3(0.62, 0.0, 0.08); t.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; plant.add_child(t); tags.append(t)
	var liq := _gauge_glass(c + Vector3(0.55, 0.35, r + 0.08), 1.2, Color(0.8, 0.85, 0.82))   # the sump level
	_levels[id] = {"liq": liq, "y0": 0.35, "h": 1.2, "kind": "column"}
	_towers[id] = {"tags": tags, "kind": "column"}

## 0.14 (L25): an acid absorption tower: a brick-lined packed tower (acid-proof paint, a distributor on top, acid in at the top and out at the foot to a pump tank).
## (L26): the nitric acid absorber: a tall stainless tray tower whose sight glasses show the gas colour: brown NO2 low in the tower, clearing toward the top.
func _absorber(id: String, c: Vector3, nitric: bool) -> void:
	var r := 0.9 if not nitric else 0.8; var y0 := 1.0; var h := 7.5 if not nitric else 11.0
	var paint: Material = _coat(Color(0.32, 0.36, 0.3), 0.5, 0.7) if not nitric else M.ss
	_cyl(r, h, c + Vector3(0, y0 + h * 0.5, 0), paint, plant, -1.0, 40)
	for i in int(h / 1.2): _cyl(r + 0.015, 0.05, c + Vector3(0, y0 + 0.6 + i * 1.2, 0), M.steel_dull, plant, -1.0, 40)
	_dished(r, c + Vector3(0, y0 + h, 0), paint, plant, true)
	_cyl(r * 1.05, y0, c + Vector3(0, y0 * 0.5, 0), _flat(Color(0.5, 0.48, 0.45), 0.0, 0.9), plant, -1.0, 40)   # concrete plinth
	_pipe([c + Vector3(0, y0 + h + r * 0.45, 0), c + Vector3(0, y0 + h + 1.0, 0), c + Vector3(1.4, y0 + h + 1.0, 0)], 0.1, M.steel_dull, plant, true)   # gas out
	_pipe([c + Vector3(r + 1.2, 0.4, 0.6), c + Vector3(r + 1.2, y0 + h - 0.6, 0.6), c + Vector3(r - 0.05, y0 + h - 0.6, 0.6)], 0.05, M.paint_blue if not nitric else M.steel_dull, plant, false)   # liquid in at the top
	_cyl(0.5, 1.0, c + Vector3(r + 1.2, 0.5, 0.6), M.paint_blue, plant)   # the circulation tank
	for sx in [-0.22, 0.22]: _seg(c + Vector3(sx, 0, r + 0.3), c + Vector3(sx, y0 + h, r + 0.3), 0.022, M.yellow, plant)
	if nitric:   # sight glasses up the side: the gas colour by height (brown NO2 low, clearing high)
		var mats: Array = []
		for k in 6:
			var yy := y0 + 1.0 + (h - 2.0) * float(k) / 5.0
			var p := c + Vector3(0.45, yy, r * 0.88)
			_cyl(0.14, 0.08, p + Vector3(0, 0, 0.04), M.steel_dull, plant, -1.0, 20).rotation_degrees.x = 90
			var gm := _flat(Color(0.55, 0.25, 0.08), 0.0, 0.3, Color(0.75, 0.32, 0.08), 0.6); mats.append(gm)
			_cyl(0.105, 0.02, p + Vector3(0, 0, 0.085), gm, plant, -1.0, 20).rotation_degrees.x = 90
		_towers[id] = {"mats": mats, "kind": "nitric"}

## 0.14 (L26): the ammonia burner: a squat flanged converter on a frame. Inside, under the flange, the platinum gauze; a peep window shows it glowing at the
## engine's outlet temperature (bright orange-yellow at 860 C). The N2O abater basket sits under it in the plant (n2o_abater: a small basket vessel).
func _gauze_burner(id: String, c: Vector3) -> void:
	var ss: Material = M.ss
	_cyl(1.2, 0.5, c + Vector3(0, 3.4, 0), ss, plant, 0.3, 40)   # the inlet cone above
	_cyl(1.35, 0.16, c + Vector3(0, 3.1, 0), M.steel_dull, plant, -1.0, 48)   # the gauze flange
	for i in 24: var a := i * TAU / 24.0; _cyl(0.03, 0.22, c + Vector3(cos(a) * 1.28, 3.1, sin(a) * 1.28), M.black, plant, -1.0, 8)
	_cyl(1.2, 1.6, c + Vector3(0, 2.2, 0), _flat(Color(0.36, 0.34, 0.32), 0.4, 0.6), plant, -1.0, 40)   # the lower shell (hot)
	_cyl(1.2, 0.6, c + Vector3(0, 1.1, 0), ss, plant, 0.4, 40)
	for lx in [-1.0, 1.0]: for lz in [-1.0, 1.0]: _box(Vector3(0.14, 1.0, 0.14), c + Vector3(lx * 0.95, 0.5, lz * 0.95), M.paint_grey, plant)
	var gm := _glowmat(true)
	for sg in [1.0, -1.0]: _peep(c + Vector3(0, 2.75, sg * 1.2), Vector3(0, 0, sg), 0.13, 0.25, gm)
	var ring := _flat(Color(0.2, 0.08, 0.04), 0.3, 0.5, Color(1.0, 0.4, 0.1), 0.0)
	_torus(1.22, 0.02, c + Vector3(0, 2.98, 0), ring, plant)   # the gauze edge glowing at the flange
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.6, 0.25); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 4.0; l.position = c + Vector3(0, 2.75, 1.7); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "burner", "window": true, "extra": [ring], "flick": true, "lampk": 1.4, "ringk": 1.0}

func _abater(c: Vector3) -> void:
	var ss: Material = M.ss
	_vessel(c, 0.55, 1.2, ss, plant, {"legs": true, "base": 0.7})

## 0.14 (L24): the containment yard's CSTR: a jacketed stirred reactor in a concrete bund, with a big dial thermometer on the front, the agitator drive, a bursting disc
## and a relief line on the top head to the relief unit. The shell darkens and glows toward runaway (the engine's temperature against the trip), the dial follows it.
func _cstr_unit(id: String, c: Vector3) -> void:
	var sh := _shader("steel", {"rough_base": 0.3, "metallic": 0.8, "blotch": 0.1})
	_vessel(c, 1.0, 2.4, sh, plant, {"legs": true, "base": 1.0})
	_cyl(1.08, 1.4, c + Vector3(0, 1.9, 0), M.enamel_blue, plant, -1.0, 40)   # the cooling jacket
	for sg in [-1.0, 1.0]: _seg(c + Vector3(sg * 1.08, 1.4 + (0.9 if sg > 0 else 0.0), 0), c + Vector3(sg * 1.6, 1.4 + (0.9 if sg > 0 else 0.0), 0), 0.05, M.paint_green, plant)   # jacket water in/out
	_cyl(0.25, 0.5, c + Vector3(0, 4.4 + 0.25, 0), M.enamel_green, plant); _cyl(0.18, 0.25, c + Vector3(0, 4.95, 0), M.steel_dull, plant)   # agitator drive
	_seg(c + Vector3(0.45, 4.2, 0), c + Vector3(0.45, 4.6, 0), 0.08, M.steel_dull, plant); _cyl(0.14, 0.04, c + Vector3(0.45, 4.6, 0), M.red, plant)   # the bursting disc holder
	var gm := _gauge(c + Vector3(0, 2.0, 1.18), Vector3(0, 0, 1), plant, 0.3, 0.2)   # the dial thermometer
	var bund := _flat(Color(0.55, 0.54, 0.5), 0.0, 0.85)   # the bund: a low concrete wall round the reactor
	for sg2 in [-1.0, 1.0]: _box(Vector3(4.4, 0.6, 0.2), c + Vector3(0, 0.3, sg2 * 2.2), bund, plant); _box(Vector3(0.2, 0.6, 4.4), c + Vector3(sg2 * 2.2, 0.3, 0), bund, plant)
	var glow := _glowmat(); _cyl(1.012, 0.9, c + Vector3(0, 3.0, 0), glow, plant, -1.0, 40)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 3.5; l.position = c + Vector3(0, 3.0, 1.5); plant.add_child(l)
	var jet := _particles(c + Vector3(0.45, 4.7, 0), 60, 2.0, Vector3(0, 4.0, 0), 10.0, 0.6, Color(0.92, 0.93, 0.95, 0.55), plant, 3.5); jet.emitting = false
	_cstr[id] = {"dial": gm, "glow": glow, "light": l, "jet": jet}

## 0.14 (L24, L27): the relief unit: a spring relief valve on a riser, its discharge to a knock-out catch tank (the containment), a tail pipe up to a safe height.
func _relief(id: String, c: Vector3) -> void:
	_seg(c + Vector3(0, 0, 0), c + Vector3(0, 1.8, 0), 0.08, M.steel_dull, plant)
	_cyl(0.13, 0.35, c + Vector3(0, 2.0, 0), M.red, plant); _cyl(0.07, 0.45, c + Vector3(0, 2.4, 0), M.steel_dull, plant); _sph(0.06, c + Vector3(0, 2.65, 0), M.red, plant)   # body, spring bonnet, cap
	_pipe([c + Vector3(0.15, 2.0, 0), c + Vector3(1.2, 2.0, 0), c + Vector3(1.2, 1.6, 0)], 0.09, M.steel_dull, plant, true)
	_drum(c + Vector3(1.2, 0.9, 0.0), 0.55, 2.0, _paint(Color(0.62, 0.5, 0.2)), plant)   # the catch tank
	_seg(c + Vector3(1.8, 1.4, 0), c + Vector3(1.8, 6.5, 0), 0.08, M.steel_dull, plant)   # the vent tail pipe from the catch tank
	var jet := _particles(c + Vector3(1.8, 6.6, 0), 60, 2.5, Vector3(0, 5.0, 0), 8.0, 0.7, Color(0.92, 0.93, 0.95, 0.5), plant, 4.0); jet.emitting = false
	_reliefs[id] = {"jet": jet}

## 0.14 (L24): the interlock: a trip cabinet with its lamp, and the shut-off valve it closes.
func _interlock(id: String, c: Vector3) -> void:
	_box(Vector3(0.8, 1.6, 0.4), c + Vector3(0, 0.8, 0), _enamel(Color(0.4, 0.4, 0.36)), plant)
	_box(Vector3(0.7, 0.4, 0.02), c + Vector3(0, 1.25, 0.21), _flat(Color(0.12, 0.12, 0.13), 0.2, 0.4), plant)
	var lamp := _flat(Color(0.4, 0.05, 0.03), 0.0, 0.3, Color(1.0, 0.08, 0.04), 0.0); lamp.resource_name = "trip_lamp"
	_cyl(0.06, 0.05, c + Vector3(-0.2, 1.25, 0.23), lamp, plant).rotation_degrees.x = 90
	_cyl(0.06, 0.05, c + Vector3(0.2, 1.25, 0.23), _flat(Color(0.05, 0.3, 0.08), 0.0, 0.3, Color(0.1, 1.0, 0.3), 1.5), plant).rotation_degrees.x = 90
	_cstr["trip_" + id] = {"lamp": lamp}

## 0.14: a drain sink (L23's stillage): a grated pit with a kerb.
## 0.14 (L28): the primary steam reformer. A tall refractory box in heat paint on legs, a row of catalyst tubes standing through the roof to a hot outlet
## collector, roof fuel headers, peepholes down both long walls that glow with the engine's outlet temperature, a convection section and its stack.
func _reformer(id: String, c: Vector3) -> void:
	var panel := _shader("panel", {"soot_y0": 4.6, "soot_y1": 7.0})
	for lx in [-2.0, 0.0, 2.0]: for lz in [-1.5, 1.5]: _box(Vector3(0.24, 0.9, 0.24), c + Vector3(lx, 0.45, lz), M.paint_grey, plant)   # legs
	_box(Vector3(4.6, 4.6, 3.4), c + Vector3(0, 3.2, 0), panel, plant)   # the radiant box
	for k in 5:   # stiffener ribs
		var ry := 1.4 + 0.9 * float(k)
		for sz in [-1.0, 1.0]: _box(Vector3(4.62, 0.09, 0.05), c + Vector3(0, ry, sz * 1.72), M.steel_dull, plant)
		for sx in [-1.0, 1.0]: _box(Vector3(0.05, 0.09, 3.42), c + Vector3(sx * 2.32, ry, 0), M.steel_dull, plant)
	for x in [-2.3, -0.77, 0.77, 2.3]: for z in [-1.7, 1.7]: _box(Vector3(0.1, 4.64, 0.1), c + Vector3(x, 3.2, z), M.steel_dull, plant)   # buckstays
	var hot := _glowmat(); hot.albedo_color = Color(0.35, 0.34, 0.33)
	for i in 8:   # the catalyst tubes through the roof (pigtails into the collector)
		var tx := -1.75 + 0.5 * float(i)
		_cyl(0.075, 1.2, c + Vector3(tx, 6.1, 0), M.steel_dull, plant, -1.0, 16)
		_torus(0.1, 0.02, c + Vector3(tx, 5.56, 0), M.steel_dull, plant)
		_seg(c + Vector3(tx, 6.7, 0), c + Vector3(tx, 6.95, 0.45), 0.03, M.steel_dull, plant)
	_seg(c + Vector3(-2.0, 7.0, 0.45), c + Vector3(2.0, 7.0, 0.45), 0.16, hot, plant, 24)   # the outlet collector: dull red when the reformer runs hot
	for sz in [-0.9, 0.9]: _seg(c + Vector3(-2.2, 5.75, sz), c + Vector3(2.2, 5.75, sz), 0.05, M.yellow, plant)   # roof fuel headers
	_box(Vector3(4.9, 0.05, 1.0), c + Vector3(0, 5.55, 2.2), M.plate, plant)   # burner platform on the roof edge
	for sx in [-2.4, 2.4]: _seg(c + Vector3(sx, 5.55, 2.65), c + Vector3(sx, 6.55, 2.65), 0.02, M.steel_dull, plant)
	_seg(c + Vector3(-2.4, 6.55, 2.65), c + Vector3(2.4, 6.55, 2.65), 0.02, M.steel_dull, plant)
	for sx2 in [-0.2, 0.2]: _seg(c + Vector3(2.7 + sx2, 0, 2.0), c + Vector3(2.7 + sx2, 5.55, 2.0), 0.02, M.yellow, plant)   # ladder
	for i in 18: _seg(c + Vector3(2.5, 0.3 + i * 0.3, 2.0), c + Vector3(2.9, 0.3 + i * 0.3, 2.0), 0.012, M.yellow, plant)
	_box(Vector3(1.8, 2.4, 1.6), c + Vector3(-1.4, 6.7, -0.9), panel, plant)   # the convection section at the back
	_cyl(0.85, 0.8, c + Vector3(-1.4, 8.3, -0.9), panel, plant, 0.4, 32)
	_cyl(0.4, 1.6, c + Vector3(-1.4, 9.5, -0.9), M.steel_dull, plant, 0.36, 32)   # stack
	var gm := _glowmat(true)
	for sz2 in [1.0, -1.0]: for px in [-1.5, 0.0, 1.5]: _peep(c + Vector3(px, 2.2, sz2 * 1.7), Vector3(0, 0, sz2), 0.13, 0.26, gm)   # peepholes on both long walls
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 5.5; l.position = c + Vector3(0, 1.2, 2.4); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "burner", "window": true, "extra": [hot], "flick": true, "lampk": 2.0, "ringk": 0.35}

## 0.14 (L28): CO2 removal: the absorber (amine down the packing) and a shorter regenerator beside it with its reboiler, joined by the rich and CO2 lines.
func _co2_removal(id: String, c: Vector3) -> void:
	_absorber(id, c, false)
	var rc := c + Vector3(2.5, 0, 0.2)
	var paint := _coat(Color(0.36, 0.38, 0.34), 0.5, 0.7)
	_cyl(0.65, 5.6, rc + Vector3(0, 1.0 + 2.8, 0), paint, plant, -1.0, 32)
	_dished(0.65, rc + Vector3(0, 6.6, 0), paint, plant, true)
	_cyl(0.7, 1.0, rc + Vector3(0, 0.5, 0), _flat(Color(0.5, 0.48, 0.45), 0.0, 0.9), plant, -1.0, 32)
	for i in 4: _cyl(0.665, 0.05, rc + Vector3(0, 1.6 + i * 1.3, 0), M.steel_dull, plant, -1.0, 32)
	_exchanger(rc + Vector3(0.2, 0, 1.4), 1.8, 0.32, M.heat_paint, false)   # the reboiler
	_pipe([c + Vector3(0.6, 1.4, 0.7), c + Vector3(1.3, 1.4, 0.9), rc + Vector3(-0.6, 5.8, 0.4)], 0.06, M.paint_blue, plant, true)   # rich amine to the regenerator top
	_pipe([rc + Vector3(0, 7.0, 0), rc + Vector3(0, 7.6, 0), rc + Vector3(0.9, 7.6, 0)], 0.08, M.steel_dull, plant, true)   # CO2 off the top

## 0.14 (L28): the methanator: a short clad vessel on a skirt; its band warms a little as it turns the last CO and CO2 into methane.
func _methanator(id: String, c: Vector3) -> void:
	var sh := _shader("steel", {"rough_base": 0.35, "metallic": 0.7, "blotch": 0.15})
	_vessel(c, 0.75, 2.8, sh, plant, LADDER.merged({"clad": true, "base": 0.8}))
	var gm := _glowmat(); var w := _cyl(0.77, 0.3, c + Vector3(0, 2.0, 0), gm, plant, -1.0, 32); w.name = "window"
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.45, 0.15); l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = 2.4; l.position = c + Vector3(0, 2.0, 1.0); plant.add_child(l)
	_glow[id] = {"mat": gm, "light": l, "kind": "converter", "lampk": 0.4}

func _sink(c: Vector3) -> void:
	_box(Vector3(1.6, 0.15, 1.6), c + Vector3(0, 0.075, 0), _flat(Color(0.5, 0.49, 0.46), 0.0, 0.9), plant)
	_box(Vector3(1.2, 0.02, 1.2), c + Vector3(0, 0.16, 0), M.plate, plant)

func _ch56_live(info: Dictionary, running: bool, g: Dictionary) -> void:
	for id in _levels:
		var e: Dictionary = _levels[id]; var inf: Dictionary = info.get(id, {})
		var f := 0.0
		match str(e.kind):
			"flash": f = clampf(1.0 - float(inf.get("beta", 1.0)), 0.0, 1.0) * 2.5 if running else 0.0   # the liquid fraction of the feed; the drum holds a working level, shown x2.5 so a small catch shows
			"fermenter", "column": f = float(inf.get("level", 0.0)) if running else 0.0
		if bool(e.get("arc", false)):
			var liq := e.liq as MeshInstance3D; liq.scale.y = maxf(0.02, float(e.h) * clampf(f, 0.02, 1.0))
			if e.has("bub"): (e.bub as GPUParticles3D).emitting = running and float(inf.get("gas", 0.0)) > 0.0
		else: _set_level(e, f)
	for id in _tub:   # the tube-peak dial (0-400 C) and the steam-pressure dial (coolant saturation, 150-350 C ~ 5-165 bar)
		var tu: Dictionary = _tub[id]; var ti: Dictionary = info.get(id, {})
		var Tk := float(ti.get("Tmax", 0.0))
		(tu.tw as ShaderMaterial).set_shader_parameter("value", clampf((Tk - 273.15) / 400.0, 0.0, 1.0) if running and Tk > 0.0 else 0.0)
		(tu.drum as ShaderMaterial).set_shader_parameter("value", clampf((float(tu.Tc) - 273.15 - 150.0) / 200.0, 0.0, 1.0) if running else 0.0)
	for id in _towers:
		var tw: Dictionary = _towers[id]; var inf2: Dictionary = info.get(id, {})
		if str(tw.kind) == "column":
			var n := int(inf2.get("tray_n", 0))
			for k in (tw.tags as Array).size():
				var t := tw.tags[k] as Label3D
				if not running or n <= 0: t.text = "--"; continue
				var ti := clampi(roundi(float(k) / float((tw.tags as Array).size() - 1) * float(n - 1)), 0, n - 1)
				t.text = "%d °C" % roundi(float(inf2.get("tray_T%d" % ti, 273.15)) - 273.15)
		elif str(tw.kind) == "nitric":   # brown at the foot, clearing up the tower while it absorbs; clear when stopped
			for k in (tw.mats as Array).size():
				var m := tw.mats[k] as StandardMaterial3D; var a := (1.0 - float(k) / 5.0) if running else 0.0
				m.albedo_color = Color(0.85, 0.87, 0.86).lerp(Color(0.55, 0.22, 0.06), a); m.emission = Color(0.8, 0.82, 0.8).lerp(Color(0.75, 0.3, 0.06), a); m.emission_energy_multiplier = 0.25 + 0.5 * a
	var trip := 398.15; var Tnow := 0.0; var tripped := false   # L24: the reactor temperature is the level's hero reading (C), its top the relief margin
	var li = app.b.q("levelInfo") if app != null and app.b != null and not _cstr.is_empty() else null
	if li is Dictionary and li.get("hero") is Dictionary and str(li.hero.get("key", "")) == "reactor_c": Tnow = float(li.hero.get("value", 25.0)) + 273.15; trip = float(li.hero.get("hi", 125.0)) + 273.15
	for id in _cstr:
		var cs: Dictionary = _cstr[id]
		if cs.has("lamp"): (cs.lamp as StandardMaterial3D).emission_energy_multiplier = 3.0 if tripped else 0.0; continue
		var frac := clampf((Tnow - 298.15) / maxf(1.0, trip - 298.15), 0.0, 1.3) if running and Tnow > 0.0 else 0.0
		(cs.dial as ShaderMaterial).set_shader_parameter("value", clampf(frac * 0.75, 0.0, 1.0))
		var hot := clampf((frac - 0.85) / 0.3, 0.0, 1.0)   # near the trip the shell shows heat: a dull red band, not a blackbody (the CSTR runs at 120 C)
		(cs.glow as StandardMaterial3D).emission = Color(0.8, 0.12, 0.03); (cs.glow as StandardMaterial3D).emission_energy_multiplier = hot * 1.2
		(cs.light as OmniLight3D).light_energy = hot * 1.5
		(cs.jet as GPUParticles3D).emitting = running and frac >= 1.0
		tripped = tripped or (running and frac >= 1.0)
	for id in _reliefs: ((_reliefs[id] as Dictionary).jet as GPUParticles3D).emitting = tripped


var _loop := false   ## chapter 5: the plant is a recycle loop (compressor + mixer3 + separator)
var _lp: ShaderMaterial
func _loop_paint() -> ShaderMaterial:
	if _lp == null: _lp = _shader("clad", {"band_on": 1.0, "band_w": 0.035, "band_col": Color(0.42, 0.33, 0.2), "rough": 0.5, "metallic": 0.55})   # sweep 4: the bands were still toy orange; a thin, dull ochre stripe now   # process gas in the loop: lagged and jacketed like the rest, one painted identification band every 2.5 m (Sigrid sweep 2: the all-orange loop read as a toy)
	return _lp

## 0.14 (chapter 5): the recycle compressor: a barrel-casing centrifugal machine on a concrete block, big suction and discharge nozzles up, a coupling guard,
## the motor with cooling fins, a lube-oil console beside it, and a nameplate. The loop's own colour on its nozzles.
func _recycle_compressor(c: Vector3) -> void:
	_skid(c, 1.0, true)
	var con := _coat(Color(0.52, 0.53, 0.53), 0.2, 0.25)
	_box(Vector3(0.9, 1.2, 0.6), c + Vector3(-0.6, 0.6, 1.55), con, plant)   # lube console
	_gauge(c + Vector3(-0.8, 1.0, 1.86), Vector3(0, 0, 1), plant, 0.6, 0.08); _gauge(c + Vector3(-0.4, 1.0, 1.86), Vector3(0, 0, 1), plant, 0.45, 0.08)

# ---- live state ---------------------------------------------------------------------------------------------------------------------------------
func set_snapshot(g: Dictionary) -> void:
	rebuild()
	var st := {}
	for s in g.get("streams", []): st[str(s.get("id", ""))] = s
	var running := str(g.get("phase", "")) != "design"
	for id in _glow:
		var gw: Dictionary = _glow[id]; var T := 0.0
		if _out.has(id) and st.has(_out[id]): T = float(st[_out[id]].get("T", 0.0))
		var heat := 0.0   # the flame's size (0..1), the old ramp: 620 K to 880 K
		var bb: Array = _blackbody(T) if running else [Color(0.55, 0.07, 0.02), 0.0]
		var col: Color = bb[0]; var e: float = bb[1]; var lamp := e * 1.2 * float(gw.get("lampk", 1.0))   # the warm light on the shell scales with the glow
		if running and T > 0.0:
			heat = clampf((T - 620.0) / 260.0, 0.0, 1.0)
			if float(_tmin.get(id, 0.0)) > 0.0 and T < float(_tmin[id]): heat = 0.0; e = 0.0; lamp = 0.0   # asleep: below light-off the bed stays dark steel
			if float(_tmax.get(id, 0.0)) > 0.0 and T > float(_tmax[id]): heat = 1.0; col = Color(1.0, 0.22, 0.04); e = 1.5; lamp = 2.6   # sintering: a hard red-orange at the cap, and the light to match
		gw["sinter"] = e >= 1.5 and col.g < 0.3
		var cold := e <= 0.0 and str(gw.get("kind", "")) in ["converter", "bed"]
		if cold: lamp = 1.3   # asleep: a cool fill so the band reads as steel, not a void
		(gw.light as OmniLight3D).light_color = Color(0.75, 0.85, 1.0) if cold else Color(1.0, 0.45, 0.15)
		(gw.mat as StandardMaterial3D).emission = col
		if not bool(gw.get("window", false)): (gw.mat as StandardMaterial3D).albedo_color = Color(0.5, 0.52, 0.55).lerp(Color(0.14, 0.12, 0.12), e / 1.5)   # the steel darkens as it glows, so the colour is the blackbody's and not steel lit orange
		(gw.mat as StandardMaterial3D).emission_energy_multiplier = e
		(gw.light as OmniLight3D).light_energy = lamp; gw["lamp"] = lamp
		for xm in gw.get("extra", []): (xm as StandardMaterial3D).emission = col; (xm as StandardMaterial3D).emission_energy_multiplier = e * float(gw.get("ringk", 0.5))   # the burner throats' rings
		if gw.has("flame"): (gw.flame as GPUParticles3D).emitting = heat > 0.05; (gw.flame as GPUParticles3D).amount_ratio = clampf(heat, 0.2, 1.0)
	var info := {}
	for u in g.get("units", []): info[str(u.get("id", ""))] = u.get("info", {}) if u.get("info", {}) is Dictionary else {}
	var furn := 0.0; var comp := 0.0; var vent := 0.0   # phase C sound: the plant you drew is heard: compressors, the hottest fire, vents
	for id in _glow: furn = maxf(furn, clampf(float(((_glow[id] as Dictionary).mat as StandardMaterial3D).emission_energy_multiplier) / 1.5, 0.0, 1.0))
	for id in _types:
		if str(_types[id]) == "compressor": comp = 0.75
		if str(_types[id]) in ["vent", "stack", "flare"]: vent = 0.35
	if running: _sound_bed(comp, furn, 0.5, vent)
	else: _sound_bed(0, 0, 0, 0)
	_beds_live(info, running); _kettles_live(info, running); _bench_live(running); _ch56_live(info, running, g)
	if _lib != null: _lib.live(self, info, st, running)
	if _board != null:
		var lv = app.b.q("levelView") if app != null and app.b != null else null
		_board.live(self, lv if lv is Dictionary else {}, running, g)
	for id in _analyser:   # the flue analyser reads the engine's stack composition
		var inf: Dictionary = info.get(id, {})
		var tx := "Flue gas, % wet"   # Anjali: the engine's fractions include the water; say so, and show it (L03 identifies its fuel by CO2 : H2O)
		if running and inf.has("y_O2"):
			for k in [["O2", "y_O2"], ["CO2", "y_CO2"], ["H2O", "y_H2O"], ["SO2", "y_SO2"]]:
				if inf.has(k[1]) and (k[0] == "O2" or float(inf[k[1]]) > 0.0): tx += "\n%s  %.1f" % [k[0], float(inf[k[1]]) * 100.0]
			if float(inf.get("ppmv_CO", 0.0)) > 0.0: tx += "\nCO  %.0f ppm" % float(inf.ppmv_CO)   # CO in ppm, as real analysers read it
		else: tx += "\n--"
		(_analyser[id] as Label3D).text = tx
	_failure_live(g)
	_lamps_live(running)
	for id in _steam:
		var ps := _steam[id] as GPUParticles3D
		if str(_kind.get(id, "")) == "boiler":   # Mateo: the plume follows the boiler's duty, not just "running"
			var kg := float((info.get(id, {}) as Dictionary).get("steam_kg_s", 0.0))
			ps.emitting = running and kg > 0.0
			ps.amount_ratio = clampf(kg / 0.6, 0.15, 1.0); ps.speed_scale = 0.6 + clampf(kg / 0.6, 0.0, 1.0) * 0.8
		else: ps.emitting = running

## Pass 2 (AUDIT step 4): the failure is shown at the unit, not only in a chip: the camera goes to the unit the engine names (failure.unitId) and the unit
## shows what happened: too hot, a red-hot glow and heat shimmer; too cold or a frozen line, frost-blue light; a relief or vent case, a white plume;
## anything else, a red beacon and smoke. The effect goes when the failure clears (a retry, an edit).
var _fail_id := ""
var _fail_fx: Node3D
func _failure_live(g: Dictionary) -> void:
	var f = g.get("failure")
	var fid := ""
	if f is Dictionary and f.get("unitId") != null: fid = str(f.get("unitId", ""))
	if not _at.has(fid): fid = ""
	if fid == "" and _goal_fail_on: return   # a missed goal owns the failure frame until the card goes (_goal_fail)
	if _fail_fx != null and not is_instance_valid(_fail_fx): _fail_fx = null   # a rebuild freed it with the plant
	if fid == _fail_id and (fid == "" or _fail_fx != null): return
	_fail_id = fid
	if _fail_fx != null: _fail_fx.queue_free(); _fail_fx = null
	if fid != "":
		var txt := (str(f.get("code", "")) + " " + str(f.get("message", ""))).to_lower()
		var kind := "red"
		if txt.contains("hot") or txt.contains("sinter") or txt.contains("runaway") or txt.contains("over_t") or txt.contains("too high") and txt.contains("temp"): kind = "hot"
		elif txt.contains("freez") or txt.contains("cold") or txt.contains("frozen") or txt.contains("hydrate") or txt.contains("ice"): kind = "cold"
		elif txt.contains("relief") or txt.contains("pressure") or txt.contains("vent") or txt.contains("lift"): kind = "plume"
		_fail_fx = _fail_effect(_at[fid], _height(str(_types.get(fid, ""))), kind)
	if _sig != "": _frame_hero()
func _fail_effect(c: Vector3, h: float, kind: String) -> Node3D:
	var root := Node3D.new(); root.name = "FailFx"; plant.add_child(root)
	var col := {"hot": Color(1.0, 0.25, 0.05), "cold": Color(0.55, 0.85, 1.0), "plume": Color(1.0, 0.85, 0.6), "red": Color(1.0, 0.1, 0.06)}[kind] as Color
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 5.0; l.omni_range = 7.0; l.position = c + Vector3(0, h * 0.6, 0); l.shadow_enabled = false; root.add_child(l)
	var ring := StandardMaterial3D.new(); ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ring.albedo_color = col; ring.emission_enabled = true; ring.emission = col; ring.emission_energy_multiplier = 3.0
	_torus(1.9, 0.04, c + Vector3(0, 0.04, 0), ring, root)   # a lit ring on the floor round the unit
	match kind:
		"hot":
			var sh := StandardMaterial3D.new(); sh.albedo_color = Color(0.2, 0.05, 0.02); sh.emission_enabled = true; sh.emission = col; sh.emission_energy_multiplier = 1.4; sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sh.albedo_color.a = 0.35
			_cyl(1.0, h * 0.8, c + Vector3(0, h * 0.45, 0), sh, root)   # the shell glowing through
			_particles(c + Vector3(0, h + 0.2, 0), 30, 2.5, Vector3(0, 1.6, 0), 12.0, 0.6, Color(0.25, 0.2, 0.18, 0.4), root, 3.0)
		"cold":
			_particles(c + Vector3(0, h * 0.5, 0), 40, 3.0, Vector3(0, -0.2, 0), 60.0, 0.5, Color(0.85, 0.95, 1.0, 0.35), root, 2.0)
		"plume":
			_particles(c + Vector3(0, h + 0.4, 0), 60, 3.5, Vector3(0, 4.5, 0), 8.0, 0.9, Color(0.95, 0.95, 0.97, 0.5), root, 4.0)
		_:
			_particles(c + Vector3(0, h + 0.2, 0), 30, 3.0, Vector3(0, 1.4, 0), 14.0, 0.8, Color(0.18, 0.17, 0.17, 0.45), root, 3.0)
	var b := StandardMaterial3D.new(); b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; b.albedo_color = Color(1.0, 0.12, 0.06); b.emission_enabled = true; b.emission = Color(1.0, 0.12, 0.06); b.emission_energy_multiplier = 4.0
	_sph(0.16, c + Vector3(0, h + 0.35, 0), b, root)   # the beacon on top
	root.set_meta("beacon", l)
	return root

func _process(dt: float) -> void:
	_cover_watch()
	_kid_lab_sight()
	_t += dt
	if cam != null and not cam.current and visible: cam.make_current()
	_cam_step(dt)
	var hid := _hover_id()
	_hov.visible = hid != ""
	for bid in _beds:   # the bed's thermowell readouts (L15-L17) show for the hovered or selected bed only
		var show_t: bool = bid == hid
		for tg in (_beds[bid].tags as Array): if (tg as Label3D).visible != show_t: (tg as Label3D).visible = show_t
		for pl in (_beds[bid].plates as Array): if (pl as MeshInstance3D).visible != show_t: (pl as MeshInstance3D).visible = show_t
	if hid != "": _hov.text = hid; _hov.position = (_at[hid] as Vector3) + Vector3(0, _height(str(_types.get(hid, ""))) + 0.6, 0)
	for id in _glow:   # a sintering bed does not glow steadily: a slow throb, never above the cap
		var gw: Dictionary = _glow[id]
		if bool(gw.get("sinter", false)): (gw.mat as StandardMaterial3D).emission_energy_multiplier = 1.5 * (0.88 + 0.12 * sin(_t * 5.0))
		if bool(gw.get("flick", false)) and float(gw.get("lamp", 0.0)) > 0.0:   # a fire's light is never steady
			(gw.light as OmniLight3D).light_energy = float(gw.lamp) * (0.86 + 0.09 * sin(_t * 11.0 + float(str(id).hash() % 7)) + 0.05 * sin(_t * 23.0))
	if _fail_fx != null and is_instance_valid(_fail_fx) and _fail_fx.has_meta("beacon"): (_fail_fx.get_meta("beacon") as OmniLight3D).light_energy = 2.5 + 2.5 * maxf(0.0, sin(_t * 6.0))   # the failed unit's light throbs
	_ft_tick(dt)
	_gf_t += dt
	if _gf_t > 0.4: _gf_t = 0.0; _goal_fail()

## Sweep 2 (Sigrid: "no fail frame shows the failure on a unit"; L30, propylene): a run that ends with a goal missed (the solver ran, so there is no failed unit)
## marks the level's subject as the failure: the beacon, the lit ring and the effect the missed goal suggests (too cool: frost; too hot: glow; pressure: plume),
## and the hero camera frames it left of the result card. It goes when the card goes (Retry, an edit).
var _goal_fail_on := false
var _gf_t := 0.0
func _goal_fail() -> void:
	if app == null or app.b == null or _at.is_empty(): return
	if _fail_id != "" and not _goal_fail_on: return   # a solver failure has its own unit
	var eu = app.get("end_ui")
	var missed: Array = []
	if eu != null and is_instance_valid(eu):
		var li = app.b.q("levelInfo")
		if li is Dictionary: for gl in li.get("goals", []): if gl is Dictionary and not bool(gl.get("met", true)): missed.append(str(gl.get("text", "")).to_lower())
	var on := not missed.is_empty()
	if on == _goal_fail_on: return
	_goal_fail_on = on
	if _fail_fx != null and is_instance_valid(_fail_fx): _fail_fx.queue_free()
	_fail_fx = null; _fail_id = ""
	if on:
		var h := _pick_hero()
		var ids: Array = h.get("ids", [])
		if (ids.is_empty() or not _at.has(str(ids[0]))) and h.has("box"):   # a board level frames a box: the unit nearest its middle is its subject
			var bc: Vector3 = ((h.box[0] as Vector3) + (h.box[1] as Vector3)) * 0.5; var best := 1e9
			for id in _at: var dd := Vector2((_at[id] as Vector3).x - bc.x, (_at[id] as Vector3).z - bc.z).length(); if dd < best: best = dd; ids = [id]
		if ids.is_empty() or not _at.has(str(ids[0])): _goal_fail_on = false; return
		var fid := str(ids[0]); var txt := " ".join(PackedStringArray(missed))
		var kind := "red"
		if txt.contains("cool") or txt.contains("cold") or txt.contains("freez") or txt.contains("frost"): kind = "cold"
		elif txt.contains("hot") or txt.contains("°c") or txt.contains("temp"): kind = "hot"
		elif txt.contains("pressure") or txt.contains("relief") or txt.contains("vent"): kind = "plume"
		_fail_id = fid; _fail_fx = _fail_effect(_at[fid], _height(str(_types.get(fid, ""))), kind)
	if _preset == "plant": set_camera("plant")

## Half-extents round a unit's floor position, for framing: [x0, x1, z0, z1, height] (m), the whole unit with its platform, fan set or stack.
func _ext(ty: String) -> Array:
	match ty:
		"reformer": return [-2.6, 2.6, -2.0, 2.6, 9.4]
		"co2_removal": return [-1.1, 3.6, -1.1, 1.8, 9.6]
		"methanator": return [-0.9, 0.9, -0.9, 0.9, 4.7]
		"burner", "co_burner": return [-4.1, 3.3, -1.4, 2.0, 2.9]
		"eq_reactor": return [-2.1, 2.1, -2.1, 2.1, 8.0]
		"eq_bed": return [-1.1, 1.1, -1.1, 1.1, 3.6]
		"gasifier": return [-2.0, 2.0, -2.0, 2.0, 7.3]
		"heater": return [-1.8, 2.3, -1.5, 2.3, 8.8]
		"boiler": return [-1.6, 1.6, -1.0, 1.0, 3.4]
		"stoich_reactor": return [-0.8, 0.8, -0.8, 0.8, 3.1] if _lid != "L09" else [-1.2, 2.4, -0.8, 0.6, 1.8]
		"splitter": return [-1.0, 1.0, -0.8, 1.3, 1.8]
		"nh3_sep": return [-0.8, 0.8, -0.8, 0.8, 4.4]
		"product": return [-1.3, 1.3, -1.3, 1.3, 3.5]
		"stack": return [-1.5, 2.2, -1.5, 2.0, 9.6] if _lid != "L09" else [-0.5, 0.5, -0.4, 0.4, 5.5]
		"packed_bed": return [-0.8, 0.8, -0.8, 0.8, 4.4]
		"column": return [-3.6, 3.4, -1.3, 2.4, 12.6]
		"fermenter": return [-1.4, 1.4, -1.4, 1.4, 7.3]
		"tubular": return [-1.9, 1.9, -1.3, 1.3, 10.9]
		"cstr": return [-2.3, 2.3, -2.3, 2.3, 5.1]
		"relief": return [-0.3, 2.4, -0.7, 0.7, 6.7]
		"absorber": return [-1.0, 2.3, -1.0, 1.7, 9.0]
		"hno3_absorber": return [-1.0, 2.3, -1.0, 1.7, 12.6]
		"gauze_burner": return [-1.4, 1.4, -1.4, 1.5, 3.8]
		"flash": return [-0.9, 0.9, -0.9, 1.1, 4.7]
		"interlock": return [-0.4, 0.4, -0.25, 0.3, 1.6]
		"compressor": return [-1.6, 1.6, -0.8, 0.8, 1.8] if not _loop else [-2.4, 2.4, -1.2, 1.2, 2.6]
		"batch": return [-0.7, 0.7, -0.7, 0.7, 2.4]
	return [-1.3, 1.3, -1.0, 1.0, _height(ty)]

## Which units the level's hero view frames, and from which side. Each level gets its own: the story unit, not the first unit in the list.
## Pass 2 (manager review): chapter 1 and the loop-tuning jobs are framed closer (the hero up to 70 % of the frame height): the red columns and shelving took the frame.
const EYE_Y := 1.5      ## hall look pass: the hero camera's eye height (m) on a build level (attempt 3: 1.65 -> 1.5, inside the 1.4-1.9 rule)
const EYE_LIFT := 0.065  ## attempt 3: the eye-level focus sits this share of the distance above the hero's middle: the lens tips up a few degrees, the hero's feet come down to the instrument bar and the floor shrinks below a quarter of the frame (it took the bottom third)
const EYE_FRAC := 0.6  ## and the share of the frame height the hero fills
const EYE_FRAC_NEAR := 0.8  ## roll-out fix: the closer choice, taken when it is clearer by more than its cost in _frame_hero
const CLOSE_JOBS := ["L01", "L02", "L03", "L04", "L05", "L06", "L29", "L30", "L31", "L32", "L33"]
func _pick_hero() -> Dictionary:
	if _fail_id != "" and _at.has(_fail_id) and _types.has(_fail_id):   # pass 2 (AUDIT step 4): a failed run frames the unit that failed, left of the docked result card
		return {"ids": [_fail_id], "yaw": 0.2 * PI, "front": false, "frac": 0.55, "extra_ids": [], "third": true, "pitch": -0.4}
	if _board != null:   # 0.14: a board level frames its own subject (hall_boards.gd)
		var bh: Dictionary = _board.hero(self, _lid)
		if not bh.is_empty(): return bh
	var by := {}
	for id in _types:
		if not by.has(_types[id]): by[_types[id]] = []
		(by[_types[id]] as Array).append(id)
	if _lid == "L22" and not by.has("tubular") and by.has("heater"):   # L22 open: the empty pad, the reactor to be built on the right third, the heater and its pipe run on the left
		var pp := _pad_at()
		return {"ids": [], "yaw": 0.18 * PI, "front": false, "frac": 0.7, "extra_ids": [], "third": true, "pitch": -0.46, "tside": 0.0, "lift": 0.0, "box": [pp + Vector3(-1.9, 0, -1.3), pp + Vector3(1.9, 10.9, 1.3)]}
	if _lid.begins_with("LIB_") and by.size() == 1 and by.has("feed"):   # a library stage before anything is built: frame the feeds and the floor where the plant goes, not one feed rack in an empty hall
		var fl := Vector3(1e9, 0, 1e9); var fh := Vector3(-1e9, 0, -1e9)
		for fid in by.feed: var fp: Vector3 = _at[fid]; fl = Vector3(minf(fl.x, fp.x), 0, minf(fl.z, fp.z)); fh = Vector3(maxf(fh.x, fp.x), 0, maxf(fh.z, fp.z))
		return {"ids": [], "yaw": 0.12 * PI, "front": false, "frac": 0.5, "extra_ids": [], "third": false, "pitch": -0.46, "box": [fl + Vector3(-1.5, 0, -2.0), fh + Vector3(9.0, 3.0, 2.0)]}
	if _lib != null:   # 11-29: a library stage with its reactor: the reactor from the stage's own side, its props kept in frame (lib_dressing.gd)
		var lh := _lib.hero(by)
		if not lh.is_empty(): return lh
	var pitch := -0.46   # 11-29 (Sigrid round 2): every hall hero is seen from 25-30 degrees down (_frame_hero clamps the rest)
	var ids: Array = []; var yaw := 0.2 * PI; var frac := 0.0; var extra_ids: Array = []; var third := true; var tside := -1.0; var lift := 0.0; var fixed := false   # the hero stands on the right third (the notebook card and the chart take the left)
	if _lid in ["L29", "L30", "L31", "L32", "L33"]: frac = 0.68   # the controlled unit large, left of the loop panel
	if by.has("reformer"): ids = [by.reformer[0]]; extra_ids = by.get("boiler", []); yaw = 0.18 * PI; frac = 0.6   # L28: the Works: the reformer's firebox glowing, its waste-heat boiler beside it
	elif by.has("cstr"): ids = [by.cstr[0]]; extra_ids = by.get("relief", []); yaw = 0.15 * PI; frac = 0.62   # L24: the reactor in its bund, the relief and catch tank in frame
	elif by.has("gauze_burner"): ids = [by.gauze_burner[0]]; yaw = -0.25 * PI; frac = 0.6; pitch = -0.42                 # L26: the ammonia burner and its glowing gauze
	elif by.has("tubular"): ids = [by.tubular[0]]; yaw = 0.18 * PI; frac = 0.64; pitch = -0.2; third = true; tside = 0.0; lift = 0.0   # L22 (Sigrid 11-29, round 2: the heater on the left third, the reactor centre-right): low, the drum against the glass wall, the reactor on the right third with the heater and the pipe run to it on the left
	elif by.has("fermenter"): ids = [by.fermenter[0]]; yaw = 0.12 * PI; frac = 0.62   # L23: the fermenter close (its beer in the sight glass); the still shows in the wide view
	elif _lid == "L27" and by.has("relief"): ids = [by.relief[0]]; extra_ids = [by.flash[0]] if by.has("flash") else []; yaw = 0.22 * PI; frac = 0.62; pitch = -0.44   # L27 (Sigrid 0.14): the relief and its tailpipe in front, the drum behind   # sweep 4: closer and lower on the valve
	elif _lid == "L20" and by.has("splitter"): ids = [by.splitter[0]]; extra_ids = by.get("vent", []) + by.get("flare", []); yaw = 0.2 * PI; frac = 0.5   # L20 (Sigrid 0.14): the purge: the splitter and its vent
	elif _lid == "L21" and (by.has("flash") or by.has("nh3_sep")): ids = [(by.flash if by.has("flash") else by.nh3_sep)[0]]; extra_ids = by.get("cooler", []); yaw = 0.2 * PI; frac = 0.6   # L21 (Sigrid 0.14): the cold separator and its chiller
	elif _lid == "L25" and by.has("absorber"): ids = [by.absorber[0]]; yaw = 0.18 * PI; frac = 0.66   # L25 (Sigrid 0.14): the level is about the absorber, not the beds   # L27: the drum and its relief
	elif by.has("compressor") and by.has("eq_reactor") and (by.has("flash") or by.has("nh3_sep")) and by.has("mixer3"): ids = [by.compressor[0]]; yaw = 0.2 * PI; frac = 0.55   # chapter 5: the recycle compressor in front, the converter it feeds behind
	elif _lid == "L09" and by.has("stoich_reactor"): ids = [by.stoich_reactor[0]]; yaw = 0.1 * PI; frac = 0.75   # L09: the calorimeter bench, the furnace kept in frame
	elif by.has("packed_bed"):                                                      # chapter 4: the bed through its window; 0.13 (Sigrid): a different view per level
		ids = [by.packed_bed[0]]; yaw = 0.1 * PI; frac = 0.72                          # L15: near face on
		if _lid == "L16": yaw = 0.24 * PI; frac = 0.7; fixed = true          # L16: from the right (pulling the exchanger into frame made the bed small and the tags unreadable)
		elif _lid == "L17": yaw = -0.16 * PI; frac = 0.7; fixed = true; tside = 1.0        # L17: from the left   # sweep 4: its own side, not L16 frame
	elif by.has("batch"): ids = by.batch; yaw = 0.1 * PI; frac = 0.66                 # L18: the glass kettles side by side
	elif by.has("gasifier"): ids = [by.gasifier[0]]                                   # L07
	elif by.has("heater") and not by.has("packed_bed"): 
		ids = [by.heater[0]]; frac = 0.78   # L08: the heater fills most of the frame height (0.13, Sigrid: still small)
	elif by.has("eq_bed"): var b: Array = by.eq_bed; ids = [b[b.size() / 2]]; yaw = 0.24 * PI   # L13: the middle bed, its neighbours either side
	elif by.has("eq_reactor"):                                                      # L10-L12: the converter, from a different side each
		ids = [by.eq_reactor[0]]; yaw = (0.2 if _lid != "L11" else -0.2) * PI
		if _lid == "L12": yaw = 0.3 * PI; frac = 0.62
	elif by.has("burner"):
		yaw = -0.2 * PI                                                            # the burner is framed from its front-plate end, the fan set in view
		var bo: String = by.burner[0]
		if _lid == "L03" and by.has("boiler"): ids = [by.boiler[0]]; yaw = 0.2 * PI; frac = 0.6   # L03: the waste-heat boiler (its plume), the burner behind it
		elif _lid == "L05" and by.has("boiler"): ids = [bo, by.boiler[0]]            # L05: the burner and the boiler it feeds
		elif _lid == "L06" and by.has("splitter"): ids = [bo]; extra_ids = [by.splitter[0]]; yaw = 0.3 * PI   # L06: the burner in the middle, the splitter that sets the bypass kept in frame   # sweep 4: from the converter side, not L05 frame
		else: ids = [bo]                                                            # L02
	elif by.has("stoich_reactor"):                                                  # L01 the bench reactor; L04 (exam) from the other side with its props
		ids = [by.stoich_reactor[0]]; yaw = (0.2 if _lid != "L04" else -0.32) * PI; frac = 0.7; third = true   # lower and closer, the vessel on a third
	else: ids = [str(_types.keys()[_types.size() / 2])]
	return {"ids": ids, "yaw": yaw, "front": by.has("burner") and ids.has(by.burner[0]), "frac": frac, "extra_ids": extra_ids, "third": third, "pitch": pitch, "tside": tside, "lift": lift, "fixed": fixed}

## The distance at which the footprint-and-height box fills `frac` of the frame height (and at most `hfrac` of its width at a 16:10 window, the narrowest we ship): a pinhole fit.
## Round units are fitted as footprint circles (a box overstates their silhouette), so 0.5 is the 45-55 % of the frame height the unit itself fills.
func _fit(target: Vector3, corners: Array, yaw: float, pitch: float, frac := 0.5, hfrac := 0.86, aspect := 1.6, extra := []) -> float:
	var t := tan(deg_to_rad((cam.fov if cam != null else 50.0) * 0.5))
	var lo := 3.0; var hi := 45.0
	var dir := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, 1)
	for it in 30:
		var d := (lo + hi) * 0.5
		var eye := target + dir * d
		var f := (target - eye).normalized(); var r := f.cross(Vector3.UP).normalized(); var u := r.cross(f).normalized()
		var y0 := 1e9; var y1 := -1e9; var x0 := 1e9; var x1 := -1e9
		for q in corners:
			var v: Vector3 = (q as Vector3) - eye; var z := maxf(v.dot(f), 0.1)
			var ny := v.dot(u) / (z * t); var nx := v.dot(r) / (z * t * aspect)
			y0 = minf(y0, ny); y1 = maxf(y1, ny); x0 = minf(x0, nx); x1 = maxf(x1, nx)
		var big := maxf((y1 - y0) * 0.5 / frac, (x1 - x0) * 0.5 / hfrac) > 1.0
		if not big and not extra.is_empty():   # props beside the hero (L04's clipboard stand and sample bomb) must stay in the frame, but do not make the hero small
			for q in extra:
				var v2: Vector3 = (q as Vector3) - eye; var z2 := maxf(v2.dot(f), 0.1)
				var ny2 := v2.dot(u) / (z2 * t); var nx2 := v2.dot(r) / (z2 * t * aspect)
				if minf(y0, ny2) < -0.9 or maxf(y1, ny2) > 0.9 or minf(x0, nx2) < -hfrac or maxf(x1, nx2) > hfrac: big = true
		if big: lo = d
		else: hi = d
	return hi

## How much the other units spoil a view from `eye` at `target`: a tall unit nearer than the hero and inside the frame (the L08 stack stood in front of the heater from the
## +z side) is a heavy penalty, one near the edge a light one, and a unit the hero hides is free.
## Roll-out fix (L24: the product tank 7 m off the lens filled the left half and scored as a light edge penalty): what counts is what the frame shows. A unit nearer
## than the hero costs by the share of the frame its box covers and, more, by the share of the hero's box it hides; a unit beside the hero that hides nothing
## and covers little is free.
func _spoil(eye: Vector3, target: Vector3, hero_ids: Array) -> float:
	var t := tan(deg_to_rad(cam.fov * 0.5 if cam != null else 25.0))
	var f := (target - eye).normalized(); var r := f.cross(Vector3.UP).normalized(); var u := r.cross(f).normalized()
	var zt := (target - eye).dot(f); var pen := 0.0
	var hb := []
	for hid in hero_ids:
		if not _at.has(hid): continue
		var b := _proj_box(eye, f, r, u, t, _at[hid], _ext(str(_types[hid])))
		if b.is_empty(): continue
		hb = b if hb.is_empty() else [minf(hb[0], b[0]), maxf(hb[1], b[1]), minf(hb[2], b[2]), maxf(hb[3], b[3]), minf(hb[4], b[4])]
	var ha := _clip_area(hb) if not hb.is_empty() else 0.0
	for id in _at:
		if hero_ids.has(id): continue
		var e := _ext(str(_types[id])); var c: Vector3 = _at[id]
		if eye.x > c.x + float(e[0]) - 1.8 and eye.x < c.x + float(e[1]) + 1.8 and eye.z > c.z + float(e[2]) - 1.8 and eye.z < c.z + float(e[3]) + 1.8 and eye.y < float(e[4]) + 1.5: pen += 100.0   # the lens must not stand in a unit (L03's stack)
		var q := c + Vector3((e[0] + e[1]) * 0.5, e[4] * 0.5, (e[2] + e[3]) * 0.5)
		if (q - eye).dot(f) > zt: continue   # behind the hero's middle: depth, not clutter
		var pb := _proj_box(eye, f, r, u, t, c, e)
		if pb.is_empty(): continue
		var cover := _clip_area(pb) / 4.0
		var occ := 0.0
		if ha > 0.0: occ = _clip_area([maxf(pb[0], hb[0]), minf(pb[1], hb[1]), maxf(pb[2], hb[2]), minf(pb[3], hb[3])]) / ha
		pen += 10.0 * occ + 7.0 * cover
	return pen

## A unit's extent box through a lens (forward f, right r, up u, tan of the half fov t) in -1..1 of a 16:10 frame: [x0, x1, y0, y1, nearest depth];
## empty when the whole box is behind the lens. A corner behind the lens is taken at 0.3 m: the box then runs off the frame's edge, as it does on screen.
func _proj_box(eye: Vector3, f: Vector3, r: Vector3, u: Vector3, t: float, c: Vector3, e: Array) -> Array:
	var x0 := 1e9; var x1 := -1e9; var y0 := 1e9; var y1 := -1e9; var zn := 1e9; var zf := -1e9
	for x in [float(e[0]), float(e[1])]: for y in [0.0, float(e[4])]: for z in [float(e[2]), float(e[3])]:
		var v := c + Vector3(x, y, z) - eye; var dz := v.dot(f); zf = maxf(zf, dz); zn = minf(zn, dz)
		dz = maxf(dz, 0.3)
		var nx := v.dot(r) / (dz * t * 1.6); var ny := v.dot(u) / (dz * t)
		x0 = minf(x0, nx); x1 = maxf(x1, nx); y0 = minf(y0, ny); y1 = maxf(y1, ny)
	if zf < 0.3: return []
	return [x0, x1, y0, y1, zn]

## The area of a box [x0, x1, y0, y1] inside the frame (-1..1 both ways; the whole frame is 4).
func _clip_area(b: Array) -> float:
	return maxf(0.0, minf(b[1], 1.0) - maxf(b[0], -1.0)) * maxf(0.0, minf(b[3], 1.0) - maxf(b[2], -1.0))

## Eye-level framing: the rest of the plant standing behind the hero, inside the frame, gives the shot depth (lit islands receding). Up to 2.
func _depth_bonus(eye: Vector3, foc: Vector3, hero_ids: Array) -> float:
	var t := tan(deg_to_rad(cam.fov * 0.5 if cam != null else 25.0))
	var f := (foc - eye).normalized(); var r := f.cross(Vector3.UP).normalized()
	var zt := (foc - eye).dot(f); var b := 0.0
	for id in _at:
		if hero_ids.has(id): continue
		var v: Vector3 = (_at[id] as Vector3) - eye; var z := v.dot(f)
		if z > zt + 1.5 and absf(v.dot(r) / (z * t * 1.6)) < 0.8: b += 0.5
	return minf(b, 2.0)

func _frame_hero() -> void:
	var h := _pick_hero()
	var lo := Vector3(1e9, 0, 1e9); var hi := Vector3(-1e9, 0, -1e9); var top := 0.0
	for id in h.ids:
		var c: Vector3 = _at[id]; var e := _ext(str(_types[id]))
		if _lid == "L04" and str(_types[id]) == "stoich_reactor": e = [-2.3, 2.0, -1.0, 1.8, 3.1]   # the clipboard stand and the sample bomb are in the frame
		lo = Vector3(minf(lo.x, c.x + e[0]), 0, minf(lo.z, c.z + e[2])); hi = Vector3(maxf(hi.x, c.x + e[1]), 0, maxf(hi.z, c.z + e[3])); top = maxf(top, e[4])
	var corners: Array = []; var extra: Array = []
	for xid in h.extra_ids:   # units kept in frame without setting its size
		var xc: Vector3 = _at[xid]; var xe := _ext(str(_types[xid]))
		for x in [xc.x + float(xe[0]), xc.x + float(xe[1])]: for z in [xc.z + float(xe[2]), xc.z + float(xe[3])]: extra.append(Vector3(x, 0.0, z)); extra.append(Vector3(x, float(xe[4]), z))
	for id in h.ids:
		var c: Vector3 = _at[id]; var ty := str(_types[id]); var e := _ext(ty)
		if ty in ["eq_reactor", "eq_bed", "gasifier", "stoich_reactor", "nh3_sep", "product", "stack", "packed_bed"] and not (_lid == "L09" and ty in ["stoich_reactor", "stack"]):   # round: twelve points on the footprint circle, at the foot and at the top
			var rr := maxf(float(e[1]), float(e[3])) if ty != "stack" else 1.5
			for k in 12: for y in [0.0, float(e[4])]: corners.append(c + Vector3(cos(k * TAU / 12.0) * rr, y, sin(k * TAU / 12.0) * rr))
		else:
			for x in [c.x + float(e[0]), c.x + float(e[1])]: for y in [0.0, float(e[4])]: for z in [c.z + float(e[2]), c.z + float(e[3])]: corners.append(Vector3(x, y, z))
		if _lid == "L04" and ty == "stoich_reactor":   # the clipboard stand, the inspection tag and the sample bomb stay in the frame
			for p in [Vector3(-1.9, 0.0, 0.9), Vector3(-1.9, 1.7, 0.9), Vector3(1.2, 0.0, 0.8), Vector3(1.2, 1.7, 0.8)]: extra.append(c + p)
	for q in h.get("extra_pts", []): extra.append(q)   # 11-29: props kept in frame (a library stage's dressing)
	if h.has("box"):   # 0.14: a board level frames a box of its own (hall_boards.gd), not the units' footprints
		var bx: Array = h.box; var b0: Vector3 = bx[0]; var b1: Vector3 = bx[1]
		lo = Vector3(b0.x, 0, b0.z); hi = Vector3(b1.x, 0, b1.z); top = b1.y; corners = []
		for x in [b0.x, b1.x]: for y in [b0.y, b1.y]: for z in [b0.z, b1.z]: corners.append(Vector3(x, y, z))
	var target := Vector3((lo.x + hi.x) * 0.5, top * 0.5, (lo.z + hi.z) * 0.5)
	var pitch := clampf(float(h.get("pitch", -0.46)), -0.52, -0.44) if _board == null else float(h.get("pitch", -0.4))
	var eye_lvl := _board == null and _fail_id == "" and not h.has("box") and _lid != "L09"   # hall look pass (12-05): a build level's hero is seen from eye height, like a person standing in the hall   # 25-30 degrees down for a build level (11-29 rule); a board level keeps its own, shallower pitch: a steeper lens climbs into the crane and the roof
	var sg := signf(float(h.yaw)); var best := 1e9; var by := float(h.yaw); var bd := 10.0; var bp := pitch
	var cands: Array = []   # the level's own side first, then the others; the burner keeps its front-plate side unless nothing else is clear
	for k in [1.0, 1.5, 0.5, 2.0, 2.5]: cands.append([float(h.yaw) * k / 1.0 if absf(float(h.yaw) * k) < PI * 0.55 else sg * PI * 0.5, 0.0])
	for k in [1.0, 1.5, 0.5, 2.0]: cands.append([-float(h.yaw) * k, 3.0 if bool(h.get("front", false)) else 0.6])
	for q in [0.05, 0.12, 0.2, 0.28, 0.36, 0.44]: for sgn in [-1.0, 1.0]: cands.append([sgn * q * PI, 0.8 if bool(h.get("front", false)) else 0.3])   # 11-29: a finer sweep, so a tall unit near the lens can be walked round
	if bool(h.get("fixed", false)): cands = [[float(h.yaw), 0.0]]   # 11-29: a library stage keeps its own side (its dressing is placed for it; the sweep sent all eight to one yaw)
	var tside0 := float(h.get("tside", 1.0)); var bside := tside0
	var sides: Array = [tside0, -tside0] if (bool(h.get("third", false)) and tside0 != 0.0) else [tside0]   # 11-29: the hero stands on whichever third leaves the near tall units out of the frame
	var fracs: Array = [EYE_FRAC, EYE_FRAC_NEAR] if eye_lvl else [0.0]   # roll-out fix (L22, L24): a closer, larger hero is the second choice, for when every side at EYE_FRAC has a unit between the lens and the hero
	for ii in cands.size() * fracs.size():
		var fi := ii / cands.size(); var i := ii % cands.size()
		var yw: float = cands[i][0]
		var fr := minf(float(h.frac) if float(h.frac) > 0.0 else (0.62 if bool(h.get("front", false)) else 0.5), 0.7 if _lid in CLOSE_JOBS else 0.58); var hf := _hfrac_cap(float(h.get("hfrac", 0.62 if bool(h.get("third", false)) else 0.86)))
		if eye_lvl: fr = float(fracs[fi])
		var pt := pitch if not eye_lvl else 0.0
		var d := 10.0
		for it in (3 if eye_lvl else 1):   # eye level: the pitch follows from the distance (the lens at EYE_Y), the distance from the pitch
			d = _fit(target, corners, yw, pt, fr, hf, 1.6, extra)   # 11-29: the hero fills 40-50 % of the frame height (frac <= 0.58 of the fitted box), and on a third it must still fit
			if not extra.is_empty() and not h.has("box"): d = minf(d, _fit(target, corners, yw, pt, fr, hf, 1.6) * 1.3)   # sweep 2 (Sigrid, L06: "high, far camera"): a prop kept in frame may be cut at the edge; it never shrinks the hero by more than a quarter
			if eye_lvl: pt = asin(clampf((target.y + EYE_LIFT * d - EYE_Y) / d, -0.3, 0.35))   # eye.y = focus.y - sin(pitch) * d
		var dir := Basis(Vector3.UP, yw) * Basis(Vector3.RIGHT, pt) * Vector3(0, 0, 1)
		for si in sides.size():
			var sd: float = sides[si]
			var foc := target - Vector3(0, 0.06 * d, 0)
			if bool(h.get("third", false)) or eye_lvl: foc = target + Vector3(0, (EYE_LIFT if eye_lvl else 0.03) * d, 0) + Vector3(cos(yw), 0, -sin(yw)) * 0.17 * d * sd * (1.0 if bool(h.get("third", false)) else 0.0)
			var eye := foc + dir * d
			var sp := _spoil(eye, foc, h.ids)
			var pen := float(cands[i][1]) + 0.05 * float(i) + 0.4 * float(si) + 0.9 * float(fi) + sp + maxf(0.0, absf(yw) / PI - (0.42 if eye_lvl else 0.3)) * 10.0   # from the side the runs to the rack cross the whole frame
			if eye_lvl: pen -= _depth_bonus(eye, foc, h.ids)
			if eye_lvl and pen < best and not _line_clear(eye, foc, true): pen += 8.0   # nothing (a riser, a post, a rack column) between the lens and the hero
			if eye.x < HALL_MIN.x or eye.x > HALL_MAX.x or eye.z > HALL_MAX.z or eye.y > HALL_MAX.y - 0.3: pen += 50.0   # the hall's walls and roof clamp the camera
			if eye.y > 12.4 and absf(eye.x + 9.0) < 5.0: pen += 12.0   # the overhead crane's bridge (x = -9, 13-14.5 m) must not fill the top of the frame
			if OS.get_environment("CB_CAMDBG") == "1": print("CANDDBG yaw=%.2f side=%.0f d=%.1f eye=%s pen=%.2f spoil=%.2f" % [yw / PI, sd, d, str(eye), pen, sp])
			if pen < best: best = pen; by = yw; bd = d; bside = sd; bp = pt
	pitch = bp
	if _board == null and not eye_lvl: bd = minf(bd, maxf(8.0, (13.4 - target.y) / sin(-pitch)))   # 11-29: the lens stays under the crane bridge and clear of the roof; a wide scene is cropped at its edges before the eye climbs into the girders
	t_yaw = by; t_pitch = pitch; t_dist = bd
	t_focus = target - Vector3(0, 0.06 * bd, 0)   # the unit sits a little above the middle: the instrument bar takes the bottom of the frame
	if eye_lvl: t_focus = target + Vector3(0, EYE_LIFT * bd, 0)
	if bool(h.get("third", false)):   # the vessel on the left third and lower, the rack behind it, not half a frame of floor
		t_focus = target + Vector3(0, (EYE_LIFT if eye_lvl else 0.03) * bd, 0) + Vector3(cos(by), 0, -sin(by)) * 0.17 * bd * bside
	t_focus.y += float(h.get("lift", 0.0))
	if _board != null: _board.shift(self)   # 0.14: a board level's subject stands left of its worksheet
	if OS.get_environment("CB_CAMDBG") == "1":
		var dir2 := Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1)
		print("CAMDBG hero=%s lid=%s yaw=%.2f pen=%.2f focus=%s dist=%.2f eye=%s" % [str(h.ids), _lid, by / PI, best, str(t_focus), bd, str(t_focus + dir2 * bd)])

## The camera pans (the eye stays, the focus moves right) by half of `cover` px, so the subject stands in the part of the window a worksheet or the result card
## leaves free. A pan moves near and far things alike on the screen; sliding the camera sideways would push the near ones off the edge.
func pan_for_cover(cover: float) -> void:
	if cam == null or cover <= 0.0: return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0: return
	var wd := 2.0 * t_dist * tan(deg_to_rad(cam.fov * 0.5)) * (vp.x / vp.y)   # world width of the frame at the focus
	var dir := Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1)
	var eye := t_focus + dir * t_dist
	var foc := t_focus + (Basis(Vector3.UP, t_yaw) * Vector3.RIGHT) * (cover * 0.5 / vp.x) * wd
	var v := eye - foc
	t_focus = foc; t_dist = v.length(); t_yaw = atan2(v.x, v.z); t_pitch = -asin(clampf(v.y / maxf(v.length(), 0.001), -1.0, 1.0))

## A hero that must fit left of the result card uses only the free share of the width (a board level's own hfrac already does).
func _hfrac_cap(hf: float) -> float:
	var c := _cover_px(); var w := get_viewport().get_visible_rect().size.x
	return hf if c <= 0.0 or _board != null or w <= 1.0 else minf(hf, clampf((1.0 - c / w) * 0.9, 0.3, 0.86))

## Px of the right side the worksheet or the result card covers.
func _cover_px() -> float:
	if app == null or app.plant_world == null: return 0.0
	return maxf(float(app.plant_world.board_cover), float(app.plant_world.end_cover))

var _fr_seen: Array = []     ## the hero frame of a build level, to tell an untouched camera
var _cov_seen := 0.0
## The result frame's pull-back: the first of these (metres back, radians round) whose lens is clear (_lens_clear). A mid frame that itself stands against
## the roof or a wall (L38's board view) is walked in toward the subject until the lens is clear; none clear, the mid frame stays.
## Roll-out fix (L08: the result walked in to a close-up of the heater's casing): a build level's result only ever pulls back; the walk-ins are for a board
## view that stands against the roof. Each pull also turns a little round.
const RESULT_PULLS_BUILD := [[2.5, 0.3], [2.5, -0.3], [2.0, 0.14], [2.0, -0.14], [1.2, 0.08], [1.2, -0.08], [3.5, 0.2], [3.5, -0.2], [5.0, 0.12], [5.0, -0.12], [7.0, 0.1], [7.0, -0.1]]   # every one turns too: a straight pull is the mid shot from further back (look_cam_flow, styrene)
const RESULT_PULLS := [[2.5, 0.3], [2.5, -0.3], [2.0, 0.14], [2.0, -0.14], [1.2, 0.08], [1.2, -0.08], [0.8, 0.0], [-1.5, 0.1], [-3.0, 0.1], [-5.0, 0.0], [-7.0, 0.0], [-9.0, 0.0]]
## BUGS 166: the projected extent of every built unit (feeds aside) through the lens the camera is heading to, in -1..1 of the frame: [x0, x1, y0, y1],
## empty when a unit stands behind the lens.
func _unit_span() -> Array:
	var vp := get_viewport().get_visible_rect().size
	if cam == null or vp.x <= 1.0 or vp.y <= 1.0: return [-1.0, 1.0, -1.0, 1.0]
	var eye := lens_eye(); var f := (t_focus - eye).normalized(); var r := f.cross(Vector3.UP).normalized(); var u := r.cross(f)
	var t := tan(deg_to_rad(cam.fov * 0.5)); var asp := vp.x / vp.y
	var x0 := 1e9; var x1 := -1e9; var y0 := 1e9; var y1 := -1e9
	for id in _at:
		var ty := str(_types.get(id, ""))
		if ty in ["", "feed"]: continue
		var c: Vector3 = _at[id]; var e := _ext(ty)
		for x in [float(e[0]), float(e[1])]: for y in [0.0, float(e[4])]: for z in [float(e[2]), float(e[3])]:
			var v := c + Vector3(x, y, z) - eye; var dz := v.dot(f)
			if dz < 0.5: return []
			x0 = minf(x0, v.dot(r) / (dz * t * asp)); x1 = maxf(x1, v.dot(r) / (dz * t * asp)); y0 = minf(y0, v.dot(u) / (dz * t)); y1 = maxf(y1, v.dot(u) / (dz * t))
	return [x0, x1, y0, y1] if x0 <= x1 else [-1.0, 1.0, -1.0, 1.0]
## The free part of the frame in -1..1: left of the result card, above the instrument bar (12 % of the height), less a margin `m`.
func _free_box(m := 0.0) -> Array:
	var vp := get_viewport().get_visible_rect().size
	return [-1.0 + m, 1.0 - 2.0 * _cover_px() / maxf(vp.x, 1.0) - m, -0.76 + m, 1.0 - m]
func _units_in_view(m := 0.0) -> bool:
	var s := _unit_span(); var fb := _free_box(m)
	return not s.is_empty() and s[0] >= fb[0] and s[1] <= fb[1] and s[2] >= fb[2] and s[3] <= fb[3]
## Trucks the camera (focus and eye together: yaw and pitch stay) so the units' extent sits in the middle of the free part of the frame.
func _centre_units() -> void:
	var s := _unit_span(); var fb := _free_box()
	if s.is_empty() or cam == null: return
	var vp := get_viewport().get_visible_rect().size; var t := tan(deg_to_rad(cam.fov * 0.5)); var asp := vp.x / maxf(vp.y, 1.0)
	var dir := Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1); var r := (-dir).cross(Vector3.UP).normalized(); var u := r.cross(-dir)
	var dx := (float(s[0]) + float(s[1])) * 0.5 - (float(fb[0]) + float(fb[1])) * 0.5; var dy := (float(s[2]) + float(s[3])) * 0.5 - (float(fb[2]) + float(fb[3])) * 0.5
	t_focus += r * clampf(dx, -0.4, 0.4) * 0.8 * t_dist * t * asp + u * clampf(dy, -0.4, 0.4) * 0.8 * t_dist * t   # damped: a unit near the lens swings the span hard
## BUGS 166 (hand play: propylene's result cut the beds at the left edge and left the product tank out): the won result's own frame cut a unit, so the
## whole train from the nearest side to the stage's own that holds it: 25 degrees down (the hall rule), the units centred left of the card and above the
## instrument bar, the lens inside the hall and clear. Still a step back from the build view where the lens allows. None found, the frame stays.
func _train_frame(dmin := 10.0) -> void:   # round 4: dmin, one step behind the build view first (styrene's train frame stood 0.1 m behind it), then from 10 m
	var f0 := t_focus; var y0 := t_yaw; var p0 := t_pitch; var d0 := t_dist
	var lo := Vector3(1e9, 0, 1e9); var hi := Vector3(-1e9, 0, -1e9)
	for id in _at:
		if str(_types.get(id, "")) in ["", "feed"]: continue
		var c: Vector3 = _at[id]; lo = Vector3(minf(lo.x, c.x), 0, minf(lo.z, c.z)); hi = Vector3(maxf(hi.x, c.x), 0, maxf(hi.z, c.z))
	if lo.x > hi.x: return
	var yaws: Array = []   # roll-out fix (look_cam_flow, styrene): turned first, straight last; the straight train frame is the mid shot from further back
	for k in range(1, 9): yaws.append(k * 0.06 * PI); yaws.append(-k * 0.06 * PI)
	yaws.append(0.0)
	for d_start in [maxf(10.0, dmin), 10.0]:
		for yo in yaws:
			var d: float = d_start
			while d <= 40.0:
				t_yaw = y0 + float(yo); t_pitch = -0.44; t_dist = d; t_focus = (lo + hi) * 0.5 + Vector3(0, 2.0, 0)
				for it in 8: _centre_units()
				var eye := lens_eye()
				if eye.y > HALL_MAX.y - 0.3: break   # further back only climbs higher
				if _units_in_view(0.03) and _lens_clear():
					if t_dist < d0:
						var fk := t_focus; t_dist = d0
						for it in 8: _centre_units()
						if not (_units_in_view(0.03) and _lens_clear()): t_focus = fk; t_dist = d
					if OS.get_environment("CB_CAMDBG") == "1": print("TRAINDBG %s yaw %.2f -> %.2f dist %.1f eye %s" % [_lid, y0 / PI, t_yaw / PI, t_dist, str(lens_eye())])
					return
				d += 1.0
	t_focus = f0; t_yaw = y0; t_pitch = p0; t_dist = d0
func _result_pull() -> void:
	var f0 := t_focus; var y0 := t_yaw; var d0 := t_dist; var p0 := t_pitch
	var hids: Array = _pick_hero().get("ids", []) if _board == null else []
	var bsp := 1e9; var bpull: Array = []
	var ey := lens_eye().y if _board == null and lens_eye().y < 2.5 else -1.0   # round 4: an eye-level hero keeps its eye height when it pulls back (L10: a lens tipped up at the converter sank to 0.96 m)
	for rp in (RESULT_PULLS if _board != null else RESULT_PULLS_BUILD):
		t_focus = f0; t_yaw = y0 + float(rp[1]); t_dist = d0 + float(rp[0])
		if ey > 0.0 and t_dist > 0.5: t_pitch = asin(clampf((f0.y - ey) / t_dist, -0.6, 0.6))
		if _board == null:   # hall look pass: a build level's result is its own clean shot: no post or tank in the foreground, no unit cut at the frame's edge
			if t_dist > 3.0 and _line_clear(lens_eye(), t_focus, true):
				var sp := _spoil(lens_eye(), t_focus, hids)
				if sp < 2.0: return
				if sp < bsp: bsp = sp; bpull = [t_yaw, t_dist, t_pitch]
			continue
		if t_dist > 3.0 and _lens_clear(): return
	if not bpull.is_empty():   # no pull is spotless: the least spoiled clear one, still back from the mid
		t_focus = f0; t_yaw = bpull[0]; t_dist = bpull[1]; t_pitch = bpull[2]; return
	for yo in [0.0, 0.14, -0.14]:   # a mid frame from outside the hall (L38's board view stood 40 m off, clamped to the roof corner): come in along the line to the subject until the lens is inside and clear
		t_yaw = y0 + yo; t_pitch = p0
		var dir := Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1)
		var t_exit := INF
		for a in 3:
			if absf(dir[a]) > 1e-5:
				var lim: float = (HALL_MAX[a] - 0.3 - f0[a]) / dir[a] if dir[a] > 0.0 else (HALL_MIN[a] + 0.3 - f0[a]) / dir[a]
				t_exit = minf(t_exit, lim)
		var d := minf(d0, t_exit - 0.5)
		while d > 4.0:
			t_dist = d
			if _lens_clear(): return
			d -= 1.5
	t_focus = f0; t_yaw = y0; t_dist = d0; t_pitch = p0

## The eye the camera's targets give.
func lens_eye() -> Vector3: return t_focus + Basis(Vector3.UP, t_yaw) * Basis(Vector3.RIGHT, t_pitch) * Vector3(0, 0, 1) * t_dist
## Sweep 5 (Sigrid: the result camera sat in black steel): the lens is inside the hall, nothing stands within 0.5 m of it, and nothing crosses the first
## 60 % of the line to the subject. Models whose box holds the subject point (the subject itself, the floor, the hall shell) do not count.
func _lens_clear() -> bool:
	if OS.get_environment("CB_CAMDBG") == "3": print("LENSDBG %s eye %s focus %s dist %.1f" % [_lid, str(lens_eye()), str(t_focus), t_dist])
	return _line_clear(lens_eye(), t_focus)
func _line_clear(eye: Vector3, foc: Vector3, near := false) -> bool:   # near: also nothing within 0.7 m of the first 2.4 m of the view (a post or a tank filling the foreground)
	if eye.x < HALL_MIN.x or eye.x > HALL_MAX.x or eye.z < HALL_MIN.z or eye.z > HALL_MAX.z or eye.y > HALL_MAX.y - 0.3 or eye.y < 0.4: return false
	var near_end := eye.lerp(foc, 0.6)
	var fw := (foc - eye).normalized(); var n1 := eye + fw * 1.2; var n2 := eye + fw * 2.4
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null: continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if bb.has_point(foc): continue
		if bb.grow(0.5).has_point(eye) or bb.intersects_segment(eye, near_end) or (near and (bb.grow(0.7).has_point(n1) or bb.grow(0.7).has_point(n2))):
			if OS.get_environment("CB_CAMDBG") == "3": print("LENSDBG blocked by %s %s" % [m.get_path(), str(bb)])
			return false
	return true

## A won run's card is up (a missed goal frames its failed unit instead, _goal_fail).
func _result_frame() -> bool:
	if app == null or _fail_id != "": return false
	var eu = app.get("end_ui")
	return eu != null and is_instance_valid(eu) and bool((eu as Node).get_meta("won", false))

## The result card docked (or left): frame the hero again in the free part, unless the player has moved the camera.
func _cover_watch() -> void:
	var c := _cover_px() if _board == null else float(app.plant_world.end_cover)
	if absf(c - _cov_seen) < 4.0: return
	_cov_seen = c
	if _board != null and _preset == "plant": _board._reframe(); return   # a board level's hero re-frames in hall_boards.gd (pass 3: board levels now open on it, so the card's dock and close reach it here)
	if _fr_seen.size() < 3: return
	var untouched: bool = t_focus.distance_to(_fr_seen[0]) < 0.05 and absf(t_yaw - float(_fr_seen[1])) < 0.01 and absf(t_dist - float(_fr_seen[2])) < 0.05
	if untouched: set_camera(_preset)

const GEN_PRESETS := {
	"wide": [Vector3(0.0, 2.5, -4.0), PI * 0.12, -0.26, 24.0],
	"plant": [Vector3(0.0, 2.2, -4.0), -PI * 0.2, -0.46, 15.0],   # the hero's stand-in until the plant stands (bug 12: at -0.22 a hero asked for at load came out 8-12 degrees down); the hero itself is 25-30 degrees down
	"close": [Vector3(0.0, 2.0, -6.0), PI * 0.05, -0.12, 9.0],
}
func set_camera(spec: String) -> void:
	for part in spec.replace(" ", ",").split(",", false):   # CB_CAM hands "nbclose plant": spaces separate too (every 0.11 hall shot had silently been "wide")
		var p := part.strip_edges()
		if p == "plant" and not _at.is_empty():   # the hero view: the unit that tells the level's story, whole, 45-55 % of the frame high, three-quarter, ~30 degrees down
			_preset = p; _frame_hero(); continue
		if p == "port" and _port_at != Vector3.ZERO:   # QA only: the L22 inspection port close up
			_preset = p; t_focus = _port_at; t_yaw = 1.25; t_pitch = -0.1; t_dist = 3.2; continue
		if p == "stack" and not _analyser.is_empty():   # the flue analyser close up
			_preset = p; t_focus = _stack_at + Vector3(-0.7, 1.9, -0.5); t_yaw = -0.42; t_pitch = -0.14; t_dist = 5.0; continue   # 0.13 (Sigrid): back far enough to see the probe, the sample line down the stack and the cabinet
		if not GEN_PRESETS.has(p): continue
		_preset = p
		var v: Array = GEN_PRESETS[p]; t_focus = _ctr + Vector3(0, (v[0] as Vector3).y, 0); t_yaw = v[1]; t_pitch = v[2]
		t_dist = clampf(_span * float(v[3]) / 22.0, 7.0, float(v[3]) * 1.4)   # phase C: distance scales with the plant, not a fixed spot in the hall
		if p == "plant" and _board == null: t_pitch = asin(clampf((t_focus.y - EYE_Y) / t_dist, -0.3, 0.35))   # round 4 (bug 12 under the eye-level rule): the stand-in for the hero view is at eye level too (it stood at 11.5 m)
	if _lid == "L22" and _preset == "wide" and not _at.is_empty():   # 11-29 (Sigrid): lower three-quarter framing, the plant against the glass wall and the dressed floor in front
		var rp := _pad_at()
		for idr in _types: if str(_types[idr]) == "tubular": rp = _at[idr]
		var hr := 10.9   # 11-29 (Sigrid round 2): orbited ~25 degrees round from the heater's side, the reactor clear of the heater, on the left third at ~45 % of the frame height; the pump is off the bottom centre
		t_yaw = -0.02 * PI; t_pitch = -0.22
		var cs: Array = []
		for k in 12: for yv in [0.0, hr]: cs.append(rp + Vector3(cos(k * TAU / 12.0) * 1.75, yv, sin(k * TAU / 12.0) * 1.75))
		t_dist = _fit(rp + Vector3(0, hr * 0.5, 0), cs, t_yaw, t_pitch, 0.45, 0.9, 1.6)
		var tf := tan(deg_to_rad((cam.fov if cam != null else 50.0) * 0.5))
		t_focus = rp + Vector3(0, hr * 0.5 + 0.03 * t_dist, 0) + Vector3(cos(t_yaw), 0, -sin(t_yaw)) * 0.34 * t_dist * tf * 1.6
	if _board == null or _preset != "plant":   # round 3: the view stands left of the result card (a board level's hero already stands left of its worksheet, in _frame_hero)
		pan_for_cover(_cover_px() if _board == null else 0.0); _fr_seen = [t_focus, t_yaw, t_dist]   # bug 75: a board level's result card docks where its worksheet stands: the wide view does not pan for it (it moved on every result and back on Retry)
	if _preset == "plant" and not _at.is_empty() and _result_frame():   # sweep 4: a won run is seen from its own place, back and a little round; sweep 5: never into a beam, a column or through a wall
		var dmid := t_dist
		_result_pull()
		if _lib != null and not _units_in_view():   # BUGS 166 (propylene's snake of beds): the won result's own frame cut a unit, so the whole train from a corner of the hall
			_train_frame(dmid + 1.2)
		if _board == null: _fr_seen = [t_focus, t_yaw, t_dist]
	_aim_key()
	if OS.has_environment("CB_SHOT"):
		_snap_cam()
		if OS.get_environment("CB_LIGHTOFF") != "":   # debug: hide the plant's lights ("plant"), the hall's ("hall") or the particles ("fx")
			var w := OS.get_environment("CB_LIGHTOFF")
			for l in find_children("*", "Light3D", true, false):
				if w in ["hallspot", "hallomni", "halldir"] and not plant.is_ancestor_of(l) and l.get_class() == {"hallspot": "SpotLight3D", "hallomni": "OmniLight3D", "halldir": "DirectionalLight3D"}[w]: (l as Light3D).visible = false
				elif w in ["plant", "hall"] and (w == "plant") == plant.is_ancestor_of(l): (l as Light3D).visible = false
			if w == "fx": for q in find_children("*", "GPUParticles3D", true, false): (q as Node3D).visible = false
		if OS.get_environment("CB_CAMDBG") == "2":
			for l in find_children("*", "Light3D", true, false): if (l as Light3D).visible and (l as Light3D).light_energy > 0.0: print("LIGHTDBG %s %s e=%.2f c=%s spec=%.2f" % [l.get_class(), str((l as Node3D).global_position), (l as Light3D).light_energy, str((l as Light3D).light_color), (l as Light3D).light_specular])
		if OS.get_environment("CB_CAMDBG") == "1": print("CAMDBG preset=%s focus=%s cam=%s glow=%s types=%s anchors=%s" % [_preset, str(t_focus), str(cam.position if cam else Vector3.ZERO), str(_glow.keys()), str(_types), str(anchors)])
func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_1: set_camera("wide"); return true
		KEY_2: set_camera("plant"); return true
		KEY_3: set_camera("close"); return true
		KEY_Q: t_yaw -= PI / 8.0; return true
		KEY_E: t_yaw += PI / 8.0; return true
	return false

func pad_controls() -> Array: return []
func pad_cams() -> Array: return ["wide", "plant", "close", "stack"] if not _analyser.is_empty() else ["wide", "plant", "close"]
