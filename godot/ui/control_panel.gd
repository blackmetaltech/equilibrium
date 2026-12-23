class_name ControlPanel
extends PanelContainer
## Chapter 8 loop panel (a 1970s control desk): a strip chart (PV blue pen, SP dashed, OP red pen on a 0-100 % scale at the right; extra pens green),
## the controller faceplate with Bakelite knobs / a rotary selector switch per dial, the metric as a Nixie counter with its star-3 line, and for
## levels that carry a bump test a BUMP TEST key that swaps the paper to the open-loop trace with the fitted K, tau, theta pencilled on it.
## Pure view: `set_view(d)` takes the engine's levelView() dictionary; dial edits go out through `levelAct('setDial', key, value)` (`dial_set` signal).
signal dial_set(key: String, value: float)
const S := {
	"TITLE": "LOOP PANEL", "BUMP": "BUMP TEST", "BACK": "LOOP TRACE", "EMPTY": "Commission to record a trace", "BUMP_TITLE": "OPEN-LOOP BUMP",
	"STAR": "STAR 3", "LEG_PV": "PV", "LEG_SP": "SP", "LEG_OP": "OP", "HINT": "Turn, wheel, or tap the number to type a value.",
	"BUMP_HINT": "Show the open-loop bump trace and the fitted K, tau and theta.", "SEC": "s", "SCN_TITLE": "SCENARIOS · sensors, votes, trip, peak °C · final-element lag", "SCN_VOTES": "%d / %d votes", "SCN_TRIP": "TRIP %s s", "SCN_NOTRIP": "no trip", "SCN_READS": "reads %s", "SCN_PEAK": "peak %s °C", "SCN_LAG": "final element lag %s s", "PONR": "NO RETURN (trip at or below): ", "PONR_NONE": "none", "STOP": "Stop · back to design", "STOP_HINT": "Leave the run and go back to editing the dials (the same as turning the key to DESIGN).", "LOCKED": "Dials are locked while a run shows: turn the key to DESIGN (or press Stop) to change them.",
}
var view := {}
var chart: Chart
var nix: Nixie
var bump_key: Button
var stop_key: Button          ## visible while a run shows: the same as turning the key back to DESIGN
var knobs := {}              ## key -> Knob / Selector
var _dial_sig := ""
var _pv_sig := ""
var _bump := false
var _hint: Label
var _title: Label
var _head: HBoxContainer
var _bar: HFlowContainer
var _bottom: HBoxContainer
var _right: VBoxContainer
var _scroll: ScrollContainer     ## the body scrolls when the desk would be taller than the room above the console (it must never cover the key)
var _body: VBoxContainer
var _scen: VBoxContainer       ## L33: one row per scenario under the strip chart (levelView.scenarios)
var _scen_sig := ""

static func T(k: String) -> String: return EqVerb.adapt(S.get(k, k))

func _init() -> void:
	name = "ControlPanel"; mouse_filter = Control.MOUSE_FILTER_PASS; EqTheme.wheel_sink(self)
	var sb := EqTheme.porcelain_sb(4, 6.0); add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 4); add_child(vb)
	var head := HBoxContainer.new(); vb.add_child(head)
	_title = EqTheme.label(T("TITLE"), 12, EqTheme.INK, "semi"); _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(_title)
	stop_key = EqTheme.key_button(T("STOP"), false, 12); stop_key.name = "StopKey"; stop_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER; stop_key.custom_minimum_size = Vector2(0, 40); stop_key.tooltip_text = T("STOP_HINT"); stop_key.visible = false
	stop_key.pressed.connect(func(): if app_ref != null and app_ref.chrome != null: app_ref.chrome.stop_and_edit())
	head.add_child(stop_key)
	_head = head; head.custom_minimum_size = Vector2(0, 46)   # the Stop key's row is always reserved: showing or hiding Stop never moves the dials or the chart
	_scroll = ScrollContainer.new(); _scroll.name = "Body"; _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_child(_scroll)
	# the hint line sits under the scrolling body, never inside it: the "Dials are locked" sentence and the Stop key stay on the panel at every size (round 7: cut off at 1280x800)
	_hint = EqTheme.label(T("HINT"), 12, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.35), "sans"); _hint.name = "Hint"; _hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _hint.custom_minimum_size = Vector2(120, 44); _hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_hint)
	_body = VBoxContainer.new(); _body.add_theme_constant_override("separation", 4); _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _scroll.add_child(_body)
	chart = Chart.new(); chart.custom_minimum_size = Vector2(300, 170); chart.size_flags_vertical = Control.SIZE_EXPAND_FILL; _body.add_child(chart)
	_scen = VBoxContainer.new(); _scen.name = "Scenarios"; _scen.add_theme_constant_override("separation", 1); _scen.visible = false; _body.add_child(_scen)
	_bottom = HBoxContainer.new(); _bottom.add_theme_constant_override("separation", 6); _body.add_child(_bottom)
	var fp := PanelContainer.new(); fp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fsb := EqTheme.porcelain_sb(4, 4.0); fsb.bg_color = EqTheme.PORCELAIN.darkened(0.06); fsb.border_color = EqTheme.INK; fp.add_theme_stylebox_override("panel", fsb); _bottom.add_child(fp)
	var fv := VBoxContainer.new(); fv.add_theme_constant_override("separation", 0); fp.add_child(fv)
	_bar = HFlowContainer.new(); _bar.add_theme_constant_override("h_separation", 3); _bar.add_theme_constant_override("v_separation", 3); fv.add_child(_bar)
	_right = VBoxContainer.new(); _right.add_theme_constant_override("separation", 6); _bottom.add_child(_right)
	nix = Nixie.new(); _right.add_child(nix)
	bump_key = EqTheme.key_button(T("BUMP"), false, 14); bump_key.custom_minimum_size = Vector2(0, 38); bump_key.tooltip_text = T("BUMP_HINT"); bump_key.visible = false
	bump_key.pressed.connect(func(): _bump = not _bump; _apply_bump()); bump_key.mouse_entered.connect(func(): _hint.text = T("BUMP_HINT")); _right.add_child(bump_key)

	if plain(): _plain_desk(fp)

