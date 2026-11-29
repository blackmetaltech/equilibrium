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
	await _run()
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
