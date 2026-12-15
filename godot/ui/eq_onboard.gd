class_name EqOnboard
extends RefCounted
## First-run onboarding (owner, first phone build: "the game begins too abruptly, like here is an entire setup ... give context on what is going on, what the stage is,
## what is being manufactured, so the player can build a model in their head, and only then can they play").
##   1. The introduction: six short pages before the first job (what the Works is, what it makes and why, what a job is, how to read the plant, tonight's job).
##   2. A stage card at the start of every job, once: the chapter, what is made and why, what the player does, what winning is, the one thing to watch.
##   3. A tour of the screen, once for each kind of screen (the night shift's HUD, the build screen): one piece at a time, the rest dark until it is told.
##   4. How to play: the loop of a job, the gestures, the knobs, the key, the gauges, what success looks like.
## Help brings all four back at any time: the ? key at the left edge during a job, the pause plate and the title. Every card can be skipped, and "Cards at each
## new stage" in Help turns the automatic ones off.
## What has been seen is kept in user://eq_onboard.cfg, written through BmSave (atomic, with backups; it travels with the kit's export and snapshots).
## The cards are ui/eq_onboard_card.gd, the words ui/eq_onboard_data.gd. Tests: scripts/onboard-test.sh (no core needed).
## Off by itself under test scripts, shot runs and the smoke, like the concept cards (EQ_ONBOARD=1 forces it on, =0 off).

static var path := "user://eq_onboard.cfg"
static var intro_seen := false
static var tours_seen: Array = []
static var stages_seen: Array = []
static var hints := true                 ## the automatic cards (introduction, stage cards, tours); Help works either way
static var auto := _auto_default()
static var card: EqOnboardCard          ## the card that is up, if any
static var safe_override := Rect2()      ## tests: the safe rectangle of the phone being imitated
static var touch_override := -1          ## tests: 1 a phone's words and sizes, 0 a desktop's
static var _loaded := false

static func _auto_default() -> bool:
	var e := OS.get_environment("EQ_ONBOARD")
	if e != "": return e != "0"
	if OS.get_environment("CB_SHOT") != "" or OS.has_environment("CB_SMOKE") or OS.has_environment("CB_AUTOSTART") or OS.has_environment("CB_LEVEL"): return false
	for a in OS.get_cmdline_args(): if str(a) == "--script" or str(a) == "-s" or str(a).ends_with("_flow.gd"): return false
	return true

# ---- what has been seen -------------------------------------------------------------------------------------------------------------------------------
static func load_state() -> void:
	if _loaded: return
	_loaded = true
	var c := ConfigFile.new()
	if not CbSettings.persist or c.load(path) != OK: return
	intro_seen = bool(c.get_value("a", "intro", false)); hints = bool(c.get_value("a", "hints", true))
	tours_seen = Array(c.get_value("a", "tours", PackedStringArray())); stages_seen = Array(c.get_value("a", "stages", PackedStringArray()))

static func save_state() -> void:
	if not CbSettings.persist: return
	var c := ConfigFile.new()
	c.set_value("a", "intro", intro_seen); c.set_value("a", "hints", hints)
	c.set_value("a", "tours", PackedStringArray(tours_seen)); c.set_value("a", "stages", PackedStringArray(stages_seen))
	BmSave.write_config(path, c)

## Forget everything (tests; a new file path).
static func reset() -> void:
	intro_seen = false; hints = true; tours_seen = []; stages_seen = []; _loaded = false

static func mark_intro() -> void:
	load_state()
	if not intro_seen: intro_seen = true; save_state()
static func mark_stage(id: String) -> void:
	load_state()
	if id != "" and not stages_seen.has(id): stages_seen.append(id); save_state()
static func mark_tour(kind: String) -> void:
	load_state()
	if kind != "" and not tours_seen.has(kind): tours_seen.append(kind); save_state()
static func set_hints(on: bool) -> void:
	load_state(); hints = on; save_state()

# ---- the game, read carefully (core is not in this tree: every name is asked for, none assumed) ---------------------------------------------------------
static func is_touch() -> bool:
	if touch_override >= 0: return touch_override == 1
	return CbLayout.touch or CbLayout.phone or OS.has_feature("android") or OS.has_feature("ios")
static func is_phone() -> bool:
	if touch_override >= 0: return touch_override == 1
	return CbLayout.phone

