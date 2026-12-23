class_name Ch9Recon
extends Ch9Board
## L37: an analyst's logsheet. Meter table (reading with sigma, reconciled value, adjustment, z) with exclude and flag toggles, the RECONCILE key, node imbalances
## before and after, and chi-square against its critical value.

func board_sb() -> StyleBoxFlat:
	var sb := EqTheme.porcelain_sb(4, 8.0); sb.bg_color = Color("#F1F1E2"); return sb

func skin() -> String: return "logsheet"   ## look 3: the analyst's logsheet on a clipboard

func _draw() -> void:
	super()
	if physical(): return
	for y in range(36, int(size.y), 22): draw_line(Vector2(8, y), Vector2(size.x - 8, y), Color(PAPER_LINE, 0.55), 1.0)
	draw_line(Vector2(60, 0), Vector2(60, size.y), Color("#D88A8A", 0.7), 1.5)

func _build() -> void:
	_calm_on()
	if _plain and not (view.get("meters", []) as Array).is_empty(): _build_calm(); return
	body.add_child(head("DATA RECONCILIATION LOGSHEET", ""))
	var meters: Array = view.get("meters", [])
	if meters.is_empty(): body.add_child(lbl("No meter readings yet.", 13, PENCIL)); return
	var shown := bool(view.get("shown", false)); var zl := float(view.get("zLimit", 3.29))
	var g := GridContainer.new(); g.columns = 6; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 6); body.add_child(g)   # look 3: the tag stands over its meter and the two keys over each other, so the sheet fits the clipboard
	for c in ["TAG, METER", "READING ± σ", "RECON", "ADJ", "z", ""]: g.add_child(lbl(c, 11, PENCIL, "semi"))
	for m in meters:
		var ex := bool(m.excluded); var fl := bool(m.flagged)
		var dim := PENCIL if ex else Color("#1E2A2E")
		var tm := VBoxContainer.new(); tm.add_theme_constant_override("separation", 0); g.add_child(tm)
		tm.add_child(lbl(str(m.tag), 13, dim, "mono_bold"))
		var on: Array = m.get("onNodes", [])
		var nm := lbl(str(m.label) + (" (" + ", ".join(on) + ")" if on.size() > 0 else ""), 12, dim, "sans"); nm.custom_minimum_size = Vector2(130, 0); nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tm.add_child(nm)
		g.add_child(lbl("%s ± %s" % [fnum(m.reading, 2), fnum(m.sigma, 2)], 13, dim))
		g.add_child(lbl("—" if m.recon == null else fnum(m.recon, 2), 13, dim))
		g.add_child(lbl("—" if m.adjust == null else ("%+.2f" % float(m.adjust)), 13, dim))
		var big := m.z != null and absf(float(m.z)) > zl and not ex   # an excluded (flagged) meter is out of the balance: its alarm is cleared, the number stays as the evidence
		g.add_child(lbl("—" if m.z == null else ("%+.2f" % float(m.z)) + (" !" if big else (" out" if ex else "")), 13, STAMP_RED if big else dim, "mono_bold"))
		var ks := VBoxContainer.new(); ks.add_theme_constant_override("separation", 2); g.add_child(ks)
		ks.add_child(key("INCLUDE" if ex else "EXCLUDE", func(): emit_act("include" if ex else "exclude", [m.i]), ex, 11))
		ks.add_child(key("UNFLAG" if fl else "FLAG", func(): emit_act("unflag" if fl else "flag", [m.i]), fl, 11))
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 12); body.add_child(bar)
	bar.add_child(key("RECONCILE", func(): emit_act("reconcile"), true, 15))
	var c2 := float(view.get("chi2", 0.0)); var cc := float(view.get("chi2Crit", 0.0)); var bad := c2 > cc
	bar.add_child(lbl("χ² %s  vs critical %s" % [fnum(c2, 2), fnum(cc, 2)], 14, STAMP_RED if bad else OKGREEN, "mono_bold"))
	if shown: bar.add_child(stamp("GROSS ERROR" if bad else "CONSISTENT", STAMP_RED if bad else OKGREEN))
	if view.get("rmsErr") != null: bar.add_child(lbl("rms %s" % fnum(float(view.rmsErr), 3), 12, PENCIL))
	var cn := lbl(str(view.get("chi2Note", "")), 11, PENCIL, "sans"); cn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; body.add_child(cn)
	body.add_child(lbl("flag fee %s per flagged meter · budget %s" % [usd(float(view.get("flagFeeUSD", 0.0))), usd(float(view.get("budgetUSD", 0.0)))], 12, PENCIL))
	body.add_child(HSeparator.new())
	body.add_child(head("NODE IMBALANCES", "raw meters → reconciled flows"))
	var ng := GridContainer.new(); ng.columns = 4; ng.add_theme_constant_override("h_separation", 14); body.add_child(ng)
	for n in view.get("nodes", []):
		ng.add_child(lbl(str(n.id), 13, Color("#1E2A2E"), "mono_bold"))
		var nl := lbl(str(n.label), 12, PENCIL, "sans"); nl.custom_minimum_size = Vector2(200, 0); nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ng.add_child(nl)
		ng.add_child(lbl("%+.3f" % float(n.imbalance), 13, STAMP_RED if (absf(float(n.imbalance)) > float(n.tol) if n.has("tol") else absf(float(n.imbalance)) > 0.5) else Color("#1E2A2E")))
		ng.add_child(lbl("→ " + ("%+.3f" % float(n.imbalanceAfter)) if shown else "→ —", 13, (OKGREEN if bool(n.get("closes", true)) else STAMP_RED) if shown else PENCIL))

