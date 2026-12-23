class_name PrimerCard
extends RefCounted
## Concept primer card (owner 11-30: "the chapters needed some theoretical understanding building before the stages introducing new concepts start,
## or maybe a popup with diagrams or demonstrations"). Before a stage that brings in an idea, the card opens once on this save, ahead of the
## briefing (the lab's briefing card, or the notebook when the job starts without the lab), with every card that idea needs first.
## A holo-table worksheet: smoked glass with the table's grid, the live demo on the left (PrimerPic: the engine's numbers, never typed ones), the
## step on the right with the engine's readouts under it, Skip | Back, Next at the bottom. The card keeps one size for all its steps and all its
## pages, so the keys never move. Esc / pad B skip; Right, Page Down, pad RB = Next; Left, Page Up, pad LB = Back.
## Opened again from the briefing card and the notebook ("Concepts for this job") and from the pause menu's Concepts list (PrimerList).
## Data: the engine's `primers`, `primerCard`, `primerDue`, `primerDemo` queries (src/engine/queries/primer.ts). Seen cards: EqSettings.primers_seen.

const Pic := preload("res://ui/primers/primer_pic.gd")
const GLASS := Color("#0B1A21")
const INK := Color("#F6FCFB")
const MUTED := Color(0.74, 0.85, 0.88, 0.86)

static var auto := _auto_default()   ## open by itself before a stage (off under test scripts, shot runs and CB_SMOKE unless CB_PRIMERS=1)
static var _d := {}                  ## the open card: host, panel, body parts
const BASICS := "@basics"            ## the id of the "Basics this job uses" screen, page 0 of a gate that owes more than two cards
static var ids: Array = []           ## the pages: BASICS first when there is a basics screen, then the cards in full
static var basics_ids: Array = []    ## the cards listed as rows on the basics screen
static var page := 0
static var step := 0
static var replay := false
static var _done: Callable
static var _closing := false
static var _cat := {}                ## the engine's `primers` answer, once per run
static var stops := {}               ## card id -> [i, j] the demo's chosen stops
static var revealed := {}            ## card id -> true once a chip or Show was pressed on this opening: before that the demo step asks a question and the readouts are dashes
static var last := {}                ## the engine's demo answer now on screen (tests read it)
static var _app = null
static var _hooked := false

static func _auto_default() -> bool:
	var e := OS.get_environment("CB_PRIMERS")
	if e != "": return e != "0"
	if OS.get_environment("CB_SHOT") != "" or OS.has_environment("CB_SMOKE"): return false   # the shell smoke starts levels on a fresh profile: a gate card would stand over them
	for a in OS.get_cmdline_args(): if str(a) == "--script" or str(a).ends_with("_flow.gd"): return false
	return true

# ---- data ----------------------------------------------------------------------------------------------------------------------------------
static func catalogue(app) -> Dictionary:
	if _cat.is_empty() and app != null and app.b != null:
		var r = app.b.q("primers")
		if r is Dictionary: _cat = r
	return _cat

static func ui(app, key: String) -> String:
	var u: Dictionary = catalogue(app).get("ui", {})
	return str(u.get(key, key))

static func card(app, id: String) -> Dictionary:
	for c in catalogue(app).get("cards", []):
		if c is Dictionary and str(c.id) == id: return c
	return {}

static func all_ids(app) -> Array:
	return (catalogue(app).get("cards", []) as Array).map(func(c): return str(c.id))

## The cards a stage brings in (to open again from its briefing or notebook).
static func own(app, stage: String) -> Array:
	if app == null or app.b == null or stage == "": return []
	var r = app.b.q("primerDue", [stage, []])
	return (r.get("own", []) as Array) if r is Dictionary else []

## The stage's own cards, open again ("Concepts for this job"): the same rule as the gate, at most two in full and the older one as a basics row.
static func open_own(app, stage: String, on_done: Callable = Callable()) -> void:
	if app == null or app.b == null or stage == "": return
	var r = app.b.q("primerDue", [stage, []])
	if not (r is Dictionary): return
	var p: Dictionary = r.get("ownPlan", {})
	open(app, p.get("cards", []), on_done, true, p.get("basics", []))

## What to offer before `stage` now (the engine's `primerDue`, minus the cards already offered on this save): `due` is every owed card, foundations
## first; `cards` open in full (at most two: the stage's own newest) and `basics` are listed on one screen before them.
static func plan(app, stage: String) -> Dictionary:
	if app == null or app.b == null or stage == "": return {"due": [], "cards": [], "basics": []}
	EqSettings.load_all()
	var r = app.b.q("primerDue", [stage, EqSettings.primers_seen.duplicate()])
	return r if r is Dictionary else {"due": [], "cards": [], "basics": []}

static func due(app, stage: String) -> Array: return plan(app, stage).get("due", [])

