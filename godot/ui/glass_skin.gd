class_name GlassSkin
extends RefCounted
## 0.14 pass 2 (AUDIT step 1): the worksheets of chapters 8-10 and the Career, and the shared bottom HUD (strip chart, crew chips), were cream paper
## over the hall: the old look. Rather than repaint ~300 colours in a dozen widgets, one canvas shader turns a widget's paper into the lab's smoked glass:
## near-white neutral paper becomes dark translucent teal glass (lighter paper = lighter glass, so cards stay apart from their board), dark ink turns light,
## coloured ink keeps its hue and is lifted so it reads on the dark glass. Every descendant uses the host's material (use_parent_material), including
## children a widget adds later. The classic look (CB_LOOK2=0) never calls this.

const SHADER := """
shader_type canvas_item;
render_mode blend_mix;
uniform vec2 tint = vec2(-0.035, -0.012);   // Oklab a, b of the glass (teal)
uniform float glass_alpha = 0.84;
uniform float glass_l = 0.20;                     // Oklab L of plain paper turned glass
uniform float ink_min = 0.74;                     // coloured ink is lifted to at least this L

vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec3 to_srgb(vec3 c) { c = clamp(c, 0.0, 1.0); return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }
vec3 oklab(vec3 c) {
	c = to_lin(c);
	vec3 lms = vec3(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b,
		0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b,
		0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b);
	lms = pow(max(lms, vec3(0.0)), vec3(1.0 / 3.0));
	return vec3(0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
		1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
		0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
}
vec3 unlab(vec3 l) {
	vec3 lms = vec3(l.x + 0.3963377774 * l.y + 0.2158037573 * l.z, l.x - 0.1055613458 * l.y - 0.0638541728 * l.z, l.x - 0.0894841775 * l.y - 1.2914855480 * l.z);
	lms = lms * lms * lms;
	return to_srgb(vec3(4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
		-1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
		-0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076953078 * lms.z));
}
void fragment() {
	vec4 c = COLOR;
	vec3 l = oklab(c.rgb);
	float chroma = length(l.yz);
	float neutral = 1.0 - smoothstep(0.055, 0.11, chroma);
	float paper = neutral * smoothstep(0.76, 0.84, l.x);
	vec3 ink = vec3(min(1.08 - l.x * 0.68, 0.97), l.yz);        // dark ink -> light (1224: plain ink comes out near white, 0.90; it was 0.75, a mid grey that a phone could not read)
	vec3 col = vec3(max(l.x, ink_min), l.yz * 1.1);             // coloured ink: same hue, lifted
	vec3 glass = vec3(glass_l + (l.x - 0.92) * 1.3, tint);      // paper -> glass, lighter paper = lighter glass
	vec3 o = mix(mix(col, ink, neutral), glass, paper);
	COLOR = vec4(unlab(o), c.a * mix(1.0, glass_alpha, paper));
}
"""

static var _mat: ShaderMaterial
static var _mat_opaque: ShaderMaterial

## The same glass, nearly opaque: for cards that open over another panel's text (the briefing card, the result card, the year review): text must
## never show through text (pass 3 playtest, bug 70).
static func material_opaque() -> ShaderMaterial:
	if _mat_opaque == null:
		_mat_opaque = material().duplicate() as ShaderMaterial; _mat_opaque.set_shader_parameter("glass_alpha", 0.97)
	return _mat_opaque

static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new(); sh.code = SHADER
		_mat = ShaderMaterial.new(); _mat.shader = sh
	return _mat

## Skin `host` and everything under it, now and later. Safe to call twice.
static func apply(host: CanvasItem, opaque := false) -> void:
	if host == null or host.has_meta("glass_skin"): return
	host.set_meta("glass_skin", true)
	host.material = material_opaque() if opaque else material()
	_mark(host)
	if host.is_inside_tree(): _hook(host)
	else: host.tree_entered.connect(func(): _hook(host), CONNECT_ONE_SHOT)

static func _hook(host: CanvasItem) -> void:
	var tree := host.get_tree()
	var id := host.get_instance_id()
	var cb := func(n: Node) -> void:
		var h = instance_from_id(id)
		if h != null and n is CanvasItem and (h as Node).is_ancestor_of(n) and not _kept(n): (n as CanvasItem).use_parent_material = true
	tree.node_added.connect(cb)
	host.tree_exiting.connect(func(): if tree.node_added.is_connected(cb): tree.node_added.disconnect(cb), CONNECT_ONE_SHOT)

static func _mark(n: Node) -> void:
	for c in n.get_children():
		if _kept(c): continue
		if c is CanvasItem: (c as CanvasItem).use_parent_material = true
		_mark(c)

## A node marked "no_glass" (and what is under it) keeps its own colours: the dark label tapes stay dark with light text (bug 44: the shader turned them light).
static func _kept(n: Node) -> bool:
	var p := n
	for i in 3:
		if p == null: return false
		if p.has_meta("no_glass"): return true
		p = p.get_parent()
	return false

static func on() -> bool: return OS.get_environment("CB_LOOK2") != "0"
