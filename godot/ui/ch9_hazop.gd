class_name Ch9Hazop
extends Ch9Board
## L34: the HAZOP worksheet on a clipboard. A 6x5 grid of parameters x guide words (click a cell to simulate that deviation on the node), the row editor
## for the selected cell (cause, consequence, safeguard pickers) and the typewriter rows with pencil ticks and crosses once graded.
const CLS_COL := {"none": Color("#CFE0CF"), "operability": Color("#F1DFA0"), "corrosion": Color("#EDBE8A"), "equipment": Color("#E79A86"), "release": Color("#DC6B6B")}
var sel_p := ""
var sel_g := ""
var _pick := {}              ## "p.g" -> {cause, cons, safe} the player last chose

func skin() -> String: return "whiteboard"   ## look 3: the HAZOP grid is drawn up on the whiteboard in the control room

var _footer: HBoxContainer   ## sticky: ADD / REPLACE / REMOVE ROW stay in view while the worksheet scrolls

func _init() -> void:
	super()
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 4); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	remove_child(scroll); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scroll)
	_footer = HBoxContainer.new(); _footer.name = "Footer"; _footer.add_theme_constant_override("separation", 8); vb.add_child(_footer)
	add_child(vb)

## Bug 174: the sheet keeps its height: a board that grows with each row moved ADD ROW and the cells the player was about to press.
## It is as tall as its content once (the hall board must fit the window), then keeps that height: the rows added later scroll inside it.
var _locked_h := false
func _shrinks() -> bool: return not _locked_h
func fit(w: float, h: float, p_narrow: bool) -> void:
	_locked_h = false
	super(w, h, p_narrow)
func _shrink() -> void:
	super()
	if is_inside_tree() and fit_h > 0.0 and body.get_combined_minimum_size().y > 120.0: _locked_h = true
func _extra_h() -> float: return _footer.get_combined_minimum_size().y + 8.0

func _build() -> void:
	for c in _footer.get_children(): _footer.remove_child(c); c.queue_free()
	var cov: Dictionary = view.get("coverage", {}); var node: Dictionary = view.get("node", {})
	_calm_on()
	if _plain: _build_calm(node, cov); return
	body.add_child(head("HAZOP WORKSHEET", str(node.get("label", ""))))
	var prop := float(view.get("proposalUSD", 0.0)); var bud := float(view.get("budgetUSD", 0.0))
	var line := HFlowContainer.new(); line.add_theme_constant_override("h_separation", 14); line.add_theme_constant_override("v_separation", 2); body.add_child(line)   # wraps: the design line ran off the right edge
	var covd := int(cov.get("covered", 0)); var need := int(cov.get("needed", 0))
	line.add_child(lbl("COVERED %d / %d" % [covd, need], 14, OKGREEN if covd == need and need > 0 else PENCIL, "mono_bold"))
	line.add_child(lbl("PROPOSAL %s / %s" % [usd(prop), usd(bud)], 14, STAMP_RED if prop > bud else PENCIL, "mono_bold"))
	var des: Dictionary = node.get("design", {})
	if not des.is_empty():
		line.add_child(lbl("T in %s K  T sat %s K  dew %s K  NTU %s" % [fnum(des.get("tIn", 0)), fnum(des.get("tSat", 0)), fnum(des.get("tDew", 0)), fnum(des.get("ntu", 0), 1)], 12, PENCIL))
	var grid := Grid.new(); grid.view = view; grid.sel_p = sel_p; grid.sel_g = sel_g; grid.custom_minimum_size = Vector2(300, Grid.TOPH + float(view.get("params", []).size()) * Grid.CH + 4.0)
	grid.wb = physical(); grid.picked.connect(_on_cell); body.add_child(grid)
	_editor()
	_rows()

