extends SceneTree
## 11-29 the Chemical library, by mouse clicks: the title's "Chemical library" opens the sheet over the lab; every chemical card shows its name, what it is used
## for, at least one route with a reaction or a block, and a "Make it" key when its stage exists; "Make it" on a library stage opens its briefing card, Start work
## starts it, and the stage's own solver wins it (the plant is checked against the engine's goals). Close returns to the title. Run at 1600x900 and 1280x800.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func click_at(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(2)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(3)

func at(c: Control) -> Vector2:
	return c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))

## Scroll a control into its ScrollContainer's view, then click its centre.
func click(c: Control) -> void:
	var p := c.get_parent()
	while p != null and not (p is ScrollContainer): p = p.get_parent()
	if p is ScrollContainer: (p as ScrollContainer).ensure_control_visible(c); await frames(4)
	await click_at(at(c))

func lib() -> Control: return app.root.get_node_or_null("library")

func open_library(tag: String) -> void:
	for i in 300:
		if LabHome.is_up() and app.root.get_node_or_null("title") != null: break
		await frames(1)
	var tt = app.root.get_node_or_null("title")
	check(tt != null, "%s: the title is up" % tag)
	if tt == null: return
	var st: Control = tt.find_child("Strip_library", true, false)
	check(st != null, "%s: the title offers the Chemical library" % tag)
	if st == null: return
	await frames(10)
	await click(st); await frames(6)
	check(lib() != null, "%s: a click on Chemical library opens the sheet" % tag)

func _run(tag: String) -> void:
	await open_library(tag)
	if lib() == null: return
	var data: Dictionary = app.b.q("library")
	var cards: Array = data.get("cards", [])
	check(cards.size() >= 9, "%s: the library lists the chemicals (%d)" % [tag, cards.size()])
	var made := 0
	for c in cards:
		var id := str(c.id)
		var b: Control = lib().find_child("Card_" + id, true, false)
		check(b != null, "%s: a card for %s" % [tag, id])
		if b == null: continue
		await click(b); await frames(3)
		var dv: Node = lib().find_child("DetailBox", true, false)
		var nm: Label = dv.find_child("Name", true, false) if dv != null else null
		check(nm != null and nm.text.contains(str(c.get("name", "?"))), "%s: %s shows its name (%s)" % [tag, id, nm.text if nm != null else "none"])
		var txt := ""
		for l in dv.find_children("*", "Label", true, false): txt += (l as Label).text + "\n"
		check(txt.contains(str(c.get("usedFor", "?"))), "%s: %s says what it is used for" % [tag, id])
		for l in dv.find_children("*", "Label", true, false):   # bug 8: a subscript digit must come from a font that has it, so C8H10 has no gap
			var lt: String = (l as Label).text
			for ch in lt:
				if ch.unicode_at(0) >= 0x2080 and ch.unicode_at(0) <= 0x2089:
					var f: Font = (l as Label).label_settings.font if (l as Label).label_settings != null else null
					check(f != null and f.has_char(ch.unicode_at(0)), "%s: %s '%s' draws its subscript digits from a font that has them" % [tag, id, lt]); break
		check(dv.find_children("Blocks", "", true, false).size() >= 1, "%s: %s shows its blocks" % [tag, id])
		for r in c.get("routes", []):
			if bool(r.get("stageExists", false)): check(dv.find_child("Make_" + str(r.stage), true, false) != null, "%s: %s offers Make it for %s" % [tag, id, str(r.stage)])
	# Make it: each library stage opens, starts and is won by its own solver
	for c in cards:
		if not bool(c.get("library", false)): continue
		var sid := str(c.stage)
		if lib() == null: await open_library(tag)
		if lib() == null: return
		await click(lib().find_child("Card_" + str(c.id), true, false)); await frames(3)
		var mk: Control = lib().find_child("Make_" + sid, true, false)
		check(mk != null, "%s: Make it for %s" % [tag, sid])
		if mk == null: continue
		await click(mk); await frames(10)
		var card = app.root.get_node_or_null("homecard")
		check(card != null, "%s: Make it opens the briefing card for %s" % [tag, sid])
		if card == null: continue
		await click(card.find_child("CardStart", true, false)); await frames(10)
		check(app.started and str(app.b.g.get("level", "")) == sid, "%s: Start work starts %s (level '%s')" % [tag, sid, str(app.b.g.get("level", ""))])
		app.b.env("autoplay", ["expert", 400]); app._on_changed(); await frames(6)   # the stage's expert persona (its reference solver, as the engine tests run it)
		var li = app.b.q("levelInfo")
		var won := li is Dictionary and bool((li as Dictionary).get("won", false))
		if not won and li is Dictionary:   # fall back to the goals as the engine reports them
			won = true
			for g in (li as Dictionary).get("goals", []): won = won and bool(g.get("met", false))
			won = won and (li as Dictionary).get("goals", []).size() > 0
		check(won, "%s: %s is won by its solver" % [tag, sid])
		made += 1
		app.to_title(); await frames(12)
	check(made >= 2, "%s: both library stages were made (%d)" % [tag, made])
	if lib() == null: await open_library(tag)
	if lib() != null:
		await click(lib().find_child("Close", true, false)); await frames(6)
		check(lib() == null and app.root.get_node("title").visible, "%s: Close returns to the title" % tag)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	for sz in [[Vector2i(1600, 900), "desktop"], [Vector2i(1280, 800), "handheld"]]:
		CbLayout.forced = sz[1]; root.size = sz[0]; await frames(10)
		if app.started: app.to_title(); await frames(10)
		await _run("%dx%d" % [sz[0].x, sz[0].y])
	CbLayout.forced = ""
	print("LIBRARY-FLOW checks=%d" % checks)
	print("LIBRARY-FLOW OK" if fails == 0 else "LIBRARY-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
