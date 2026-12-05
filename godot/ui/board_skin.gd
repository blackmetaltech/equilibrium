class_name BoardSkin
extends RefCounted
## 0.14 look 3 (AUDIT, three fixes, 3): the worksheets of chapters 8-10 and the Career are the things a plant uses for that work, not panels of glass over
## the hall: the HAZOP and the turnaround plan on whiteboards, the start-up cards pinned on cork, the permit and the logsheet on clipboards, the Career's
## papers in a folder on the manager's desk, and the loop panel of chapter 8 in a chart recorder's case.
## paint(ci, kind) draws the object under the board's content (shadow, frame, surface, clip, marker tray); content_sb(kind) keeps the content off the frame.
## Every texture is made here from noise: no image files.

const SHADOW := 7.0

static func _k() -> float: return 0.6 if CbLayout.phone else 1.0   ## a phone sheet keeps a thinner frame

## Room the object takes round the content: [left, top, right, bottom].
static func margins(kind: String) -> Array:
	var k := _k()
	match kind:
		"whiteboard": return [22.0 * k, 20.0 * k, 22.0 * k + SHADOW, 40.0 * k + SHADOW]
		"cork": return [24.0 * k, 22.0 * k, 24.0 * k + SHADOW, 22.0 * k + SHADOW]
		"clipboard", "logsheet": return [26.0 * k, 54.0 * k, 26.0 * k + SHADOW, 22.0 * k + SHADOW]
		"desk": return [16.0 * k, 24.0 * k, 16.0 * k + SHADOW, 16.0 * k + SHADOW]
	return [8.0, 8.0, 8.0, 8.0]

static func content_sb(kind: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.draw_center = false; sb.set_border_width_all(0)
	var m := margins(kind)
	sb.content_margin_left = m[0]; sb.content_margin_top = m[1]; sb.content_margin_right = m[2]; sb.content_margin_bottom = m[3]
	return sb

## The colour for text that stands straight on the object's surface (not on a card or a paper on it).
static func ink(kind: String) -> Color:
	match kind:
		"cork": return Color("#FFF3D6")
		"whiteboard": return Color("#1F3B66")
	return Color("#3A3328")

# ---- painting ------------------------------------------------------------------------------------------------------------------------------------
static func paint(ci: CanvasItem, kind: String, size: Vector2) -> void:
	var r := Rect2(Vector2.ZERO, size - Vector2(SHADOW, SHADOW))
	if r.size.x < 40.0 or r.size.y < 40.0: return
	_shadow(ci, r, 4.0 if kind != "desk" else 6.0)
	match kind:
		"whiteboard": _whiteboard(ci, r)
		"cork": _cork(ci, r)
		"clipboard": _clipboard(ci, r, false)
		"logsheet": _clipboard(ci, r, true)
		"desk": _desk(ci, r)

## A soft drop shadow down and to the right: the object lies over the hall, lit from the upper left.
static func _shadow(ci: CanvasItem, r: Rect2, rad: float) -> void:
	for i in 4:
		var g := float(i) * 1.6
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0, 0, 0, 0.13); sb.set_corner_radius_all(int(rad + g))
		sb.draw(ci.get_canvas_item(), Rect2(r.position + Vector2(SHADOW * 0.55 - g * 0.3, SHADOW * 0.8 - g * 0.3), r.size + Vector2(g * 0.6, g * 0.6) - Vector2(i, i)))

static func _rbox(ci: CanvasItem, r: Rect2, col: Color, rad := 3, edge := Color(0, 0, 0, 0), bw := 0) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.set_corner_radius_all(rad); sb.anti_aliasing = true
	if bw > 0: sb.border_color = edge; sb.set_border_width_all(bw)
	sb.draw(ci.get_canvas_item(), r)

## A rectangle shaded by four corner colours (top-left, top-right, bottom-right, bottom-left).
static func _grad(ci: CanvasItem, r: Rect2, tl: Color, tr: Color, br: Color, bl: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([tl, tr, br, bl]))

## Light from the upper left over a surface: a soft lift there, a slight fall-off to the lower right.
static func _light(ci: CanvasItem, r: Rect2, a := 0.10) -> void:
	_grad(ci, r, Color(1, 1, 1, a), Color(1, 1, 1, a * 0.3), Color(0, 0, 0, a * 0.8), Color(0, 0, 0, a * 0.2))

