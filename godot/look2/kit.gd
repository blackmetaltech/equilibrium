class_name Kit
extends RefCounted
## CC0 props and PBR materials for the new look (docs/ASSETS.md lists every file, its source and licence).
## Kit.prop("barrel_03", 0.88) instances a Poly Haven model scaled so its height is 0.88 m, standing on y = 0 at its centre.
## The low tier (compatibility renderer) gets the same models; they are small (1k textures).
const MODELS := "res://look2/assets/models/"
const TEX := "res://look2/assets/tex/"
static var _cache := {}

## The model's whole bounding box in its own space (all meshes, with their node transforms).
static func _aabb(n: Node, xf := Transform3D.IDENTITY) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = t * (n as MeshInstance3D).mesh.get_aabb(); first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size == Vector3.ZERO: continue
		if first: out = b; first = false
		else: out = out.merge(b)
	return out

## A prop of `height` metres (0 = native size), its base on the floor at `pos`, turned `yaw` radians. Null if the model is missing.
static func prop(name: String, parent: Node, pos: Vector3, height := 0.0, yaw := 0.0) -> Node3D:
	var ps: PackedScene = _cache.get(name, null)
	if ps == null:
		var path := MODELS + name + "/" + name + "_1k.gltf"
		if not ResourceLoader.exists(path): push_warning("Kit: no model " + path); return null
		ps = load(path) as PackedScene
		_cache[name] = ps
	var inner := ps.instantiate() as Node3D
	var holder := Node3D.new(); holder.name = name
	holder.add_child(inner)
	var bb := _aabb(inner)
	var k := 1.0
	if height > 0.0 and bb.size.y > 1e-4: k = height / bb.size.y
	inner.scale = Vector3.ONE * k
	var c := bb.get_center()
	inner.position = Vector3(-c.x * k, -bb.position.y * k, -c.z * k)   # base on y = 0, centred in x and z
	holder.position = pos; holder.rotation.y = yaw
	parent.add_child(holder)
	return holder

static func _tex(n: String) -> Texture2D: return load(TEX + n + ".jpg") as Texture2D

## A PBR material from an ambientCG set saved as <name>_color/_normalgl/_roughness.jpg; triplanar so it needs no UVs.
static func pbr(name: String, uv := 1.0, tint := Color.WHITE, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(name + "_color"); m.albedo_color = tint
	m.normal_enabled = true; m.normal_texture = _tex(name + "_normalgl")
	m.roughness_texture = _tex(name + "_roughness"); m.roughness = 1.0
	m.metallic = metal
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# ---- the plant hardware (tools/forge/plant_kit.py, made for EQUILIBRIUM) -------------------------------------------------------------------------
## One mesh per part (flange, gate_valve, control_valve, pump, compressor, gas_cylinder, cylinder_rack, transmitter, dial_gauge, manway, pipe_shoe).
const KIT := "res://look2/assets/kit/"
static var _parts := {}
static var _kmats := {}
static func part_mesh(id: String) -> Mesh:
	if _parts.has(id): return _parts[id]
	var m: Mesh = null; var ps = load(KIT + id + ".glb") if ResourceLoader.exists(KIT + id + ".glb") else null
	if ps is PackedScene:
		var n := (ps as PackedScene).instantiate()
		for c in ([n] + n.find_children("*", "MeshInstance3D", true, false)): if c is MeshInstance3D: m = (c as MeshInstance3D).mesh
		n.free()
	_parts[id] = m; return m

static func _pm(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough; return m

## The surfaces every part shares; `paint` is the caller's.
static func part_mat(n: String) -> Material:
	if _kmats.is_empty():
		var dial := ShaderMaterial.new(); dial.shader = load("res://look2/shaders/dial_face.gdshader")
		_kmats = {"steel": _pm(Color(0.50, 0.52, 0.54), 0.85, 0.44), "bright": _pm(Color(0.76, 0.77, 0.78), 1.0, 0.24), "dark": _pm(Color(0.055, 0.06, 0.065), 0.25, 0.5), "brass": _pm(Color(0.74, 0.54, 0.24), 1.0, 0.3),
			"yellow": _pm(Color(0.78, 0.55, 0.07), 0.0, 0.45), "glass": _pm(Color(0.55, 0.68, 0.72), 0.1, 0.06), "dial": dial, "concrete": _pm(Color(0.40, 0.39, 0.37), 0.0, 0.92)}
	return _kmats.get(n)

static func part(id: String, parent: Node, xf: Transform3D, paint: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = part_mesh(id); mi.name = id; mi.transform = xf; parent.add_child(mi)
	if mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i); var n := str(src.resource_name) if src != null else ""
			mi.set_surface_override_material(i, paint if n == "paint" else part_mat(n))
	return mi

## A frame whose X runs along `d` and whose Y is as near to `up` as it can be, scaled by k.
static func along(p: Vector3, d: Vector3, k := 1.0, up := Vector3.UP) -> Transform3D:
	var x := d.normalized(); var u := up if absf(x.dot(up)) < 0.98 else Vector3(0, 0, 1)
	var z := x.cross(u).normalized(); var y := z.cross(x).normalized()
	return Transform3D(Basis(x * k, y * k, z * k), p)

## A pipe bend: a quarter torus from direction `a` to direction `b` about the corner `c`, centreline radius R, pipe radius r.
static func bend(c: Vector3, a: Vector3, b: Vector3, R: float, r: float, seg := 20) -> ArrayMesh:
	var ang := a.angle_to(b); var t := R * tan(ang * 0.5); var p0 := c - a * t; var ax := a.cross(b).normalized(); var ctr := p0 + ax.cross(a) * R
	var n := maxi(4, int(rad_to_deg(ang) / 9.0)); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		var q := Basis(ax, ang * float(i) / float(n)); var o := q * (p0 - ctr); var u := o.normalized()
		for k in seg + 1:
			var th := TAU * float(k) / float(seg); var nn := u * cos(th) + ax * sin(th); st.set_normal(nn); st.set_uv(Vector2(float(k) / seg, float(i) / n)); st.add_vertex(ctr + o + nn * r)
	for i in n:
		for k in seg:
			var e := i * (seg + 1) + k; for x in [e, e + 1, e + seg + 1, e + 1, e + seg + 2, e + seg + 1]: st.add_index(x)
	return st.commit()

