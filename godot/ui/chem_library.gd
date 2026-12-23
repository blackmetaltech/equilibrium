class_name ChemLibrary
extends RefCounted
## The Chemical Library (owner, 11-28: "a library of chemicals and the lego blocks needed to create that chemical ... the user can pick a chemical to create as a stage").
## Pass 2 (manager review): a full-window holo wall in the lab. The chemicals down the left (name, formula and a small drawn molecule), the picked one on the right:
## its molecule, what it is used for, then each route as a chain of large block tiles (feeds -> reactor -> separation -> product, the utilities under the reactor),
## each tile naming the game unit, and a large "Make it" that opens the stage.
## Data: the engine's `library` query (src/engine/queries/library.ts); every sentence there is the engine's. This file only lays it out.
const S := {
	"LIB_TITLE": "Chemical library", "LIB_USED": "Used for", "LIB_ROUTES": "How it is made", "LIB_BLOCKS": "Blocks", "LIB_MAKE": "Make it",
	"LIB_STAGE": "Stage: %s", "LIB_CAMPAIGN": "a job in the Works", "LIB_NEW": "a library stage", "LIB_CLOSE": "Close", "LIB_PICK": "Pick a chemical to see how it is made.",
	"LIB_NOSTAGE": "No stage yet", "LIB_UTIL": "Utilities and safety",
}
static func T(k: String) -> String: return S.get(k, k)
static var sel_id := ""
## holo wall colours: light text on dark glass (contrast well over 7:1)
const INK := Color("#EAF6F4")
const DIM := Color("#A8C7C3")
const CYAN := Color("#5FE3D6")
const BLUE := Color("#5FE3D6")   ## kept for callers of the old name
const PAPER := Color("#EFE9D8")
const WALL := Color(0.015, 0.06, 0.075, 0.975)

static func calm() -> bool: return GlassSkin.on() and not CbLayout.phone   ## round two (1224): the wall without its scan lines, coloured bricks and doubled captions
static func is_open(app) -> bool: return app.root.get_node_or_null("library") != null

