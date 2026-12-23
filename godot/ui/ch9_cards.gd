class_name Ch9Cards
extends Ch9Board
## L35 (start-up SOP) and L36 (permit to work): punched procedure cards on a pegboard. The rack holds the available cards (tap to add), the sequence is the ordered
## run (up/down to reorder, x to remove); each placed card carries the engine trace: done, blocked (amber) or hazard (red stamp) with its text. Gauges show the plant
## state, the footer minutes against the reference.
const FLAG_NAMES := {"cool": "COOLING", "flare": "FLARE", "circ": "CIRC", "leak": "TIGHT", "h2": "H2 IN", "red": "REDUCED", "in1": "IN 1", "in2": "IN 2", "out1": "OUT 1", "out2": "OUT 2",
	"bleedIn": "BLEED IN", "bleedOut": "BLEED OUT", "passOut": "PASSING", "blind": "BLIND", "dep": "DEPRESS", "drained": "DRAINED", "gas": "GAS TEST", "lock": "LOCKED", "open": "OPEN", "clean": "CLEAN", "back": "BACK IN"}
const FLAG_BAD := ["passOut"]
## False while the plant has not run (design phase, a fresh start or a Retry): the sheet shows the plan, so a card is never stamped DONE and the gauges stay at
## the plant's cold start; hazards and blocked cards still show (they are what the plan is checked for). Bug 31.
var ran := true

func skin() -> String: return "cork" if _is_sop() else "clipboard"   ## look 3: the start-up cards pinned on cork; the permit on a clipboard

func _draw() -> void:
	super()
	if physical(): return
	# pegboard holes behind everything
	var step := 22.0
	for y in range(int(step * 0.5), int(size.y), int(step)):
		for x in range(int(step * 0.5), int(size.x), int(step)): draw_circle(Vector2(x, y), 2.2, Color(0, 0, 0, 0.28))

func board_sb() -> StyleBoxFlat:
	var sb := EqTheme.porcelain_sb(4, 8.0); sb.bg_color = Color("#C9B48C") if not GlassSkin.on() else PAPER; return sb   # pass 2: the cork rack is glass in the new look

func _is_sop() -> bool: return str(view.get("kind", "")) == "sop"

func _build() -> void:
	var sop := _is_sop()
	_calm_on()
	if _plain: _build_calm(sop); return
	if CbLayout.phone:   # phone pass 3 (bug 98): the task cards come first; the status block (gauges, lamps, figures, missing steps: about 310 px) folds into one line that opens on a tap
		body.add_child(_status_strip(sop))
		if status_open:
			body.add_child(_gauges())
			body.add_child(_summary())
	else:
		body.add_child(head("START-UP SOP CARDS" if sop else "PERMIT TO WORK", ""))
		if physical() and skin() == "cork":   # look 3: the plant's state is a note pinned on the cork, so its figures read on paper
			var nv := VBoxContainer.new(); nv.add_theme_constant_override("separation", 4); nv.add_child(_gauges()); nv.add_child(_summary())
			var note := _note(nv); body.add_child(note); BoardSkin.pin(note, Color("#2D5DA8"))
		else:
			body.add_child(_gauges())
			body.add_child(_summary())
	var split: BoxContainer = (VBoxContainer.new() if narrow else HBoxContainer.new()); split.add_theme_constant_override("separation", 10); body.add_child(split)
	# rack
	var rack := VBoxContainer.new(); rack.add_theme_constant_override("separation", 2); rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rack.size_flags_stretch_ratio = 0.9; split.add_child(rack)
	var cards: Array = view.get("cards", view.get("steps", []))
	var rh := HBoxContainer.new(); rh.add_theme_constant_override("separation", 8); rack.add_child(rh)
	rh.add_child(tape("CARD RACK", 12)); var cl := lbl("%d cards" % cards.size(), 11, ink(), "sans"); cl.tooltip_text = "Scroll the sheet if the last card is below the fold."; cl.mouse_filter = Control.MOUSE_FILTER_PASS; rh.add_child(cl)   # F32: one short line at 16 px, so the rack never shifts when the sequence column grows
	for c in cards:
		var rc := _rack_card(c, sop); rack.add_child(rc)
		if physical() and skin() == "cork": BoardSkin.pin(rc)
	# sequence
	var seq := VBoxContainer.new(); seq.add_theme_constant_override("separation", 4); seq.size_flags_horizontal = Control.SIZE_EXPAND_FILL; seq.size_flags_stretch_ratio = 1.15; split.add_child(seq)
	var sh := HBoxContainer.new(); seq.add_child(sh); sh.add_child(tape("SEQUENCE", 12)); var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sh.add_child(sp)
	sh.add_child(key("CLEAR", func(): emit_act("clear")))
	var order: Array = view.get("order", []); var trace: Array = view.get("trace", [])
	if order.is_empty():
		var hint := lbl(EqVerb.adapt("Tap cards on the rack to build the order."), 13, ink() if physical() else Color("#3A3020"), "sans" if physical() else "mono"); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; seq.add_child(hint)
	for i in order.size():
		var ev := {}
		for e in trace: if int(e.i) == i: ev = e
		var sc := _seq_card(order[i], i, order.size(), ev); seq.add_child(sc)
		if physical() and skin() == "cork": BoardSkin.pin(sc, Color("#2E7D4F") if str(ev.get("kind", "")) == "done" and ran else Color("#C8323C"))

