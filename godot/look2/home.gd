class_name LabHome
extends Node
## 0.12 "the lab as the game's home": the title, the Works Map and the level briefing are shown in the genius's private lab (FlaskLab, the L14 room), so the player owns a place.
## Three fixed camera shots, no walking: "title" (the wide shot, a slow sway), "table" (the planning table from above; the Works Map is laid over it as a lit plan) and "card"
## (nearer; one briefing card). The screens are the existing ones (title_screen.gd, works_map.gd); this file owns the lab behind them and the card.
## A setting (EqSettings.home_lab, default on; CB_HOME=0 for one run) switches all of it off: the classic screens stay. CB_HOME=title|map|brief opens a view at launch (captures).
const SHOTS := {"title": "title", "table": "home", "card": "home_card"}
static var up: LabHome
var app
var lab: FlaskLab
var view := ""
var _t := 0.0
var _parked_here := false
var card_host: Control
const PAPER := Color("#EFE9D8")      ## the brief sheet: a little lighter than the drafting paper under it
const CALL_SHEET_H := 690.0       ## bug 138: minimum sheet height of a brief with a call-it, so the call-it field is at one height in every brief
const INK := Color("#1D2330")        ## dark ink: 14:1 on the paper
const INK_BLUE := Color("#124E78")   ## the Call it line: blue ink, 7:1 on the paper

static func enabled() -> bool: return Look2.enabled() and EqSettings.home_lab and DisplayServer.get_name() != "xx"
static func is_up() -> bool: return up != null and is_instance_valid(up) and up.lab != null

## Show the lab behind the title. Returns false when the flag is off or there is no plant world to share the screen with.
static func show(app, v := "title") -> bool:
	EqSettings.load_all()
	if not enabled() and is_up(): up.hide_home()   # the flag went off while the lab stood
	if not enabled() or app.plant_world == null or app.get("look2") == null: return false
	if is_up():
		up.set_view(v); return true
	var h := LabHome.new(); h.app = app; h.name = "LabHome"; h.process_priority = -100
	app.add_child(h); up = h
	h.lab = FlaskLab.new(); h.lab.app = app; h.lab.name = "HomeLab"
	app.plant_world.get_parent().add_child(h.lab)
	h.lab.set_quality(Look2.auto_tier()); h.lab.setup({})
	# the L14 signs (the book's flask pressure, the clamp) belong to that job: there is no job here, so no number is shown
	for lb in [h.lab.twin_plate, h.lab._clamp_lbl]: if lb != null: lb.queue_free()
	h.lab.twin_plate = null; h.lab._clamp_lbl = null
	app.plant_world.visible = false; app.plant_world.hold_back()
	if app.look2._parked.is_empty(): app.look2._park_env(true); h._parked_here = true
	h.lab.make_current()
	h.set_view(v)
	return true

## Take the lab away (a level starts, or the flag went off) and give the plant world its view back. Called from main.game_on_changed before look2.sync.
static func sync(app) -> void:
	if is_up() and app.started: up.hide_home()

func hide_home() -> void:
	if card_host != null and is_instance_valid(card_host): card_host.queue_free()
	if lab != null: lab.queue_free(); lab = null
	if _parked_here and app.look2 != null and app.look2.gen == null and not app.look2.on: app.look2._park_env(false)
	if app.look2 != null and app.look2.gen == null and not app.look2.on and app.plant_world != null:
		app.plant_world.visible = true; app.plant_world.release()
		if app.plant_world.cam != null: app.plant_world.cam.make_current()
	if up == self: up = null
	queue_free()

func set_view(v: String) -> void:
	view = v
	if lab == null: return
	if not lab.is_inside_tree(): lab.ready.connect(set_view.bind(v), CONNECT_ONE_SHOT); return   # the plant world is not in the tree yet at the very first title
	lab.set_camera(SHOTS.get(v, "wide"))
	if (OS.has_environment("CB_HOME") or OS.has_environment("CB_SHOT")) and lab.is_inside_tree() and lab.cam != null and lab.cam.is_inside_tree(): lab._snap_cam()

