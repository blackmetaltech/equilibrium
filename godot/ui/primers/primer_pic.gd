class_name PrimerPic
extends Control
## The picture of a concept card: one of four scenes drawn from the engine's demo answer (src/engine/primers/demos.ts), never from typed numbers.
##   dots    boxes of molecules (one dot per stated amount, species colours from EqTheme.SPECIES), an arrow between them, a mass note under each
##   bars    stacked columns by species; the total above each in its quantity's colour
##   xy      a chart: axes with ticks, series in their quantity's colour (dashed = the other choices), operating points, shaded bands
##   ladder  energy levels with the heat of each step as an arrow
## One colour per quantity (Q), the same on every card and in the readouts: amount sky, mass brass, temperature coral, heat pink, pressure lavender,
## conversion and the equilibrium ceiling teal (the game's equilibrium colour), rate lime, money jade. Species never use those colours: they are told apart by four quiet
## neutrals and a mark (filled, ring, or a core dot), always with their name. Every label is placed so it does not overlap another label
## (label_rects()) and, where it can, no drawn line. `drawn` reports which quantity colours the frame used, so the card's legend lists only those.

const Q := {"amount": Color("#7FD4FF"), "mass": Color("#E0B05C"), "temp": Color("#FF8A65"), "heat": Color("#FF6FB5"), "pressure": Color("#B9A6FF"), "eq": Color("#3FE0CF"), "rate": Color("#C9E85A"), "money": Color("#6FE39B")}
const INK := Color("#F6FCFB")
const MUTED := Color(0.74, 0.85, 0.88, 0.86)
const LINE := Color(0.70, 0.85, 0.90, 0.30)
var scene: Dictionary = {}
var fsz := 16           ## the smallest label size (the layout floor is 16 px)
var _rects: Array = []  ## every label drawn this frame (tests: apart and inside)
var _texts: Array = []
var _lines: Array = []  ## every line drawn this frame, as [a, b] pairs (labels keep off them where they can)
var _curves: Array = [] ## each series' screen points (a series' name goes nearer its own curve than any other)
var used: Array = []    ## the quantity colours drawn this frame
signal drawn(used: Array)
const NEUTRAL := [Color("#ECE6D6"), Color("#8E9AAD"), Color("#A4B48E"), Color("#BDA995")]   ## bone, slate, sage, warm grey
const SPP := {"H2": [0, "fill"], "N2": [1, "fill"], "O2": [2, "fill"], "CO": [3, "fill"], "CO2": [3, "ring"], "H2O": [1, "ring"], "CH4": [2, "ring"],
	"CH3OH": [0, "ring"], "Ar": [1, "core"], "C2H6": [0, "core"], "C2H4": [2, "core"], "C4H10": [3, "core"], "C3H8": [0, "core"], "SO2": [2, "core"], "SO3": [3, "core"]}

static func qcol(q: String) -> Color: return Q.get(q, INK)

## A species on a card: one of the four neutrals and a mark ("fill", "ring", "core"); unknown ids get a stable pick.
static func spp(id: String) -> Array:
	if SPP.has(id): return [NEUTRAL[int(SPP[id][0])], str(SPP[id][1])]
	var h := absi(hash(id))
	return [NEUTRAL[h % 4], ["fill", "ring", "core"][(h / 4) % 3]]

static func sp(id: String) -> Color: return spp(id)[0]

## A quantity's colour, noted as used this frame (the legend).
func _q(q: String) -> Color:
	if Q.has(q) and not used.has(q): used.append(q)
	return qcol(q)

## A species dot with its mark.
func _spot(c: Vector2, r: float, id: String) -> void:
	var st: Array = spp(id); var col: Color = st[0]
	match str(st[1]):
		"ring": draw_arc(c, r - 1.5, 0.0, TAU, 28, col.lightened(0.35), 3.0, true)
		"core": draw_circle(c, r, col); draw_circle(c, r * 0.38, Color(0.03, 0.08, 0.10, 0.95))
		_: draw_circle(c, r, col)
	draw_arc(c, r, 0.0, TAU, 28, Color(0, 0, 0, 0.45), 1.2, true)