## Round two (1224): the state of the plan in one word, two figures, three gauges; what is missing behind a text key; then the cards and the order.
const LIT := {"cool": "cooling", "flare": "flare", "circ": "circulation", "leak": "leak test", "h2": "hydrogen in", "red": "catalyst reduced", "in1": "inlet 1", "in2": "inlet 2", "out1": "outlet 1", "out2": "outlet 2",
	"bleedIn": "inlet bleed", "bleedOut": "outlet bleed", "blind": "blind", "dep": "depressured", "drained": "drained", "gas": "gas test", "lock": "locks", "open": "opened", "clean": "cleaned", "back": "back in"}
func _build_calm(sop: bool) -> void:
	var top := VBoxContainer.new(); top.add_theme_constant_override("separation", 8)
	var halted := bool(view.get("halted", false)); var safe := bool(view.get("safe", false)); var ok := bool(view.get("ready" if sop else "done", false))
	var word := "Halted" if halted else (("Ready" if ok else "Not ready") if sop else ("Back in service" if ok else "Out of service"))
	var mins := float(view.get("mins", 0.0)); var loss := float(view.get("lossUSD", 0.0)); var bud := float(view.get("budgetUSD", 0.0))
	var figs: Array = [["%s min" % fnum(mins), ("reference to beat: %s" % fnum(view.get("refMins", 0))) if sop else "%s h" % fnum(view.get("hours", 0), 1)], [usd(loss), "lost, of %s" % usd(bud), STAMP_RED if loss > bud else EqTheme.INK]]
	for f in figs: if f.size() < 3: f.append(EqTheme.INK)
	top.add_child(hero(word, STAMP_RED if halted else (OKGREEN if ok else AMBER_INK), "Safe" if safe else "Unsafe", figs, OKGREEN if safe else STAMP_RED))
	(top.find_child("HeroUnder", true, false) as Label).name = "Safety"
	if not sop:
		var refv := float(view.get("refLossUSD", -1.0))
		top.add_child(lbl("ref hidden until you call it" if refv < 0.0 else "ref %s, three flasks at %s or less (ref +%d %%)" % [usd(refv), usd(float(view.get("starLossUSD", refv))), int(view.get("starTolPct", 3))], 13, PENCIL, "sans"))
	var g := _gauges() as Gauges; g.plain = true; g.custom_minimum_size = Vector2(300, 50); top.add_child(g)
	var st: Dictionary = g.view.get("state", {}); var lit: Array = []
	for k in (["cool", "flare", "circ", "leak", "h2", "red"] if sop else ["in1", "in2", "out1", "out2", "bleedIn", "bleedOut", "blind", "dep", "drained", "gas", "lock", "open", "clean", "back"]):
		if float(st.get(k, 0)) >= 0.5: lit.append(LIT[k])
	var bad := not sop and float(st.get("passOut", 0)) >= 0.5
	var ll := lbl("The outlet valve is passing" if bad else ("Done: " + ", ".join(PackedStringArray(lit)) if not lit.is_empty() else ("Nothing done yet" if ran or (view.get("order", []) as Array).is_empty() else "Planned, not run yet")), 13, STAMP_RED if bad else PENCIL, "sans"); ll.name = "Lit"
	if sop: ll.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; ll.clip_text = true
	else: ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ll.custom_minimum_size = Vector2(100, 26 if sop else 50); ll.tooltip_text = ", ".join(PackedStringArray(lit)); ll.mouse_filter = Control.MOUSE_FILTER_PASS; top.add_child(ll)
	var miss: Array = view.get("missing", [])
	if sop:   # one height, ready or not: the cards below keep their place
		if not ok and miss.size() > 0: fold(top, "missing", "%d steps missing" % miss.size() if miss.size() > 1 else "1 step missing", func(box: Control):
			var ml := lbl("Not ready, missing: " + "; ".join(PackedStringArray(miss)), 13, EqTheme.INK, "sans"); ml.name = "MissingList"; ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ml.custom_minimum_size.x = 240; box.add_child(ml), EqTheme.INK)
		else:
			var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 32); top.add_child(gap)
	body.add_child(_note(top) if physical() and skin() == "cork" else top)
	var cork := physical() and skin() == "cork"
	var split: BoxContainer = (VBoxContainer.new() if narrow else HBoxContainer.new()); split.add_theme_constant_override("separation", 18); body.add_child(split)
	var rack := VBoxContainer.new(); rack.add_theme_constant_override("separation", 4); rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL; split.add_child(rack)
	var cards: Array = view.get("cards", view.get("steps", [])); var order: Array = view.get("order", []); var trace: Array = view.get("trace", [])
	var used := {}
	for o in order: used[str(o.id)] = true
	var rh := HBoxContainer.new(); rh.custom_minimum_size.y = 34; rack.add_child(rh); rh.add_child(lbl("%d cards" % cards.size(), 14, ink(), "semi"))
	for c in cards:
		var rc := _rack_card(c, sop) as Button; rack.add_child(rc)
		for st2 in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new(); sb.bg_color = Color("#F6F1E2") if st2 == "normal" else Color("#FFFCF0"); sb.set_corner_radius_all(4); sb.content_margin_left = 26 if cork else 12; sb.content_margin_right = 10; sb.content_margin_top = 5; sb.content_margin_bottom = 5
			if not cork: sb.bg_color = Color(EqTheme.INK, 0.05 if st2 == "normal" else 0.1)
			if st2 == "focus": sb.border_color = EqTheme.TEAL; sb.set_border_width_all(2)
			rc.add_theme_stylebox_override(st2, sb)
		rc.add_theme_font_size_override("font_size", EqTheme.fs(17 if _big else 16)); rc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if rc.text.length() > 28 else TextServer.AUTOWRAP_OFF
		if used.has(str(c.id)):   # already on the plan: it steps back, so what is left to use is what stands out
			for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: rc.add_theme_color_override(cn, Color(EqTheme.INK, 0.42))
		elif cork: BoardSkin.pin(rc)
	var seq := VBoxContainer.new(); seq.add_theme_constant_override("separation", 4); seq.size_flags_horizontal = Control.SIZE_EXPAND_FILL; seq.size_flags_stretch_ratio = 1.2; split.add_child(seq)
	var sh := HBoxContainer.new(); sh.custom_minimum_size.y = 34; seq.add_child(sh); var sl := lbl("Your order", 14, ink(), "semi"); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sh.add_child(sl)
	if not order.is_empty(): sh.add_child(quiet("Clear", func(): emit_act("clear")))
	else:
		var hint := lbl(EqVerb.adapt("Tap a card to put it on the plan."), 13, ink(), "sans"); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hint.custom_minimum_size.x = 120; seq.add_child(hint)
	for i in order.size():
		var ev := {}
		for e in trace: if int(e.i) == i: ev = e
		seq.add_child(_seq_calm(order[i], i, order.size(), ev, cork))