static func _screw(ci: CanvasItem, p: Vector2, rad := 4.0) -> void:
	ci.draw_circle(p + Vector2(0.6, 0.8), rad, Color(0, 0, 0, 0.35))
	ci.draw_circle(p, rad, Color("#9DA3A6")); ci.draw_circle(p - Vector2(rad * 0.25, rad * 0.25), rad * 0.6, Color("#C9CED0"))
	ci.draw_line(p + Vector2(-rad * 0.7, rad * 0.35), p + Vector2(rad * 0.7, -rad * 0.35), Color("#4A4F52"), 1.4)

## Whiteboard: white enamel in a brushed aluminium frame with grey corner caps, faint ghosts of old marker, and a tray of markers along the foot.
static func _whiteboard(ci: CanvasItem, r: Rect2) -> void:
	var k := _k(); var f := 12.0 * k; var tray := 20.0 * k
	var body := Rect2(r.position, Vector2(r.size.x, r.size.y - tray * 0.4))
	_rbox(ci, body, Color("#A7ADB1"), 3)
	_grad(ci, body.grow(-1), Color("#D9DEE0"), Color("#B7BDC0"), Color("#8E9498"), Color("#A9AFB2"))
	var s := Rect2(r.position + Vector2(f, f), Vector2(r.size.x - 2.0 * f, r.size.y - 2.0 * f - tray))
	ci.draw_rect(s.grow(1.5), Color("#6E7478"))
	ci.draw_rect(s, Color("#F5F6F3"))
	_grad(ci, s, Color(1, 1, 1, 0.0), Color(0.86, 0.89, 0.92, 0.35), Color(0.80, 0.83, 0.86, 0.45), Color(1, 1, 1, 0.0))
	# a sheen band across the enamel, from the hall's high windows
	var a := s.position + Vector2(s.size.x * 0.48, 0); var b := s.position + Vector2(s.size.x * 0.70, 0)
	ci.draw_polygon(PackedVector2Array([a, b, b + Vector2(-s.size.x * 0.30, s.size.y), a + Vector2(-s.size.x * 0.30, s.size.y)]), PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0)]))
	# ghosts of last week's marker, wiped but not quite gone
	var rng := RandomNumberGenerator.new(); rng.seed = 29
	for i in 7:
		var p0 := s.position + Vector2(rng.randf_range(0.05, 0.85) * s.size.x, rng.randf_range(0.08, 0.92) * s.size.y)
		var pts := PackedVector2Array()
		var ln := rng.randf_range(60.0, 180.0)
		for j in 9: pts.append(p0 + Vector2(ln * float(j) / 8.0, sin(float(j) * 0.9 + float(i)) * rng.randf_range(2.0, 7.0)))
		ci.draw_polyline(pts, Color(0.35, 0.42, 0.55, 0.05), rng.randf_range(4.0, 9.0), true)
	ci.draw_line(s.position, Vector2(s.end.x, s.position.y), Color(0, 0, 0, 0.18), 2.0)   # the frame's lip shades the top edge
	for c in [r.position, Vector2(r.end.x - f * 1.2, r.position.y), Vector2(r.position.x, r.end.y - tray - f * 1.2), Vector2(r.end.x - f * 1.2, r.end.y - tray - f * 1.2)]:
		_rbox(ci, Rect2(c, Vector2(f * 1.2, f * 1.2)), Color("#3B4044"), 3)
	# the marker tray and three markers on it
	var t := Rect2(Vector2(r.position.x + f * 0.4, r.end.y - tray - f * 0.2), Vector2(r.size.x - f * 0.8, tray + f * 0.2))
	_rbox(ci, t, Color("#8C9296"), 2)
	_grad(ci, t.grow(-1), Color("#C8CDD0"), Color("#B0B6B9"), Color("#6D7377"), Color("#7C8286"))
	var mx := t.position.x + t.size.x * 0.12
	for col in [Color("#1F3B66"), Color("#B3262E"), Color("#1B1D1F")]:
		var mr := Rect2(Vector2(mx, t.position.y + t.size.y * 0.12), Vector2(72.0 * k, t.size.y * 0.62))
		_rbox(ci, mr, Color("#ECEDEA"), int(mr.size.y * 0.5))
		_rbox(ci, Rect2(mr.position + Vector2(mr.size.x - 18.0 * k, 0), Vector2(18.0 * k, mr.size.y)), col, int(mr.size.y * 0.5))
		ci.draw_line(mr.position + Vector2(4, 2), mr.position + Vector2(mr.size.x - 20.0 * k, 2), Color(1, 1, 1, 0.6), 1.0)
		mx += 84.0 * k
	ci.draw_rect(Rect2(t.position.x + t.size.x * 0.7, t.position.y + t.size.y * 0.25, 46.0 * k, t.size.y * 0.5), Color("#2C2F33"))   # the eraser
	ci.draw_rect(Rect2(t.position.x + t.size.x * 0.7, t.position.y + t.size.y * 0.25, 46.0 * k, t.size.y * 0.18), Color("#5B4A3A"))

