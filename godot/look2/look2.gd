class_name Look2
extends Node
## LOOK2 phase A glue (docs/LOOK2.md). For the slice level (L00 Night Shift) the old plant view and console are hidden and two new layers take over:
## LabWorld (look2/lab_world.gd: the process hall, the loop, the plant outside) and HoloHud (look2/holo_hud.gd: anchored readouts, the equilibrium
## diagram, the cooler dial, the coach line, the clock, the end card). The engine, the level and its actions are unchanged: this file only routes the
## snapshot to the new layers. CB_LOOK2=0 turns the slice off (the 0.9 look comes back). Quality tier: CB_QUALITY=ultra|high|compat, else auto.
var _rack_off := false   ## 0.12: the parts rack is hidden while the hall shows
const GEN_LEVELS := ["L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10", "L11", "L12", "L13", "L15", "L16", "L17", "L18", "L19", "L20", "L21", "L22", "L23", "L24", "L25", "L26", "L27", "L28", "L29", "L30", "L31", "L32", "L33", "L34", "L35", "L36", "L37", "L38", "L39", "CAREER"]   ## D-B4 + D-C2 (chapter 1): build levels: drafting table (the classic build view) + the player's plant generated in the hall (gen_world.gd)
## 0.14 (D-14-1): the board levels (control rigs, operations, hydraulics, the Career) have no engine plant to draw; their plant stands in the hall from the start
## (gen_world.gd builds it from DisplayScene.UNITS, the subject props from hall_boards.gd) and the worksheet stays over it. B flips to the classic board.
const BOARD_LEVELS := ["L29", "L30", "L31", "L32", "L33", "L34", "L35", "L36", "L37", "L38", "L39", "CAREER"]
const LEVELS := ["L00", "L14"]   ## L00 Night Shift (the process hall), L14 The Brown Gas (the private lab, look2/flask_lab.gd)
var app
var lab   ## LabWorld (L00) or FlaskLab (L14): the same contract (setup, set_snapshot, anchor_screen, anchor_size, set_camera, key, cam, picked, control_changed)
var hud: HoloHud
var on := false
var tier := ""
var level := ""
var _entries := -1   ## app.level_entries at the last sync: a change is a job entered again (Retry, Works map)
var ids := {}   ## role -> engine unit id (found by type in the plant query)
var gen: GenWorld          ## the chapter 3 plant in the hall (gen mode keeps the classic chrome)
var gen_level := ""
var gen_flip := false      ## B: look at the other view (the drafting table after commissioning, or the hall while drafting)
var _banner: CanvasLayer
var pad_i := 0             ## the world control under the pad cursor
var pad_cam := 0
var _padl: CanvasLayer
var _pad_ring: Control
var _pad_lbl: Label
var _banner_lbl: Label

const ROLE_OF_TYPE := {"feed": "feed", "mixer": "mixer", "compressor": "compressor", "heater": "heater", "cooler": "cooler", "eq_reactor": "converter",
	"nh3_sep": "separator", "splitter": "splitter", "valve": "valve", "flare": "flare", "product": "product", "interlock": "interlock",
	"lab_flask": "flask", "vent": "vent"}

static func enabled() -> bool: return OS.get_environment("CB_LOOK2") != "0"

## The tier: ultra on a Forward+ discrete GPU, high on the Mobile renderer (or forced), compat on integrated GPUs and the OpenGL compatibility renderer.
static func auto_tier() -> String:
	var forced := OS.get_environment("CB_QUALITY")
	if forced in ["ultra", "high", "compat"]: return forced
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	var rd := RenderingServer.get_rendering_device()
	if rd == null: return "compat"
	if method == "mobile": return "high"
	var dev := RenderingServer.get_video_adapter_type()
	return "ultra" if dev == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else "compat"   # measured: a 2-CU Radeon iGPU runs high at 76 ms, compat at 28 ms (1280x800)

