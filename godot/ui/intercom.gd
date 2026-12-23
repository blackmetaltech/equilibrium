class_name Intercom
extends PanelContainer
## The intercom (UI.md 3): a grille box with four name lamps (MARA, TOMAS, VICTOR, NOOR). The speaker's lamp lights and the line types out in Barlow
## (two lines at most). Coach lines keep a teal tick and a "why?" link (Mara explains). Engine refusals come as TOMAS in amber. Click for the log.
## `say(speaker, text, kind, step, why)`; kinds: coach | why | info | warn | bad.

signal why_said(step_id: String)
signal got_it()
const NAMES := ["MARA", "TOMAS", "VICTOR", "NOOR"]
var app: CbApp
var lines: Array = []          ## {time, speaker, text, kind, step, why, why_said}
var speaker := "MARA"
var current := ""              ## step id of the coach line that carries the teal tick
var chars := 0.0               ## characters of the newest line shown so far (typed out)
var full_opened := 0
var max_lines := 3             ## desktop 3, handheld 2, phone 1 (the log has the rest)
var _grille: Grille
var _lamps: LampRow
var _text: Label
var _tick: ColorRect
var _why: Button
var _got: Button
var _log: Button
var _act: Button           ## an action key on the newest line ("Delete all unconnected"): one press, then it is spent
var _side: BoxContainer
var _rest: Control         ## glass bar: the room after the links, so "why?" and "log" stand right after the words and not at the far end of an empty strip
var _seen_w := -1.0
const CPS := 70.0
const READ_W := 1000.0     ## the widest line of radio text on the glass bar; a longer one wraps

## Round two (1224): the words take the width they need and no more; the links follow them, the unused room is left over at the end.
## Stretch shares are used, never a minimum size: a minimum taken from the row's own width would keep the bar from ever getting narrower.
func _share(full: String) -> void:
	if _rest == null: return
	var on := GlassSkin.on() and not CbLayout.phone
	_side.vertical = not on; _side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if on else Control.SIZE_FILL; _side.add_theme_constant_override("separation", 14 if on else 4)   # on the words' own line
	if not on: _rest.visible = false; _text.size_flags_stretch_ratio = 1.0; return
	var row := _text.get_parent() as Control
	var used := 3.0 + _side.get_combined_minimum_size().x + 18.0
	var avail := row.size.x - used
	if avail < 80.0: return
	var s := _tight(22, Color.WHITE)
	var nat := s.font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + 8.0
	var want := nat if nat <= READ_W else maxf(READ_W, nat * 0.5 + 80.0)
	if want >= avail - 12.0: _rest.visible = false; _text.size_flags_stretch_ratio = 1.0; return
	_text.size_flags_stretch_ratio = maxf(0.02, want / avail); _rest.size_flags_stretch_ratio = 1.0 - _text.size_flags_stretch_ratio; _rest.visible = true