## Round two (1224): how many deviations are covered, large; the money beside it; the design figures behind a text key; the grid without its hatching; the rows as lines.
func _build_calm(node: Dictionary, cov: Dictionary) -> void:
	var prop := float(view.get("proposalUSD", 0.0)); var bud := float(view.get("budgetUSD", 0.0)); var covd := int(cov.get("covered", 0)); var need := int(cov.get("needed", 0))
	body.add_theme_constant_override("separation", 8)
	body.add_child(hero("%d of %d covered" % [covd, need], OKGREEN if covd == need and need > 0 else EqTheme.INK, str(node.get("label", "")), [[usd(prop), "of %s" % usd(bud), STAMP_RED if prop > bud else EqTheme.INK]]))
	var des: Dictionary = node.get("design", {})
	if not des.is_empty(): fold(body, "design", "Design figures", func(box: Control):
		var dl := lbl("Gas in at %s K, steam side at %s K, acid dew point %s K, NTU %s" % [fnum(des.get("tIn", 0)), fnum(des.get("tSat", 0)), fnum(des.get("tDew", 0)), fnum(des.get("ntu", 0), 1)], 13, PENCIL); dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size.x = 200; box.add_child(dl))
	var grid := Grid.new(); grid.name = "Grid"; grid.view = view; grid.sel_p = sel_p; grid.sel_g = sel_g; grid.plain = true; grid.custom_minimum_size = Vector2(300, Grid.TOPH + float(view.get("params", []).size()) * Grid.CH + 4.0)
	grid.wb = physical(); grid.picked.connect(_on_cell); body.add_child(grid)
	_editor()
	var rows: Array = view.get("rows", [])
	body.add_child(lbl("Your rows: %d" % rows.size() if not rows.is_empty() else "No rows yet", 14, ink(), "semi"))
	for r in rows:
		rule_line(body)
		var h := HBoxContainer.new(); h.name = "SheetRow_%s_%s" % [str(r.param), str(r.guide)]; h.add_theme_constant_override("separation", 10); body.add_child(h)
		var graded := bool(r.get("graded", false)); var wrong := 0; var parts: Array = []
		for f in [["cause", "causeOk", view.get("causes", []), "causeLabel"], ["cons", "consOk", view.get("consequences", []), "consLabel"], ["safe", "safeOk", view.get("safeguards", []), "safeLabel"]]:
			var ok := bool(r.get(f[1], true)); if graded and not ok: wrong += 1
			parts.append(str(r.get(f[3], _label_of(f[2], str(r[f[0]])))) + (" ✗" if graded and not ok else ""))
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); h.add_child(v)
		v.add_child(lbl("%s: %s" % [str(r.get("paramLabel", r.param)), str(r.get("guideLabel", r.guide)).to_lower()], 15, EqTheme.INK, "semi"))
		var dl2 := lbl(", ".join(PackedStringArray(parts)), 13, PENCIL if wrong == 0 else STAMP_RED, "sans"); dl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl2.custom_minimum_size.x = 160; v.add_child(dl2)
		if graded: var gl := lbl("Right" if wrong == 0 else "Wrong", 14, OKGREEN if wrong == 0 else STAMP_RED, "semi"); gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(gl)
		var x := quiet("×", func(): emit_act("removeRow", [r.param, r.guide]), 15, PENCIL); x.custom_minimum_size = Vector2(32, 32); x.tooltip_text = "Remove this row"; h.add_child(x)

func _cell(p: String, g: String) -> Dictionary:
	for c in view.get("cells", []): if c.param == p and c.guide == g: return c
	return {}

func _on_cell(p: String, g: String) -> void:
	sel_p = p; sel_g = g
	var c := _cell(p, g)
	if bool(c.get("meaningful", false)) and not bool(c.get("simulated", false)): emit_act("simulate", [p, g]); return
	_render()

func _label_of(arr: Array, id: String) -> String:
	for x in arr: if x.id == id: return str(x.label)
	return id