static func open(app: CbApp) -> void:
	if is_open(app): return
	var data = app.b.q("library") if app.b != null else null
	if not (data is Dictionary): return
	var cards: Array = data.get("cards", [])
	var compact := CbLayout.compact
	var vw: float = app.vw(); var vh: float = app.vs_h()
	var m := 12.0 if compact else 24.0
	var d: Dictionary = app.dialog("library", vw - 2.0 * m, vh - 2.0 * m, Color(0, 0, 0, 0), 0.55)
	var host: Control = d.host; var vb: VBoxContainer = d.vb
	var pn: PanelContainer = d.panel
	pn.remove_meta("cb_dlg"); pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.offset_left = m; pn.offset_right = -m; pn.offset_top = m; pn.offset_bottom = -m
	var wall := StyleBoxFlat.new(); wall.bg_color = WALL; wall.border_color = Color(CYAN, 0.7); wall.set_border_width_all(2); wall.set_corner_radius_all(10)
	wall.shadow_color = Color(CYAN, 0.18); wall.shadow_size = 18
	for sd in ["left", "right"]: wall.set("content_margin_" + sd, 16 if compact else 30)
	for sd in ["top", "bottom"]: wall.set("content_margin_" + sd, 12 if compact else 22)
	pn.add_theme_stylebox_override("panel", wall)
	if calm(): wall.border_color = Color(CYAN, 0.25); wall.set_border_width_all(1); wall.shadow_color = Color(0, 0, 0, 0.4)
	var scan := Scan.new(); scan.name = "Scan"; scan.visible = not calm(); pn.add_child(scan); pn.move_child(scan, 0)
	if LabHome.is_up() and not app.started: LabHome.map_opened(app, host)   # the title UI steps aside while the wall is up
	# header: title and Close
	var hd := HBoxContainer.new(); vb.add_child(hd)
	var tl := EqTheme.label(T("LIB_TITLE"), EqTheme.fs(34) if not calm() else 24, CYAN if not calm() else DIM, "title" if not calm() else "semi"); tl.name = "Title"; tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hd.add_child(tl)
	var close := EqTheme.key_button(T("LIB_CLOSE")); close.name = "Close"; _style_card(close); close.custom_minimum_size = Vector2(110, 44 if not CbLayout.phone else EqTheme.PHONE_TAP); close.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var csb := close.get_theme_stylebox("normal").duplicate() as StyleBoxFlat; csb.border_color = Color(CYAN, 0.8); csb.set_border_width_all(2); close.add_theme_stylebox_override("normal", csb); hd.add_child(close)
	if calm(): EqTheme.as_link(close, 19, INK); close.add_theme_color_override("font_color", INK); close.custom_minimum_size = Vector2(80, 44)
	close.pressed.connect(func(): host.queue_free())
	var rule := ColorRect.new(); rule.visible = not calm(); rule.color = Color(CYAN, 0.45); rule.custom_minimum_size = Vector2(0, 2); vb.add_child(rule)
	# body: list | detail
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 22 if not calm() else 48); vb.add_child(body)
	var ls := ScrollContainer.new(); ls.name = "List"; ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.custom_minimum_size.x = 360.0 if not compact else 250.0; ls.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(ls)
	var lv := VBoxContainer.new(); lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lv.add_theme_constant_override("separation", 4); ls.add_child(lv)
	var ds := ScrollContainer.new(); ds.name = "Detail"; ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ds.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(ds)
	var dv := VBoxContainer.new(); dv.name = "DetailBox"; dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dv.add_theme_constant_override("separation", 10); ds.add_child(dv)
	var fam := ""
	var first: Button = null
	var gw := 46.0 if compact else 58.0   # pass 3: the small molecules stay on a handheld too (they were dropped at 1280x800)
	for c in cards:
		var cd := c as Dictionary
		if str(cd.get("family", "")) != fam:
			fam = str(cd.get("family", ""))
			var fl := EqTheme.label(str(cd.get("familyText", fam)), EqTheme.fs(17), DIM, "semi"); lv.add_child(fl)
		var b := Button.new(); b.name = "Card_" + str(cd.id); b.text = "%s   %s" % [str(cd.get("name", cd.id)), str(cd.get("formulaText", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.toggle_mode = true; b.add_theme_font_size_override("font_size", EqTheme.fs(19)); b.focus_mode = Control.FOCUS_ALL
		b.clip_text = false; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size = Vector2(0, 48 if not compact else (36 if not CbLayout.phone else EqTheme.PHONE_TAP))   # a phone row is a 48 dp target
		_style_card(b, gw)
		if gw > 0.0:
			var g := MolGlyph.new(); g.mol = str(cd.id); g.position = Vector2(6, 4); g.size = Vector2(gw - 10.0, 40.0 if not compact else 30.0); g.small = true; b.add_child(g)
		lv.add_child(b)
		b.pressed.connect(func(): _show(app, host, dv, lv, cd))
		if first == null or str(cd.id) == sel_id: first = b
	if first != null:
		first.emit_signal("pressed")
		first.call_deferred("grab_focus")
	app.focus_dialog()

static func _style_card(b: Button, left := 0.0) -> void:
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(6); sb.content_margin_left = 10 + left; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
		sb.bg_color = Color(0, 0, 0, 0) if st == "normal" else (Color(CYAN, 0.12) if st != "focus" else Color(0, 0, 0, 0))
		if st == "pressed" or st == "hover_pressed": sb.bg_color = Color(CYAN, 0.2); sb.border_color = CYAN; sb.border_width_left = 4
		if st == "focus": sb.border_color = CYAN; sb.set_border_width_all(1)
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, INK)

static func _show(app: CbApp, host: Control, dv: VBoxContainer, lv: VBoxContainer, cd: Dictionary) -> void:
	sel_id = str(cd.id)
	for ch in lv.get_children(): if ch is Button: (ch as Button).set_pressed_no_signal(ch.name == "Card_" + sel_id)
	for ch in dv.get_children(): dv.remove_child(ch); ch.queue_free()   # out of the tree now: the new page's nodes keep their names
	# the chemical: its molecule beside its name, formula and use
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 22); dv.add_child(top)
	var big := MolGlyph.new(); big.mol = str(cd.id); big.custom_minimum_size = Vector2(240, 150) if not CbLayout.compact else Vector2(150, 100); top.add_child(big)
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tv.add_theme_constant_override("separation", 6); top.add_child(tv)
	var nm := EqTheme.label("%s  %s" % [str(cd.get("name", "")), str(cd.get("formulaText", ""))], EqTheme.fs(34), INK, "title"); nm.name = "Name"; nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tv.add_child(nm)
	if not calm(): tv.add_child(EqTheme.label(T("LIB_USED"), EqTheme.fs(17), DIM, "semi"))
	var uf := EqTheme.label(str(cd.get("usedFor", "")), EqTheme.fs(20) if not calm() else 22, INK if not calm() else DIM); uf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tv.add_child(uf)
	if not calm(): dv.add_child(EqTheme.label(T("LIB_ROUTES"), EqTheme.fs(18), CYAN, "semi"))
	else: var air := Control.new(); air.custom_minimum_size.y = 14; dv.add_child(air); tv.alignment = BoxContainer.ALIGNMENT_CENTER
	var nth := 0
	var routes: Array = cd.get("routes", [])
	for r in routes:
		var rd := r as Dictionary
		var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 8); dv.add_child(box)
		var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 16); box.add_child(head)
		var hv := VBoxContainer.new(); hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(hv)
		var rn := EqTheme.label(str(rd.get("name", "")), EqTheme.fs(22) if not calm() else 24, INK, "semi"); rn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hv.add_child(rn)
		for rx in rd.get("reactions", []):
			var eq := EqTheme.label(str((rx as Dictionary).get("equation", "")), EqTheme.fs(21), CYAN if not calm() else DIM, "sans_sub"); eq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hv.add_child(eq)   # Barlow has no subscript digits: "sans_sub" falls back to Archivo
		var exists := bool(rd.get("stageExists", false))
		var title := str(rd.get("stageTitle", ""))
		var same := title.to_lower() == str(cd.get("name", "")).to_lower()   # a library stage is named after its chemical: do not say it twice
		if not (exists and same):
			var stl := EqTheme.label(T("LIB_STAGE") % (title if exists else T("LIB_NOSTAGE")), EqTheme.fs(17), DIM); stl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hv.add_child(stl)
		if exists:
			var mk := EqTheme.key_button(T("LIB_MAKE"), true if nth == 0 or not calm() else false); mk.name = "Make_" + str(rd.get("stage", ""))
			mk.custom_minimum_size = Vector2(240, 64) if not CbLayout.compact else Vector2(160, 48 if not CbLayout.phone else EqTheme.PHONE_TAP); mk.add_theme_font_size_override("font_size", EqTheme.fs(24))
			mk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var sid := str(rd.get("stage", ""))
			mk.pressed.connect(func(): make(app, host, sid))
			if calm():   # one key in colour on the page: the first route's; another route's key is an outline
				mk.custom_minimum_size = Vector2(190, 54); mk.add_theme_font_size_override("font_size", 22)
				if nth > 0: _style_card(mk); mk.alignment = HORIZONTAL_ALIGNMENT_CENTER; var osb := mk.get_theme_stylebox("normal").duplicate() as StyleBoxFlat; osb.border_color = Color(INK, 0.35); osb.set_border_width_all(1); mk.add_theme_stylebox_override("normal", osb)
			head.add_child(mk)
		# the blocks: the main chain in flow order, the utilities (heat, recycle, safety) under it
		var tiles: Array = []; var seen := {}
		for bl in rd.get("blocks", []):
			var bd := bl as Dictionary
			var un := str(bd.get("unit", ""))
			var tk := un + "|" + str(bd.get("unitText", ""))   # two hall blocks may share a symbol (a heater and a furnace): keyed by their names too
			if un == "" or seen.has(tk): continue
			seen[tk] = true
			tiles.append({"role": str(bd.get("role", "")), "roleText": str(bd.get("roleText", bd.get("role", ""))), "unit": un, "unitText": str(bd.get("unitText", un)), "hall": bool(bd.get("hall", false))})
		var strip := LibBlocks.new(); strip.name = "Blocks"; strip.tiles = tiles; strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip.plain = calm()
		if calm() and nth > 0:   # a second route is its name and its reaction; its equipment opens on a press
			var ek := EqTheme.link_button("Equipment ▾", 18, INK); ek.name = "EquipmentKey"; ek.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; ek.add_theme_color_override("font_color", DIM); strip.visible = false
			ek.pressed.connect(func(): strip.visible = not strip.visible; ek.text = "Equipment ▴" if strip.visible else "Equipment ▾"); box.add_child(ek)
		nth += 1
		box.add_child(strip)
		var sep := ColorRect.new(); sep.color = Color(CYAN, 0.25); sep.custom_minimum_size = Vector2(0, 1); box.add_child(sep)
	# the provenance line is for the data audit (src/library/catalogue.ts), not for the player: it names oracle files and confidence flags

