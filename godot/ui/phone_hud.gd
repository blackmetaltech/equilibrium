class_name PhoneHud
extends Control
## Phone pass 3: the HUD of a landscape phone (thumbs at the two bottom corners). The desktop console (radio, alarm line, strip chart, key switch, speed dial)
## is hidden on a phone; its widgets keep running underneath and stay the one source of truth, this layer only shows them in phone form:
##   top left   the notebook tab (job name; the console's slot) and the goal lamp beside it
##   top right  Fit view, Hall / Table (look2), the gear
##   bottom left  the coach ticker (one line; red with "!!" when something is wrong) and one tool key: Parts while designing, Chart once the plant runs
##   bottom right the primary key for the phase (Commission, Run, Hold to stop, Retry, Next job), the speed key (1x 4x 16x) and pause, both only while it runs
## Drawers: the coach sheet (the whole line, why?, goals, what is lit, the log) on the left; the parts tray and the strip chart along the bottom above the clusters.
## One drawer at a time, and opening one closes the unit plates. Desktop and handheld never build this (EqConsole.layout).
## Design and measures: docs/look2/audit-1129/PHONE.md, "Pass 3".

const TAP := 62.4          ## 48 dp on the test phone
const GAP := 8.0
const PRIMARY_W := 220.0
const SPEED_W := 84.0
const TICKER_W := 400.0
const TOOL_W := 120.0
const HOLD_S := 0.6        ## the run is stopped by a hold, not a tap (a stray thumb must not throw a shift away)
const DRAWER_H := 240.0
const TAB_POS := Vector2(10.0, 10.0)   ## the notebook tab on a phone (desktop: 0, 0)
const TAB_W := 340.0                   ## its width on a phone (desktop 380)
const GOAL_W := 160.0

var app: CbApp
var ch: EqConsole
var ticker: Button
var _tick_lbl: Label
var _tick_dot: ColorRect
var _chev: Label
var tool_key: Button
var primary: Button
var speed_key: Button
var pause_key: Button
var goal_chip: Button
var fit_key: Button
var coach_sheet: PanelContainer
var chart_drawer: PanelContainer
var _chart: ChartRecorder
var drawer := ""           ## "", "coach", "chart", "parts"
var _hold_t := -1.0
var _held_fired := false
var _ring: Control
var _last_speed := 1
var _sheet_sig := ""
var qa_presses := 0        ## tests: primary actions fired
var qa_state: Array = []   ## tests: a canned primary state (the hold-to-stop key on a level that needs a built plant to reach its shift)

static func glass_sb(r := 10.0, alpha := 0.86) -> StyleBoxFlat:
	var g := StyleBoxFlat.new(); g.bg_color = Color(0.039, 0.063, 0.078, alpha); g.set_corner_radius_all(int(r))
	g.border_color = Color(0.97, 0.93, 0.86, 0.24); g.border_width_top = 1
	g.shadow_color = Color(0, 0, 0, 0.45); g.shadow_size = 10; g.shadow_offset = Vector2(0, 2)
	g.content_margin_left = 14; g.content_margin_right = 14; g.content_margin_top = 6; g.content_margin_bottom = 6
	return g

func _glass_key(text: String, nm: String) -> Button:
	var b := EqTheme.key_button(text, false, 17); b.name = nm
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := glass_sb(10.0, 0.86 if st != "pressed" else 0.95)
		if st == "focus": s.border_color = EqTheme.TEAL; s.set_border_width_all(2)
		b.add_theme_stylebox_override(st, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, EqTheme.TEXT)
	b.add_theme_color_override("font_disabled_color", Color(EqTheme.TEXT, 0.45))
	b.custom_minimum_size = Vector2(TAP, TAP)
	add_child(b)
	return b