func _init() -> void:
	EqStrings.load_strings()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", _sb())
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 8); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hb)
	_grille = Grille.new(); _grille.custom_minimum_size = Vector2(46, 0); hb.add_child(_grille)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 2); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(vb)
	_lamps = LampRow.new(); _lamps.owner_ic = self; vb.add_child(_lamps)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_child(row)
	_tick = ColorRect.new(); _tick.custom_minimum_size = Vector2(3, 0); _tick.color = Color(0, 0, 0, 0); _tick.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(_tick)
	_text = Label.new(); _text.name = "Line"; _text.label_settings = EqStrings.ls(EqTheme.BAR_PX, EqTheme.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _text.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING; _text.clip_text = true; _text.max_lines_visible = 3; _text.mouse_filter = Control.MOUSE_FILTER_IGNORE; _text.custom_minimum_size = Vector2(60, 0)
	row.add_child(_text)
	_side = BoxContainer.new(); _side.vertical = true; var side := _side; side.alignment = BoxContainer.ALIGNMENT_END; side.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(side)
	_why = _link("Why", "IC_WHY", EqTheme.TEAL); _why.pressed.connect(func(): ask_why()); side.add_child(_why)
	_got = _link("GotIt", "IC_GOT_IT", EqTheme.TEAL); _got.pressed.connect(func(): got_it.emit()); side.add_child(_got)
	_act = _link("Act", "IC_LOG", EqTheme.AMBER); _act.pressed.connect(_do_act); _act.visible = false; side.add_child(_act)
	_log = _link("Log", "IC_LOG", EqTheme.BAR_DIM); _log.pressed.connect(open_full); side.add_child(_log)
	_rest = Control.new(); _rest.name = "Rest"; _rest.mouse_filter = Control.MOUSE_FILTER_IGNORE; _rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _rest.visible = false; row.add_child(_rest)
	row.resized.connect(func(): _show_last())
	_text.resized.connect(func():   # the words got another width: fit their type again (a line fitted while the box was still narrow or empty kept the large type and lost its end)
		if absf(_text.size.x - _seen_w) > 0.5: _seen_w = _text.size.x; _show_last.call_deferred())
	_why.visible = false; _got.visible = false
	say("MARA", EqStrings.T("IC_IDLE"), "info")

## A line with an action key beside it (Callable runs once on a press; the key then goes away).
func say_action(who: String, text: String, kind: String, label: String, action: Callable) -> void:
	say(who, text, kind)
	var l := last()
	if l.is_empty() or str(l.get("text", "")) != EqVerb.adapt(text): return
	l["action_label"] = label; l["action"] = action
	_show_last()

func _do_act() -> void:
	var l := last()
	if l.is_empty() or not l.has("action"): return
	var cb: Callable = l.action
	l.erase("action"); l.erase("action_label")
	_show_last()
	if cb.is_valid(): cb.call()

## 0.13: over the hall the intercom's inset is black glass with a faint edge, not a dark-teal tray.
func skin(hall: bool) -> void:
	var s := _sb()
	if _grille != null: _grille.visible = not (GlassSkin.on() and not CbLayout.phone)   # the glass bar: no box in a box, no speaker grille; the lamp says who is speaking
	if hall and GlassSkin.on() and not CbLayout.phone: s.draw_center = false; s.set_border_width_all(0); s.content_margin_left = 10
	elif hall:
		s.bg_color = Color(0.0, 0.0, 0.0, 0.34); s.border_color = Color(1, 1, 1, 0.12); s.set_border_width_all(1); s.set_corner_radius_all(7)
	add_theme_stylebox_override("panel", s)

func _sb() -> StyleBoxFlat:
	var s := EqTheme.enamel_sb(4, 6.0).duplicate() as StyleBoxFlat
	s.bg_color = EqTheme.ENAMEL_LO; s.border_color = Color("#12211F"); s.set_border_width_all(2); s.border_width_bottom = 2; s.shadow_size = 0
	s.content_margin_top = 4; s.content_margin_bottom = 4
	return s

func _link(nm: String, key: String, col: Color) -> Button:
	var b := Button.new(); b.name = nm; b.text = EqStrings.T(key); b.flat = true; b.focus_mode = CbKit.focus_mode()
	b.add_theme_font_override("font", EqTheme.font("semi")); b.add_theme_font_size_override("font_size", EqTheme.fs(EqTheme.BAR_PX))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, col if c == "font_color" else col.lightened(0.3))
	b.custom_minimum_size = Vector2(0, 24)
	return b

func _color(kind: String) -> Color:
	match kind:
		"warn": return EqTheme.AMBER
		"bad": return Color("#FF7A84")
	return EqTheme.TEXT

## Add a line. Identical repeats of the newest line are ignored.
func say(who: String, text: String, kind := "info", step := "", why := "") -> void:
	if text == "": return
	text = EqVerb.adapt(text)
	who = who.to_upper()
	if not lines.is_empty() and lines.back().text == text and lines.back().speaker == who: return
	lines.append({"time": _clock(), "speaker": who, "text": text, "kind": kind, "step": step, "why": why, "why_said": false})
	if kind == "coach" and step != "": current = step
	while lines.size() > 200: lines.pop_front()
	speaker = who; chars = 0.0 if _animate() else 1.0e6
	if app != null: app.sfx("radio")
	_show_last()

func _clock() -> String:
	if app != null and app.started and app.b != null: return "%04d" % int(app.b.g.get("tick", 0))
	return "----"

func _animate() -> bool: return not CbSettings.reduced_motion and not OS.has_environment("CB_SMOKE")

