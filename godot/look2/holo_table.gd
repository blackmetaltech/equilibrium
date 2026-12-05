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
uniform vec3 table_half = vec3(27.3, 0.0, 19.3);   // the table top's half extent (x, z): only what stands on it is a hologram; the room keeps its colours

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
	float d0 = texture(dep, uv).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d0, 1.0);
	vec3 wpos = (INV_VIEW_MATRIX * vec4(vp.xyz / vp.w, 1.0)).xyz;
	bool on_table = abs(wpos.x) < table_half.x && abs(wpos.z) < table_half.z && wpos.y > 0.06;   // what stands on the top; the top itself keeps its lamp-lit surface (look pass)
	if (!on_table && d0 > 0.0) {   // the room round the table (reverse-z: 0 = nothing drawn): its own colours, the vignette only
		vec2 vq0 = uv - 0.5;
		ALBEDO = c * (1.0 - 0.55 * dot(vq0, vq0));
	} else {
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
}
"""


static func dress(pw: Node3D) -> void:
	if pw == null or pw.has_meta("holo_table"): return
	pw.set_meta("holo_table", true)
	for c in pw.get_children():
		if c is WorldEnvironment: (c as WorldEnvironment).environment = _env()
		elif c is OmniLight3D: (c as OmniLight3D).visible = false
		elif c is DirectionalLight3D:
			var dl := c as DirectionalLight3D; dl.light_color = Color(0.7, 0.82, 1.0); dl.light_energy = 0.35   # a cool fill from the glass; the warm lamp is the key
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
		if cam.attributes == null and RenderingServer.get_rendering_device() != null:   # the room beyond the table out of focus
			var ca := CameraAttributesPractical.new(); ca.dof_blur_far_enabled = true; ca.dof_blur_far_distance = 150.0; ca.dof_blur_far_transition = 40.0; ca.dof_blur_amount = 0.08; cam.attributes = ca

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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.58, 0.66); env.ambient_light_energy = 0.35   # look pass: the lamp leads, the room is dim
	env.fog_enabled = true; env.fog_light_color = Color(0.16, 0.13, 0.1); env.fog_density = 0.0035; env.fog_sky_affect = 0.0   # a faint warm haze between the table and the walls
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.0
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.02; env.glow_hdr_threshold = 0.9
	return env

## The table: a dark glass top a little larger than the plot, a lit rim, a steel apron and four legs down to the lab floor, and a soft cyan pool of light under the grid.
## Sweep 2 (Sigrid): the table floated in a void. It now stands at desk height in the kid's lab (HoloRoom): two glass walls look onto the hall, two lab walls
## carry a whiteboard and shelves. The scale is the table's: the 54 m plot is a 2 m table top, so the room is drawn about 27 times life size round it.
const FLOOR_Y := -24.0     ## the lab floor under the table top (about 0.9 m at the table's scale)
const ROOM := Vector3(42.0, 46.0, 31.0)   ## half width (x), ceiling line above the table top (y), half depth (z) of the lab
static func _table(pw: Node3D) -> void:
	var plot: Vector2 = PlantWorld.PLOT
	var top := MeshInstance3D.new(); top.name = "HoloTableTop"; var bm := BoxMesh.new(); bm.size = Vector3(plot.x + 6.0, 0.4, plot.y + 6.0); top.mesh = bm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.17, 0.25, 0.21); gm.metallic = 0.0; gm.roughness = 1.0   # look pass: a worn green linoleum top, lit by the lamp (it was black glass)
	gm.albedo_texture = load("res://look2/assets/tex/concrete_floor_02_diff.jpg"); gm.roughness_texture = load("res://look2/assets/tex/concrete_floor_02_rough.jpg")
	gm.normal_enabled = true; gm.normal_texture = load("res://look2/assets/tex/concrete_floor_02_nor.jpg"); gm.normal_scale = 0.35
	gm.uv1_triplanar = true; gm.uv1_world_triplanar = true; gm.uv1_scale = Vector3.ONE * 0.04
	top.material_override = gm; top.position = Vector3(0, -0.2, 0); top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(top)
	var rim := StandardMaterial3D.new(); rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rim.albedo_color = Color(0.3, 0.95, 1.0); rim.emission_enabled = true; rim.emission = Color(0.3, 0.95, 1.0); rim.emission_energy_multiplier = 1.2
	var hx := plot.x * 0.5 + 3.0; var hz := plot.y * 0.5 + 3.0
	for e in [[Vector3(plot.x + 6.0, 0.08, 0.12), Vector3(0, 0.02, -hz)], [Vector3(plot.x + 6.0, 0.08, 0.12), Vector3(0, 0.02, hz)], [Vector3(0.12, 0.08, plot.y + 6.0), Vector3(-hx, 0.02, 0)], [Vector3(0.12, 0.08, plot.y + 6.0), Vector3(hx, 0.02, 0)]]:
		var r := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = e[0]; r.mesh = rb; r.position = e[1]; r.material_override = rim; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pw.add_child(r)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.13, 0.14, 0.15); steel.metallic = 0.7; steel.roughness = 0.45
	var ap := MeshInstance3D.new(); ap.name = "HoloTableApron"; var apm := BoxMesh.new(); apm.size = Vector3(plot.x + 5.0, 2.2, plot.y + 5.0); ap.mesh = apm; ap.position = Vector3(0, -1.5, 0); ap.material_override = steel; pw.add_child(ap)
	for i in 4:   # four legs and a foot rail, down to the lab floor
		var lx := (-1.0 if i % 2 == 0 else 1.0) * (hx - 2.5); var lz := (-1.0 if i < 2 else 1.0) * (hz - 2.5)
		var leg := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(1.6, -FLOOR_Y - 2.6, 1.6); leg.mesh = lm; leg.position = Vector3(lx, (FLOOR_Y - 2.6) * 0.5, lz); leg.material_override = steel; pw.add_child(leg)
	for zr in [-(hz - 2.5), hz - 2.5]:
		var rail := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(2.0 * (hx - 2.5), 0.9, 0.9); rail.mesh = rm; rail.position = Vector3(0, FLOOR_Y + 4.0, zr); rail.material_override = steel; pw.add_child(rail)
	var pool := OmniLight3D.new(); pool.light_color = Color(0.35, 0.85, 1.0); pool.light_energy = 0.5; pool.omni_range = 30.0; pool.position = Vector3(0, 9.0, 0); pw.add_child(pool)
	_room(pw)
	_lamp(pw)

## Look pass (12-05): the table as a lit island in the lab after hours, like the hall. A pendant over the far edge (shade, rod, lit lens) throws a warm pool
## across the top; the room beyond is dim and out of focus; a faint haze.
static func _lamp(pw: Node3D) -> void:
	var lp := Vector3(-12.0, 64.0, -12.0)   # above the frame: the pool on the table is what shows
	var shade := StandardMaterial3D.new(); shade.albedo_color = Color(0.2, 0.26, 0.22); shade.roughness = 0.5; shade.metallic = 0.3
	var lens := StandardMaterial3D.new(); lens.albedo_color = Color(1, 0.9, 0.7); lens.emission_enabled = true; lens.emission = Color(1.0, 0.75, 0.45); lens.emission_energy_multiplier = 4.0
	var sh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.bottom_radius = 6.0; cm.top_radius = 1.8; cm.height = 4.5; sh.mesh = cm; sh.material_override = shade; sh.position = lp + Vector3(0, 2.25, 0); pw.add_child(sh)
	var ln := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.bottom_radius = 5.4; lm.top_radius = 5.4; lm.height = 0.2; ln.mesh = lm; ln.material_override = lens; ln.position = lp + Vector3(0, 0.6, 0); pw.add_child(ln)
	var rod := MeshInstance3D.new(); var rm := CylinderMesh.new(); rm.top_radius = 0.25; rm.bottom_radius = 0.25; rm.height = ROOM.y + 30.0; rod.mesh = rm; rod.material_override = shade; rod.position = lp + Vector3(0, 4.5 + rm.height * 0.5, 0); pw.add_child(rod)
	for n in [sh, ln, rod]: (n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SpotLight3D.new(); sp.name = "HoloLamp"; sp.light_color = Color(1.0, 0.8, 0.56); sp.light_energy = 16.0; sp.spot_range = 200.0; sp.spot_angle = 17.0; sp.spot_attenuation = 0.4
	sp.spot_angle_attenuation = 1.4; sp.shadow_enabled = false; sp.light_specular = 0.4
	sp.position = lp; pw.add_child(sp); sp.look_at(Vector3(6.0, 0.0, 6.0), Vector3.UP)
## The lab round the table: the floor, two glass walls onto the build hall (z = -/+ROOM.z) and two lab walls (x = -/+ROOM.x). Every wall faces inward and culls
## its back, so from any of the camera's sides the two near walls vanish and the two far walls frame the table. Unshaded: the room's light is painted in its shaders.
const ROOM_FLOOR := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = texture(tex, wp.xz / 22.0).rgb;
	vec2 g = abs(fract(wp.xz / 12.0 - 0.5) - 0.5) * 12.0;
	float seam = 1.0 - smoothstep(0.0, 0.18, min(g.x, g.y));   // floor tile joints
	float dt = length(max(abs(wp.xz) - vec2(26.0, 18.0), 0.0));   // distance from under the table
	vec3 c = t * vec3(0.2, 0.2, 0.2) * (1.0 - 0.35 * seam);
	c += vec3(0.02, 0.07, 0.09) * exp(-dt / 6.0);                  // the table's cyan spill
	c *= 0.6 + 0.4 * exp(-dt / 14.0);                               // darker toward the walls
	c += vec3(0.16, 0.1, 0.04) * exp(-length(wp.xz - vec2(-38.0, -10.0)) / 12.0) + vec3(0.16, 0.1, 0.04) * exp(-length(wp.xz - vec2(38.0, 10.0)) / 12.0);   // the lab lamps' warm pools
	ALBEDO = c;
}
"""
const ROOM_GLASS := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D hall : source_color, filter_linear_mipmap;
uniform vec2 size = vec2(84.0, 70.0);    // the wall's width and height
uniform float flip = 0.0;
uniform float dado = 9.0;                 // the solid panel under the glass
void fragment() {
	vec2 p = (UV) * size;                   // x along the wall, y down from the top
	float yb = size.y - p.y;                // height above the floor
	vec3 frame = vec3(0.09, 0.1, 0.11);
	float mx = mod(p.x, 22.0);
	float mull = 1.0 - step(1.1, mx) * step(mx, 20.9);   // mullions every 22
	float tran = step(abs(yb - (dado + 34.0)), 0.6);      // one transom
	float head = step(size.y - 3.0, yb);
	vec2 hu = vec2(p.x / size.x, (p.y - 3.0) / (size.y - 3.0 - dado));
	hu.x = mix(hu.x, 1.0 - hu.x, flip);
	vec3 h = texture(hall, hu, 3.5).rgb;   // soft: the hall is behind glass and well out of focus
	h = mix(h, vec3(dot(h, vec3(0.3, 0.59, 0.11))), 0.3);
	h = pow(h, vec3(1.15)) * 0.26;   // the hall through glass: dark, so the lamp-lit table leads
	h = mix(h, h * vec3(0.86, 0.95, 1.0), 0.5);           // the glass's cool tint
	float sheen = smoothstep(0.92, 1.0, sin((p.x + p.y * 0.8) * 0.06)) * 0.05;   // faint reflections
	vec3 c = h + vec3(sheen);
	c = mix(c, frame * (0.9 + 0.2 * step(0.5, fract(p.x * 0.5))), clamp(mull + tran + head, 0.0, 1.0));
	vec3 pan = vec3(0.2, 0.21, 0.2) * (0.8 + 0.2 * smoothstep(0.0, dado, yb));   // the lower panel: painted steel, a kick plate, a light sill
	pan = mix(pan, vec3(0.08), step(yb, 2.0));
	pan = mix(pan, vec3(0.32, 0.33, 0.32), smoothstep(dado - 1.0, dado - 0.4, yb));
	ALBEDO = mix(c, pan, step(yb, dado));
}
"""
const ROOM_WALL := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(62.0, 70.0);
uniform float seed = 0.0;
float box(vec2 p, vec2 c, vec2 h) { vec2 d = abs(p - c) - h; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h); }
void fragment() {
	vec2 p = UV * size; float yb = size.y - p.y; float x = p.x - size.x * 0.5;
	vec3 t = texture(tex, p / 30.0).rgb;
	vec3 c = mix(vec3(0.15, 0.18, 0.17), vec3(0.3, 0.29, 0.27), step(18.0, yb)) * (0.75 + 0.5 * t);   // two-tone lab paint over block wall
	c = mix(c, vec3(0.1), step(abs(yb - 18.0), 0.35));                // the dado line
	vec2 wb = vec2(-8.0 + seed * 16.0, 36.0);                        // the whiteboard
	float b = box(vec2(x, yb), wb, vec2(20.0, 10.0));
	if (b < 0.0) {
		c = vec3(0.66, 0.67, 0.65) * (0.92 + 0.08 * t);
		vec2 q = vec2(x, yb) - wb; float ink = 1e3;                   // a flowsheet in marker: boxes, arrows, a recycle loop
		ink = min(ink, abs(box(q, vec2(-13.0, 1.0), vec2(3.5, 2.6))));
		ink = min(ink, abs(box(q, vec2(0.0, 2.0), vec2(4.5, 5.5))));
		ink = min(ink, abs(box(q, vec2(13.0, 2.0), vec2(3.0, 3.6))));
		ink = min(ink, seg(q, vec2(-9.5, 1.0), vec2(-4.5, 1.0)));
		ink = min(ink, seg(q, vec2(4.5, 2.0), vec2(10.0, 2.0)));
		ink = min(ink, seg(q, vec2(13.0, -1.6), vec2(13.0, -7.0)));
		ink = min(ink, seg(q, vec2(13.0, -7.0), vec2(0.0, -7.0)));
		ink = min(ink, seg(q, vec2(0.0, -7.0), vec2(0.0, -3.5)));
		ink = min(ink, seg(q, vec2(-17.0, 7.5 + sin(q.x * 0.9) * 0.4), vec2(-4.0, 7.5)));   // a scribbled heading
		vec3 pen = mix(vec3(0.1, 0.2, 0.55), vec3(0.65, 0.12, 0.1), step(0.5, seed));
		c = mix(c, pen, 1.0 - smoothstep(0.2, 0.45, ink));
	}
	c = mix(c, vec3(0.55, 0.56, 0.58), 1.0 - smoothstep(0.0, 0.6, abs(b)));   // the aluminium frame
	vec2 sh = vec2(20.0 - seed * 40.0, 24.0);                        // a shelf of binders
	float s = box(vec2(x, yb), sh, vec2(7.0, 4.0));
	if (s < 0.0) {
		float k = floor((x - sh.x + 7.0) / 1.6);
		vec3 sp = vec3(fract(sin(k * 12.9) * 437.5), fract(sin(k * 78.2) * 437.5), fract(sin(k * 39.4) * 437.5));
		c = mix(vec3(0.5, 0.2, 0.12), vec3(0.15, 0.3, 0.45), sp.x) * (0.6 + 0.4 * sp.y);
		c *= 1.0 - 0.6 * step(fract((x - sh.x) / 1.6), 0.08);
		c *= step(yb, sh.y + 2.0 + sp.z * 2.0) * 0.9 + 0.1 * c.r;
	}
	c = mix(c, vec3(0.24, 0.2, 0.16), step(abs(yb - (sh.y - 4.4)), 0.45) * step(abs(x - sh.x), 7.5));   // the shelf board
	float lamp = exp(-length(vec2(x - wb.x, (yb - 50.0) * 1.6)) / 16.0);   // the lamp over the board: a warm pool down the wall
	c *= 0.55 + 0.9 * lamp;
	c += vec3(0.25, 0.16, 0.07) * lamp * 0.5;
	c *= mix(0.6, 1.0, smoothstep(0.0, 10.0, yb));                // darker at the floor
	ALBEDO = c;
}
"""
static func _room(pw: Node3D) -> void:
	var room := Node3D.new(); room.name = "HoloRoom"; pw.add_child(room)
	var h := ROOM.y - FLOOR_Y
	var fl := MeshInstance3D.new(); fl.name = "HoloLabFloor"; var pm := PlaneMesh.new(); pm.size = Vector2(ROOM.x * 2.0, ROOM.z * 2.0); fl.mesh = pm; fl.position = Vector3(0, FLOOR_Y, 0)
	fl.material_override = _room_mat(ROOM_FLOOR, {"tex": load("res://look2/assets/tex/concrete_floor_02_diff.jpg")}); fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; room.add_child(fl)
	var hall_tex = load("res://look2/assets/hall_glass.jpg")
	var wall_tex = load("res://look2/assets/tex/concrete_slab_wall_diff.jpg")
	for k in 4:   # N and S glass, W and E lab walls; a QuadMesh faces local +z, the wall's inner side
		var glass := k < 2
		var w := ROOM.x * 2.0 if glass else ROOM.z * 2.0
		var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(w, h); mi.mesh = qm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = ["WallGlassN", "WallGlassS", "WallLabW", "WallLabE"][k]
		mi.position = [Vector3(0, FLOOR_Y + h * 0.5, -ROOM.z), Vector3(0, FLOOR_Y + h * 0.5, ROOM.z), Vector3(-ROOM.x, FLOOR_Y + h * 0.5, 0), Vector3(ROOM.x, FLOOR_Y + h * 0.5, 0)][k]
		mi.rotation_degrees.y = [0.0, 180.0, 90.0, -90.0][k]
		if glass: mi.material_override = _room_mat(ROOM_GLASS, {"hall": hall_tex, "size": Vector2(w, h), "flip": float(k)})
		else: mi.material_override = _room_mat(ROOM_WALL, {"tex": wall_tex, "size": Vector2(w, h), "seed": float(k - 2)})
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
		m.name = str(k); m.make_ghost(Color(0.35, 0.85, 1.0)); host.add_child(m)
		m.set_process(false); m.set_physics_process(false)   # a ghost has no lights or jets to tick (make_ghost freed them; entering the tree turned processing back on)
		pw._fit(m, ty)
		m.position = pw.tile_to_world(at, pw.footprint_of(ty, rot)); m.rotation_degrees.y = -90.0 * rot
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var gm = (mi as MeshInstance3D).material_override
			if gm is StandardMaterial3D: (gm as StandardMaterial3D).albedo_color.a = 0.2
	settle_ghosts(pw)
	var lamp := pw.get_node_or_null("HoloLamp") as SpotLight3D   # look pass: the lamp's pool lands on the plant still to build
	if lamp != null and host.get_child_count() > 0:
		var cc := Vector3.ZERO; var nc := 0
		for g in host.get_children(): if g is Node3D and not g.is_queued_for_deletion(): cc += (g as Node3D).position; nc += 1
		if nc > 0: cc /= float(nc); lamp.position = Vector3(cc.x - 12.0, 64.0, cc.z - 12.0); lamp.look_at(Vector3(cc.x, 0.0, cc.z), Vector3.UP)
	if made > 0 and not pw.has_meta("cam_pinned"): job_side(pw)
	if made > 0 and pw.has_method("fit_view") and not pw.has_meta("cam_pinned"): pw.call_deferred("fit_view")   # a new job's blueprint: frame the plant to build, not the empty table

## Sweep 2 (Sigrid: "Open is the same ghost layout and angle as L02"): each job opens on the table from its own side: one of eight yaws between 20 and 57 degrees
## either side of the front, so the flowsheet still reads left to right. Set once per job (a Retry or an edit keeps the player's view).
## 12-05: off. Every job's own side broke play the flows had checked at 45 degrees: L25's coolers hidden behind its beds (build_guide_flow), the D-pad walk on
## L01 and L10 (pad_build_flow), clicks on L25's bed middles. The table opens at 45 degrees again until picking and pad focus are made angle-proof.
const OWN_SIDES := false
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
	var off := float(JOB_YAW_OFF[i0]) if OWN_SIDES else 0.0   # 12-05: off (see OWN_SIDES)
	if hidden_parts(pw, PlantCamera.YAW0 + off) > hidden_parts(pw, PlantCamera.YAW0): off = 0.0   # a side that hides a part the 45-degree view shows is not the job's side (L25 at 57 degrees hid its coolers behind the beds)
	rig.set_job_yaw(off, 0)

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
	var n := -(Basis.from_euler(Vector3(-deg_to_rad(PlantCamera.PITCH), deg_to_rad(yaw_deg), 0.0)) * Vector3(0, 0, 1))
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
