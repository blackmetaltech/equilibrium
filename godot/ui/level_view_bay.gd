class_name LevelViewBay
extends Control
## Hosts the level-local widget for the current level's `levelView()` (kind 'control' -> ControlPanel; later 'hazop', 'sop', ...). Docked where the instrument
## bay lives; when a level has a view this bay wins and the instrument bay hides. `refresh()` is called from main.game_on_changed (throttled ~8/s).
var app: CbApp
var kind := ""
var panel: Control
var _last_ms := 0
var _dirty := false
var _sig := ""
var _stub = null            ## QA / tests: a view dictionary used instead of the engine's
const OP_HEIGHTS := {}

## Phone (landscape): a board sheet is a drawer with three detents, so the plant stays in view and the sheet gets the room it needs. A handle column of two 63 px keys stands
## on the sheet's left edge: fold it away (only the keys stay; the whole hall shows) or take it tall (it runs down over the console to the bottom edge).
##   0 folded   1 open, above the console   2 tall, over the console
## The state is kept for the session (static): the next board opens the way the player left the last one.
const HANDLE_W := 63.0
const SHEET_TOP := 76.0   ## under the gear key (10 + 62 + 4)
static var sheet_state := 1
var _handle: VBoxContainer
var _fold_btn: Button
var _need_w := 0.0   ## the widest the open board's content asks for (known once the board has built its page)
var _tall_btn: Button
func sheet_on() -> bool:
	return app != null and CbLayout.phone and app.vw() > app.vs_h() and kind != "" and kind != "control" and kind != "pumps"
func folded() -> bool: return sheet_on() and sheet_state == 0

func _ensure_handle() -> void:
	if _handle != null and is_instance_valid(_handle): return
	_handle = VBoxContainer.new(); _handle.name = "SheetHandle"; _handle.add_theme_constant_override("separation", 6); _handle.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_handle)
	_fold_btn = EqTheme.key_button("", false, 22); _fold_btn.name = "SheetFold"; _fold_btn.custom_minimum_size = Vector2(HANDLE_W, HANDLE_W); _fold_btn.pressed.connect(func(): _set_sheet(0 if sheet_state != 0 else 1)); _handle.add_child(_fold_btn)
	_tall_btn = EqTheme.key_button("", false, 22); _tall_btn.name = "SheetTall"; _tall_btn.custom_minimum_size = Vector2(HANDLE_W, HANDLE_W); _tall_btn.pressed.connect(func(): _set_sheet(1 if sheet_state == 2 else 2)); _handle.add_child(_tall_btn)

func _set_sheet(st: int) -> void:
	sheet_state = st
	layout()
	if panel != null: panel.visible = _shown()
	_frame_world()

func _sync_handle() -> void:
	var on := sheet_on()
	if not on:
		if _handle != null and is_instance_valid(_handle): _handle.visible = false
		return
	_ensure_handle(); _handle.visible = true
	_fold_btn.text = "\u25C2" if sheet_state == 0 else "\u25B8"   # unfold / fold
	_fold_btn.tooltip_text = "Show the sheet" if sheet_state == 0 else "Fold the sheet away"
	_tall_btn.visible = sheet_state != 0; _tall_btn.text = "\u25BE" if sheet_state == 2 else "\u25B4"
	_tall_btn.tooltip_text = "Back to the short sheet" if sheet_state == 2 else "A taller sheet (over the console)"
	_handle.position = Vector2.ZERO

func build() -> void:
	name = "LevelViewBay"; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	layout()

func active() -> bool: return visible and kind != ""