func build() -> void:
	name = "PhoneHud"; mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ticker = _glass_key("", "Ticker"); ticker.alignment = HORIZONTAL_ALIGNMENT_LEFT; ticker.clip_text = true
	ticker.pressed.connect(func(): toggle_drawer("coach"))
	_tick_dot = ColorRect.new(); _tick_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tick_dot.size = Vector2(10, 10); ticker.add_child(_tick_dot)
	_tick_lbl = Label.new(); _tick_lbl.name = "TickerText"; _tick_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tick_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tick_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS; _tick_lbl.clip_text = true
	_tick_lbl.label_settings = EqStrings.ls(EqTheme.FLOOR, EqTheme.TEXT).duplicate(); ticker.add_child(_tick_lbl)
	_chev = EqTheme.label("›", 28, EqTheme.TEAL, "semi"); _chev.mouse_filter = Control.MOUSE_FILTER_IGNORE; _chev.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; ticker.add_child(_chev)
	tool_key = _glass_key("Parts", "ToolKey"); tool_key.pressed.connect(_tool)
	speed_key = _glass_key("1×", "SpeedKey"); speed_key.pressed.connect(_speed_next)
	pause_key = _glass_key("‖", "PauseKey"); pause_key.pressed.connect(_pause)
	primary = EqTheme.key_button("Commission", true, 20); primary.name = "PrimaryKey"; primary.custom_minimum_size = Vector2(PRIMARY_W, TAP); add_child(primary)
	primary.button_down.connect(_down); primary.button_up.connect(_up)
	_ring = Control.new(); _ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; _ring.draw.connect(_draw_ring); primary.add_child(_ring)
	goal_chip = _glass_key("Goal: not yet", "GoalChip"); goal_chip.pressed.connect(func(): toggle_drawer("coach"))
	fit_key = _glass_key("Fit", "FitKey"); fit_key.tooltip_text = "Frame the plant"; fit_key.pressed.connect(func(): if app.plant_world != null: app.plant_world._on_btn("frame"))
	coach_sheet = PanelContainer.new(); coach_sheet.name = "CoachSheet"; coach_sheet.mouse_filter = Control.MOUSE_FILTER_STOP; coach_sheet.visible = false; coach_sheet.clip_contents = true
	coach_sheet.add_theme_stylebox_override("panel", glass_sb(12.0, 0.94)); add_child(coach_sheet)
	chart_drawer = PanelContainer.new(); chart_drawer.name = "ChartDrawer"; chart_drawer.mouse_filter = Control.MOUSE_FILTER_STOP; chart_drawer.visible = false
	chart_drawer.add_theme_stylebox_override("panel", glass_sb(12.0, 0.92)); add_child(chart_drawer)
	var cv := VBoxContainer.new(); chart_drawer.add_child(cv)
	var chh := HBoxContainer.new(); cv.add_child(chh)
	var ct := EqTheme.label("Strip chart", 21, EqTheme.TEXT, "semi"); ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL; chh.add_child(ct)
	var cx := _key_in("Close", func(): toggle_drawer("")); chh.add_child(cx)
	_chart = ChartRecorder.new(); _chart.big = true; _chart.size_flags_vertical = Control.SIZE_EXPAND_FILL; _chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_child(_chart)
	layout()

func _key_in(text: String, cb: Callable) -> Button:
	var b := EqTheme.key_button(text, false, 17); b.custom_minimum_size = Vector2(TAP + 30.0, TAP); b.pressed.connect(cb); return b

# ---- geometry (chrome's coordinates: the safe area, 0,0 at its top left) -------------------------------------------------------------------------
func vw() -> float: return app.vw() if app != null else 1212.0
func vh() -> float: return app.vs_h() if app != null else 540.0
## The bottom row the clusters stand on (y of their top edge).
func row_y() -> float: return vh() - GAP - TAP
## Height the clusters take at the bottom (plates, sheets and drawers stop above it).
func cluster_h() -> float: return TAP + GAP * 2.0
static func primary_rect_for(w: float, h: float) -> Rect2: return Rect2(w - GAP - PRIMARY_W, h - GAP - TAP, PRIMARY_W, TAP)
func primary_rect() -> Rect2: return primary_rect_for(vw(), vh())