func _editor() -> void:
	if not _plain: body.add_child(HSeparator.new())
	if sel_p == "" and _plain:
		_footer.add_child(lbl(EqVerb.adapt("Tap a cell to try that deviation on the node."), 14, ink(), "sans")); return
	if sel_p == "":
		_footer.add_child(lbl("Pick a cell: it simulates that deviation on the node.", 13, PENCIL, "sans"))
		body.add_child(lbl("Pick a cell: it simulates that deviation on the node.", 14, PENCIL, "sans")); return
	var c := _cell(sel_p, sel_g)
	var title := "%s  /  %s" % [_label_of(view.get("params", []), sel_p), _label_of(view.get("guides", []), sel_g)]
	body.add_child(lbl(title.to_upper(), 15, Color("#1E2A2E"), "mono_bold") if not _plain else lbl("%s: %s" % [_label_of(view.get("params", []), sel_p), _label_of(view.get("guides", []), sel_g).to_lower()], 21, EqTheme.INK, "semi"))
	if not bool(c.get("meaningful", false)): body.add_child(lbl("No meaningful deviation here.", 14, PENCIL, "sans")); return
	var sim = c.get("sim", null)
	if sim is Dictionary:
		var s := "T out %s K   dew margin %s K   tube metal %s K\n%s   steam %s bar   carry-over %s" % [fnum(sim.tOut), fnum(sim.dewMargin), fnum(sim.tubeMetal), ("uncovered in %s min" % fnum(sim.tUncoverMin)) if float(sim.tUncoverMin) < 9999.0 else "never uncovered", fnum(sim.pSteam, 1), "YES" if int(sim.carry) == 1 else "no"]
		if _plain:
			body.add_child(lbl(_label_of(view.get("consequences", []), str(sim.cls)), 20, STAMP_RED if int(sim.sev) >= 2 else OKGREEN, "semi"))
			fold(body, "sim", "What the simulation read", func(box: Control): box.add_child(lbl(s, 13, PENCIL)))
		else:
			body.add_child(lbl(s, 13, PENCIL))
			body.add_child(lbl("Simulated consequence: " + _label_of(view.get("consequences", []), str(sim.cls)).to_upper(), 14, STAMP_RED if int(sim.sev) >= 2 else OKGREEN, "semi"))
	var key_ := sel_p + "." + sel_g
	var cur: Dictionary = _pick.get(key_, {})
	var causes: Array = []
	for cid in c.get("causes", []): causes.append({"id": cid, "label": _label_of(view.get("causes", []), str(cid))})
	var cons: Array = view.get("consequences", []); var sgs: Array = view.get("safeguards", [])
	var row := GridContainer.new(); row.columns = 2 if not narrow else 1; row.add_theme_constant_override("h_separation", 8); body.add_child(row)
	var ob_c := _picker(row, "CAUSE", causes, str(cur.get("cause", "")), func(id): _remember(key_, "cause", id))
	var ob_k := _picker(row, "CONSEQUENCE", cons, str(cur.get("cons", "")), func(id): _remember(key_, "cons", id))
	var sg_items: Array = []
	for x in sgs: sg_items.append({"id": x.id, "label": "%s  %s%s" % [x.label, usd(float(x.priceUSD)), " (installed)" if bool(x.installed) else ""]})
	var ob_s := _picker(row, "SAFEGUARD", sg_items, str(cur.get("safe", "")), func(id): _remember(key_, "safe", id))
	var btns := _footer
	btns.add_child(key(("Add row" if _plain else "ADD ROW") if not bool(c.get("row", false)) else ("Replace row" if _plain else "REPLACE ROW"), func(): emit_act("addRow", [sel_p, sel_g, _sel(ob_c), _sel(ob_k), _sel(ob_s)]); _reveal_row(sel_p, sel_g), true))
	if bool(c.get("row", false)): btns.add_child(key("REMOVE ROW", func(): emit_act("removeRow", [sel_p, sel_g])) if not _plain else quiet("Remove row", func(): emit_act("removeRow", [sel_p, sel_g])))