func layout() -> void:
	if app == null: return
	if kind != "" and kind != "control": _hide_rack(true)
	var k := CbLayout.kind
	var tap := maxf(CbLayout.tap(), 44.0)
	var vw: float = app.vw(); var vh: float = app.vs_h()
	var portrait := vw < vh
	var top := 10.0 + tap + 8.0
	var board := kind != "" and kind != "control"
	var w := minf(vw - 20.0, 620.0 if k == "desktop" else (560.0 if k == "handheld" else (640.0 if not portrait else vw - 20.0)))
	if board: w = minf(vw - 20.0, (_board_w(vw) if GlassSkin.on() else 800.0) if not portrait else vw - 20.0)   # pass 2: a narrower panel keeps the hall in view; look 3: about a third of the window at any size (bug 5)
	var pumps := kind == "pumps"
	if pumps: w = minf(vw - 20.0, (700.0 if k == "desktop" else 500.0) if not portrait else vw - 20.0)   # F33: the pump-curve plotter; the pump house keeps the rest of the window
	var bottom_gap := (250.0 if not portrait else 230.0) - (90.0 if board else 0.0)
	if (kind == "control" or pumps) and app.chrome != null: bottom_gap = maxf(bottom_gap if not pumps else 0.0, app.chrome.console_height() + 14.0)   # never sit on the console: the DESIGN key and the Commission dial live in it
	var st_h := _place_station()
	if pumps and portrait: bottom_gap += st_h + 10.0   # a portrait phone: the local panel runs under the plotter
	var h := vh - top - bottom_gap
	var sheet := sheet_on()
	var total_w := w
	if sheet:   # the phone drawer: the handle column + a sheet of at most 600 px, from under the gear to the console (open) or to the bottom edge (tall)
		w = minf(vw - 20.0 - HANDLE_W - 8.0, maxf(600.0, _need_w))   # 600 px, or as wide as the page's content asks (the Career about 764, the planning board 700+) when the window has it
		top = SHEET_TOP
		var cons: float = app.chrome.console_height() if app.chrome != null else 130.0
		h = vh - top - (6.0 if sheet_state == 2 else cons + 6.0)
		total_w = HANDLE_W + 8.0 + w if sheet_state != 0 else HANDLE_W
	set_anchors_preset(Control.PRESET_TOP_RIGHT); grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var ec := float(app.plant_world.end_cover) if (board and not sheet and app.plant_world != null and not portrait) else 0.0   # bug 35: a docked result card has the right edge; the board stands left of it
	offset_right = -10.0 - ec; offset_left = -10.0 - ec - total_w; offset_top = top; offset_bottom = top + (h if not (sheet and sheet_state == 0) else HANDLE_W * 2.0 + 6.0)
	custom_minimum_size = Vector2(total_w, 0); size = Vector2(total_w, h if not (sheet and sheet_state == 0) else HANDLE_W * 2.0 + 6.0)
	_sync_handle()
	if not _cased(portrait): _sync_case(0.0)
	if sheet and panel is Ch9Board:
		(panel as Ch9Board).fit(w, h, false)   # 600 px is room for two columns (the rack beside the sequence); a board that cannot keep two columns reflows by its own width (the Career: under 900)
		panel.position = Vector2(HANDLE_W + 8.0, 0.0); panel.visible = sheet_state != 0
		return
	if panel is Ch9Board:
		(panel as Ch9Board).fit(w, h, portrait or w < 620.0)
	elif panel != null:
		panel.fit(h, w, portrait)
		panel.custom_minimum_size = Vector2(w, 0); panel.size = Vector2(w, 0)
		panel.position = Vector2.ZERO
		if kind == "control" and GlassSkin.on() and not portrait:   # pass 2 (manager review, ch8): the loop panel is as tall as its content, docked at the right edge, not a block down the window
			var ch := panel.get_combined_minimum_size().y
			if ch > 40.0 and ch < h: offset_bottom = top + ch; size = Vector2(w, ch)
		_sync_case(CASE_RIM if _cased(portrait) else 0.0)   # look 3: chapter 8's loop panel sits in a chart recorder's case (round it, so the panel keeps its room)

## Look 3 (bug 5): the board's width is about a third of the window: 660 px at 1920 (the planning board 768), 470 at 1280, so the plant keeps the rest.
func _board_w(vw: float) -> float:
	match kind:
		"gantt": return clampf(vw * 0.40, 560.0, 800.0)
		"career":   # the decision slip reflows when a Choose is armed in less than 644 px of content (career_stable_flow): the desk's rim is added to the old 660
			var m := BoardSkin.margins("desk")
			return 660.0 + float(m[0]) + float(m[2]) - 16.0
		"reconcile", "hazop": return clampf(vw * 0.345, 560.0, 660.0)   # the logsheet's columns and the HAZOP grid's five guide words need the paper
	return clampf(vw * 0.345, 470.0, 660.0)