func layout() -> void:
	if ticker == null: return
	var w := vw(); var y := row_y()
	ticker.position = Vector2(GAP, y); ticker.size = Vector2(minf(TICKER_W, w * 0.38), TAP)
	_tick_dot.position = Vector2(14, TAP * 0.5 - 5.0)
	_tick_lbl.position = Vector2(34, 0); _tick_lbl.size = Vector2(ticker.size.x - 34.0 - 34.0, TAP)
	_chev.position = Vector2(ticker.size.x - 28.0, 0); _chev.size = Vector2(20, TAP)
	tool_key.position = Vector2(ticker.position.x + ticker.size.x + GAP, y); tool_key.size = Vector2(TOOL_W, TAP)
	var pr := primary_rect(); primary.position = pr.position; primary.size = pr.size
	_ring.position = Vector2.ZERO; _ring.size = pr.size
	speed_key.position = Vector2(pr.position.x - GAP - SPEED_W, y); speed_key.size = Vector2(SPEED_W, TAP)
	pause_key.position = Vector2(speed_key.position.x - GAP - TAP, y); pause_key.size = Vector2(TAP, TAP)
	# top row: the notebook tab is the console's slot (12, 10); the goal lamp stands right of it
	goal_chip.position = Vector2(TAB_POS.x + TAB_W + GAP, 10.0); goal_chip.size = Vector2(GOAL_W, TAP)
	var gear_x := w - TAP - 10.0
	var flip_w := TAP + 20.0
	fit_key.position = Vector2(gear_x - GAP - flip_w - GAP - TAP - 10.0, 10.0); fit_key.size = Vector2(TAP + 10.0, TAP)
	# drawers
	var top := 10.0 + TAP + GAP
	coach_sheet.custom_minimum_size = Vector2(minf(520.0, w * 0.46), y - GAP - top); coach_sheet.position = Vector2(GAP, top); coach_sheet.size = coach_sheet.custom_minimum_size
	chart_drawer.custom_minimum_size = Vector2(w - GAP * 2.0, DRAWER_H); chart_drawer.position = Vector2(GAP, y - GAP - DRAWER_H); chart_drawer.size = chart_drawer.custom_minimum_size

## The parts tray is as tall as its rows of tiles (one row of five tiles is not a 240 px band), standing on the thumb row.
func _hug_tray() -> void:
	var dr := drawer_rect()
	var need := ch.rack_slot.get_combined_minimum_size().y + 28.0 if ch.rack_slot != null else dr.size.y
	var h := clampf(need, TAP + 28.0, dr.size.y)
	var r := Rect2(Vector2(dr.position.x, dr.end.y - h), Vector2(dr.size.x, h))
	if ch._rack_float.position.distance_to(r.position) > 0.5 or absf(ch._rack_float.size.y - h) > 0.5:
		ch._rack_float.custom_minimum_size = r.size; ch._rack_float.position = r.position; ch._rack_float.size = r.size
		ch.rack_wrap.custom_minimum_size = r.size - Vector2(24.0, 16.0)

## The parts drawer's rect (EqConsole places its tray there): the same band as the strip chart.
func drawer_rect() -> Rect2: return Rect2(GAP, row_y() - GAP - DRAWER_H, vw() - GAP * 2.0, DRAWER_H)

# ---- drawers: one at a time --------------------------------------------------------------------------------------------------------------------
func toggle_drawer(which: String) -> void:
	open_drawer("" if drawer == which else which)

func open_drawer(which: String) -> void:
	drawer = which
	if which != "": Faceplate.close_all()
	if ch != null and ch.rack_open != (which == "parts"): ch.rack_open = which == "parts"; ch.layout()
	coach_sheet.visible = which == "coach"
	chart_drawer.visible = which == "chart"
	if which == "coach": _sheet_sig = ""; _fill_sheet()
	if which == "chart" and ch != null: _chart.mirror(ch.recorder)

func open_count() -> int:
	return int(coach_sheet.visible) + int(chart_drawer.visible) + int(ch != null and ch._rack_float != null and ch._rack_float.visible)

# ---- state ---------------------------------------------------------------------------------------------------------------------------------------
func _status() -> String: return str(app.b.g.get("status", "playing")) if app != null and app.started and app.b != null else ""
func _result_open() -> bool: return app != null and app.end_ui != null and is_instance_valid(app.end_ui)
func _in_level() -> bool: return ch != null and not ch.level_info().is_empty()