## Round two (1224): the one figure the job is about stands first and large, then the trace, the cases as lines, and the dials without their frames and tapes.
static func plain() -> bool: return GlassSkin.on() and not CbLayout.phone
var _hero: HBoxContainer
func _plain_desk(fp: PanelContainer) -> void:
	_title.label_settings = EqTheme.settings(20, EqTheme.INK, "semi"); _scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER   # a bar that comes and goes re-wraps the rows
	_body.add_theme_constant_override("separation", 10)
	_hero = HBoxContainer.new(); _hero.name = "Hero"; _hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _hero.add_theme_constant_override("separation", 16); _head.add_child(_hero); _head.move_child(_hero, 0); _title.visible = false; _head.custom_minimum_size.y = 66   # the figure is the panel's heading; Stop keeps its place beside it
	nix.reparent(_hero, false); nix.plain = true; nix.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nix.custom_minimum_size = Vector2(170, 66)
	bump_key.reparent(_hero, false); EqTheme.as_link(bump_key, 17); bump_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right.visible = false
	fp.add_theme_stylebox_override("panel", StyleBoxEmpty.new()); _bar.add_theme_constant_override("h_separation", 6)
	_scen.add_theme_constant_override("separation", 0)
	_hint.custom_minimum_size.y = 44; _hint.label_settings = EqTheme.settings(16, EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.25), "sans")

func _apply_bump() -> void:
	chart.bump_mode = _bump and view.has("bump")
	bump_key.text = T("BACK") if chart.bump_mode else T("BUMP")
	_title.text = T("BUMP_TITLE") if chart.bump_mode else T("TITLE")
	if plain():
		bump_key.text = bump_key.text.capitalize(); _title.text = _title.text.capitalize()
		_hint.modulate.a = 0.0 if _hint.text == T("HINT") or _hint.text == T("BUMP_HINT") else 1.0   # how a knob turns is learnt once (the coach says it, and each knob's tooltip)
	chart.queue_redraw()

## Compact sizing for a phone: smaller chart.
var avail := 560.0
var pw := 620.0
func fit(h: float, w: float, narrow: bool) -> void:
	avail = h; pw = w; _size_chart(); _fit_scroll.call_deferred(); _settle.call_deferred()
	_hint.visible = not narrow or true
func _chrome_h() -> float:   ## head row + hint line + the vbox gaps and the panel's own margins
	return (_head.get_combined_minimum_size().y if _head != null else 36.0) + (_hint.get_combined_minimum_size().y if _hint != null else 34.0) + 8.0 + 14.0
func _size_chart() -> void:
	# the chart takes what the dials, the Nixie and (L33) the voting strip leave of the room above the console: measured from the laid-out rows, not guessed
	var room := avail - _chrome_h()
	var below := _bottom.get_combined_minimum_size().y + 4.0
	if _hero != null: below += 24.0
	if _scen.visible: below += _scen.get_combined_minimum_size().y + 4.0
	var least := 70.0
	if plain() and _scen.visible:   # L33 on a short window: the trace stays readable and the dials stand right under it; the cases follow, on the wheel
		var tight := room - below < 110.0; least = 130.0
		_body.move_child(_scen, _body.get_child_count() - 1 if tight else chart.get_index() + 1)
	chart.custom_minimum_size = Vector2(300, clampf(room - below, least, 230.0))
func _settle() -> void:
	_size_chart(); _fit_scroll()
	await get_tree().process_frame
	if is_inside_tree(): _size_chart(); _fit_scroll()
func _fit_scroll() -> void:
	if _scroll == null: return
	var want := _body.get_combined_minimum_size().y
	if plain() and (view.has("ponr") or view.has("scenarios")): want = maxf(want, avail - _chrome_h())   # L33: the cases arrive with the first run: their room is there from the start, so nothing under them moves
	_scroll.custom_minimum_size.y = maxf(minf(want, avail - _chrome_h()), 100.0)
func _unused(chart_h: float, narrow: bool) -> void:
	chart.custom_minimum_size = Vector2(300, chart_h)
	if narrow:
		_right.custom_minimum_size = Vector2(150, 0)

