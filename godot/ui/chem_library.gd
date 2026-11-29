class_name ChemLibrary
extends RefCounted
## The Chemical Library (owner, 11-28: "a library of chemicals and the lego blocks needed to create that chemical ... the user can pick a chemical to create as a stage").
## A sheet on the lab's planning table (or a glass panel in play): the chemicals down the left, the picked one on the right with what it is used for, its routes
## (the reaction and the blocks: feeds, reactor, separation, heat, recycle, product, all units of the game) and "Make it", which opens the stage that makes it.
## Data: the engine's `library` query (src/engine/queries/library.ts); every sentence there is the engine's. This file only lays it out.
const S := {
	"LIB_TITLE": "Chemical library", "LIB_USED": "Used for", "LIB_ROUTES": "How it is made", "LIB_BLOCKS": "Blocks", "LIB_MAKE": "Make it",
	"LIB_STAGE": "Stage: %s", "LIB_CAMPAIGN": "a job in the Works", "LIB_NEW": "a library stage", "LIB_CLOSE": "Close", "LIB_PICK": "Pick a chemical to see how it is made.",
	"LIB_NOSTAGE": "No stage yet",
}
static func T(k: String) -> String: return S.get(k, k)
static var sel_id := ""
const INK := Color("#1D2330")
const DIM := Color("#3F4654")   ## 8:1 on the paper (Sigrid: the grey labels were too faint)
const BLUE := Color("#124E78")
const PAPER := Color("#EFE9D8")

static func is_open(app) -> bool: return app.root.get_node_or_null("library") != null

