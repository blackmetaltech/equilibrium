class_name TitleScreen
extends RefCounted
## The title (UI.md 9, cfg game_title -> true): the Works at dusk behind (the plant world in title mode plus a dusk grade), top-left the EQUILIBRIUM logo in
## Archivo 800 wide with a drawn balance beam that rocks and settles level, and the menu as Dymo-tape strips on an enamel plate; a teal lamp marks the focus.
## Continue shift (when a save exists) / New works, Works map, Sandbox, Settings, Quit (desktop). Keyboard / pad focus walks the strips, the mouse moves focus on
## hover, touch taps. "Works map" opens ui/works_map.gd (levels numbered 00-04 as the engine ids).

static func T(key: String) -> String: return EqStrings.T(key)

static func build(app: CbApp, root: Control) -> bool:
	EqStrings.load_strings(); EqSettings.load_all()
	var vh := app.vs_h(); var vw := app.vw()
	var k := clampf(vh / 1080.0, 0.6, 1.0)
	var compact := CbLayout.compact and vh < 700.0
	root.theme = CbKit.make_theme()
	if not LabHome.show(app, "title") and app.get("look2") != null: app.look2.title_backdrop(true)   # 0.12: the private lab behind the title (look2/home.gd); owner review: the first screen is the new look (the night plant hall, drifting)
	root.add_child(_dusk(vw, vh, app))
	var box := VBoxContainer.new(); box.name = "EqTitleMenu"; box.add_theme_constant_override("separation", int(6 * k))
	box.set_anchors_preset(Control.PRESET_TOP_LEFT); box.offset_left = (56.0 if compact else 80.0 * k); box.offset_top = (14.0 if compact else 52.0 * k)
	box.offset_right = box.offset_left + minf(820.0, vw - 100.0)
	root.add_child(box)
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", int(18 * k)); head.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(head)
	var beam := Beam.new(); beam.name = "Beam"; beam.custom_minimum_size = Vector2(150, 96) * (0.7 if compact else k); head.add_child(beam)
	var tcol := VBoxContainer.new(); tcol.add_theme_constant_override("separation", 0); tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE; head.add_child(tcol)
	var logo := EqTheme.label(str(app.cfg.title).to_upper(), (52 if CbLayout.phone else 60) if compact else int(92 * k), EqTheme.TEXT, "title"); logo.name = "logo"; logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5)); tcol.add_child(logo)
	var sub := EqTheme.label(T("TITLE_SUB"), 18 if compact else int(26 * k), EqTheme.TEAL.lightened(0.25), "sans"); sub.name = "tagline"; tcol.add_child(sub)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, (8 if compact else 26 * k)); gap.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(gap)
	var plate := PanelContainer.new(); plate.name = "Plate"; plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := HoloTheme.box(Color(HoloTheme.GLASS, 0.9 if CbLayout.phone else 0.62), Color(HoloTheme.TEAL, 0.35), 1, 14, int(18.0 * k)); plate.add_theme_stylebox_override("panel", sb); box.add_child(plate)   # the glass language; a phone (bug 101): a darker plate, the strips are light text over the bright lab
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", int((5 if compact else 9) * k)); plate.add_child(vb)
	var saves: Array = app.b.q("saves") if app.b.q("saves") is Array else []
	var entries: Array = []
	WorksMap.Campaign.attach(app)   # the campaign record and the backdrop's revival follow the running game
	if saves.size() > 0: entries.append(["continue", T("TITLE_CONTINUE"), func(): continue_play(app, saves[0] as Dictionary)])
	entries.append(["new", T("TITLE_NEW"), func(): new_works(app)])
	entries.append(["map", T("TITLE_MAP"), func(): WorksMap.open(app)])
	entries.append(["library", ChemLibrary.T("LIB_TITLE"), func(): ChemLibrary.open(app)])   # 11-29: the Chemical library (pick a chemical, its stage opens); replaces the old "Chapter 3 (new look)" entry
	entries.append(["sandbox", T("TITLE_SANDBOX"), func(): app.new_game("sandbox")])
	if not CbLayout.phone: entries.append(["help", "How to play", func(): EqOnboard.help(app)])   # the introduction and How to play (ui/eq_onboard.gd); a phone has no room for a ninth row (bug 117): its key is over the footer
	entries.append(["settings", T("TITLE_SETTINGS"), func(): app.open_settings()])
	if not CbLayout.is_mobile(): entries.append(["quit", T("TITLE_QUIT"), func(): app.quit_game()])
	var first: Strip = null
	var strips: Array = []
	var calm := not CbLayout.phone and not compact   # interface pass (1219): the first row is the one teal key; How to play, Settings and Quit are quiet small rows with the two switches
	for en in entries:
		var small: bool = calm and str(en[0]) in ["help", "settings", "quit"]
		var s := Strip.new(str(en[1]), (int(18 * k) if small else (20 if compact else int(26 * k))), small); s.name = "Strip_" + str(en[0]); s.pressed.connect(en[2])
		if small and vb.get_node_or_null("QuietGap") == null:
			var qg := Control.new(); qg.name = "QuietGap"; qg.custom_minimum_size = Vector2(0, 10.0 * k); qg.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_child(qg)
		vb.add_child(s); strips.append(s)
		if first == null:
			first = s; s.primary = calm
	var cute := Strip.new(T("CUTE_ON") if EqSettings.cute else T("CUTE_OFF"), 16 if compact else int(18 * k), true); cute.name = "Strip_cute"; cute.tooltip_text = T("CUTE_HINT")
	cute.pressed.connect(func():
		EqSettings.set_cute(app, not EqSettings.cute)
		cute.set_label(T("CUTE_ON") if EqSettings.cute else T("CUTE_OFF")))
	var tog: BoxContainer = vb
	if CbLayout.phone:   # bug 117: eight 48 dp rows overran 540 px; the two small toggles share one row on a phone
		tog = HBoxContainer.new(); tog.name = "Toggles"; tog.add_theme_constant_override("separation", 8); vb.add_child(tog)
		cute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tog.add_child(cute)
	var homes := Strip.new(T("HOME_ON") if EqSettings.home_lab else T("HOME_OFF"), 16 if compact else int(18 * k), true); homes.name = "Strip_home"; homes.tooltip_text = T("HOME_HINT")
	homes.pressed.connect(func():
		EqSettings.home_lab = not EqSettings.home_lab; EqSettings.save_all()
		homes.set_label(T("HOME_ON") if EqSettings.home_lab else T("HOME_OFF"))
		if EqSettings.home_lab: LabHome.show(app, "title")
		else:
			if LabHome.is_up(): LabHome.up.hide_home()
			if app.get("look2") != null: app.look2.title_backdrop(true))
	if CbLayout.phone: homes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tog.add_child(homes)
	strips.append(cute); strips.append(homes)   # 0.12: the pad walks every strip, the two small toggles too (they were outside the ring)
	for i in strips.size():
		var s2: Strip = strips[i]
		s2.focus_neighbor_top = strips[(i - 1 + strips.size()) % strips.size()].get_path() if strips.size() > 1 else NodePath()
		s2.focus_neighbor_bottom = strips[(i + 1) % strips.size()].get_path() if strips.size() > 1 else NodePath()
	if CbLayout.phone:   # 62 px strips do not stack under the logo in 540 px: the plate takes the right-hand side, the logo keeps the left
		box.remove_child(plate); root.add_child(plate)
		var scrim := Panel.new(); scrim.name = "StripScrim"; scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE   # bug 101: light strip text over the bright chalkboard and desk: a dark plate of its own behind the strips
		var ssb := StyleBoxFlat.new(); ssb.bg_color = Color(0.03, 0.06, 0.08, 0.86); ssb.set_corner_radius_all(14); scrim.add_theme_stylebox_override("panel", ssb)
		root.add_child(scrim); root.move_child(scrim, plate.get_index())
		var ids := [plate.get_instance_id(), scrim.get_instance_id()]   # ids, not the nodes: the title may be gone before the deferred call (a lambda holding a freed node logs an error)
		var place := func() -> void:
			var pl = instance_from_id(ids[0]); var sc = instance_from_id(ids[1])
			if pl == null or sc == null: return
			var room: Vector2 = (pl as Control).get_parent().size if (pl as Control).get_parent() is Control else Vector2(vw, vh)   # bug 117: the room at placing time (the safe area can arrive after the build)
			(pl as Control).reset_size(); (pl as Control).position = Vector2(room.x - (pl as Control).size.x - 30.0, maxf(6.0, (room.y - (pl as Control).size.y) * 0.5))
			(sc as Control).position = (pl as Control).position - Vector2(6, 4); (sc as Control).size = (pl as Control).size + Vector2(12, 8)
		place.call_deferred(); root.get_tree().process_frame.connect(place, CONNECT_ONE_SHOT); root.resized.connect(place)   # (and again when the safe area moves: a phone turned over)
	var foot := EqTheme.label(T("TITLE_FOOT"), 20, EqTheme.TEXT, "sans"); foot.name = "Foot"   # 0.13: 20 logical = 16.7 px at 1600x900; the floor was bright and the dim grey vanished on it
	foot.label_settings = foot.label_settings.duplicate(); foot.label_settings.outline_size = 4; foot.label_settings.outline_color = Color(0, 0, 0, 0.7)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN; foot.grow_vertical = Control.GROW_DIRECTION_BEGIN; foot.offset_right = -20.0; foot.offset_bottom = -12.0
	if CbLayout.phone:   # the strips fill the right-hand side down to the bottom: the footer moves under the logo
		foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); foot.grow_horizontal = Control.GROW_DIRECTION_END; foot.grow_vertical = Control.GROW_DIRECTION_BEGIN; foot.offset_left = 24.0; foot.offset_bottom = -12.0
	root.add_child(foot)
	if CbLayout.phone:
		var hk := HoloTheme.button("How to play", "", 18); hk.name = "HelpKey"; hk.custom_minimum_size = Vector2(190.0, EqTheme.PHONE_TAP); hk.pressed.connect(func(): EqOnboard.help(app))
		hk.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); hk.grow_vertical = Control.GROW_DIRECTION_BEGIN; hk.offset_left = 24.0; hk.offset_bottom = -52.0; hk.offset_top = -52.0 - EqTheme.PHONE_TAP
		root.add_child(hk)
	if first != null: _focus_later.call_deferred(first)
	LabHome.env_views.call_deferred(app)
	return true

