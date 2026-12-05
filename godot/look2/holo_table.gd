class_name HoloTable
extends RefCounted
## 0.14 pass 2 (AUDIT step 1-2): the drafting table of the build jobs was the classic island (salt flats, sea, lamp posts, toy pastel models): the old look,
## and the first thing a build job shows. In the new look the drafting table is the kid's holo-table: the same plot, grid, parts, pipes and picking
## (nothing in the build logic changes), drawn as a blueprint hologram over a dark glass table in the lab. The island scenery is hidden, the
## environment is the dark lab, and one full-screen pass (a camera quad) turns neutral surfaces into a cyan ramp with depth and colour edges while
## saturated colours (ports, species, alarms, flame) keep their hue. Transparent overlays (grid, ghosts, anchors, marks) draw after the pass, unfiltered.
## The classic look (CB_LOOK2=0) never calls this.

const POST := """
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform sampler2D dep : hint_depth_texture, filter_nearest;
uniform vec3 deep = vec3(0.0015, 0.006, 0.010);
uniform vec3 lit = vec3(0.30, 0.86, 1.00);
uniform vec3 edge_col = vec3(0.45, 0.95, 1.00);

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float vz(vec2 uv, mat4 ip) {
	float d = texture(dep, uv).r;
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.z / v.w;
}
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = texture(scr, uv).rgb;
	float z = vz(uv, INV_PROJECTION_MATRIX);
	float zl = vz(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX), zr = vz(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float zu = vz(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX), zd = vz(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float lap = abs(zl + zr + zu + zd - 4.0 * z);                 // second difference: creases and silhouettes, not slopes
	float de = smoothstep(0.04, 0.25, lap);
	float yl = luma(texture(scr, uv - vec2(px.x, 0.0)).rgb), yr = luma(texture(scr, uv + vec2(px.x, 0.0)).rgb);
	float yu = luma(texture(scr, uv - vec2(0.0, px.y)).rgb), yd = luma(texture(scr, uv + vec2(0.0, px.y)).rgb);
	float ce = smoothstep(0.06, 0.22, length(vec2(yr - yl, yd - yu)));
	float e = max(de, ce * 0.7);
	float y = luma(c);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	float neutral = 1.0 - smoothstep(0.10, 0.26, sat);
	vec3 holo = mix(deep, lit, clamp(pow(y, 1.15) * 0.55, 0.0, 1.0));
	vec3 o = mix(c * 1.15, holo, neutral);
	o += edge_col * e * 0.75;
	o *= 0.95 + 0.05 * sin(FRAGCOORD.y * 1.6);                   // a faint scan
	vec2 vq = uv - 0.5; o *= 1.0 - 0.55 * dot(vq, vq);             // vignette
	ALBEDO = o;
}
"""

const FLOOR := """
shader_type spatial;
render_mode unshaded;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = abs(fract(wp.xz / 4.0 - 0.5) - 0.5) * 4.0;
	float seam = 1.0 - smoothstep(0.0, 0.06, min(g.x, g.y));
	float fade = 1.0 - smoothstep(30.0, 90.0, length(wp.xz));
	ALBEDO = vec3(0.006, 0.01, 0.013) + vec3(0.02, 0.05, 0.065) * seam * fade + vec3(0.004, 0.01, 0.012) * fade;
}
"""

static func dress(pw: Node3D) -> void:
	if pw == null or pw.has_meta("holo_table"): return
	pw.set_meta("holo_table", true)
	for c in pw.get_children():
		if c is WorldEnvironment: (c as WorldEnvironment).environment = _env()
		elif c is OmniLight3D: (c as OmniLight3D).visible = false
		elif c is DirectionalLight3D:
			var dl := c as DirectionalLight3D; dl.light_color = Color(0.75, 0.9, 1.0); dl.light_energy = 0.9
		elif c is MultiMeshInstance3D: (c as Node3D).visible = false   # the fence posts
		elif c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var lines: bool = mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_surface_count() > 0 and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) == Mesh.PRIMITIVE_LINES
			if not lines: mi.visible = false   # land, pad, pier, sea, rails, lamp posts
	for n in ["scenery", "critters"]:
		var s = pw.get(n)
		if s is Node3D: (s as Node3D).visible = false; (s as Node3D).process_mode = Node.PROCESS_MODE_DISABLED
	_table(pw)
	var ho := Holo.new(); ho.name = "HoloUnits"; ho.pw = pw; pw.add_child(ho)
	var cam: Camera3D = pw.get("cam")
	if cam != null:
		var q := MeshInstance3D.new(); q.name = "HoloPass"; var qm := QuadMesh.new(); qm.size = Vector2(2, 2); qm.flip_faces = true; q.mesh = qm
		var sh := Shader.new(); sh.code = POST; var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = -128   # first in the transparent pass: overlays draw after it
		q.material_override = m; q.extra_cull_margin = 16384.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(q); q.position = Vector3(0, 0, -1.0)

## Placed units on the table are holograms too (Sigrid, sweep 2: the classic low-poly models on the table read as the old graphics): every mesh of a
## placed unit gets the holo material as an opaque overlay (dark body, cyan rim and scan). Re-applied twice a second for new meshes. Placement and blueprint ghosts keep their own look; hover and selection overlays still draw on top.
const UNIT_HOLO := """
shader_type spatial;
render_mode unshaded;
uniform vec3 rim = vec3(0.35, 0.92, 1.0);
void fragment() {
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float scan = smoothstep(0.85, 1.0, fract(wp.y * 3.0 - TIME * 0.4));
	ALBEDO = vec3(0.02, 0.07, 0.09) + rim * (0.12 + f * 0.9 + scan * 0.08);
}
"""
static var _unit_mat: ShaderMaterial
static func unit_mat() -> ShaderMaterial:
	if _unit_mat == null:
		var sh := Shader.new(); sh.code = UNIT_HOLO; _unit_mat = ShaderMaterial.new(); _unit_mat.shader = sh
	return _unit_mat

