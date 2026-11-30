class_name PrimerPic
extends Control
## The picture of a concept card: one of four scenes drawn from the engine's demo answer (src/engine/primers/demos.ts), never from typed numbers.
##   dots    boxes of molecules (one dot per stated amount, species colours from EqTheme.SPECIES), an arrow between them, a mass note under each
##   bars    stacked columns by species; the total above each in its quantity's colour
##   xy      a chart: axes with ticks, series in their quantity's colour (dashed = the other choices), operating points, shaded bands
##   ladder  energy levels with the heat of each step as an arrow
## One colour per quantity (Q), the same on every card and in the readouts: amount sky, mass brass, temperature coral, heat pink, pressure lavender,
## conversion and the equilibrium ceiling teal (the game's equilibrium colour). Every label is placed so it does not overlap another (label_rects()).

const Q := {"amount": Color("#7FD4FF"), "mass": Color("#E0B05C"), "temp": Color("#FF8A65"), "heat": Color("#FF6FB5"), "pressure": Color("#B9A6FF"), "eq": Color("#3FE0CF")}
const INK := Color("#F6FCFB")
const MUTED := Color(0.74, 0.85, 0.88, 0.86)
const LINE := Color(0.70, 0.85, 0.90, 0.30)
var scene: Dictionary = {}
var fsz := 16           ## the smallest label size (the layout floor is 16 px)
var _rects: Array = []  ## every label drawn this frame (tests: apart and inside)

static func qcol(q: String) -> Color: return Q.get(q, INK)

## A species colour lifted for the dark glass (the game's palette has dark greys for CO and CO2 that vanish on it); the hue stays.
static func sp(id: String) -> Color:
	var c := EqTheme.species(id)
	return c.lightened(0.45) if c.get_luminance() < 0.42 else c

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func set_scene(s: Dictionary) -> void:
	scene = s; queue_redraw()

func label_rects() -> Array: return _rects

func _font(kind := "sans") -> Font: return EqTheme.font(kind)

## Draw a label with its top-left at `p` (or centred / right-aligned on p.x), kept inside the picture. `nudge`: true moves it (down, up, then
## sideways) until it overlaps no earlier label; false draws it where asked; "skip" leaves it out when it would overlap (tick labels).
func _label(p: Vector2, text: String, col: Color, sz := -1, align := HORIZONTAL_ALIGNMENT_LEFT, kind := "sans", nudge: Variant = true) -> Rect2:
	if text == "": return Rect2()
	var f := _font(kind); var fs := maxi(sz if sz > 0 else fsz, 16)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; var h := f.get_height(fs)
	var x := p.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	var fit := func(rr: Rect2) -> Rect2: return Rect2(clampf(rr.position.x, 2.0, maxf(2.0, size.x - w - 2.0)), clampf(rr.position.y, 1.0, maxf(1.0, size.y - h - 1.0)), w, h)
	var r: Rect2 = fit.call(Rect2(x, p.y, w, h))
	if str(nudge) == "skip":
		if _hits(r): return Rect2()
	elif nudge == true and _hits(r):
		var found := false
		for k in range(1, 13):
			for dy in [k * h * 0.6, -k * h * 0.6]:
				var c: Rect2 = fit.call(Rect2(x, p.y + dy, w, h))
				if not _hits(c): r = c; found = true; break
			if found: break
			for dx in [k * 18.0, -k * 18.0]:
				var c2: Rect2 = fit.call(Rect2(x + dx, p.y, w, h))
				if not _hits(c2): r = c2; found = true; break
			if found: break
		if not found: return Rect2()   # nowhere free: leave the label out rather than print it over another
	# a dark halo behind the text so it reads over lines
	draw_rect(r.grow(2.0), Color(0.03, 0.08, 0.10, 0.72), true)
	draw_string(f, Vector2(r.position.x, r.position.y + f.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	_rects.append(r)
	return r

func _hits(r: Rect2) -> bool:
	for o in _rects: if (o as Rect2).grow(1.0).intersects(r): return true
	return false

static func num(v: float, dp: int) -> String:
	var s := ("%." + str(maxi(dp, 0)) + "f") % absf(v)
	if v < 0.0 and float(s) != 0.0: s = "−" + s
	return s

func _draw() -> void:
	_rects.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.07, 0.09, 0.55), true)
	var g := 24.0; var c := Color(0.55, 0.85, 0.95, 0.06)   # the holo-table grid under the picture
	var x := 0.0
	while x < size.x: draw_line(Vector2(x, 0), Vector2(x, size.y), c, 1.0); x += g
	var y := 0.0
	while y < size.y: draw_line(Vector2(0, y), Vector2(size.x, y), c, 1.0); y += g
	if scene.is_empty() or size.x < 40.0 or size.y < 40.0: return
	match str(scene.get("kind", "")):
		"dots": _dots()
		"bars": _bars()
		"xy": _xy()
		"ladder": _ladder()