func _process(dt: float) -> void:
	if lab == null: return
	_t += dt
	# fixed shots: the preset is held every frame (the lab's own stick and key camera moves are overruled), the title sways a little
	var p: Array = FlaskLab.L14_PRESETS[SHOTS.get(view, "wide")]
	lab.t_focus = p[0]; lab.t_yaw = p[1] + (0.2 * sin(_t * 0.12) if view == "title" and not CbSettings.reduced_motion else 0.0); lab.t_pitch = p[2]; lab.t_dist = p[3]
	var site := HomeMap.sheet_w > 0.0 and HomeMap.model != null and is_instance_valid(HomeMap.model)
	if site and view == "table": _frame_site()
	if HomeMap.model != null and is_instance_valid(HomeMap.model): HomeMap.model.visible = view == "table"   # the briefing card has the table to itself
	_tame_key(dt)
	if lab.cam != null and not lab.cam.current: lab.make_current()

## The table shot with the site model: the board fills the window left of the sheet (the focus is moved sideways by half the sheet, the distance fits the board to what is left).
func _frame_site() -> void:
	var vs: Vector2 = app.get_viewport().get_visible_rect().size
	var room := vs.x - HomeMap.sheet_w - 48.0
	var ppu := room / 9.0                                     # pixels per metre of the board at the focus
	var d := clampf(vs.y / (0.9326 * ppu), 4.0, 13.0)         # 2 tan(25 deg) = 0.9326 (the lab camera is 50 degrees, height-fixed)
	var shift := (HomeMap.sheet_w + 24.0) * 0.5 / ppu
	lab.t_focus = FlaskLab.TABLE_AT + Vector3(shift, 1.0, 0.1); lab.t_yaw = 0.0; lab.t_pitch = -0.95; lab.t_dist = d

## The key light over the apparatus is a 28-watt spot for the L14 rig; seen from the table it burns the dais white. On the table and card shots it is turned down (the rest of the lab keeps it).
var _key: SpotLight3D
var _key_e := -1.0
var _rim: SpotLight3D
var _rim_e := -1.0
func _tame_key(dt: float) -> void:
	if _key == null or not is_instance_valid(_key): _key = lab.get_node_or_null("KeySpot") as SpotLight3D; _key_e = _key.light_energy if _key != null else -1.0
	if _key == null: return
	var near := view == "table" or view == "card"
	var want := _key_e * (0.14 if near else (0.7 if view == "title" else 1.0))
	_key.light_energy = lerpf(_key.light_energy, want, clampf(dt * 5.0, 0.0, 1.0))
	# the title looks straight into the rim light behind the rod: its bloom was a white halo over the rod and the title; turned down there (the lab keeps it for the L14 shots)
	if _rim == null or not is_instance_valid(_rim): _rim = lab.get_node_or_null("RimLight") as SpotLight3D; _rim_e = _rim.light_energy if _rim != null else -1.0
	if _rim != null: _rim.light_energy = lerpf(_rim.light_energy, _rim_e * (0.3 if view == "title" else 1.0), clampf(dt * 5.0, 0.0, 1.0))
	_fill_table(dt)
	if lab.dais_mat != null:   # the pale gloss epoxy of the dais top: a grey matt one while the table is the subject
		var m := lab.dais_mat
		# 11-29 (Sigrid round 2): warm grey in both states, never a white disc
		m.albedo_color = m.albedo_color.lerp(Color(0.34, 0.33, 0.32) if near else Color(0.44, 0.42, 0.39), clampf(dt * 5.0, 0.0, 1.0))
		m.roughness = lerpf(m.roughness, 0.55 if near else 0.3, clampf(dt * 5.0, 0.0, 1.0))