## What the primary key does now: [label, action] ("" = no key). The one table every phase reads (PHONE.md "Pass 3").
func primary_state() -> Array:
	if not qa_state.is_empty(): return qa_state
	if not _in_level(): return ["", ""]
	var lid := str(ch.level_info().get("id", ""))
	if lid == "CAREER": return ["", ""]   # the Career is played on its sheet (Advance, Choose A / B); a Commission key there was a wrong word (AD round 2)
	var st := _status()
	if st == "lost": return ["Retry", "retry"]
	if st == "won":
		var nxt := str(app.end_data().get("next_level", "")) if app.has_method("end_data") else ""
		return ["Next job", "next"] if nxt != "" and not nxt.begins_with("CAREER_FIX") else ["", ""]
	match ch.phase:
		"design": return ["Start up" if lid == "L35" else "Commission", "turn"]   # L35: the key runs the start-up cards
		"commissioned":
			if ch._no_shift(): return ["Change design", "edit"]
			return ["Run", "turn"]
		"shift": return ["Hold to stop", "stop"]
		"firstrun": return ["Running", ""]   # the first run after a winning commission: nothing to press, the key keeps its place and says what is happening
	return ["", ""]

## The goal lamp: met / not met / no run yet. Read from the same place the annunciator's goal stamp and the result card read (the engine's goals and status).
func goal_state() -> String:
	if not _in_level(): return ""
	return EqConsole.goal_state(ch.level_info(), _status(), ch.annunciator)

func _process(dt: float) -> void:
	if app == null or ch == null: return
	var on := CbLayout.phone and ch.visible and ch._on and app.started   # built once a phone layout ran; a desktop or handheld layout later must not see it at all (fix1: it closed a desktop plate)
	visible = on
	if not on: return
	var modal := app.modal()
	var result := _result_open()
	var tall: bool = app.lvbay != null and app.lvbay.sheet_on() and LevelViewBay.sheet_state == 2   # a board sheet taken tall runs to the bottom edge: the thumb row stands down until it is short again
	var playing := modal == null and not tall
	# primary
	var ps := primary_state()
	primary.visible = ps[0] != "" and playing and not result
	if primary.text != ps[0] and ps[0] != "": primary.text = ps[0]
	primary.disabled = ps[1] == ""
	var running := ch.phase == "shift" or ch.phase == "firstrun"
	speed_key.visible = running and playing and not result
	pause_key.visible = speed_key.visible
	var sp := int(app.speed)
	if sp > 0: _last_speed = sp
	speed_key.text = ["1×", "1×", "4×", "16×"][clampi(_last_speed, 0, 3)]
	pause_key.text = "▶" if sp == 0 else "‖"
	# tool key: parts while designing, chart once it runs
	var rack_ok: bool = ch._rack_any and ch._rack_n > 0 and not (ch.rack_hold or ch.hall_hold)
	var tool := "parts" if ch.phase == "design" and rack_ok else ("chart" if ch.phase != "design" else "")
	if tool == "" and drawer in ["parts", "chart"]: open_drawer("")
	if tool == "parts" and drawer == "chart": open_drawer("")
	if tool == "chart" and drawer == "parts": open_drawer("")
	tool_key.visible = tool != "" and playing
	tool_key.text = ("Parts" if tool == "parts" else "Chart") + (" ▾" if drawer == tool else " ▴")
	ticker.visible = playing or result
	goal_chip.visible = playing or result or tall
	fit_key.visible = playing and app.plant_world != null and not app.plant_world.title_mode and app.plant_world.visible
	if drawer == "chart" and chart_drawer.visible: _chart._pull()
	if drawer == "parts" and not ch.rack_open: drawer = ""   # a tile was picked: the tray folded itself (EqConsole.close_rack)
	if ch._rack_float != null and ch._rack_float.visible: _hug_tray()
	if not playing and drawer != "": open_drawer("")
	if tall: fit_key.visible = false
	if result and not Faceplate.plates.is_empty(): Faceplate.close_all()   # the result card is the one sheet: a unit plate left open from the build went on standing over the hall
	_sync_goal()
	_sync_ticker()
	if drawer == "coach": _fill_sheet()
	if _hold_t >= 0.0 and not _held_fired:
		_hold_t += dt; _ring.queue_redraw()
		if _hold_t >= HOLD_S: _held_fired = true; _hold_t = -1.0; _ring.queue_redraw(); _fire("stop")

