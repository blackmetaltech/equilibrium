class_name Tag3D
extends RefCounted
## F32 (0.9 readability): every name tag, nozzle cap and species tag standing on the plant (a Label3D with fixed_size, so its pixel_size is a fraction of HALF the
## window height) is at least MIN_PX on screen at any window size, and wears a heavy, opaque dark outline (the plate) so it reads against the grey deck, the
## beige pad and the sea. `setup` registers the label; PlantWorld calls `refit` every frame (a window resize or a Settings > text size change needs no rebuild).
const MIN_PX := 17.0          ## em size on screen; the 16 px floor with a pixel of margin
const OUTLINE := Color(0.04, 0.06, 0.07, 1.0)
const GROUP := "eq_tag3d"

## On-screen em size of a fixed-size label in the window `vp` (window pixels: the 3D view is not scaled by the UI scale).
static func window_h(vp: Viewport) -> float:
	return vp.get_visible_rect().size.y * vp.get_final_transform().get_scale().y

static func screen_px(lb: Label3D, vp: Viewport) -> float:
	return float(lb.font_size) * lb.pixel_size * window_h(vp) * 0.5

## Register a label made by the caller (its font_size and pixel_size are the design size, used when the window is big enough); heavier outline = the plate.
static func setup(lb: Label3D) -> Label3D:
	lb.set_meta("ps0", lb.pixel_size)
	lb.outline_size = maxi(lb.outline_size, 14)
	lb.outline_modulate = OUTLINE
	lb.add_to_group(GROUP)
	return lb

static func refit(tree: SceneTree, vp: Viewport) -> void:
	var h := window_h(vp)
	if h < 1.0: return
	for n in tree.get_nodes_in_group(GROUP):
		var lb := n as Label3D
		if lb == null or not lb.has_meta("ps0"): continue
		var want := maxf(float(lb.get_meta("ps0")), MIN_PX / (float(lb.font_size) * h * 0.5))
		if absf(lb.pixel_size - want) > 1e-6: lb.pixel_size = want

## Screen pixels per font pixel of a fixed-size label under this camera (the layout_flow measure: perspective follows the fov, orthographic is half the window height).
static func px_scale(lb: Label3D, cam: Camera3D, vp: Viewport) -> float:
	var h := window_h(vp)
	if cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE: return lb.pixel_size * h / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	return lb.pixel_size * h * 0.5

## The tag's rectangle on screen (window pixels), with its offset applied: what a reader sees, plus a 3 px margin for the outline.
static func screen_rect(lb: Label3D, cam: Camera3D, vp: Viewport) -> Rect2:
	var s := px_scale(lb, cam, vp)
	var f: Font = lb.font if lb.font != null else ThemeDB.fallback_font
	var sz := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.font_size) * s
	var c := cam.unproject_position(lb.global_position) + Vector2(lb.offset.x, -lb.offset.y) * s
	return Rect2(c - sz * 0.5, sz).grow(3.0)

static var _sig := ""

## Round 4 (BUG 22): tags are fixed-size, so whether two overlap depends on the camera. Every visible tag keeps its own spot unless it would sit on a tag placed
## before it (older tags win); it then slides up or down by whole tag heights to the nearest free spot. Runs only when the camera, the window or the visible set changed.
static func declutter(tree: SceneTree, vp: Viewport) -> void:
	var cam := vp.get_camera_3d()
	if cam == null: return
	var tags: Array = []
	for n in tree.get_nodes_in_group(GROUP):
		var lb := n as Label3D
		if lb != null and lb.has_meta("ps0") and lb.is_visible_in_tree() and not cam.is_position_behind(lb.global_position): tags.append(lb)
	tags.sort_custom(func(a: Label3D, b: Label3D) -> bool: return a.get_instance_id() < b.get_instance_id())
	var sig := "%s|%s|%d" % [str(cam.global_transform), str(vp.get_visible_rect().size), tags.size()]
	for lb in tags: sig += "|%d:%.4f" % [lb.get_instance_id() & 0xffff, lb.pixel_size]
	if sig == _sig: return
	_sig = sig
	var placed: Array = []
	for lb in tags:
		lb.offset = Vector2.ZERO
		var s := px_scale(lb, cam, vp)
		var r := screen_rect(lb, cam, vp)
		var step := r.size.y
		var dy := 0.0
		for k in 13:
			dy = 0.0 if k == 0 else (float((k + 1) / 2) * step * (1.0 if k % 2 == 1 else -1.0))   # 0, up 1, down 1, up 2, down 2 ...
			var cand := Rect2(r.position + Vector2(0, -dy), r.size)
			var hit := false
			for p in placed: if cand.intersects(p): hit = true; break
			if not hit: break
		if dy != 0.0 and s > 0.0: lb.offset = Vector2(0, dy / s)
		placed.append(screen_rect(lb, cam, vp))