## One step of the plan: its number, its name, a tick or one word for what went wrong, and three quiet keys.
func _seq_calm(o: Dictionary, i: int, n: int, ev: Dictionary, cork: bool) -> Control:
	var kind := str(ev.get("kind", "")); if kind == "done" and not ran: kind = ""
	var col: Color = {"done": OKGREEN, "blocked": AMBER_INK, "hazard": STAMP_RED}.get(kind, Color(0, 0, 0, 0))
	var p := PanelContainer.new(); p.name = "SeqCard_%d" % i; p.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#F6F1E2") if cork else Color(EqTheme.INK, 0.05); sb.set_corner_radius_all(4); sb.border_color = col; sb.border_width_left = 4; sb.content_margin_left = 12; sb.content_margin_right = 4; sb.content_margin_top = 3; sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); p.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 2); v.add_child(h)
	var nm := lbl("%d  %s" % [i + 1, str(o.label)], 14, EqTheme.INK, "sans"); nm.label_settings = EqTheme.settings(17 if _big else 16, EqTheme.INK, "sans"); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER; nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm.custom_minimum_size = Vector2(60, 0); h.add_child(nm)
	if kind != "": h.add_child(lbl({"done": "✓", "blocked": "Blocked", "hazard": "Hazard"}[kind], 14, col, "semi"))
	for k in [["▲", i - 1, i == 0, "Earlier"], ["▼", i + 1, i == n - 1, "Later"], ["×", -9, false, "Take it off the plan"]]:
		var to := int(k[1]); var b := quiet(str(k[0]), func(): (emit_act("remove", [i]) if to == -9 else emit_act("move", [i, to])), 13, PENCIL)
		b.disabled = bool(k[2]); b.tooltip_text = str(k[3]); b.custom_minimum_size = Vector2(26, 30); b.modulate.a = 0.0 if b.disabled else 1.0; h.add_child(b)
	if str(ev.get("text", "")) != "" and kind != "done":
		var t := lbl(str(ev.text), 13, col, "sans"); t.tooltip_text = "after %d min" % int(ev.t); t.mouse_filter = Control.MOUSE_FILTER_PASS; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t)
	return p