## Before a stage: offer what it owes (its newest cards in full, the older ones as basics rows) and run `then` when that closes. False when
## nothing is owed (the caller goes on itself).
static func gate(app, stage: String, then: Callable) -> bool:
	if not auto or is_open(): return false
	var p := plan(app, stage)
	if (p.get("cards", []) as Array).is_empty() and (p.get("basics", []) as Array).is_empty(): return false
	open(app, p.cards, then, false, p.basics)
	return true

static func is_open() -> bool:
	return not _d.is_empty() and is_instance_valid(_d.get("host")) and not (_d.host as Node).is_queued_for_deletion()

static func host_node() -> Control: return _d.host if is_open() else null
static func panel() -> Control: return _d.panel if is_open() else null

# ---- open / close --------------------------------------------------------------------------------------------------------------------------
static func open(app, list: Array, on_done: Callable = Callable(), again := false, basics: Array = []) -> void:
	if list.is_empty() and basics.is_empty():
		if on_done.is_valid(): on_done.call()
		return
	if is_open(): close_now()
	basics_ids = basics.duplicate(); revealed = {}
	ids = ([BASICS] if not basics.is_empty() else []) + list; page = 0; step = 0; replay = again; _done = on_done
	if not again:   # offered: never shown by itself again (the Concepts list keeps every one; those not opened stay unread)
		for id in list + basics: EqSettings.mark_primer(str(id))
	var d: Dictionary = app.dialog("primer", 900.0, 600.0, HoloTheme.TEAL, 0.62)
	_d = d
	var host: Control = d.host
	var pn: PanelContainer = d.panel
	pn.add_theme_stylebox_override("panel", _panel_sb())
	pn.clip_contents = true
	var grid := Grid.new(); grid.name = "Grid"; grid.visible = not calm(); pn.add_child(grid); pn.move_child(grid, 0)
	var keys := Keys.new(); keys.name = "PrimerKeys"; keys.app = app; host.add_child(keys)
	host.tree_exiting.connect(_gone)
	_app = app
	if not _hooked: _hooked = true; app.get_viewport().size_changed.connect(_on_resize)
	_place(app)
	_page(app)
	app.sfx("open")
	app.focus_dialog()
	_settle.call_deferred(app)   # after the pad's own deferred "first button" (which is Skip): the card's first enabled key is Next
	pn.modulate.a = 0.0
	var tw := pn.create_tween(); tw.tween_property(pn, "modulate:a", 1.0, 0.16)

static func _settle(app) -> void:
	if not is_open() or not CbKit.pad_mode: return
	var nx = _d.panel.find_child("PrimerNext", true, false)
	if nx is Button and not (nx as Button).disabled: (nx as Button).grab_focus()

## The card's box: the visible area less the safe-area insets, the console band in a level (the card stays above the toolbar) and a margin;
## at most 1180 x 800. One size for every step and page, so Skip, Back and Next keep their places.
static func rect(app) -> Rect2:
	var vs: Vector2 = app.get_viewport().get_visible_rect().size
	var ins: Vector4 = app.inset
	var phone := CbLayout.phone
	var m := 8.0 if phone else 20.0
	var top := ins.y + m
	var bottom := vs.y - ins.w - m
	var ch = app.get("chrome")
	if ch != null and is_instance_valid(ch) and app.started and ch.visible and ch.get("panel") != null and (ch.panel as Control).is_visible_in_tree():
		bottom = minf(bottom, (ch.panel as Control).get_global_rect().position.y - 10.0)
		var rack = app.root.find_child("PartsRack", true, false)   # keep off the parts rack too when that still leaves a full-size card
		if rack is Control and (rack as Control).is_visible_in_tree():
			var rt := (rack as Control).get_global_rect().position.y - 10.0
			if rt - top >= 680.0: bottom = minf(bottom, rt)
	if not phone and bottom - (ins.y + 56.0) >= 680.0: top = ins.y + 56.0   # clear of the level's top breadcrumb when that still leaves a full-size card
	var left := ins.x + m; var right := vs.x - ins.z - m
	var w := minf(right - left, 1180.0); var h := minf(bottom - top, 800.0)
	return Rect2(left + (right - left - w) * 0.5, top + (bottom - top - h) * 0.5, w, h)

static func _place(app) -> void:
	if not is_open(): return
	var r := rect(app)
	var pn: Control = _d.panel
	pn.set_anchors_preset(Control.PRESET_TOP_LEFT); pn.remove_meta("cb_dlg")   # placed here, not by the shell's centring
	pn.position = r.position; pn.size = r.size; pn.custom_minimum_size = r.size
	_d["rect"] = r

static func _on_resize() -> void:
	if not is_open() or _app == null or not is_instance_valid(_app): return
	_place(_app); _page(_app)

static func _gone() -> void:
	var cb := _done
	_d = {}; _done = Callable()
	if _closing: return
	if cb.is_valid(): cb.call_deferred()

## Close the card and run what follows it (the briefing, the notebook, the Concepts list).
static func close(app) -> void:
	if not is_open(): return
	if app != null: app.sfx("back")
	(_d.host as Node).queue_free()   # _gone runs the follow-up