## Called from main.gd after every engine change. Builds or tears down the slice as the level changes.
## Owner review (11-23): the first screen is the new look. The title shows the night plant hall with the camera drifting; it goes when a level starts.
var title_world: LabWorld
func title_backdrop(show: bool) -> void:
	if show and title_world == null and enabled() and app.plant_world != null:
		title_world = LabWorld.new(); title_world.app = app; title_world.name = "TitleWorld"; app.plant_world.get_parent().add_child(title_world)
		title_world.set_quality(auto_tier()); title_world.set_camera("wide"); title_world.drift = 0.035
		app.plant_world.visible = false; app.plant_world.hold_back(); if _parked.is_empty(): _park_env(true)
		title_world.make_current()
	elif not show and title_world != null:
		title_world.queue_free(); title_world = null
		if not on and gen == null:
			if not _parked.is_empty(): _park_env(false)
			app.plant_world.visible = true; app.plant_world.release()
			if app.plant_world.cam != null: app.plant_world.cam.make_current()

func sync() -> void:
	if title_world != null and app != null and app.started: title_backdrop(false)
	if get_parent() != null and get_index() != get_parent().get_child_count() - 1 and (on or gen != null): get_parent().move_child.call_deferred(self, -1)   # first to see a pad button (see _input)
	var lid := str(app.b.g.get("level", "")) if app != null and app.b != null and app.started else ""
	var gen_want: bool = enabled() and (lid in GEN_LEVELS or lid.begins_with("LIB_")) and app.chrome != null   # 11-29: the Chemical library stages are build levels in the hall too
	if gen != null and (not gen_want or lid != gen_level): _gen_off()
	if gen_want: _gen_sync(lid)
	var want: bool = enabled() and lid in LEVELS and app.chrome != null and app.chrome_shown()
	if on and want and lid != level: _set_on(false)   # Next from L00 to L14: a different world
	if want != on: _set_on(want)
	if not on: return
	app.chrome.visible = false   # the shell re-shows the console after a dialog; the slice keeps it hidden
	app.plant_world.hold_back()
	if not Notebook.started.get(lid, false): Notebook.started[lid] = true; Notebook.close(app)   # the slice's brief replaces the paper notebook (L14 opens it at tick 0)
	if lab.cam != null and not lab.cam.current: lab.cam.make_current()   # the plant camera takes the view back on some refreshes
	_hide_paper(true)
	var p = app.b.q("plant")
	if p is Dictionary and ids.is_empty():
		for u in p.get("units", []):
			var r: String = ROLE_OF_TYPE.get(str(u.get("type", "")), "")
			if r == "feed" and ids.has("feed"): r = "argon"   # L14: the second feed bank is the argon
			if r != "" and not ids.has(r): ids[r] = str(u.get("id", ""))
		lab.setup(ids); hud.setup(ids)
	if _entries != app.level_entries:
		if _entries >= 0 and hud._fl != null: hud._fl.setup()   # bug 177: nothing of the earlier run or call survives into the new job
		_entries = app.level_entries
	lab.set_snapshot(app.b.g)
	hud.refresh()