## Cork board: pressed cork in an oak frame.
static func _cork(ci: CanvasItem, r: Rect2) -> void:
	var k := _k(); var f := 14.0 * k
	_frame_wood(ci, r, f, Color("#7A5531"), Color("#4E3420"))
	var s := r.grow(-f)
	ci.draw_texture_rect(cork_tex(), s, true)
	_light(ci, s, 0.12)
	ci.draw_line(s.position, Vector2(s.end.x, s.position.y), Color(0, 0, 0, 0.35), 3.0)
	ci.draw_line(s.position, Vector2(s.position.x, s.end.y), Color(0, 0, 0, 0.25), 3.0)

## Clipboard: a hardboard board, a sheet of paper under a steel clip. A logsheet is ruled with a red margin.
static func _clipboard(ci: CanvasItem, r: Rect2, ruled: bool) -> void:
	var k := _k()
	_rbox(ci, r, Color("#6B4325"), int(10 * k))
	ci.draw_texture_rect(board_tex(), r.grow(-3), true)
	_light(ci, r.grow(-3), 0.12)
	var p := Rect2(r.position + Vector2(13.0 * k, 26.0 * k), r.size - Vector2(26.0 * k, 26.0 * k + 12.0 * k))
	ci.draw_rect(Rect2(p.position + Vector2(2, 3), p.size), Color(0, 0, 0, 0.30))
	ci.draw_texture_rect(paper_tex(), p, true)
	_grad(ci, p, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.0), Color(0, 0, 0, 0.07), Color(0, 0, 0, 0.02))
	if ruled:
		var y := p.position.y + 52.0 * k
		while y < p.end.y - 6.0:
			ci.draw_line(Vector2(p.position.x + 4, y), Vector2(p.end.x - 4, y), Color(0.55, 0.68, 0.82, 0.45), 1.0); y += 24.0
		ci.draw_line(Vector2(p.position.x + 10.0 * k, p.position.y), Vector2(p.position.x + 10.0 * k, p.end.y), Color(0.85, 0.45, 0.45, 0.7), 1.5)
	# the clip: a steel plate over the top of the sheet, its lever ring and two rivets
	var cw := minf(190.0 * k, r.size.x * 0.45); var cx := r.position.x + r.size.x * 0.5
	var ring := Rect2(Vector2(cx - cw * 0.28, r.position.y + 2.0 * k), Vector2(cw * 0.56, 22.0 * k))
	_rbox(ci, ring, Color("#5E6467"), int(10 * k)); _rbox(ci, ring.grow(-4.0 * k), Color("#6B4325"), int(7 * k))
	var plate := Rect2(Vector2(cx - cw * 0.5, r.position.y + 12.0 * k), Vector2(cw, 34.0 * k))
	_rbox(ci, Rect2(plate.position + Vector2(2, 3), plate.size), Color(0, 0, 0, 0.35), int(6 * k))
	_rbox(ci, plate, Color("#9AA1A5"), int(6 * k))
	_grad(ci, plate.grow(-2), Color("#E9EDEF"), Color("#C4CACD"), Color("#7E8588"), Color("#A3AAAD"))
	ci.draw_line(plate.position + Vector2(8, plate.size.y * 0.62), Vector2(plate.end.x - 8, plate.position.y + plate.size.y * 0.62), Color(0, 0, 0, 0.25), 1.5)
	for sx in [-0.36, 0.36]: _screw(ci, Vector2(cx + cw * sx, plate.position.y + plate.size.y * 0.35), 3.5 * k)