## Drop the card without its follow-up (a new job started under it).
static func close_now() -> void:
	if not is_open(): _d = {}; return
	_closing = true
	var h: Node = _d.host
	h.get_parent().remove_child(h); h.free()
	_closing = false; _d = {}; _done = Callable()

static func steps_of(app, id: String) -> int: return 1 if id == BASICS else (card(app, id).get("steps", []) as Array).size()
static func is_last(app) -> bool: return page >= ids.size() - 1 and step >= steps_of(app, str(ids[page])) - 1

static func next(app) -> void:
	if not is_open(): return
	if step < steps_of(app, str(ids[page])) - 1: step += 1
	elif page < ids.size() - 1: page += 1; step = 0
	else: close(app); return
	_page(app)

static func back(app) -> void:
	if not is_open(): return
	if step > 0: step -= 1
	elif page > 0: page -= 1; step = steps_of(app, str(ids[page])) - 1
	else: return
	_page(app)

# ---- the page ------------------------------------------------------------------------------------------------------------------------------
static func _panel_sb() -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = Color(GLASS, 0.95); s.border_color = Color(HoloTheme.TEAL, 0.7); s.set_border_width_all(2); s.set_corner_radius_all(12)
	s.shadow_color = Color(0.0, 0.85, 0.8, 0.10); s.shadow_size = 18
	var pad := 10.0 if CbLayout.phone else 22.0
	s.content_margin_left = pad + 4.0; s.content_margin_right = pad + 4.0; s.content_margin_top = pad; s.content_margin_bottom = pad - 4.0
	return s

## Round two (1224), desktop: one quiet line says which card and step this is; the step is read first, large; what can be turned and read appears with the step that uses it; one
## key in colour (Next), Back and Skip as text.
static func calm() -> bool: return GlassSkin.on() and not CbLayout.phone
static func _quiet(b: Button, size: int) -> void:
	EqTheme.as_link(b, size, INK); b.add_theme_color_override("font_color", MUTED); b.add_theme_color_override("font_disabled_color", Color(INK, 0.0))
	var f := (b.get_theme_stylebox("focus") as StyleBoxFlat).duplicate() as StyleBoxFlat; f.border_color = HoloTheme.TEAL_HI; f.set_border_width_all(3); b.add_theme_stylebox_override("focus", f)

static func _lbl(text: String, size: int, col: Color, kind := "sans", wrap := false) -> Label:
	var l := EqTheme.label(text, size, col, kind)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func _key(text: String, primary: bool, size: int) -> Button:
	var b := EqTheme.key_button(text, primary, size)
	if not primary:   # secondary keys in the glass language: dark glass, a teal edge, light text
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var s := StyleBoxFlat.new(); s.bg_color = Color(0.06, 0.16, 0.20, 0.92) if st != "hover" else Color(0.09, 0.24, 0.28, 0.95)
			s.border_color = Color(HoloTheme.TEAL, 0.55) if st != "focus" else HoloTheme.TEAL_HI; s.set_border_width_all(1 if st != "focus" else 4); s.set_corner_radius_all(6)
			s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 6; s.content_margin_bottom = 6
			if st == "disabled": s.bg_color = Color(0.06, 0.12, 0.14, 0.5); s.border_color = Color(HoloTheme.TEAL, 0.2)
			b.add_theme_stylebox_override(st, s)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, INK)
		b.add_theme_color_override("font_disabled_color", Color(INK, 0.35))
	else:   # the teal key's focus ring is white and thick: the dark ring of the kit vanished on teal (bug 142)
		var f := (b.get_theme_stylebox("focus") as StyleBoxFlat).duplicate() as StyleBoxFlat
		f.border_color = Color.WHITE; f.set_border_width_all(4); b.add_theme_stylebox_override("focus", f)
	return b