func set_view(d: Dictionary) -> void:
	var prev_sig := _dial_sig
	view = d
	var dials: Array = d.get("dials", [])
	var sig := ""
	for x in dials: sig += "%s|%s|%s|%s;" % [x.get("key", ""), x.get("label", ""), x.get("min", 0), x.get("max", 1)]
	if sig != prev_sig: _build_dials(dials); _dial_sig = sig; _bump = false
	for x in dials:
		var k = knobs.get(str(x.key))
		if k == null: continue
		var v := float(x.get("value", 0.0)); var ch: Array = x.get("choices", [])
		if not ch.is_empty(): v -= float(x.get("min", 0.0))
		if k is Knob and ((k as Knob)._drag or not (k as Knob)._timer.is_stopped()): continue
		if absf(k.value - v) > 1e-9: k.set_value(v)
	var li0 = PaperStrings.q(app_ref, "levelInfo") if app_ref != null else {}
	var ph0 := str(li0.get("phase", "design")) if li0 is Dictionary else "design"
	var locked := ph0 == "shift" or ph0 == "firstrun"   # one rule for every dial: nothing turns while a run shows
	for kk in knobs: (knobs[kk] as Control).set("editable", not locked); if knobs[kk] is Knob: (knobs[kk] as Knob).lock_reason = T("LOCKED"); (knobs[kk] as Control).modulate = Color(1, 1, 1, 0.6 if locked else 1.0); (knobs[kk] as Control).queue_redraw()
	stop_key.visible = locked
	if locked: _hint.text = T("LOCKED")
	elif _hint.text == T("LOCKED"): _hint.text = T("HINT")
	_build_scenarios(d)
	_size_chart(); _fit_scroll()
	_settle.call_deferred()   # the dials' rows and the strip settle a frame late
	var psig := str((d.get("series", {}) as Dictionary).get("pv", []).hash()) if d.get("series") is Dictionary else ""
	if psig != _pv_sig and _bump: _bump = false   # a new run: back to the loop trace
	_pv_sig = psig
	chart.set_data(d)
	var li = PaperStrings.q(app_ref, "levelInfo") if app_ref != null else {}
	var gok := true; var gn := 0
	nix.stale = li is Dictionary and str(li.get("phase", "")) == "design"   # the dials are being edited: the tube still shows the last run
	if li is Dictionary: for g in li.get("goals", []): if g is Dictionary: gn += 1; if not bool(g.get("met", false)): gok = false
	nix.goals_ok = gok and gn > 0
	var sr = d.get("series", {})
	nix.ran = sr is Dictionary and (sr.get("t", []) as Array).size() >= 2   # no trace yet: the star line stays dim
	nix.set_data(d.get("metric", {}))
	bump_key.visible = d.has("bump")
	_apply_bump()

func _build_dials(dials: Array) -> void:
	for c in _bar.get_children(): _bar.remove_child(c); c.queue_free()
	knobs = {}
	for x in dials:
		var key := str(x.key); var lab := str(x.get("label", key)); var ch: Array = x.get("choices", [])
		var lo := float(x.get("min", 0.0)); var hi := float(x.get("max", 1.0)); var st := float(x.get("step", 1.0))
		var w: Control
		if not ch.is_empty():
			var sw := Selector.new(); sw.setup(lab, ch, float(x.get("value", lo)) - lo)
			sw.committed.connect(func(v: float): dial_set.emit(key, lo + v))
			w = sw
		else:
			var kn := Knob.new(); kn.app = _app()
			var whole := st >= 1.0 and is_equal_approx(st, roundf(st)) and is_equal_approx(lo, roundf(lo))
			kn.setup(lab, str(x.get("unit", "")), lo, hi, st, st, float(x.get("value", lo)), whole)
			kn.committed.connect(func(v: float): dial_set.emit(key, v))
			w = kn
		w.tooltip_text = lab
		w.mouse_entered.connect(func(): if not plain(): _hint.text = lab)
		w.focus_entered.connect(func(): if not plain(): _hint.text = lab)
		knobs[key] = w
		# every dial sits in its own ruled cell, label inside it: with the labels at the foot of the dial a wrapped row read as "this label belongs to the knob under it" (round 7)
		var cell := PanelContainer.new(); cell.name = "Cell_" + key; var csb := StyleBoxFlat.new(); csb.bg_color = Color(1, 1, 1, 0.18); csb.border_color = Color(EqTheme.INK, 0.35); csb.set_border_width_all(1); csb.set_corner_radius_all(3); csb.set_content_margin_all(2)
		if plain(): csb.bg_color.a = 0.0; csb.set_border_width_all(0); csb.set_content_margin_all(0)
		cell.add_theme_stylebox_override("panel", csb); cell.mouse_filter = Control.MOUSE_FILTER_PASS; cell.add_child(w); _bar.add_child(cell)