func _set_on(v: bool) -> void:
	on = v
	if v:
		tier = auto_tier()
		print("LOOK2 on: tier=%s method=%s adapter=%s" % [tier, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
		ids = {}
		level = str(app.b.g.get("level", ""))
		lab = (FlaskLab.new() if level == "L14" else LabWorld.new()); lab.app = app; lab.name = "LabWorld"; app.plant_world.get_parent().add_child(lab); lab.set_quality(tier)
		hud = HoloHud.new(); hud.app = app; hud.lab = lab; hud.name = "HoloHud"; app.chrome.get_parent().add_child(hud); hud.build()
		app.plant_world.hold_back()
		_park_env(true)
		app.chrome.visible = false
		lab.make_current()
	else:
		if lab != null: lab.queue_free(); lab = null
		if hud != null: hud.queue_free(); hud = null
		ids = {}
		_park_env(false)
		app.get_viewport().scaling_3d_scale = 1.0; app.get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		app.get_viewport().msaa_3d = Viewport.MSAA_DISABLED; app.get_viewport().use_taa = false; app.get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		if app.plant_world != null: app.plant_world.release(); app.plant_world.cam.make_current()
		if app.chrome != null and app.chrome_shown(): app.chrome.visible = true
		_hide_paper(false)

## D-B4 gen mode: the chrome and the classic build stay; the hall shows the player's plant once it is commissioned (or on B).
func _gen_sync(lid: String) -> void:
	if gen == null:
		tier = auto_tier(); gen_level = lid; gen_flip = false
		gen = GenWorld.new(); gen.app = app; gen.name = "GenWorld"; app.plant_world.get_parent().add_child(gen); gen.set_quality(tier); gen.setup({})
		_banner = CanvasLayer.new(); _banner.layer = 5; app.add_child(_banner)
		_banner_lbl = HoloTheme.label("", 16, HoloTheme.INK, 600); _banner_lbl.position = Vector2(400, 10); _banner.add_child(_banner_lbl)
		var bsb := StyleBoxFlat.new(); bsb.bg_color = Color(0.04, 0.05, 0.06, 0.8); bsb.set_corner_radius_all(4); bsb.content_margin_left = 10; bsb.content_margin_right = 10; bsb.content_margin_top = 4; bsb.content_margin_bottom = 4
		_banner_lbl.add_theme_stylebox_override("normal", bsb)   # 0.13 (Sigrid): a smoked plate under the hint, so sparks and lamps in the hall do not dot the text
		print("LOOK2 gen on: %s tier=%s" % [lid, tier])
	var li = app.b.q("levelInfo")
	var phase := str(li.get("phase", "design")) if li is Dictionary else "design"
	var board: bool = lid in BOARD_LEVELS
	if board: gen_flip = false
	var show := (phase != "design") != gen_flip if not board else not gen_flip
	var g: Dictionary = app.b.g.duplicate(); g["phase"] = phase
	if show: gen.set_snapshot(g)   # 0.14: the hall is rebuilt only while it shows; every edit on the drafting table rebuilt the hidden hall (fix10_flow: 772 s, 768 placements on L26)
	if show != _rack_off and app.chrome != null:   # 0.12 (Sigrid): the parts rack is a drafting-table tool; it covered the plant in the hall
		_rack_off = show; app.chrome.hall_hold = show; app.chrome.layout()
	if show and not _hall_shown and app.plant_world != null and str(app.plant_world.selected_id) != "": app.plant_world.selected_id = ""   # bug 27: a part picked on the drafting table kept its big name tag floating over the hall
	if show and not _hall_shown:   # bug 55: the unit plates opened on the drafting table do not carry into the hall; a pinned plate stays (the player asked for it)
		for k in Faceplate.plates.keys().duplicate():
			var fpl = Faceplate.plates.get(k)
			if fpl != null and is_instance_valid(fpl) and not (fpl as Faceplate).pinned: (fpl as Faceplate).close()
	_hall_shown = show
	if show:
		gen.visible = true; app.plant_world.visible = false; app.plant_world.hold_back()
		if _parked.is_empty(): _park_env(true)
		_gen_env(true)   # after the table's is parked: the hall's own environment is the world's again
		gen.make_current()
		var built: bool = gen.anchors.size() > 0   # playtest: a drawn plant that is not commissioned yet is not "nothing built"
		_b_state = "board" if board else ("hall" if phase != "design" else ("ready" if built else "empty"))
	else:
		gen.visible = false; app.plant_world.visible = true; app.plant_world.release()
		_gen_env(false)
		if not _parked.is_empty(): _park_env(false)
		else: _reapply_table_env()
		if app.plant_world.cam != null: app.plant_world.cam.make_current()
		_b_state = "classic" if board else "table"
		if not board:   # pass 2: the plant still to build, as a blueprint on the holo-table
			var bp = app.b.q("blueprint")
			HoloTable.blueprint(app.plant_world, bp if bp is Array else [])
	_banner_refresh()
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _banner_lbl.add_theme_constant_override("outline_size", 6)

## 0.13: the banner over the hall: short and plain, and it says what the camera does (LabWorld: right or middle drag orbits, the wheel zooms; pad: right stick orbits, LT/RT zoom).
var _b_state := ""
var _hall_shown := false
## `touch`: a phone has no B key and no mouse: the plate names the view only (the flip is the Hall / Table key under the gear) and the camera is one finger and a pinch.
static func banner_text(state: String, pad: bool, touch := false) -> String:
	var flip := "X" if pad else "B"
	if touch and not pad:
		match state:
			"hall": return "Your plant in the hall\n%s" % _orbit_hint(pad, touch)
			"ready": return "Your plant, not commissioned yet\n%s" % _orbit_hint(pad, touch)
			"empty": return "The hall, nothing built yet\n%s" % _orbit_hint(pad, touch)
			"board": return _orbit_hint(pad, touch)
			"classic": return "Classic view"
		return "Drafting table"
	match state:
		"hall": return "Your plant in the hall  ·  %s: drafting table\n%s" % [flip, _orbit_hint(pad, touch)]
		"ready": return "Your plant, not commissioned yet  ·  %s: drafting table\n%s" % [flip, _orbit_hint(pad, touch)]
		"empty": return "The hall, nothing built yet  ·  %s: drafting table\n%s" % [flip, _orbit_hint(pad, touch)]
		"board": return _orbit_hint(pad, touch)   # pass 2: no classic view on the player's path (CLASSIC=1 is the developer switch)
		"classic": return "Classic view  ·  %s: the hall" % ("R3" if pad else "B")
	return "Drafting table  ·  %s: the hall" % ("R3" if pad else "B")
static func _orbit_hint(pad: bool, touch := false) -> String:
	if touch and not pad: return "Drag: orbit  ·  pinch: zoom"
	return "Right stick: orbit  ·  LT / RT: zoom" if pad else "Right-drag: orbit  ·  wheel: zoom"
func _banner_refresh() -> void:
	if _banner_lbl == null: return
	var t := banner_text(_b_state, CbKit.pad_mode, CbLayout.touch)
	if _banner_lbl.text != t: _banner_lbl.text = t
	_banner_place()

## The plate sits top left on a desktop. On a phone it sits between the notebook chip and the gear, clear of the camera hole, and is only a label (it would sit over units
## the player taps); the flip is its own 48 dp key under the gear (there is no B key on a phone).
var _flip_btn: Button
static var _hint_until := -1   ## phone: when the one-time camera hint goes (msec); -1 = not shown yet this session
func _banner_place() -> void:
	if _banner_lbl == null: return
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if CbLayout.phone:
		# phone pass 3: the camera hint is shown once (the first few seconds of the first hall or table of the session), then it is gone; it sits under the top row, centred
		_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_banner_lbl.custom_minimum_size.y = 0.0
		_banner_lbl.reset_size()
		_banner_lbl.position = Vector2(app.inset.x + (app.vw() - _banner_lbl.size.x) * 0.5, app.inset.y + 10.0 + EqTheme.PHONE_TAP + 12.0)
		if _hint_until < 0 and _banner_lbl.text.contains("Drag"): _hint_until = Time.get_ticks_msec() + 5000
		var no_modal: bool = app.modal() == null
		_banner_lbl.visible = _hint_until > 0 and Time.get_ticks_msec() < _hint_until and not OS.has_environment("CB_HINT_OFF") and no_modal
		if _flip_btn == null:
			_flip_btn = EqTheme.key_button("", false, 19); _flip_btn.name = "HallKey"; _flip_btn.custom_minimum_size = Vector2(EqTheme.PHONE_TAP + 20.0, EqTheme.PHONE_TAP)
			for st in ["normal", "hover", "pressed", "focus"]: _flip_btn.add_theme_stylebox_override(st, PhoneHud.glass_sb(10.0, 0.86 if st != "pressed" else 0.95))   # phone pass 3: the same glass as the rest of the top row
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: _flip_btn.add_theme_color_override(c, EqTheme.TEXT)
			_flip_btn.pressed.connect(func(): if not (gen_level in BOARD_LEVELS): gen_flip = not gen_flip; sync())
			_banner.add_child(_flip_btn)
		_flip_btn.visible = not (gen_level in BOARD_LEVELS) and app.modal() == null   # (a key over the notebook, the predict dialog or the keypad: it sat above every modal)
		_flip_btn.text = "Table" if _hall_shown else "Hall"
		_flip_btn.size = _flip_btn.get_combined_minimum_size().max(Vector2(EqTheme.PHONE_TAP + 20.0, EqTheme.PHONE_TAP))
		_flip_btn.position = Vector2(app.inset.x + app.vw() - EqTheme.PHONE_TAP - 10.0 - 8.0 - _flip_btn.size.x, app.inset.y + 10.0)   # phone pass 3: in the top row, left of the gear
	else:
		_banner_lbl.position = Vector2(400, 10)
		var card_up: bool = app.end_ui != null and is_instance_valid(app.end_ui) and not (app.end_ui as Node).is_queued_for_deletion()
		_banner_lbl.visible = not PrimerCard.is_open() and not card_up   # a concept card is open: the plate would peek out above its edge; a finished run's card is up: the camera hint is not for that moment (back when it closes)
		if _flip_btn != null: _flip_btn.visible = false

func _hint_off() -> void:
	if app != null and app.pad != null and app.pad.hint != null and gen != null and gen.visible: app.pad.hint.visible = false

func _gen_off() -> void:
	if _rack_off and app.chrome != null: _rack_off = false; app.chrome.hall_hold = false; app.chrome.layout()   # leaving the hall gives the rack back
	if gen != null: gen.queue_free(); gen = null
	if _banner != null: _banner.queue_free(); _banner = null
	gen_level = ""
	if not _parked.is_empty(): _park_env(false)
	if app.plant_world != null:
		app.plant_world.visible = true; app.plant_world.release()
		if app.plant_world.cam != null: app.plant_world.cam.make_current()
	app.get_viewport().scaling_3d_scale = 1.0; app.get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	app.get_viewport().msaa_3d = Viewport.MSAA_DISABLED; app.get_viewport().use_taa = false; app.get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED

## Phase B: the pad works the world's own controls. D-pad left/right picks a control (a ring marks it), up/down turns a wheel, A presses a lever,
## valve or clamp (or opens the keypad for the Call box), LB/RB step the camera presets, X flips the drafting table and the hall (gen) or the x-ray (L00).
## Sticks and triggers move the camera (LabWorld._cam_step). Called from main._input before the shell's pad handling sees the button.
## The controls the D-pad walks: the world's own, then (a lab with a speed bar) the speed control.
func pad_list(w) -> Array:
	var ctl: Array = w.pad_controls()
	if w == lab and not (w is FlaskLab) and hud != null and not hud._speed_btns.is_empty() and not ctl.is_empty(): ctl = ctl + [["speed", "Speed"]]
	return ctl

## The speed control (bug 141: the pad had no way to 4x/16x): up/down step 1x, 4x, 16x; A pauses and resumes.
func _pad_speed(btn: int) -> bool:
	var sp: Array = hud.SPEEDS
	var at: int = clampi(int(app.speed), 0, sp.size() - 1)   # app.speed is the index into SPEEDS
	match btn:
		JOY_BUTTON_DPAD_UP: hud.choose_speed(mini(at + 1, sp.size() - 1)); return true
		JOY_BUTTON_DPAD_DOWN: hud.choose_speed(maxi(at - 1, 1)); return true
		JOY_BUTTON_A: hud._on_play(); return true
	return false

func pad(e: InputEventJoypadButton) -> bool:
	if not e.pressed or app.modal() != null: return false
	if on and hud != null and ((hud._brief != null and hud._brief.shown and not hud._brief_done) or (hud._end != null and hud._end.shown)): return false   # the brief's Begin and the end card's buttons keep the pad (focus + A)
	var w = null
	if gen != null: w = gen if gen.visible else null
	elif on: w = lab
	# D-C2: the drafting table uses X (turn a part), so the hall flip is R3; X also flips back while the hall hides the table
	if gen != null and not (gen_level in BOARD_LEVELS) and (e.button_index == JOY_BUTTON_RIGHT_STICK or (e.button_index == JOY_BUTTON_X and gen.visible)): gen_flip = not gen_flip; sync(); return true
	if w == null: return false
	var cams: Array = w.pad_cams()
	match e.button_index:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			pad_cam = posmod(pad_cam + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), cams.size()); w.set_camera(cams[pad_cam]); return true
		JOY_BUTTON_X:
			if w.has_method("set_xray") and level == "L00": w.set_xray(not w.xray); return true
			return false
	var ctl: Array = pad_list(w)
	if ctl.is_empty(): return false
	pad_i = clampi(pad_i, 0, ctl.size() - 1)
	var id: String = ctl[pad_i][0]
	if id == "speed" and e.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]: return _pad_speed(e.button_index)
	match e.button_index:
		JOY_BUTTON_DPAD_LEFT: pad_i = posmod(pad_i - 1, ctl.size()); return true
		JOY_BUTTON_DPAD_RIGHT: pad_i = posmod(pad_i + 1, ctl.size()); return true
		JOY_BUTTON_DPAD_UP: w.pad_turn(id, 1); return true
		JOY_BUTTON_DPAD_DOWN: w.pad_turn(id, -1); return true
		JOY_BUTTON_A:
			if id == "call" and hud != null and hud.get("_fl") != null:
				var fl = hud._fl
				Knob.keypad(app, "CALL KP", "bar", "", 0.0, 100000.0, func(v: float): fl.call_kp(v), false, false); return true
			if id in ["lever", "argon_valve", "clamp"]: w.press_control(id); return true
			if w.pad_pickable(id): w.press_control(id); return true
	return false