static func _page(app) -> void:
	if not is_open(): return
	var pn: PanelContainer = _d.panel
	var fo: Control = app.get_viewport().gui_get_focus_owner()
	var had := str(fo.name) if fo != null and pn.is_ancestor_of(fo) else ""
	var old = _d.get("body")
	if old != null and is_instance_valid(old): pn.remove_child(old); (old as Node).queue_free()
	var id := str(ids[page])
	if id == BASICS: _basics_page(app, pn, had); return
	EqSettings.mark_primer_read(id)
	var c := card(app, id)
	var phone := CbLayout.phone
	var r: Rect2 = _d.get("rect", rect(app))
	var compact := phone or r.size.y < 640.0
	var tight := r.size.y < 600.0   ## a phone: the demo's keys go to the right column, under the step, so the picture keeps its height
	var body := VBoxContainer.new(); body.name = "Body"; body.add_theme_constant_override("separation", (2 if tight else 6) if compact else 10); pn.add_child(body)
	_d["body"] = body
	# head: kicker, the counters
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 12); body.add_child(head)
	var kick := ui(app, "kicker.again") if replay else (ui(app, "kicker.basics") if bool(c.get("found", false)) else ui(app, "kicker"))
	var cm := calm() and not compact; var roomy := cm and r.size.y >= 720.0   # the large hand only where a last step with a formula still fits (1280x800 keeps the old sizes)
	var k := _lbl(kick, 16, HoloTheme.TEAL_HI if not cm else MUTED, "mono" if not cm else "sans"); k.name = "PrimerKicker"; k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(k)
	var cnt := ""
	var off := 1 if ids[0] == BASICS else 0
	if ids.size() - off > 1: cnt = ui(app, "page").replace("{n}", str(page + 1 - off)).replace("{of}", str(ids.size() - off)) + "   "
	cnt += ui(app, "step").replace("{n}", str(step + 1)).replace("{of}", str(steps_of(app, id)))
	var cl := _lbl(cnt, 16, MUTED, "mono" if not cm else "sans"); cl.name = "PrimerCount"; head.add_child(cl)
	var title := _lbl(str(c.get("title", id)), (22 if tight else 24) if compact else 32, INK, "title", true); title.name = "PrimerTitle"; body.add_child(title)
	# main: the demo on the left, the step on the right
	var main := HBoxContainer.new(); main.name = "Main"; main.size_flags_vertical = Control.SIZE_EXPAND_FILL; main.add_theme_constant_override("separation", 14 if compact else 22); body.add_child(main)
	var left := VBoxContainer.new(); left.name = "Left"; left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.size_flags_stretch_ratio = 1.45; left.add_theme_constant_override("separation", 6); main.add_child(left)
	var right := VBoxContainer.new(); right.name = "Right"; right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right.size_flags_stretch_ratio = 1.0; right.add_theme_constant_override("separation", 6 if compact else 10); main.add_child(right)
	var pic: PrimerPic = Pic.new(); pic.name = "PrimerPic"; pic.size_flags_vertical = Control.SIZE_EXPAND_FILL; pic.custom_minimum_size = Vector2(0, 120); left.add_child(pic)
	if str(c.get("caption", "")) != "":
		var cap := _lbl(str(c.caption), 16, MUTED, "sans", true); cap.name = "PrimerCaption"; left.add_child(cap)
		if tight: cap.max_lines_visible = 2
	var legend := HFlowContainer.new(); legend.name = "PrimerLegend"; legend.add_theme_constant_override("h_separation", 14); left.add_child(legend)
	var ctl := VBoxContainer.new(); ctl.name = "PrimerControls"; ctl.add_theme_constant_override("separation", 4)
	# right: step pips, the step, the formula on the last step, the readouts, the caption
	var pips := HBoxContainer.new(); pips.name = "PrimerPips"; pips.add_theme_constant_override("separation", 8); right.add_child(pips)
	var n := steps_of(app, id)
	for i in n:
		var p := Pip.new(); p.on = i == step; p.done = i < step; pips.add_child(p)
	var steps: Array = c.get("steps", [])
	var st := _lbl(str(steps[step]) if step < steps.size() else "", 19 if compact else (21 if not roomy else 25), INK, "sans", true); st.name = "PrimerStep"; right.add_child(st)
	var demo_at := int(c.get("demoAt", n - 1))
	var live := step >= demo_at
	if str(c.get("formula", "")) != "" and step == n - 1:
		var f := _lbl(_nobreak(str(c.formula)), (19 if not roomy else 24) if not compact else 18, HoloTheme.TEAL_HI, "semi", true); f.name = "PrimerFormula"; right.add_child(f)
	if tight: right.add_child(ctl)
	var q := str(c.get("question", ""))
	if live and q != "" and not revealed.has(id): left.add_child(_guess_block(app, id, q))   # under the picture: the picture gives way, the card keeps its size
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 0 if not tight else 4 if compact else 10)   # not tight: the keys-gap spacer below takes this height; right.add_child(gap)
	var reads: Container
	if tight:   # a phone: the readouts side by side under the picture, each name over its value
		var gr := GridContainer.new(); gr.columns = 3; gr.add_theme_constant_override("h_separation", 22); gr.add_theme_constant_override("v_separation", 2); reads = gr; left.add_child(reads)
	else:
		var vr := VBoxContainer.new(); vr.add_theme_constant_override("separation", 2); reads = vr; right.add_child(reads)
	reads.name = "PrimerReadouts"
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(fill)
	if not tight: right.add_child(ctl)   # the demo's keys at the foot of the right column, over Back and Next
	if not tight: var keys_gap := Control.new(); keys_gap.name = "PrimerKeysGap"; right.add_child(keys_gap)   # bug 167: the column separation after it keeps the keys clear of the foot row
	if live and not compact:
		var tr := _lbl(ui(app, "try"), 16, HoloTheme.TEAL_HI, "semi"); tr.name = "PrimerTry"; ctl.add_child(tr)
	pic.drawn.connect(func(u: Array): _legend(u))
	_d["pic"] = pic; _d["legend"] = legend; _d["reads"] = reads; _d["ctl"] = ctl; _d["live"] = live; _d["id"] = id; _d["left"] = left
	_build_controls(app, id, str(c.get("demo", "")), live)
	_refresh(app)
	if cm and not live:   # the demo waits for its step: its keys and dashes hold their room, unseen
		ctl.modulate.a = 0.0; reads.modulate.a = 0.0
	_foot(app, body, had)