## A bar segment of one species with its mark (ring: an outline over a faint fill; core: a dark stripe down the middle).
func _seg(rr: Rect2, id: String) -> void:
	var st: Array = spp(id); var col: Color = st[0]
	match str(st[1]):
		"ring": draw_rect(rr, Color(col, 0.2), true); draw_rect(rr.grow(-1.5), col, false, 3.0)
		"core": draw_rect(rr, Color(col, 0.92), true); draw_rect(Rect2(rr.get_center().x - rr.size.x * 0.12, rr.position.y, rr.size.x * 0.24, rr.size.y), Color(0.03, 0.08, 0.10, 0.9), true)
		_: draw_rect(rr, Color(col, 0.92), true)
	draw_rect(rr, Color(0, 0, 0, 0.5), false, 1.0)

func _line(a: Vector2, b: Vector2) -> void: _lines.append([a, b])

func _poly(pts: PackedVector2Array) -> void:
	for k in pts.size() - 1: _lines.append([pts[k], pts[k + 1]])

func _on_line(r: Rect2) -> bool:
	var rr := r.grow(5.0)   # the label's dark halo (4 px) must not cover a line
	var cs := [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]
	for l in _lines:
		var a: Vector2 = l[0]; var b: Vector2 = l[1]
		if rr.has_point(a) or rr.has_point(b): return true
		for i in 4:
			if Geometry2D.segment_intersects_segment(a, b, cs[i], cs[(i + 1) % 4]) != null: return true
	return false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

var hide_nums := false   ## guess first: the numerals the readouts would give (bar totals, mass notes, point and arrow values) AND the shapes that answer the card's question (GUESS) are left off until the first press
var demo := ""           ## the demo's kind (the engine's `kind`), which picks the card's GUESS rule
var _answered: Array = [] ## the answer-bearing elements drawn this frame, as "series:0", "bar:1" ... (tests: answer_drawn)

## What on each card's picture answers its question (docs/PRIMERS.md, "Guess first"). Until the first press these are not drawn: a curve, a point, a bar's
## height, the "after" box's molecules, a ladder's later levels and its arrows. Axes, titles, labels and the start state stay. Keys: series, point,
## band (xy), bar (bars), box (dots), level, arrow (ladder); "all" or the indexes. A stub marks where a hidden series starts.
## duty, hx and kp are not here on purpose: their question is answered by a readout (steam, heat moved, Kp), which the picture never draws.
const GUESS := {
	"night": {"series": "all", "point": "all"},
	"moles": {"bar": "all"},
	"recipe": {"box": [1]},
	"air": {"bar": [1]},
	"atoms": {"box": [1]},
	"limiting": {"bar": "all"},
	"heat": {"level": [1], "arrow": "all"},
	"flame": {"series": "all", "point": "all"},
	"hess": {"level": [1, 2], "arrow": "all"},
	"bomb": {"level": [1, 2], "arrow": "all"},
	"gibbs": {"series": "all", "point": "all", "band": "all"},
	"both": {"box": [1]},
	"partial": {"bar": "all"},
	"equil": {"series": "all", "point": "all"},
	"inerts": {"series": "all", "point": "all"},
	"excess": {"series": "all", "point": "all"},
	"rate": {"series": [1, 2, 3], "point": "all"},   # the ceilings of the other temperatures answer "higher or lower"
	"arrh": {"series": "all", "point": "all"},
	"cat": {"series": [0, 2], "point": "all"},   # the faster curve (answers "how much shorter a bed") and the ceiling line
	"halflife": {"series": "all", "point": "all"},
	"recycle": {"bar": [1, 2]},
	"purge": {"series": "all", "point": "all"},
	"condense": {"series": "all", "point": "all"},
	"tube": {"series": "all", "point": "all"},
	"sn": {"bar": "all"},
	"column": {"series": [0, 2], "point": "all"},   # the vapour curve and the stages; the wall is the point
	"runaway": {"series": "all", "point": "all"},
	"perton": {"series": "all", "point": "all"},
	"flammable": {"series": "all", "point": "all"},
	"relief": {"series": [0], "point": "all"},
	"reformer": {"series": "all", "point": "all"},
	"feedback": {"series": [0], "point": "all"},   # the level trace and where it ends (the set point stays)
	"tuning": {"series": "all", "point": "all"},   # the bump response and its marks
	"ratio": {"bar": [1, 2]},   # the two follower flows
	"cascade": {"series": "all", "point": "all"},
	"vote": {"bar": "all"},
	"hazop": {"bar": "all"},
	"inerting": {"bar": [0]},
	"gastest": {"bar": [0]},
	"balance": {"bar": "all"},
	"critical": {"bar": [1]},
	"pump": {"series": [1], "point": "all"},   # the system curve and where it meets the pump
	"margin": {"bar": [2]},
	"upkeep": {"series": "all", "point": "all"},
	"bed": {"series": [1], "point": "all", "band": "all", "stub": true},   # the asleep and sinter bands answer "does anything react below light-off"
}

