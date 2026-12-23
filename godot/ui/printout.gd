class_name Printout
extends RefCounted
## The plant computer's printout (UI.md section 8): green-bar tractor paper with sprocket holes, VT323. Header, PASS/FAIL goal lines, three stamped flasks,
## metrics, the run histogram as printed block bars with `◄ YOU` (never on a failure), the Call-it check, Mara's blue-pen margin note, and on failure
## `*** RUN ABORTED ***` with the cause and the equation, the wrong number circled in red pen. Data: `app.end_data()` + the `resultCard` query.
static var stub := {}         # a resultCard-shaped dict for galleries and tests
const INKC := Color("#1E2A2E")

class Paper extends Control:
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), EqTheme.GREENBAR_LIGHT)
		var y := 20.0; var i := 0
		while y < size.y:
			if i % 2 == 0: draw_rect(Rect2(0, y, size.x, 54.0), EqTheme.GREENBAR)
			y += 54.0; i += 1
		for sx in [18.0, size.x - 18.0]:
			var hy := 28.0
			while hy < size.y:
				draw_circle(Vector2(sx, hy), 6.0, Color("#3A4A45")); draw_circle(Vector2(sx, hy), 4.5, Color("#101615")); hy += 54.0
		for sx in [40.0, size.x - 40.0]:
			var py := 0.0
			while py < size.y: draw_line(Vector2(sx, py), Vector2(sx, py + 4.0), Color(0, 0, 0, 0.2), 1.0); py += 8.0