static func _focus_later(b: Control) -> void:
	if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()

## The dusk grade over the world: a cool sky at the top, a low amber glow at the horizon, and a left scrim for the text.
static func _dusk(vw: float, vh: float, app: CbApp) -> Control:
	var host := Control.new(); host.name = "Dusk"; host.mouse_filter = Control.MOUSE_FILTER_IGNORE; host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.offset_left = -app.inset.x; host.offset_top = -app.inset.y; host.offset_right = app.inset.z; host.offset_bottom = app.inset.w
	host.add_child(_grad(Vector2(0, 0), Vector2(1, 0), [Color(HoloTheme.GLASS, 0.82), Color(HoloTheme.GLASS, 0.0)], [0.0, 0.75], 0.6))   # a glass scrim behind the menu; the hall shows through
	return host

static func _grad(from: Vector2, to: Vector2, cols: Array, offs: Array, width_frac := 1.0) -> TextureRect:
	var g := Gradient.new(); g.colors = PackedColorArray(cols); g.offsets = PackedFloat32Array(offs)
	var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = from; t.fill_to = to; t.width = 256; t.height = 256
	var r := TextureRect.new(); r.texture = t; r.stretch_mode = TextureRect.STRETCH_SCALE; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT); r.anchor_right = width_frac
	return r