## Bug 157: the new line of the worksheet lies below the fold, behind the sticky ADD ROW key: once the sheet is drawn again the scroll brings that line into view.
func _reveal_row(p: String, g: String) -> void:
	if not is_inside_tree(): return
	for i in 3: await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree(): return
	var r := find_child("SheetRow_%s_%s" % [p, g], true, false) as Control
	if r != null: scroll.ensure_control_visible(r)

func _remember(k: String, f: String, id: String) -> void:
	var d: Dictionary = _pick.get(k, {}); d[f] = id; _pick[k] = d

func _sel(ob: OptionButton) -> String: return str(ob.get_item_metadata(ob.selected)) if ob.selected >= 0 else ""

func _picker(parent: Control, cap: String, items: Array, cur: String, on_pick: Callable) -> OptionButton:
	var box := VBoxContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 1); parent.add_child(box)
	box.add_child(lbl(cap if not _plain else cap.capitalize(), 11, PENCIL, "semi" if not _plain else "sans"))
	var ob := OptionButton.new(); ob.add_theme_font_override("font", EqTheme.font("mono" if not _plain else "sans")); ob.add_theme_font_size_override("font_size", EqTheme.fs(_sz(13)))
	ob.add_theme_color_override("font_color", EqTheme.INK); ob.add_theme_color_override("font_hover_color", EqTheme.INK); ob.add_theme_color_override("font_focus_color", EqTheme.INK); ob.add_theme_color_override("font_pressed_color", EqTheme.INK)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := EqTheme.key_sb(false, st if st != "focus" else "hover"); sb.content_margin_top = 4; sb.content_margin_bottom = 4; ob.add_theme_stylebox_override(st, sb)
	ob.clip_text = true; ob.custom_minimum_size = Vector2(0, 32); ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var idx := 0
	for i in items.size():
		ob.add_item(str(items[i].label)); ob.set_item_metadata(i, items[i].id)
		if str(items[i].id) == cur: idx = i
	if items.size() > 0: ob.select(idx); on_pick.call(str(items[idx].id))
	ob.item_selected.connect(func(i: int): on_pick.call(str(ob.get_item_metadata(i))))
	box.add_child(ob)
	return ob

func _rows() -> void:
	body.add_child(HSeparator.new())
	var rows: Array = view.get("rows", [])
	body.add_child(head("WORKSHEET ROWS", "%d" % rows.size()))
	if rows.is_empty(): body.add_child(lbl("No rows yet.", 14, PENCIL, "sans"))
	for r in rows:
		var h := HFlowContainer.new(); h.name = "SheetRow_%s_%s" % [str(r.param), str(r.guide)]; h.add_theme_constant_override("h_separation", 10); body.add_child(h)
		var graded := bool(r.get("graded", false))
		h.add_child(lbl("%s / %s" % [str(r.get("paramLabel", r.param)), str(r.get("guideLabel", r.guide))], 14, Color("#1E2A2E"), "semi"))
		for f in [["cause", "causeOk", view.get("causes", []), "causeLabel"], ["cons", "consOk", view.get("consequences", []), "consLabel"], ["safe", "safeOk", view.get("safeguards", []), "safeLabel"]]:
			var ok := bool(r.get(f[1], true)); var col := PENCIL if not graded else (OKGREEN if ok else STAMP_RED)
			h.add_child(lbl(("› " if f[0] != "cause" else "") + str(r.get(f[3], _label_of(f[2], str(r[f[0]])))) + ("" if not graded else (" ✓" if ok else " ✗")), 14, col, "sans"))
		h.add_child(key("×", func(): emit_act("removeRow", [r.param, r.guide])))