static func level_id(app) -> String:
	if app == null or not is_instance_valid(app) or not bool(app.get("started")): return ""
	var b = app.get("b")
	if b == null or not (b.get("g") is Dictionary): return ""
	var lv = (b.g as Dictionary).get("level", "")
	return str(lv) if lv != null else ""

## The engine's levelInfo ({title, place, note ...}), or {} where it has none.
static func level_info(app) -> Dictionary:
	if level_id(app) == "": return {}
	var b = app.get("b")
	if b == null or not b.has_method("q"): return {}
	if b.get("init_data") is Dictionary and not ((b.init_data as Dictionary).get("queries", []) as Array).has("levelInfo"): return {}
	var li = b.q("levelInfo")
	return li if li is Dictionary else {}

## A dialog of the shell is open (the notebook, the pause plate, a confirm).
static func busy(app) -> bool:
	if app == null or not is_instance_valid(app): return false
	if app.has_method("modal") and app.modal() != null: return true
	return false

## The rectangle the cards and the ? key keep inside: the shell's root (already inside the notch and the bars: core's insets, repaired by EqSafe), else the kit's answer.
static func safe_rect(app) -> Rect2:
	if safe_override.has_area(): return safe_override
	var root = app.get("root") if app != null and is_instance_valid(app) else null
	if root is Control and (root as Control).is_inside_tree() and (root as Control).size.x > 100.0: return (root as Control).get_global_rect()
	var tree := Engine.get_main_loop() as SceneTree
	var bm := tree.root.get_node_or_null("BM") if tree != null else null
	if bm != null and bm.has_method("safe_rect"): return bm.safe_rect()
	return tree.root.get_visible_rect() if tree != null else Rect2(0, 0, 1920, 1080)

## The first control under `from` with one of `names` that a player can see: in the tree, shown, not faded out, with a size.
static func find_visible(from: Node, names: Array) -> Control:
	if from == null or not is_instance_valid(from): return null
	for nm in names:
		var hit := _find(from, str(nm), 0)
		if hit != null: return hit
	return null
static func _find(n: Node, nm: String, depth: int) -> Control:
	if depth > 14 or n is EqOnboardCard: return null
	if n is Control and str(n.name) == nm and seen_on_screen(n as Control): return n as Control
	for c in n.get_children():
		if c is CanvasItem and not (c as CanvasItem).visible: continue
		var hit := _find(c, nm, depth + 1)
		if hit != null: return hit
	return null
## The rectangles of every visible control under `n` with one of `names` (a named panel is not searched further).
static func rects_of(n: Node, names: Array, out: Array, depth: int) -> void:
	if n == null or depth > 14 or n is EqOnboardCard: return
	if n is Control and names.has(str(n.name)) and seen_on_screen(n as Control): out.append((n as Control).get_global_rect()); return
	for c in n.get_children():
		if c is CanvasItem and not (c as CanvasItem).visible: continue
		rects_of(c, names, out, depth + 1)
static func seen_on_screen(c: Control) -> bool:
	if not c.is_inside_tree() or not c.is_visible_in_tree() or c.size.x < 8.0 or c.size.y < 8.0: return false
	var a := 1.0; var p: Node = c
	while p is CanvasItem: a *= (p as CanvasItem).modulate.a; p = p.get_parent()
	return a > 0.5 and c.get_viewport_rect().intersects(c.get_global_rect())

# ---- the pages ----------------------------------------------------------------------------------------------------------------------------------------------
## The stage card of a job: two short pages. The title and the place are the engine's when it answers, the table's otherwise.
static func stage_pages(id: String, li: Dictionary = {}) -> Array:
	var s: Dictionary = EqOnboardData.STAGES.get(id, {})
	if s.is_empty() and li.is_empty(): return []
	var title := str(li.get("title", s.get("t", id)))
	var chap := EqOnboardData.chapter_line(id)
	var place := str(li.get("place", ""))
	var kick := chap if place == "" else (place if chap == "" else "%s  ·  %s" % [chap, place])
	var p1 := {"kicker": kick, "title": title, "rows": []}
	if s.has("make"): (p1.rows as Array).append(["What is made here", str(s.make)])
	if s.has("job"): (p1.rows as Array).append(["Your job", str(s.job)])
	if s.is_empty():
		var notes: Array = li.get("note", []) if li.get("note") is Array else []
		if not notes.is_empty(): p1["body"] = str(notes[0])
	var out := [p1]
	if s.has("win"):
		out.append({"kicker": title, "title": "What winning looks like", "next": "Start",
			"rows": [["You win when", str(s.win)], ["Watch for", str(s.get("watch", ""))], ["Stuck?", "Press ? at the left edge: this card, How to play and a tour of the screen."]]})
	return out