func clear() -> void: lines.clear(); current = ""; _show_last()

func set_current(step_id: String) -> void: current = step_id; _show_last()

## Remove the newest line when it is exactly `text` (a fault line whose fault is gone).
func drop_last_if(text: String) -> bool:
	if lines.is_empty() or str(lines.back().text) != text: return false
	lines.pop_back(); chars = 1.0e6; _show_last(); return true

## Withdraw the newest line that is exactly `text` (a refusal that no longer applies), wherever it sits in the log.
func drop_text(text: String) -> bool:
	for i in range(lines.size() - 1, -1, -1):
		if str(lines[i].text) == text:
			var was_last := i == lines.size() - 1
			lines.remove_at(i)
			if was_last: chars = 1.0e6; _show_last()
			return true
	return false

func last() -> Dictionary: return lines.back() if not lines.is_empty() else {}

func shown_text() -> String: return _text.text.substr(0, _text.visible_characters) if _text.visible_characters >= 0 else _text.text

func ask_why(l := {}) -> void:
	if l.is_empty(): l = last()
	if l.is_empty() or str(l.get("why", "")) == "" or l.get("why_said", false): return
	l["why_said"] = true
	say("MARA", str(l.why), "why", str(l.step)); why_said.emit(str(l.step))

func _show_last() -> void:
	if _text == null: return
	var l := last()
	var live: bool = not l.is_empty() and l.kind == "coach" and l.step != "" and l.step == current
	_tick.color = EqTheme.TEAL if live else Color(0, 0, 0, 0)
	_why.visible = live and str(l.get("why", "")) != "" and not l.get("why_said", false)
	_got.visible = live and bool(l.get("got_it", false))
	_act.visible = l.has("action"); if _act.visible: _act.text = str(l.get("action_label", ""))
	# a long line steps its type down (18 -> 16, the floor) until it fits the box, so no word is cut; only then does it scroll (the log has the whole text)
	var col := _color(str(l.get("kind", "info")))
	var full := str(l.get("text", "")) if not l.is_empty() else ""
	_share(full)
	_text.visible_characters = -1   # bug 86: the line count is of the characters shown, so a half-typed line counted as fitting and was cut when it finished: count the whole line
	for fs in ([22, 20] if GlassSkin.on() and not CbLayout.phone else []) + [EqTheme.BAR_PX, EqTheme.BAR_PX - 1, EqTheme.FLOOR]:   # interface pass (1223): a line that has the room is read from further away
		_text.label_settings = _tight(fs, col); _text.lines_skipped = 0; _text.max_lines_visible = fit_lines(); _text.text = full
		if _text.get_line_count() <= _text.max_lines_visible or _text.size.x < 40.0: break
	_text.text = full   # the whole line is laid out from the first letter (no re-wrap while it types) and revealed by visible_characters
	_overflow = _text.get_line_count() > _text.max_lines_visible
	# bug 86: a line that still does not fit ends in an ellipsis (it never stops in the middle of a sentence), and the whole text is in the tooltip and behind a click (the log)
	if max_lines > 1: _text.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if _overflow else TextServer.OVERRUN_NO_TRIMMING
	_text.tooltip_text = full if _overflow else ""
	_text.mouse_filter = Control.MOUSE_FILTER_PASS if _overflow else Control.MOUSE_FILTER_IGNORE
	var max_back := maxi(0, _text.get_line_count() - _text.max_lines_visible)
	if full != _last_full:   # a NEW line starts at its first word (the paragraph is never cut mid-sentence at the top); only a line that does not fit then scrolls on
		_last_full = full; _start = true
	_back = clampi(_back, 0, max_back)
	_reveal(full.length())
	_follow()
	_lamps.queue_redraw(); _grille.queue_redraw()
	tooltip_text = ""

## Whole lines that fit the label's real height (the box can be shorter than max_lines): a line is never cut through its middle by the box edge.
## The line's type at 18 px needs a tighter leading than the label default for three lines to stay in the strip (the strip may grow 10 % at most).
static var _tight_ls := {}
static func _tight(fs: int, col: Color) -> LabelSettings:
	var k := "%d|%s" % [fs, col.to_html()]
	if not _tight_ls.has(k):
		var s := EqStrings.ls(fs, col).duplicate() as LabelSettings; s.line_spacing = -4.0; _tight_ls[k] = s
	return _tight_ls[k]