## The voting strip: per scenario its sensors (a failed one is a red X), the votes that fired against the votes needed, a TRIP stamp with its time, and the outcome.
func _build_scenarios(d: Dictionary) -> void:
	var sc = d.get("scenarios")
	var sig := JSON.stringify(sc)
	if sig == _scen_sig: return
	_scen_sig = sig
	for c in _scen.get_children(): c.queue_free()
	if not (sc is Array) or (sc as Array).is_empty(): _scen.visible = false; return
	_scen.visible = true
	if plain(): _plain_scenarios(d, sc); return
	_scen.add_child(EqTheme.label(T("SCN_TITLE"), 11, EqTheme.INK, "semi"))
	for r in sc:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 5); _scen.add_child(h)
		var nm := EqTheme.label(str(r.name), 11, EqTheme.INK, "semi"); nm.custom_minimum_size = Vector2(112, 0); nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(nm)
		var lamps := HBoxContainer.new(); lamps.add_theme_constant_override("separation", 3); h.add_child(lamps)
		for sn in r.sensors: var lp := Lamp.new(); lp.failed = bool(sn.failed); lp.reading = float(sn.reading); lp.tooltip_text = "%s %s" % [str(sn.id), "FAILED" if lp.failed else T("SCN_READS") % PaperStrings.num(lp.reading)]; lamps.add_child(lp)
		var need := int(r.need); var fired := int(r.votes)
		var vt := EqTheme.label("%d/%d" % [fired, need], 11, EqTheme.INK if fired >= need else EqTheme.PEN_RED, "mono_bold"); vt.custom_minimum_size = Vector2(30, 0); vt.tooltip_text = T("SCN_VOTES") % [fired, need]; vt.mouse_filter = Control.MOUSE_FILTER_STOP; h.add_child(vt)
		var tripped := bool(r.tripped)
		var st := EqTheme.label((T("SCN_TRIP") % str(int(round(float(r.trippedAt))))) if tripped else T("SCN_NOTRIP"), 11, Color("#FFFFFF") if tripped else EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.4), "mono_bold")
		var sp := PanelContainer.new(); var ssb := StyleBoxFlat.new(); ssb.bg_color = Color("#B33A2E") if tripped else Color(0, 0, 0, 0); ssb.set_content_margin_all(2); ssb.set_corner_radius_all(2); sp.add_theme_stylebox_override("panel", ssb); sp.add_child(st); sp.custom_minimum_size = Vector2(70, 0); h.add_child(sp)
		var pkv := float(r.get("peakC", 0.0)); var hot := pkv >= float(d.get("limitC", 1e9))
		var pk := EqTheme.label("%.0f °C · %d s" % [pkv, int(round(float(r.get("lagS", 0.0))))], 11, EqTheme.PEN_RED if hot else EqTheme.INK, "mono_bold"); pk.custom_minimum_size = Vector2(88, 0)
		pk.tooltip_text = str(T("SCN_PEAK") % ("%.1f" % pkv)) + " · " + str(T("SCN_LAG") % str(int(round(float(r.get("lagS", 0.0)))))); pk.mouse_filter = Control.MOUSE_FILTER_STOP; h.add_child(pk)
		var oc := EqTheme.label(str(r.outcome).split(":")[0], 11, EqTheme.PEN_RED if str(r.get("outcomeKey", "")) in ["missed", "false_trip"] else EqTheme.INK, "sans"); oc.tooltip_text = str(r.outcome); oc.mouse_filter = Control.MOUSE_FILTER_STOP; oc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; oc.custom_minimum_size = Vector2(50, 0); oc.clip_text = true; h.add_child(oc)

	var po = d.get("ponr")
	if po is Array and not (po as Array).is_empty():
		var parts: Array = []
		for r in po: parts.append("%s %s" % [str(r.label), (T("PONR_NONE") if float(r.limitC) < 0.0 else "%d °C" % int(r.limitC))])
		var pl := EqTheme.label(T("PONR") + " · ".join(parts), 11, EqTheme.INK, "semi"); pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.tooltip_text = str(d.get("ponrNote", "")); pl.mouse_filter = Control.MOUSE_FILTER_STOP; _scen.add_child(pl)

## A case a line: its name with one dim line under it, the sensors, and one word for how it ended.
func _plain_scenarios(d: Dictionary, sc: Array) -> void:
	var soft := EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.22)
	for r in sc:
		var h := HBoxContainer.new(); h.name = "Case"; h.add_theme_constant_override("separation", 12); h.custom_minimum_size.y = 44; h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _scen.add_child(h)
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -3); h.add_child(v)
		v.add_child(EqTheme.label(str(r.name), 18, EqTheme.INK, "semi"))
		var hot := float(r.get("peakC", 0.0)) >= float(d.get("limitC", 1e9)); var lag := int(round(float(r.get("lagS", 0.0))))
		var dim := EqTheme.label("%.0f °C · %s · %d s lag" % [float(r.get("peakC", 0.0)), ("tripped at %d s" % int(round(float(r.trippedAt)))) if bool(r.tripped) else "no trip", lag], 16, EqTheme.PEN_RED if hot else soft, "sans"); dim.name = "Dim"; v.add_child(dim)
		var lamps := HBoxContainer.new(); lamps.add_theme_constant_override("separation", 3); h.add_child(lamps); lamps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for sn in r.sensors: var lp := Lamp.new(); lp.failed = bool(sn.failed); lp.reading = float(sn.reading); lp.tooltip_text = "%s %s" % [str(sn.id), "FAILED" if lp.failed else T("SCN_READS") % PaperStrings.num(lp.reading)]; lamps.add_child(lp)
		lamps.tooltip_text = T("SCN_VOTES") % [int(r.votes), int(r.need)]
		var bad := str(r.get("outcomeKey", "")) in ["missed", "false_trip"]
		var oc := EqTheme.label(str(r.outcome).split(":")[0], 17, EqTheme.PEN_RED if bad else EqTheme.PEN_GREEN, "semi"); oc.name = "Status"; oc.tooltip_text = str(r.outcome); oc.mouse_filter = Control.MOUSE_FILTER_STOP; oc.custom_minimum_size.x = 150; oc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; oc.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(oc)
	var po = d.get("ponr")
	if po is Array and not (po as Array).is_empty():
		var parts: Array = []
		for r in po: parts.append("%s %s" % [str(r.label), (T("PONR_NONE") if float(r.limitC) < 0.0 else "%d °C" % int(r.limitC))])
		var pl := EqTheme.label("No return above: " + ", ".join(PackedStringArray(parts)), 16, soft, "sans"); pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.tooltip_text = T("PONR") + str(d.get("ponrNote", "")); pl.mouse_filter = Control.MOUSE_FILTER_STOP; _scen.add_child(pl)