## 0.14: with the key spot turned down for the table, the floor round the map was near black and the table floated in a void. On the map view only, a wide soft
## warm light stands over the table and lights the floor again; it fades out on every other view, so the title, the card and the job halls keep their look.
var _fill: OmniLight3D
const TABLE_FILL_E := 6.0
func _fill_table(dt: float) -> void:
	if _fill == null or not is_instance_valid(_fill):
		_fill = OmniLight3D.new(); _fill.name = "TableFill"; _fill.light_color = Color(1.0, 0.93, 0.8); _fill.light_energy = 0.0; _fill.omni_range = 26.0; _fill.omni_attenuation = 0.8
		_fill.light_specular = 0.0; _fill.shadow_enabled = false; _fill.position = FlaskLab.TABLE_AT + Vector3(0, 9.0, 3.0); lab.add_child(_fill)
	_fill.light_energy = lerpf(_fill.light_energy, TABLE_FILL_E if view == "table" else 0.0, clampf(dt * 5.0, 0.0, 1.0))
	_fill.visible = _fill.light_energy > 0.01

# ---- the title screen shows over the lab; the map over the table --------------------------------------------------------------------------------
## The title UI root (hidden while the table is shown so the plan has the lab to itself).
static func title_ui(app) -> Control:
	var n = app.root.get_node_or_null("title")
	return n if n is Control else null

## The Works Map opened over the lab: the camera goes to the table, the title UI steps aside and comes back when the map closes. Returns the dialog options.
static func map_opened(app, host: Control) -> void:
	if not is_up() or app.started: return
	up.set_view("table")
	var tu := title_ui(app)
	if tu != null: tu.visible = false
	host.tree_exited.connect(func():
		if is_up() and not app.started and up.view == "table":
			up.set_view("title")
			var t2 := title_ui(app)
			if t2 == null: return
			t2.visible = true
			var sm = t2.find_child("Strip_map", true, false)
			if sm is Control and CbKit.pad_mode: (sm as Control).grab_focus.call_deferred())

# ---- the briefing card ----------------------------------------------------------------------------------------------------------------------
## A job chosen on the table: the engine loads it (without starting the app's game screen), and one card shows its brief: the goal and what to do in at most three
## short lines, the one Call it, and Start work / Back. Returns false when the lab is not up (the caller starts the level the classic way).
static func brief(app, map_host: Control, id: String) -> bool:
	if not is_up() or app.started or id == "CAREER": return false
	BuildKeeper.predict_done.erase(id); BuildKeeper.run_prior.erase(id)
	app.quiet = true; app.b.env("autosave", [false]); app.quiet = false   # browsing a card must never overwrite the saved game
	var r: Dictionary = app.b.act("startLevel", [id, app._seed(), app._mode_pref()])
	if not r.get("ok", false): app.toast(str(r.get("message", "Could not open that job.")), "bad"); return true
	var li = app.b.q("levelInfo")
	if not (li is Dictionary) or (li as Dictionary).is_empty(): return false
	up.set_view("card")
	if map_host != null and is_instance_valid(map_host): map_host.visible = false
	# concept cards first (PrimerCard): the briefing card follows when they close (skipped or read), if the lab still waits on this job
	var lab = up
	if PrimerCard.gate(app, id, func(): if is_instance_valid(lab) and is_up() and not app.started and app.root.get_node_or_null("homecard") == null: lab._build_card(app, map_host, id, li)): return true
	up._build_card(app, map_host, id, li)
	return true