## Look 3: a sheet of paper on the cork, for what is read rather than moved (the gauges and the figures).
func _note(inner: Control) -> PanelContainer:
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color("#F4EFE0"); sb.border_color = Color("#B9AC8C"); sb.set_border_width_all(1)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 16; sb.content_margin_bottom = 8; sb.shadow_color = Color(0, 0, 0, 0.35); sb.shadow_size = 4; sb.shadow_offset = Vector2(2, 3)
	p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_PASS; p.add_child(inner); return p

## Phone: the status of the sheet in one line (ready or not, safe or not, minutes against the reference); a tap shows or hides the gauges and the figures. Kept for the session.
static var status_open := false
func status_line(sop: bool) -> String:
	var parts: Array = []
	if sop: parts.append("Ready" if bool(view.get("ready", false)) else "Not ready (%d missing)" % (view.get("missing", []) as Array).size())
	else: parts.append("Back in service" if bool(view.get("done", false)) else "Out of service")
	parts.append("safe" if bool(view.get("safe", false)) else "unsafe")
	if bool(view.get("halted", false)): parts.append("halted")
	parts.append("%s min" % fnum(float(view.get("mins", 0.0))) + (" of %s" % fnum(view.get("refMins", 0)) if sop else ""))
	return " · ".join(PackedStringArray(parts))
func _refold() -> void: set_view(view)   ## a rebuild that keeps the page where it was
func _status_strip(sop: bool) -> Control:
	var b := key(("Start-up cards" if sop else "Permit to work") + ": " + status_line(sop) + ("  ▴" if status_open else "  ▾"), func(): status_open = not status_open; _refold.call_deferred(), false, 13)
	b.name = "StatusStrip"; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = "Show or hide the gauges and the figures"
	var bad := not bool(view.get("safe", false)) or bool(view.get("halted", false))
	b.add_theme_color_override("font_color", STAMP_RED if bad else EqTheme.INK)
	return b