func _sync_goal() -> void:
	var g := goal_state()
	var t := "Goal met" if g == "met" else ("Goal missed" if g == "missed" else "No run yet")
	if goal_chip.text != t: goal_chip.text = t
	goal_chip.add_theme_color_override("font_color", EqTheme.TEAL if g == "met" else (EqTheme.AMBER if g == "missed" else EqTheme.TEXT))

## The ticker: what is lit first (red, "!!"), else the newest radio line; one whole short sentence (TickerLines), the sheet has the rest.
func ticker_text() -> Array:
	var lit: Array = ch.annunciator.lit_windows() if ch.annunciator != null else []
	if _result_open():
		var won := _status() == "won"
		return ["Run complete. All goals met." if won else "Goals not met. Tap Retry.", "good" if won else "bad"]
	if not lit.is_empty():
		var t := "!! " + Annunciator.sentence_case(str(lit[0].legend)) + (" (+%d)" % (lit.size() - 1) if lit.size() > 1 else "")
		return [t, "bad"]
	var l: Dictionary = ch.intercom.last() if ch.intercom != null else {}
	if l.is_empty(): return ["", "info"]
	var k := str(l.get("kind", "info"))
	return [TickerLines.line(str(l.get("step", "")), k, str(l.get("text", ""))), "bad" if k == "bad" or k == "warn" else ("coach" if k == "coach" else "info")]

func goal_text() -> String:
	var li := ch.level_info(); var n := 0; var m := 0
	for gg in li.get("goals", []):
		if gg is Dictionary: n += 1; m += int(bool(gg.get("met", false)))
	return "%d of %d goals met." % [m, n] if n > 0 else ""

func _sync_ticker() -> void:
	var tt := ticker_text()
	if _tick_lbl.text != tt[0]: _tick_lbl.text = tt[0]
	var col: Color = EqTheme.RED if tt[1] == "bad" else (EqTheme.TEAL if tt[1] == "good" or tt[1] == "coach" else EqTheme.TEXT)
	_tick_dot.color = col
	var ls: LabelSettings = _tick_lbl.label_settings
	var want := EqTheme.RED.lightened(0.35) if tt[1] == "bad" else EqTheme.TEXT
	if ls.font_color != want: ls.font_color = want