## Foot: Skip | Back, Next. Fixed widths, so the keys stand still between steps and pages.
static func _foot(app, body: Control, had: String) -> void:
	var phone := CbLayout.phone
	var foot := HBoxContainer.new(); foot.name = "PrimerFoot"; foot.add_theme_constant_override("separation", 12); body.add_child(foot)
	var ks := 19 if not phone else 20
	var last_key := is_last(app)
	var skip := _key(ui(app, "close") if replay else ui(app, "skip"), false, ks); skip.name = "PrimerSkip"; skip.custom_minimum_size = Vector2(140, 48); skip.pressed.connect(func(): close(app)); foot.add_child(skip)
	if calm(): _quiet(skip, ks); skip.custom_minimum_size.x = 0
	skip.visible = not (replay and last_key)   # reopened, last step: the right key already says Close, so one Close, not two (the spacer keeps Back and Next where they are)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(sp)
	var bk := _key(ui(app, "back"), false, ks); bk.name = "PrimerBack"; bk.custom_minimum_size = Vector2(140, 48); bk.disabled = page == 0 and step == 0; bk.pressed.connect(func(): back(app)); foot.add_child(bk)
	if calm(): _quiet(bk, ks); bk.custom_minimum_size.x = 110
	var label := (ui(app, "close") if replay else ui(app, "go")) if last_key else (ui(app, "continue") if str(ids[page]) == BASICS else ui(app, "next"))
	var nx := _key(label, true, ks + 1); nx.name = "PrimerNext"; nx.custom_minimum_size = Vector2(210, 48)
	nx.pressed.connect(func(): next(app)); foot.add_child(nx)
	if had == "PrimerBack" and not bk.disabled: bk.call_deferred("grab_focus")
	elif CbKit.pad_mode or had != "": nx.call_deferred("grab_focus")

## The basics screen: the cards this job builds on, one row each (title and a one-line summary), in the same card frame. A row opens its
## card and comes back here; Continue goes on to the stage's own cards. Being listed here is being offered; a card stays unread until opened.
static func _basics_page(app, pn: PanelContainer, had: String) -> void:
	var phone := CbLayout.phone
	var r: Rect2 = _d.get("rect", rect(app))
	var compact := phone or r.size.y < 640.0
	var body := VBoxContainer.new(); body.name = "Body"; body.add_theme_constant_override("separation", 4 if compact else 10); pn.add_child(body)
	_d["body"] = body; _d["pic"] = null
	var k := _lbl(ui(app, "kicker"), 16, HoloTheme.TEAL_HI if not calm() else MUTED, "mono" if not calm() else "sans"); k.name = "PrimerKicker"; body.add_child(k)
	var inline := compact and not phone   # a short wide card: the title and its note share a line, so nine rows still fit
	var title := _lbl(ui(app, "basics.title"), 24 if compact else 32, INK, "title", not inline); title.name = "PrimerTitle"
	var sub := _lbl(ui(app, "basics.sub"), 17 if compact else 19, MUTED, "sans", true); sub.name = "PrimerBasicsSub"; sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if inline:
		var tl_row := HBoxContainer.new(); tl_row.add_theme_constant_override("separation", 18); body.add_child(tl_row)
		tl_row.add_child(title); tl_row.add_child(sub)
	else:
		body.add_child(title); body.add_child(sub)
	var rows := VBoxContainer.new(); rows.name = "BasicsRows"; rows.add_theme_constant_override("separation", 3 if compact else 5); rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new(); sc.name = "BasicsScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(rows); body.add_child(sc)
	for id in basics_ids: rows.add_child(_basics_row(app, str(id), compact))
	_foot(app, body, had)
	var first = rows.get_child(0).find_child("BasicsRow_*", true, false) if rows.get_child_count() > 0 else null
	if CbKit.pad_mode and first is Control and had == "": (first as Control).call_deferred("grab_focus")