class Lamp extends Control:
	var failed := false
	var reading := 0.0
	func _init() -> void: custom_minimum_size = Vector2(16, 16); mouse_filter = Control.MOUSE_FILTER_STOP
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 7.0, Color("#1E2A2E")); draw_circle(c, 5.5, Color("#B33A2E") if failed else EqTheme.TEAL)
		if failed:
			draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), Color("#FFFFFF"), 2.0); draw_line(c + Vector2(-4, 4), c + Vector2(4, -4), Color("#FFFFFF"), 2.0)

var app_ref = null
func _app(): return app_ref

# ---------------------------------------------------------------------------------------------------------------- the strip chart
class Chart extends Control:
	var d := {}
	var bump_mode := false
	const GRAPHITE := Color("#4A4A48")
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; clip_contents = true
	func set_data(v: Dictionary) -> void: d = v; queue_redraw()

	static func _rng(arrs: Array) -> Vector2:
		var lo := INF; var hi := -INF
		for a in arrs: for v in a: lo = minf(lo, float(v)); hi = maxf(hi, float(v))
		if lo == INF: return Vector2(0, 1)
		if hi - lo < 1e-6: lo -= 0.5; hi += 0.5
		var pad := (hi - lo) * 0.08
		return Vector2(lo - pad, hi + pad)

	func _tx(v: float) -> String:
		if is_equal_approx(v, roundf(v)) or absf(v) >= 100.0: return str(int(round(v)))
		return ("%.1f" % v) if absf(v) >= 10.0 else ("%.2f" % v)

	func _draw() -> void:
		var f := EqTheme.font("mono"); var fs := EqTheme.fs(11); var calm := ControlPanel.plain()
		var pr := Rect2(40, 6, size.x - 40 - 36, size.y - 6 - 20)
		if calm: f = EqTheme.font("sans"); pr = Rect2(42, 26, size.x - 42 - 38, size.y - 26 - 22)   # the pens are named over the paper, never across the traces
		draw_rect(Rect2(Vector2.ZERO, size) if not calm else pr, EqTheme.GREENBAR_LIGHT)
		var nb := 8
		for i in range(nb):   # green-bar paper
			if i % 2 == 0 and not calm: draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * i / nb, pr.size.x, pr.size.y / nb), EqTheme.GREENBAR)
		var ser: Dictionary = d.get("series", {}); var lab: Dictionary = d.get("seriesLabels", {})
		var shared_axis := false
		for x in d.get("dials", []): if str(x.get("key", "")) == "tripC": shared_axis = true
		var t: Array; var pv: Array; var sp: Array; var op: Array; var extras := {}
		var base_op_pct := true
		if bump_mode:
			var b: Dictionary = d.bump; t = b.t; pv = b.pv; sp = []; op = b.op
		else:
			t = ser.get("t", []); pv = ser.get("pv", []); sp = ser.get("sp", []); op = ser.get("op", [])
			for k in ser: if not ["t", "pv", "sp", "op"].has(k): extras[k] = ser[k]
		var empty := t.size() < 2 or pv.is_empty()
		var yr := Vector2(0, 1)
		if not empty:
			var parts: Array = [pv, sp]
			if not bool(d.get("extrasPct", false)):   # percent pens (a flow in % of range) ride the 0-100 % axis with the valve, so the PV axis stays tight on the PV (L32: the bed deviation was invisible on a flow-wide scale)
				for k in extras: parts.append(extras[k])
			if shared_axis and not bump_mode: parts.append(op)
			yr = _rng(parts)
		var t0 := 0.0; var t1 := 1.0
		if not empty: t0 = float(t[0]); t1 = maxf(float(t[t.size() - 1]), t0 + 1e-6)
		for i in range(nb + 1):   # grid + left scale
			if calm and i % 4 != 0: continue
			var y := pr.position.y + pr.size.y * i / nb
			draw_line(Vector2(pr.position.x, y), Vector2(pr.end.x, y), Color(EqTheme.INK, 0.12), 1.0)
		for i in range(0, nb + 1, 4 if calm else 2):
			var y2 := pr.position.y + pr.size.y * i / nb
			if not empty: EqTheme.ds(self, f, Vector2(2, y2 + 4), _tx(yr.y - (yr.y - yr.x) * i / nb), HORIZONTAL_ALIGNMENT_LEFT, 38, fs, EqTheme.PEN_BLUE)
			if not shared_axis or bump_mode: EqTheme.ds(self, f, Vector2(pr.end.x + 3, y2 + 4), str(100 - int(100.0 * i / nb)), HORIZONTAL_ALIGNMENT_LEFT, 34, fs, EqTheme.PEN_RED)
		var nt := 5
		for i in range(nt + 1):
			var x := pr.position.x + pr.size.x * i / nt
			draw_line(Vector2(x, pr.position.y), Vector2(x, pr.end.y), Color(EqTheme.INK, 0.12), 1.0)
			if not empty: EqTheme.ds(self, f, Vector2(x - 20, size.y - 5), str(int(round(t0 + (t1 - t0) * i / nt))), HORIZONTAL_ALIGNMENT_CENTER, 40, fs, EqTheme.INK)
		if not calm: draw_rect(pr, Color(EqTheme.INK, 0.5), false, 1.5)
		if empty:
			var msg := ControlPanel.T("EMPTY")
			EqTheme.ds(self, EqTheme.font("semi"), Vector2(pr.position.x, pr.position.y + pr.size.y * 0.5 + 5), msg, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, EqTheme.fs(15), Color(EqTheme.INK, 0.55))
			return
		var X := func(i: int) -> float: return pr.position.x + pr.size.x * (float(t[i]) - t0) / (t1 - t0)
		var Yv := func(v: float) -> float: return pr.end.y - pr.size.y * (v - yr.x) / (yr.y - yr.x)
		var Yp := func(v: float) -> float: return pr.end.y - pr.size.y * clampf(v, 0.0, 100.0) / 100.0
		var pen := func(a: Array, ymap: Callable, col: Color, w: float, dashed := false) -> void:
			if a.size() < 2: return
			var pts := PackedVector2Array()
			for i in range(mini(a.size(), t.size())): pts.append(Vector2(X.call(i), ymap.call(float(a[i]))))
			if dashed:
				for i in range(0, pts.size() - 1, 2): draw_line(pts[i], pts[i + 1], col, w, true)
			else: draw_polyline(pts, col, w, true)
		if shared_axis and not bump_mode: pen.call(op, Yv, EqTheme.PEN_RED, 1.8)
		elif bump_mode or not op.is_empty(): pen.call(op, Yp, EqTheme.PEN_RED, 1.8)
		var ecol := [EqTheme.PEN_GREEN, Color("#8A5BA8")]; var ei := 0
		for k in extras: pen.call(extras[k], Yp if bool(d.get("extrasPct", false)) else Yv, ecol[ei % 2], 1.5); ei += 1
		if not bump_mode:
			# the setpoint is a dashed pen; stepped sp is drawn as a straight dashed run
			if sp.size() >= 2:
				var pts := PackedVector2Array()
				for i in range(mini(sp.size(), t.size())): pts.append(Vector2(X.call(i), Yv.call(float(sp[i]))))
				var acc := 0.0; var on := true
				for i in range(pts.size() - 1):
					var seg := pts[i + 1] - pts[i]; var len := seg.length()
					var p := 0.0
					while p < len:
						var step := minf(6.0 - acc, len - p)
						if on: draw_line(pts[i] + seg * (p / maxf(len, 1e-6)), pts[i] + seg * ((p + step) / maxf(len, 1e-6)), EqTheme.INK, 1.5, true)
						p += step; acc += step
						if acc >= 6.0: acc = 0.0; on = not on
		pen.call(pv, Yv, EqTheme.PEN_BLUE, 2.2)
		# legend: pen names from seriesLabels (never assumed)
		var lx := pr.position.x + 6; var ly := pr.position.y + 12
		var lf := EqTheme.font("semi"); var ls := EqTheme.fs(12)
		if calm: ly = 17.0; lx = 4.0
		var legs: Array = []
		if bump_mode: legs = [["pv", EqTheme.PEN_BLUE], ["op", EqTheme.PEN_RED]]
		else:
			legs = [["pv", EqTheme.PEN_BLUE], ["sp", EqTheme.INK], ["op", EqTheme.PEN_RED]]
			var ei2 := 0
			for k in extras: legs.append([k, ecol[ei2 % 2]]); ei2 += 1
		for g in legs:
			var txt := str(lab.get(g[0], str(g[0]).to_upper())) if not bump_mode or g[0] != "pv" else str(lab.get("pv", "PV"))
			var wd := lf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
			if lx + wd + 24 > pr.end.x + (30.0 if calm else 0.0): lx = pr.position.x + 6; ly += 15
			if not calm or ly > 18.0: draw_rect(Rect2(lx - 2, ly - 11, wd + 26, 14), Color(EqTheme.GREENBAR_LIGHT, 0.85))
			draw_line(Vector2(lx, ly - 4), Vector2(lx + 16, ly - 4), g[1], 2.5)
			EqTheme.ds(self, lf, Vector2(lx + 19, ly), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, EqTheme.INK)
			lx += wd + 34
		if bump_mode:
			var fit: Dictionary = d.bump.get("fit", {})
			var th := float(fit.get("theta", 0.0)); var tau := float(fit.get("tau", 0.0)); var K := float(fit.get("K", 0.0))
			var xth := pr.position.x + pr.size.x * (t0 + th - t0) / (t1 - t0)
			var xtau := pr.position.x + pr.size.x * (th + tau - t0) / (t1 - t0)
			var y63 := pr.end.y - pr.size.y * ((float(pv[0]) + 0.632 * (float(pv[pv.size() - 1]) - float(pv[0]))) - yr.x) / (yr.y - yr.x)
			for xx in [xth, xtau]:
				for yy in range(int(pr.position.y), int(pr.end.y), 8): draw_line(Vector2(xx, yy), Vector2(xx, yy + 4), GRAPHITE, 1.2)
			for xx in range(int(xth), int(pr.end.x), 8): draw_line(Vector2(xx, y63), Vector2(xx + 4, y63), GRAPHITE, 1.2)
			draw_arc(Vector2(xtau, y63), 5, 0, TAU, 16, GRAPHITE, 1.5)
			var nf := EqTheme.font("semi"); var nsz := EqTheme.fs(15)
			var nx := pr.end.x - 150.0; var ny := pr.end.y - 66.0
			draw_set_transform(Vector2(nx, ny), -0.05, Vector2.ONE)
			EqTheme.ds(self, nf, Vector2(0, 0), "K = %s" % _tx2(K), HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, GRAPHITE)
			EqTheme.ds(self, nf, Vector2(0, 18), "τ = %s s" % _tx2(tau), HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, GRAPHITE)
			EqTheme.ds(self, nf, Vector2(0, 36), "θ = %s s" % _tx2(th), HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, GRAPHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			EqTheme.ds(self, nf, Vector2(xth + 3, pr.end.y - 4), "θ", HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, GRAPHITE)
			EqTheme.ds(self, nf, Vector2(xtau + 3, pr.end.y - 4), "θ+τ", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(12), GRAPHITE)

	func _tx2(v: float) -> String: return "%.2f" % v if absf(v) < 10.0 else "%.1f" % v

# ---------------------------------------------------------------------------------------------------------------- Nixie metric counter
class Nixie extends Control:
	var m := {}
	var goals_ok := false
	var ran := true
	var stale := false
	func _init() -> void: custom_minimum_size = Vector2(170, 96); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_data(v: Dictionary) -> void: m = v; queue_redraw()
	static func fmt(v: float) -> String: return CbKit.num(v, 0) if absf(v) >= 100.0 else ("%.1f" % v)   # thousands separated: 1,562,000 reads at a glance
	var plain := false
	func _draw_plain() -> void:   # the caption, the figure, what three flasks ask
		if m.is_empty(): return
		var v := float(m.get("value", 0.0)); var s3 := float(m.get("star3", 0.0)); var met := v <= s3 and v > 0.0 and goals_ok and ran
		var sans := EqTheme.font("sans"); var semi := EqTheme.font("semi"); var soft := EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.22)
		var txt := fmt(v) if ran else "not run yet"; var nsz := 38 if ran else 26; var tw := semi.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz).x
		EqTheme.ds(self, semi, Vector2(0, 36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, EqTheme.INK if ran else soft)
		if ran: EqTheme.ds(self, sans, Vector2(tw + 8, 36), str(m.get("unit", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, soft)
		EqTheme.ds(self, sans, Vector2(0, 60), "%s%s. Three flasks: %s or less" % [Knob.say(str(m.get("label", ""))), ", last run" if stale and ran else "", fmt(s3)], HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(16), EqTheme.PEN_GREEN if met else soft)
	func _draw() -> void:
		if plain: _draw_plain(); return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#14100E")); draw_rect(Rect2(Vector2.ZERO, size), Color("#5A4A3A"), false, 2.0)
		if m.is_empty(): return
		var lf := EqTheme.font("dymo"); var lsz := EqTheme.fs(12)
		var lt := str(m.get("label", "")).to_upper(); var lw := minf(lf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz).x + 8.0, size.x - 8.0)
		draw_rect(Rect2(4, 4, lw, 21), EqTheme.DYMO_TAPE); EqTheme.ds(self, lf, Vector2(8, 20), lt, HORIZONTAL_ALIGNMENT_LEFT, lw - 6.0, lsz, EqTheme.DYMO_TEXT)
		var v := float(m.get("value", 0.0)); var s3 := float(m.get("star3", 0.0)); var met := v <= s3 and v > 0.0
		var nf := EqTheme.font("mono_bold"); var nsz := EqTheme.fs(32)
		var txt := fmt(v); var un := str(m.get("unit", ""))
		var uw0 := EqTheme.font("sans").get_string_size(" " + un, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(12)).x
		var tw := nf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz).x
		while tw + uw0 + 12.0 > size.x and nsz > 14: nsz -= 2; tw = nf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz).x   # the whole reading and its unit fit the tube
		var base := Vector2(maxf(6.0, (size.x - tw - uw0) * 0.5), 58.0)
		var glow := Color("#FF7A1A")
		for o in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			EqTheme.ds(self, nf, base + o, txt, HORIZONTAL_ALIGNMENT_LEFT, size.x, nsz, Color(glow, 0.28))
		EqTheme.ds(self, nf, base, txt, HORIZONTAL_ALIGNMENT_LEFT, size.x, nsz, Color("#FFB070"))
		if stale and ran: EqTheme.ds(self, EqTheme.font("dymo"), Vector2(size.x - 66.0, 16.0), "LAST RUN", HORIZONTAL_ALIGNMENT_LEFT, 62.0, EqTheme.fs(11), Color("#C0805A"))
		EqTheme.ds(self, EqTheme.font("sans"), Vector2(base.x + tw + 4, base.y), un, HORIZONTAL_ALIGNMENT_LEFT, size.x - base.x - tw - 4, EqTheme.fs(12), Color("#C0805A"))
		# the third-star line lights only when the goals are met as well; a metric under the line with goals open is "metric only"
		var sc := EqTheme.AMBER if (met and goals_ok and ran) else Color("#7A6A58")
		if not ran: sc = Color("#5A4E40")
		var line := ("★★★ ≤ %s" % fmt(s3)) if not (met and not goals_ok and ran) else ("metric only ≤ %s" % fmt(s3))
		EqTheme.ds(self, EqTheme.font("semi"), Vector2(8, 84), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 10, EqTheme.fs(14), sc)

