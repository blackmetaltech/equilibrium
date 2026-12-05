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
		app.look2.sync(); await frames(90)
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
		check(r.size.x <= maxf(300.0, vp.x * 0.25) + 0.5, "%s: the build order is at most a quarter of the width, 300 px at the least (%.0f of %.0f)" % [tag, r.size.x, vp.x])
		check(bc._head.text.contains("/ 26"), "%s: the header carries the count (%s)" % [tag, bc._head.text])
		var nxt := bc._list.find_children("Step_*", "", true, false).filter(func(x): return x.get("next") == true)
		check(not nxt.is_empty(), "%s: a current step is marked" % tag)
		if not nxt.is_empty():
			var nr := (nxt[0] as Control).get_global_rect(); var sr := bc._scroll.get_global_rect()
			check(nr.position.y >= sr.position.y - 1.0 and nr.end.y <= sr.end.y + 1.0, "%s: the current step %s is inside the list window %s" % [tag, str(nr), str(sr)])
		# bug 175 (re-check 12-05): the panel does not hide the next part's target ghost (the blueprint ghost on the suggested tile, with its footprint)
		var w: PlantWorld = app.plant_world
		var sf := w.get_node_or_null("SuggestFoot") as Node3D
		var host := w.get_node_or_null("HoloBlueprint")
		check(sf != null and sf.visible and host != null, "%s: the next part's target is shown (suggest %s, blueprint %s)" % [tag, str(sf != null and sf.visible), str(host != null)])
		if sf != null and sf.visible and host != null:
			var best: UnitModel = null; var bd := 1e9
			for g in host.get_children():
				if g is UnitModel and not g.is_queued_for_deletion():
					var dd := Vector2((g as Node3D).position.x - sf.position.x, (g as Node3D).position.z - sf.position.z).length()
					if dd < bd: bd = dd; best = g
			var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
			var pts: Array = []
			var fpm := (sf as MeshInstance3D).mesh as BoxMesh
			for x in [-0.5, 0.5]: for z in [-0.5, 0.5]: pts.append(sf.position + Vector3(x * fpm.size.x, 0.0, z * fpm.size.z))
			if best != null and bd < 4.0:
				for x in [-1.5, 1.5]: for z in [-1.5, 1.5]: for y in [0.0, best.height * best.scale.y]: pts.append(best.position + Vector3(x, y, z))
			var hand: UnitModel = w._ghost   # the part in hand (the build order arms the next step): the green ghost that follows the suggested tile
			if hand != null and is_instance_valid(hand):
				for x in [-1.5, 1.5]: for z in [-1.5, 1.5]: for y in [0.0, hand.height * hand.scale.y]: pts.append(hand.position + Vector3(x, y, z))
			for q0 in pts:
				var q := w.world_to_screen(q0)
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
			var gr := Rect2(lo, hi - lo)
			check(not gr.intersects(r), "%s: the build order %s does not cover the next part's target ghost %s (width %.0f of %.0f)" % [tag, str(r), str(gr), r.size.x, vp.x])
	print("BUILD-ORDER-CAP-FLOW checks=%d" % checks)
	print("BUILD-ORDER-CAP-FLOW OK" if fails == 0 else "BUILD-ORDER-CAP-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