# ---- dots ----
func _dots() -> void:
	var boxes: Array = scene.get("boxes", [])
	if boxes.is_empty(): return
	var n := boxes.size(); var gap := 64.0
	var bw := (size.x - 24.0 - gap * (n - 1)) / n; var top := 36.0; var bh := size.y - top - 64.0
	for i in n:
		var b: Dictionary = boxes[i]
		var r := Rect2(12.0 + i * (bw + gap), top, bw, bh)
		draw_rect(r, Color(0.05, 0.16, 0.20, 0.55), true); draw_rect(r, Color(HoloTheme.TEAL, 0.45), false, 1.5)
		_label(Vector2(r.get_center().x, 6.0), str(b.get("label", "")), INK, 18, HORIZONTAL_ALIGNMENT_CENTER, "semi")
		var dl: Array = b.get("dots", [])
		var total := 0
		for d in dl: total += int(d.n)
		if total > 0:
			var aspect := r.size.x / maxf(r.size.y, 1.0)
			var cols := maxi(1, int(ceil(sqrt(total * aspect)))); var rows := int(ceil(float(total) / cols))
			var cw := (r.size.x - 16.0) / cols; var ch := (r.size.y - 16.0) / maxi(rows, 1)
			var rad := clampf(minf(cw, ch) * 0.36, 4.0, 18.0)
			var k := 0
			for d in dl:
				var col := sp(str(d.sp))
				for m in int(d.n):
					var cx := r.position.x + 8.0 + (k % cols + 0.5) * cw; var cy := r.position.y + 8.0 + (k / cols + 0.5) * ch
					draw_circle(Vector2(cx, cy), rad, col); draw_arc(Vector2(cx, cy), rad, 0.0, TAU, 20, Color(0, 0, 0, 0.45), 1.2, true)
					k += 1
		# the species key under the box: a dot and "name × count"
		var kx := r.position.x + 4.0; var ky := r.end.y + 6.0
		for d in dl:
			var t := "%s ×%d" % [str(d.name), int(d.n)]
			var w := _font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 26.0
			if kx + w > r.end.x + gap * 0.5 and kx > r.position.x + 4.0: kx = r.position.x + 4.0; ky += 22.0
			draw_circle(Vector2(kx + 7.0, ky + 11.0), 6.0, sp(str(d.sp)))
			_label(Vector2(kx + 17.0, ky), t, INK, fsz, HORIZONTAL_ALIGNMENT_LEFT, "sans")
			kx += w
		if str(b.get("note", "")) != "": _label(Vector2(r.end.x - 4.0, r.end.y + 30.0), str(b.note), qcol(str(b.get("q", "mass"))), fsz, HORIZONTAL_ALIGNMENT_RIGHT, "mono")
		if i < n - 1:
			var ax := r.end.x + gap * 0.5; var ay := r.get_center().y
			_label(Vector2(ax, ay - 16.0), str(scene.get("arrow", "→")), INK, 28, HORIZONTAL_ALIGNMENT_CENTER, "semi", false)