# ---------------------------------------------------------------------------------------------------------------- rotary selector switch
class Selector extends Control:
	signal committed(value: float)
	var label := ""
	var choices: Array = []
	var value := 0.0
	var lo := 0.0
	var editable := true
	func _init() -> void: custom_minimum_size = Vector2(176, 132); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func setup(l: String, ch: Array, v: float) -> void: label = l; choices = ch; set_value(v)
	func set_value(v: float) -> void: value = clampf(roundf(v), 0.0, maxf(choices.size() - 1, 0)); queue_redraw()
	func _c() -> Vector2: return Vector2(34.0, 60.0)
	func _tag(i: int) -> Rect2:
		if ControlPanel.plain(): return Rect2(6.0, 6.0 + i * minf(32.0, 92.0 / maxf(choices.size(), 1)), size.x - 12.0, minf(30.0, 92.0 / maxf(choices.size(), 1) - 2.0))
		var n := choices.size(); var gap := 22.0
		var y0 := 60.0 - gap * (n - 1) * 0.5
		var w := maxf(28.0, EqTheme.font("dymo").get_string_size(str(choices[i]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(12)).x + 10.0)
		return Rect2(Vector2(66.0, y0 + gap * i - 10.5), Vector2(minf(w, size.x - 68.0), 21))
	func _ang(i: int) -> float:
		var r := _tag(i); var d := (r.position + Vector2(0, 10.5)) - _c()
		return atan2(d.x, -d.y)
	func _step(dir: int) -> void:
		var n := choices.size(); if n == 0: return
		set_value(float(posmod(int(value) + dir, n))); committed.emit(value)
	func _gui_input(e: InputEvent) -> void:
		if not editable: return
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT:
				grab_focus()
				for i in choices.size():
					if _tag(i).grow(3).has_point(e.position): set_value(float(i)); committed.emit(value); accept_event(); return
				if (e.position - _c()).length() <= 30.0: _step(1); accept_event()
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _step(1); accept_event()
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _step(-1); accept_event()
		elif e.is_action_pressed("ui_right") or e.is_action_pressed("ui_up"): _step(1); accept_event()
		elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_down"): _step(-1); accept_event()
		elif e.is_action_pressed("ui_accept"): _step(1); accept_event()
	func _draw() -> void:
		if ControlPanel.plain():   # the choices as lines, the one in use lit
			var sf := EqTheme.font("semi")
			for i in choices.size():
				var tr := _tag(i); var sel := i == int(value)
				if sel: draw_style_box(HoloTheme.box(Color(EqTheme.TEAL, 0.26), HoloTheme.TEAL_HI, 1, 6, 0), tr)
				EqTheme.ds(self, sf, Vector2(tr.position.x, tr.get_center().y + 6.0), Knob.say(str(choices[i])), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, EqTheme.fs(17), EqTheme.INK if sel else EqTheme.INK.lerp(EqTheme.PORCELAIN, 0.35))
			if has_focus(): draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(1, 0.9, 0.25, 0.9), false, 2.0)
			Knob.plain_caption(self, label); return
		var c := _c(); var R := 22.0
		draw_circle(c + Vector2(0, 2.5), R, Color(0, 0, 0, 0.25)); draw_circle(c, R, EqTheme.BAKELITE); draw_circle(c, R * 0.6, EqTheme.BAKELITE.lightened(0.07))
		draw_arc(c, R - 1.0, deg_to_rad(200.0), deg_to_rad(320.0), 14, Color(1, 1, 1, 0.16), 2.0, true)
		var a := _ang(int(value)); var pd := Vector2(sin(a), -cos(a))
		var perp := Vector2(-pd.y, pd.x)   # a pointer bar like a rotary switch
		draw_colored_polygon(PackedVector2Array([c + pd * (R + 3.0) + perp * 3.0, c + pd * (R + 3.0) - perp * 3.0, c - pd * 4.0 - perp * 4.0, c - pd * 4.0 + perp * 4.0]), Color("#F4EEE2"))
		draw_circle(c, 3.0, EqTheme.BAKELITE.darkened(0.2))
		if has_focus(): draw_arc(c, R + 6.0, 0.0, TAU, 48, EqTheme.TEAL, 3.0, true)
		var lf := EqTheme.font("dymo"); var ls := EqTheme.fs(12)
		for i in choices.size():
			var r := _tag(i); var on := i == int(value)
			draw_rect(r, EqTheme.DYMO_TAPE if on else Color("#3A3A3A"))
			EqTheme.ds(self, lf, r.position + Vector2(4, 16.5), str(choices[i]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 4, ls, EqTheme.AMBER if on else Color("#9A9A9A"))
		var lt := label.to_upper(); var words := lt.split(" ", false); var lines: Array = [lt]
		if lf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x + 10.0 > size.x and words.size() > 1:
			var best := 1; var bd := 1e9
			for i in range(1, words.size()):
				var l1 := " ".join(words.slice(0, i)); var l2 := " ".join(words.slice(i))
				var dd := absf(lf.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x - lf.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x)
				if dd < bd: bd = dd; best = i
			lines = [" ".join(words.slice(0, best)), " ".join(words.slice(best))]
		for i in lines.size():
			var tx: String = lines[i]
			var lw := minf(lf.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(13)).x + 10.0, size.x)
			var lr := Rect2((size.x - lw) * 0.5, size.y - 23.0 - (lines.size() - 1 - i) * 22.0, lw, 21.0)
			draw_rect(lr, EqTheme.DYMO_TAPE); EqTheme.ds(self, lf, lr.position + Vector2(5, 16.0), tx, HORIZONTAL_ALIGNMENT_LEFT, lw - 6.0, EqTheme.fs(13), EqTheme.DYMO_TEXT)