## Continue: the newest save, but never a finished level. A save that ends in a win (the engine autosaves on the win, and a level begun afterwards used to be
## lost if the game was left before its first tick) goes on to the next job; a lost level is run again; anything else loads as saved.
static func continue_play(app: CbApp, info: Dictionary) -> void:
	var lvl := str(info.get("level", "")) if info.get("level", null) != null else ""
	var st := str(info.get("status", "playing"))
	if lvl != "" and st == "won":
		WorksMap.Campaign.record(lvl, 1, false)   # a no-op when the stars are already known
		WorksMap.Campaign.push_world(app)
		var nxt := WorksMap.Campaign.next_after(lvl)
		if nxt != "": app.start_level(nxt, true)
		else: WorksMap.open(app)
		return
	if lvl != "" and st == "lost": app.start_level(lvl, true); return
	app.load_slot(str(info.get("slot", "main")))

## New works: the first job as a Learner (the notebook opens over the dimmed plant), or a plain new game when the engine lists no levels yet. Stars already
## won ask first: a new works puts the lights out again.
static func new_works(app: CbApp, confirmed := false) -> void:
	if not confirmed and WorksMap.Campaign.total_stars() > 0:
		CbKit.confirm(app, WorksMap.T("MAP_NEW_ASK"), func(): new_works(app, true), WorksMap.T("MAP_NEW_YES")); return
	var lv0: Array = app.b.levels()
	if EqOnboard.gate_intro(app, func(): new_works(app, true), str((lv0[0] as Dictionary).get("id", "")) if not lv0.is_empty() else ""): return   # a first game: the introduction, then the job (ui/eq_onboard.gd)
	if CbSettings.last_mode == "" or CbSettings.last_mode == "sandbox": CbSettings.last_mode = "learner"
	WorksMap.Campaign.reset(); WorksMap.Campaign.push_world(app)
	var lv: Array = app.b.levels()
	if lv.is_empty(): app.new_game(app._mode_pref()); return
	app.start_level(str((lv[0] as Dictionary).get("id", "")), true)