## Which tour a screen takes: "shift" for the night shift's HUD, "build" for a job with the parts and the key, "" for the worksheets (their stage card is enough).
static func tour_kind(app, id: String) -> String:
	if id == "L00": return "shift"
	if id == "" or id == "L14" or id.begins_with("CAREER"): return ""
	if id.begins_with("L") and id.substr(1).is_valid_int() and int(id.substr(1)) >= 29: return ""
	return "build"

## The steps of a tour on this screen: a `need` step whose piece is not there is left out.
static func tour_pages(app, kind: String) -> Array:
	var out: Array = []
	for st in EqOnboardData.TOURS.get(kind, []):
		if bool((st as Dictionary).get("need", false)) and find_visible(app, (st as Dictionary).get("find", [])) == null: continue
		out.append(st)
	return out

## A tour starts when its screen is up: nothing of the shell open, and its anchor piece on the screen.
static func tour_ready(app, kind: String) -> bool:
	if busy(app): return false
	match kind:
		"shift": return find_visible(app, ["Brief", "Command"]) != null
		"build": return find_visible(app, ["NotebookTab", "PrimaryKey", "Keys"]) != null
	return false

# ---- opening --------------------------------------------------------------------------------------------------------------------------------------------------
static func is_open() -> bool: return card != null and is_instance_valid(card) and not card.done

static func open(app, kind: String, pages: Array, on_done := Callable()) -> EqOnboardCard:
	if is_open(): card.close(true)
	if pages.is_empty():
		if on_done.is_valid(): on_done.call(true)
		return null
	var c := EqOnboardCard.new(); c.kind = kind; c.pages = pages; c.touch = is_touch(); c.phone = is_phone()
	c.safe_fn = func() -> Rect2: return safe_rect(app)
	c.find_fn = func(names: Array): return find_visible(app, names)
	if on_done.is_valid(): c.finished.connect(on_done)
	card = c
	var parent: Node = app if app != null and is_instance_valid(app) else (Engine.get_main_loop() as SceneTree).root
	parent.add_child(c)
	if app != null and app.has_method("hold_clock"): app.hold_clock()   # a card is read with the plant clock stopped
	return c

static func intro(app, on_done := Callable()) -> EqOnboardCard:
	return open(app, "intro", EqOnboardData.INTRO, func(skipped: bool):
		mark_intro()
		if on_done.is_valid(): on_done.call(skipped))

static func stage(app, id: String, on_done := Callable()) -> EqOnboardCard:
	return open(app, "stage", stage_pages(id, level_info(app)), func(skipped: bool):
		mark_stage(id)
		if on_done.is_valid(): on_done.call(skipped))

static func tour(app, kind: String, on_done := Callable()) -> EqOnboardCard:
	return open(app, "tour", tour_pages(app, kind), func(skipped: bool):
		mark_tour(kind)
		if on_done.is_valid(): on_done.call(skipped))

static func howto(app) -> EqOnboardCard: return open(app, "howto", EqOnboardData.howto(is_touch()))

## "New works" on a save that has not seen the introduction: the introduction first, then `go`. False: nothing was shown, the caller goes on.
## The introduction's last page is the first job's own card: `first` (the job `go` starts) is not given a second one.
static func gate_intro(app, go: Callable, first := "") -> bool:
	load_state()
	if not auto or not hints or intro_seen: return false
	intro(app, func(_skipped: bool):
		if first == "L00": mark_stage(first)
		go.call())
	return true

## Help: everything again, and the switch for the automatic cards.
static func help(app) -> EqOnboardCard:
	load_state()
	var id := level_id(app)
	var acts: Array = []
	if id != "" and not stage_pages(id, level_info(app)).is_empty(): acts.append(["About this stage", func(): stage(app, id), "stage"])
	acts.append(["How to play", func(): howto(app), "howto"])
	var kind := tour_kind(app, id)
	if kind != "": acts.append(["Tour of this screen", func(): tour(app, kind), "tour"])
	acts.append(["The introduction", func(): intro(app), "intro"])
	acts.append(["Stage cards: %s" % ("on" if hints else "off"), func(): set_hints(not hints); help(app), "hints"])
	return open(app, "help", [{"kicker": "Help", "title": "What would you like to see?", "actions": acts, "next": "Close"}])

