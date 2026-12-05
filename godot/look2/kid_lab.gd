class_name KidLab
extends RefCounted
## 0.14 pass 2 (AUDIT step 3): the plant hall was a generic warehouse; it is the genius kid's hall. Along the glass wall behind the plant, a steel mezzanine
## carries the kid's glass-fronted control lab overlooking the plant: a bank of monitors with live traces, a desk, a holo-table with a turning molecule,
## a neon flask and benzene ring (no words), warm and cyan light inside. A robot arm stands on the floor under it, and cable trays with bundled cables
## run from the lab along the roof toward the plant. Procedural geometry and the hall's own CC0 materials only (docs/ASSETS.md).

const X0 := 25.9         ## the deck's open edge (local m); the deck runs to the wall
const X1 := 29.9
const Z0 := -13.2
const Z1 := -1.6
const DECK_Y := 4.2
const CYAN := Color(0.25, 0.9, 1.0)
const GLOW_K := 0.5   ## sweep 4 (Sigrid: the cabin icons and hologram glow beat the converter for the eye): every glow and light in the cabin at half
const WARM := Color(1.0, 0.78, 0.5)

const SCREEN := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 ink = vec3(0.25, 0.9, 1.0);
uniform float seed = 0.0;
uniform float energy = 2.0;
void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.4 + seed * 7.0;
	float g = step(0.97, fract(uv.x * 10.0)) + step(0.96, fract(uv.y * 6.0));
	float y1 = 0.55 + 0.18 * sin(uv.x * 9.0 + t + seed) + 0.06 * sin(uv.x * 31.0 - t * 2.0);
	float y2 = 0.3 + 0.1 * sin(uv.x * 5.0 - t * 0.7 + seed * 3.0);
	float l1 = smoothstep(0.018, 0.0, abs(1.0 - uv.y - y1));
	float l2 = smoothstep(0.014, 0.0, abs(1.0 - uv.y - y2));
	float bars = step(uv.x, 0.18) * step(1.0 - uv.y, 0.15 + 0.6 * fract(sin(floor(uv.y * 8.0) * 12.9 + seed) * 43758.5));
	vec3 c = vec3(0.01, 0.025, 0.035) + ink * (0.08 * g + l1) + vec3(1.0, 0.65, 0.2) * l2 + ink * 0.35 * bars * step(0.5, fract(uv.y * 8.0));
	ALBEDO = c; EMISSION = c * energy;
}
"""

static func build(w) -> void:
	var root := Node3D.new(); root.name = "KidLab"; w.add_child(root)
	root.rotation_degrees.y = 90.0; root.position = Vector3(18.0, 0.0, 14.9)   # local -x (the cabin front) faces the hall (+z); local z runs along the glass wall (world x 4.8..16.4)
	var steel = w.M.galv; var dark = w.M.black; var deck_mat = w.M.plate
	var cy := _glow(w, CYAN, 3.0)
	# deck on columns, with a kick plate and a glass balustrade on the open edges
	w._box(Vector3(X1 - X0, 0.25, Z1 - Z0), Vector3((X0 + X1) * 0.5, DECK_Y - 0.12, (Z0 + Z1) * 0.5), deck_mat, root)
	for z in [Z0 + 0.3, (Z0 + Z1) * 0.5, Z1 - 0.3]:
		w._box(Vector3(0.3, DECK_Y, 0.3), Vector3(X0 + 0.25, DECK_Y * 0.5, z), w.M.oxide, root)
	w._box(Vector3(0.3, 0.45, Z1 - Z0), Vector3(X0 + 0.15, DECK_Y - 0.4, (Z0 + Z1) * 0.5), steel, root)   # edge beam
	var bal := BoxMesh.new(); bal.size = Vector3(0.03, 1.05, Z1 - Z0 - 0.4); w._mi(bal, Vector3(X0 + 0.1, DECK_Y + 0.55, (Z0 + Z1) * 0.5), w.M.glass, root)
	w._box(Vector3(0.08, 0.06, Z1 - Z0), Vector3(X0 + 0.1, DECK_Y + 1.1, (Z0 + Z1) * 0.5), steel, root)   # handrail
	w._box(Vector3(0.05, 0.03, Z1 - Z0 - 0.4), Vector3(X0 + 0.06, DECK_Y + 0.02, (Z0 + Z1) * 0.5), cy, root)   # a cyan LED line along the deck edge
	var bal2 := BoxMesh.new(); bal2.size = Vector3(X1 - X0 - 3.2, 1.05, 0.03); w._mi(bal2, Vector3((X0 + X1) * 0.5 + 1.6, DECK_Y + 0.55, Z1 - 0.1), w.M.glass, root)
	# stair from the floor up to the deck's end
	for i in 14:
		var st := float(i) / 13.0
		w._box(Vector3(1.0, 0.06, 0.3), Vector3(X0 + 0.7, 0.3 * (i + 1), Z1 + 3.6 - st * 3.6), steel, root)
	w._seg(Vector3(X0 + 0.2, 1.2, Z1 + 3.8), Vector3(X0 + 0.2, DECK_Y + 1.0, Z1), 0.03, steel, root)
	# the cabin: a glass front in black mullions, a lit ceiling, a back wall of dark acoustic panels
	var cx := X0 + 1.4
	var gl := BoxMesh.new(); gl.size = Vector3(0.03, 3.4, Z1 - Z0 - 1.0); w._mi(gl, Vector3(cx, DECK_Y + 1.8, (Z0 + Z1) * 0.5), w.M.glass, root)
	var nm := int((Z1 - Z0 - 1.0) / 1.6)
	for i in nm + 1:
		w._box(Vector3(0.1, 3.4, 0.08), Vector3(cx, DECK_Y + 1.8, Z0 + 0.5 + i * (Z1 - Z0 - 1.0) / nm), dark, root)
	w._box(Vector3(0.12, 0.12, Z1 - Z0 - 0.9), Vector3(cx, DECK_Y + 3.5, (Z0 + Z1) * 0.5), dark, root)
	w._box(Vector3(X1 - cx, 0.15, Z1 - Z0 - 0.9), Vector3((cx + X1) * 0.5, DECK_Y + 3.58, (Z0 + Z1) * 0.5), dark, root)   # cabin roof
	w._box(Vector3(X1 - cx - 0.4, 0.03, Z1 - Z0 - 1.6), Vector3((cx + X1) * 0.5, DECK_Y + 3.48, (Z0 + Z1) * 0.5), _glow(w, Color(0.75, 0.88, 1.0), 1.4), root)   # light panel
	w._box(Vector3(0.1, 3.4, Z1 - Z0 - 0.9), Vector3(X1 - 0.1, DECK_Y + 1.8, (Z0 + Z1) * 0.5), w._flat(Color(0.08, 0.1, 0.12), 0.0, 0.9), root)
	# the desk and the monitor bank, facing the plant over the kid's shoulder
	var desk_x := X1 - 0.9
	w._box(Vector3(0.7, 0.06, 7.5), Vector3(desk_x, DECK_Y + 0.75, -7.4), w._flat(Color(0.15, 0.16, 0.18), 0.4, 0.4), root)
	for dz in [-3.6, 3.6]: w._box(Vector3(0.8, 0.72, 0.06), Vector3(desk_x, DECK_Y + 0.37, -7.4 + dz), dark, root)
	var sh := Shader.new(); sh.code = SCREEN
	var k := 0
	for row in 2:
		for i in 5:
			var z := -10.4 + i * 1.5; var y := DECK_Y + 1.25 + row * 0.62
			w._box(Vector3(0.06, 0.58, 1.02), Vector3(desk_x + 0.32, y, z), dark, root)   # bezel
			var q := QuadMesh.new(); q.size = Vector2(0.96, 0.52)
			var sm := ShaderMaterial.new(); sm.shader = sh; sm.set_shader_parameter("seed", float(k)); sm.set_shader_parameter("ink", Vector3(CYAN.r, CYAN.g, CYAN.b) if k % 3 != 2 else Vector3(1.0, 0.62, 0.2))
			var mi: MeshInstance3D = w._mi(q, Vector3(desk_x + 0.285, y, z), sm, root); mi.rotation_degrees.y = -90.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			k += 1
	w._cyl(0.25, 0.5, Vector3(desk_x - 0.75, DECK_Y + 0.25, -7.4), dark, root)   # the chair
	w._box(Vector3(0.5, 0.08, 0.5), Vector3(desk_x - 0.75, DECK_Y + 0.52, -7.4), w._flat(Color(0.12, 0.3, 0.32), 0.0, 0.7), root)
	w._box(Vector3(0.08, 0.6, 0.5), Vector3(desk_x - 0.97, DECK_Y + 0.85, -7.4), w._flat(Color(0.12, 0.3, 0.32), 0.0, 0.7), root)
	# the holo-table: a round dark top with a lit ring, a light cone and a turning molecule above it
	var hx := X0 + 2.4; var hz := -2.7
	w._cyl(0.18, 0.85, Vector3(hx, DECK_Y + 0.42, hz), dark, root)
	w._cyl(0.85, 0.08, Vector3(hx, DECK_Y + 0.88, hz), w._flat(Color(0.04, 0.08, 0.1), 0.6, 0.25), root)
	var ring = w._torus(0.82, 0.025, Vector3(hx, DECK_Y + 0.93, hz), cy, root)
	var cone := CylinderMesh.new(); cone.top_radius = 0.7; cone.bottom_radius = 0.75; cone.height = 1.3
	var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cm.albedo_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.07); cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cmi: MeshInstance3D = w._mi(cone, Vector3(hx, DECK_Y + 1.6, hz), cm, root); cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mol := Node3D.new(); mol.name = "HoloMolecule"; mol.position = Vector3(hx, DECK_Y + 1.7, hz); root.add_child(mol)
	var atom := _glow(w, CYAN, 2.0); var atom2 := _glow(w, Color(1.0, 0.45, 0.3), 2.0)
	var pts := []
	for i in 6: pts.append(Vector3(cos(i * TAU / 6.0) * 0.32, 0.0, sin(i * TAU / 6.0) * 0.32))
	for i in 6:
		w._sph(0.06, pts[i], atom, mol); w._seg(pts[i], pts[(i + 1) % 6], 0.012, atom, mol)
		var out: Vector3 = pts[i] * 1.6; w._seg(pts[i], out, 0.01, atom, mol); w._sph(0.04, out, atom2 if i % 3 == 0 else atom, mol)
	mol.set_script(_spin_script()); if mol.has_method("set_rate"): mol.set_rate(0.5)
	if ring is MeshInstance3D: (ring as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# neon on the cabin's head: an Erlenmeyer flask and a benzene ring in cyan tube (no words)
	var neon := _glow(w, CYAN, 6.0); var nx := cx - 0.06; var ny := DECK_Y + 4.25; var nz := -9.0
	var flask := [Vector3(0, 0.55, -0.12), Vector3(0, 0.25, -0.12), Vector3(0, -0.35, -0.42), Vector3(0, -0.35, 0.42), Vector3(0, 0.25, 0.12), Vector3(0, 0.55, 0.12)]
	for i in flask.size() - 1: w._seg(Vector3(nx, ny, nz) + flask[i], Vector3(nx, ny, nz) + flask[i + 1], 0.025, neon, root)
	w._seg(Vector3(nx, ny, nz) + Vector3(0, -0.1, -0.26), Vector3(nx, ny, nz) + Vector3(0, -0.1, 0.26), 0.02, _glow(w, Color(1.0, 0.55, 0.2), 5.0), root)
	var bz := -6.6
	for i in 6:
		var a := Vector3(nx, ny + cos(i * TAU / 6.0) * 0.42, bz + sin(i * TAU / 6.0) * 0.42); var b := Vector3(nx, ny + cos((i + 1) * TAU / 6.0) * 0.42, bz + sin((i + 1) * TAU / 6.0) * 0.42)
		w._seg(a, b, 0.025, neon, root)
	var ic := _glow(w, Color(1.0, 0.55, 0.2), 5.0)
	for i in 24: w._sph(0.018, Vector3(nx, ny + cos(i * TAU / 24.0) * 0.24, bz + sin(i * TAU / 24.0) * 0.24), ic, root)
	# the light in the cabin, warm at the desk and cyan at the table; a cyan spill over the deck edge on the hall
	_light(root, Vector3(desk_x - 1.0, DECK_Y + 2.6, -7.4), WARM, 3.0, 7.0)
	_light(root, Vector3(desk_x - 1.2, DECK_Y + 2.2, -11.0), CYAN, 1.5, 5.0)
	_light(root, Vector3(hx, DECK_Y + 2.4, hz), CYAN, 2.2, 5.0)
	var sp := SpotLight3D.new(); sp.light_color = CYAN; sp.light_energy = 3.0 * GLOW_K; sp.spot_range = 12.0; sp.spot_angle = 55.0; sp.position = Vector3(X0 - 0.2, DECK_Y - 0.3, -7.4); sp.rotation_degrees = Vector3(-80, 0, 0); sp.light_volumetric_fog_energy = 0.3; root.add_child(sp)
	# the robot arm on the floor under the deck edge: base, turret, two links, a wrist and a gripper, in muted industrial yellow
	var ax := 24.9; var az := 3.2   # world (21.2, -10.0): east of the plant plot
	var arm = w._flat(Color(0.78, 0.6, 0.16), 0.3, 0.45)
	w._cyl(0.45, 0.25, Vector3(ax, 0.12, az), dark, root)
	w._cyl(0.32, 0.5, Vector3(ax, 0.5, az), arm, root)
	var j1 := Vector3(ax, 0.85, az); var j2 := j1 + Vector3(-0.5, 1.3, 0.3); var j3 := j2 + Vector3(-1.0, -0.35, 0.2)
	w._sph(0.2, j1, dark, root); w._seg(j1, j2, 0.16, arm, root); w._sph(0.16, j2, dark, root); w._seg(j2, j3, 0.11, arm, root); w._sph(0.1, j3, dark, root)
	for d in [-0.07, 0.07]: w._seg(j3, j3 + Vector3(-0.08, -0.22, d), 0.02, w.M.steel_dull, root)
	# cable trays from the lab along the glass wall toward the plant (local z = world x), with bundled cables and roof hangers
	var ty := DECK_Y + 4.0; var tz0 := Z0; var tz1 := -32.0; var tx := X1 - 0.5
	w._box(Vector3(0.6, 0.08, tz0 - tz1), Vector3(tx, ty, (tz0 + tz1) * 0.5), steel, root)
	for j in 4:
		var col: Color = [Color(0.05, 0.05, 0.05), Color(0.08, 0.28, 0.5), Color(0.5, 0.1, 0.08), Color(0.06, 0.06, 0.06)][j]
		w._seg(Vector3(tx - 0.2 + j * 0.13, ty + 0.07, tz0), Vector3(tx - 0.2 + j * 0.13, ty + 0.07, tz1), 0.035, w._flat(col, 0.0, 0.6), root)
	for i in 6: w._seg(Vector3(tx, ty, tz0 - 1.5 - i * 3.5), Vector3(tx, ty + 5.5, tz0 - 1.5 - i * 3.5), 0.02, steel, root)   # hangers to the roof
	w._seg(Vector3(tx, ty, tz0), Vector3(tx, DECK_Y + 3.6, tz0 + 0.6), 0.05, dark, root)   # into the cabin roof

static func _glow(w, c: Color, e: float) -> StandardMaterial3D:
	return w._flat(c, 0.0, 0.4, c, e * GLOW_K)

static func _light(root: Node3D, p: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e * GLOW_K; l.omni_range = r; l.position = p; l.light_specular = 0.3; l.shadow_enabled = false; root.add_child(l)

static var _spin: GDScript
static func _spin_script() -> GDScript:
	if _spin == null:
		_spin = GDScript.new()
		_spin.source_code = "extends Node3D\nvar rate := 0.5\nfunc set_rate(r: float) -> void: rate = r\nfunc _process(dt: float) -> void: rotation.y += rate * dt; rotation.x = 0.35\n"
		_spin.reload()
	return _spin