## Look2 keeps itself the app's last child while a new-look world is up, so it sees a pad button before the shell's pad node (Godot runs _input from
## the last child back): LB/RB would otherwise switch the hidden console's drawers.
func _input(e: InputEvent) -> void:
	if not (e is InputEventJoypadButton) or app == null or not CbPad.enabled or not app.started: return
	if (e as InputEventJoypadButton).button_index == JOY_BUTTON_A and app.chrome != null and app.chrome.annunciator.unacked() > 0: return   # A acknowledges first
	if pad(e as InputEventJoypadButton): get_viewport().set_input_as_handled()

func _pad_draw() -> void:
	var w = (gen if gen != null and gen.visible else null) if gen != null else (lab if on else null)
	var hover := ""
	if w != null and not CbKit.pad_mode and app.modal() == null:   # playtest: point at a world control and the ring and its name line appear
		var hp: String = w.pick_control(app.get_viewport().get_mouse_position())
		for c in w.pad_controls(): if str(c[0]) == hp: hover = hp
		if hover == "" and w.get("_wdrag") != null and str(w._wdrag) != "": hover = "wheel_v" if str(w._wdrag) == "V" else "wheel_t"
	var show: bool = w != null and (CbKit.pad_mode or hover != "") and app.modal() == null and not (w.pad_controls() as Array).is_empty()
	if show and hud != null and is_instance_valid(hud) and hud.has_method("_quiet") and hud._quiet(): show = false   # the brief is up: nothing else asks to be read
	if show and _padl == null:
		_padl = CanvasLayer.new(); _padl.layer = 6; app.add_child(_padl)
		_pad_ring = PadRing.new(); _pad_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; _padl.add_child(_pad_ring)
		_pad_lbl = HoloTheme.label("", 18, HoloTheme.INK, 600); _pad_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); _pad_lbl.add_theme_constant_override("outline_size", 6); var plate := StyleBoxFlat.new(); plate.bg_color = Color(0.02, 0.06, 0.07, 0.82); plate.set_corner_radius_all(6); plate.content_margin_left = 10; plate.content_margin_right = 10; plate.content_margin_top = 4; plate.content_margin_bottom = 4; _pad_lbl.add_theme_stylebox_override("normal", plate);   # playtest: readable on the bright lab floor
		_padl.add_child(_pad_lbl)
	if _padl == null: return
	_padl.visible = show
	if not show: return
	var ctl: Array = pad_list(w); pad_i = clampi(pad_i, 0, ctl.size() - 1)
	if hover != "":
		for i in ctl.size(): if str(ctl[i][0]) == hover: pad_i = i
	var id: String = ctl[pad_i][0]
	var p: Vector2 = w.anchor_screen("flask" if id == "call" else id)
	_pad_ring.visible = p.x > -9000.0; _pad_ring.position = p - Vector2(28, 28)
	var vr: Rect2 = app.get_viewport().get_visible_rect()
	var val: String = ("now %s  (up/down: speed, A: pause)" % ("paused" if int(app.speed) == 0 else "%dx" % hud.SPEEDS[clampi(int(app.speed), 0, 3)])) if id == "speed" else w.pad_value(id)
	if not CbKit.pad_mode: val = val.replace("press A to open", "click to open")   # a mouse has no A
	_pad_lbl.text = "%s: %s" % [ctl[pad_i][1], val]
	var lp := (p + Vector2(36, -16)) if p.x > -9000.0 else Vector2(vr.size.x * 0.5 - _pad_lbl.size.x * 0.5, 80.0)   # beside the ring, above the HUD
	var fit := func(q: Vector2) -> Vector2: return Vector2(clampf(q.x, 16.0, maxf(16.0, vr.size.x - _pad_lbl.size.x - 16.0)), clampf(q.y, 16.0, vr.size.y - 40.0))
	var pos: Vector2 = fit.call(lp)
	if p.x > -9000.0:   # playtest: the name line must not sit on a HUD card (the Call box); try right, left, above, below the ring
		var cards: Array = _hud_rects()
		for q in [lp, p + Vector2(-36.0 - _pad_lbl.size.x, -16), p + Vector2(-_pad_lbl.size.x * 0.5, -64), p + Vector2(-_pad_lbl.size.x * 0.5, 40)]:
			var c: Vector2 = fit.call(q); var r := Rect2(c, _pad_lbl.size); var hit := false
			for hr in cards: if (hr as Rect2).intersects(r): hit = true; break
			if not hit: pos = c; break
	_pad_lbl.position = pos

