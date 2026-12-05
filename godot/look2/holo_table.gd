class_name HoloTable
extends RefCounted
## 0.14 pass 2 (AUDIT step 1-2): the drafting table of the build jobs was the classic island (salt flats, sea, lamp posts, toy pastel models): the old look,
## and the first thing a build job shows. In the new look the classic plot (the same grid, parts, pipes and picking: nothing in the build logic changes)
## stands on a drafting table. The classic look (CB_LOOK2=0) never calls this.
## Hall look attempt 3 (art director on attempts 1-2: "reads as a sci-fi level editor, not the amber hall"): the table is a lit object in the same dark hall as
## the mid frame. A blueprint sheet on a wooden top under a warm pendant, the parts as pale card-and-brass models, the plant still to build in pencil, seen
## through a perspective lens from a seated eye, the table in a glass-walled drafting office on the hall floor with the hall out of focus beyond the glass.
## The cyan hologram pass, the cyan model overlay and the photo walls are gone.
## Attempt 4 (art director: open 5.5, "faint ghosts, blank grid, nowhere to land"): the plant to build is inked line art (light fill, dark outline), the
## next part in teal on a teal-ruled slot under the lamp's pool, a dimmer ceiling fill for the rest of the sheet, and the hall's vessels and lamps out of focus.
## Attempt 5 (art director: open 6.0, "half the frame is empty board, flat light, a hall that shares nothing with the mid frame"): one warm pool on the
## plant fading to dark, a fine rule and pencilled pipe runs on the sheet, pinned pages at its edges, warm card models, and the hall's amber haze and sodium
## lamps beyond the glass. The square-on view that would fill the frame is not kept (see TABLE_YAW_OFF).

const LENS_FOV := 24.0     ## the table's lens (vertical degrees); its distance follows the view height (PlantCamera.set_lens). A long lens: the rays stay within
                           ## 12 degrees of parallel, so picking, port pips and the fit behave as on the orthographic rig the build flows were tuned on (at 38-42 degrees
                           ## L25's far beds hid one another and a far port slid under the build checklist)
const LENS_PITCH := 35.0   ## degrees down: the classic rig's (at 22 L25's beds covered one another and clicks opened the wrong bed)

static func dress(pw: Node3D) -> void:
	if pw == null or pw.has_meta("holo_table"): return
	pw.set_meta("holo_table", true)
	var rich := Look2.auto_tier() in ["ultra", "high"]
	for c in pw.get_children():
		if c is WorldEnvironment: (c as WorldEnvironment).environment = _env()
		elif c is OmniLight3D: (c as OmniLight3D).visible = false
		elif c is DirectionalLight3D:
			var dl := c as DirectionalLight3D; dl.light_color = Color(0.62, 0.72, 0.9); dl.light_energy = 0.1; dl.shadow_enabled = false   # the cool counter-light from the hall's glazing, as in the hall; the warm lamp is the key
		elif c is MultiMeshInstance3D: (c as Node3D).visible = false   # the fence posts
		elif c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var lines: bool = mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_surface_count() > 0 and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) == Mesh.PRIMITIVE_LINES
			if lines: mi.material_override = _ink_mat()   # the plot's grid, ruled in ink on the sheet
			else: mi.visible = false   # land, pad, pier, sea, rails, lamp posts
	for n in ["scenery", "critters"]:
		var s = pw.get(n)
		if s is Node3D: (s as Node3D).visible = false; (s as Node3D).process_mode = Node.PROCESS_MODE_DISABLED
	_table(pw, rich)
	var ho := Holo.new(); ho.name = "HoloUnits"; ho.pw = pw; pw.add_child(ho)
	var rig = pw.get("cam_rig")
	if rig != null and rig.has_method("set_lens"): rig.set_lens(LENS_FOV, LENS_PITCH)
	var cam: Camera3D = pw.get("cam")
	if cam != null:
		cam.set_meta("tag_ortho_design", true)   # Tag3D keeps the table's name tags at their design size under the perspective lens
		cam.near = 1.0; cam.far = 900.0