func _build_card(app, map_host: Control, id: String, li: Dictionary) -> void:
	var vw: float = app.vw(); var vh: float = app.vs_h()
	var w := minf(vw - 40.0, 820.0)
	var d: Dictionary = app.dialog("homecard", w, 0.0, EqTheme.ENAMEL_HI, 0.0)
	card_host = d.host; var vb: VBoxContainer = d.vb
	# a sheet of paper lying on the drafting table: paper colour, a thin edge, a soft drop shadow, dark ink (the lamp over the table lights the sheet behind it)
	var sheet := StyleBoxFlat.new(); sheet.bg_color = PAPER; sheet.border_color = Color(0.72, 0.68, 0.58); sheet.set_border_width_all(1); sheet.set_corner_radius_all(3)
	sheet.shadow_color = Color(0.05, 0.03, 0.0, 0.45); sheet.shadow_size = 16; sheet.shadow_offset = Vector2(3, 7)
	sheet.content_margin_left = 34; sheet.content_margin_right = 34; sheet.content_margin_top = 26; sheet.content_margin_bottom = 26
	(d.panel as PanelContainer).add_theme_stylebox_override("panel", sheet)
	vb.add_theme_constant_override("separation", 10)
	# a library stage has no job number
	var title := EqTheme.label(("%s · %s" % [WorksMap.number(id), str(li.get("title", id))]) if not id.begins_with("LIB_") else str(li.get("title", id)), 30, INK, "title")
	title.name = "CardTitle"; title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(title)   # round 4 (BUG 28): the old trailing comment swallowed these two statements, so the card had no title at all
	var rule := ColorRect.new(); rule.color = Color(0.3, 0.38, 0.5, 0.35); rule.custom_minimum_size = Vector2(0, 2); rule.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_child(rule)
	var plant = app.b.q("plant")
	var sketch := PlantSketch.make(li, plant)   # 0.13: the plant of the job in pencil
	vb.add_child(sketch)
	var parts := BriefLines.split(li.get("note", []) if li.get("note") is Array else [], str(li.get("predictNote", "")) if li.get("predictNote") != null else "")
	for ln in parts.first:
		var l := EqTheme.label(EqVerb.adapt(str(ln)), 23 if vh >= 900.0 else 19, INK, "sans"); l.name = "CardLine"; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_child(l)
	var ci = li.get("callIt")
	if ci is Dictionary and str((ci as Dictionary).get("prompt", "")) != "":
		# bug 138: the call-it block sits at one height in every brief. The sheet has a fixed minimum height (capped to the window) and this spacer takes the slack above the block.
		var gap := Control.new(); gap.name = "CardCallGap"; gap.custom_minimum_size = Vector2(0, 10); gap.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_child(gap)
		if not CbLayout.phone:   # interface pass (1223): the sheet is as tall as its content and hangs from one bottom edge, so the call-it field still stands at one height in every brief (bug 138) without a blank half page above it
			var pn := d.panel as PanelContainer
			if pn.has_meta("cb_dlg"): pn.remove_meta("cb_dlg")
			pn.set_anchors_preset(Control.PRESET_CENTER); pn.grow_vertical = Control.GROW_DIRECTION_BEGIN; pn.grow_horizontal = Control.GROW_DIRECTION_BOTH
			pn.offset_left = -w * 0.5; pn.offset_right = w * 0.5
			var foot := minf(CALL_SHEET_H, vh - 40.0) * 0.5; pn.offset_bottom = foot; pn.offset_top = foot
		var cl := EqTheme.label(EqVerb.adapt(str(ci.prompt)), 21 if vh >= 900.0 else 18, INK_BLUE, "semi"); cl.name = "CardCallIt"; cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(cl)
		_call_box(app, vb, ci as Dictionary)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); vb.add_child(row)
	var go := EqTheme.key_button(WorksMap.T("CARD_START"), true, 21); go.name = "CardStart"; row.add_child(go)
	var back := EqTheme.link_button(WorksMap.T("CARD_BACK"), 18, INK); back.name = "CardBack"; row.add_child(back)   # interface pass (1219): Start work is the card's one key
	go.custom_minimum_size = Vector2(210.0, 52.0)
	var own := PrimerCard.own(app, id)
	if not own.is_empty():   # the job's concept cards, open again over the briefing
		var pc := EqTheme.link_button(PrimerCard.ui(app, "again"), 18, INK); pc.name = "CardConcepts"; row.add_child(pc)
		pc.pressed.connect(func(): PrimerCard.open_own(app, id))
	if CbLayout.phone: _phone_scroll(vb, row, vh)   # bug 107: the card was taller than a phone (the heading and Start work ran off the top and the bottom)
	var host := card_host
	go.pressed.connect(func(): _begin(app, map_host, id, li))
	back.pressed.connect(func(): host.queue_free())
	host.tree_exited.connect(func():
		if not is_inside_tree() or app.started: return
		if is_up(): set_view("table")
		if map_host != null and is_instance_valid(map_host): map_host.visible = true
		if CbKit.pad_mode and map_host != null and is_instance_valid(map_host):
			var nb = map_host.find_child("Level_" + id, true, false)   # the map's own first focus
			if nb is Control: (nb as Control).grab_focus.call_deferred())
	if CbKit.pad_mode: go.call_deferred("grab_focus")