# ---- the coach sheet ------------------------------------------------------------------------------------------------------------------------------
func _fill_sheet() -> void:
	var l: Dictionary = ch.intercom.last() if ch.intercom != null else {}
	var li := ch.level_info()
	var sig := "%d|%s|%s|%s|%s" % [ch.intercom.lines.size(), str(l.get("text", "")), str(l.get("why_said", "")), JSON.stringify(li.get("goals", [])), JSON.stringify(ch.annunciator.lit_windows() if ch.annunciator != null else [])]
	if sig == _sheet_sig: return
	_sheet_sig = sig
	for c in coach_sheet.get_children(): coach_sheet.remove_child(c); c.queue_free()
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); coach_sheet.add_child(vb)
	var hb := HBoxContainer.new(); vb.add_child(hb)
	var who := EqTheme.label(str(l.get("speaker", "MARA")).capitalize() if not l.is_empty() else "Crew radio", 21, EqTheme.TEAL, "semi"); who.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(who)
	var x := _key_in("Close", func(): toggle_drawer("")); x.name = "SheetClose"; hb.add_child(x)
	var sc := ScrollContainer.new(); sc.name = "SheetScroll"; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb.add_child(sc)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 8); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(col)
	var now := EqTheme.label(str(l.get("text", "")), 21, EqTheme.TEXT, "sans"); now.name = "SheetLine"; now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; now.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.add_child(now)
	var keys := HBoxContainer.new(); keys.add_theme_constant_override("separation", 8); col.add_child(keys)
	if str(l.get("why", "")) != "" and not bool(l.get("why_said", false)):
		var wb := _key_in("Why?", func(): ch.intercom.ask_why(l)); wb.name = "SheetWhy"; keys.add_child(wb)
	if bool(l.get("got_it", false)):
		var gb := _key_in("Got it", func(): ch.intercom.got_it.emit()); gb.name = "SheetGotIt"; keys.add_child(gb)
	if l.has("action"):
		var ab := _key_in(str(l.get("action_label", "Do it")), func(): ch.intercom._do_act()); ab.name = "SheetAction"; keys.add_child(ab)
	var lit: Array = ch.annunciator.lit_windows() if ch.annunciator != null else []
	for w in lit:
		var a := EqTheme.label("!! " + Annunciator.sentence_case(str(w.legend)), 21, EqTheme.RED.lightened(0.3) if w.state == "critical" else EqTheme.AMBER, "semi"); a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(a)
	var goals: Array = li.get("goals", []) if li.get("goals") is Array else []
	if not goals.is_empty():
		col.add_child(EqTheme.label("Goals", 21, EqTheme.DIM, "semi"))
		for gg in goals:
			if not (gg is Dictionary): continue
			var ok := bool(gg.get("met", false)) and goal_state() != "open"
			var gl := EqTheme.label(("✓  " if ok else "○  ") + str(gg.get("text", "")), 21, EqTheme.TEAL if ok else EqTheme.TEXT, "sans"); gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(gl)
	col.add_child(EqTheme.label("Earlier", 21, EqTheme.DIM, "semi"))
	var lines: Array = ch.intercom.lines
	for i in range(lines.size() - 2, maxi(-1, lines.size() - 14), -1):
		var e: Dictionary = lines[i]
		var r := EqTheme.label("%s: %s" % [str(e.speaker).capitalize(), str(e.text)], 21, EqTheme.DIM, "sans"); r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(r)

# ---- keys -------------------------------------------------------------------------------------------------------------------------------------------
func _tool() -> void:
	toggle_drawer("parts" if ch.phase == "design" else "chart")

func _speed_next() -> void:
	var i := int(app.speed); if i <= 0: i = _last_speed
	ch.choose_speed(1 + (i % 3))

func _pause() -> void:
	if int(app.speed) == 0: ch.choose_speed(clampi(_last_speed, 1, 3))
	else: ch.choose_speed(0)

func _down() -> void:
	if primary_state()[1] == "stop": _hold_t = 0.0; _held_fired = false

func _up() -> void:
	var act: String = primary_state()[1]
	if act == "stop":
		if not _held_fired: ch.toast("Hold the key to stop the run.", "info")
		_hold_t = -1.0; _held_fired = false; _ring.queue_redraw(); return
	_fire(act)

func _fire(act: String) -> void:
	qa_presses += 1
	open_drawer("")
	match act:
		"turn": ch.turn_key()
		"edit", "stop": ch.stop_and_edit()
		"retry":
			if _result_open():
				var r := app.end_ui.find_child("Retry", true, false) as Button
				if r != null: r.pressed.emit(); return
			ch.stop_and_edit()
		"next":
			var nxt := str(app.end_data().get("next_level", ""))
			if _result_open(): app.end_ui.queue_free(); app.end_ui = null
			if nxt != "": app.start_level(nxt, true)

func _draw_ring() -> void:
	if _hold_t < 0.0: return
	var f := clampf(_hold_t / HOLD_S, 0.0, 1.0)
	_ring.draw_rect(Rect2(Vector2(0, _ring.size.y - 6.0), Vector2(_ring.size.x * f, 6.0)), EqTheme.INK)

## Every visible piece of the phone HUD (tests: overlap, safe area, chrome budget).
func pieces() -> Array:
	var out: Array = []
	for c in [ticker, tool_key, primary, speed_key, pause_key, goal_chip, fit_key]:
		if c != null and c.is_visible_in_tree(): out.append(c)
	return out