## Open the stage that makes the chemical: the same path as a job picked on the Works map (in the lab: its briefing card first).
static func make(app: CbApp, host: Control, id: String) -> void:
	WorksMap.start(app, host, id)


## Faint scan lines and a corner glow behind the wall's content: it reads as a projection, not a sheet.
class Scan extends Control:
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(8, y), Vector2(size.x - 8, y), Color(0.37, 0.89, 0.84, 0.035), 1.0); y += 4.0
		for k in 3: draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, 60.0 - k * 18.0)), Color(0.37, 0.89, 0.84, 0.025))


## The blocks of one route as large tiles, like toy bricks: the main chain (feeds, reactor, separation, product) in a row with arrows,
## the utilities (heat, recycle, safety) in a row under it, hooked to the chain. Each tile: role on top, the unit's P&ID symbol, the game unit's name.
class LibBlocks extends Control:
	const ROLE_COL := {"feed": Color("#3FBF7F"), "reactor": Color("#F0A040"), "separation": Color("#4F9BEF"), "heat": Color("#F05A64"), "pressure": Color("#E0C04A"), "recycle": Color("#A77BEA"), "safety": Color("#E8604F"), "product": Color("#33D1C2")}
	const UTIL := ["heat", "pressure", "recycle", "safety"]
	const TW := 236.0
	const TH := 220.0
	const GAP := 40.0
	const VG := 46.0
	var tiles: Array = []
	var plain := false   ## the symbols in line on the bare wall: only the reactor, where the chemical is made, carries colour
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _rows() -> Array:   # [main, util]
		var a: Array = []; var u: Array = []
		for t in tiles: (u if UTIL.has(str(t.role)) else a).append(t)
		return [a, u]
	func _th() -> float: return 178.0 if plain else TH
	func _tw() -> float: return clampf((size.x - 8.0 - GAP * float(maxi(_rows()[0].size() - 1, 0))) / float(maxi(_rows()[0].size(), 1)), 148.0, TW) if size.x > 1.0 else TW   # pass 3: down to 148 px, so a five-block chain stays on one row at 1280x800
	func _per_row() -> int: return maxi(1, int((maxf(size.x - 8.0, _tw()) + GAP) / (_tw() + GAP)))   # 8 px kept free at the right edge (the drop shadow)
	func _layout() -> Array:   # one rect per tile, in tile order; the util tiles under the chain
		var rs := _rows(); var tw := _tw(); var n := _per_row(); var out := {}
		var row := 0; var col := 0
		for t in rs[0]:
			if col >= n: col = 0; row += 1
			out[t] = Rect2(col * (tw + GAP), row * (_th() + VG) + 10.0, tw, _th()); col += 1
		if not rs[1].is_empty():
			row += 1; col = 0
			var nu := mini(n, rs[1].size()); var uw := nu * tw + (nu - 1) * GAP
			var rx := tw * 0.5
			for t in rs[0]: if str(t.role) == "reactor" and out.has(t): rx = (out[t] as Rect2).get_center().x - uw * 0.5   # centred under the reactor, which they serve
			var off := clampf(rx, 0.0, maxf(0.0, size.x - uw - 8.0))   # but never past the right edge (pass 3: the last tile touched it at 1280x800)
			for t in rs[1]:
				if col >= n: col = 0; row += 1
				out[t] = Rect2(col * (tw + GAP) + off, row * (_th() + VG) + 10.0, tw, _th()); col += 1
		return [out, row + 1]
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			var rows: int = _layout()[1]
			var h := rows * _th() + (rows - 1) * VG + 18.0
			if absf(custom_minimum_size.y - h) > 0.5: custom_minimum_size = Vector2(150.0, h)
			queue_redraw()
	func _ready() -> void: custom_minimum_size = Vector2(150.0, _th() + 18.0)
	func _draw_plain() -> void:
		var f := EqTheme.font("sans"); var fb := EqTheme.font("semi"); var ink := Color("#EAF6F4"); var dim := Color(ink, 0.62); var rects: Dictionary = _layout()[0]; var rs := _rows(); var main: Array = rs[0]
		for i in main.size() - 1:
			var a: Rect2 = rects[main[i]]; var b: Rect2 = rects[main[i + 1]]
			if absf(a.position.y - b.position.y) > 1.0: continue
			var p0 := a.position + Vector2(a.size.x + 4, 62); var p1 := b.position + Vector2(-4, 62)
			draw_line(p0, p1, dim, 2.0, true); draw_colored_polygon(PackedVector2Array([p1 + Vector2(2, 0), p1 + Vector2(-8, -6), p1 + Vector2(-8, 6)]), dim)
		for t in tiles:
			var r: Rect2 = rects[t]; var hot := str(t.role) == "reactor"; var util: bool = UTIL.has(str(t.role))
			if hot: var sb := StyleBoxFlat.new(); sb.bg_color = Color(EqTheme.TEAL, 0.14); sb.border_color = Color(EqTheme.TEAL, 0.7); sb.set_border_width_all(1); sb.set_corner_radius_all(10); draw_style_box(sb, r)
			PidSymbols.draw(self, str(t.unit), Rect2(r.position + Vector2(r.size.x * 0.5 - 60, 12), Vector2(120, 98 if not util else 84)), ink if not util else dim, Color("#5fe3d6") if hot else Color(ink, 0.35))
			var words := str(t.unitText); var fsz := 19
			while fsz > 14 and fb.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > r.size.x: fsz -= 1
			EqTheme.ds(self, fb, r.position + Vector2(0, 138), words, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fsz, ink)
			var under := "already in the hall" if bool(t.get("hall", false)) else ("" if str(t.roleText).to_lower() == words.to_lower() or str(t.role) in ["feed", "reactor", "product"] else str(t.roleText).to_lower())
			if under != "": EqTheme.ds(self, f, r.position + Vector2(0, 161), under, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, dim)
	func _draw() -> void:
		if plain: _draw_plain(); return
		var f := EqTheme.font("sans"); var fb := EqTheme.font("semi")
		var lay: Array = _layout(); var rects: Dictionary = lay[0]
		var rs := _rows(); var main: Array = rs[0]
		var ink := Color("#EAF6F4")
		# arrows along the chain, links from the utilities up to the chain
		for i in main.size() - 1:
			var a: Rect2 = rects[main[i]]; var b: Rect2 = rects[main[i + 1]]
			if absf(a.position.y - b.position.y) > 1.0: continue
			var p0 := a.position + Vector2(a.size.x + 4, TH * 0.5); var p1 := b.position + Vector2(-6, TH * 0.5)
			draw_line(p0, p1, ink, 3.0, true)
			draw_colored_polygon(PackedVector2Array([p1 + Vector2(3, 0), p1 + Vector2(-9, -7), p1 + Vector2(-9, 7)]), ink)
		var hub: Rect2 = rects[main[0]] if not main.is_empty() else Rect2()
		for t in main: if str(t.role) == "reactor": hub = rects[t]
		for t in rs[1]:
			var r: Rect2 = rects[t]
			var p := r.position + Vector2(r.size.x * 0.5, -4.0); var q := Vector2(p.x, hub.end.y + 4.0)
			var x := p.x; var y0 := q.y
			while y0 < p.y: draw_line(Vector2(x, y0), Vector2(x, minf(y0 + 6.0, p.y)), Color(ink, 0.7), 2.0); y0 += 11.0   # dashed: a utility, not the product stream
		for t in tiles:
			var r: Rect2 = rects[t]
			var col: Color = ROLE_COL.get(str(t.role), Color("#8C98A8"))
			# the brick: studs on top, a darker body, a lit top face
			for s in 3: var cx := r.position.x + r.size.x * (0.22 + 0.28 * s); draw_rect(Rect2(cx - 14, r.position.y - 9, 28, 11), col.darkened(0.1)); draw_rect(Rect2(cx - 14, r.position.y - 9, 28, 3), col.lightened(0.3))
			draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.45))
			draw_rect(r, col.darkened(0.62))
			if bool(t.get("hall", false)):   # pass 3 playtest: equipment that stands in the stage's plant in the hall, not a part you place: a dashed edge and a note
				var e := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
				for si in 4:
					var a: Vector2 = e[si]; var b: Vector2 = e[si + 1]; var n := int(a.distance_to(b) / 14.0)
					for k in n: if k % 2 == 0: draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), col, 2.5)
			else: draw_rect(r, col, false, 2.5)
			draw_rect(Rect2(r.position, Vector2(r.size.x, 34)), col.darkened(0.15))
			var rfs := 19
			while rfs > 13 and fb.get_string_size(str(t.roleText), HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x > r.size.x - 24: rfs -= 1   # a narrow tile (1280x800) takes the role in a smaller size, never clipped
			EqTheme.ds(self, fb, r.position + Vector2(12, 25), str(t.roleText), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, rfs, Color("#0B1416"))
			var hall := bool(t.get("hall", false))
			PidSymbols.draw(self, str(t.unit), Rect2(r.position + Vector2(26, 62 if hall else 46), Vector2(r.size.x - 52, 90 if hall else 104)), ink, col.lightened(0.2))
			var words := str(t.unitText)
			var lines := [words]
			if f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > r.size.x - 14 and words.contains(" "):   # two lines, split at the space nearest the middle
				var best := -1
				for k in words.length(): if words[k] == " " and (best < 0 or absi(k - words.length() / 2) < absi(best - words.length() / 2)): best = k
				lines = [words.substr(0, best), words.substr(best + 1)]
			for li in lines.size(): EqTheme.ds(self, f, r.position + Vector2(7, TH - 32.0 + li * 21 - (lines.size() - 1) * 9), str(lines[li]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 14, 18, ink)
			if hall: EqTheme.ds(self, f, r.position + Vector2(7, 54), "stands in the hall", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 14, 14, Color(ink, 0.8))


## A small drawn molecule (ball and stick, flat): heavy atoms and the hydrogens on N and O; rings as hexagons. One per library chemical.
class MolGlyph extends Control:
	var mol := ""
	var small := false
	const EL := {"C": Color("#B8C4C8"), "H": Color("#F4F7F7"), "O": Color("#FF5A5A"), "N": Color("#6E8CFF"), "S": Color("#F2D04A")}
	## atoms [el, x, y], bonds [i, j, order]; order 4 = aromatic (drawn alternating)
	static func _ring(x0: float, y0: float, el := "C") -> Array:
		var a: Array = []
		for k in 6: a.append([el, x0 + 1.2 * cos(deg_to_rad(30.0 + 60.0 * k)), y0 + 1.2 * sin(deg_to_rad(30.0 + 60.0 * k))])
		return a
	static func data(id: String) -> Array:
		match id:
			"ammonia": return [[["N", 0, 0], ["H", -1, 0.7], ["H", 1, 0.7], ["H", 0, -1.2]], [[0, 1, 1], [0, 2, 1], [0, 3, 1]]]
			"sulfuric_acid": return [[["S", 0, 0], ["O", 0, -1.2], ["O", 0, 1.2], ["O", -1.3, 0], ["O", 1.3, 0], ["H", -2.2, 0.6], ["H", 2.2, 0.6]], [[0, 1, 2], [0, 2, 2], [0, 3, 1], [0, 4, 1], [3, 5, 1], [4, 6, 1]]]
			"nitric_acid": return [[["N", 0, 0], ["O", 1.1, -0.8], ["O", 1.1, 0.8], ["O", -1.3, 0], ["H", -2.2, 0.6]], [[0, 1, 2], [0, 2, 1], [0, 3, 1], [3, 4, 1]]]
			"hydrogen": return [[["H", -0.6, 0], ["H", 0.6, 0]], [[0, 1, 1]]]
			"methanol": return [[["C", 0, 0], ["O", 1.3, 0], ["H", 2.1, 0.6]], [[0, 1, 1], [1, 2, 1]]]
			"ethanol": return [[["C", 0, 0.4], ["C", 1.2, -0.3], ["O", 2.4, 0.4], ["H", 3.2, -0.1]], [[0, 1, 1], [1, 2, 1], [2, 3, 1]]]
			"propylene_glycol": return [[["C", 0, 0.4], ["C", 1.2, -0.3], ["C", 2.4, 0.4], ["O", 1.2, -1.7], ["O", 3.6, -0.3], ["H", 2.0, -2.2], ["H", 4.4, 0.2]], [[0, 1, 1], [1, 2, 1], [1, 3, 1], [2, 4, 1], [3, 5, 1], [4, 6, 1]]]
			"ethyl_acetate": return [[["C", 0, 0.4], ["C", 1.2, -0.3], ["O", 1.2, -1.7], ["O", 2.4, 0.4], ["C", 3.6, -0.3], ["C", 4.8, 0.4]], [[0, 1, 1], [1, 2, 2], [1, 3, 1], [3, 4, 1], [4, 5, 1]]]
			"styrene":
				var a := _ring(0, 0); a.append(["C", 2.1, -0.6]); a.append(["C", 3.2, 0.1])
				return [a, [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 4, 4], [4, 5, 4], [5, 0, 4], [5, 6, 1], [6, 7, 2]]]
			"dimethyl_ether": return [[["C", 0, 0.4], ["O", 1.2, -0.3], ["C", 2.4, 0.4]], [[0, 1, 1], [1, 2, 1]]]
			"cyclohexane": return [_ring(0, 0), [[0, 1, 1], [1, 2, 1], [2, 3, 1], [3, 4, 1], [4, 5, 1], [5, 0, 1]]]
			"benzene": return [_ring(0, 0), [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 4, 4], [4, 5, 4], [5, 0, 4]]]
			"ethylbenzene":
				var e := _ring(0, 0); e.append(["C", 2.1, -0.6]); e.append(["C", 3.2, 0.1])
				return [e, [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 4, 4], [4, 5, 4], [5, 0, 4], [5, 6, 1], [6, 7, 1]]]
			"propylene": return [[["C", 0, 0.4], ["C", 1.2, -0.3], ["C", 2.4, 0.4]], [[0, 1, 2], [1, 2, 1]]]
			"ethylene": return [[["C", -0.65, 0], ["C", 0.65, 0]], [[0, 1, 2]]]
			"isobutene": return [[["C", 1.2, 0.4], ["C", 0, 1.1], ["C", 2.4, 1.1], ["C", 1.2, -1.0]], [[0, 1, 1], [0, 2, 1], [0, 3, 2]]]
		return [[], []]
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var dd := data(mol); var atoms: Array = dd[0]; var bonds: Array = dd[1]
		if atoms.is_empty(): return
		var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
		for a in atoms: var p := Vector2(float(a[1]), float(a[2])); lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		var span := (hi - lo) + Vector2(1.4, 1.4)
		var sc := minf(size.x / span.x, size.y / span.y)
		var off := size * 0.5 - (lo + hi) * 0.5 * sc
		var pts: Array = []
		for a in atoms: pts.append(Vector2(float(a[1]), float(a[2])) * sc + off)
		var w := maxf(1.5, sc * 0.09)
		var bc := Color("#CFE7E4")
		for i in bonds.size():
			var bnd: Array = bonds[i]
			var p0: Vector2 = pts[int(bnd[0])]; var p1: Vector2 = pts[int(bnd[1])]
			var ord := int(bnd[2])
			if ord == 4: ord = 2 if i % 2 == 0 else 1
			var nrm := (p1 - p0).normalized().orthogonal() * maxf(2.0, sc * 0.11)
			if ord == 1: draw_line(p0, p1, bc, w, true)
			else: draw_line(p0 + nrm, p1 + nrm, bc, w, true); draw_line(p0 - nrm, p1 - nrm, bc, w, true)
		var rad := clampf(sc * 0.26, 3.0, 16.0)
		for i in atoms.size():
			var el := str(atoms[i][0]); var c: Color = EL.get(el, Color.WHITE)
			var rr := rad * (0.7 if el == "H" else 1.0)
			draw_circle(pts[i], rr + 1.5, Color(0, 0, 0, 0.5)); draw_circle(pts[i], rr, c)
			draw_circle(pts[i] - Vector2(rr, rr) * 0.3, rr * 0.35, Color(1, 1, 1, 0.45))
