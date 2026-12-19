extends SceneTree
## Onboarding tests that need no core (scripts/onboard-test.sh). Part 1: the words and the rules (every job has a stage card, what is seen is kept through BmSave,
## which screen takes which tour, where a card goes beside what it points at). Part 2: the cards themselves at a phone's window (landscape and upright, 2 px per
## logical px, inside a notch and a gesture bar) and on a desktop, walked with real InputEventScreenTouch taps: every page inside the safe area, every key 48 dp,
## every text at or above the floor (21 logical px = 16 sp on the phone), nothing under a card pressable, the tour's hole on the piece it names.
## The HUD under the tours is a stand-in with the real node names (look2/holo_hud.gd, ui/phone_hud.gd): the real layout needs the game.
var checks := 0
var fails := 0
var out_dir := ""
var scale := 1.0
var _shot := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: fails += 1; print("FAIL: ", what)
func frames(n: int) -> void:
	for i in n: await process_frame

func tap(p: Vector2) -> void:
	for down in [true, false]:
		var t := InputEventScreenTouch.new(); t.index = 0; t.position = p * scale; t.pressed = down
		Input.parse_input_event(t); Input.flush_buffered_events()
		await frames(1)
func tap_on(c: Control) -> void: await tap(c.get_global_rect().get_center())