class Circled extends Control:   # a printed line with the player's number circled in red pen
	var text := ""
	var circle_last := false
	var size_px := 22
	var plain := false          ## the glass card: the calm hand of the page, not the printer's
	func shown() -> String:   # the large type leaves the pen room on both sides of the number it rings
		if not plain or not circle_last: return text
		var rx := RegEx.new(); rx.compile("[-+]?[0-9][0-9,]*\\.?[0-9]*"); var ms := rx.search_all(text)
		if ms.is_empty(): return text
		var m: RegExMatch = ms.back(); return (text.left(m.get_start()).strip_edges(false, true) + "   " if m.get_start() > 0 else "") + m.get_string() + "   " + text.substr(m.get_end()).strip_edges(true, false)
	func face() -> Font: return EqTheme.font("semi" if plain else "print")
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void: custom_minimum_size = Vector2(0, EqTheme.fs(size_px) + 14)
	## The font size that keeps the whole line inside the card: a long formula shrinks instead of running off the right edge (bug 163).
	func fit_fs() -> int:
		var fs := EqTheme.fs(size_px)
		if size.x < 40.0: return fs
		var w0 := face().get_string_size(shown(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		return fs if w0 <= size.x else maxi(9, int(floor(fs * size.x / w0)))
	## The pen ring around one number (bug 171): clear of the digits' corners by RING_GAP px, never through the "1" of "3.1" or the unit after it.
	const RING_GAP := 9.0
	static func ring_points(f: Font, fs: int, line: String, start: int, num: String) -> PackedVector2Array:
		var x0 := f.get_string_size(line.substr(0, start), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var w := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var c := Vector2(x0 + w * 0.5, fs * 0.62); var pts := PackedVector2Array()
		for i in range(0, 41):   # an imperfect, overshooting ellipse, like a pen
			var a := TAU * 1.08 * i / 40.0 + 0.4
			pts.append(c + Vector2(cos(a) * (w * 0.62 + RING_GAP + i * 0.04), sin(a) * (fs * 0.62 + 2.0 - i * 0.03)))
		return pts
	func _draw() -> void:
		var f := face(); var fs := fit_fs()
		var line := shown()
		EqTheme.ds(self, f, Vector2(0, fs), line, HORIZONTAL_ALIGNMENT_LEFT, size.x, fs, INKC)
		if not circle_last: return
		var re := RegEx.new(); re.compile("[-+]?[0-9][0-9,]*\\.?[0-9]*")
		var last: RegExMatch = null
		for m in re.search_all(line): last = m
		if last == null: return
		draw_polyline(ring_points(f, fs, line, last.get_start(), last.get_string()), EqTheme.PEN_RED, 2.5, true)

static func card(app) -> Dictionary:
	var c = PaperStrings.q(app, "resultCard")
	if c is Dictionary and not (c as Dictionary).is_empty(): return c
	return stub

static var _k := "print"   ## the card's one typeface: VT323 on the classic paper, the lab's sans on glass
## Where the first sentence of a note ends (the index just after its full stop, "?" or "!" followed by a space), or -1 when it is one sentence. "3.1" and "kg/h." mid-number are not ends.
static func _first_sentence_end(t: String) -> int:
	for i in range(1, t.length() - 1):
		if (t[i] == "." or t[i] == "?" or t[i] == "!") and t[i + 1] == " ": return i + 1
	return -1

static func _line(vb: Control, text: String, col := INKC, size := 22, name := "") -> Label:
	if _k != "print" and text != "": size = maxi(size, 18)   # glass card: no line under 18 (Sigrid: 11-13 px lines)
	var l := EqTheme.label(text, size, col, _k); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if name != "": l.name = name
	vb.add_child(l); return l

## A PASS / FAIL stamp: a coloured chip with the word kept for players who cannot tell green from red. It keeps its own colours under the glass skin.
static func chip(ok: bool, name := "") -> PanelContainer:
	var pc := PanelContainer.new(); pc.set_meta("no_glass", true); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if name != "": pc.name = name
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#1F7A4A") if ok else Color("#B3302A"); sb.set_corner_radius_all(5)
	sb.content_margin_left = 9; sb.content_margin_right = 9; sb.content_margin_top = 1; sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	var l := EqTheme.label(PaperStrings.t("PR_PASS") if ok else PaperStrings.t("PR_FAIL"), 18, Color.WHITE, "semi"); l.name = "Word"
	pc.add_child(l); pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pc

## Bug 156: the call-it line sits right under the title: at the foot of a long card it was below the fold and the run looked like it had no call.
## The player's number is the card's hero figure; the engine's number, the tolerance and the PASS / FAIL chip sit beside it.
static func _call_line(vb: Control, rc: Dictionary) -> void:
	var ci = rc.get("callIt")
	if ci is Dictionary:
		_line(vb, "", INKC, 8)
		var cok := bool(ci.get("ok", false))
		_line(vb, PaperStrings.t("PR_CALLIT"), INKC.lerp(Color.WHITE, 0.3), 18, "CallItCap")
		if not bool(ci.get("answered", true)) or ci.get("value") == null:   # nothing was called: say so, never "0.000 FAIL"
			_line(vb, PaperStrings.t("PR_NOCALL"), INKC.lerp(Color.WHITE, 0.3), 21, "CallIt")
			return
		var row := HFlowContainer.new(); row.name = "CallRow"; row.add_theme_constant_override("h_separation", 14); row.add_theme_constant_override("v_separation", 4); vb.add_child(row)   # a narrow card wraps the chip under the figure, never cuts it
		var hero := EqTheme.label(PaperStrings.num(float(ci.get("value", 0))), 56, INKC if cok else EqTheme.RED.darkened(0.15), "head"); hero.name = "CallIt"
		if _k == "print": hero.add_theme_color_override("font_color", EqTheme.PEN_GREEN if cok else EqTheme.RED.darkened(0.15))
		row.add_child(hero)
		var side := VBoxContainer.new(); side.size_flags_vertical = Control.SIZE_SHRINK_CENTER; side.add_theme_constant_override("separation", 2); row.add_child(side)
		var unit := str(ci.get("unit", ""))
		if unit != "": side.add_child(EqTheme.label(unit, 20, INKC, _k))
		var et := ""
		if ci.has("answer"): et = "ENGINE %s" % PaperStrings.num(float(ci.answer))
		elif ci.get("truth") != null: et = "ENGINE %s" % PaperStrings.num(float(ci.truth))
		if str(ci.get("tol", "")) != "": et += "  (%s)" % str(ci.tol)   # every call result line states its tolerance: "within ±2 %"
		if et != "":
			var el := EqTheme.label(et, 19, INKC, _k); el.name = "CallEngine"; side.add_child(el)
		row.add_child(chip(cok, "CallChip"))

static func _pad(s: String, n: int) -> String: return s + " ".repeat(maxi(1, n - s.length()))

## Open the printout. Returns false when the engine has no result card (the shell then shows its own end card).
static func open(app) -> bool:
	var real = PaperStrings.q(app, "resultCard")
	var in_level = PaperStrings.q(app, "levelInfo")
	if stub.is_empty() and (not (real is Dictionary) or (real as Dictionary).is_empty()) and in_level is Dictionary and not (in_level as Dictionary).is_empty(): return false   # (a gallery or test stub is a card on purpose)   # no result until the win (the first run is still playing)
	var rc := card(app)
	if rc.is_empty(): return false
	var ed: Dictionary = app.end_data()
	var li := Notebook.info(app)
	var won := bool(rc.get("won", ed.get("won", false)))
	var vs: Vector2 = app.get_viewport().get_visible_rect().size
	_k = "sans" if GlassSkin.on() else "print"
	var d: Dictionary = app.dialog("printout", 760.0, 0.0, EqTheme.PEN_GREEN if won else EqTheme.RED, 0.25 if GlassSkin.on() else 0.16)   # the hall dims behind the glass card   # round 3: docked right, the hall stays lit
	var host: Control = d.host; var pn: PanelContainer = d.panel; var vb0: VBoxContainer = d.vb
	app.end_ui = host; host.set_meta("won", won)
	pn.add_theme_stylebox_override("panel", EqTheme.porcelain_sb(2, 0.0))
	if GlassSkin.on(): GlassSkin.apply(pn, true)   # pass 2: the result card is lab glass (opaque: on a board level it docks over the worksheet); dropped by mistake in f7e8329, which let the default panel margins widen the card past the window
	# bug 172: the dim stands over the whole screen, so a click on the pause gear under it was swallowed: a click on the dim that lands on the gear opens the pause plate
	var dim := host.get_child(0) as Control
	if dim != null: dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and app.chrome != null and is_instance_valid(app.chrome.gear) and app.chrome.gear.visible \
				and app.chrome.gear.get_global_rect().has_point(dim.get_global_transform() * ev.position): app.toggle_menu())
	if not GlassSkin.on():   # the green-bar paper and its sprocket rails: the classic look only
		var bg := Paper.new(); pn.add_child(bg); pn.move_child(bg, 0)
	var mg := MarginContainer.new(); mg.add_theme_constant_override("margin_left", 30); mg.add_theme_constant_override("margin_right", 26); mg.add_theme_constant_override("margin_top", 18); mg.add_theme_constant_override("margin_bottom", 14)
	vb0.reparent(mg); pn.add_child(mg)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb0.add_child(sc)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 3); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.custom_minimum_size.x = dock_w(vs) - 64.0; sc.add_child(vb)
	var max_h := vs.y - 260.0   # pass 3 playtest: room for the two button rows under the scroll, so the last lines (Mara's note) scroll instead of sitting under Retry
	dock(app, pn, host)
	var lid := str(ed.get("level_id", ""))
	if lid == "": lid = str(li.get("id", ""))
	var runs = PaperStrings.q(app, "runs")
	var run_n: int = ((runs as Array).size() if runs is Array else 1) + int(BuildKeeper.run_prior.get(lid, 0))   # counts on across a Retry / Keep improving
	var shown_id := str(li.get("title", lid)) if lid.begins_with("LIB_") and str(li.get("title", "")) != "" else lid   # a library stage is named by its chemical, not its internal id
	_line(vb, "%s · %s · %s" % [PaperStrings.t("PR_HEAD"), PaperStrings.t("PR_RUN") % run_n, shown_id], INKC, 26 if _k == "print" else 20, "Header")   # glass: the body ink (the skin lifts it to the same bright as the lines under it), not the grey of a footnote
	var not_met := not won and bool(rc.get("notMet", false))   # a test burn / first try that missed: the job is still open, not an abort
	var glass := _k != "print"   # glass card: no asterisks and no "FLASKS" word; the headline is the flask row, the verdict in plain words beside the flasks
	var banner := _line(vb, PaperStrings.t("PR_DONE") if won else (PaperStrings.t("PR_NOTMET") if not_met else PaperStrings.t("PR_ABORT")), EqTheme.PEN_GREEN if won else (EqTheme.INK if not_met else EqTheme.RED), 30 if _k == "print" else 36, "Banner")
	if glass: banner.text = PaperStrings.t("PR_DONE_G") if won else (PaperStrings.t("PR_NOTMET_G") if not_met else PaperStrings.t("PR_ABORT_G"))
	var cend := career_end(app)   # bug 187: a sold or closed Works is not an aborted run
	if cend != "" and not won and not not_met: banner.text = PaperStrings.t("PR_CAREER_" + cend.to_upper() + ("_G" if glass else ""))
	# flasks, stamped
	var stars: Dictionary = rc.get("stars", {})
	var earned: Array = stars.get("earned", [false, false, false])
	var fr := HBoxContainer.new(); fr.name = "Flasks"; fr.add_theme_constant_override("separation", 14); vb.add_child(fr)
	if glass: vb.remove_child(banner); banner.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; banner.autowrap_mode = TextServer.AUTOWRAP_OFF; fr.add_child(banner)
	else: fr.add_child(EqTheme.label(PaperStrings.t("PR_STARS"), 22, INKC, _k))
	var n_stamped := 0
	for i in range(3):
		var f := Notebook.Flask.new(); f.filled = bool(earned[i]) if i < earned.size() else false
		if f.filled: n_stamped += 1; f.name = "Stamp_%d" % i
		f.pivot_offset = Vector2(23, 23); f.rotation_degrees = [-9.0, 5.0, -3.0][i]; f.modulate = Color(1, 1, 1, 1.0 if f.filled else 0.45); fr.add_child(f)
	var frv := VBoxContainer.new(); frv.name = "FlaskFold"; frv.add_theme_constant_override("separation", 3); frv.visible = _flask_open   # interface pass: the flask rules fold under one key on the glass card
	_call_line(vb, rc)   # bug 156 / callit33: headline and flasks, then the CALL IT line, so it is in view at every size; the flask rules and Mara's note follow
	var after_call := vb.get_child_count()   # glass: the goals come next (moved up below), the flask rules and the numbers fold away
	# art review 6.5: while the card is up the intercom does not repeat its goal line ("Goal met: ..."); it points at the card (the old line stays in the log)
	if app.chrome != null and app.chrome.intercom != null and str(app.chrome.intercom.last().get("text", "")).begins_with(PaperStrings.t("IC_GOAL_MET").split("%s")[0]):
		app.chrome.intercom.say("MARA", PaperStrings.t("IC_SEE_CARD"), "info")
	# every empty flask says why: its rule and, where the level measures it, the value against the target (bug 77)
	var rules: Array = rc.get("starRules", []) if rc.get("starRules") is Array else []
	var nows: Array = rc.get("starNow", []) if rc.get("starNow") is Array else []
	for i in range(3):
		var got := earned.size() > i and bool(earned[i])
		var rule := str(rules[i]) if i < rules.size() else (str(rc.get("starRule3", "")) if i == 2 else "")
		if rule == "" or rule.begins_with("lv.") or (got and i != 2): continue   # flask 3 is always told (the slip says what it asks)
		var own: Array = rc.get("starOwn", []) if rc.get("starOwn") is Array else []
		var met_not_paid := not got and i > 0 and own.size() > i and bool(own[i])   # bug 150: this flask's own condition holds; it is awarded once the goals are met too
		var col := INKC if (got or met_not_paid) else EqTheme.RED.darkened(0.15)
		_line(frv if glass else vb, "FLASK %d: %s%s" % [i + 1, rule, ("  (met; it counts once the goals are met)" if met_not_paid else "")], col, 19, "FlaskRule%d" % (i + 1))
		var now := str(nows[i]) if i < nows.size() and nows[i] != null else ""
		if now != "" and not got and not met_not_paid: _line(frv if glass else vb, "      " + now, col, 18, "FlaskNow%d" % (i + 1))
	# Mara's note in blue pen, at the margin: the first sentence here, the rest under the Numbers key (the card was a wall of text)
	var lesson_rest := ""
	var note_box: Control = null
	if str(rc.get("lesson", "")) != "":
		var lt := str(rc.lesson); var cut := _first_sentence_end(lt)
		var lead := lt.left(cut) if cut > 0 else lt
		if cut > 0: lesson_rest = lt.substr(cut).strip_edges()
		var nt := PanelContainer.new(); nt.name = "Margin"; var ns := StyleBoxEmpty.new(); ns.content_margin_top = 8; nt.add_theme_stylebox_override("panel", ns)
		var nl := EqTheme.label("%s: %s" % [str(li.get("setter", PaperStrings.t("PR_MARA"))).capitalize(), lead], 19, EqTheme.PEN_BLUE if _k == "print" else INKC, "sans"); nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nt.add_child(nl)
		nt.rotation_degrees = -0.8 if _k == "print" else 0.0; vb.add_child(nt); note_box = nt
		if app.chrome != null and app.chrome.intercom != null and float(li.get("shiftLen", 0)) > 0.0: app.chrome.intercom.say(str(li.get("setter", "mara")), str(rc.lesson), "info")   # bug 137: the log line is the card's own, so the two quote one run
	var abort_t := str(rc.get("abortText", "")) if bool(rc.get("aborted", not won)) and not won else ""
	if abort_t != "": _line(vb, abort_t, INKC if (not_met or glass) else EqTheme.RED.darkened(0.15), 21 if glass else 22, "Verdict")   # glass: the headline is already red on an abort; the sentence reads in body ink   # the engine's whole sentence: never "lost: (...)" around a fragment
	elif str(rc.get("verdictText", "")) != "": _line(vb, str(rc.verdictText), INKC, 21 if glass else 22, "Verdict")
	if won and str(rc.get("cause", "")) != "":   # a win that still broke a stated limit (bug 149): the card says why, in the warning colour
		_line(vb, PaperStrings.t("PR_CAUSE") + ": " + str(rc.cause), EqTheme.RED.darkened(0.15), 22, "Cause")
	if not won:
		if str(rc.get("cause", "")) != "" and abort_t == "":
			_line(vb, PaperStrings.t("PR_CAUSE") + ": " + str(rc.cause), EqTheme.RED.darkened(0.15), 22, "Cause")
		if str(rc.get("equation", "")) != "":
			var cl := Circled.new(); cl.name = "Equation"; cl.text = str(rc.equation); cl.circle_last = true; cl.size_px = 32 if glass else 20; cl.plain = glass; vb.add_child(cl)
	# goals
	var gbox := VBoxContainer.new(); gbox.name = "GoalsBox"; gbox.add_theme_constant_override("separation", 4 if glass else 3); vb.add_child(gbox)
	_line(gbox, "", INKC, 10)
	_line(gbox, "Goals" if glass else "GOALS", INKC.lerp(Color.WHITE, 0.3) if glass else INKC, 18 if glass else 22)
	var goal_rows: Array = rc.get("goals", []) if (rc.get("goals") is Array and not (rc.get("goals") as Array).is_empty()) else li.get("goals", [])   # the card's own verdicts (PASS is held back when the shift ended off spec)
	for g in goal_rows:
		var ok := bool(g.get("met", false))
		var gr := HBoxContainer.new(); gr.name = "GoalRow_" + str(g.key); gr.add_theme_constant_override("separation", 10); gbox.add_child(gr)
		gr.add_child(chip(ok, "GoalChip_" + str(g.key)))
		var gl := _line(gr, str(g.text), INKC if (ok or glass) else EqTheme.RED.darkened(0.15), 21 if glass else 21, "Goal_" + str(g.key))   # glass: the chip carries the colour, the sentence stays in body ink
		gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if glass:   # interface pass: verdict first. Headline, the call, the goals; then one paragraph; everything else behind a key
		vb.move_child(gbox, after_call)
		var air := Control.new(); air.name = "GoalsAir"; air.custom_minimum_size = Vector2(0, 10); air.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_child(air); vb.move_child(air, after_call + 1)
		var hd := vb.get_node_or_null("Header") as Label
		if hd != null: hd.label_settings = EqTheme.settings(18, INKC.lerp(Color.WHITE, 0.3), _k)   # the run stamp is a footnote; the headline under it is the verdict
		if note_box != null and not won and (abort_t != "" or str(rc.get("verdictText", "")) != ""): vb.remove_child(note_box)   # a missed run already says what went wrong: the setter's line waits under Numbers
		else: note_box = null
	# metrics, the comparison slip and the histogram: folded under one key, so the card stays a narrow strip beside the plant (pass 3)
	_line(vb, "", INKC, 8)
	var dv := VBoxContainer.new(); dv.name = "Detail"; dv.add_theme_constant_override("separation", 3); dv.visible = _detail_open
	var dk := (EqTheme.link_button(("Numbers ▴" if _detail_open else "Numbers ▾"), 17) if glass else EqTheme.key_button(("Numbers ▴" if _detail_open else "Numbers ▾"), false, 16)); dk.name = "DetailKey"; dk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dk.tooltip_text = "The run's numbers, and how other runs did."
	dk.pressed.connect(func():
		_detail_open = not _detail_open; dv.visible = _detail_open; dk.text = "Numbers ▴" if _detail_open else "Numbers ▾"
		if is_instance_valid(sc) and is_instance_valid(vb): _fit.call_deferred(app, pn, sc, vb, max_h))
	if glass:   # the fold keys share one row of quiet text keys: Flasks (what each one asks, and why an empty one is empty), Numbers
		var folds := HBoxContainer.new(); folds.name = "Folds"; folds.add_theme_constant_override("separation", 22); vb.add_child(folds)
		if frv.get_child_count() > 0:
			var have := 0
			for e in earned: if bool(e): have += 1
			var ft := "Flasks %d of 3" % have
			var fk := EqTheme.link_button(ft + (" ▴" if _flask_open else " ▾"), 17); fk.name = "FlaskKey"; fk.tooltip_text = "What each flask asks."
			fk.pressed.connect(func():
				_flask_open = not _flask_open; frv.visible = _flask_open; fk.text = ft + (" ▴" if _flask_open else " ▾")
				if is_instance_valid(sc) and is_instance_valid(vb): _fit.call_deferred(app, pn, sc, vb, max_h))
			folds.add_child(fk)
		folds.add_child(dk); vb.add_child(frv); vb.add_child(dv)
		if note_box != null: dv.add_child(note_box)
	else: vb.add_child(dk); vb.add_child(dv); frv.free()
	if lesson_rest != "":
		var nr := _line(dv, lesson_rest, EqTheme.PEN_BLUE if _k == "print" else INKC, 19, "MarginRest"); nr.add_theme_constant_override("line_spacing", 2)
		_line(dv, "", INKC, 8)
	_line(dv, PaperStrings.t("PR_METRICS"), INKC, 22)
	for m in rc.get("metrics", []):
		var vtxt := metric_text(float(m.value), str(m.unit))
		_line(dv, _pad(str(m.label), 22) + vtxt, INKC, 21, "Metric_" + str(m.key))
	# F33: an incident level prints the three answers side by side (your fix, the contractor, ignore it)
	var lvw = PaperStrings.q(app, "levelView")
	if lvw is Dictionary and (lvw as Dictionary).get("slip") is Dictionary:
		_line(dv, "", INKC, 8)
		var sl := CompareSlip.make(lvw.slip); sl.name = "PrintSlip"; dv.add_child(sl)
	# histogram: only on a finished plant
	var hg = rc.get("histogram")
	if won and hg is Dictionary:
		_line(dv, "", INKC, 8)
		_line(dv, PaperStrings.t("PR_HIST") + " · " + str(hg.get("title", hg.metric)) + ((" (" + str(hg.unit) + ")") if str(hg.get("unit", "")) != "" else ""), INKC, 22, "HistHead")
		_line(dv, "%s|%s" % [_pad(str(hg.get("unit", "")) if str(hg.get("unit", "")) != "" else str(hg.get("title", "")), 15), PaperStrings.t("PR_HIST_AXIS")], INKC.lerp(Color.WHITE, 0.3), 16, "HistAxis")   # the axes: left the value of the metric, bars the number of other runs
		var bins: Array = hg.bins; var edges: Array = hg.edges; var mx := 1.0
		for b in bins: mx = maxf(mx, float(b))
		var you := float(hg.you)
		for i in range(bins.size()):
			var lo := float(edges[i]); var hi := float(edges[i + 1])
			var mine: bool = (i == int(hg.youBin)) if hg.has("youBin") else ((you >= lo and you < hi) or (i == bins.size() - 1 and you >= lo))   # the engine names the bin; older cards fall back to the edges
			var bar := "█".repeat(maxi(int(round(float(bins[i]) / mx * 14.0)), 1 if int(bins[i]) > 0 else 0))
			var lbls: Array = hg.get("labels", [])
			var edge_t := str(lbls[i]) if i < lbls.size() else CbKit.num(lo, 0)   # the engine's labels carry the decimals that keep neighbours apart
			var hi_t := str(lbls[i + 1]) if i + 1 < lbls.size() else CbKit.num(hi, 0)
			var range_t := "%s–%s" % [edge_t, hi_t]   # a bucket is a range: the YOU marker's value always falls inside the label it sits on (round 7: 22,260 beside a "22,043" bar)
			_line(dv, "%s|%s %d%s" % [_pad(range_t, 15), bar, int(bins[i]), "  " + PaperStrings.t("PR_YOU") + " " + PaperStrings.num(you) if mine else ""], EqTheme.PEN_BLUE if mine else INKC, 20, "Hist_%d" % i)
	var code := str(rc.get("designCode", ""))   # the full code goes to the clipboard; the sheet prints a short fingerprint
	if code != "": _line(vb if _k == "print" else dv, "CODE %s…%s  (%d chars)" % [code.substr(0, 10), code.substr(code.length() - 6), code.length()], INKC.lerp(Color.WHITE, 0.4), 16, "Code")
	var gap := Control.new(); gap.name = "EndGap"; gap.custom_minimum_size = Vector2(0, 22); vb.add_child(gap)   # bug 88: the last line clears the scroll edge above the button rows
	# buttons on the paper edge
	var row := HFlowContainer.new(); row.add_theme_constant_override("h_separation", 10); row.add_theme_constant_override("v_separation", 6); vb0.add_child(row)
	var retry := EqTheme.key_button(PaperStrings.t("PR_RETRY"), not won, 18); retry.name = "Retry"
	retry.pressed.connect(func(): _retry(app, host)); row.add_child(retry)
	if won:   # keep the build and chase the remaining flasks: a fresh attempt on the same plant (stars only ever go up)
		var kp := EqTheme.key_button(PaperStrings.t("PR_KEEP"), false, 18); kp.name = "KeepImproving"
		kp.pressed.connect(func():
			host.queue_free(); app.end_ui = null
			if str(app.b.g.get("level", "")) == "CAREER":   # the Career is one five-year run: "Keep improving" goes back to the ledger and the reviews, it does not wipe the run
				if app.lvbay != null: app.lvbay.refresh(true)
				return
			await app.get_tree().process_frame; BuildKeeper.restart(app, true)); row.add_child(kp)
	if won and CareerIncident.can_back(app):   # F29: the fixed loop goes back to the Career, at the month it left
		var bk := EqTheme.key_button("Back to the Career", true, 18); bk.name = "BackToCareer"
		bk.pressed.connect(func(): host.queue_free(); app.end_ui = null; CareerIncident.back(app)); row.add_child(bk)
	var nxt := str(ed.get("next_level", ""))
	if nxt.begins_with("CAREER_FIX") or str(app.b.g.get("level", "")).begins_with("CAREER_FIX"): nxt = ""   # an incident level is reached from the Career board only
	if won and nxt != "":
		var nb := EqTheme.key_button(PaperStrings.t("PR_NEXT"), true, 18); nb.name = "Next"; nb.pressed.connect(func(): host.queue_free(); app.end_ui = null; app.start_level(nxt, true)); row.add_child(nb)
	var cp := (EqTheme.link_button(PaperStrings.t("PR_COPY"), 17) if glass else EqTheme.key_button(PaperStrings.t("PR_COPY"), false, 18)); cp.name = "Copy"
	cp.pressed.connect(func(): DisplayServer.clipboard_set(str(rc.get("designCode", ""))); app.toast(PaperStrings.t("PR_COPIED"), "good"))
	if glass:   # one primary key, first and wide; the rest quiet. Copy design code is a text key under Numbers
		cp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; dv.add_child(cp)
		var pri: Button = null
		for nm in ["Next", "BackToCareer", "Retry"]:
			var c := row.get_node_or_null(nm) as Button
			if c != null and (nm != "Retry" or not won): pri = c; break
		if pri != null: row.move_child(pri, 0); pri.custom_minimum_size.x = maxf(pri.custom_minimum_size.x, 190.0)
		for c in row.get_children():
			if c != pri and c is Button and (c as Button).name == "Retry" and won: EqTheme.as_link(c as Button, 17); (c as Button).custom_minimum_size.x = maxf((c as Button).custom_minimum_size.x, EqTheme.PHONE_TAP if CbLayout.phone else 0.0)   # after a win, starting over is the least likely move
	else: row.add_child(cp)
	host.set_meta("stamped", n_stamped); host.set_meta("has_histogram", won and hg is Dictionary)
	_fit.call_deferred(app, pn, sc, vb, max_h)
	app.focus_dialog()
	return true

## Round 3: the card is a strip on the right side, so the plant stays in view on the left.
## Pass 3: narrower (the numbers fold under one key): about 28 % of the window, 460 px at the least, 620 at the most.
static var _detail_open := false   ## the Numbers fold, remembered for the session
static var _flask_open := false    ## the Flasks fold (glass card), remembered for the session
static func dock_w(vs: Vector2) -> float: return minf(clampf(vs.x * 0.28, 460.0, 620.0), vs.x - 24.0)

## Pixels at the bottom the docked card leaves to the console (zero on a phone, where only the thumb clusters stand there).
static func _console_reserve(app) -> float:
	if CbLayout.phone or app.chrome == null: return 0.0
	return app.chrome.console_height() + 8.0

## Bug 172: a tall card ran up under the pause gear (top right) and killed it. The card keeps GEAR_CLEAR px from the top, so the gear (and Esc) always work with a card up.
const GEAR_CLEAR := 66.0
static func _clear_gear(pn: Control) -> void:
	if not is_instance_valid(pn) or not pn.is_inside_tree(): return
	var top := pn.get_global_rect().position.y
	if top >= GEAR_CLEAR: return
	pn.offset_top += GEAR_CLEAR - top; pn.offset_bottom += GEAR_CLEAR - top

const PHONE_TOP := 76.0   ## logical px: under the gear key (10 + 62 + 4)
static func dock(app, pn: Control, host: Control) -> void:
	var vs: Vector2 = app.get_viewport().get_visible_rect().size
	var w := dock_w(vs)
	if pn.has_meta("cb_dlg"): pn.remove_meta("cb_dlg")   # the shell's recentre would put it back in the middle
	if CbLayout.phone:   # a phone held sideways: the card hangs from just under the gear (which stays in reach) and runs down over the console; 526 px of room, not the 500 the centred card took
		pn.set_anchors_preset(Control.PRESET_TOP_RIGHT); pn.grow_horizontal = Control.GROW_DIRECTION_BEGIN; pn.grow_vertical = Control.GROW_DIRECTION_END
		pn.offset_right = -12.0; pn.offset_left = pn.offset_right - w
		pn.offset_top = PHONE_TOP; pn.offset_bottom = PHONE_TOP
		_phone_primary(app, pn, host)
	else:
		pn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		pn.offset_right = -12.0 - app.inset.z; pn.offset_left = pn.offset_right - w
		var lift := -_console_reserve(app) * 0.5   # bug 87: the card stands above the console, so the strip chart's right end stays in view
		pn.offset_top = lift; pn.offset_bottom = lift; pn.grow_vertical = Control.GROW_DIRECTION_BOTH
		_clear_gear.call_deferred(pn)
	if app.plant_world != null:
		app.plant_world.end_cover = w + 24.0; app.plant_world._apply()
		if app.lvbay != null: app.lvbay.layout()
		if not host.tree_exiting.is_connected(_undock.bind(app)): host.tree_exiting.connect(_undock.bind(app))
		var vp: Viewport = app.get_viewport()
		if pn.has_meta("redock"): return   # one re-dock per resize is already waiting
		# capture ids, not the nodes: the card is often freed before the next resize, and a lambda holding a freed node logs an error when it fires
		var ids := [app.get_instance_id(), pn.get_instance_id(), host.get_instance_id()]
		var again := func():
			var a = instance_from_id(ids[0]); var p = instance_from_id(ids[1]); var h = instance_from_id(ids[2])
			if a == null or p == null or h == null or (p as Node).is_queued_for_deletion(): return
			(p as Node).remove_meta("redock"); dock(a, p, h)
		pn.set_meta("redock", true)
		vp.size_changed.connect(again, CONNECT_ONE_SHOT)

## Phone pass 3: the card's primary action (Next job, or Retry when the run was lost) leaves the card and stands where the phone's primary key always stands
## (bottom right, the right thumb), so the same thumb ends a job the way it started it.
static func _phone_primary(app, pn: Control, host: Control) -> void:
	var k := pn.find_child("Next", true, false) as Button
	if k == null:
		var r := pn.find_child("Retry", true, false) as Button
		if r != null and not bool(host.get_meta("won", false)): k = r
	if k == null: k = host.get_node_or_null("Next") as Button
	if k == null: k = host.get_node_or_null("Retry") as Button
	if k == null: return
	if k.get_parent() != host: k.reparent(host, false)
	var pr := PhoneHud.primary_rect_for(app.vw(), app.vs_h())
	k.custom_minimum_size = pr.size; k.position = pr.position; k.size = pr.size
	k.add_theme_font_size_override("font_size", EqTheme.fs(20))

static func _undock(app) -> void:
	if app != null and is_instance_valid(app) and app.plant_world != null: app.plant_world.end_cover = 0.0; app.plant_world._apply()
	if app != null and is_instance_valid(app) and app.lvbay != null: app.lvbay.layout()

## A metric value with its unit. Money units (USD, USD/h, USD/t, USD/yr, $) read the way the rest of the game writes money: "$84,200", "$14.90 /t".
static func metric_text(v: float, unit: String) -> String:
	var u := unit.strip_edges()
	if u == "$" or u.to_upper() == "USD": return "$" + PaperStrings.num(v)
	if u.to_upper().begins_with("USD/"): return "$" + PaperStrings.num(v) + " /" + u.substr(4)
	if u.begins_with("$/"): return "$" + PaperStrings.num(v) + " /" + u.substr(2)
	if u == "" and is_equal_approx(v, roundf(v)): return PaperStrings.num(v, true)   # a count (trips, lifts) is a whole number, never "2.00"
	return PaperStrings.num(v) + " " + unit

## The Career's ending when the Works was sold or shut down ("sold", "shut"), else "".
static func career_end(app) -> String:
	if app == null or app.b == null or str(app.b.g.get("level", "")) != "CAREER": return ""
	var lv = app.b.q("levelView")
	var e := str((lv as Dictionary).get("dashboard", {}).get("ending", "")) if lv is Dictionary else ""
	return e if e in ["sold", "shut"] else ""

## Retry keeps the design (units, pipes, knob values, answers) and says so: edit it, then commission again.
static func _retry(app, host: Control) -> void:
	var cend := career_end(app)
	if is_instance_valid(host): host.queue_free()
	app.end_ui = null
	await app.get_tree().process_frame
	if cend != "":   # bug 183: a sold Works has no design to keep: Retry is a new Career (the kept acts would play the old run again, to the same sale)
		BuildKeeper.clear_log(); app._career_fresh(); return
	var rr: Dictionary = BuildKeeper.restart(app, true)
	if app.chrome != null and (app.chrome.engine_phase() == "design" or int(rr.get("fails", 0)) != 0): app.chrome.intercom.say("MARA", PaperStrings.t("IC_RETRY_KEPT") if int(rr.get("fails", 0)) == 0 else PaperStrings.t("IC_STOP_FAIL") % ", ".join(PackedStringArray(rr.get("missing", []))), "info")

static func _fit(app, pn: Control, sc: ScrollContainer, vb: VBoxContainer, max_h: float) -> void:
	var tree := pn.get_tree()
	for i in 2:
		await tree.process_frame
		if not is_instance_valid(pn): return   # the card was closed before it was fitted
	if not is_instance_valid(sc) or not is_instance_valid(vb): return
	sc.custom_minimum_size.y = clampf(vb.get_combined_minimum_size().y + 4.0, 160.0, max_h)
	# the whole card (header margins, the scroll, the button rows) must fit the window: the scroll gives up what the rest needs (sizes check, 1280x800:
	# the last paragraph ran under the Retry row)
	await tree.process_frame
	if not is_instance_valid(pn) or not is_instance_valid(sc): return
	var vh: float = app.vs_h()   # the safe area (the viewport is taller by the notch and corner insets)
	var rest := pn.get_combined_minimum_size().y - sc.custom_minimum_size.y
	sc.custom_minimum_size.y = clampf(sc.custom_minimum_size.y, 120.0, maxf(120.0, vh - (PHONE_TOP + 8.0 + PhoneHud.TAP + PhoneHud.GAP * 2.0 if CbLayout.phone else GEAR_CLEAR + _console_reserve(app)) - rest))   # phone: the card stops above the thumb row (its primary key stands there)
	pn.reset_size(); dock(app, pn, pn.get_parent())