# ---- bars ----
func _bars() -> void:
	var gs: Array = scene.get("groups", [])
	if gs.is_empty(): return
	var qc := qcol(str(scene.get("q", "amount")))
	var mx := 0.0
	for g in gs: mx = maxf(mx, float(g.total))
	if mx <= 0.0: return
	var pl := Rect2(56.0, 34.0, size.x - 72.0, size.y - 34.0 - 40.0)
	_label(Vector2(4.0, 4.0), str(scene.get("unit", "")), qc, fsz, HORIZONTAL_ALIGNMENT_LEFT, "semi", false)
	var ticks := _nice(0.0, mx * 1.1, 4)
	var top := float(ticks[ticks.size() - 1])
	for tv in ticks:
		var yy := pl.end.y - pl.size.y * float(tv) / top
		draw_line(Vector2(pl.position.x, yy), Vector2(pl.end.x, yy), LINE if float(tv) != 0.0 else Color(LINE, 0.7), 1.0)
		_label(Vector2(pl.position.x - 6.0, yy - 10.0), _tick(float(tv)), MUTED, fsz, HORIZONTAL_ALIGNMENT_RIGHT, "mono", "skip")
	var n := gs.size(); var slot := pl.size.x / n; var bw := minf(110.0, slot * 0.5)
	for i in n:
		var g: Dictionary = gs[i]
		var cx := pl.position.x + slot * (i + 0.5); var yb := pl.end.y
		for s in g.get("segs", []):
			var h := pl.size.y * float(s.v) / top
			var rr := Rect2(cx - bw * 0.5, yb - h, bw, h)
			var single := (g.get("segs", []) as Array).size() == 1   # one quantity per bar: its own colour (the group's name says which species)
			var fc := Color(qc, 0.88 if str(g.get("q", "")) != "" else 0.5) if single else Color(sp(str(s.sp)), 0.92)
			draw_rect(rr, fc, true); draw_rect(rr, Color(0, 0, 0, 0.5), false, 1.0)
			if h >= 24.0 and (g.get("segs", []) as Array).size() > 1: _label(Vector2(cx, yb - h * 0.5 - 11.0), str(s.name), INK, fsz, HORIZONTAL_ALIGNMENT_CENTER, "semi")
			yb -= h
		var sel := str(g.get("q", "")) != ""
		if sel: draw_rect(Rect2(cx - bw * 0.5 - 4.0, yb - 4.0, bw + 8.0, pl.end.y - yb + 4.0), qc, false, 2.5)
		_label(Vector2(cx, yb - 26.0), "%s %s" % [_val(float(g.total)), str(scene.get("unit", ""))] if str(scene.get("unit", "")) != "" else _val(float(g.total)), qc, fsz, HORIZONTAL_ALIGNMENT_CENTER, "mono")
		_label(Vector2(cx, pl.end.y + 8.0), str(g.get("label", "")), INK if sel else MUTED, fsz + (1 if sel else 0), HORIZONTAL_ALIGNMENT_CENTER, "semi" if sel else "sans")

