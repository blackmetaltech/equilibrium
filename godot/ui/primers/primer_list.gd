class_name PrimerList
extends RefCounted
## The Concepts list (pause menu, "Concepts"): every concept card in play order, grouped by chapter, each one opens again; closing a card comes
## back here. A card that was offered only as a basics row and never opened says "unread". A line says which chapters have no cards yet and that the Chemical library stages use the cards of chapters one to three.

static var _host: Control = null

static func is_open() -> bool: return _host != null and is_instance_valid(_host) and not _host.is_queued_for_deletion()

static func close_now() -> void:
	if is_open(): _host.queue_free()
	_host = null

static func open(app) -> void:
	if is_open(): return
	var r := PrimerCard.rect(app)
	var w := minf(760.0, r.size.x); var h := minf(720.0, r.size.y)
	var d: Dictionary = app.dialog("primer_list", w, h, HoloTheme.TEAL, 0.62)
	_host = d.host
	var pn: PanelContainer = d.panel
	pn.add_theme_stylebox_override("panel", PrimerCard._panel_sb())
	var vb: VBoxContainer = d.vb; vb.add_theme_constant_override("separation", 8)
	var t := PrimerCard._lbl(PrimerCard.ui(app, "list.title"), 30, PrimerCard.INK, "title"); t.name = "ListTitle"; vb.add_child(t)
	vb.add_child(PrimerCard._lbl(PrimerCard.ui(app, "list.sub"), 17, PrimerCard.MUTED, "sans", true))
	var rows := VBoxContainer.new(); rows.name = "Rows"; rows.add_theme_constant_override("separation", 6); rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new(); sc.name = "ListScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.add_child(rows); vb.add_child(sc)
	var shown := -99; var first: Button = null
	EqSettings.load_all()
	for c in PrimerCard.catalogue(app).get("cards", []):
		var ch := int(c.chapter)
		if ch != shown:
			shown = ch
			var head := PrimerCard.ui(app, "list.ch0") if ch == 0 else PrimerCard.ui(app, "list.ch").replace("{n}", str(ch))
			rows.add_child(PrimerCard._lbl(head, 16, HoloTheme.TEAL_HI, "mono"))
		var id := str(c.id)
		var unread := EqSettings.primers_seen.has(id) and not EqSettings.primers_read.has(id)   # offered on a basics screen, never opened
		var b := PrimerCard._key(str(c.title) + (("   ·   " + PrimerCard.ui(app, "list.unread")) if unread else ""), false, 18); b.name = "List_" + id; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			close_now()
			PrimerCard.open(app, [id], func(): open(app), true))
		rows.add_child(b)
		if first == null: first = b
	rows.add_child(PrimerCard._lbl(PrimerCard.ui(app, "list.lib"), 16, PrimerCard.MUTED, "sans", true))
	rows.add_child(PrimerCard._lbl(PrimerCard.ui(app, "list.later"), 16, PrimerCard.MUTED, "sans", true))
	var close := PrimerCard._key(PrimerCard.ui(app, "close"), true, 19); close.name = "ListClose"; close.custom_minimum_size = Vector2(180, 48); close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func(): close_now())
	vb.add_child(close)
	app.focus_dialog()
	if CbKit.pad_mode and first != null: first.call_deferred("grab_focus")