const CASE_RIM := 10.0
var _case: BoardSkin.Case
var _case_on := false
func _cased(portrait: bool) -> bool: return kind == "control" and GlassSkin.on() and not portrait and not CbLayout.phone
## 1224: the loop panel finds its height a frame or two after it was laid out (the dials wrap, the trace takes the rest): the recorder's case follows it, it stood across the dials at its first height.
func _case_fits() -> void:
	if not _case_on or not (panel is ControlPanel) or not GlassSkin.on() or CbLayout.phone: return
	var ph := panel.size.y
	if ph > 40.0 and absf(size.y - ph) > 1.0: offset_bottom = offset_top + ph; size = Vector2(size.x, ph); _sync_case(CASE_RIM)
func _sync_case(rim: float) -> void:
	if rim <= 0.0:
		_case_on = false
		if _case != null and is_instance_valid(_case): _case.visible = false
		return
	if _case == null or not is_instance_valid(_case):
		_case = BoardSkin.Case.new(); add_child(_case); move_child(_case, 0)
	_case_on = true
	_case.rim = rim; _case.visible = panel == null or panel.visible; _case.position = Vector2(-rim, -rim); _case.size = size + Vector2(rim * 2.0, rim * 2.0); _case.queue_redraw()

## F33: L39's local panel of selectors at the bottom left, standing on the console; the camera frames the pump house above it. Returns its height (0 when there is none).
func _place_station() -> float:
	if kind != "pumps" or not (panel is HydBoard) or (panel as HydBoard).station == null or app.chrome == null: return 0.0
	var st: HydStation = (panel as HydBoard).station
	var ms := st.get_combined_minimum_size()
	var st_w := minf(ms.x, app.vw() - 24.0)
	var cb: float = app.chrome.console_height()
	st.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); st.grow_vertical = Control.GROW_DIRECTION_BEGIN
	st.offset_left = 12.0; st.offset_right = 12.0 + st_w; st.offset_bottom = -(cb + 8.0); st.offset_top = -(cb + 8.0) - ms.y
	if absf(float(app.chrome.extra_cover) - (ms.y + 8.0)) > 0.5: app.chrome.extra_cover = ms.y + 8.0; app.chrome.call_deferred("_notify_height")
	return ms.y

## A level change: the last level's panel (trace, dials, cards) is thrown away and rebuilt from the new engine view.
## The plant frames itself in the space the control desk leaves, so the desk never sits on the plant (once per level: the camera is not moved by opening panels).
func _frame_world() -> void:
	if app == null or app.world == null or not ("board_cover" in app.world): return
	if _obj() != null:   # look 3 round 2: the board stands in the frame; the camera frames it with the plant and does not move when the sheet comes out
		if absf(float(app.world.board_cover)) > 0.5: app.world.board_cover = 0.0
		return
	if sheet_on():   # the phone drawer: the plant is framed left of the open sheet; folded, it has the whole window
		var wc := 0.0 if sheet_state == 0 else size.x + 14.0
		if absf(float(app.world.board_cover) - wc) > 4.0:
			app.world.board_cover = wc
			if app.world.has_method("_apply"): app.world.call("_apply")
		return
	if kind != "control" and kind != "pumps": return
	var want: float = size.x + 14.0
	if absf(float(app.world.board_cover) - want) > 4.0:
		app.world.board_cover = want
		if app.world.has_method("_apply"): app.world.call("_apply")

func reset() -> void:
	engaged = false   # a new job opens on its plant and its board; the sheet waits on the board
	if slip_panel != null: slip_panel.queue_free(); slip_panel = null; _slip_sig = ""
	if app != null and app.world != null and "board_cover" in app.world and (kind == "control" or sheet_on()): app.world.board_cover = 0.0
	if app != null and app.chrome != null and float(app.chrome.extra_cover) > 0.0: app.chrome.extra_cover = 0.0; app.chrome.call_deferred("_notify_height")
	if not BuildKeeper.restarting: BuildKeeper.clear_log()
	_sig = ""; _need_w = 0.0
	if panel != null: panel.queue_free(); panel = null
	if _case != null and is_instance_valid(_case): _case.visible = false
	kind = ""; visible = false