## True when element `i` of kind `k` answers this card's question (whether or not it is hidden now).
func _ruled(k: String, i: int) -> bool:
	var spec = (GUESS.get(demo, {}) as Dictionary).get(k, null)
	if spec == null: return false
	return str(spec) == "all" or (spec is Array and (spec as Array).has(i))

## True when it is left off this frame (guess first, before the first press).
func _hid(k: String, i: int) -> bool: return hide_nums and _ruled(k, i)

## Note an answer-bearing element as drawn.
func _ans(k: String, i: int) -> void:
	if _ruled(k, i): _answered.append("%s:%d" % [k, i])

## Test query: every element of the scene that answers the card's question (drawn or not), as "series:0" ...
func answer_all() -> Array:
	var out: Array = []
	for pair in [["series", "series"], ["point", "points"], ["band", "bands"], ["bar", "groups"], ["box", "boxes"], ["level", "levels"], ["arrow", "arrows"]]:
		var n := (scene.get(pair[1], []) as Array).size()
		for i in n: if _ruled(pair[0], i): out.append("%s:%d" % [pair[0], i])
	return out

## Test query: the answer-bearing elements actually drawn in the last frame.
func answer_drawn() -> Array: return _answered.duplicate()

static func _has_digit(t: String) -> bool:
	for ch in t: if ch >= "0" and ch <= "9": return true
	return false

func set_scene(s: Dictionary) -> void:
	scene = s; queue_redraw()