class Grid extends Control:
	signal picked(p: String, g: String)
	var view := {}
	var sel_p := ""
	var sel_g := ""
	var plain := false   ## round two: words in sentence case, open cells empty until they are tried, cells that mean nothing left blank
	var wb := false   ## look 3: drawn in marker on the whiteboard (open cells are the bare board, lines in blue marker)
	const HW := 150.0
	const TOPH := 30.0
	const CH := 48.0   ## two lines of label per row
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_STOP; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _cw() -> float: return (size.x - HW) / maxf(view.get("guides", []).size(), 1)
	func _rect(i: int, j: int) -> Rect2: return Rect2(HW + j * _cw(), TOPH + i * CH, _cw(), CH)
	func _get_tooltip(at: Vector2) -> String:
		var ps: Array = view.get("params", []); var gs: Array = view.get("guides", [])
		for i in ps.size():
			if at.x < HW and at.y >= TOPH + i * CH and at.y < TOPH + (i + 1) * CH: return str(ps[i].label)
			for j in gs.size():
				if _rect(i, j).has_point(at):
					for x in view.get("cells", []):
						if x.param == ps[i].id and x.guide == gs[j].id:
							if not bool(x.meaningful): return "%s / %s: no meaningful deviation" % [ps[i].label, gs[j].label]
							if bool(x.simulated): return "%s / %s: %s (T out %d K)" % [ps[i].label, gs[j].label, x.sim.cls, int(round(float(x.sim.tOut)))]
							return EqVerb.adapt("%s / %s: tap to simulate" % [ps[i].label, gs[j].label])
		for j in gs.size():
			if at.y < TOPH and at.x >= HW + j * _cw() and at.x < HW + (j + 1) * _cw(): return str(gs[j].label)
		return ""
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var ps: Array = view.get("params", []); var gs: Array = view.get("guides", [])
			for i in ps.size(): for j in gs.size():
				if _rect(i, j).has_point(e.position): picked.emit(ps[i].id, gs[j].id); accept_event(); return
	func _draw_plain(ps: Array, gs: Array) -> void:
		var sans := EqTheme.font("sans"); var semi := EqTheme.font("semi"); var fs := EqTheme.fs(17); var line := Color(0.12, 0.2, 0.3, 0.38)
		for j in gs.size():
			var gt := str(gs[j].label); EqTheme.ds(self, sans, Vector2(HW + j * _cw(), 20), gt.left(1).to_upper() + gt.substr(1).to_lower(), HORIZONTAL_ALIGNMENT_CENTER, _cw(), fs, Ch9Board.PENCIL)
		for i in ps.size():
			var pt := str(ps[i].label); var two := semi.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > HW - 8
			draw_multiline_string(semi, Vector2(0, TOPH + i * CH + (19 if two else 30)), pt, HORIZONTAL_ALIGNMENT_LEFT, HW - 6, fs, 2, EqTheme.INK)
			for j in gs.size():
				var r := _rect(i, j).grow(-2.5); var c := {}
				for x in view.get("cells", []): if x.param == ps[i].id and x.guide == gs[j].id: c = x
				if not bool(c.get("meaningful", false)): draw_rect(Rect2(r.get_center() - Vector2(5, 0.75), Vector2(10, 1.5)), Color(line, 0.25)); continue
				var state := str(c.get("rowState", ""))
				if bool(c.get("simulated", false)):
					var sm: Dictionary = c.sim; draw_rect(r, Color(Ch9Hazop.CLS_COL.get(str(sm.cls), Color.WHITE), 0.85))
					EqTheme.ds(self, semi, Vector2(r.position.x, r.get_center().y + 6), {"none": "OK", "operability": "Operation", "corrosion": "Corrosion", "equipment": "Equipment", "release": "Release"}.get(str(sm.cls), "?"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, EqTheme.fs(16), EqTheme.INK)
				if state in ["covered", "wrong"] and not bool(c.get("simulated", false)): EqTheme.ds(self, semi, Vector2(r.position.x, r.get_center().y + 8), "✓" if state == "covered" else "✗", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Ch9Board.OKGREEN if state == "covered" else Ch9Board.STAMP_RED)
				elif state in ["covered", "wrong"]: EqTheme.ds(self, semi, Vector2(r.position.x, r.position.y + 15), "✓" if state == "covered" else "✗", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4, 16, Ch9Board.OKGREEN if state == "covered" else Ch9Board.STAMP_RED)
				draw_rect(r, line, false, 1.0)
				if str(ps[i].id) == sel_p and str(gs[j].id) == sel_g: draw_rect(r.grow(1), EqTheme.TEAL, false, 3.0)
	func _draw() -> void:
		var ps: Array = view.get("params", []); var gs: Array = view.get("guides", [])
		var f := EqTheme.font("mono"); var fb := EqTheme.font("mono_bold")
		var pen := Color("#1F3B66") if wb else Ch9Board.PENCIL
		if wb: fb = EqTheme.font("semi")
		if plain: _draw_plain(ps, gs); return
		for j in gs.size(): EqTheme.ds(self, fb, Vector2(HW + j * _cw() + 4, 20), str(gs[j].label).to_upper() if not wb else (str(gs[j].label).left(1).to_upper() + str(gs[j].label).substr(1).to_lower()), HORIZONTAL_ALIGNMENT_LEFT, _cw() - 6, EqTheme.fs(12), pen)
		for i in ps.size():
			draw_multiline_string(EqTheme.font("semi"), Vector2(4, TOPH + i * CH + 20), str(ps[i].label).to_upper() if not wb else str(ps[i].label), HORIZONTAL_ALIGNMENT_LEFT, HW - 8, EqTheme.fs(13), 2, pen)
			for j in gs.size():
				var r := _rect(i, j).grow(-1.5); var c := {}
				for x in view.get("cells", []): if x.param == ps[i].id and x.guide == gs[j].id: c = x
				if not bool(c.get("meaningful", false)):
					draw_rect(r, Color("#DDD5BF") if not wb else Color(0.55, 0.6, 0.66, 0.16))
					for k in range(0, int(r.size.x + r.size.y), 7): draw_line(Vector2(r.position.x + minf(k, r.size.x), r.position.y + maxf(0, k - r.size.x)), Vector2(r.position.x + maxf(0, k - r.size.y), r.position.y + minf(k, r.size.y)), Color(0, 0, 0, 0.12), 1.0)
				elif bool(c.get("simulated", false)):
					var sm: Dictionary = c.sim; draw_rect(r, Ch9Hazop.CLS_COL.get(str(sm.cls), Color.WHITE))
					EqTheme.ds(self, fb, r.position + Vector2(4, 20), ({"none": "OK", "operability": "OPER", "corrosion": "CORR", "equipment": "EQUIP", "release": "RELEASE"}.get(str(sm.cls), "?")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 6, EqTheme.fs(12), Color("#1E2A2E"))
					EqTheme.ds(self, f, r.position + Vector2(4, 39), "%d K" % int(round(float(sm.tOut))), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 6, EqTheme.fs(11), Ch9Board.PENCIL)
				else:
					if not wb: draw_rect(r, Color("#F7F2E4"))
					EqTheme.ds(self, fb, r.position + Vector2(r.size.x * 0.5 - 4, 30), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(16), Color(0, 0, 0, 0.3) if not wb else Color(0.12, 0.23, 0.4, 0.45))
				draw_rect(r, Color(0, 0, 0, 0.25) if not wb else Color(0.12, 0.23, 0.4, 0.75), false, 1.0 if not wb else 2.0)
				match str(c.get("rowState", "")):   # the tick counts exactly what COVERED n / m counts: a significant deviation with the right consequence class
					"covered": EqTheme.ds(self, fb, r.position + Vector2(r.size.x - 18, 18), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(16), Ch9Board.OKGREEN)
					"wrong": EqTheme.ds(self, fb, r.position + Vector2(r.size.x - 18, 18), "✗", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(16), Ch9Board.STAMP_RED)
					"extra": EqTheme.ds(self, fb, r.position + Vector2(r.size.x - 16, 16), "·", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(16), Ch9Board.PENCIL)
				if str(ps[i].id) == sel_p and str(gs[j].id) == sel_g: draw_rect(r.grow(1), EqTheme.TEAL, false, 3.0)