func pin(d) -> void:
	_stub = d; _sig = ""; refresh(true)

func _query():
	if _stub != null: return _stub
	if not (app.b.init_data.get("queries", []) as Array).has("levelView"): return null
	return app.b.q("levelView")

func refresh(force := false) -> void:
	if app == null or not app.started or not is_inside_tree(): return
	var chrome_on: bool = app.chrome != null and app.chrome.visible
	if not chrome_on: visible = false; return
	var now := Time.get_ticks_msec()
	if not force and now - _last_ms < 120: _dirty = true; return
	_last_ms = now; _dirty = false
	var d = _query()
	_sync_slip(d)
	if not (d is Dictionary) or str(d.get("kind", "")) == "":
		kind = ""; visible = false; _hide_rack(false)
		if panel != null: panel.visible = false
		return
	var k := str(d.kind)
	if k != kind:
		if panel != null: panel.queue_free(); panel = null
		kind = k
		if k == "career": engaged = true   # the Career is worked month by month: its folder opens in hand; Back to the plant lays it on the desk
		match k:
			"control":
				var cp := ControlPanel.new(); cp.app_ref = app; panel = cp; add_child(cp)
				cp.dial_set.connect(_on_dial)
				cp.resized.connect(func(): _case_fits.call_deferred())
				layout()
			"hazop", "sop", "permit", "reconcile", "gantt", "career", "pumps":
				match k:
					"hazop": panel = Ch9Hazop.new()
					"sop", "permit": panel = Ch9Cards.new()
					"reconcile": panel = Ch9Recon.new()
					"career": var cb := CareerBoard.new(); cb.app_ref = app; panel = cb
					"pumps": panel = HydBoard.new()
					_: panel = Ch9Gantt.new()
				add_child(panel); (panel as Ch9Board).act.connect(_on_act)
				if panel is HydBoard and app.chrome != null:   # F33: the local panel of selectors stands at the foot of the pump house; a click on a pipe puts its selector in hand
					app.chrome.add_child((panel as HydBoard).station)
					if app.world != null and app.world.has_signal("deco_clicked") and not app.world.deco_clicked.is_connected(_on_deco): app.world.deco_clicked.connect(_on_deco)
				layout()
			_: kind = ""; visible = false; return
	if app.bay != null: app.bay.visible = false
	visible = true; panel.visible = _shown()
	_sync_handle()
	_hide_rack(kind != "control")
	_frame_world()
	if k == "pumps" and app.world != null and app.world.has_method("deco") and app.world.deco() != null and app.world.deco().hyd != null: app.world.deco().hyd.set_view(d)   # the pump house in the plant follows every pick
	var li1 = PaperStrings.q(app, "levelInfo")
	var sig := JSON.stringify(d) + "|" + (str(li1.get("phase", "")) if li1 is Dictionary else "")   # the phase locks the dials and shows Stop: a phase change is a redraw
	if sig == _sig: return
	_sig = sig
	if panel is Ch9Cards: (panel as Ch9Cards).ran = li1 is Dictionary and str(li1.get("phase", "design")) != "design"   # bug 31: a plan, not a finished plant, until the shift has run
	panel.set_view(d)
	_feed_obj(d, li1 is Dictionary and str(li1.get("phase", "design")) != "design")
	if sheet_on() and panel is Ch9Board:   # the page is built: if it asks for more width than the sheet has, the sheet widens (once) and the page is fitted again
		var nw: float = (panel as Ch9Board).body.get_combined_minimum_size().x + 28.0
		if absf(nw - _need_w) > 2.0: _need_w = nw; layout()
	if not (panel is Ch9Board): panel.reset_size()
	if panel is HydBoard: _place_station()