## A tap as a hand makes it: finger `index` down, held for a few frames, a little travel, up. Window pixels = logical pixels x scale, as a phone sends them.
func finger(index: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new(); t.index = index; t.position = p * scale; t.pressed = down
	Input.parse_input_event(t); Input.flush_buffered_events()
func tap_real(p: Vector2, index := 0, travel := Vector2(1.5, 1.0), hold := 4) -> void:
	finger(index, p, true); await frames(hold)
	if travel != Vector2.ZERO:
		var d := InputEventScreenDrag.new(); d.index = index; d.position = (p + travel) * scale; d.relative = travel * scale
		Input.parse_input_event(d); Input.flush_buffered_events(); await frames(1)
	finger(index, p + travel, false); await frames(3)

## What the shell does to a key that is not its own: something else takes the keyboard focus, every frame. The engine's Button drops a press that is under
## way when its key loses the focus, so with this running a key that leans on the engine's press is dead (the first phone run: "cannot press Next").
class Thief extends Node:
	var park: Button
	var on := false
	func _process(_dt: float) -> void:
		if on and park != null and park.is_inside_tree() and get_viewport().gui_get_focus_owner() != park: park.grab_focus()

func window(px: Vector2i, factor: float) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS; root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(1920, 1080) if px.x > px.y else Vector2i(1080, 1920)
	root.content_scale_factor = factor
	for i in 4:
		await frames(2)
		if root.size == px: break
		root.size = px
	await frames(2)
	scale = float(root.size.y) / root.get_visible_rect().size.y

class Bridge extends RefCounted:
	var g := {}
	var init_data := {"queries": ["levelInfo"]}
	var li := {}
	func q(name: String, _args: Array = []): return li if name == "levelInfo" else null
class App extends Control:
	var started := false
	var b := Bridge.new()
	var root: Control
	var dialog = null
	var held := 0
	var pressed_under := 0
	func modal(): return dialog
	func chrome_shown() -> bool: return started
	func hold_clock() -> void: held += 1

const LEVELS := ["L00", "L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10", "L11", "L12", "L13", "L14", "L15", "L16", "L17", "L18", "L19", "L20", "L21", "L22", "L23", "L24", "L25",
	"L26", "L27", "L28", "L29", "L30", "L31", "L32", "L33", "L34", "L35", "L36", "L37", "L38", "L39", "CAREER", "CAREER_FIX_NH3_INERTS",
	"LIB_ETHYL_ACETATE", "LIB_STYRENE", "LIB_DME", "LIB_CYCLOHEXANE", "LIB_ETHYLBENZENE", "LIB_PROPYLENE", "LIB_ETHYLENE", "LIB_ISOBUTENE"]   ## src/levels/registry.ts SPECS

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out_dir = a[0] if a.size() > 0 else ""
	BmSave.root = "user://onboard_test/"; EqOnboard.path = "user://onboard_test/eq_onboard.cfg"
	for f in ["", ".bak1", ".bak2", ".bak3", ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(EqOnboard.path + f))
	check(not EqOnboard.auto, "under a test script the automatic cards are off by themselves (the game's flow tests are not stood over)")
	EqOnboard.auto = true
	_words(); _rules(); _memory()
	# phone-real: the first phone that ran the cards (EQ_SAFE win=(2424,1080) view=(1212,540) root=[P:(76,6),S:(1122,526)]), with the focus taken from the card's keys all the time
	for mode in [["phone-real", Vector2i(2424, 1080), 2.0, Vector4(76, 6, 14, 8), true], ["phone-landscape", Vector2i(2400, 1080), 2.0, Vector4(48, 0, 0, 12), true], ["phone-upright", Vector2i(1080, 2400), 2.0, Vector4(0, 52, 0, 24), true], ["desktop", Vector2i(1920, 1080), 1.0, Vector4.ZERO, false]]:
		await window(mode[1], mode[2])
		CbLayout.phone = mode[4]; CbLayout.touch = mode[4]
		print("ONBOARD-TEST %s: window %s, logical %s" % [mode[0], str(root.size), str(root.get_visible_rect().size)])
		await _play(mode[0], mode[3])
	print("ONBOARD-TEST checks=%d" % checks)
	print("ONBOARD-TEST OK" if fails == 0 else "ONBOARD-TEST FAILED %d" % fails)
	quit(0 if fails == 0 else 1)

# ---- 1. words and rules --------------------------------------------------------------------------------------------------------------------------------
func _words() -> void:
	for id in LEVELS:
		var s: Dictionary = EqOnboardData.STAGES.get(id, {})
		var ok := not s.is_empty()
		for k in ["make", "job", "win", "watch"]: ok = ok and str(s.get(k, "")).length() >= 8 and str(s.get(k, "")).length() <= 190
		ok = ok and str(s.get("t", "")).length() >= 3
		check(ok, "%s has a stage card: what is made, the job, what wins, what to watch (each one short)" % id)
		var pg := EqOnboard.stage_pages(id)
		check(pg.size() == 2 and str(pg[0].title) == str(s.get("t", "")), "%s: two stage pages, titled as the job" % id)
	check(EqOnboardData.chapter_line("L00") == "Chapter 0  ·  Night Shift" and EqOnboardData.chapter_line("L13") == "Chapter 3  ·  The Wall" and EqOnboardData.chapter_line("L39") == "Chapter 10  ·  Hydraulics", "a job knows its chapter")
	check(EqOnboardData.chapter_line("LIB_DME") == "Chemical library" and EqOnboardData.chapter_line("CAREER") == "Career", "the library and the Career name themselves")
	var li := {"title": "Night Shift", "place": "The ammonia loop, 02:40"}
	check(str(EqOnboard.stage_pages("L00", li)[0].kicker) == "Chapter 0  ·  Night Shift  ·  The ammonia loop, 02:40", "the stage card carries the engine's place")
	check(EqOnboard.stage_pages("L99", {"title": "New job", "note": ["Do the thing."]}).size() == 1, "a job this file does not know still gets the engine's title and first note")
	check(EqOnboard.stage_pages("L99").is_empty(), "and no card when nothing is known")
	check(EqOnboardData.INTRO.size() >= 4 and EqOnboardData.INTRO.size() <= 7, "the introduction is short")
	for touch in [true, false]:
		var words := 0
		for p in EqOnboardData.howto(touch) + EqOnboardData.INTRO + EqOnboardData.TOURS.shift + EqOnboardData.TOURS.build:
			var t := str(p.get("body", "")) + " " + str(p.get("touch" if touch else "mouse", ""))
			for r in p.get("rows", []): t += " " + str(r[0]) + " " + str(r[1])
			words = maxi(words, t.split(" ", false).size())
		check(words <= 75, "no page is longer than 75 words (longest %d, touch=%s)" % [words, str(touch)])
	var joined := ""
	for p in EqOnboardData.howto(true): joined += str(p.get("body", ""))
	check(joined.contains("finger") and not joined.contains("Right-drag") and not joined.contains("wheel"), "How to play speaks of fingers on a phone, not of a mouse")

func _rules() -> void:
	check(EqOnboard.tour_kind(null, "L00") == "shift" and EqOnboard.tour_kind(null, "L01") == "build" and EqOnboard.tour_kind(null, "LIB_DME") == "build", "the night shift and the build screen have a tour each")
	check(EqOnboard.tour_kind(null, "L30") == "" and EqOnboard.tour_kind(null, "CAREER") == "" and EqOnboard.tour_kind(null, "L14") == "" and EqOnboard.tour_kind(null, "") == "", "the worksheets, the flask and the title have none")
	var safe := Rect2(60, 12, 1128, 516)
	for t in [Rect2(70, 20, 340, 120), Rect2(900, 20, 260, 150), Rect2(340, 350, 520, 170), Rect2(520, 220, 150, 40), Rect2(70, 280, 470, 230), Rect2()]:
		for sz in [Vector2(540, 300), Vector2(540, 420), Vector2(516, 250)]:
			var at := EqOnboardCard.place(safe, sz, t)
			var r := Rect2(at, sz)
			check(safe.grow(0.5).encloses(r), "a card stays inside the safe rectangle (target %s, card %s)" % [str(t), str(sz)])
			var fits: bool = t.has_area() and (safe.end.x - t.end.x - 14 >= sz.x or t.position.x - safe.position.x - 14 >= sz.x or safe.end.y - t.end.y - 14 >= sz.y or t.position.y - safe.position.y - 14 >= sz.y)
			if fits: check(not r.intersects(t), "and is never over the piece it points at when a side has room (target %s, card %s at %s)" % [str(t), str(sz), str(at)])
	check(EqOnboardCard.place(safe, Vector2(400, 200), Rect2()) == safe.position + (safe.size - Vector2(400, 200)) * 0.5, "with nothing to point at it is centred")
	check(is_equal_approx(EqOnboardCard.place(safe, Vector2(400, 200), Rect2(), true).y, safe.end.y - 200.0), "and at the bottom for a page about the scene")

func _memory() -> void:
	EqOnboard.reset(); EqOnboard.load_state()
	check(not EqOnboard.intro_seen and EqOnboard.hints and EqOnboard.stages_seen.is_empty() and EqOnboard.tours_seen.is_empty(), "a new save has seen nothing")
	EqOnboard.mark_intro(); EqOnboard.mark_stage("L00"); EqOnboard.mark_stage("L00"); EqOnboard.mark_tour("shift"); EqOnboard.set_hints(false)
	check(FileAccess.file_exists(EqOnboard.path), "what is seen is written to user://eq_onboard.cfg")
	check(FileAccess.file_exists(EqOnboard.path + ".bak1") and not FileAccess.file_exists(EqOnboard.path + ".tmp"), "through BmSave: a backup beside it and no temp file left")
	check(BmSave.is_valid_file(EqOnboard.path), "and the kit reads it as a valid save file")
	EqOnboard.reset(); EqOnboard.load_state()
	check(EqOnboard.intro_seen and EqOnboard.stages_seen == ["L00"] and EqOnboard.tours_seen == ["shift"] and not EqOnboard.hints, "and comes back on the next launch")
	CbSettings.persist = false
	EqOnboard.mark_stage("L05"); EqOnboard.reset(); CbSettings.persist = true; EqOnboard.load_state()
	check(not EqOnboard.stages_seen.has("L05"), "a debug session or a smoke run (no persisting) never writes the owner's file")
	for f in ["", ".bak1", ".bak2", ".bak3"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(EqOnboard.path + f))
	EqOnboard.reset(); EqOnboard.load_state()

# ---- 2. the cards on a screen ------------------------------------------------------------------------------------------------------------------------------
func _box(parent: Control, nm: String, r: Rect2, col := Color(0.1, 0.3, 0.35, 0.9)) -> Panel:
	var p := Panel.new(); p.name = nm; p.position = r.position; p.size = r.size
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.set_corner_radius_all(8); sb.border_color = Color(0.2, 0.8, 0.75); sb.set_border_width_all(1); p.add_theme_stylebox_override("panel", sb)
	var l := Label.new(); l.text = nm; l.position = Vector2(8, 4); l.add_theme_font_size_override("font_size", 16); p.add_child(l)
	parent.add_child(p); return p

## A stand-in of the night shift's HUD (look2/holo_hud.gd: coach top left, alarms and the diagram top right, the command panel bottom centre, the brief lower left).
func _shift_hud(app: App) -> Control:
	var h := Control.new(); h.name = "HoloHud"; h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; app.root.add_child(h)
	var v := app.root.size; var m := 16.0
	_box(h, "Coach", Rect2(m, m, minf(360, v.x * 0.6), 110)).modulate.a = 0.0   # vanished while the brief is up
	var al := _box(h, "Alarms", Rect2(v.x - 250 - m, m, 250, 150))
	_box(h, "Diagram", Rect2(v.x - 240 - m, al.position.y + al.size.y + 12, 240, 160))
	_box(h, "Tag_converter", Rect2(v.x * 0.45, v.y * 0.42, 150, 40))
	var cw := minf(520, v.x - 2 * m)
	var cmd := _box(h, "Command", Rect2((v.x - cw) * 0.5, v.y - 170 - m, cw, 170))
	var dial := _box(cmd, "Dial", Rect2(12, 14, 150, 142), Color(0.1, 0.4, 0.4))
	var bw := minf(470, v.x - 2 * m)
	var brief := _box(h, "Brief", Rect2(m, cmd.position.y - 230 - 12 if bw + m > cmd.position.x - 8 else v.y - 230 - m, bw, 230), Color(0.05, 0.12, 0.15, 0.97))
	var begin := Button.new(); begin.name = "Begin"; begin.text = "Begin"; begin.position = Vector2(20, 170); begin.size = Vector2(150, 44); brief.add_child(begin)
	begin.pressed.connect(func(): app.pressed_under += 1)
	var under := Button.new(); under.name = "Under"; under.text = "under"; under.position = dial.position; under.size = dial.size; under.modulate.a = 0.0; cmd.add_child(under)
	under.pressed.connect(func(): app.pressed_under += 1)
	return h

## A stand-in of the build screen on a phone (ui/phone_hud.gd) or a desktop (ui/console.gd): only the pieces the tour names.
func _build_hud(app: App, phone: bool) -> Control:
	var h := Control.new(); h.name = "PhoneHud" if phone else "Console"; h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; app.root.add_child(h)
	var v := app.root.size
	_box(h, "NotebookTab", Rect2(10, 10, minf(340, v.x * 0.55), 62.4))
	_box(h, "Gear", Rect2(v.x - 72.4, 10, 62.4, 62.4))
	if phone:
		_box(h, "GoalChip", Rect2(10, 80, 160, 62.4))
		_box(h, "Ticker", Rect2(10, v.y - 72.4, minf(400, v.x * 0.5), 62.4)); _box(h, "ToolKey", Rect2(10, v.y - 143, 120, 62.4))
		_box(h, "PrimaryKey", Rect2(v.x - 230, v.y - 72.4, 220, 62.4))
	else:
		_box(h, "Intercom", Rect2(10, v.y - 150, 420, 140)); _box(h, "Annunciator", Rect2(440, v.y - 150, 300, 140)); _box(h, "Keys", Rect2(v.x - 260, v.y - 150, 250, 140))
		_box(h, "PartsTab", Rect2(10, v.y - 210, 160, 48))
	return h

func _texts(n: Node, out: Array) -> void:
	if (n is Label or n is Button) and (n as Control).is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _texts(c, out)

## One page of the card that is up: inside the safe area, readable, tappable, clear of what it points at.
func _page_ok(tag: String, app: App, safe: Rect2, phone: bool) -> void:
	await frames(10)
	var c := EqOnboard.card
	if not EqOnboard.is_open(): check(false, "%s: a card is up" % tag); return
	var pr := c.panel.get_global_rect()
	var what := "%s %s %d/%d '%s'" % [tag, c.kind, c.index + 1, c.pages.size(), c.title.text]
	check(safe.grow(1.0).encloses(pr), "%s: the card is inside the safe area (%s in %s)" % [what, str(pr), str(safe)])
	var floor_px := 21 if phone else 16
	var ts: Array = []; _texts(c.panel, ts)
	var smallest := 999
	for t in ts: smallest = mini(smallest, (t as Control).get_theme_font_size("font_size"))
	check(smallest >= floor_px, "%s: no text under %d logical px (smallest %d)" % [what, floor_px, smallest])
	for b in [c.skip_btn, c.back_btn, c.next_btn] + c.body.find_children("Act_*", "Button", true, false):
		if not (b as Button).is_visible_in_tree(): continue
		var bs := (b as Button).get_global_rect().size
		check(bs.y >= (62.0 if phone else 43.5) and bs.x >= 110.0, "%s: the %s key is a full touch target (%s)" % [what, (b as Button).text, str(bs)])
		check(pr.grow(1.0).encloses((b as Button).get_global_rect()), "%s: the %s key is on the card" % [what, (b as Button).text])
	var fits := c.body.get_combined_minimum_size().y <= c.scroll.size.y + 1.0
	check(fits or c.scroll.get_v_scroll_bar().max_value > c.scroll.get_v_scroll_bar().page, "%s: the text fits, or scrolls" % what)
	if not fits: print("  (scrolls: %s body %s scroll %s panel %s safe %s)" % [what, str(c.body.get_combined_minimum_size()), str(c.scroll.size), str(pr), str(safe)])
	for l in ts:
		if l is Label and (l as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and l != c.count:
			check((l as Label).get_minimum_size().x <= (l as Label).size.x + 1.0, "%s: '%s' is not cut off" % [what, (l as Label).text])
	var p: Dictionary = c.pages[c.index]
	var names: Array = p.get("find", [])
	if not names.is_empty():
		var tc := EqOnboard.find_visible(app, names)
		if tc != null:
			check(c.scrim.hole.grow(1.0).encloses(tc.get_global_rect()), "%s: the hole in the scrim is on %s" % [what, str(tc.name)])
			var room := maxf(maxf(safe.end.x - c.target.end.x, c.target.position.x - safe.position.x) - pr.size.x, maxf(safe.end.y - c.target.end.y, c.target.position.y - safe.position.y) - pr.size.y) >= 14.0
			if room: check(not pr.intersects(c.target), "%s: the card does not cover %s" % [what, str(tc.name)])
			elif pr.intersects(c.target): print("  (no room beside %s: %s)" % [str(tc.name), what])
		else: check(not c.scrim.hole.has_area(), "%s: no hole for a piece that is not on the screen" % what)
	if out_dir != "" and DisplayServer.get_name() != "headless":
		_shot += 1; root.get_texture().get_image().save_png("%s/%s-%02d-%s-%d.png" % [out_dir, tag, _shot, c.kind, c.index + 1])

## The first card, pressed the hard ways (the first phone run: the card was up, Next and Skip did nothing). Leaves the card on its first page.
func _hard(tag: String, thief: Thief) -> void:
	await frames(10)
	var c := EqOnboard.card
	var at := func(b: Button) -> Vector2: return b.get_global_rect().get_center()
	thief.on = true; await frames(2)
	check(root.gui_get_focus_owner() == thief.park, "%s: (the focus is off the card, on a key of the shell)" % tag)
	await tap_real(at.call(c.next_btn))
	check(c.index == 1 and c.taps == 1, "%s: Next under a finger goes on one page though the focus is taken from it all the time (page %d, %d presses)" % [tag, c.index + 1, c.taps])
	await tap_real(at.call(c.back_btn))
	check(c.index == 0, "%s: Back the same" % tag)
	await tap(at.call(c.next_btn)); await frames(2)
	check(c.index == 1, "%s: a one-frame tap on Next the same" % tag)
	finger(0, Vector2(c.host.size.x - 20.0, c.host.size.y - 20.0), true); await frames(2)   # a thumb resting on the glass: the first finger down owns the mouse copy
	await tap_real(at.call(c.next_btn), 1)
	check(c.index == 2, "%s: Next under a second finger, while a thumb rests on the glass, goes on one page (page %d)" % [tag, c.index + 1])
	finger(0, Vector2(c.host.size.x - 20.0, c.host.size.y - 20.0), false); await frames(2)
	check(c.index == 2, "%s: and the thumb lifting presses nothing" % tag)
	Input.emulate_mouse_from_touch = false
	await tap_real(at.call(c.next_btn))
	check(c.index == 3, "%s: Next works without the finger's mouse copy (page %d)" % [tag, c.index + 1])
	Input.emulate_mouse_from_touch = true
	await tap_real(at.call(c.next_btn), 0, Vector2(0, 120))
	check(c.index == 3, "%s: a finger that slides off Next presses nothing" % tag)
	for down in [true, false]:   # a mouse (a desktop, a phone layout under test)
		var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = down; mb.position = at.call(c.back_btn) * scale; mb.global_position = mb.position
		Input.parse_input_event(mb); Input.flush_buffered_events(); await frames(2)
	check(c.index == 2, "%s: Back under a mouse click goes back one page" % tag)
	var key := InputEventKey.new(); key.keycode = KEY_ENTER; key.physical_keycode = KEY_ENTER; key.pressed = true; Input.parse_input_event(key); Input.flush_buffered_events(); await frames(2)
	key = InputEventKey.new(); key.keycode = KEY_ENTER; key.physical_keycode = KEY_ENTER; key.pressed = false; Input.parse_input_event(key); Input.flush_buffered_events(); await frames(2)
	check(c.index == 3 and thief.park.button_pressed == false, "%s: Enter presses Next though the focus is on a key under the card (page %d)" % [tag, c.index + 1])
	for i in 3: await tap_real(at.call(c.back_btn))
	check(c.index == 0 and not c.back_btn.visible, "%s: and three taps on Back are three pages back" % tag)
	var n0 := c.taps
	await tap_real(c.title.get_global_rect().get_center()); await tap_real(Vector2(c.host.size.x * 0.5, 3.0))
	check(c.index == 0 and c.taps == n0 and EqOnboard.is_open(), "%s: a tap on the card's text or on the scrim presses nothing" % tag)
	thief.on = false
	# a list of the screen under the card (the title's) is not the finger's while the card is up: a drag across Next moves nothing under it
	var app := thief.get_parent() as App
	var ts := EqTouchScroll.new(); app.add_child(ts)
	var lst := ScrollContainer.new(); lst.name = "TitleList"; lst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); app.root.add_child(lst)
	var col := VBoxContainer.new(); lst.add_child(col)
	for i in 40:
		var row := Button.new(); row.text = "row %d" % i; row.custom_minimum_size = Vector2(300, 62); col.add_child(row)
	await frames(3); lst.scroll_vertical = 200; await frames(2)
	await tap_real(at.call(c.next_btn), 0, Vector2(0, -60))
	check(lst.scroll_vertical == 200 and c.index == 0, "%s: a finger dragged across the card scrolls no list under it (scroll %d)" % [tag, lst.scroll_vertical])
	await tap_real(at.call(c.next_btn), 0, Vector2(3, -2))
	check(c.index == 1, "%s: and Next over a list of the screen under the card still goes on" % tag)
	await tap_real(at.call(c.back_btn))
	check(c.index == 0, "%s: (back on the first page)" % tag)
	lst.free(); ts.free(); await frames(2)

## Walk the card that is up to its end with real taps on Next. Returns how many pages were seen.
func _walk(tag: String, app: App, safe: Rect2, phone: bool) -> int:
	var n := 0
	while EqOnboard.is_open() and n < 20:
		await _page_ok(tag, app, safe, phone)
		n += 1
		await tap_on(EqOnboard.card.next_btn); await frames(3)
	return n

func _play(tag: String, inset: Vector4) -> void:
	var phone: bool = CbLayout.phone
	EqOnboard.reset(); EqOnboard.load_state()
	var view := root.get_visible_rect().size
	var app := App.new(); app.name = "App"; app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(app)
	var bg := ColorRect.new(); bg.color = Color(0.16, 0.2, 0.22); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; app.add_child(bg)
	app.root = Control.new(); app.root.name = "Root"; app.root.mouse_filter = Control.MOUSE_FILTER_IGNORE; app.add_child(app.root)
	app.root.position = Vector2(inset.x, inset.y); app.root.size = view - Vector2(inset.x + inset.z, inset.y + inset.w)   # as the shell insets its root (core's _apply_safe_area, ui/eq_safe.gd)
	var safe := Rect2(app.root.position, app.root.size)
	var park := Button.new(); park.name = "Park"; park.text = "shell key"; park.focus_mode = Control.FOCUS_ALL; park.position = Vector2(2, 2); park.size = Vector2(60, 30); app.root.add_child(park)
	var thief := Thief.new(); thief.park = park; app.add_child(thief)
	EqTap.attach(app)   # as main.gd does
	var w := EqOnboard.attach(app)
	w.set_process(false)   # the test takes the watcher's steps itself (under a display its own quarter-second clock would open the next card between two checks)
	await frames(3)
	check(EqOnboard.safe_rect(app) == safe, "%s: the cards read the safe rectangle off the shell's root" % tag)

	# the title: nothing by itself, no ? key; New works is gated by the introduction
	check(w.step() == "" and w.step() == "" and not EqOnboard.is_open() and not w.help_btn.visible, "%s: on the title nothing opens by itself and there is no ? key" % tag)
	var went := [0]
	check(EqOnboard.gate_intro(app, func(): went[0] += 1, "L00") and EqOnboard.is_open() and EqOnboard.card.kind == "intro", "%s: New works on a new save opens the introduction first" % tag)
	check(went[0] == 0, "%s: and the job waits for it" % tag)
	await _hard(tag, thief)
	thief.on = tag == "phone-real"   # this phone walks everything below with the focus taken away all the time
	var n: int = await _walk(tag, app, safe, phone)
	check(n == EqOnboardData.INTRO.size() and went[0] == 1 and EqOnboard.intro_seen, "%s: %d pages by taps on Next, then the job starts once, and the introduction is remembered" % [tag, n])
	check(EqOnboard.stages_seen == ["L00"], "%s: the introduction's last page stands for the first job's stage card" % tag)
	check(not EqOnboard.gate_intro(app, func(): went[0] += 1, "L00") and went[0] == 1, "%s: a second New works is not gated" % tag)

	# the night shift: no second stage card, then the tour of the HUD, one piece at a time
	app.started = true; app.b.g = {"level": "L00", "status": "playing"}; app.b.li = {"title": "Night Shift", "place": "The ammonia loop, 02:40"}
	var hud := _shift_hud(app)
	await frames(3)
	check(w.step() == "", "%s: a job that has just appeared waits a moment" % tag)
	app.dialog = Control.new()
	check(w.step() == "" and w.step() == "" and not w.help_btn.visible, "%s: nothing opens over a dialog of the shell, and the ? key hides" % tag)
	app.dialog.free(); app.dialog = null
	check(w.step() == "tour" and EqOnboard.card.kind == "tour", "%s: the night shift's tour opens when the brief is up" % tag)
	check(app.held >= 1, "%s: a card stops the plant clock" % tag)
	var steps := EqOnboard.card.pages.size()
	check(steps == EqOnboardData.TOURS.shift.size(), "%s: every piece of the stand-in HUD gets its step (%d)" % [tag, steps])
	await frames(10)
	check(not EqOnboard.card.scrim.hole.has_area() and EqOnboard.card.scrim.dark < 0.5, "%s: the first step shows the plant itself (a light scrim, no hole)" % tag)
	# nothing under the card can be touched
	await tap_on(hud.get_node("Command/Under")); await tap_on(hud.get_node("Brief/Begin")); await frames(2)
	check(app.pressed_under == 0 and EqOnboard.is_open() and EqOnboard.card.index == 0, "%s: a tap on the HUD under the card presses nothing" % tag)
	await tap_on(EqOnboard.card.next_btn); await frames(3)
	check(EqOnboard.card.index == 1, "%s: a tap on Next goes on" % tag)
	await tap_on(EqOnboard.card.back_btn); await frames(3)
	check(EqOnboard.card.index == 0, "%s: a tap on Back goes back" % tag)
	n = await _walk(tag, app, safe, phone)
	check(n == steps and EqOnboard.tours_seen == ["shift"], "%s: the tour ends after %d steps and is remembered" % [tag, n])
	check(EqOnboard.card == null or EqOnboard.card.done, "%s: the card is gone" % tag)
	check(w.step() == "" and w.step() == "", "%s: nothing more is owed on this job" % tag)
	await frames(2)
	await tap_on(hud.get_node("Brief/Begin")); await frames(2)
	check(app.pressed_under == 1, "%s: with the card gone the Begin key under it works" % tag)
	# a key that is not the card's, with the focus taken from it between finger down and finger up: the engine drops the press, EqTap presses it, once
	var was_on := thief.on; var r0 := EqTap.rescued
	thief.on = true
	await tap_real(hud.get_node("Brief/Begin").get_global_rect().get_center()); await frames(2)
	check(app.pressed_under == 2, "%s: a key of the HUD pressed by a finger while something else takes the focus still presses, once (%d)" % [tag, app.pressed_under])
	check(EqTap.rescued > r0, "%s: (the engine did drop that press: the focus left the key under the finger)" % tag)
	thief.on = false; r0 = EqTap.rescued
	await tap_real(hud.get_node("Brief/Begin").get_global_rect().get_center()); await frames(2)
	check(app.pressed_under == 3 and EqTap.rescued == r0, "%s: and a tap the engine handles is not pressed a second time (%d)" % [tag, app.pressed_under])
	var p_off: Vector2 = hud.get_node("Brief/Begin").get_global_rect().get_center()
	await tap_real(p_off, 0, Vector2(0, 90)); await frames(2)
	check(app.pressed_under == 3, "%s: a finger that slides off a key presses nothing" % tag)
	thief.on = was_on

	# the ? key and Help
	check(w.help_btn.visible and safe.grow(0.5).encloses(w.help_btn.get_global_rect()) and w.help_btn.size.x >= (62.0 if phone else 43.5), "%s: the ? key is inside the safe area and a full target (%s)" % [tag, str(w.help_btn.get_global_rect())])
	for nm in ["Coach", "Alarms", "Command", "Brief", "Diagram"]:
		check(not w.help_btn.get_global_rect().intersects((hud.get_node(nm) as Control).get_global_rect()), "%s: the ? key is clear of the stand-in %s panel" % [tag, nm])
	await tap_on(w.help_btn); await frames(3)
	check(EqOnboard.is_open() and EqOnboard.card.kind == "help", "%s: a tap on ? opens Help" % tag)
	await _page_ok(tag, app, safe, phone)
	var acts: Array = EqOnboard.card.body.find_children("Act_*", "Button", true, false).map(func(x): return str(x.name))
	check(acts == ["Act_stage", "Act_howto", "Act_tour", "Act_intro", "Act_hints"], "%s: Help offers this stage, How to play, the tour, the introduction and the switch (%s)" % [tag, str(acts)])
	await tap_on(EqOnboard.card.body.get_node("Actions/Act_stage")); await frames(3)
	check(EqOnboard.is_open() and EqOnboard.card.kind == "stage" and EqOnboard.card.title.text == "Night Shift", "%s: Help opens this stage's card again" % tag)
	n = await _walk(tag, app, safe, phone)
	check(n == 2, "%s: the stage card is two pages" % tag)
	EqOnboard.help(app); await frames(3)
	await tap_on(EqOnboard.card.body.get_node("Actions/Act_howto")); await frames(3)
	check(EqOnboard.is_open() and EqOnboard.card.kind == "howto", "%s: Help opens How to play" % tag)
	n = await _walk(tag, app, safe, phone)
	check(n == EqOnboardData.howto(phone).size(), "%s: How to play, %d pages" % [tag, n])
	EqOnboard.help(app); await frames(3)
	await tap_on(EqOnboard.card.body.get_node("Actions/Act_tour")); await frames(3)
	check(EqOnboard.is_open() and EqOnboard.card.kind == "tour", "%s: Help runs the tour again though it was seen" % tag)
	EqOnboard.card.bm_back(); await frames(3)
	check(not EqOnboard.is_open(), "%s: Android Back closes a card" % tag)
	EqOnboard.help(app); await frames(3)
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.pressed = true; Input.parse_input_event(esc); Input.flush_buffered_events(); await frames(3)
	check(not EqOnboard.is_open(), "%s: Esc closes a card" % tag)

	# the next job: its stage card first, then the build screen's tour; skipping counts as seen
	hud.free()
	app.b.g = {"level": "L01", "status": "playing"}; app.b.li = {"title": "Moles, Not Kilograms", "place": "QC lab, pilot skid"}
	var bh := _build_hud(app, phone)
	await frames(3)
	w.step(); w.step()
	check(w.step() == "stage" and EqOnboard.card.kind == "stage" and EqOnboard.card.title.text == "Moles, Not Kilograms", "%s: a new job opens on its stage card" % tag)
	await _page_ok(tag, app, safe, phone)
	check(EqOnboard.card.kicker.text == "Chapter 1  ·  The Bench  ·  QC lab, pilot skid", "%s: it names the chapter and the place" % tag)
	var th := thief.on; thief.on = true; await frames(2)
	await tap_real(EqOnboard.card.skip_btn.get_global_rect().get_center()); await frames(3)
	thief.on = th
	check(not EqOnboard.is_open() and EqOnboard.stages_seen.has("L01"), "%s: Skip under a finger closes it, though the focus is taken from it, and it is not shown again" % tag)
	check(w.step() == "tour" and EqOnboard.card.kind == "tour", "%s: then the build screen's tour" % tag)
	check(EqOnboard.card.pages.size() == 7, "%s: the build tour has the steps this screen has pieces for (%d)" % [tag, EqOnboard.card.pages.size()])
	n = await _walk(tag, app, safe, phone)
	check(EqOnboard.tours_seen.has("build"), "%s: and is remembered" % tag)

	# a later job: the card only; with the cards switched off, nothing; a relaunch remembers
	app.b.g = {"level": "L05", "status": "playing"}; app.b.li = {}
	w.step(); w.step()
	check(w.step() == "stage" and EqOnboard.card.title.text == "Heat for Free", "%s: L05 gets its card (the table's title when the engine gives none)" % tag)
	EqOnboard.card.skip(); await frames(2)
	check(w.step() == "" and w.step() == "", "%s: and no tour a second time" % tag)
	EqOnboard.set_hints(false)
	app.b.g = {"level": "L10", "status": "playing"}
	w.step(); w.step()
	check(w.step() == "" and not EqOnboard.is_open() and w.help_btn.visible, "%s: with the cards switched off a new job opens nothing, and the ? key stays" % tag)
	EqOnboard.reset(); EqOnboard.load_state()
	check(EqOnboard.intro_seen and not EqOnboard.hints and EqOnboard.stages_seen.has("L05") and EqOnboard.tours_seen.has("build"), "%s: the next launch remembers all of it" % tag)
	# a save that has not seen the introduction and goes straight into a job (Continue, the Works map)
	for f in ["", ".bak1", ".bak2", ".bak3"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(EqOnboard.path + f))
	EqOnboard.reset(); EqOnboard.load_state()
	app.b.g = {"level": "L02", "status": "playing"}
	w.step(); w.step()
	check(w.step() == "intro", "%s: a job entered without New works still gets the introduction first" % tag)
	EqOnboard.card.skip(); await frames(2)
	check(EqOnboard.intro_seen and w.step() == "stage", "%s: skipped, it is seen, and the stage card follows" % tag)
	EqOnboard.card.skip(); await frames(2)
	bh.free(); app.free(); await frames(2)
	for f in ["", ".bak1", ".bak2", ".bak3"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(EqOnboard.path + f))