func _card_sb(col: Color, edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.border_color = edge; sb.set_border_width_all(1); sb.border_width_left = 3; sb.set_corner_radius_all(3)
	sb.content_margin_left = 8; sb.content_margin_right = 6; sb.content_margin_top = 3; sb.content_margin_bottom = 3; sb.shadow_color = Color(0, 0, 0, 0.25); sb.shadow_size = 2; sb.shadow_offset = Vector2(1, 2)
	return sb

func _rack_card(c: Dictionary, sop: bool) -> Control:
	var b := Button.new(); b.focus_mode = Control.FOCUS_ALL; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = ("%s  (%d min)" % [str(c.label), int(c.mins)]) if int(c.mins) >= 0 else str(c.label); b.tooltip_text = str(c.label)   # mins -1: the call-it answer, shown once the call is locked
	if b.text.length() <= 38: b.autowrap_mode = TextServer.AUTOWRAP_OFF   # a one-line card stays one line (an autowrap button reserves two), so the whole rack fits
	b.add_theme_font_override("font", EqTheme.font("sans")); b.add_theme_font_size_override("font_size", EqTheme.fs(12))   # F32: the narrower sans keeps a 38-character card on one line at 16 px
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(st, EqTheme.INK)
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, _card_sb(Color("#F6EFD9") if st != "hover" else Color("#FFFAE8"), Color("#8A7A55") if st != "focus" else EqTheme.TEAL))
	if physical() and _is_sop():   # look 3: room on the card's left for its push pin
		for st in ["normal", "hover", "pressed", "focus"]: (b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 24
	b.custom_minimum_size = Vector2(0, maxf(24.0, Ch9Board.tmin()))
	if sop and c.get("pre") != null and str(c.get("pre")) != "": b.tooltip_text = str(c.pre)   # (a null "pre" showed a stray tooltip reading "None" on a touch hold)
	b.pressed.connect(func(): emit_act("add", [c.id]))
	return b

func _seq_card(o: Dictionary, i: int, n: int, ev: Dictionary) -> Control:
	var kind := str(ev.get("kind", ""))
	if kind == "done" and not ran: kind = ""
	var col := Color("#F6EFD9"); var edge := Color("#8A7A55")
	match kind:
		"done": edge = OKGREEN
		"blocked": col = Color("#F7E7B8"); edge = AMBER_INK
		"hazard": col = Color("#F3D3CC"); edge = STAMP_RED
		_: col = Color("#E4DCC3")
	var csb := _card_sb(col, edge)
	if physical() and _is_sop(): csb.content_margin_top = 12   # look 3: room at the top for the push pin
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", csb); p.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); p.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); v.add_child(h)
	h.add_child(lbl("%d." % (i + 1), 13, PENCIL, "mono_bold"))
	var nm := lbl(str(o.label), 13, EqTheme.INK, "mono_bold"); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm.custom_minimum_size = Vector2(60, 0); h.add_child(nm)   # a long card name wraps, it never truncates
	if kind == "hazard": h.add_child(stamp("HAZARD", STAMP_RED))
	elif kind == "blocked": h.add_child(stamp("BLOCKED", AMBER_INK))
	elif kind == "done": h.add_child(stamp("DONE", OKGREEN))
	var hk := h   # the move / remove keys: on a phone sheet (two columns of 290 px) they stand on a row of their own under the card's name; the name had 80 px and wrapped letter by letter
	if CbLayout.phone:
		hk = HBoxContainer.new(); hk.add_theme_constant_override("separation", 8); v.add_child(hk)
		var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hk.add_child(sp2)
	var up := key("▲", func(): emit_act("move", [i, i - 1]), false, 11); up.disabled = i == 0; up.custom_minimum_size = Vector2(maxf(26.0, Ch9Board.tmin()), maxf(24.0, Ch9Board.tmin())); hk.add_child(up)
	var dn := key("▼", func(): emit_act("move", [i, i + 1]), false, 11); dn.disabled = i == n - 1; dn.custom_minimum_size = Vector2(maxf(26.0, Ch9Board.tmin()), maxf(24.0, Ch9Board.tmin())); hk.add_child(dn)
	var rm := key("×", func(): emit_act("remove", [i]), false, 12); rm.custom_minimum_size = Vector2(maxf(26.0, Ch9Board.tmin()), maxf(24.0, Ch9Board.tmin())); hk.add_child(rm)
	if str(ev.get("text", "")) != "":
		var t := lbl("%s   (t+%d min)" % [str(ev.text), int(ev.t)], 12, STAMP_RED if kind == "hazard" else AMBER_INK, "sans"); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t)
	return p