# ---- xy ----
func _xy() -> void:
	var xa: Dictionary = scene.get("x", {}); var ya: Dictionary = scene.get("y", {})
	var x0 := float(xa.get("min", 0.0)); var x1 := float(xa.get("max", 1.0)); var y0 := float(ya.get("min", 0.0)); var y1 := float(ya.get("max", 1.0))
	if x1 <= x0 or y1 <= y0: return
	var pl := Rect2(64.0, 34.0, size.x - 64.0 - 18.0, size.y - 34.0 - 60.0)
	var P := func(px: float, py: float) -> Vector2: return Vector2(pl.position.x + pl.size.x * (px - x0) / (x1 - x0), pl.end.y - pl.size.y * (py - y0) / (y1 - y0))
	# bands first (shaded, hatched, a label at the top)
	for b in scene.get("bands", []):
		var bx0 := clampf(float(b.x0), x0, x1); var bx1 := clampf(float(b.x1), x0, x1)
		var a: Vector2 = P.call(bx0, y1); var c: Vector2 = P.call(bx1, y0)
		if c.x - a.x > 1.0:
			draw_rect(Rect2(a, c - a), Color(1, 1, 1, 0.05), true)
			var hx := a.x
			while hx < c.x: draw_line(Vector2(hx, c.y), Vector2(minf(hx + 18.0, c.x), c.y - minf(18.0, c.x - hx)), Color(1, 1, 1, 0.06), 1.0); hx += 10.0
			_label(Vector2((a.x + c.x) * 0.5, a.y + 4.0), str(b.label), MUTED, fsz, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_dash(Vector2(a.x, a.y), Vector2(a.x, c.y), Color(INK, 0.55), 1.5)
			_label(Vector2(a.x + 6.0, a.y + 4.0), str(b.label), MUTED, fsz)
	# axes, their titles, then the ticks (a tick label that would cover a title is left out)
	_label(Vector2(pl.end.x, size.y - 24.0), _axis(xa), qcol(str(xa.get("q", ""))), fsz, HORIZONTAL_ALIGNMENT_RIGHT, "semi", false)
	_label(Vector2(4.0, 4.0), _axis(ya), qcol(str(ya.get("q", ""))), fsz, HORIZONTAL_ALIGNMENT_LEFT, "semi", false)
	draw_line(Vector2(pl.position.x, pl.end.y), pl.end, Color(INK, 0.55), 1.5); draw_line(pl.position, Vector2(pl.position.x, pl.end.y), Color(INK, 0.55), 1.5)
	for tv in _nice(y0, y1, 4):
		var yy: float = (P.call(x0, float(tv)) as Vector2).y
		draw_line(Vector2(pl.position.x, yy), Vector2(pl.end.x, yy), LINE if float(tv) != 0.0 else Color(INK, 0.4), 1.0)
		_label(Vector2(pl.position.x - 6.0, yy - 10.0), _tick(float(tv)), MUTED, fsz, HORIZONTAL_ALIGNMENT_RIGHT, "mono", "skip")
	if str(xa.get("unit", "")) != "" or float(xa.get("max", 1.0)) != 1.0:
		for tv in _nice(x0, x1, 5):
			var xx: float = (P.call(float(tv), y0) as Vector2).x
			draw_line(Vector2(xx, pl.end.y), Vector2(xx, pl.end.y + 5.0), Color(INK, 0.55), 1.0)
			_label(Vector2(xx, pl.end.y + 6.0), _tick(float(tv)), MUTED, fsz, HORIZONTAL_ALIGNMENT_CENTER, "mono", "skip")
	# series: the chosen ones solid, the others dashed and dimmer
	var ends: Array = []
	for s in scene.get("series", []):
		var col := qcol(str(s.q)); var dash := bool(s.get("dash", false))
		var pts := PackedVector2Array()
		for p in s.get("pts", []): pts.append(P.call(clampf(float(p[0]), x0, x1), clampf(float(p[1]), y0, y1)))
		if pts.size() < 2: continue
		if dash:
			for k in pts.size() - 1: _dash(pts[k], pts[k + 1], Color(col, 0.55), 2.0)
		else:
			draw_polyline(pts, Color(col, 0.16), 9.0, true); draw_polyline(pts, col, 3.0, true)
		if bool(s.get("arrow", false)): _head(pts[pts.size() - 2], pts[pts.size() - 1], Color(col, 0.55) if dash else col)
		ends.append([pts, str(s.get("label", "")), Color(col, 0.75) if dash else col])
	for p in scene.get("points", []):
		var v: Vector2 = P.call(clampf(float(p.x), x0, x1), clampf(float(p.y), y0, y1))
		var col := qcol(str(p.q))
		draw_circle(v, 13.0, Color(col, 0.18)); draw_circle(v, 8.0, col); draw_circle(v, 4.0, Color.WHITE)
		_label(v + Vector2(12.0, -30.0), str(p.label), col, fsz + 1, HORIZONTAL_ALIGNMENT_LEFT, "mono")
	for e in ends:   # series names last, next to the line's right end (or its middle when the end is crowded)
		var pts: PackedVector2Array = e[0]
		var last := pts[pts.size() - 1]
		var at := last + Vector2(-6.0, -24.0)
		var r := _label(at, str(e[1]), e[2], fsz, HORIZONTAL_ALIGNMENT_RIGHT if last.x > pl.get_center().x else HORIZONTAL_ALIGNMENT_LEFT)
		if r.size == Vector2.ZERO: continue

func _axis(a: Dictionary) -> String:
	var u := str(a.get("unit", ""))
	return str(a.get("label", "")) + ((", " + u) if u != "" else "")

func _dash(a: Vector2, b: Vector2, col: Color, w: float, step := 8.0) -> void:
	var d := a.distance_to(b)
	if d <= 0.0: return
	var dir := (b - a) / d; var t := 0.0
	while t < d: draw_line(a + dir * t, a + dir * minf(t + step * 0.6, d), col, w, true); t += step

func _head(a: Vector2, b: Vector2, col: Color) -> void:
	var dir := (b - a).normalized(); var nrm := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([b + dir * 4.0, b - dir * 12.0 + nrm * 7.0, b - dir * 12.0 - nrm * 7.0]), col)