## F33: an incident level (its view carries `slip`) shows the three answers side by side once a commission has measured your fix: a green-bar slip under the instrument bay.
var slip_panel: CompareSlip
var _slip_sig := ""
func _sync_slip(d) -> void:
	var want: bool = d is Dictionary and str(d.get("kind", "")) == "" and d.get("slip") is Dictionary and (d.slip as Dictionary).get("fix") is Dictionary
	if not want:
		if slip_panel != null:
			slip_panel.queue_free(); slip_panel = null; _slip_sig = ""
			if app.world != null and "board_cover" in app.world and kind == "": app.world.board_cover = 0.0
		return
	var sig := JSON.stringify(d.slip)
	if slip_panel == null:
		slip_panel = CompareSlip.new(); slip_panel.name = "PlantSlip"; app.chrome.add_child(slip_panel)
	if sig != _slip_sig:
		_slip_sig = sig; slip_panel.build(d.slip)
		if app.world != null and "board_cover" in app.world:   # the plant frames itself left of the slip (once per new slip; a moved camera stays where the player put it)
			app.world.board_cover = slip_panel.get_combined_minimum_size().x + 14.0
			if app.world.has_method("reframe_if_untouched"): app.world.call_deferred("reframe_if_untouched")
	_place_slip()

func _place_slip() -> void:
	if slip_panel == null or app == null: return
	var tap := maxf(CbLayout.tap(), 44.0)
	var top := 10.0 + tap + 8.0
	if app.bay != null and app.bay.visible: top = app.bay.offset_bottom + 8.0
	var w := clampf(slip_panel.get_combined_minimum_size().x, 300.0, app.vw() - 20.0)
	slip_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT); slip_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	slip_panel.offset_right = -10.0; slip_panel.offset_left = -10.0 - w; slip_panel.offset_top = top; slip_panel.offset_bottom = top + slip_panel.get_combined_minimum_size().y

var _rack_hidden := false
## Board levels (HAZOP, SOP, permit, reconcile, planning, CAREER) have no plant to build: the parts rack goes away while they are on, and returns after.
func _hide_rack(on: bool) -> void:
	if app == null or app.chrome == null: return
	var c = app.chrome
	if on:
		var was: bool = c.rack_hold
		c.rack_open = false; c.rack_hold = true   # F33: held, so a later console layout() does not bring the tray back over the pump house
		if c.rack_wrap != null: c.rack_wrap.visible = false
		if c.parts_btn != null: c.parts_btn.visible = false
		if c._rack_float != null: c._rack_float.visible = false
		_rack_hidden = true
		if not was: c.layout()
	elif _rack_hidden:
		_rack_hidden = false; c.rack_hold = false
		if c.rack_wrap != null: c.rack_wrap.visible = true   # (the phone drawer keeps its own visibility; the desktop dock is placed again by layout)
		c.layout()

func _on_act(name: String, args: Array) -> void:
	var r: Dictionary = app.b.act("levelAct", [name] + args)
	if not bool(r.get("ok", false)) and r.has("message"): app.toast(str(r.get("message", "")), "warn")
	elif bool(r.get("ok", false)): BuildKeeper.note_act(name, args)
	refresh(true)

func _on_deco(what: String) -> void:
	if panel is HydBoard and visible: (panel as HydBoard).take(what)

func _on_dial(key: String, value: float) -> void:
	var li0 = PaperStrings.q(app, "levelInfo")
	var was := str(li0.get("phase", "design")) if li0 is Dictionary else "design"
	var r: Dictionary = app.b.act("levelAct", ["setDial", key, value])
	if bool(r.get("ok", false)): BuildKeeper.note_act("setDial", [key, value])
	else: _sig = ""   # refused: the knob goes back to the engine's value
	if not bool(r.get("ok", false)) and r.has("message"): app.toast(str(r.get("message", "")), "warn")
	elif was != "design" and app.chrome != null: app.chrome.intercom.say("MARA", PaperStrings.t("IC_DIAL_RESET"), "info")   # a dial edit clears the run: say so, never silently
	refresh(true)