## Round two (1224): the test's verdict in words with the one key that runs it; a line per meter; the balances and the arithmetic behind text keys.
func _build_calm() -> void:
	body.add_theme_constant_override("separation", 6)
	var shown := bool(view.get("shown", false)); var zl := float(view.get("zLimit", 3.29)); var c2 := float(view.get("chi2", 0.0)); var cc := float(view.get("chi2Crit", 0.0)); var bad := c2 > cc
	var h := hero("The meters disagree" if bad else "The meters agree", STAMP_RED if bad else OKGREEN, "chi-square %s against a limit of %s" % [fnum(c2, 2), fnum(cc, 2)] + (", rms %s" % fnum(float(view.rmsErr), 3) if view.get("rmsErr") != null else ""))
	var rk := key("Reconcile", func(): emit_act("reconcile"), true, 15); rk.name = "Reconcile"; rk.custom_minimum_size = Vector2(130, 46); rk.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(rk); body.add_child(h)
	var gap := Control.new(); gap.custom_minimum_size.y = 4; body.add_child(gap)
	for m in view.get("meters", []):
		var ex := bool(m.excluded); var fl := bool(m.flagged); var on: Array = m.get("onNodes", []); var big: bool = m.z != null and absf(float(m.z)) > zl and not ex
		var row := HBoxContainer.new(); row.name = "Meter_%d" % int(m.i); row.add_theme_constant_override("separation", 10); row.custom_minimum_size.y = 58; body.add_child(row)
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -2); row.add_child(v)
		v.add_child(lbl(str(m.label), 15, Color(EqTheme.INK, 0.5) if ex else EqTheme.INK, "semi"))
		var dim := lbl(str(m.tag) + ("" if m.adjust == null else ", moved %+.2f" % float(m.adjust)) + ("" if m.z == null else ", z %+.2f" % float(m.z)), 13, PENCIL, "sans"); dim.name = "Dim"; dim.tooltip_text = "On " + ", ".join(PackedStringArray(on)) if on.size() > 0 else ""; dim.mouse_filter = Control.MOUSE_FILTER_PASS; v.add_child(dim)
		var fv := VBoxContainer.new(); fv.alignment = BoxContainer.ALIGNMENT_CENTER; fv.add_theme_constant_override("separation", -2); row.add_child(fv)
		var f1 := lbl(fnum(m.reading, 2) if m.recon == null else fnum(m.recon, 2), 20, EqTheme.INK if not ex else Color(EqTheme.INK, 0.5), "semi"); f1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; fv.add_child(f1)
		var f2 := lbl("± %s" % fnum(m.sigma, 2) if m.recon == null else "read %s ± %s" % [fnum(m.reading, 2), fnum(m.sigma, 2)], 13, PENCIL, "sans"); f2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; fv.add_child(f2)
		var st := "Flagged" if fl else ("Left out" if ex else ("" if m.z == null else ("Suspect" if big else "Fine")))
		var sl := lbl(st, 14, STAMP_RED if big else (PENCIL if ex or fl else OKGREEN), "semi"); sl.name = "Status"; sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; sl.custom_minimum_size.x = 74; sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; sl.mouse_filter = Control.MOUSE_FILTER_PASS
		sl.tooltip_text = "" if m.z == null else "z = %+.2f, limit %s" % [float(m.z), fnum(zl, 2)]; row.add_child(sl)
		var ks := VBoxContainer.new(); ks.alignment = BoxContainer.ALIGNMENT_CENTER; ks.add_theme_constant_override("separation", 0); ks.custom_minimum_size.x = 84; row.add_child(ks)
		var kx := quiet("Put back" if ex else "Leave out", func(): emit_act("include" if ex else "exclude", [m.i]), 13); kx.name = "Exclude"; kx.custom_minimum_size.y = 28; ks.add_child(kx)
		var kf := quiet("Unflag" if fl else "Flag", func(): emit_act("unflag" if fl else "flag", [m.i]), 13); kf.name = "Flag"; kf.custom_minimum_size.y = 28; ks.add_child(kf)
	fold(body, "nodes", "The three balances", func(box: Control):
		for n in view.get("nodes", []):
			var nh := HBoxContainer.new(); nh.add_theme_constant_override("separation", 12); box.add_child(nh)
			var nl := lbl(str(n.id) + "  " + str(n.label), 13, PENCIL, "sans"); nl.custom_minimum_size.x = 160; nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nh.add_child(nl)
			nh.add_child(lbl("%+.2f" % float(n.imbalance), 14, STAMP_RED if (absf(float(n.imbalance)) > float(n.tol) if n.has("tol") else absf(float(n.imbalance)) > 0.5) else EqTheme.INK, "semi"))
			if shown: nh.add_child(lbl("now %+.2f" % float(n.imbalanceAfter), 14, OKGREEN if bool(n.get("closes", true)) else STAMP_RED, "semi")))
	fold(body, "test", "How the test works", func(box: Control):
		for t in [str(view.get("chi2Note", "")), "A flag costs %s, from a budget of %s." % [usd(float(view.get("flagFeeUSD", 0.0))), usd(float(view.get("budgetUSD", 0.0)))]]:
			var cn := lbl(t, 13, PENCIL, "sans"); cn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cn.custom_minimum_size.x = 200; box.add_child(cn))
