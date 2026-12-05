extends SceneTree
## Bug 175: the long build order (L25, 26 steps) must not cover a third of the plant: the panel is capped in height, the list scrolls inside it and keeps the current step in view,
## the header carries the count. Prints BUILD-ORDER-CAP-FLOW checks=N and OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		app.start_level("L25", true); await frames(4)
		Notebook.close(app); await frames(3)
		app.look2.sync(); await frames(10)
		var bc := BuildChecklist.panel(app)
		for i in 60:
			if bc != null and bc.visible: break
			await frames(5); bc = BuildChecklist.panel(app)
			if bc != null: bc.refresh()
		var tag := "%dx%d" % [sz.x, sz.y]
		check(bc != null and bc.visible, "%s: the build order is on screen (modal %s, started %s, lines %d)" % [tag, str(app.modal()), str(app.started), bc.lines.size() if bc != null else -1])
		if bc == null or not bc.visible: continue
		var r := bc.get_global_rect()
		var vp := Vector2(root.size)
		check(r.size.y <= vp.y * 0.34, "%s: the build order is %.0f px tall of a %.0f px window (cap 34 %%)" % [tag, r.size.y, vp.y])
		check(r.size.x * r.size.y <= vp.x * vp.y * 0.12, "%s: the build order covers %.1f %% of the window (cap 12 %%)" % [tag, 100.0 * r.size.x * r.size.y / (vp.x * vp.y)])
		check(bc._head.text.contains("/ 26"), "%s: the header carries the count (%s)" % [tag, bc._head.text])
		var nxt := bc._list.find_children("Step_*", "", true, false).filter(func(x): return x.get("next") == true)
		check(not nxt.is_empty(), "%s: a current step is marked" % tag)
		if not nxt.is_empty():
			var nr := (nxt[0] as Control).get_global_rect(); var sr := bc._scroll.get_global_rect()
			check(nr.position.y >= sr.position.y - 1.0 and nr.end.y <= sr.end.y + 1.0, "%s: the current step %s is inside the list window %s" % [tag, str(nr), str(sr)])
	print("BUILD-ORDER-CAP-FLOW checks=%d" % checks)
	print("BUILD-ORDER-CAP-FLOW OK" if fails == 0 else "BUILD-ORDER-CAP-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
