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