## Phone: everything above the key row scrolls (the paper is as tall as the screen at most); Start work and Back stay in view under it.
static func _phone_scroll(vb: VBoxContainer, row: Control, vh: float) -> void:
	var sc := ScrollContainer.new(); sc.name = "CardScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new(); body.add_theme_constant_override("separation", 10); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(body)
	for c in vb.get_children():
		if c != row: c.reparent(body, false)
	vb.add_child(sc); vb.move_child(sc, 0)
	sc.custom_minimum_size.y = maxf(160.0, vh - 26.0 * 2.0 - 63.0 - 10.0 - 24.0)

## BUG 28: the Call it line has its answer box on the card itself (the notebook is not opened by Start work, so a card without it left the first job unanswerable and Start work
## then said "You haven't predicted yet"). Tap the line, type on the keypad; the engine locks the answer like the notebook's.
func _call_box(app, vb: VBoxContainer, ci: Dictionary) -> void:
	var row := HBoxContainer.new(); row.name = "CardCallRow"; row.add_theme_constant_override("separation", 10); vb.add_child(row)
	var an := Notebook.Answer.new(); an.name = "CardAnswer"; an.unit = str(ci.get("unit", "")); row.add_child(an)
	row.add_child(EqTheme.label(str(ci.get("unit", "")), 18, INK, "mono"))
	var note := EqTheme.label(" ", 15, EqTheme.RED, "semi"); note.name = "CardCallNote"; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(note)
	var ckey := str(ci.get("key", ""))
	var opts: Array = ci.get("options", []) if ci.get("options") is Array else []
	if bool(ci.get("answered", false)) and ci.get("value") != null:
		an.text = PaperStrings.num(float(ci.value)); an.locked = true; note.text = PaperStrings.t("NB_PREDICTED") % [PaperStrings.num(float(ci.value)), str(ci.unit)]; return
	if not opts.is_empty():   # a named part (the limiting reagent) is picked in the notebook, where its chips are: say so
		an.locked = true; note.text = "Name the part and call it in the notebook."; return
	var lo_b := float(ci.get("min", 0.0)); var hi_b := float(ci.get("max", 1e9))
	an.tapped.connect(func():
		if an.locked: return
		Knob.keypad(app, str(ci.prompt), str(ci.unit), an.text, lo_b, hi_b, func(v: float) -> void:
			var r: Dictionary = app.b.act("callIt", [v] if ckey == "" else [v, ckey])
			an.text = PaperStrings.num(v)
			if bool(r.get("ok", false)): an.locked = true; an.refused = false; note.add_theme_color_override("font_color", INK_BLUE); note.text = PaperStrings.t("NB_PREDICTED") % [PaperStrings.num(v), str(ci.unit)]
			else: an.refused = true; note.text = PaperStrings.t("NB_REFUSED") % str(r.get("message", ""))
			an.queue_redraw()))

func _begin(app, map_host: Control, id: String, li: Dictionary) -> void:
	Notebook._seen[str(app.get_instance_id())] = str(li.get("id", id)) + ":" + str(app.b.g.get("seed", ""))   # the card was the briefing: the notebook does not open by itself
	if card_host != null and is_instance_valid(card_host): card_host.queue_free()
	if map_host != null and is_instance_valid(map_host): map_host.queue_free()
	WorksMap.sel_id = ""
	app._begin()

## CB_HOME=map|brief|library[:id] (captures and tests): open the map, or the map and the card of CB_LEVEL (default L02), as soon as the title stands.
static func env_views(app) -> void:
	var v := OS.get_environment("CB_HOME")
	if not is_up() or app.started or v == "" or v == "0" or v == "title": return
	if v.begins_with("library"):   # CB_HOME=library[:<chemical id>]: the Chemical library open on that chemical
		ChemLibrary.sel_id = v.get_slice(":", 1) if v.contains(":") else ""
		ChemLibrary.open(app); return
	WorksMap.open(app)
	if v == "brief":
		var host = app.root.get_node_or_null("levels")
		var id := OS.get_environment("CB_LEVEL") if OS.get_environment("CB_LEVEL") != "" else "L02"
		if host is Control: WorksMap.start(app, host, id)