## One Dymo-tape menu strip: black tape with embossed white caps, and a teal indicator lamp at the left that lights on focus / hover.
class Strip extends Button:
	var dim := false
	var primary := false   ## interface pass (1219): the one key of the screen, a teal plate with dark letters (Resume, Continue)
	var fsize := 26
	var cap := ""
	func _init(t := "", size := 26, is_dim := false) -> void:
		dim = is_dim; fsize = size; flat = true; focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var e := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]: add_theme_stylebox_override(s, e)
		mouse_entered.connect(func(): if is_inside_tree() and not disabled: grab_focus())
		focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
		set_label(t)
	func set_label(t: String) -> void:
		cap = t; text = ""
		var f := EqStrings.font("cap"); var sz := EqTheme.fs(fsize)
		custom_minimum_size = Vector2(f.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 44.0 + 30.0, maxf(sz * 1.5 + 6.0, EqTheme.PHONE_TAP if CbLayout.phone else CbLayout.tap()))
		queue_redraw()
	func _draw() -> void:
		var f := HoloTheme.font(600); var sz := EqTheme.fs(fsize)
		var lit := has_focus() or is_hovered()
		var tw := f.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var row := Rect2(0, size.y * 0.5 - (sz * 0.75 + 4.0), tw + 52.0, sz * 1.5 + 8.0)
		var sb := HoloTheme.box(Color(HoloTheme.TEAL, 0.16) if lit else Color(1, 1, 1, 0.0), Color(HoloTheme.TEAL, 0.9) if lit else Color(1, 1, 1, 0.0), 1, 8, 0)
		if primary:
			row.size.x = maxf(row.size.x, minf(size.x, 260.0))
			draw_style_box(HoloTheme.box(HoloTheme.TEAL.lightened(0.18) if is_hovered() else Color(HoloTheme.TEAL, 0.94), HoloTheme.TEAL_HI, 1, 8, 0), row)
			if has_focus(): draw_style_box(HoloTheme.box(Color(0, 0, 0, 0), HoloTheme.INK, 2, 10, 0), row.grow(3.0))
			EqTheme.ds(self, f, Vector2(20.0, row.position.y + row.size.y * 0.5 + sz * 0.34), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color("#04161A"))
			return
		draw_style_box(sb, row)
		if not dim or lit: draw_circle(Vector2(16, size.y * 0.5), 4.0 if not dim else 3.0, HoloTheme.TEAL_HI if lit else Color(HoloTheme.TEAL, 0.35))   # a quiet row has no lamp at rest
		var y := row.position.y + row.size.y * 0.5 + sz * 0.34
		EqTheme.ds(self, f, Vector2(32.0, y), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ((Color(HoloTheme.INK, 0.74) if CbLayout.phone else HoloTheme.MUTED) if dim else (HoloTheme.INK if lit else Color(HoloTheme.INK, 0.9 if CbLayout.phone else 0.86))))