func _hud_rects() -> Array:
	var out := []
	if hud == null: return out
	for c in hud.get_children():
		if not (c is Control) or not (c as Control).visible or (c as Control).size.x <= 40.0: continue
		var r := (c as Control).get_global_rect(); var vs: Vector2 = app.get_viewport().get_visible_rect().size
		if r.size.x > vs.x * 0.8 and r.size.y > vs.y * 0.8: continue   # full-screen layers (the leader lines) are not cards
		out.append(r)
	return out

class PadRing extends Control:
	func _init() -> void: custom_minimum_size = Vector2(56, 56); size = Vector2(56, 56)
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.004
		draw_arc(Vector2(28, 28), 22.0 + sin(t) * 2.0, 0.0, TAU, 40, Color(1.0, 0.82, 0.3, 0.95), 3.0, true)

## The 0.9 paper layers that live on the app root (the notebook tab, the faceplate hub, the stream tag) are hidden while the slice is on.
const PAPER := ["NotebookWatch", "PaperHub", "StreamTag"]
func _hide_paper(h: bool) -> void:
	for n in PAPER:
		var c = app.root.get_node_or_null(n)
		if c is CanvasItem: (c as CanvasItem).visible = not h
	var slot = app.get("hud_top_left") if "hud_top_left" in app else app.root.find_child("hud_top_left", true, false)
	if slot is CanvasItem: (slot as CanvasItem).visible = not h
	for c in app.root.get_children():   # the notebook tab sits on the root when no slot exists
		if c is Notebook.Tab: (c as CanvasItem).visible = not h