## The manager's desk: a walnut top, an open buff folder on it with a tab; the Career's papers lie in the folder.
static func _desk(ci: CanvasItem, r: Rect2) -> void:
	var k := _k()
	_rbox(ci, r, Color("#3A2416"), 4)
	ci.draw_texture_rect(wood_tex(true), r.grow(-1), true)
	_light(ci, r, 0.16)
	var fo := r.grow(-9.0 * k); fo.position.y += 6.0 * k; fo.size.y -= 6.0 * k
	var tab := Rect2(Vector2(fo.position.x + fo.size.x * 0.62, fo.position.y - 10.0 * k), Vector2(fo.size.x * 0.24, 16.0 * k))
	_rbox(ci, Rect2(tab.position + Vector2(2, 2), tab.size), Color(0, 0, 0, 0.3), int(4 * k)); _rbox(ci, tab, Color("#CDB582"), int(4 * k))
	_rbox(ci, Rect2(fo.position + Vector2(3, 4), fo.size), Color(0, 0, 0, 0.35), 3)
	_rbox(ci, fo, Color("#D8C394"), 3)
	_grad(ci, fo, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.02), Color(0.35, 0.25, 0.1, 0.12), Color(0.35, 0.25, 0.1, 0.04))
	ci.draw_line(fo.position + Vector2(6, 6), Vector2(fo.end.x - 6, fo.position.y + 6), Color(0.45, 0.35, 0.18, 0.35), 1.0)   # the folder's crease

static func _frame_wood(ci: CanvasItem, r: Rect2, f: float, lit: Color, dark: Color) -> void:
	_rbox(ci, r, dark, 3)
	ci.draw_texture_rect(wood_tex(false), Rect2(r.position, Vector2(r.size.x, f)), true)
	ci.draw_texture_rect(wood_tex(false), Rect2(Vector2(r.position.x, r.end.y - f), Vector2(r.size.x, f)), true)
	ci.draw_texture_rect(wood_tex(true), Rect2(r.position + Vector2(0, f), Vector2(f, r.size.y - 2.0 * f)), true)
	ci.draw_texture_rect(wood_tex(true), Rect2(Vector2(r.end.x - f, r.position.y + f), Vector2(f, r.size.y - 2.0 * f)), true)
	ci.draw_line(r.position + Vector2(1, 1), Vector2(r.end.x - 1, r.position.y + 1), Color(lit, 0.8).lightened(0.3), 1.5)
	ci.draw_line(r.position + Vector2(1, 1), Vector2(r.position.x + 1, r.end.y - 1), Color(lit, 0.6).lightened(0.2), 1.5)
	ci.draw_line(Vector2(r.position.x, r.end.y - 1), r.end - Vector2(0, 1), Color(0, 0, 0, 0.5), 2.0)
	ci.draw_line(Vector2(r.end.x - 1, r.position.y), r.end - Vector2(1, 0), Color(0, 0, 0, 0.5), 2.0)

## The chart recorder's case for chapter 8's loop panel: dark enamelled steel, a bevelled bezel and four screws. The panel's glass is its window.
static func paint_case(ci: CanvasItem, size: Vector2, rim: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	_rbox(ci, Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.4), 6)
	_rbox(ci, r, Color("#4E5450"), 6)
	_grad(ci, r.grow(-1), Color("#A3A99F"), Color("#8A9088"), Color("#5E645E"), Color("#7A8079"))   # instrument-grey enamel, lit from the upper left
	ci.draw_texture_rect(paper_tex(), r.grow(-3), true, Color(1, 1, 1, 0.08))   # a little grain in the paint
	var w := r.grow(-rim + 2.0)
	_rbox(ci, w.grow(2.0), Color("#101413"), 3)
	ci.draw_rect(w, Color("#0E1A19"))   # behind the glass: the recorder's dark face
	ci.draw_line(r.position + Vector2(6, 1.5), Vector2(r.end.x - 6, r.position.y + 1.5), Color(1, 1, 1, 0.18), 1.5)
	for c in [Vector2(rim * 0.5, rim * 0.5), Vector2(r.end.x - rim * 0.5, rim * 0.5), Vector2(rim * 0.5, r.end.y - rim * 0.5), Vector2(r.end.x - rim * 0.5, r.end.y - rim * 0.5)]:
		_screw(ci, c, 3.6)

# ---- textures (from noise, made once) ------------------------------------------------------------------------------------------------------------
static var _tex := {}