## The ruled grid: blue-black ink, the major lines heavier (the classic grid's vertex alpha).
const INK := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(0.06, 0.12, 0.24); ALPHA = clamp(COLOR.a * 0.75, 0.0, 1.0); }
"""
static func _ink_mat() -> ShaderMaterial:
	var sh := Shader.new(); sh.code = INK; var m := ShaderMaterial.new(); m.shader = sh; return m

## Placed units are models on the sheet (Sigrid, sweep 2: the classic low-poly models read as the old graphics; attempt 3: cyan holograms read as another
## game): every mesh of a placed unit gets a lit card-and-brass overlay (pale card body, a warm metal sheen, darker toward the foot), so the lamp shapes
## them and the sheet shows through nothing. Re-applied twice a second for new meshes. Placement and blueprint ghosts keep their own look; hover and
## selection overlays still draw on top.
const UNIT_MODEL := """
shader_type spatial;
render_mode cull_back;
uniform vec3 card = vec3(0.80, 0.74, 0.62);
uniform vec3 brass = vec3(0.70, 0.52, 0.28);
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(card, brass, 0.35 * (1.0 - up)) * (0.8 + 0.2 * smoothstep(0.0, 3.0, wp.y));
	METALLIC = 0.25; ROUGHNESS = 0.55; SPECULAR = 0.4;
	EMISSION = brass * rim * 0.06;
}
"""
static var _unit_mat: ShaderMaterial
static func unit_mat() -> ShaderMaterial:
	if _unit_mat == null:
		var sh := Shader.new(); sh.code = UNIT_MODEL; _unit_mat = ShaderMaterial.new(); _unit_mat.shader = sh
	return _unit_mat

class Holo extends Node:
	var pw: Node3D
	var t := 0.0
	var clock := 0.0
	func _process(dt: float) -> void:
		t += dt; clock += dt
		if pw == null or not pw.visible: return
		var host: Node3D = pw.get_node_or_null("HoloBlueprint")
		if host != null:
			for g in host.get_children():
				var nm := g.get_node_or_null("InkName") as Label3D
				if nm != null: HoloTable.sync_plate(nm)
				if bool(g.get_meta("ink_next", false)): HoloTable.pulse(g as UnitModel, clock)
		if t < 0.5: return
		t = 0.0
		HoloTable.aim_lamp(pw)
		var units = pw.get("_units")
		if not (units is Dictionary): return
		var m := HoloTable.unit_mat()
		for u in (units as Dictionary).values():
			if not is_instance_valid(u): continue
			for mi in (u as Node).find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).material_overlay == null: (mi as MeshInstance3D).material_overlay = m   # an opaque overlay covers the classic surface; the model keeps its own materials (it writes them for its live state), and a hover highlight overlay is left alone
			for gp in (u as Node).find_children("*", "GPUParticles3D", true, false): (gp as Node3D).visible = false
			for lt in (u as Node).find_children("*", "Light3D", true, false): (lt as Light3D).visible = false

## The pendant hangs over the plant (the parts still to draw and the placed ones), a little to the lens's front left, so the models are lit on the faces the
## player sees. Attempt 5 (art director: "even flat light"): one warm pool, as wide as the plant and drawn a little toward the next part's slot, that
## fades to dark toward the table's edges; no ceiling fill. Called twice a second while the table shows; it eases, so a pan does not jerk the light.
static func aim_lamp(pw: Node3D) -> void:
	var lamp := pw.get_node_or_null("HoloLamp") as SpotLight3D
	var rig = pw.get("cam_rig")
	if lamp == null or rig == null: return
	var tgt: Vector3 = rig.pan_target()
	var span := pool_focus(pw)
	if span.is_empty(): span = plant_span(pw)
	var rad := 18.0
	if span.size() == 2: tgt = span[0]; rad = float(span[1])
	tgt.y = 0.0
	var sheet := pw.get_node_or_null("HoloSheet") as MeshInstance3D
	if sheet != null:
		var pc := Vector2(tgt.x, tgt.z); var pr := rad
		if pw.has_meta("pool_c"): pc = (pw.get_meta("pool_c") as Vector2).lerp(pc, 0.5); pr = lerpf(float(pw.get_meta("pool_r")), rad, 0.5)
		pw.set_meta("pool_c", pc); pw.set_meta("pool_r", pr)
		(sheet.material_override as ShaderMaterial).set_shader_parameter("pool_c", pc); (sheet.material_override as ShaderMaterial).set_shader_parameter("pool_r", pr)
	lamp.spot_angle = clampf(rad_to_deg(atan(rad * 1.05 / 52.0)), 14.0, 34.0)
	var yw := deg_to_rad(float(rig._yaw_to))
	var fwd := Vector3(-sin(yw), 0.0, -cos(yw)); var left := Vector3(-cos(yw), 0.0, sin(yw))
	var want := tgt + fwd * 1.0 + left * 3.0 + Vector3(0, 52.0, 0)   # 12-06 (table 6.9): nearly overhead, so the pool sits on the focus (the old aim past it, from the lens's side, slid the pool toward the lens)
	lamp.position = want if lamp.position.distance_to(want) > 30.0 else lamp.position.lerp(want, 0.5)
	lamp.look_at(tgt, Vector3.UP)
	var pend := pw.get_node_or_null("HoloPendant") as Node3D
	if pend != null: pend.position = lamp.position   # the shade hangs where its light comes from
	var az_c := deg_to_rad(PlantCamera.YAW0 + float(rig.yaw_off))   # the hall beyond the glass, centred on the job's opening view (quarter turns show its mirrored copies)
	var room := pw.get_node_or_null("HoloRoom")
	if room != null and not is_equal_approx(float(pw.get_meta("hall_az", 1e9)), az_c):
		pw.set_meta("hall_az", az_c)
		for wl in room.get_children(): if wl.name.begins_with("WallGlass"): ((wl as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("az_c", az_c)
	if pw.has_meta("notes_due") and (rig._pan as Vector3).distance_to(rig._pan_to) < 0.3 and absf(float(rig._size) - float(rig._size_to)) < 0.3:
		pw.remove_meta("notes_due"); _notes(pw)

## 12-06 (art director, table 6.9: "the pool lands on blank paper while the first job sits dim in a corner"): [centre, radius] of what the lamp holds: the
## next part's slot, the pencilled run to its neighbour, and the plant's hero (its biggest part), or [] when no part is next.
static func pool_focus(pw: Node3D) -> Array:
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host == null or not pw.has_meta("ink_next_at"): return []
	var nxt := ""
	for g in host.get_children(): if bool(g.get_meta("ink_next", false)) and not g.is_queued_for_deletion(): nxt = str(g.name); break
	if nxt == "": return []
	var pts: Array = []   # [xz, half extent]
	var hero: Array = []; var big := -1.0
	for nd in _plant_nodes(pw):
		var c: Vector3 = nd[1]; var fp: Vector2i = nd[2]; var h := Vector2(fp.x, fp.y) * PlantWorld.GRID * 0.5
		if float(fp.x * fp.y) > big: big = float(fp.x * fp.y); hero = [Vector2(c.x, c.z), h]
		if str(nd[0]) == nxt.get_slice("_", 0) and Vector2(c.x, c.z).is_equal_approx(Vector2((pw.get_meta("ink_next_at") as Vector3).x, (pw.get_meta("ink_next_at") as Vector3).z)): pts.append([Vector2(c.x, c.z), h])
	if not hero.is_empty(): pts.append(hero)
	for rt in pw.get_meta("pencil_routes", []):
		if str(rt.a) != nxt and str(rt.b) != nxt: continue
		for p in rt.pts: pts.append([p as Vector2, Vector2(1.5, 1.5)])
		break   # one neighbour: the first stream the solver draws from or to it
	if pts.is_empty(): return []
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	for p in pts: lo = lo.min((p[0] as Vector2) - (p[1] as Vector2)); hi = hi.max((p[0] as Vector2) + (p[1] as Vector2))
	var m := (lo + hi) * 0.5
	return [Vector3(m.x, 0.0, m.y), maxf((hi - lo).length() * 0.5, 8.0)]

## [centre on the sheet, radius] of the plant on the table (blueprint ghosts and placed units, their footprints), or [] when there is none.
static func plant_span(pw: Node3D) -> Array:
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9); var n := 0
	for nd in _plant_nodes(pw):
		var c: Vector3 = nd[1]; var fp: Vector2i = nd[2]
		var h := Vector2(fp.x, fp.y) * PlantWorld.GRID * 0.5
		lo = Vector2(minf(lo.x, c.x - h.x), minf(lo.y, c.z - h.y)); hi = Vector2(maxf(hi.x, c.x + h.x), maxf(hi.y, c.z + h.y)); n += 1
	if n == 0: return []
	var m := (lo + hi) * 0.5
	return [Vector3(m.x, 0.0, m.y), maxf((hi - lo).length() * 0.5, 8.0)]

## Every part on the table: [type, centre, footprint, placed] for the blueprint ghosts still to place and the placed units.
static func _plant_nodes(pw: Node3D) -> Array:
	var out: Array = []
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host != null:
		for g in host.get_children():
			if not (g is UnitModel) or g.is_queued_for_deletion(): continue
			var parts := str(g.name).rsplit("_", true, 3)
			if parts.size() < 4: continue
			out.append([parts[0], (g as Node3D).position, pw.footprint_of(parts[0], int(parts[3])), false])
	var st = pw.get("_unit_state")
	if st is Dictionary and pw.has_method("unit_ids"):
		for id in pw.unit_ids():
			var m: UnitModel = pw.unit_node(str(id))
			if m == null or not (st as Dictionary).has(id): continue
			out.append([str(st[id][0]), m.position, pw.unit_footprint(str(id)), true])
	return out

static func _env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.012, 0.011, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.55, 0.5, 0.46); env.ambient_light_energy = 0.13   # the hall after hours: the lamp leads (attempt 5: the table's edges go dark)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true; env.fog_light_color = Color(0.27, 0.19, 0.13); env.fog_density = 0.0022; env.fog_sky_affect = 0.0   # a faint warm haze, as in the hall
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05
	env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_bloom = 0.02; env.glow_hdr_threshold = 0.95
	return env

## The table at the plot's scale (the 54 m plot is a 2 m table top, about 27 times life): a wooden top with a brass edge, a blueprint sheet taped on it,
## a dark steel apron and four legs down to the office floor.
const FLOOR_Y := -24.0     ## the office floor under the table top (about 0.9 m at the table's scale)
const ROOM := Vector3(75.0, 45.0, 58.0)   ## half width (x), glass head above the table top (y; 12-06: 45, was 90, so the glass reads at yaw -10, about 2.6 m off the floor), half depth (z) of the drafting office (about 5.5 x 4.3 m). The long lens stands
                                          ## outside it (the near walls cull from behind); the far glass fills the top quarter of the frame
const SHEET := """
shader_type spatial;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 half_size = vec2(25.0, 17.0);
uniform vec2 pool_c = vec2(0.0, 0.0);
uniform float pool_r = 1000.0;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = wp.xz;
	float g = texture(grain, q / 9.0).r;
	vec3 paper = vec3(0.68, 0.64, 0.55) * (0.93 + 0.12 * g);              // cartridge paper, a little warm
	paper *= mix(1.0, 0.7, smoothstep(pool_r * 0.95, pool_r * 1.45, length(q - pool_c)));   // 12-06: the paper outside the lamp's pool is darker (art director, table 6.9)
	vec2 e = half_size - abs(q);
	float border = step(min(e.x, e.y), 1.1) * step(0.75, min(e.x, e.y));   // the drawing's border rule
	paper = mix(paper, vec3(0.08, 0.13, 0.25), border * 0.8);
	vec2 tb = vec2(q.x - (half_size.x - 9.5), q.y - (half_size.y - 3.5));     // the title block, bottom right
	float blk = step(abs(tb.x), 8.0) * step(abs(tb.y), 2.6);
	float blk_l = blk * (1.0 - step(abs(tb.x), 7.75) * step(abs(tb.y), 2.35) * (1.0 - step(abs(tb.y), 0.12)));
	paper = mix(paper, vec3(0.08, 0.13, 0.25), blk_l * 0.75);
	vec2 gq = abs(fract(q + 0.5) - 0.5) / max(fwidth(q), vec2(0.0001));   // attempt 5: the sheet's fine rule, a metre apart (the plot's grid inks every second line)
	float fine = (1.0 - smoothstep(0.0, 1.2, min(gq.x, gq.y))) * step(0.75, min(e.x, e.y));
	paper = mix(paper, vec3(0.16, 0.24, 0.38), fine * 0.16);
	ALBEDO = paper;
	ROUGHNESS = 0.92; SPECULAR = 0.25;
}
"""
static func _table(pw: Node3D, rich: bool) -> void:
	var plot: Vector2 = PlantWorld.PLOT
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.2, 0.12, 0.07); wood.roughness = 0.55; wood.metallic = 0.0
	wood.albedo_texture = load("res://look2/assets/tex/concrete_floor_02_rough.jpg"); wood.uv1_triplanar = true; wood.uv1_world_triplanar = true; wood.uv1_scale = Vector3(0.012, 0.012, 0.09)   # a dark oiled top, the grain stretched along x
	var top := MeshInstance3D.new(); top.name = "HoloTableTop"; var bm := BoxMesh.new(); bm.size = Vector3(plot.x + 8.0, 1.0, plot.y + 8.0); top.mesh = bm
	top.material_override = wood; top.position = Vector3(0, -0.5, 0); top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(top)
	var sheet := MeshInstance3D.new(); sheet.name = "HoloSheet"; var pm := PlaneMesh.new(); pm.size = Vector2(plot.x + 2.0, plot.y + 2.0); sheet.mesh = pm; sheet.position = Vector3(0, 0.03, 0)
	var sm := ShaderMaterial.new(); var ssh := Shader.new(); ssh.code = SHEET; sm.shader = ssh
	sm.set_shader_parameter("grain", load("res://look2/assets/tex/concrete_floor_02_diff.jpg")); sm.set_shader_parameter("half_size", Vector2(plot.x * 0.5 + 1.0, plot.y * 0.5 + 1.0))
	sheet.material_override = sm; sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(sheet)
	var brass := StandardMaterial3D.new(); brass.albedo_color = Color(0.62, 0.45, 0.22); brass.metallic = 0.85; brass.roughness = 0.38
	var hx := plot.x * 0.5 + 4.0; var hz := plot.y * 0.5 + 4.0
	for e in [[Vector3(plot.x + 8.4, 1.1, 0.4), Vector3(0, -0.45, -hz)], [Vector3(plot.x + 8.4, 1.1, 0.4), Vector3(0, -0.45, hz)], [Vector3(0.4, 1.1, plot.y + 8.4), Vector3(-hx, -0.45, 0)], [Vector3(0.4, 1.1, plot.y + 8.4), Vector3(hx, -0.45, 0)]]:
		var r := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = e[0]; r.mesh = rb; r.position = e[1]; r.material_override = brass; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(r)
	var tape := StandardMaterial3D.new(); tape.albedo_color = Color(0.78, 0.7, 0.48); tape.roughness = 0.8
	for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]:   # the sheet's corners taped down
		var tp := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(2.6, 0.05, 1.1); tp.mesh = tm; tp.material_override = tape
		tp.position = Vector3(sx * (plot.x * 0.5 + 0.6), 0.06, sz * (plot.y * 0.5 + 0.6)); tp.rotation_degrees.y = 45.0 * sx * sz; tp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(tp)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.1, 0.1, 0.1); steel.metallic = 0.6; steel.roughness = 0.5
	var ap := MeshInstance3D.new(); ap.name = "HoloTableApron"; var apm := BoxMesh.new(); apm.size = Vector3(plot.x + 6.0, 2.4, plot.y + 6.0); ap.mesh = apm; ap.position = Vector3(0, -2.2, 0); ap.material_override = steel; pw.add_child(ap)
	for i in 4:   # four legs and a foot rail, down to the office floor
		var lx := (-1.0 if i % 2 == 0 else 1.0) * (hx - 3.0); var lz := (-1.0 if i < 2 else 1.0) * (hz - 3.0)
		var leg := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(1.6, -FLOOR_Y - 3.4, 1.6); leg.mesh = lm; leg.position = Vector3(lx, (FLOOR_Y - 3.4) * 0.5, lz); leg.material_override = steel; pw.add_child(leg)
	for zr in [-(hz - 3.0), hz - 3.0]:
		var rail := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(2.0 * (hx - 3.0), 0.9, 0.9); rail.mesh = rm; rail.position = Vector3(0, FLOOR_Y + 4.0, zr); rail.material_override = steel; pw.add_child(rail)
	_room(pw)
	_lamp(pw, rich)

## The pendant: a shade on a rod above the plant still to build, its warm pool across the sheet (it follows the blueprint, see blueprint()). It casts
## the models' shadows on the sheet on the GPU tiers.
static func _lamp(pw: Node3D, rich: bool) -> void:
	var lp := Vector3(-8.0, 52.0, -8.0)
	var shade := StandardMaterial3D.new(); shade.albedo_color = Color(0.16, 0.2, 0.17); shade.roughness = 0.45; shade.metallic = 0.4
	var lens := StandardMaterial3D.new(); lens.albedo_color = Color(1, 0.9, 0.7); lens.emission_enabled = true; lens.emission = Color(1.0, 0.75, 0.45); lens.emission_energy_multiplier = 5.0
	var root := Node3D.new(); root.name = "HoloPendant"; root.position = lp; pw.add_child(root)
	var sh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.bottom_radius = 7.0; cm.top_radius = 1.6; cm.height = 5.0; sh.mesh = cm; sh.material_override = shade; sh.position = Vector3(0, 2.5, 0); root.add_child(sh)
	var ln := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.bottom_radius = 6.4; lm.top_radius = 6.4; lm.height = 0.2; ln.mesh = lm; ln.material_override = lens; ln.position = Vector3(0, 0.4, 0); root.add_child(ln)
	var rod := MeshInstance3D.new(); var rm := CylinderMesh.new(); rm.top_radius = 0.22; rm.bottom_radius = 0.22; rm.height = 120.0; rod.mesh = rm; rod.material_override = shade; rod.position = Vector3(0, 5.0 + 60.0, 0); root.add_child(rod)
	for n in [sh, ln, rod]: (n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SpotLight3D.new(); sp.name = "HoloLamp"; sp.light_color = Color(1.0, 0.78, 0.52); sp.light_energy = 2.8; sp.spot_range = 160.0; sp.spot_angle = 36.0; sp.spot_attenuation = 0.35
	sp.spot_angle_attenuation = 0.7   # attempt 5: a soft falloff from the middle of the pool to dark at its rim (was 2.6, a hard-edged disc)
	sp.shadow_enabled = rich; sp.shadow_blur = 1.5; sp.light_specular = 0.35
	sp.position = lp; pw.add_child(sp); sp.look_at(Vector3(4.0, 0.0, 4.0), Vector3.UP)

## The drafting office on the hall floor round the table: a concrete floor and four glass walls (mullions, a transom, a steel dado) onto the hall, which is
## beyond the glass: a render of the build hall from above (look2/assets/hall_glass.jpg, our own frame of the L28 hall) looked up by view direction and
## centred on the job's opening yaw (aim_lamp), so the first frame has no seam; it has no parallax. Every wall faces inward and culls its back.
const ROOM_FLOOR := """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 pool_c = vec2(0.0, 0.0);
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = texture(tex, wp.xz / 40.0).rgb;
	float dt = length(max(abs(wp.xz) - vec2(28.0, 20.0), 0.0));            // distance from under the table
	vec3 c = t * vec3(0.07, 0.064, 0.058);
	c *= 0.35 + 0.65 * smoothstep(0.0, 10.0, dt);                           // the table's shadow
	c += vec3(0.11, 0.07, 0.035) * exp(-dt / 18.0) * smoothstep(0.0, 6.0, dt);   // the lamp's spill past the table's edge
	c *= 0.5 + 0.5 * exp(-dt / 60.0);                                       // darker toward the glass
	ALBEDO = c;
}
"""
const ROOM_GLASS := """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(300.0, 104.0);  // the wall's width and height
uniform float dado = 3.0;                // the steel kick plate under the glass
uniform float bay = 50.0;                // mullion spacing
uniform float el0 = -0.40;               // the elevation (rad) at the top of the frame: the long lens sees the far glass 23-31 degrees down
uniform float v0 = 0.15;                 // the backdrop row there (the tops of the columns and the control room's glass)
uniform float vk = 3.0;                  // backdrop rows per radian (with span, about square pixels)
uniform float az_c = -0.1745;            // the azimuth (rad) the backdrop is centred on: the job's opening yaw (aim_lamp), so no mirror seam is in its first frame
uniform float span = 0.70;               // the azimuth one copy of the backdrop covers (40 degrees; the lens sees 37)
uniform float gain = 0.28;                // 12-06 (art director, table 6.9: "the hall is as busy and bright as the table"): 0.46 before, about 40 % darker
vec3 hall_at(vec3 d) {
	float az = atan(-d.x, -d.z);                                          // the yaw a camera looking this way has
	float q = (az - az_c) / span + 0.5;
	float f = fract(q); f = mod(floor(q), 2.0) > 0.5 ? 1.0 - f : f;       // mirrored copies either side of the opening view
	float el = asin(clamp(d.y, -1.0, 1.0));
	float v = clamp(v0 - (el - el0) * vk, 0.0, 1.0);
	return texture(hall, vec2(f, v), 2.4).rgb;                            // softer (12-06: 1.3 before): the hall is beyond the glass, the table is in focus
}
// 12-06 (art director, table 6.4: "blurred blobs and dark pillars, no sense of place"): the hall beyond the glass is our own render of the build hall from
// above (hall_glass.jpg: the columns, the tanks, the robot arm, the lit control room), as the table looks over the plant it will become. The bokeh discs and
// the dark procedural vessels are gone.
void fragment() {
	vec2 p = UV * size; float yb = size.y - p.y;                          // x along the wall, height above the floor
	vec3 wd = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);      // the view ray in the world
	vec3 h = hall_at(wd) * gain;
	h *= vec3(1.12, 0.95, 0.78);                                         // the hall's sodium-warm light
	h = mix(h, vec3(0.1, 0.07, 0.045), 0.3);                            // the hall's amber air between the glass and the plant
	h += vec3(0.03, 0.02, 0.013) * smoothstep(-0.56, -0.38, asin(clamp(wd.y, -1.0, 1.0)));   // thicker toward the far side
	float sheen = smoothstep(0.95, 1.0, sin((p.x + p.y * 0.7) * 0.035)) * 0.025;
	vec3 c = h + vec3(sheen);
	float mx = mod(p.x, bay);
	float mull = 1.0 - step(0.9, mx) * step(mx, bay - 0.9);
	float tran = step(abs(yb - 62.0), 0.5);
	float head = step(size.y - 2.0, yb);
	c = mix(c, vec3(0.035, 0.035, 0.04), clamp(mull + tran + head, 0.0, 1.0));
	vec3 pan = vec3(0.02, 0.02, 0.022);
	ALBEDO = mix(c, pan, step(yb, dado));
}
"""
static func _room(pw: Node3D) -> void:
	var room := Node3D.new(); room.name = "HoloRoom"; pw.add_child(room)
	var h := ROOM.y - FLOOR_Y
	var fl := MeshInstance3D.new(); fl.name = "HoloLabFloor"; var pm := PlaneMesh.new(); pm.size = Vector2(ROOM.x * 2.0, ROOM.z * 2.0); fl.mesh = pm; fl.position = Vector3(0, FLOOR_Y, 0)
	fl.material_override = _room_mat(ROOM_FLOOR, {"tex": load("res://look2/assets/tex/concrete_floor_02_diff.jpg")}); fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; room.add_child(fl)
	var hall_tex = load("res://look2/assets/hall_glass.jpg")
	for k in 4:   # glass all round: from every quarter view the far two walls look onto the hall; a QuadMesh faces local +z, the wall's inner side
		var w := ROOM.x * 2.0 if k < 2 else ROOM.z * 2.0
		var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(w, h); mi.mesh = qm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = ["WallGlassN", "WallGlassS", "WallGlassW", "WallGlassE"][k]
		mi.position = [Vector3(0, FLOOR_Y + h * 0.5, -ROOM.z), Vector3(0, FLOOR_Y + h * 0.5, ROOM.z), Vector3(-ROOM.x, FLOOR_Y + h * 0.5, 0), Vector3(ROOM.x, FLOOR_Y + h * 0.5, 0)][k]
		mi.rotation_degrees.y = [0.0, 180.0, 90.0, -90.0][k]
		mi.material_override = _room_mat(ROOM_GLASS, {"hall": hall_tex, "size": Vector2(w, h)})
		room.add_child(mi)

static var _room_shaders := {}
static func _room_mat(code: String, params: Dictionary) -> ShaderMaterial:
	if not _room_shaders.has(code): var sh := Shader.new(); sh.code = code; _room_shaders[code] = sh
	var m := ShaderMaterial.new(); m.shader = _room_shaders[code]
	for k in params: m.set_shader_parameter(k, params[k])
	return m

## The plant still to build, as a faint blueprint on the table: one translucent ghost per part of the level's own solution plant that is not placed yet,
## where the solver puts it (engine query `blueprint`: [{type, x, y, rot}]). Ghosts take no clicks (picking reads the placed units only). Called while the table shows.
static func blueprint(pw: Node3D, parts: Array) -> void:
	if pw == null or not pw.has_meta("holo_table"): return
	var want := {}
	for p in parts:
		if not (p is Dictionary) or str(p.get("type", "")) == "": continue
		var ty := str(p.type); var at := Vector2i(int(p.get("x", 0)), int(p.get("y", 0))); var rot := int(p.get("rot", 0))
		want["%s_%d_%d_%d" % [ty, at.x, at.y, rot]] = [ty, at, rot]
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host == null: host = Node3D.new(); host.name = "HoloBlueprint"; pw.add_child(host)
	for c in host.get_children():
		if not want.has(str(c.name)): c.queue_free()
	var made := 0
	for k in want:
		if host.has_node(NodePath(str(k))): continue
		made += 1
		var ty: String = want[k][0]; var at: Vector2i = want[k][1]; var rot: int = want[k][2]
		var m: UnitModel = UnitModels.create(ty, "blueprint")
		if m == null: continue
		m.name = str(k); m.make_ghost(GHOST_INK); host.add_child(m)
		m.set_process(false); m.set_physics_process(false)   # a ghost has no lights or jets to tick (make_ghost freed them; entering the tree turned processing back on)
		pw._fit(m, ty)
		m.position = pw.tile_to_world(at, pw.footprint_of(ty, rot)); m.rotation_degrees.y = -90.0 * rot
		_ink(m, ty, pw.footprint_of(ty, 0))
	var next_k := ""   # attempt 4: the part to place next (the solver's first part not placed yet) is drawn in teal, and the lamp's pool lands on its slot
	for k in want: next_k = str(k); break
	for g in host.get_children():
		if g is UnitModel and not g.is_queued_for_deletion(): _ink_next(g as UnitModel, str(g.name) == next_k)
	var ng: Node3D = host.get_node_or_null(NodePath(next_k)) if next_k != "" else null
	if ng != null: pw.set_meta("ink_next_at", ng.position)
	elif pw.has_meta("ink_next_at"): pw.remove_meta("ink_next_at")
	settle_ghosts(pw)
	pencil_runs(pw)
	if made > 0 or pw.get_node_or_null("HoloNotes") == null: pw.set_meta("notes_due", true)   # pinned once the lens has settled on the new plant (aim_lamp)
	if made > 0 and not pw.has_meta("cam_pinned"): job_side(pw)
	if made > 0 and pw.has_method("fit_view") and not pw.has_meta("cam_pinned"): pw.call_deferred("fit_view")   # a new job's blueprint: frame the plant to build, not the empty table

## Sweep 2 (Sigrid: "Open is the same ghost layout and angle as L02"): each job opens on the table from its own side: one of eight yaws between 20 and 57 degrees
## either side of the front, so the flowsheet still reads left to right. Set once per job (a Retry or an edit keeps the player's view).
## 12-05: off. Every job's own side broke play the flows had checked at 45 degrees: L25's coolers hidden behind its beds (build_guide_flow), the D-pad walk on
## L01 and L10 (pad_build_flow), clicks on L25's bed middles. The table opens at 45 degrees again until picking and pad focus are made angle-proof.
const OWN_SIDES := false
## Attempt 5 (art director: "about half the frame is empty board"): tried and not kept. Opening every job nearly square on (yaw -10, an offset of -55 here) lays
## L01's plant across the frame and fills most of it (no job of L01-L06, L10, L22 or LIB_STYRENE hides a part there; L25 hides the same two as at 45), and L01's
## pad walk passes; but L10's D-pad walk from the compressor plate's P knob ended on the tank's pad target, not the stages knob, at -10, -20 and -25, and on
## the key switch once a plate column was kept free (pad_build_flow). It passes at 45. Until pad focus is angle-proof the table opens at 45 degrees.
## 12-05 (table4): pad focus now stays inside an open plate and a closed keypad hands it back (pad_plot.gd); pad_build_flow builds L10 by pad at -10 and at 45,
## and build_guide_flow passes at -10 once job_side keeps a job at 45 when the turn would misclick more parts (L25: 4 against 2). Still not kept: at -10 and at -20
## the lens faces the glass so closely that only its lowest fifth (floor to table top) is in the frame, and look_place_flow's "a wall of the room is in the frame"
## samples a fifth to four fifths of its height (L01-L06, L22: 0 walls; at -10 the north wall's point at table-top height sits 75 px above the frame). LIB_PROPYLENE
## also hides more ports there (lib_ports_flow: 3 at -10, 2 at -20, 1 at 45). Needs a decision on the room (a lower glass head) or on that check, not a quiet edit.
## 12-06 (table5, decision "Drafting table closer view"): kept. The room's glass head comes down from 90 to 45 above the table top (ROOM.y), so a fifth of a wall
## stands in the frame at yaw -10 (look_place_flow passes up to about 55; 45 keeps a margin). A job where the turn hides or misclicks more parts stays at 45 (job_side).
const TABLE_YAW_OFF := -55.0   ## the rig's 45 degrees plus this: yaw -10, nearly square on
## 12-06 (lib_ports_flow, pipe_lib_flow): a stage whose own layout needs its own side. LIB_PROPYLENE's heaters stand between its beds in a zigzag: square on (-10)
## three pips go behind a bed or a heater (F-101.out, H-102.in and .out) and pipe clicks at 1280x800 open the unit under the pipe; at 45 H-102's outlet still
## sits half a metre under bed R-105's top at 1920x1080. At 33 degrees (-12) every pip shows at both sizes and the pipes take their clicks.
## Tried and not kept: a measured rule (pips hidden from the framed lens) at blueprint time; the lens's distance there differs from the final frame by about
## a tenth, enough to flip the count either way on this layout.
const STAGE_YAW_OFF := {"LIB_PROPYLENE": -12.0}
const JOB_YAW_OFF := [-25.0, -12.0, 0.0, 12.0, -78.0, -90.0, -102.0, -65.0]   ## added to the rig's 45 degrees: 20, 33, 45, 57, -33, -45, -57, -20
static func job_side(pw: Node3D) -> void:
	var app = pw.get("app")
	if app == null or app.get("b") == null or not (app.b.g is Dictionary): return
	var lid := str(app.b.g.get("level", ""))
	if lid == "" or str(pw.get_meta("job_side", "")) == lid: return
	var held = pw.get("_held")
	if held is Array and not (held as Array).is_empty(): return
	pw.set_meta("job_side", lid)
	var i0 := (int(lid.substr(1)) * 3 + 7) % JOB_YAW_OFF.size() if lid.length() == 3 and lid.substr(1).is_valid_int() else posmod(lid.hash(), JOB_YAW_OFF.size())   # L01 and L25 keep the 45-degree view their pad and checklist play was tuned on
	var rig = pw.get("cam_rig")
	if rig == null or not rig.has_method("set_job_yaw"): return
	var off := float(JOB_YAW_OFF[i0]) if OWN_SIDES else TABLE_YAW_OFF   # 12-05: own sides off (see OWN_SIDES); attempt 5: see TABLE_YAW_OFF
	if STAGE_YAW_OFF.has(lid) and not OWN_SIDES: rig.set_job_yaw(float(STAGE_YAW_OFF[lid]), 0); return
	if hidden_parts(pw, PlantCamera.YAW0 + off) > hidden_parts(pw, PlantCamera.YAW0): off = 0.0
	if OS.get_environment("CB_CAMDBG") == "4": print("JOBSIDE %s off %.0f hidden %d/%d misclicked %d/%d" % [lid, off, hidden_parts(pw, PlantCamera.YAW0 + off), hidden_parts(pw, PlantCamera.YAW0), misclicked_parts(pw, PlantCamera.YAW0 + off), misclicked_parts(pw, PlantCamera.YAW0)])
	if off != 0.0 and misclicked_parts(pw, PlantCamera.YAW0 + off) > misclicked_parts(pw, PlantCamera.YAW0): off = 0.0   # table4: L25's beds stand in rows; square on, a click on one bed's middle opened the bed beside it (build_guide_flow)
	rig.set_job_yaw(off, 0)

## How many blueprint parts a click on their own middle (the name tag's anchor, where the pad target and a player's click go) would not open from this yaw:
## PlantWorld._pick_unit's rule on the ghosts' boxes, through the table's near-parallel lens: every part whose low body (PICK_LOW) the ray crosses is a candidate,
## the one the point is most central in wins.
static func misclicked_parts(pw: Node3D, yaw_deg: float) -> int:
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host == null: return 0
	var rig = pw.get("cam_rig")
	var pitch_deg: float = float(rig.pitch) if rig != null else PlantCamera.PITCH
	var bs := Basis.from_euler(Vector3(-deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0))
	var n := -bs.z; var rt := bs.x; var up := bs.y
	var parts: Array = []   # [lo, hi (low body), anchor]
	for g in host.get_children():
		if not (g is UnitModel) or g.is_queued_for_deletion(): continue
		var nm := str(g.name).rsplit("_", true, 3)
		if nm.size() < 4: continue
		var um := g as UnitModel
		var fp: Vector2i = pw.footprint_of(nm[0], int(nm[3])); var c := um.position; var top := um.height * um.scale.y
		var lo := Vector3(c.x - fp.x * PlantWorld.GRID * 0.5, 0.0, c.z - fp.y * PlantWorld.GRID * 0.5); var hi := Vector3(c.x + fp.x * PlantWorld.GRID * 0.5, minf(top, PlantWorld.PICK_LOW), c.z + fp.y * PlantWorld.GRID * 0.5)
		parts.append([lo, hi, c + Vector3(0.0, (um.height + 1.2) * um.scale.y, 0.0)])
	var missed := 0
	for a in parts.size():
		var p: Vector3 = parts[a][2]; var o := p - n * 300.0
		var best := -1; var bsc := INF
		for b in parts.size():
			var t := _ray_box(o, n, parts[b][0], parts[b][1])
			if t == INF: continue
			var lo: Vector3 = parts[b][0]; var hi: Vector3 = parts[b][1]; var mid := (lo + hi) * 0.5
			var q := Vector2((p - mid).dot(rt), (p - mid).dot(up)); var r := 0.3
			for k in 8:
				var cq := Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z) - mid
				r = maxf(r, Vector2(cq.dot(rt), cq.dot(up)).length())
			var sc := q.length() / r + t * 1e-6
			if sc < bsc: bsc = sc; best = b
		if best >= 0 and best != a: missed += 1
	return missed

## How many blueprint parts no click could reach from this yaw: every sample point up its axis (a fifth to four fifths of its height) meets another part's box first.
static func hidden_parts(pw: Node3D, yaw_deg: float) -> int:
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host == null: return 0
	var boxes: Array = []   # [lo, hi]
	for g in host.get_children():
		if not (g is UnitModel) or g.is_queued_for_deletion(): continue
		var parts := str(g.name).rsplit("_", true, 3)
		if parts.size() < 4: continue
		var fp: Vector2i = pw.footprint_of(parts[0], int(parts[3])); var c := (g as UnitModel).position; var h := (g as UnitModel).height * (g as UnitModel).scale.y
		boxes.append([Vector3(c.x - fp.x * PlantWorld.GRID * 0.5, 0.0, c.z - fp.y * PlantWorld.GRID * 0.5), Vector3(c.x + fp.x * PlantWorld.GRID * 0.5, h, c.z + fp.y * PlantWorld.GRID * 0.5)])
	var rig = pw.get("cam_rig")
	var pitch_deg: float = float(rig.pitch) if rig != null else PlantCamera.PITCH
	var n := -(Basis.from_euler(Vector3(-deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)) * Vector3(0, 0, 1))
	var hidden := 0
	for a in boxes.size():
		var lo: Vector3 = boxes[a][0]; var hi: Vector3 = boxes[a][1]
		var seen := false
		for f in [0.2, 0.5, 0.8]:
			for q in [Vector2(0.5, 0.5), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:   # across the footprint too: a part half behind another can still be clicked
				var p := Vector3(lerpf(lo.x, hi.x, q.x), hi.y * f, lerpf(lo.z, hi.z, q.y)); var o := p - n * 300.0
				var own := _ray_box(o, n, lo, hi); var blocked := false
				for b in boxes.size():
					if b != a and _ray_box(o, n, boxes[b][0], boxes[b][1]) + 0.5 < own: blocked = true; break
				if not blocked: seen = true; break
			if seen: break
		if not seen: hidden += 1
	return hidden

static func _ray_box(o: Vector3, n: Vector3, lo: Vector3, hi: Vector3) -> float:
	var t0 := -INF; var t1 := INF
	for a in 3:
		if absf(n[a]) < 0.00001:
			if o[a] < lo[a] or o[a] > hi[a]: return INF
		else:
			var ta := (lo[a] - o[a]) / n[a]; var tb := (hi[a] - o[a]) / n[a]
			t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
	return t0 if t0 <= t1 and t1 > 0.0 else INF

const GHOST_A := 0.5     ## the next part's fill weight: the one part drawn as a see-through teal guide. Bug 180 (propylene: "the guide holograms look like unlabelled real
                         ## parts"); the fill still writes depth and draws before its ink outline (render_priority), so the outline stays an edge
const MODEL_A := 0.72    ## 12-06 (art director, table 6.4: "see-through grey-blue on a warm table"): every other part still to build is a painted scale model, enamel
                         ## and brass under the lamp, nearly opaque; bug180_flow still holds it see-through (at most 0.75), and its name tag is what tells it from a placed unit
const ENAMEL := {"feed": Color(0.26, 0.44, 0.32), "compressor": Color(0.22, 0.32, 0.48), "valve": Color(0.22, 0.32, 0.48), "heater": Color(0.6, 0.22, 0.14),
	"burner": Color(0.6, 0.22, 0.14), "boiler": Color(0.6, 0.22, 0.14), "gasifier": Color(0.5, 0.24, 0.16), "reformer": Color(0.6, 0.22, 0.14),
	"cooler": Color(0.5, 0.6, 0.66), "chiller": Color(0.5, 0.6, 0.66), "hx": Color(0.5, 0.6, 0.66), "converter": Color(0.86, 0.82, 0.72),
	"multibed": Color(0.86, 0.82, 0.72), "cstr": Color(0.86, 0.82, 0.72), "fermenter": Color(0.86, 0.82, 0.72), "column": Color(0.4, 0.43, 0.26),
	"absorber": Color(0.4, 0.43, 0.26), "flash": Color(0.9, 0.88, 0.82), "splitter": Color(0.9, 0.88, 0.82), "mixer": Color(0.76, 0.56, 0.2),
	"product": Color(0.66, 0.66, 0.63), "stack": Color(0.52, 0.5, 0.47), "flare": Color(0.52, 0.5, 0.47), "relief": Color(0.72, 0.16, 0.1)}   ## a part's enamel by its kind
const MODEL_GLOW := 0.05   ## a little of its own colour, so a part outside the lamp's pool keeps its enamel
const BRASS := Color(0.74, 0.55, 0.28)        ## the trim: ladders, rails, nozzles, flanges
const GHOST_INK := Color(0.34, 0.28, 0.21)   ## make_ghost's colour, replaced by _ink
const FILL_NEXT := Color(0.3, 0.78, 0.74)     ## the part to place next, in teal
const INK_LINE := Color(0.05, 0.06, 0.09)     ## the outline
const INK_NEXT := Color(0.02, 0.24, 0.24)

## The outline of a ghost: its back faces grown by a fixed share of the screen height (an inverted hull) and drawn in solid ink behind the opaque fill.
## A ghost that fades (settle_ghosts) drops it and shows its see-through fill alone.
const OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 ink : source_color = vec4(0.05, 0.06, 0.09, 1.0);
uniform float width = 0.0026;   // of the screen height
uniform float push = 0.05;     // metres back along the view: where the fill is double-sided it covers the ink, so the inside of an open part stays light
void vertex() {   // in model space only (VERTEX), so every pass the renderer makes of it agrees on the grown shape
	float k = length(MODEL_MATRIX[0].xyz);                                     // the part's scale (the fit scales models evenly)
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 dm = normalize(normalize(VERTEX + vec3(0.00001)) + NORMAL);          // out from the part's middle and along the normal: a box's split normals alone open gaps at its edges
	VERTEX -= dm * (width * 2.0 * dist / PROJECTION_MATRIX[1][1]) / max(k, 0.001);   // a fixed share of the view's height at its distance (the sign found by test on the unit models: + drew the hull inside the fill)
	vec3 cm = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX -= normalize(cm - VERTEX) * push / max(k, 0.001);
}
void fragment() { ALBEDO = ink.rgb; ALPHA = 1.0; }   // bug 180: drawn in the transparent pass after the see-through fill, whose depth hides the hull inside the part
"""
## The slot a ghost stands on, ruled on the sheet: an ink border with corner ticks and a light hatch; the next slot washed in teal.
const SLOT := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec2 half_size = vec2(3.0, 3.0);
uniform vec4 ink : source_color = vec4(0.05, 0.06, 0.09, 1.0);
uniform vec4 wash : source_color = vec4(0.3, 0.78, 0.74, 0.0);
uniform float fade = 1.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0 * half_size;
	vec2 e = half_size - abs(q);
	float m = min(e.x, e.y);
	float rule = step(m, 0.22);
	float tick = step(m, 0.5) * step(max(e.x, e.y), 1.2);
	float hatch = step(0.82, fract((q.x + q.y) * 0.9)) * 0.22;
	float a = max(max(rule, tick), hatch);
	vec3 c = mix(wash.rgb, ink.rgb, a);
	ALBEDO = c;
	ALPHA = max(a * ink.a, wash.a) * fade;
}
"""
static var _ol_shader: Shader
static var _slot_shader: Shader
## Turn a fresh ghost into a scale model: an enamel body and brass trim (a mesh thin against the part's width is trim), lit by the lamp, with the ink outline
## as their next pass, and its slot on the sheet. _ink_next turns the next part into the teal guide.
static func _ink(m: UnitModel, ty: String, fp0: Vector2i) -> void:
	if _ol_shader == null: _ol_shader = Shader.new(); _ol_shader.code = OUTLINE; _slot_shader = Shader.new(); _slot_shader.code = SLOT
	var ol := ShaderMaterial.new(); ol.shader = _ol_shader; ol.render_priority = 1
	var body := _model_mat(ENAMEL.get(UnitModels.kind(ty), Color(0.72, 0.68, 0.6)), 0.1, 0.42, ol)
	var trim := _model_mat(BRASS, 0.75, 0.36, ol)
	m.set_meta("ink_line", ol)
	var wid := maxf(fp0.x, fp0.y) * PlantWorld.GRID
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		var d := [wb.size.x, wb.size.y, wb.size.z]; d.sort()
		(mi as MeshInstance3D).material_override = trim if float(d[0]) < 0.06 * wid or float(d[1]) < 0.16 * wid else body
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pad := MeshInstance3D.new(); pad.name = "InkSlot"; var pm := PlaneMesh.new(); pm.size = Vector2(fp0.x * PlantWorld.GRID - 0.3, fp0.y * PlantWorld.GRID - 0.3); pad.mesh = pm
	var sm := ShaderMaterial.new(); sm.shader = _slot_shader; sm.set_shader_parameter("half_size", pm.size * 0.5); pad.material_override = sm
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := m.scale; pad.scale = Vector3(1.0 / maxf(s.x, 0.01), 1.0, 1.0 / maxf(s.z, 0.01)); pad.position = Vector3(0, 0.08 / maxf(s.y, 0.01), 0)
	m.add_child(pad)
	m.set_meta("ink_fill", body); m.set_meta("ink_mats", [[body, body.albedo_color, 0.1, 0.42], [trim, BRASS, 0.75, 0.36]])
	var lb := Label3D.new(); lb.name = "InkName"; lb.text = PaperStrings.short(ty, ty.replace("_", " ")); lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lb.fixed_size = true
	lb.pixel_size = TAG_PS; lb.font_size = 26; lb.outline_size = 8; lb.modulate = Color(0.86, 0.92, 1.0); lb.font = EqTheme.font("semi"); lb.no_depth_test = true; lb.render_priority = 4; lb.outline_render_priority = 3
	var ms := m.scale; lb.scale = Vector3(1.0 / maxf(ms.x, 0.01), 1.0 / maxf(ms.y, 0.01), 1.0 / maxf(ms.z, 0.01))   # the same size on every part (the fit scales models)
	lb.position = Vector3(0, m.height + 0.6 / maxf(ms.y, 0.01), 0); Tag3D.setup(lb); m.add_child(lb)   # bug 180: a small name on each part still to build
	lb.add_child(_tag_plate(lb))

## 12-06 (art director, table 6.9: "labels at the 16 px floor"): a name tag on the table is 20.8 px at 800 px tall (26 x 0.002 x 400), on a dark plate.
const TAG_PS := 0.002
## The plate: a rounded dark card the size of the text (font pixels), a Sprite3D drawn just under the tag's outline. Holo keeps its pixel size, offset and
## fade in step with the tag (Tag3D.refit and declutter move the tag, not the plate).
static func _tag_plate(lb: Label3D) -> Sprite3D:
	var f: Font = lb.font if lb.font != null else ThemeDB.fallback_font
	var sz := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.font_size) + Vector2(30.0, 12.0)
	var w := int(ceil(sz.x)); var h := int(ceil(sz.y)); var r := 9.0
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var q := Vector2(maxf(absf(x + 0.5 - w * 0.5) - (w * 0.5 - r), 0.0), maxf(absf(y + 0.5 - h * 0.5) - (h * 0.5 - r), 0.0))
			img.set_pixel(x, y, Color(0.03, 0.045, 0.06, 0.8 * clampf(r - q.length(), 0.0, 1.0)))
	var sp := Sprite3D.new(); sp.name = "InkPlate"; sp.texture = ImageTexture.create_from_image(img)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.fixed_size = true; sp.no_depth_test = true; sp.shaded = false; sp.double_sided = false
	sp.render_priority = 2; sp.pixel_size = lb.pixel_size; sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp

static func sync_plate(lb: Label3D) -> void:
	var sp := lb.get_node_or_null("InkPlate") as Sprite3D
	if sp == null: return
	sp.pixel_size = lb.pixel_size; sp.offset = lb.offset; sp.modulate.a = lb.modulate.a

static func _model_mat(c: Color, metal: float, rough: float, ol: ShaderMaterial) -> StandardMaterial3D:
	var f := StandardMaterial3D.new(); f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; f.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS; f.render_priority = 0
	f.albedo_color = Color(c.r, c.g, c.b, MODEL_A); f.metallic = metal; f.roughness = rough; f.metallic_specular = 0.5
	f.emission_enabled = true; f.emission = c; f.emission_energy_multiplier = MODEL_GLOW
	f.next_pass = ol
	return f

## Paint a part as the next one (the teal see-through guide) or one of the rest (its enamel and brass), once per change.
static func _ink_next(g: UnitModel, on: bool) -> void:
	if not g.has_meta("ink_fill") or bool(g.get_meta("ink_next", false)) == on and g.has_meta("ink_next"): return
	g.set_meta("ink_next", on)
	for e in g.get_meta("ink_mats", []):
		var f: StandardMaterial3D = e[0]; var c: Color = FILL_NEXT if on else e[1]
		f.albedo_color = Color(c.r, c.g, c.b, f.albedo_color.a); f.emission = c; f.emission_energy_multiplier = 0.3 if on else MODEL_GLOW
		f.metallic = 0.0 if on else float(e[2]); f.roughness = 0.9 if on else float(e[3]); f.cull_mode = BaseMaterial3D.CULL_DISABLED if on else BaseMaterial3D.CULL_BACK
	(g.get_meta("ink_line") as ShaderMaterial).set_shader_parameter("ink", INK_NEXT if on else INK_LINE)
	var pad := g.get_node_or_null("InkSlot") as MeshInstance3D
	if pad != null:
		var sm := pad.material_override as ShaderMaterial
		sm.set_shader_parameter("ink", INK_NEXT if on else Color(INK_LINE.r, INK_LINE.g, INK_LINE.b, 0.75))
		sm.set_shader_parameter("wash", Color(FILL_NEXT.r, FILL_NEXT.g, FILL_NEXT.b, 0.42) if on else Color(0, 0, 0, 0))
## 12-06 (art director, table 6.9: "the first job sits dim in a corner"): the next part breathes, slowly: its teal glow and its slot's wash rise and fall over
## PULSE_S seconds. Its fill's alpha (bug 180's see-through check) is not touched.
const PULSE_S := 2.6
static func pulse(g: UnitModel, clock: float) -> void:
	if g == null or not g.has_meta("ink_fill"): return
	var k := 0.5 + 0.5 * sin(clock * TAU / PULSE_S)
	for e in g.get_meta("ink_mats", []): (e[0] as StandardMaterial3D).emission_energy_multiplier = lerpf(0.22, 0.6, k)
	var pad := g.get_node_or_null("InkSlot") as MeshInstance3D
	if pad != null: (pad.material_override as ShaderMaterial).set_shader_parameter("wash", Color(FILL_NEXT.r, FILL_NEXT.g, FILL_NEXT.b, lerpf(0.34, 0.6, k)))

const GHOST_FADED := 0.04  ## a ghost that shares screen space with a placed unit: the unit is what the player is looking at (bug 65)
## Ghosts take no clicks and a placed unit draws over them: every ghost whose screen box meets a placed unit's box fades, the rest keep their glow.
## Runs when the blueprint is set and a few times a second while the table shows (an orbit changes what overlaps).
static func settle_ghosts(pw: Node3D) -> void:
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	if host == null or host.get_child_count() == 0 or not pw.has_method("unit_footprint") or pw.get("cam") == null: return
	var boxes: Array = []
	for id in pw.unit_ids():
		var m: UnitModel = pw.unit_node(str(id))
		if m != null: boxes.append(_screen_box(pw, m.position, pw.unit_footprint(str(id)), m))
	for g in host.get_children():
		if not (g is UnitModel) or g.is_queued_for_deletion(): continue
		var parts := str(g.name).rsplit("_", true, 3)
		if parts.size() < 4: continue
		var gb := _screen_box(pw, (g as UnitModel).position, pw.footprint_of(parts[0], int(parts[3])), g as UnitModel)
		var hit := false
		for b in boxes: if gb.intersects(b): hit = true; break
		var base := GHOST_A if bool(g.get_meta("ink_next", false)) else MODEL_A
		var a := GHOST_FADED if hit else base
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var gm = (mi as MeshInstance3D).material_override
			if gm is StandardMaterial3D and not is_equal_approx((gm as StandardMaterial3D).albedo_color.a, a):
				(gm as StandardMaterial3D).albedo_color.a = a
				(gm as StandardMaterial3D).next_pass = g.get_meta("ink_line") if a >= base - 0.001 and g.has_meta("ink_line") else null   # the outline goes with a fade (the fill is see-through either way)
		var nm := g.get_node_or_null("InkName") as Label3D
		if nm != null: nm.modulate.a = 0.55 if hit else 1.0   # a faded part keeps its name, quieter, so every part still to build is named
		var pad := g.get_node_or_null("InkSlot") as MeshInstance3D
		if pad != null: (pad.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 if bool(g.get_meta("ink_next", false)) else a / base)   # the next slot stays on the sheet when its model fades

static func _screen_box(pw: Node3D, c: Vector3, fp: Vector2i, m: UnitModel) -> Rect2:
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	var top := m.height * m.scale.y
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			for y in [0.0, top]:
				var q: Vector2 = pw.world_to_screen(c + Vector3(x * fp.x * PlantWorld.GRID, y, z * fp.y * PlantWorld.GRID))
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo)

## Attempt 5 (art director: "ink detail on the board: pencilled pipe runs between pads, the flowsheet's connections, faint until built"): the runs between the
## parts, pencilled on the sheet. Bug 180 (propylene: "pipes loop round the table edge and through equipment"): the joins are the plant's own streams, the
## solver's pipes (engine query blueprintLinks), not stage columns joined by nearest part; each run is routed square as pipe is laid, by the bend (x then z,
## z then x, or a dogleg through the middle) that crosses the fewest other parts' slots. A dash under any slot is left out, so a run stops at the slots it
## joins. A run to a part not placed yet is fainter; a stream already piped is not pencilled. Redrawn whenever the blueprint is.
const RUN_INK := Color(0.1, 0.11, 0.15)
static var _run_shader: Shader
static func pencil_runs(pw: Node3D) -> void:
	var mi := pw.get_node_or_null("HoloRuns") as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new(); mi.name = "HoloRuns"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(mi)
		if _run_shader == null: _run_shader = Shader.new(); _run_shader.code = "shader_type spatial;\nrender_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;\nvoid fragment() { ALBEDO = COLOR.rgb; ALPHA = COLOR.a; ROUGHNESS = 0.95; SPECULAR = 0.1; }\n"
		var sm := ShaderMaterial.new(); sm.shader = _run_shader; mi.material_override = sm
	var rects: Array = []
	for nd in _plant_nodes(pw):
		var c: Vector3 = nd[1]; var fp: Vector2i = nd[2]; var h := Vector2(fp.x, fp.y) * PlantWorld.GRID * 0.5 + Vector2(0.4, 0.4)
		rects.append(Rect2(Vector2(c.x, c.z) - h, h * 2.0))
	var routes: Array = []   # [{a, b, pts}] (a, b: the ends' names), read by bug180_flow
	for ln in run_links(pw):
		var ea: Array = ln[0]; var eb: Array = ln[1]   # [name, position, footprint, placed]
		var ra := _slot_rect(ea); var rb := _slot_rect(eb)
		var p0 := Vector2(ea[1].x, ea[1].z); var p2 := Vector2(eb[1].x, eb[1].z)
		var best: Array = []; var bc := INF
		for pts in [[p0, Vector2(p2.x, p0.y), p2], [p0, Vector2(p0.x, p2.y), p2], [p0, Vector2((p0.x + p2.x) * 0.5, p0.y), Vector2((p0.x + p2.x) * 0.5, p2.y), p2], [p0, Vector2(p0.x, (p0.y + p2.y) * 0.5), Vector2(p2.x, (p0.y + p2.y) * 0.5), p2]]:
			var cost := 0.0
			for k in range(pts.size() - 1): cost += _crossing(pts[k], pts[k + 1], rects, ra, rb)
			cost += 0.001 * (pts.size() - 3)   # a dogleg only where it misses more
			if cost < bc: bc = cost; best = pts
		routes.append({"a": str(ea[0]), "b": str(eb[0]), "pts": best, "placed": bool(ea[3]) and bool(eb[3])})
	pw.set_meta("pencil_routes", routes)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := 0
	for rt in routes:
		var col := Color(RUN_INK.r, RUN_INK.g, RUN_INK.b, 0.8 if bool(rt.placed) else 0.55)
		var pts: Array = rt.pts
		for k in range(pts.size() - 1):
			var s0: Vector2 = pts[k]; var s1: Vector2 = pts[k + 1]; var L := s0.distance_to(s1)
			if L < 0.01: continue
			var d := (s1 - s0) / L; var nrm := Vector2(-d.y, d.x) * 0.11
			var t := 0.0
			while t < L:   # pencil dashes, 0.7 long with a 0.35 gap
				var t1 := minf(t + 0.7, L)
				var a0 := s0 + d * t; var a1 := s0 + d * t1; var mid := (a0 + a1) * 0.5
				var under := false
				for r in rects: if (r as Rect2).has_point(mid): under = true; break
				if not under:
					for v in [a0 - nrm, a1 - nrm, a1 + nrm, a0 - nrm, a1 + nrm, a0 + nrm]:
						st.set_color(col); st.add_vertex(Vector3(v.x, 0.065, v.y))
					quads += 1
				t += 1.05
	mi.mesh = st.commit() if quads > 0 else null

## The plant's streams still to pipe, as pairs of ends [name, position, footprint, placed]: the solver's pipes (blueprintLinks) between its parts, each part
## being its ghost on the table, or, once placed, a placed unit of its type (the blueprint query's own match: the first parts of a type are the placed ones).
## A stream between two placed units that is already piped is left out.
static func run_links(pw: Node3D) -> Array:
	var app = pw.get("app")
	if app == null or app.get("b") == null: return []
	var bl = app.b.q("blueprintLinks")
	if not (bl is Dictionary) or not (bl.get("parts") is Array) or not (bl.get("links") is Array): return []
	var host: Node3D = pw.get_node_or_null("HoloBlueprint")
	var st = pw.get("_unit_state")
	var placed_by_type := {}
	if st is Dictionary:
		var ids: Array = pw.unit_ids(); ids.sort()
		for id in ids:
			if not (st as Dictionary).has(id): continue
			var ty := str(st[id][0])
			if not placed_by_type.has(ty): placed_by_type[ty] = []
			(placed_by_type[ty] as Array).append(str(id))
	var used := {}
	var ends: Array = []   # per solver part: an end, or [] when it stands nowhere on the table
	for p in bl.parts:
		var ty := str(p.type); var n: int = used.get(ty, 0); used[ty] = n + 1
		var pl: Array = placed_by_type.get(ty, [])
		if n < pl.size(): ends.append(_unit_end(pw, str(pl[n]))); continue
		var g: Node3D = host.get_node_or_null(NodePath("%s_%d_%d_%d" % [ty, int(p.x), int(p.y), int(p.get("rot", 0))])) if host != null else null
		ends.append([str(g.name), g.position, pw.footprint_of(ty, int(p.get("rot", 0))), false] if g != null else [])
	var piped := {}
	var plant = app.b.q("plant")
	if plant is Dictionary:
		for sm in plant.get("streams", []):
			if sm is Dictionary and sm.get("from") is Dictionary and sm.get("to") is Dictionary: piped["%s>%s" % [str(sm.from.get("unit", "")), str(sm.to.get("unit", ""))]] = true
	var out: Array = []
	for ln in bl.links:
		var a = ln.get("a"); var b = ln.get("b")
		var ea: Array = _unit_end(pw, str(a)) if a is String else (ends[int(a)] if int(a) >= 0 and int(a) < ends.size() else [])
		var eb: Array = _unit_end(pw, str(b)) if b is String else (ends[int(b)] if int(b) >= 0 and int(b) < ends.size() else [])
		if ea.is_empty() or eb.is_empty(): continue
		if bool(ea[3]) and bool(eb[3]) and piped.has("%s>%s" % [ea[0], eb[0]]): continue
		out.append([ea, eb])
	return out

static func _unit_end(pw: Node3D, id: String) -> Array:
	var m: UnitModel = pw.unit_node(id) if pw.has_method("unit_node") else null
	if m == null: return []
	return [id, m.position, pw.unit_footprint(id), true]

static func _slot_rect(e: Array) -> Rect2:
	var c: Vector3 = e[1]; var fp: Vector2i = e[2]; var h := Vector2(fp.x, fp.y) * PlantWorld.GRID * 0.5 + Vector2(0.4, 0.4)
	return Rect2(Vector2(c.x, c.z) - h, h * 2.0)

## How much of a straight run lies over a slot other than its two ends' (sampled every half metre).
static func _crossing(s0: Vector2, s1: Vector2, rects: Array, ra: Rect2, rb: Rect2) -> float:
	var L := s0.distance_to(s1); var n := maxi(1, int(L / 0.5)); var hit := 0.0
	for i in n:
		var q := s0.lerp(s1, (i + 0.5) / n)
		for r in rects:
			var rr := r as Rect2
			if rr.is_equal_approx(ra) or rr.is_equal_approx(rb): continue
			if rr.has_point(q): hit += L / n; break
	return hit

## Attempt 5 (art director: "pinned paper and notes at the edges"): a few pages pinned on the table round the sheet (a calc sheet, a pad of notes, a strip of
## graph paper), at the edge places farthest from the plant, so none lies under a part or its pipe runs. Pure set dressing: nothing picks them.
const NOTE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 half_size = vec2(3.0, 4.0);
uniform float kind = 0.0;
uniform float seed = 1.0;
float h1(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 43758.5453); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0 * half_size;   // units from the page's middle
	vec3 paper = kind > 1.5 ? vec3(0.78, 0.8, 0.74) : (kind > 0.5 ? vec3(0.86, 0.78, 0.5) : vec3(0.82, 0.79, 0.71));
	float y = half_size.y - q.y;             // down the page
	float rule = 0.0;
	if (kind > 1.5) { vec2 g = abs(fract(q * 1.6) - 0.5); rule = (1.0 - smoothstep(0.0, 0.06, min(g.x, g.y))) * 0.35; }
	else { rule = step(0.46, abs(fract(y * 1.25) - 0.5)) * 0.3; }   // ruled lines
	float line = floor(y * 1.25);
	float len = (0.45 + 0.5 * h1(line)) * half_size.x * 2.0 - 0.8;
	float x = q.x + half_size.x - 0.5;
	float wave = abs(fract(y * 1.25) - 0.62 - 0.07 * sin(x * 7.0 + line * 3.0) * sin(x * 2.3 + line));
	float hand = (1.0 - smoothstep(0.05, 0.1, wave)) * step(0.0, x) * step(x, len) * step(0.9, y) * step(0.6, h1(line + 5.0) + 0.5) * step(y, half_size.y * 2.0 - 0.5);
	vec3 c = mix(paper, vec3(0.16, 0.24, 0.45), rule);
	c = mix(c, vec3(0.12, 0.12, 0.16), hand * (kind > 1.5 ? 0.0 : 0.75));
	if (kind > 1.5) { float tr = abs(q.y - (0.9 * sin(q.x * 0.9 + seed) - 0.3 * q.x)); c = mix(c, vec3(0.6, 0.12, 0.1), (1.0 - smoothstep(0.06, 0.12, tr)) * 0.85); }
	ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.2;
}
"""
static var _note_shader: Shader
static func _notes(pw: Node3D) -> void:
	var old := pw.get_node_or_null("HoloNotes")
	if old != null: pw.remove_child(old); old.queue_free()
	var root := Node3D.new(); root.name = "HoloNotes"; pw.add_child(root)
	if _note_shader == null: _note_shader = Shader.new(); _note_shader.code = NOTE
	var nodes := _plant_nodes(pw)
	var hx := PlantWorld.PLOT.x * 0.5; var hz := PlantWorld.PLOT.y * 0.5
	var spots: Array = []   # round the sheet's edge, half on the wood
	for e in [0.8, -3.2]:   # on the edge, or pinned to the sheet's margin
		for i in 11: var x := lerpf(-hx + 3.0, hx - 3.0, i / 10.0); spots.append(Vector2(x, -hz - e)); spots.append(Vector2(x, hz + e))
		for i in 7: var z := lerpf(-hz + 3.0, hz - 3.0, i / 6.0); spots.append(Vector2(-hx - e, z)); spots.append(Vector2(hx + e, z))
	var vr: Vector2 = pw.get_viewport().get_visible_rect().size
	var ybot: float = vr.y - float(pw.get("cover_bottom")) - 150.0   # the parts tray's top
	var score := []
	for i in spots.size():
		var at: Vector2 = spots[i]
		var q: Vector2 = pw.world_to_screen(Vector3(at.x, 0.0, at.y))
		if q.x < 80.0 or q.x > vr.x - 80.0 or q.y < 80.0 or q.y > vr.y - float(pw.get("cover_bottom")) - 50.0: continue   # only pages the player sees
		if q.x < vr.x * 0.52 and q.y > ybot: continue   # not under the parts tray (bottom left)
		var d := 1e9
		for nd in nodes:   # the clearance to the part's slot
			var h := Vector2(nd[2].x, nd[2].y) * PlantWorld.GRID * 0.5
			var o := (at - Vector2(nd[1].x, nd[1].z)).abs() - h
			d = minf(d, Vector2(maxf(o.x, 0.0), maxf(o.y, 0.0)).length())
		score.append([d - (4.0 if i >= 36 else 0.0), i])   # a page on the sheet itself (the second ring of spots) keeps further from the parts
	score.sort_custom(func(p, q): return p[0] > q[0])
	var chosen: Array = []
	for sc in score:
		if chosen.size() >= 3 or float(sc[0]) < 4.5: break   # never under a part: a page is at most 7.4 long
		var far := true
		for c in chosen: if (spots[int(c[1])] as Vector2).distance_to(spots[int(sc[1])]) < 11.0: far = false
		if far: chosen.append(sc)
	var pin := StandardMaterial3D.new(); pin.albedo_color = Color(0.62, 0.1, 0.08); pin.roughness = 0.35; pin.metallic = 0.2
	for k in chosen.size():
		var at: Vector2 = spots[int(chosen[k][1])]
		var sz: Vector2 = [Vector2(5.6, 7.4), Vector2(4.2, 4.2), Vector2(7.0, 4.6)][k]
		var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = sz; mi.mesh = pm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new(); m.shader = _note_shader; m.set_shader_parameter("half_size", sz * 0.5); m.set_shader_parameter("kind", float(k)); m.set_shader_parameter("seed", float(chosen[k][1]) + 1.0)
		mi.material_override = m
		mi.position = Vector3(at.x, 0.1 + 0.02 * k, at.y); mi.rotation_degrees.y = [-8.0, 11.0, -4.0][k] + 6.0 * sin(float(chosen[k][1]))
		root.add_child(mi)
		var pn := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.32; sp.height = 0.5; sp.radial_segments = 8; sp.rings = 4; pn.mesh = sp; pn.material_override = pin
		pn.position = Vector3(0.0, 0.2, -sz.y * 0.5 + 0.7); pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.add_child(pn)