class Holo extends Node:
	var pw: Node3D
	var t := 0.0
	func _process(dt: float) -> void:
		t += dt
		if t < 0.5 or pw == null or not pw.visible: return
		t = 0.0
		var units = pw.get("_units")
		if not (units is Dictionary): return
		var m := HoloTable.unit_mat()
		for u in (units as Dictionary).values():
			if not is_instance_valid(u): continue
			for mi in (u as Node).find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).material_overlay == null: (mi as MeshInstance3D).material_overlay = m   # an opaque overlay covers the classic surface; the model keeps its own materials (it writes them for its live state), and a hover highlight overlay is left alone
			for gp in (u as Node).find_children("*", "GPUParticles3D", true, false): (gp as Node3D).visible = false
			for lt in (u as Node).find_children("*", "Light3D", true, false): (lt as Light3D).visible = false

static func _env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.008, 0.016, 0.024)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.55, 0.7, 0.85); env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.0
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.02; env.glow_hdr_threshold = 0.9
	return env

## The table: a dark glass top a little larger than the plot, a lit rim, and a soft cyan pool of light under the grid.
static func _table(pw: Node3D) -> void:
	var plot: Vector2 = PlantWorld.PLOT
	var top := MeshInstance3D.new(); top.name = "HoloTableTop"; var bm := BoxMesh.new(); bm.size = Vector3(plot.x + 6.0, 0.4, plot.y + 6.0); top.mesh = bm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.03, 0.07, 0.09); gm.metallic = 0.6; gm.roughness = 0.25
	top.material_override = gm; top.position = Vector3(0, -0.2, 0); top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(top)
	var rim := StandardMaterial3D.new(); rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rim.albedo_color = Color(0.3, 0.95, 1.0); rim.emission_enabled = true; rim.emission = Color(0.3, 0.95, 1.0); rim.emission_energy_multiplier = 1.2
	var hx := plot.x * 0.5 + 3.0; var hz := plot.y * 0.5 + 3.0
	for e in [[Vector3(plot.x + 6.0, 0.08, 0.12), Vector3(0, 0.02, -hz)], [Vector3(plot.x + 6.0, 0.08, 0.12), Vector3(0, 0.02, hz)], [Vector3(0.12, 0.08, plot.y + 6.0), Vector3(-hx, 0.02, 0)], [Vector3(0.12, 0.08, plot.y + 6.0), Vector3(hx, 0.02, 0)]]:
		var r := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = e[0]; r.mesh = rb; r.position = e[1]; r.material_override = rim; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(r)
	# the lab floor round the table: dark tiles with a faint seam grid that fades out from the table, so the table stands in a room, not a void
	var fl := MeshInstance3D.new(); fl.name = "HoloLabFloor"; var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); fl.mesh = pm; fl.position = Vector3(0, -2.4, 0)
	var fsh := Shader.new(); fsh.code = FLOOR; var fm := ShaderMaterial.new(); fm.shader = fsh; fl.material_override = fm; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(fl)
	for i in 6:   # table legs down to the floor
		var lx := (-1.0 if i % 2 == 0 else 1.0) * (hx - 1.0); var lz: float = [-hz + 1.0, 0.0, hz - 1.0][i / 2]
		var leg := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(0.6, 2.2, 0.6); leg.mesh = lm; leg.position = Vector3(lx, -1.3, lz); leg.material_override = gm; pw.add_child(leg)
	var pool := OmniLight3D.new(); pool.light_color = Color(0.35, 0.85, 1.0); pool.light_energy = 1.2; pool.omni_range = 40.0; pool.position = Vector3(0, 9.0, 0); pw.add_child(pool)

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
		m.name = str(k); m.make_ghost(Color(0.35, 0.85, 1.0)); host.add_child(m)
		m.set_process(false); m.set_physics_process(false)   # a ghost has no lights or jets to tick (make_ghost freed them; entering the tree turned processing back on)
		pw._fit(m, ty)
		m.position = pw.tile_to_world(at, pw.footprint_of(ty, rot)); m.rotation_degrees.y = -90.0 * rot
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var gm = (mi as MeshInstance3D).material_override
			if gm is StandardMaterial3D: (gm as StandardMaterial3D).albedo_color.a = 0.2
	settle_ghosts(pw)
	if made > 0 and pw.has_method("fit_view") and not pw.has_meta("cam_pinned"): pw.call_deferred("fit_view")   # a new job's blueprint: frame the plant to build, not the empty table

const GHOST_A := 0.2     ## a ghost's glow on the empty table
const GHOST_FADED := 0.04   ## a ghost that shares screen space with a placed unit: the unit is what the player is looking at (bug 65)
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
		var a := GHOST_FADED if hit else GHOST_A
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var gm = (mi as MeshInstance3D).material_override
			if gm is StandardMaterial3D and not is_equal_approx((gm as StandardMaterial3D).albedo_color.a, a): (gm as StandardMaterial3D).albedo_color.a = a

static func _screen_box(pw: Node3D, c: Vector3, fp: Vector2i, m: UnitModel) -> Rect2:
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	var top := m.height * m.scale.y
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			for y in [0.0, top]:
				var q: Vector2 = pw.world_to_screen(c + Vector3(x * fp.x * PlantWorld.GRID, y, z * fp.y * PlantWorld.GRID))
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo)