func fit_lines() -> int:
	var lh := maxf(1.0, _text.get_line_height())
	var by_height := int(floorf((_text.size.y + 1.0) / lh)) if _text.size.y > 4.0 else max_lines
	return maxi(1, mini(max_lines, by_height))

var _overflow := false
var _back := 0               ## lines the wheel has scrolled back from the newest end of a long line
## Typewriter: reveal `chars` of the n-character line. A line taller than the box (it scrolls like a teleprinter) shows whole at once, so no word is ever hidden.
func _reveal(n: int) -> void:
	if chars >= n or _overflow: _text.visible_characters = -1; return
	# the typewriter reveals whole words: a half-typed word (or a screenshot taken mid-line) never shows a cut word
	var k := int(chars); var txt := _text.text
	if k > 0 and k < txt.length() and txt[k - 1] != " " and txt[k - 1] != "\n" and txt[k] != " ":
		var e := txt.find(" ", k); k = txt.length() if e < 0 else e
	_text.visible_characters = k

var _last_full := ""
var _start := true          ## the newest line is shown from its first word (nothing scrolled yet)
var _fit_seen := -1
func _process(dt: float) -> void:
	var fl := fit_lines()
	if fl != _fit_seen: _fit_seen = fl; _show_last()   # the box got its real size (or a new one): re-fit the type to whole lines
	var l := last()
	if l.is_empty(): return
	var n := str(l.text).length()
	if chars < n:
		chars = minf(float(n), chars + CPS * dt)
		_reveal(n); _grille.talk = true
		_follow()
	elif _grille.talk: _grille.talk = false; _grille.queue_redraw()
	# bug 56: a long tip stays at its first word (no reading itself down: that showed it from the middle); the wheel and the log read the rest

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN) and _overflow:
		if _start: _start = false; _back = maxi(0, _text.get_line_count() - _text.max_lines_visible)
		_back = clampi(_back + (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, maxi(0, _text.get_line_count() - _text.max_lines_visible)); _follow(); accept_event(); return   # a long line: the wheel reads back up it
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: open_full(); accept_event()

## Full log, scrollable, newest at the bottom. Esc closes it (shell modal discipline).
func open_full() -> void:
	full_opened += 1
	if app == null or app.modal() != null: return
	var d: Dictionary = app.dialog("intercomlog", minf(860.0, app.vw() - 40.0), minf(600.0, app.vs_h() - 40.0), EqTheme.ENAMEL_HI, 0.5)
	(d.panel as PanelContainer).add_theme_stylebox_override("panel", EqTheme.enamel_sb(8, 20.0))
	var vb: VBoxContainer = d.vb
	var hb := HBoxContainer.new(); vb.add_child(hb)
	var t := EqTheme.label(EqStrings.T("IC_LOG_TITLE"), 30, EqTheme.TEXT, "title"); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(t)
	var x := EqTheme.key_button(EqStrings.T("IC_CLOSE"), true, 16); x.pressed.connect(func(): d.host.queue_free()); hb.add_child(x)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb.add_child(sc)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 6); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(col)
	if lines.is_empty(): col.add_child(EqTheme.label(EqStrings.T("IC_EMPTY"), 16, EqTheme.DIM))
	for l in lines:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); col.add_child(row)
		row.add_child(EqTheme.label(str(l.time), 14, EqTheme.DIM, "mono"))
		var who := EqTheme.label(str(l.speaker), 15, EqTheme.TEAL if l.speaker == "MARA" else EqTheme.AMBER if l.speaker == "TOMAS" else EqTheme.TEXT, "semi"); who.custom_minimum_size = Vector2(70, 0); row.add_child(who)
		var tx := Label.new(); tx.text = str(l.text); tx.label_settings = EqStrings.ls(16, _color(str(l.kind))); tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(tx)
	sc.set_deferred("scroll_vertical", 100000)
	x.call_deferred("grab_focus")

