extends SceneTree
## 0.14 (Kofi), bug 15: a window resize re-ran show_screen, which un-blocked the classic plant world while the hall showed (4K: the
## world's cute critters, striped vessels, grid floor and big name tags drew over the hall). While a hall level shows, the classic
## world, its tags and its critters must stay hidden at every root size, before and after a resize.
## Prints HALL_RESIZE-FLOW checks=N and HALL_RESIZE-FLOW OK / HALL_RESIZE-FLOW FAILED n.
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_SEED", "1003")
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)   # headless: a size set before the first frames is not kept
	check(root.size == Vector2i(1600, 900), "the window is 1600x900 once the app is up (%s)" % str(root.size))
	await _run()
	await _dock()
	await _tags()
	await _sop()
	print("HALL_RESIZE-FLOW checks=%d" % checks)
	print("HALL_RESIZE-FLOW OK" if fails == 0 else "HALL_RESIZE-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _classic_hidden(tag: String) -> void:
	var pw = app.plant_world
	check(not pw.visible and not pw.is_visible_in_tree(), "%s: the classic plant world is hidden" % tag)
	var shown := 0
	for n in pw.find_children("*", "Label3D", true, false): if (n as Label3D).is_visible_in_tree(): shown += 1
	check(shown == 0, "%s: no classic 3D name tag shows (%d do)" % [tag, shown])
	check(pw.critters == null or not pw.critters.is_visible_in_tree(), "%s: the critters are hidden" % tag)
	check(app.look2.gen != null and app.look2.gen.visible, "%s: the hall shows" % tag)

func _run() -> void:
	for lid in ["L35", "L30"]:
		app.start_level(lid, true); await frames(4)
		app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(4)
		app.look2.sync(); await frames(6)
		check(app.look2.gen != null, "%s: the hall world is up" % lid)
		_classic_hidden("%s at 1600x900" % lid)
		for sz in [Vector2i(3840, 2160), Vector2i(1280, 720), Vector2i(2560, 1440)]:
			root.size = sz; await frames(6)
			app._on_resized(CbLayout.kind); await frames(2)   # headless windows may not emit size_changed: run the handler the window would
			_classic_hidden("%s at %dx%d" % [lid, sz.x, sz.y])

## Round 3: the result printout is docked on the right (at most ~35 % of a 1920 window, every text >= 16 px), the hall is dimmed only lightly, and the
## hall camera stands the hero in the free left part (the focus pans right by half the card).
func _dock() -> void:
	root.size = Vector2i(1920, 1080); await frames(4); app._on_resized(CbLayout.kind); await frames(2)
	app.start_level("L24", true); await frames(4)   # a build level: a board level's camera no longer pans for the card (bug 75; board_cam_flow checks that it stays)
	app.b.env("autoplay", ["expert", 4000]); app._on_changed(); await frames(4)
	app.look2.sync(); await frames(6)
	var gw: GenWorld = app.look2.gen
	check(gw != null, "dock: the hall is up")
	var opened: bool = app.end_ui != null and is_instance_valid(app.end_ui)   # the shell opens the printout itself when the expert wins
	if not opened: opened = Printout.open(app)
	await frames(8)
	var f_dock: Vector3 = gw.t_focus
	check(opened, "dock: the printout opens")
	var host: Control = app.end_ui
	check(host != null and is_instance_valid(host), "dock: the card host exists")
	if host == null: return
	var pn: PanelContainer = null
	for c in host.get_children(): if c is PanelContainer: pn = c
	check(pn != null, "dock: the card panel exists")
	if pn == null: return
	var r := pn.get_global_rect(); var vs := Vector2(1920, 1080)
	check(r.size.x <= vs.x * 0.36, "dock: the card is at most 36 %% of the width (%.0f of %.0f)" % [r.size.x, vs.x])
	check(r.position.x >= vs.x * 0.6 and r.end.x <= vs.x + 0.5, "dock: the card stands at the right (x %.0f..%.0f)" % [r.position.x, r.end.x])
	var dim := 1.0
	for c in host.get_children(): if c is ColorRect: dim = (c as ColorRect).color.a
	check(dim <= 0.25, "dock: the hall is dimmed lightly (%.2f)" % dim)
	check(app.plant_world.end_cover > 100.0, "dock: the world knows the card's cover")
	var small := 0
	for l in host.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() and (l as Label).get_theme_font_size("font_size") < 16: small += 1
	check(small == 0, "dock: no card text under 16 px (%d)" % small)
	host.queue_free(); app.end_ui = null; await frames(4)
	check(app.plant_world.end_cover == 0.0, "dock: closing the card gives the width back")
	check(gw.t_focus.distance_to(f_dock) > 0.3, "dock: the camera stood %.1f m to the right of its free view, so the hero sits in the free left part" % gw.t_focus.distance_to(f_dock))

## Round 3: the bed's thermowell readouts (L15-L17) are name-tag class text on 3D: hidden until the bed is hovered or selected.
func _tags() -> void:
	for lid in ["L15", "L16", "L17"]:
		app.start_level(lid, true); await frames(4)
		app.look2.sync(); await frames(6)
		var gw: GenWorld = app.look2.gen
		if gw == null or gw._beds.is_empty(): check(false, "%s: the hall bed is up" % lid); continue
		var id: String = gw._beds.keys()[0]; var b: Dictionary = gw._beds[id]
		await frames(3)
		var shown := 0
		for t in b.tags: if (t as Label3D).visible: shown += 1
		for q in b.plates: if (q as MeshInstance3D).visible: shown += 1
		check(shown == 0 and (b.tags as Array).size() == 5, "%s: no floating readout without a hover (%d shown)" % [lid, shown])
		gw.visible = true   # the hall shows after the commission; the check is about the tags, so show it here
		app.plant_world.selected_id = id; await frames(3)
		shown = 0
		for t in b.tags: if (t as Label3D).visible: shown += 1
		check(shown == 5, "%s: the selected bed shows its five readouts (%d)" % [lid, shown])
		app.plant_world.selected_id = ""; await frames(3)

## Bug 35: the SOP board (L35) stood under the docked result card with its first letters peeking out at the card's left edge. While the card is docked the board
## stands wholly left of it (or is hidden), at 1920x1080 and after a resize to 2560x1440.
func _sop() -> void:
	root.size = Vector2i(1920, 1080); await frames(4); app._on_resized(CbLayout.kind); await frames(2)
	app.start_level("L35", true); await frames(4)
	app.b.env("autoplay", ["expert", 4000]); app._on_changed(); await frames(4)
	app.look2.sync(); await frames(6)
	if not (app.end_ui != null and is_instance_valid(app.end_ui)): Printout.open(app)
	await frames(8)
	check(app.lvbay != null and app.lvbay.active() and app.lvbay.panel != null, "sop: the SOP board is up")
	if app.lvbay == null or app.lvbay.panel == null: return
	for sz in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2560, 1440)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(10)
		var pn: PanelContainer = null
		for c in app.end_ui.get_children(): if c is PanelContainer: pn = c
		check(pn != null, "sop %dx%d: the card panel exists" % [sz.x, sz.y])
		if pn == null: continue
		var br: Rect2 = app.lvbay.get_global_rect(); var cr := pn.get_global_rect()
		check(not app.lvbay.visible or br.end.x <= cr.position.x + 0.5, "sop %dx%d: the board (x %.0f..%.0f) stands left of the card (from x %.0f)" % [sz.x, sz.y, br.position.x, br.end.x, cr.position.x])