static func _basics_row(app, id: String, compact: bool) -> Control:
	var c := card(app, id)
	var pc := PanelContainer.new(); pc.name = "BasicsItem_" + id; pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.16, 0.20, 0.92); sb.border_color = Color(HoloTheme.TEAL, 0.45); sb.set_border_width_all(1); sb.set_corner_radius_all(6)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 2 if compact else 4; sb.content_margin_bottom = 2 if compact else 4
	if calm(): sb.bg_color = Color(1, 1, 1, 0.0); sb.border_color = Color(1, 1, 1, 0.12); sb.set_border_width_all(0); sb.border_width_bottom = 1; sb.set_corner_radius_all(0)   # a list, not a stack of boxes
	pc.add_theme_stylebox_override("panel", sb)
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 16); pc.add_child(line)
	var tl := _lbl(str(c.get("title", id)), 18, INK, "semi", true); tl.name = "RowTitle"; tl.size_flags_stretch_ratio = 1.0; tl.custom_minimum_size = Vector2(0, 0); line.add_child(tl)
	var sm := _lbl(str(c.get("summary", "")), 16, MUTED, "sans", true); sm.name = "RowSummary"; sm.size_flags_stretch_ratio = 1.3; line.add_child(sm)
	for l in [tl, sm]: l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var b := Button.new(); b.name = "BasicsRow_" + id; b.focus_mode = Control.FOCUS_ALL; b.flat = false; b.text = ""
	var hov := StyleBoxFlat.new(); hov.bg_color = Color(HoloTheme.TEAL, 0.14); hov.set_corner_radius_all(6)
	var foc := StyleBoxFlat.new(); foc.bg_color = Color(0, 0, 0, 0); foc.border_color = HoloTheme.TEAL_HI; foc.set_border_width_all(3); foc.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new()); b.add_theme_stylebox_override("hover", hov); b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", foc); b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.set_meta("no_glass", true)
	pc.add_child(b)
	pc.custom_minimum_size = Vector2(0, EqTheme.PHONE_TAP if CbLayout.phone else (30 if compact else 40))
	b.pressed.connect(func(): _open_row.call_deferred(app, id))   # deferred: the screen is dropped and rebuilt, not under this key's own signal
	return pc

## A basics row: its card opens in full (as a replay), and closing it brings the basics screen back, on its first page.
static func _open_row(app, id: String) -> void:
	if not is_open(): return
	var keep := {"cards": ids.slice(1), "basics": basics_ids.duplicate(), "done": _done, "again": replay}
	close_now()
	app.sfx("click")
	open(app, [id], func(): if is_instance_valid(app): open(app, keep.cards, keep.done, keep.again, keep.basics), true)

# ---- the live demo ------------------------------------------------------------------------------------------------------------------------
static func _build_controls(app, id: String, kind: String, live: bool) -> void:
	var ctl: VBoxContainer = _d.ctl
	var s: Array = stops.get(id, [-1, -1])
	var ans = app.b.q("primerDemo", [kind, int(s[0]), int(s[1])])
	if not (ans is Dictionary): return
	last = ans
	var phone := CbLayout.phone
	var cs: Array = ans.get("controls", [])
	for ci in cs.size():
		var cdef: Dictionary = cs[ci]
		var row := HFlowContainer.new(); row.name = "PrimerCtl_" + str(cdef.id); row.add_theme_constant_override("h_separation", 6); row.add_theme_constant_override("v_separation", 4); ctl.add_child(row)
		var lab := _lbl(str(cdef.label), 16, MUTED, "semi"); lab.custom_minimum_size = Vector2(0, 40); lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(lab)
		var stl: Array = cdef.get("stops", [])
		for k in stl.size():
			var on := k == int(cdef.get("at", 0))
			var b := _key(str(stl[k]), on, 16 if not phone else 18); b.name = "PrimerChip_%s_%d" % [str(cdef.id), k]
			b.custom_minimum_size = Vector2(0, 40); b.toggle_mode = false
			if calm():   # a row of choices: the one in use lit, the others bare (a filled key is for Next alone)
				for sn in ["normal", "hover", "pressed", "disabled"]:
					var cs2 := StyleBoxFlat.new(); cs2.set_corner_radius_all(6); cs2.content_margin_left = 12; cs2.content_margin_right = 12; cs2.bg_color = Color(HoloTheme.TEAL, 0.26) if on else Color(1, 1, 1, 0.12 if sn == "hover" else 0.05)
					if on: cs2.border_color = HoloTheme.TEAL_HI; cs2.set_border_width_all(1)
					b.add_theme_stylebox_override(sn, cs2)
				for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cn, INK)
			var cidx := ci; var kk := k
			b.pressed.connect(func(): _pick(app, id, kind, cidx, kk))
			row.add_child(b)
			if not live: b.disabled = true; b.focus_mode = Control.FOCUS_NONE; b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # after add_child: the pad's node_added hook makes every new button focusable
		if not live: row.modulate.a = 0.38

## Guess first: one question for the demo step, and a Show key for a player who wants the numbers without pressing a chip.
static func _guess_block(app, id: String, q: String) -> Control:
	var phone := CbLayout.phone
	var compact := phone or (_d.get("rect", Rect2()) as Rect2).size.y < 640.0
	var g := VBoxContainer.new(); g.name = "PrimerGuess"; g.add_theme_constant_override("separation", 2 if compact else 4)
	if not compact and not calm(): g.add_child(_lbl(ui(app, "guess"), 16, HoloTheme.TEAL_HI, "mono"))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); g.add_child(row)   # compact: the question and its key share a line, so the card keeps its size
	var ql := _lbl(q, 17 if compact else (20 if not calm() or (_d.get("rect", Rect2()) as Rect2).size.y < 720.0 else 22), INK, "semi", true); ql.name = "PrimerQuestion"; row.add_child(ql)
	var sh := _key(ui(app, "show"), false, 18 if not phone else 20); sh.name = "PrimerShow"; sh.custom_minimum_size = Vector2(110 if compact else 120, 40 if not phone else EqTheme.PHONE_TAP)
	sh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.pressed.connect(func(): _reveal.call_deferred(app, id))
	row.add_child(sh)
	return g