# ---- the watcher ------------------------------------------------------------------------------------------------------------------------------------------------
## Put the watcher (and its ? key) on the app. Once.
static func attach(app) -> Watch:
	load_state()
	var w := app.get_node_or_null("EqOnboardWatch") as Watch
	if w != null: return w
	w = Watch.new(); w.app = app; w.name = "EqOnboardWatch"; app.add_child(w)
	return w

## Decides, four times a second, what a new player is owed on the screen in front of them: the introduction, then this job's stage card, then the screen's tour.
## One card at a time, each once. Owns the ? key.
class Watch extends Node:
	var app
	var layer: CanvasLayer
	var help_btn: Button
	var _t := 0.0
	var _lid := ""
	var _stable := 0
	func _ready() -> void:
		layer = CanvasLayer.new(); layer.layer = 6; layer.name = "EqHelpLayer"; add_child(layer)
		help_btn = HoloTheme.button("?", "", 24); help_btn.name = "HelpKey"; help_btn.tooltip_text = "Help: this stage, how to play, a tour of the screen"
		help_btn.focus_mode = Control.FOCUS_NONE; help_btn.visible = false
		help_btn.pressed.connect(func(): EqOnboard.help(app))
		layer.add_child(help_btn)
	func _process(dt: float) -> void:
		_t += dt
		if _t < 0.25: return
		_t = 0.0; step()
	## What the screen is owed now: "" or the kind of card that was opened.
	func step() -> String:
		var id := EqOnboard.level_id(app)
		var playing: bool = id != "" and (not app.has_method("chrome_shown") or app.chrome_shown())
		_place_help(playing and EqOnboard.auto and not EqOnboard.is_open() and not EqOnboard.busy(app))   # (not under the flow tests and the smoke: their screens stay as they were; Help is on the pause plate there)
		if id != _lid: _lid = id; _stable = 0; return ""
		_stable += 1
		if not playing or _stable < 2 or EqOnboard.is_open() or not EqOnboard.auto or not EqOnboard.hints: return ""
		if not EqOnboard.intro_seen: EqOnboard.intro(app); return "intro"
		if not EqOnboard.stages_seen.has(id) and not EqOnboard.stage_pages(id, EqOnboard.level_info(app)).is_empty(): EqOnboard.stage(app, id); return "stage"
		var kind := EqOnboard.tour_kind(app, id)
		if kind != "" and not EqOnboard.tours_seen.has(kind) and EqOnboard.tour_ready(app, kind): EqOnboard.tour(app, kind); return "tour"
		return ""
	## The ? key: 48 dp on a phone, inside the safe area, at the first of a few places that is clear of the HUD on the screen now (the night shift's panels, the
	## phone's corner keys, the desktop console): the left edge above the middle, the left edge lower down, the bottom left corner, the top centre, the right edge.
	const HUD := ["Coach", "Brief", "Alarms", "Diagram", "Command", "EndCard", "NotebookTab", "GoalChip", "Ticker", "ToolKey", "PrimaryKey", "SpeedKey", "PauseKey", "FitKey", "Gear",
		"Console", "CoachSheet", "ChartDrawer", "RackFloat", "PartsTab"]
	var _spot := 0
	func _place_help(on: bool) -> void:
		help_btn.visible = on
		if not on: return
		var s := EqOnboard.safe_rect(app)
		var side := 62.4 if EqOnboard.is_touch() else 44.0
		help_btn.custom_minimum_size = Vector2(side, side); help_btn.size = Vector2(side, side)
		var l := s.position.x + 6.0; var r := s.end.x - side - 6.0
		var spots := [Vector2(l, s.position.y + s.size.y * 0.4 - side * 0.5), Vector2(l, s.position.y + s.size.y * 0.66 - side * 0.5), Vector2(l, s.end.y - side - 6.0),
			Vector2(s.get_center().x - side * 0.5, s.position.y + 6.0), Vector2(r, s.position.y + s.size.y * 0.5 - side * 0.5)]
		var taken: Array = []
		EqOnboard.rects_of(app, HUD, taken, 0)
		var order := [_spot] + range(spots.size())   # the place it has stays while it is free: the key does not wander
		for i in order:
			var box := Rect2(spots[i], Vector2(side, side)).grow(4.0)
			var free := true
			for t in taken:
				if (t as Rect2).intersects(box): free = false; break
			if free: _spot = i; break
		help_btn.position = spots[_spot]