# ---- ladder ----
func _ladder() -> void:
	var lv: Array = scene.get("levels", [])
	if lv.is_empty(): return
	var lo := 0.0; var hi := 0.0
	for l in lv: lo = minf(lo, float(l.h)); hi = maxf(hi, float(l.h))
	var span := maxf(hi - lo, 1.0); lo -= span * 0.12; hi += span * 0.18
	var pl := Rect2(24.0, 40.0, size.x - 48.0, size.y - 40.0 - 40.0)
	var Y := func(h: float) -> float: return pl.end.y - pl.size.y * (h - lo) / (hi - lo)
	var n := lv.size(); var slot := pl.size.x / n; var lw := slot * 0.62
	_label(Vector2(4.0, 4.0), "%s, %s" % [str(scene.get("title", "")), str(scene.get("unit", ""))], qcol("heat"), fsz, HORIZONTAL_ALIGNMENT_LEFT, "semi", false)
	var xs: Array = []
	for i in n:
		var cx := pl.position.x + slot * (i + 0.5); xs.append(cx)
		var yy: float = Y.call(float(lv[i].h))
		draw_line(Vector2(cx - lw * 0.5, yy), Vector2(cx + lw * 0.5, yy), INK, 4.0, true)
		_label(Vector2(cx, yy + 8.0), str(lv[i].label), INK, fsz, HORIZONTAL_ALIGNMENT_CENTER, "semi")
	for a in scene.get("arrows", []):
		var f := int(a.from); var t := int(a.to)
		if f < 0 or t < 0 or f >= n or t >= n: continue
		var col := qcol(str(a.q))
		var p0 := Vector2(float(xs[f]) + lw * 0.5 * (1.0 if t > f else -1.0) * 0.6, Y.call(float(lv[f].h)))
		var p1 := Vector2(float(xs[t]) - lw * 0.5 * (1.0 if t > f else -1.0) * 0.6, Y.call(float(lv[t].h)))
		if f == t: continue
		if bool(a.get("dash", false)): _dash(p0, p1, Color(col, 0.8), 2.5)
		else: draw_line(p0, p1, col, 3.0, true)
		_head(p0, p1, col)
		var mid := (p0 + p1) * 0.5
		_label(mid + Vector2(10.0, -12.0), "%s  %s %s" % [str(a.label), num(float(a.v), 1), str(scene.get("unit", ""))], col, fsz, HORIZONTAL_ALIGNMENT_LEFT, "mono")

# ---- helpers ----
static func _nice(a: float, b: float, n: int) -> Array:
	var span := b - a
	if span <= 0.0: return [a]
	var raw := span / n; var mag := pow(10.0, floor(log(raw) / log(10.0))); var st := mag
	for m in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if raw <= m * mag: st = m * mag; break
	var out: Array = []
	var v: float = ceil(a / st) * st
	while v <= b + st * 1e-6: out.append(v); v += st
	if out.is_empty() or float(out[out.size() - 1]) < b - st * 0.5: out.append(v)
	return out

static func _tick(v: float) -> String:
	if absf(v - round(v)) < 1e-6: return num(v, 0)
	return num(v, 1)

static func _val(v: float) -> String:
	return num(v, 0 if absf(v) >= 100.0 else (1 if absf(v) >= 10.0 else 2))
