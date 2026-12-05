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
	var cam := vp.get_camera_3d()
	var k := 1.0   # hall look 3: the holo-table's perspective lens ("tag_ortho_design") draws a fixed-size tag at ps x h / (2 tan(fov/2)), not ps x h / 2: its tags keep their design size
	if cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE and cam.has_meta("tag_ortho_design"): k = tan(deg_to_rad(cam.fov) * 0.5)
	for n in tree.get_nodes_in_group(GROUP):
		var lb := n as Label3D
		if lb == null or not lb.has_meta("ps0"): continue
		var want := maxf(float(lb.get_meta("ps0")) * k, MIN_PX * k / (float(lb.font_size) * h * 0.5))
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

## Does the segment a-b cross the rectangle r (Liang-Barsky)?
static func seg_hits(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b): return true
	var t0 := 0.0; var t1 := 1.0; var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
	for k in 4:
		if absf(p[k]) < 1e-9:
			if q[k] < 0.0: return false
		else:
			var t: float = q[k] / p[k]
			if p[k] < 0.0: t0 = maxf(t0, t)
			else: t1 = minf(t1, t)
			if t0 > t1: return false
	return true

## Round 4 (BUG 22): tags are fixed-size, so whether two overlap depends on the camera. Every visible tag keeps its own spot unless it would sit on a tag placed
## before it (older tags win); it then slides up or down by whole tag heights to the nearest free spot. Runs only when the camera, the window or the visible set changed.
## Bugs 55 and 36: `avoid` is the plant's pipes as screen segments [[a, b], ...]; a tag does not stay over a pipe either, and looks sideways as well as up and down.
static func declutter(tree: SceneTree, vp: Viewport, avoid: Array = []) -> void:
	var cam := vp.get_camera_3d()
	if cam == null: return
	var tags: Array = []
	for n in tree.get_nodes_in_group(GROUP):
		var lb := n as Label3D
		if lb != null and lb.has_meta("ps0") and lb.is_visible_in_tree() and not cam.is_position_behind(lb.global_position): tags.append(lb)
	tags.sort_custom(func(a: Label3D, b: Label3D) -> bool: return a.get_instance_id() < b.get_instance_id())
	var sig := "%s|%s|%d" % [str(cam.global_transform), str(vp.get_visible_rect().size), tags.size()]
	for lb in tags: sig += "|%d:%.4f" % [lb.get_instance_id() & 0xffff, lb.pixel_size]
	var asum := 0.0
	for sg in avoid: asum += (sg[0] as Vector2).x + (sg[1] as Vector2).y
	sig += "|%d:%.1f" % [avoid.size(), asum]
	if sig == _sig: return
	_sig = sig
	var placed: Array = []
	for lb in tags:
		lb.offset = Vector2.ZERO
		var s := px_scale(lb, cam, vp)
		var r := screen_rect(lb, cam, vp)
		var step := r.size.y
		# candidate shifts in screen pixels: nearest first (up before down, the old rule), then sideways by thirds of the tag's width
		var cands: Array = [Vector2.ZERO]
		for k in range(1, 13): cands.append(Vector2(0, -(float((k + 1) / 2) * step * (1.0 if k % 2 == 1 else -1.0))))
		if not avoid.is_empty():
			for ix in range(-3, 4):
				for iy in range(-5, 6):
					if ix != 0: cands.append(Vector2(float(ix) * r.size.x * 0.34, -float(iy) * step * 0.8))
			cands.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
		var pick := Vector2.ZERO; var found := false
		for c in cands:
			var cand := Rect2(r.position + Vector2(c.x, c.y), r.size)
			var hit := false
			for p in placed: if cand.intersects(p): hit = true; break
			if not hit: for sg in avoid: if seg_hits(sg[0], sg[1], cand): hit = true; break
			if not hit: pick = c; found = true; break
		if not found and not avoid.is_empty():   # a port in a dense run of pipes (L28 on the holo-table's lens): look further out, nearest first, past only the pipes near the tag
			var far := _far_spot(r, step, placed, avoid)
			if far.x < INF: pick = far; found = true
		if not found:   # no clear spot: keep the old rule (clear of other tags), pipes or not
			pick = Vector2.ZERO
			for k in 13:
				var dy0 := 0.0 if k == 0 else (float((k + 1) / 2) * step * (1.0 if k % 2 == 1 else -1.0))
				var cand0 := Rect2(r.position + Vector2(0, -dy0), r.size)
				var hit0 := false
				for p in placed: if cand0.intersects(p): hit0 = true; break
				pick = Vector2(0, -dy0)
				if not hit0: break
		# `pick` is a shift of the rect on screen (y down); the label's offset is in font units, y up
		if pick != Vector2.ZERO and s > 0.0: lb.offset = Vector2(pick.x / s, -pick.y / s)
		placed.append(screen_rect(lb, cam, vp))

## The nearest shift past the near ring (up to two tag widths sideways, eight steps up or down) where the tag `r` is clear of `placed` and of the pipes
## `avoid`; (INF, INF) when there is none. Only segments that reach the searched area are tested, so a plant with a thousand pipe segments stays cheap.
static func _far_spot(r: Rect2, step: float, placed: Array, avoid: Array) -> Vector2:
	var wx := r.size.x * 0.34; var wy := step * 0.8
	var area := r.grow_individual(6.0 * wx, 8.0 * wy, 6.0 * wx, 8.0 * wy)
	var near: Array = []
	for sg in avoid: if seg_hits(sg[0], sg[1], area): near.append(sg)
	var cands: Array = []
	for ix in range(-6, 7):
		for iy in range(-8, 9):
			if absi(ix) > 3 or absi(iy) > 5: cands.append(Vector2(float(ix) * wx, -float(iy) * wy))
	cands.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	for c in cands:
		var cand := Rect2(r.position + c, r.size)
		var hit := false
		for p in placed: if cand.intersects(p): hit = true; break
		if not hit: for sg in near: if seg_hits(sg[0], sg[1], cand): hit = true; break
		if not hit: return c
	return Vector2(INF, INF)