## The four name lamps; the current speaker's is lit.
class LampRow extends Control:
	var owner_ic: Intercom
	func _init() -> void:
		custom_minimum_size = Vector2(0, 20); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		var f := EqStrings.font("cap"); var sz := EqTheme.fs(EqTheme.BAR_PX)
		var x := 0.0
		var widths: Array = []; var total := 0.0
		for n in Intercom.NAMES:
			var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 28.0; widths.append(w); total += w
		var tight := total > size.x   # narrow console: only the speaker's name is spelled out, the other lamps are dots
		if GlassSkin.on() and not CbLayout.phone:   # interface pass (1219): one name on the row, the one who is speaking; three idle names and their dark lamps were read every time and said nothing
			for i in 4:
				var n0: String = Intercom.NAMES[i]
				if owner_ic == null or owner_ic.speaker != n0: continue
				var col0 := EqTheme.AMBER if owner_ic.last().get("kind", "") in ["warn", "bad"] else EqTheme.TEAL
				var c0 := Vector2(7, size.y * 0.5)
				draw_circle(c0, 6.0, Color("#0E1A18")); draw_circle(c0, 4.5, col0); draw_circle(c0 + Vector2(-1, -1.2), 1.4, Color(1, 1, 1, 0.8)); draw_circle(c0, 9.0, Color(col0, 0.18))
				EqTheme.ds(self, f, Vector2(18, size.y * 0.5 + sz * 0.35), n0.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, sz, EqTheme.TEXT)
			return
		for i in 4:
			var n: String = Intercom.NAMES[i]
			var on: bool = owner_ic != null and owner_ic.speaker == n
			var col := EqTheme.AMBER if (on and owner_ic != null and owner_ic.last().get("kind", "") in ["warn", "bad"]) else EqTheme.TEAL
			var c := Vector2(x + 7, size.y * 0.5)
			draw_circle(c, 6.0, Color("#0E1A18")); draw_circle(c, 4.5, col if on else col.darkened(0.78))
			if on: draw_circle(c + Vector2(-1, -1.2), 1.4, Color(1, 1, 1, 0.8)); draw_circle(c, 9.0, Color(col, 0.18))
			var w: float = widths[i]
			if not tight or on:
				EqTheme.ds(self, f, Vector2(x + 18, size.y * 0.5 + sz * 0.35), n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, EqTheme.TEXT if on else EqTheme.BAR_DIM)
			else: w = 22.0
			x += w

## The speaker grille: slots drawn on a recessed disc; the slots shimmer while a line is typing.
class Grille extends Control:
	var talk := false
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_process(true)
	func _process(_dt: float) -> void: if talk: queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-2.0)
		var cn := r.get_center()
		draw_rect(r, Color("#0B1413")); draw_rect(r, EqTheme.ENAMEL_HI, false, 1.0)
		var rad := minf(r.size.x, r.size.y) * 0.5 - 4.0
		draw_circle(cn, rad, Color("#14211F"))
		var n := 7
		for i in n:
			var y := cn.y - rad * 0.72 + (rad * 1.44) * float(i) / float(n - 1)
			var h := sqrt(maxf(0.0, rad * rad - (y - cn.y) * (y - cn.y)))
			var wob := (sin(Time.get_ticks_msec() * 0.02 + i) * 1.5) if talk else 0.0
			draw_line(Vector2(cn.x - h * 0.8, y), Vector2(cn.x + h * 0.8 + wob, y), Color("#050909"), 2.0)
			draw_line(Vector2(cn.x - h * 0.8, y + 1.5), Vector2(cn.x + h * 0.8 + wob, y + 1.5), Color(EqTheme.ENAMEL_HI, 0.5), 1.0)

func set_max_lines(n: int) -> void:
	max_lines = n; _text.max_lines_visible = n; _show_last()
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if n == 1 else TextServer.OVERRUN_NO_TRIMMING

## Long lines scroll like a teleprinter: the newest words stay in view (the full text is in the log).
func _follow() -> void:
	_text.lines_skipped = 0
	if not _start: _text.lines_skipped = maxi(0, _text.get_line_count() - _text.max_lines_visible - _back)
	# bug 56: the label puts its ellipsis on line max_lines_visible of the whole text, so a scrolled view showed "..." in its middle: trim only the unscrolled view (cut at its end)
	if max_lines > 1: _text.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if _overflow and _text.lines_skipped == 0 else TextServer.OVERRUN_NO_TRIMMING