## The first press (a chip or Show): the question goes and the readouts show the engine's numbers. The keys at the foot do not move.
static func _reveal(app, id: String) -> void:
	if not is_open() or revealed.has(id): return
	revealed[id] = true
	var g = _d.panel.find_child("PrimerGuess", true, false)
	if g != null: g.get_parent().remove_child(g); g.queue_free()
	_refresh(app)
	if CbKit.pad_mode:
		var chip = _d.ctl.find_child("PrimerChip_*", true, false)
		if chip is Control: (chip as Control).call_deferred("grab_focus")

static func _hidden() -> bool: return bool(_d.get("live", false)) and not revealed.has(str(_d.get("id", "")))

static func _pick(app, id: String, kind: String, ci: int, k: int) -> void:
	if not is_open(): return
	if not revealed.has(id):
		revealed[id] = true
		var g = _d.panel.find_child("PrimerGuess", true, false)
		if g != null: g.get_parent().remove_child(g); g.queue_free()
	var s: Array = stops.get(id, [-1, -1]).duplicate()
	s[ci] = k
	stops[id] = s
	var ctl: VBoxContainer = _d.ctl
	var foc: Control = app.get_viewport().gui_get_focus_owner()
	var fname := str(foc.name) if foc != null else ""
	for ch in ctl.get_children(): ctl.remove_child(ch); ch.queue_free()
	if not CbLayout.phone and (_d.get("rect", Rect2()) as Rect2).size.y >= 640.0:
		var tr := _lbl(ui(app, "try"), 16, HoloTheme.TEAL_HI, "semi"); tr.name = "PrimerTry"; ctl.add_child(tr)
	_build_controls(app, id, kind, true)
	_refresh(app)
	if fname.begins_with("PrimerChip_"):
		var nb := ctl.find_child(fname, true, false)
		if nb is Control: (nb as Control).call_deferred("grab_focus")
	app.sfx("click")

## Readouts, legend and picture from the engine's answer now in `last`.
static func _refresh(app) -> void:
	if not is_open(): return
	var pic: PrimerPic = _d.pic; var reads: Container = _d.reads
	for ch in reads.get_children(): reads.remove_child(ch); ch.queue_free()
	if not bool(last.get("ok", false)):
		reads.add_child(_lbl(ui(app, "err.solve"), 16, HoloTheme.RED, "semi", true)); pic.set_scene({}); return
	var compact := CbLayout.phone or (_d.get("rect", Rect2()) as Rect2).size.y < 640.0
	var rl: Array = last.get("read", [])
	var hide := _hidden()   # the demo step before the first press: the names stay, the numbers are dashes
	for i in rl.size():
		var rd: Dictionary = rl[i]
		var cell := reads is GridContainer
		var row: BoxContainer = VBoxContainer.new() if cell else HBoxContainer.new()
		row.name = "PrimerRead%d" % i; row.add_theme_constant_override("separation", 0 if cell else 8); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; reads.add_child(row)
		var nl := _lbl(str(rd.label), 16 if compact else 17, MUTED, "sans", true); nl.name = "Name"; row.add_child(nl)   # a long name wraps, it is never cut with "..."
		var vl := _lbl("–" if hide else value_text(rd), 17 if compact else 19, PrimerPic.qcol(str(rd.q)) if not hide else MUTED, "mono" if not calm() else "semi"); vl.name = "Value"; row.add_child(vl)
	_saw(app, hide)
	var sc: Dictionary = last.get("scene", {})
	pic.fsz = 16
	pic.demo = str(last.get("kind", ""))
	pic.hide_nums = hide
	pic.set_scene(sc)
	_legend(pic.used)

## "What you saw": the card's verdict sentence (`saw`), drawn only after the first press on the demo step (a chip or Show), never before it: the steps
## give the setup and the mechanism, and the guess is the player's. It takes the place of the question under the picture (the left column), so the
## step, the readouts and the keys keep their room. Cards without a `saw` sentence draw nothing.
static func _saw(app, hide: bool) -> void:
	var panel: Control = _d.panel
	var old = panel.find_child("PrimerSaw", true, false)
	if old != null: old.get_parent().remove_child(old); (old as Node).queue_free()
	var text := str(card(app, str(_d.get("id", ""))).get("saw", ""))
	if hide or text == "" or not bool(_d.get("live", false)): return
	var left: Control = _d.get("left")
	if left == null or not is_instance_valid(left): return
	var compact := CbLayout.phone or (_d.get("rect", Rect2()) as Rect2).size.y < 640.0
	var box := VBoxContainer.new(); box.name = "PrimerSaw"; box.add_theme_constant_override("separation", 2)
	if not compact: box.add_child(_lbl(ui(app, "saw"), 16, HoloTheme.TEAL_HI, "mono" if not calm() else "semi"))
	var l := _lbl(text, 16 if compact else 18, INK, "sans", true); l.name = "SawText"; box.add_child(l)
	left.add_child(box)
	var reads: Control = _d.get("reads")
	if reads != null and is_instance_valid(reads) and reads.get_parent() == left: left.move_child(box, reads.get_index())   # a phone: the readouts sit in the left column, under it