var _hid_for_card := false
func _process(_dt: float) -> void:
	var eu = app.get("end_ui") if app != null else null
	var up: bool = eu != null and is_instance_valid(eu) and (eu as Node).is_inside_tree()   # pass 2 (bug 35, L38 result): the docked result card covered half the board; the board waits behind it
	if panel != null and is_instance_valid(panel):
		if up and panel.visible: panel.visible = false; _hid_for_card = true
		elif not up and _hid_for_card: _hid_for_card = false; panel.visible = _shown()
		elif not up and panel.visible != _shown(): panel.visible = _shown()   # the board came to stand in the hall after the sheet was built
	_sync_sheet_key(up)
	if _case != null and is_instance_valid(_case) and _case_on and panel != null and is_instance_valid(panel) and _case.visible != panel.visible: _case.visible = panel.visible   # the recorder's case goes with its sheet
	if _handle != null and is_instance_valid(_handle) and _handle.visible == up and sheet_on(): _handle.visible = not up   # the result card is up: the drawer keys wait behind it
	if _dirty: refresh()

# ---- look 3 round 2: the sheet on its board in the hall ------------------------------------------------------------------------------------------
## With the worksheet standing in the hall (look2/board_object.gd), the 2D sheet is in the player's hands only while they work on it: "Open the sheet"
## slides it in over the board's side of the window; "Back to the plant" puts it back on the board. A new job opens with the sheet on its board.
static var engaged := false
var _sheet_key: Button
var _obj_id := 0

func _obj() -> BoardObject:
	if app == null or kind == "" or kind == "pumps" or sheet_on(): return null
	var l2 = app.get("look2")
	if l2 == null or not is_instance_valid(l2): return null
	var g = l2.get("gen")
	if g == null or not is_instance_valid(g) or not (g as Node).is_inside_tree(): return null
	var b = g.get("_board")
	if b == null or not b.obj_on(): return null
	return b.obj

func at_rest() -> bool: return not engaged and _obj() != null
func _shown() -> bool: return not folded() and not at_rest()

## Open the sheet (true) or put it back on its board (false).
func engage(on: bool) -> void:
	engaged = on
	if panel != null and is_instance_valid(panel) and not _hid_for_card: panel.visible = _shown()
	if on: layout(); _sig = ""; refresh(true)   # the sheet is fitted again now it is in view (a hidden panel measured its body at no height)
	_sync_sheet_key(false)

func li0_ran() -> bool:
	var li = PaperStrings.q(app, "levelInfo")
	return li is Dictionary and str(li.get("phase", "design")) != "design"

## The board's own page follows the same view as the sheet (fed again when the board is rebuilt).
func _feed_obj(d, ran: bool) -> void:
	var o := _obj()
	if o == null or not (d is Dictionary): return
	_obj_id = o.get_instance_id()
	o.set_view(d, ran)

func _sync_sheet_key(card_up: bool) -> void:
	var o := _obj()
	var want := o != null and visible and not card_up
	if not want:
		if _sheet_key != null and is_instance_valid(_sheet_key): _sheet_key.visible = false
		return
	if o.get_instance_id() != _obj_id and _stub == null:
		var d = _query()
		if d is Dictionary: _feed_obj(d, li0_ran())
	if _sheet_key == null or not is_instance_valid(_sheet_key):
		_sheet_key = HoloTheme.button("", "", 18) if GlassSkin.on() and not CbLayout.phone else EqTheme.key_button("", true, 16); _sheet_key.name = "SheetKey"; _sheet_key.set_meta("no_glass", true); add_child(_sheet_key)
		if GlassSkin.on() and not CbLayout.phone: _sheet_key.add_theme_stylebox_override("normal", HoloTheme.box(Color(HoloTheme.GLASS, 0.82), Color(1, 1, 1, 0.22), 1, 9, 10))   # putting the sheet away is a side road: dark glass, not a teal key beside the sheet's own
		_sheet_key.pressed.connect(func(): engage(not engaged))
	_sheet_key.visible = true
	var t := "Back to the plant" if engaged else "Open the sheet"
	if _sheet_key.text != t: _sheet_key.text = t; _sheet_key.tooltip_text = "Put the sheet back on its board in the hall" if engaged else "Take the sheet off its board to work on it"
	var ks := _sheet_key.get_combined_minimum_size()
	_sheet_key.size = ks
	_sheet_key.position = Vector2(-ks.x - 8.0, 0.0) if engaged else Vector2(size.x - ks.x, 0.0)