func relayout() -> void:
	if on and hud != null: hud.layout()

## Toasts and coach lines go to the HUD while the slice is on.
func toast(text: String, lvl: String) -> bool:
	if not on or hud == null: return false
	hud.toast(text, lvl); return true

## The level's end: the HUD's end card replaces the paper printout.
func end_screen() -> bool:
	if not on or hud == null: return false
	return hud.end_card()

func camera(spec: String) -> bool:
	if gen != null:
		if spec == "plant" or spec == "hall": gen_flip = str(app.b.q("levelInfo").get("phase", "design")) == "design" and not (gen_level in BOARD_LEVELS); sync()
		gen.set_camera(spec); return true
	if not on or lab == null: return false
	lab.set_camera(spec); return true

func key(e: InputEventKey) -> bool:
	if gen != null:
		if e.keycode == KEY_B and gen_level in BOARD_LEVELS: return true   # pass 2: board levels have no classic view to flip to (CLASSIC=1 is the developer switch)
		if e.keycode == KEY_B: gen_flip = not gen_flip; sync(); return true
		if gen.visible: return gen.key(e)
		return false
	if not on: return false
	if hud != null and hud.key(e): return true
	return lab != null and lab.key(e)

## Hall look attempt 3: the hall (GenWorld) is built after the table, so its WorldEnvironment took the world's environment and kept it while the table showed
## (the table was lit and tonemapped by the hall's: exposure 1.45, sky ambient, SDFGI). The hall's environment now yields while the table shows.
func _gen_env(on: bool) -> void:
	if gen == null: return
	for w in gen.find_children("*", "WorldEnvironment", true, false):
		var we := w as WorldEnvironment
		if on and we.environment == null and gen.get("env") is Environment: we.environment = gen.env
		elif not on and we.environment != null: we.environment = null