## The legend under the picture: the quantity colours the picture drew, in the fixed order; none when it would name a single colour.
static func _legend(u: Array) -> void:
	if not is_open() or _d.get("legend") == null or not is_instance_valid(_d.legend): return
	var legend: HFlowContainer = _d.legend
	for ch in legend.get_children(): legend.remove_child(ch); ch.queue_free()
	var qs: Array = []
	for q in ["amount", "mass", "temp", "heat", "pressure", "eq", "rate", "money"]: if u.has(q): qs.append(q)
	if qs.size() < 2: return
	for q in qs:
		var it := HBoxContainer.new(); it.name = "Legend_" + q; it.add_theme_constant_override("separation", 6)
		var sw := Swatch.new(); sw.col = PrimerPic.qcol(q); it.add_child(sw)
		it.add_child(_lbl(EqStrings.T("PR_Q_" + q.to_upper()), 16, MUTED, "sans")); legend.add_child(it)

## A formula that wraps only at its "=" and "×" (no break inside "moles per second").
static func _nobreak(f: String) -> String:
	var parts := f.split(" ")
	var out := ""
	for i in parts.size():
		if i > 0: out += " " if parts[i] in ["=", "×", "+", "−"] or parts[i - 1] in ["=", "×"] else "\u00A0"
		out += parts[i]
	return out

## A readout as the card prints it: the engine's number at the engine's decimals, then its unit.
static func value_text(rd: Dictionary) -> String:
	if rd.has("words"): return str(rd.words[int(rd.v)])   # a yes/no readout prints its word
	var u := str(rd.get("unit", ""))
	return PrimerPic.num(float(rd.v), int(rd.dp)) + ((" " + u) if u != "" else "")

# ---- small parts ----------------------------------------------------------------------------------------------------------------------------
class Grid extends Control:
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var c := Color(0.55, 0.85, 0.95, 0.045)
		var x := 0.0
		while x < size.x: draw_line(Vector2(x, 0), Vector2(x, size.y), c, 1.0); x += 28.0
		var y := 0.0
		while y < size.y: draw_line(Vector2(0, y), Vector2(size.x, y), c, 1.0); y += 28.0

class Pip extends Control:
	var on := false
	var done := false
	func _init() -> void: custom_minimum_size = Vector2(34, 8); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := HoloTheme.TEAL_HI if on else (Color(HoloTheme.TEAL, 0.65) if done else Color(1, 1, 1, 0.18))
		draw_rect(Rect2(0, 2, size.x, 4), c, true)

class Swatch extends Control:
	var col := Color.WHITE
	func _init() -> void: custom_minimum_size = Vector2(22, 22); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void: draw_rect(Rect2(2, 7, 18, 8), col, true)

## Keyboard and pad on the card: Right / Page Down / pad RB = Next, Left / Page Up / pad LB = Back (when no focused control used the arrow).
class Keys extends Node:
	var app
	## Pad mode: the focus is always an enabled key of the card (a dialog opened or a step rebuilt under the pad's own "first button" pick, bug 142).
	func _process(_dt: float) -> void:
		if app == null or not PrimerCard.is_open() or not CbKit.pad_mode: return
		var fo := get_viewport().gui_get_focus_owner()
		var pn := PrimerCard.panel()
		if fo == null or not pn.is_ancestor_of(fo) or (fo is BaseButton and (fo as BaseButton).disabled): PrimerCard._settle(app)
	func _unhandled_input(e: InputEvent) -> void:
		if app == null or not PrimerCard.is_open(): return
		var d := 0
		if e is InputEventKey and e.pressed and not e.echo:
			match (e as InputEventKey).keycode:
				KEY_RIGHT, KEY_PAGEDOWN: d = 1
				KEY_LEFT, KEY_PAGEUP: d = -1
				KEY_ENTER, KEY_KP_ENTER: if get_viewport().gui_get_focus_owner() == null: d = 1
		elif e is InputEventJoypadButton and e.pressed:
			match (e as InputEventJoypadButton).button_index:
				JOY_BUTTON_RIGHT_SHOULDER: d = 1
				JOY_BUTTON_LEFT_SHOULDER: d = -1
		if d == 0: return
		get_viewport().set_input_as_handled()
		if d > 0: PrimerCard.next(app)
		else: PrimerCard.back(app)