## The balance-beam logo: a beam on a fulcrum with two pans. It rocks (damped), settles level and the lock lamp lights; it is kicked again every few seconds.
class Beam extends Control:
	var t := 0.0
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func angle() -> float:
		var c := fmod(t, 9.0)
		return 0.34 * exp(-c * 0.62) * cos(c * 4.2) if not CbSettings.reduced_motion else 0.0
	func _process(dt: float) -> void: t += dt; queue_redraw()
	func _draw() -> void:
		var a := angle()
		var c := Vector2(size.x * 0.5, size.y * 0.42)
		var armw := size.x * 0.46
		var base := PackedVector2Array([c + Vector2(0, 2), c + Vector2(-size.x * 0.12, size.y * 0.58), c + Vector2(size.x * 0.12, size.y * 0.58)])
		draw_colored_polygon(base, EqTheme.ENAMEL_HI); draw_polyline(PackedVector2Array([base[1], base[0], base[2]]), Color("#0B1413"), 2.0)
		draw_rect(Rect2(c.x - size.x * 0.2, c.y + size.y * 0.58 - 1, size.x * 0.4, 5), EqTheme.ENAMEL_HI)
		var d := Vector2(cos(a), sin(a)) * armw
		var l := c - d; var r := c + d
		draw_line(l, r, EqTheme.TEXT, 5.0)
		draw_circle(c, 6.5, EqTheme.TEXT); draw_circle(c, 3.0, EqTheme.ENAMEL_LO)
		var drop := size.y * 0.3
		for p in [l, r]:
			var pn: Vector2 = p + Vector2(0, drop)
			draw_line(p, pn + Vector2(-14, 0), EqTheme.DIM, 1.5); draw_line(p, pn + Vector2(14, 0), EqTheme.DIM, 1.5)
			draw_arc(pn + Vector2(0, -2), 16.0, 0.0, PI, 16, EqTheme.TEXT, 3.0)
		draw_circle(l + Vector2(-5, drop - 9), 6.0, EqTheme.species("N2").lightened(0.2)); draw_circle(l + Vector2(6, drop - 7), 4.0, EqTheme.species("H2"))
		draw_circle(r + Vector2(0, drop - 9), 6.0, EqTheme.species("NH3"))
		var lock := absf(a) < 0.015
		draw_circle(c + Vector2(0, -16), 4.0, EqTheme.TEAL if lock else EqTheme.TEAL.darkened(0.8))
		if lock: draw_circle(c + Vector2(0, -16), 9.0, Color(EqTheme.TEAL, 0.25))