func _reapply_table_env() -> void:   # the table's environment was never parked, but the hall's took the world from it: set it again
	if app.plant_world == null: return
	for w in app.plant_world.find_children("*", "WorldEnvironment", true, false):
		var we := w as WorldEnvironment; var e := we.environment
		var wd: World3D = we.get_viewport().find_world_3d() if we.is_inside_tree() else null
		if e != null and wd != null and wd.environment != e: we.environment = null; we.environment = e

## A scene has one environment: the plant world's WorldEnvironment (fog, sky, tonemap tuned for the 0.9 look) is parked while the slice is on.
var _parked := {}
func _park_env(park: bool) -> void:
	if app.plant_world == null: return
	if park:
		for w in app.plant_world.find_children("*", "WorldEnvironment", true, false):
			_parked[w] = (w as WorldEnvironment).environment; (w as WorldEnvironment).environment = null
	else:
		for w in _parked:
			if is_instance_valid(w): (w as WorldEnvironment).environment = _parked[w]
		_parked = {}

## The notebook tab and the paper hub can appear a frame after the last engine change: keep them hidden while the slice is on.
func _process(_dt: float) -> void:
	_pad_draw()
	if gen != null and gen.visible: _hint_off.call_deferred()   # 0.13: the drafting table's pad row ("LB/RB tray ...") does nothing over the hall; CbPad shows it again every frame, so hide it after its _process
	if gen != null: _banner_refresh()
	if on: _hide_paper(true)