static func open(app: CbApp) -> void:
	if is_open(app): return
	var data = app.b.q("library") if app.b != null else null
	if not (data is Dictionary): return
	var cards: Array = data.get("cards", [])
	var compact := CbLayout.compact
	var vw: float = app.vw(); var vh: float = app.vs_h()
	var side: bool = LabHome.is_up() and not app.started and vw >= 1500.0   # a wide window in the lab: one sheet at the right edge, the lab and its table stay in view
	var sw := clampf(vw * 0.6, 900.0, 1240.0) if side else minf(vw - (16.0 if compact else 48.0), 1500.0)
	var d: Dictionary = app.dialog("library", sw, (vh - 48.0) if side else (vh - (16.0 if compact else 48.0)), Color(0, 0, 0, 0), 0.25 if side else 0.6)
	var host: Control = d.host; var vb: VBoxContainer = d.vb
	if side:
		var pn: PanelContainer = d.panel
		pn.remove_meta("cb_dlg"); pn.set_anchors_preset(Control.PRESET_FULL_RECT)
		pn.anchor_left = 1.0; pn.anchor_top = 0.0; pn.anchor_bottom = 1.0; pn.offset_left = -(sw + 24.0); pn.offset_right = -24.0; pn.offset_top = 24.0; pn.offset_bottom = -24.0
	var sheet := StyleBoxFlat.new(); sheet.bg_color = PAPER; sheet.border_color = Color(0.72, 0.68, 0.58); sheet.set_border_width_all(1); sheet.set_corner_radius_all(3)
	sheet.shadow_color = Color(0.05, 0.03, 0.0, 0.45); sheet.shadow_size = 16; sheet.shadow_offset = Vector2(3, 7)
	for sd in ["left", "right"]: sheet.set("content_margin_" + sd, 16 if compact else 26)
	for sd in ["top", "bottom"]: sheet.set("content_margin_" + sd, 12 if compact else 18)
	(d.panel as PanelContainer).add_theme_stylebox_override("panel", sheet)
	if GlassSkin.on(): GlassSkin.apply(d.panel)   # pass 2: the library is a glass panel in the lab, not a cream sheet
	if LabHome.is_up() and not app.started: LabHome.map_opened(app, host)   # the title UI steps aside while the sheet is up
	# header: title and Close
	var hd := HBoxContainer.new(); vb.add_child(hd)
	var tl := EqTheme.label(T("LIB_TITLE"), EqTheme.fs(28), INK, "title"); tl.name = "Title"; tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hd.add_child(tl)
	var close := EqTheme.key_button(T("LIB_CLOSE")); close.name = "Close"; hd.add_child(close)
	close.pressed.connect(func(): host.queue_free())
	# body: list | detail
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 18); vb.add_child(body)
	var ls := ScrollContainer.new(); ls.name = "List"; ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.custom_minimum_size.x = 300.0 if not compact else 230.0; ls.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(ls)
	var lv := VBoxContainer.new(); lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lv.add_theme_constant_override("separation", 6); ls.add_child(lv)
	var ds := ScrollContainer.new(); ds.name = "Detail"; ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ds.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(ds)
	var dv := VBoxContainer.new(); dv.name = "DetailBox"; dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dv.add_theme_constant_override("separation", 8); ds.add_child(dv)
	var fam := ""
	var first: Button = null
	for c in cards:
		var cd := c as Dictionary
		if str(cd.get("family", "")) != fam:
			fam = str(cd.get("family", ""))
			lv.add_child(EqTheme.label(str(cd.get("familyText", fam)), EqTheme.fs(17), DIM))
		var b := Button.new(); b.name = "Card_" + str(cd.id); b.text = "%s   %s" % [str(cd.get("name", cd.id)), str(cd.get("formulaText", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.toggle_mode = true; b.add_theme_font_size_override("font_size", EqTheme.fs(18)); b.focus_mode = Control.FOCUS_ALL
		b.clip_text = false; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_card(b)
		lv.add_child(b)
		b.pressed.connect(func(): _show(app, host, dv, lv, cd))
		if first == null or str(cd.id) == sel_id: first = b
	if first != null:
		first.emit_signal("pressed")
		first.call_deferred("grab_focus")
	app.focus_dialog()

static func _style_card(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(3); sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
		sb.bg_color = Color(0, 0, 0, 0) if st == "normal" else (Color(0.07, 0.3, 0.47, 0.16) if st != "focus" else Color(0, 0, 0, 0))
		if st == "pressed" or st == "hover_pressed": sb.bg_color = Color(0.07, 0.3, 0.47, 0.24); sb.border_color = BLUE; sb.border_width_left = 3
		if st == "focus": sb.border_color = BLUE; sb.set_border_width_all(1)
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, INK)

static func _show(app: CbApp, host: Control, dv: VBoxContainer, lv: VBoxContainer, cd: Dictionary) -> void:
	sel_id = str(cd.id)
	for ch in lv.get_children(): if ch is Button: (ch as Button).set_pressed_no_signal(ch.name == "Card_" + sel_id)
	for ch in dv.get_children(): dv.remove_child(ch); ch.queue_free()   # out of the tree now: the new page's nodes keep their names
	var nm := EqTheme.label("%s  %s" % [str(cd.get("name", "")), str(cd.get("formulaText", ""))], EqTheme.fs(26), INK, "title"); nm.name = "Name"; nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dv.add_child(nm)
	dv.add_child(EqTheme.label(T("LIB_ROUTES"), EqTheme.fs(17), DIM))
	var routes: Array = cd.get("routes", [])
	for r in routes:
		var rd := r as Dictionary
		var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 6); dv.add_child(box)
		var rn := EqTheme.label(str(rd.get("name", "")), EqTheme.fs(20), INK); rn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(rn)
		for rx in rd.get("reactions", []):
			var eq := EqTheme.label(str((rx as Dictionary).get("equation", "")), EqTheme.fs(19), INK); eq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(eq)   # the UI sans has the subscript digits (the semi face left a gap in C8H10); ink, not link blue
		# pass 2 (AUDIT step 5): the blocks are the centre of the card: one tile per unit in flow order, its role in colour, its P&ID symbol, its name, arrows between
		var tiles: Array = []; var seen := {}
		for bl in rd.get("blocks", []):
			var bd := bl as Dictionary
			var un := str(bd.get("unit", ""))
			if un == "" or seen.has(un): continue
			seen[un] = true
			tiles.append({"role": str(bd.get("role", "")), "roleText": str(bd.get("roleText", bd.get("role", ""))), "unit": un, "unitText": str(bd.get("unitText", un))})
		var strip := LibBlocks.new(); strip.name = "Blocks"; strip.tiles = tiles; strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_child(strip)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); box.add_child(row)
		var exists := bool(rd.get("stageExists", false))
		var title := str(rd.get("stageTitle", ""))
		var same := title.to_lower() == str(cd.get("name", "")).to_lower()   # a library stage is named after its chemical: do not say it twice
		var stl := EqTheme.label("" if (exists and same) else T("LIB_STAGE") % (title if exists else T("LIB_NOSTAGE")), EqTheme.fs(17), DIM)
		stl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; row.add_child(stl)
		if exists:
			var mk := EqTheme.key_button(T("LIB_MAKE"), true); mk.name = "Make_" + str(rd.get("stage", "")); row.add_child(mk)
			var sid := str(rd.get("stage", ""))
			mk.pressed.connect(func(): make(app, host, sid))
		box.add_child(HSeparator.new())
	dv.add_child(EqTheme.label(T("LIB_USED"), EqTheme.fs(17), DIM))
	var uf := EqTheme.label(str(cd.get("usedFor", "")), EqTheme.fs(18), INK); uf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dv.add_child(uf)
	# the provenance line is for the data audit (src/library/catalogue.ts), not for the player: it names oracle files and confidence flags

## Open the stage that makes the chemical: the same path as a job picked on the Works map (in the lab: its briefing card first).
static func make(app: CbApp, host: Control, id: String) -> void:
	WorksMap.start(app, host, id)


## The blocks of one route as tiles in flow order (wrapping to more rows when narrow): role in its colour on top, the unit's P&ID symbol, its name,
## an arrow to the next. Drawn in paper colours; the glass skin turns them into the lab's glass in the new look.
class LibBlocks extends Control:
	const ROLE_COL := {"feed": Color("#2E8B57"), "reactor": Color("#D9822B"), "separation": Color("#2D6DB5"), "heat": Color("#C8323C"), "recycle": Color("#7B4FB8"), "safety": Color("#B33A2E"), "product": Color("#1F8A80")}
	const TW := 164.0
	const TH := 170.0
	const GAP := 34.0
	var tiles: Array = []
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _per_row() -> int: return maxi(1, int((maxf(size.x, TW) + GAP) / (TW + GAP)))
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			var rows := int(ceil(float(maxi(tiles.size(), 1)) / float(_per_row())))
			var h := rows * TH + (rows - 1) * 18.0 + 4.0
			if absf(custom_minimum_size.y - h) > 0.5: custom_minimum_size = Vector2(TW, h)
			queue_redraw()
	func _ready() -> void: custom_minimum_size = Vector2(TW, TH + 4.0)
	func _draw() -> void:
		var n := _per_row(); var f := EqTheme.font("sans"); var fb := EqTheme.font("semi")
		for i in tiles.size():
			var t: Dictionary = tiles[i]
			var col: Color = ROLE_COL.get(str(t.role), Color("#5A6270"))
			var r := Rect2((i % n) * (TW + GAP), (i / n) * (TH + 18.0), TW, TH)
			draw_rect(r, Color(0.985, 0.975, 0.95)); draw_rect(r, col.lerp(Color(0.6, 0.6, 0.6), 0.25), false, 1.5)
			draw_rect(Rect2(r.position, Vector2(TW, 6)), col)
			EqTheme.ds(self, fb, r.position + Vector2(10, 26), str(t.roleText), HORIZONTAL_ALIGNMENT_LEFT, TW - 20, 17, col)
			PidSymbols.draw(self, str(t.unit), Rect2(r.position + Vector2(20, 36), Vector2(TW - 40, 78)), Color("#1D2330"), col)
			var words := str(t.unitText)
			var lines := [words]
			if f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > TW - 12 and words.contains(" "):   # two lines, split at the space nearest the middle
				var best := -1
				for k in words.length(): if words[k] == " " and (best < 0 or absi(k - words.length() / 2) < absi(best - words.length() / 2)): best = k
				lines = [words.substr(0, best), words.substr(best + 1)]
			for li in lines.size(): EqTheme.ds(self, f, r.position + Vector2(6, 142 + li * 19 - (lines.size() - 1) * 8), str(lines[li]), HORIZONTAL_ALIGNMENT_CENTER, TW - 12, 16, Color("#1D2330"))
			if i + 1 < tiles.size() and (i + 1) % n != 0:
				var a := r.position + Vector2(TW + 5, TH * 0.45); var b := a + Vector2(GAP - 10, 0)
				draw_line(a, b, Color("#1D2330"), 2.0, true)
				draw_colored_polygon(PackedVector2Array([b + Vector2(2, 0), b + Vector2(-7, -5), b + Vector2(-7, 5)]), Color("#1D2330"))