static func cork_tex() -> Texture2D:
	if _tex.has("cork"): return _tex.cork
	var n := FastNoiseLite.new(); n.seed = 35; n.noise_type = FastNoiseLite.TYPE_SIMPLEX; n.frequency = 0.13; n.fractal_octaves = 2
	var img := n.get_seamless_image(128, 128)
	var out := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var c0 := Color("#5C3C21"); var c1 := Color("#86603A"); var c2 := Color("#A27A4C")
	for y in 128:
		for x in 128:
			var v := img.get_pixel(x, y).r
			out.set_pixel(x, y, c0.lerp(c1, smoothstep(0.15, 0.6, v)).lerp(c2, smoothstep(0.7, 0.9, v)))
	_tex.cork = ImageTexture.create_from_image(out); return _tex.cork

static func paper_tex() -> Texture2D:
	if _tex.has("paper"): return _tex.paper
	var n := FastNoiseLite.new(); n.seed = 36; n.noise_type = FastNoiseLite.TYPE_SIMPLEX; n.frequency = 0.5; n.fractal_octaves = 1
	var img := n.get_seamless_image(64, 64)
	var out := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var c0 := Color("#EDE7D6"); var c1 := Color("#F8F5EC")
	for y in 64:
		for x in 64: out.set_pixel(x, y, c0.lerp(c1, img.get_pixel(x, y).r))
	_tex.paper = ImageTexture.create_from_image(out); return _tex.paper

static func board_tex() -> Texture2D:   ## clipboard hardboard: fine dark brown fibre
	if _tex.has("board"): return _tex.board
	var n := FastNoiseLite.new(); n.seed = 37; n.noise_type = FastNoiseLite.TYPE_SIMPLEX; n.frequency = 0.35; n.fractal_octaves = 2
	var img := n.get_seamless_image(64, 64)
	var out := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var c0 := Color("#5E3A20"); var c1 := Color("#7A4E2C")
	for y in 64:
		for x in 64: out.set_pixel(x, y, c0.lerp(c1, img.get_pixel(x, y).r))
	_tex.board = ImageTexture.create_from_image(out); return _tex.board

## Walnut or oak grain: noise-warped rings, long along x (or along y when `vertical`).
static func wood_tex(vertical: bool) -> Texture2D:
	var key := "wood_v" if vertical else "wood_h"
	if _tex.has(key): return _tex[key]
	var n := FastNoiseLite.new(); n.seed = 38; n.noise_type = FastNoiseLite.TYPE_SIMPLEX; n.frequency = 0.02; n.fractal_octaves = 3
	var W := 256; var H := 64
	var out := Image.create(H if vertical else W, W if vertical else H, false, Image.FORMAT_RGB8)
	var c0 := Color("#4A2E1A"); var c1 := Color("#7B5132"); var c2 := Color("#956540")
	for y in H:
		for x in W:
			var warp := n.get_noise_2d(float(x) * 0.25, float(y) * 2.0) * 9.0
			var v := 0.5 + 0.5 * sin(float(y) * 0.55 + warp)
			var c := c0.lerp(c1, v).lerp(c2, maxf(0.0, n.get_noise_2d(float(x) * 3.0, float(y) * 6.0)) * 0.5)
			if vertical: out.set_pixel(y, x, c)
			else: out.set_pixel(x, y, c)
	_tex[key] = ImageTexture.create_from_image(out); return _tex[key]

# ---- pins ----------------------------------------------------------------------------------------------------------------------------------------
## A push pin through the top of a card on the cork (a Node2D, so the card's container leaves it where it is put).
static func pin(card: Control, col := Color("#C8323C")) -> void:
	if card == null: return
	var p := Pin.new(); p.col = col; p.name = "Pin"; card.add_child(p)
	var place := func(): if is_instance_valid(p): p.position = Vector2(11.0, card.size.y * 0.5) if card is Button else Vector2(card.size.x * 0.5, 6.0)
	card.resized.connect(place); place.call()

class Pin extends Node2D:
	var col := Color("#C8323C")
	func _draw() -> void:
		draw_circle(Vector2(1.5, 2.5), 5.5, Color(0, 0, 0, 0.35))
		draw_circle(Vector2.ZERO, 5.5, col.darkened(0.25))
		draw_circle(Vector2(-1.5, -1.5), 3.0, col.lightened(0.35))

## The recorder's case behind chapter 8's loop panel, in the level-view bay.
class Case extends Control:
	var rim := 12.0
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; name = "RecorderCase"; set_meta("no_glass", true)
	func _draw() -> void: BoardSkin.paint_case(self, size, rim)