func _summary() -> Control:
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 16)
	h.custom_minimum_size = Vector2(0, (56.0 if not narrow else 84.0) if _is_sop() else 80.0)   # a narrow sheet (470 px at 1280) wraps the figures onto three rows   # F32: at 16 px the figures wrap onto two or three rows; the room is reserved so the rack below never moves when a number changes width
	var mins := float(view.get("mins", 0.0))
	if _is_sop():
		h.add_child(lbl("MIN %s" % fnum(mins), 13, Color("#1E2A2E"), "mono_bold"))
		h.add_child(lbl("reference to beat: %s min" % fnum(view.get("refMins", 0)), 12, PENCIL, "sans"))
		h.add_child(lbl("LOSS %s / %s" % [usd(float(view.get("lossUSD", 0.0))), usd(float(view.get("budgetUSD", 0.0)))], 13, STAMP_RED if float(view.get("lossUSD", 0)) > float(view.get("budgetUSD", 1)) else PENCIL, "mono_bold"))
		h.add_child(stamp("READY" if bool(view.get("ready", false)) else "NOT READY", OKGREEN if bool(view.get("ready", false)) else AMBER_INK))
	else:
		h.add_child(lbl("MIN %s  (%s h)" % [fnum(mins), fnum(view.get("hours", 0), 1)], 13, Color("#1E2A2E"), "mono_bold"))
		var refv := float(view.get("refLossUSD", -1.0))
		var refs := "ref hidden until you call it" if refv < 0.0 else "ref %s  ★★★ ≤ %s (ref +%d %%)" % [usd(refv), usd(float(view.get("starLossUSD", refv))), int(view.get("starTolPct", 3))]
		h.add_child(lbl("LOSS %s  %s  budget %s" % [usd(float(view.get("lossUSD", 0.0))), refs, usd(float(view.get("budgetUSD", 0.0)))], 13, PENCIL, "mono_bold"))
		h.add_child(stamp("BACK IN SERVICE" if bool(view.get("done", false)) else "OUT OF SERVICE", OKGREEN if bool(view.get("done", false)) else AMBER_INK))
	h.add_child(stamp("SAFE" if bool(view.get("safe", false)) else "UNSAFE", OKGREEN if bool(view.get("safe", false)) else STAMP_RED))
	if bool(view.get("halted", false)): h.add_child(stamp("HALTED", STAMP_RED))
	var miss: Array = view.get("missing", [])
	if _is_sop() and not bool(view.get("ready", false)) and miss.size() > 0:
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); v.add_child(h)
		var shown: Array = miss.slice(0, 2) if CbLayout.phone and miss.size() > 2 else miss   # a phone sheet is 330 px of height: the first two missing steps, the rest counted
		var ml := lbl("NOT READY, missing: " + "; ".join(PackedStringArray(shown)) + (" ... and %d more" % (miss.size() - 2) if shown.size() < miss.size() else ""), 12, AMBER_INK, "sans"); ml.name = "MissingList"; ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ml.custom_minimum_size = Vector2(240, ((120 if narrow else 96) if physical() else 70) if not CbLayout.phone else 0); v.add_child(ml)   # three 16 px lines are reserved (four on the pinned note, which is narrower): the cards below never move as the list shortens
		return v
	return h

func _gauges() -> Control:
	var g := Gauges.new(); g.view = view
	if not ran and view.get("initial") is Dictionary:
		g.view = view.duplicate(); g.view["state"] = view.initial
	g.sop = _is_sop(); g.custom_minimum_size = Vector2(300, 74 if _is_sop() else 92); return g