func label_rects() -> Array: return _rects
func label_texts() -> Array: return _texts   ## the text of each label_rects() entry, in the same order (tests)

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
	elif nudge == true and (_hits(r) or _on_line(r)):
		var cands: Array = []
		for k in range(1, 9):
			for d in [Vector2(0, k * h * 0.6), Vector2(0, -k * h * 0.6), Vector2(k * 18.0, 0), Vector2(-k * 18.0, 0)]: cands.append(fit.call(Rect2(x + d.x, p.y + d.y, w, h)))
		var found := false
		for pass_i in 2:   # first a place clear of labels and lines, then one clear of labels only
			if found: break
			if pass_i == 1 and not _hits(r): found = true; break
			for c in cands:
				if not _hits(c) and (pass_i == 1 or not _on_line(c)): r = c; found = true; break
		if not found: return Rect2()   # nowhere free: leave the label out rather than print it over another
	# a dark halo behind the text so it reads over lines
	draw_rect(r.grow(4.0), Color(0.03, 0.08, 0.10, 0.80), true)
	draw_string(f, Vector2(r.position.x, r.position.y + f.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	_rects.append(r); _texts.append(text)
	return r

func _hits(r: Rect2) -> bool:
	for o in _rects: if (o as Rect2).grow(1.0).intersects(r): return true
	return false

static func num(v: float, dp: int) -> String:
	var s := ("%." + str(maxi(dp, 0)) + "f") % absf(v)
	if v < 0.0 and float(s) != 0.0: s = "−" + s
	return s

func _draw() -> void:
	_rects.clear(); _texts.clear(); _lines.clear(); _curves.clear(); _answered.clear()
	var before := used.duplicate(); used.clear()
	_draw_scene()
	if before != used: drawn.emit(used.duplicate())

func _draw_scene() -> void:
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
		if _hid("box", i): dl = []   # guess first: the box stays as an empty outline
		else: _ans("box", i)
		var total := 0
		for d in dl: total += int(d.n)
		if total > 0:
			var aspect := r.size.x / maxf(r.size.y, 1.0)
			var cols := maxi(1, int(ceil(sqrt(total * aspect)))); var rows := int(ceil(float(total) / cols))
			var cw := (r.size.x - 16.0) / cols; var ch := (r.size.y - 16.0) / maxi(rows, 1)
			var rad := clampf(minf(cw, ch) * 0.36, 4.0, 18.0)
			var k := 0
			for d in dl:
				for m in int(d.n):
					var cx := r.position.x + 8.0 + (k % cols + 0.5) * cw; var cy := r.position.y + 8.0 + (k / cols + 0.5) * ch
					_spot(Vector2(cx, cy), rad, str(d.sp))
					k += 1
		# the species key under the box: a dot and "name × count"
		var kx := r.position.x + 4.0; var ky := r.end.y + 6.0
		for d in dl:
			var t := "%s ×%d" % [str(d.name), int(d.n)]
			var w := _font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 26.0
			if kx + w > r.end.x + gap * 0.5 and kx > r.position.x + 4.0: kx = r.position.x + 4.0; ky += 22.0
			_spot(Vector2(kx + 7.0, ky + 11.0), 7.0, str(d.sp))
			_label(Vector2(kx + 17.0, ky), t, INK, fsz, HORIZONTAL_ALIGNMENT_LEFT, "sans")
			kx += w
		if str(b.get("note", "")) != "" and not _hid("box", i) and not (hide_nums and _has_digit(str(b.note))): _label(Vector2(r.end.x - 4.0, r.end.y + 30.0), str(b.note), _q(str(b.get("q", "mass"))), fsz, HORIZONTAL_ALIGNMENT_RIGHT, "mono")
		if i < n - 1:
			var ax := r.end.x + gap * 0.5; var ay := r.get_center().y
			_label(Vector2(ax, ay - 16.0), str(scene.get("arrow", "→")), INK, 28, HORIZONTAL_ALIGNMENT_CENTER, "semi", false)

# ---- bars ----
func _bars() -> void:
	var gs: Array = scene.get("groups", [])
	if gs.is_empty(): return
	var qc := _q(str(scene.get("q", "amount")))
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
		if _hid("bar", i):   # guess first: an empty dashed slot of the same height for every bar, so its own height tells nothing
			var slot_r := Rect2(cx - bw * 0.5, pl.position.y + pl.size.y * 0.1, bw, pl.size.y * 0.9)
			for e in [[slot_r.position, Vector2(slot_r.end.x, slot_r.position.y)], [Vector2(slot_r.end.x, slot_r.position.y), slot_r.end], [slot_r.end, Vector2(slot_r.position.x, slot_r.end.y)], [Vector2(slot_r.position.x, slot_r.end.y), slot_r.position]]: _dash(e[0], e[1], Color(qc, 0.5), 1.5)
			_label(Vector2(cx, pl.end.y + 8.0), str(g.get("label", "")), MUTED, fsz, HORIZONTAL_ALIGNMENT_CENTER, "sans")
			continue
		_ans("bar", i)
		for s in g.get("segs", []):
			var h := pl.size.y * float(s.v) / top
			var rr := Rect2(cx - bw * 0.5, yb - h, bw, h)
			var single := (g.get("segs", []) as Array).size() == 1   # one quantity per bar: its own colour (the group's name says which species)
			if single: draw_rect(rr, Color(qc, 0.88 if str(g.get("q", "")) != "" else 0.5), true); draw_rect(rr, Color(0, 0, 0, 0.5), false, 1.0)
			else: _seg(rr, str(s.sp))
			if h >= 24.0 and (g.get("segs", []) as Array).size() > 1: _label(Vector2(cx, yb - h * 0.5 - 11.0), str(s.name), INK, fsz, HORIZONTAL_ALIGNMENT_CENTER, "semi")
			yb -= h
		var sel := str(g.get("q", "")) != ""
		if sel: draw_rect(Rect2(cx - bw * 0.5 - 4.0, yb - 4.0, bw + 8.0, pl.end.y - yb + 4.0), qc, false, 2.5)
		if not hide_nums: _label(Vector2(cx, yb - 26.0), "%s %s" % [_val(float(g.total)), str(scene.get("unit", ""))] if str(scene.get("unit", "")) != "" else _val(float(g.total)), qc, fsz, HORIZONTAL_ALIGNMENT_CENTER, "mono")
		_label(Vector2(cx, pl.end.y + 8.0), str(g.get("label", "")), INK if sel else MUTED, fsz + (1 if sel else 0), HORIZONTAL_ALIGNMENT_CENTER, "semi" if sel else "sans")

# ---- xy ----
func _xy() -> void:
	var xa: Dictionary = scene.get("x", {}); var ya: Dictionary = scene.get("y", {})
	var x0 := float(xa.get("min", 0.0)); var x1 := float(xa.get("max", 1.0)); var y0 := float(ya.get("min", 0.0)); var y1 := float(ya.get("max", 1.0))
	if x1 <= x0 or y1 <= y0: return
	var pl := Rect2(64.0, 34.0, size.x - 64.0 - 18.0, size.y - 34.0 - 60.0)
	var P := func(px: float, py: float) -> Vector2: return Vector2(pl.position.x + pl.size.x * (px - x0) / (x1 - x0), pl.end.y - pl.size.y * (py - y0) / (y1 - y0))
	# bands first (shaded, hatched, a label at the top)
	var bi := -1
	for b in scene.get("bands", []):
		bi += 1
		if _hid("band", bi): continue
		_ans("band", bi)
		var bx0 := clampf(float(b.x0), x0, x1); var bx1 := clampf(float(b.x1), x0, x1)
		var a: Vector2 = P.call(bx0, y1); var c: Vector2 = P.call(bx1, y0)
		if c.x - a.x > 1.0:
			draw_rect(Rect2(a, c - a), Color(1, 1, 1, 0.05), true)
			var hx := a.x
			while hx < c.x: draw_line(Vector2(hx, c.y), Vector2(minf(hx + 18.0, c.x), c.y - minf(18.0, c.x - hx)), Color(1, 1, 1, 0.06), 1.0); hx += 10.0
			_label(Vector2((a.x + c.x) * 0.5, a.y + 4.0), str(b.label), MUTED, fsz, HORIZONTAL_ALIGNMENT_CENTER, "sans", false)
		else:
			_dash(Vector2(a.x, a.y), Vector2(a.x, c.y), Color(INK, 0.55), 1.5)
			_label(Vector2(a.x + 6.0, a.y + 4.0), str(b.label), MUTED, fsz)
	# axes, their titles, then the ticks (a tick label that would cover a title is left out)
	_label(Vector2(pl.end.x, size.y - 24.0), _axis(xa), qcol(str(xa.get("q", ""))) if Q.has(str(xa.get("q", ""))) else MUTED, fsz, HORIZONTAL_ALIGNMENT_RIGHT, "semi", false)   # an axis title does not put its colour in the legend (bug 139: L06 listed "amount" for a % axis)
	_label(Vector2(4.0, 4.0), _axis(ya), qcol(str(ya.get("q", ""))) if Q.has(str(ya.get("q", ""))) else MUTED, fsz, HORIZONTAL_ALIGNMENT_LEFT, "semi", false)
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
	var si := -1
	for s in scene.get("series", []):
		si += 1
		var col := _q(str(s.q)); var dash := bool(s.get("dash", false))
		var pts := PackedVector2Array()
		for p in s.get("pts", []): pts.append(P.call(clampf(float(p[0]), x0, x1), clampf(float(p[1]), y0, y1)))
		if pts.size() < 2: continue
		if _hid("series", si):   # guess first: only where it starts (a ring), when the card has a start state to show
			if bool((GUESS.get(demo, {}) as Dictionary).get("stub", false)): draw_arc(pts[0], 8.0, 0.0, TAU, 24, Color(col, 0.8), 2.0, true)
			continue
		_ans("series", si)
		if dash:
			for k in pts.size() - 1: _dash(pts[k], pts[k + 1], Color(col, 0.55), 2.0)
		else:
			draw_polyline(pts, Color(col, 0.16), 9.0, true); draw_polyline(pts, col, 3.0, true)
		if bool(s.get("arrow", false)): _head(pts[pts.size() - 2], pts[pts.size() - 1], Color(col, 0.55) if dash else col)
		_poly(pts); _curves.append(pts)
		var lc := _q(str(s.lq)) if s.has("lq") else col
		ends.append([pts, str(s.get("label", "")), Color(lc, 0.8) if dash else lc, _curves.size() - 1])
	var pi := -1
	for p in scene.get("points", []):
		pi += 1
		if _hid("point", pi): continue
		_ans("point", pi)
		var v: Vector2 = P.call(clampf(float(p.x), x0, x1), clampf(float(p.y), y0, y1))
		var col := _q(str(p.q))
		draw_circle(v, 13.0, Color(col, 0.18)); draw_circle(v, 8.0, col); draw_circle(v, 4.0, Color.WHITE)
		_line(v - Vector2(13, 0), v + Vector2(13, 0)); _line(v - Vector2(0, 13), v + Vector2(0, 13))   # the marker: labels keep off it
		if not (hide_nums and _has_digit(str(p.label))): _place([v + Vector2(18.0, -36.0), v + Vector2(18.0, 12.0), v + Vector2(-18.0, -36.0), v + Vector2(-18.0, 12.0)], [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT], str(p.label), col, fsz + 1, "mono")
	for e in ends:   # series names last: above the line at 80 % of its run (where curves have not met yet), else at another point of it
		var pts: PackedVector2Array = e[0]
		var at: Array = []; var al: Array = []
		for f in [0.8, 0.7, 0.6, 0.5, 0.9, 0.4, 0.3, 0.2, 1.0, 0.85, 0.75, 0.65, 0.55, 0.45, 0.35, 0.25, 0.15, 0.1, 0.05]:   # bug 139: more places before one on the curve is taken
			var q := _along(pts, f)
			at.append(q + Vector2(-6.0, -30.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
			at.append(q + Vector2(14.0, -12.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(-14.0, -12.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
			at.append(q + Vector2(8.0, 6.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(-8.0, 10.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
			at.append(q + Vector2(10.0, -34.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(24.0, 10.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(-24.0, -26.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
			at.append(q + Vector2(16.0, -52.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(-16.0, -52.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
			at.append(q + Vector2(16.0, 30.0)); al.append(HORIZONTAL_ALIGNMENT_LEFT)
			at.append(q + Vector2(-16.0, 30.0)); al.append(HORIZONTAL_ALIGNMENT_RIGHT)
		_place(at, al, str(e[1]), e[2], fsz, "sans", int(e[3]))

## The point a fraction `f` of the way along a polyline (by x, the chart's run).
func _along(pts: PackedVector2Array, f: float) -> Vector2:
	if absf(pts[pts.size() - 1].x - pts[0].x) < 1.0: return pts[0].lerp(pts[pts.size() - 1], f)
	var x := pts[0].x + (pts[pts.size() - 1].x - pts[0].x) * f
	for k in pts.size() - 1:
		var a := pts[k]; var b := pts[k + 1]
		if (x - a.x) * (x - b.x) <= 0.0 and absf(b.x - a.x) > 0.001: return a.lerp(b, (x - a.x) / (b.x - a.x))
	return pts[pts.size() - 1]

## A label at the first candidate place clear of labels and lines, else the first clear of labels, else left out.
func _place(at: Array, al: Array, text: String, col: Color, sz: int, kind: String, own := -1) -> Rect2:
	if text == "": return Rect2()
	var f := _font(kind); var fs := maxi(sz, 16)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; var h := f.get_height(fs)
	var rs: Array = []
	for i in at.size():
		var p: Vector2 = at[i]; var a: int = al[i]
		var x := p.x - (w * 0.5 if a == HORIZONTAL_ALIGNMENT_CENTER else (w if a == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
		rs.append(Rect2(clampf(x, 2.0, maxf(2.0, size.x - w - 2.0)), clampf(p.y, 1.0, maxf(1.0, size.y - h - 1.0)), w, h))
	for pass_i in 2:
		for c in rs:
			if not _hits(c) and (pass_i == 1 or not _on_line(c)) and _mine(c, own):
				return _label((c as Rect2).position, text, col, sz, HORIZONTAL_ALIGNMENT_LEFT, kind, false)
	return Rect2()

## True when the rect's centre is nearer curve `own` than any other curve (or no curve is named).
func _mine(r: Rect2, own: int) -> bool:
	if own < 0 or _curves.size() < 2: return true
	var c := r.get_center(); var best := -1; var bd := INF
	for i in _curves.size():
		var pts: PackedVector2Array = _curves[i]
		for k in pts.size() - 1:
			var d := c.distance_to(Geometry2D.get_closest_point_to_segment(c, pts[k], pts[k + 1]))
			if d < bd: bd = d; best = i
	return best == own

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
	var any_hid := false
	for i in lv.size():
		if _hid("level", i): any_hid = true; continue
		lo = minf(lo, float(lv[i].h)); hi = maxf(hi, float(lv[i].h))
	var span := maxf(hi - lo, 1.0); lo -= span * 0.12; hi += span * 0.18
	if any_hid: lo = -1.0; hi = 1.0   # a fixed scale: where the start sits must not tell the sign of what comes next
	var pl := Rect2(24.0, 40.0, size.x - 48.0, size.y - 40.0 - 40.0)
	var Y := func(h: float) -> float: return pl.end.y - pl.size.y * (h - lo) / (hi - lo)
	var n := lv.size(); var slot := pl.size.x / n; var lw := slot * 0.62
	_label(Vector2(4.0, 4.0), "%s, %s" % [str(scene.get("title", "")), str(scene.get("unit", ""))], _q("heat"), fsz, HORIZONTAL_ALIGNMENT_LEFT, "semi", false)
	var xs: Array = []
	for i in n:
		var cx := pl.position.x + slot * (i + 0.5); xs.append(cx)
		if _hid("level", i):   # guess first: an empty dashed level at the start's height, named
			var y0h: float = Y.call(0.0)
			_dash(Vector2(cx - lw * 0.5, y0h), Vector2(cx + lw * 0.5, y0h), Color(INK, 0.45), 3.0); _line(Vector2(cx - lw * 0.5, y0h), Vector2(cx + lw * 0.5, y0h))
			_label(Vector2(cx, y0h + 8.0), str(lv[i].label), MUTED, fsz, HORIZONTAL_ALIGNMENT_CENTER, "sans")
			continue
		_ans("level", i)
		var yy: float = Y.call(float(lv[i].h))
		draw_line(Vector2(cx - lw * 0.5, yy), Vector2(cx + lw * 0.5, yy), INK, 4.0, true); _line(Vector2(cx - lw * 0.5, yy), Vector2(cx + lw * 0.5, yy))
		_label(Vector2(cx, yy + 8.0), str(lv[i].label), INK, fsz, HORIZONTAL_ALIGNMENT_CENTER, "semi")
	var ai := -1
	for a in scene.get("arrows", []):
		ai += 1
		if _hid("arrow", ai): continue
		var f := int(a.from); var t := int(a.to)
		if f < 0 or t < 0 or f >= n or t >= n: continue
		var col := _q(str(a.q))
		var p0 := Vector2(float(xs[f]) + lw * 0.5 * (1.0 if t > f else -1.0) * 0.6, Y.call(float(lv[f].h)))
		var p1 := Vector2(float(xs[t]) - lw * 0.5 * (1.0 if t > f else -1.0) * 0.6, Y.call(float(lv[t].h)))
		if f == t: continue
		_ans("arrow", ai)
		if bool(a.get("dash", false)): _dash(p0, p1, Color(col, 0.8), 2.5)
		else: draw_line(p0, p1, col, 3.0, true)
		_head(p0, p1, col); _line(p0, p1)
		var mid := (p0 + p1) * 0.5
		var txt := str(a.label) if hide_nums else "%s  %s %s" % [str(a.label), num(float(a.v), 1), str(scene.get("unit", ""))]
		_place([mid + Vector2(16.0, -12.0), mid + Vector2(-16.0, -12.0), mid + Vector2(16.0, -40.0), mid + Vector2(-16.0, 16.0)], [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_RIGHT, HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_RIGHT], txt, col, fsz, "mono")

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