class Gauges extends Control:
	var view := {}
	var sop := true
	var plain := false   ## the calm sheet: a quiet caption, the figure, a thin bar with its limits; the lamps are a line of words on the sheet
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _bar(x: float, y: float, w: float, cap: String, v: float, lo: float, hi: float, marks: Array, col: Color) -> void:
		var f := EqTheme.font("mono_bold")
		if plain:
			var u := cap.get_slice(" ", 1) if cap.contains(" ") else ""; var nm: String = {"O2": "Oxygen", "P": "Pressure", "T": "Temperature", "RESIDUAL": "Residual gas"}.get(cap.get_slice(" ", 0), cap)
			if EqTheme.font("sans").get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(17)).x + EqTheme.font("semi").get_string_size("%s %s" % [Ch9Board.fnum(v, 1 if absf(v) < 10 else 0), u], HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(18)).x + 8.0 > w: nm = {"Oxygen": "O₂", "Pressure": "P", "Temperature": "Temp"}.get(nm, nm)   # a narrow sheet (1280x800)
			EqTheme.ds(self, EqTheme.font("sans"), Vector2(x, y + 18), nm, HORIZONTAL_ALIGNMENT_LEFT, w, EqTheme.fs(17), Ch9Board.PENCIL)
			EqTheme.ds(self, EqTheme.font("semi"), Vector2(x, y + 18), "%s %s" % [Ch9Board.fnum(v, 1 if absf(v) < 10 else 0), u], HORIZONTAL_ALIGNMENT_RIGHT, w, EqTheme.fs(18), EqTheme.INK)
			var rr := Rect2(x, y + 28, w, 6); draw_rect(rr, Color(EqTheme.INK, 0.14)); draw_rect(Rect2(rr.position, Vector2(w * clampf((v - lo) / (hi - lo), 0, 1), 6)), col)
			for m in marks:
				var mx2 := x + w * clampf((float(m[0]) - lo) / (hi - lo), 0, 1); draw_line(Vector2(mx2, y + 24), Vector2(mx2, y + 38), Color(m[1]), 2.0)
			return
		EqTheme.ds(self, f, Vector2(x, y + 11), "%s %s" % [cap, Ch9Board.fnum(v, 1 if absf(v) < 10 else 0)], HORIZONTAL_ALIGNMENT_LEFT, w, EqTheme.fs(12), Color("#1E2A2E"))
		var r := Rect2(x, y + 16, w, 9); draw_rect(r, Color("#3A3020")); draw_rect(Rect2(r.position, Vector2(r.size.x * clampf((v - lo) / (hi - lo), 0, 1), r.size.y)), col)
		for m in marks:
			var mx := x + w * clampf((float(m[0]) - lo) / (hi - lo), 0, 1); draw_line(Vector2(mx, y + 13), Vector2(mx, y + 28), Color(m[1]), 2.0)
	func _draw() -> void:
		var st: Dictionary = view.get("state", {}); var lim: Dictionary = view.get("limits", {})
		var bw := (size.x - (48.0 if plain else 20.0)) / 3.0; var gp := 24.0 if plain else 10.0
		if sop:
			var o2 := float(st.get("o2", 0)); var cl := Color("#2E8B57") if o2 < float(lim.get("o2Safe", 1)) else (Color("#E0A020") if o2 < float(lim.get("o2Loc", 5)) else Color("#C8323C"))
			_bar(0, 0, bw, "O2 %", o2, 0, 21, [[lim.get("o2Safe", 1), "#E0A020"], [lim.get("o2Loc", 5), "#C8323C"]], cl)
			var pp := float(st.get("p", 0)); _bar(bw + gp, 0, bw, "P bar", pp, 0, 100, [[lim.get("pFlareMax", 60), "#C8323C"]], Color("#2D5DA8") if pp <= float(lim.get("pFlareMax", 60)) else Color("#C8323C"))
			_bar(2 * (bw + gp), 0, bw, "T K", float(st.get("t", 0)), 280, 700, [[620, "#E0A020"]], Color("#C8793C"))
			_lamps(["cool", "flare", "circ", "leak", "h2", "red"], 36.0, st)
		else:
			var rs := float(st.get("resid", 0)); _bar(0, 0, bw * 1.4 if not plain else size.x, "RESIDUAL %", rs, 0, 100, [[view.get("residPass", 10), "#2E8B57"]], Color("#C8793C") if rs > float(view.get("residPass", 10)) else Color("#2E8B57"))
			_lamps(["in1", "in2", "out1", "out2", "bleedIn", "bleedOut", "passOut", "blind", "dep", "drained", "gas", "lock", "open", "clean", "back"], 34.0, st)
	func _lamps(keys: Array, y0: float, st: Dictionary) -> void:
		if plain: return
		var f := EqTheme.font("dymo"); var x := 0.0; var y := y0; var fs := EqTheme.fs(11)
		for k in keys:
			var on := float(st.get(k, 0)) >= 0.5; var cap: String = Ch9Cards.FLAG_NAMES.get(k, k)
			var w := f.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0
			if x + w > size.x: x = 0.0; y += 18.0
			var col := Color("#555") if not on else (Color("#C8323C") if Ch9Cards.FLAG_BAD.has(k) else Color("#2E8B57"))
			draw_circle(Vector2(x + 6, y + 8), 5.0, col); draw_arc(Vector2(x + 6, y + 8), 5.0, 0, TAU, 14, Color(0, 0, 0, 0.6), 1.0)
			EqTheme.ds(self, f, Vector2(x + 15, y + 12), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1E2A2E") if on else Color("#4A4030")); x += w + 4.0
