extends SceneTree
## Bug 167 (card): on the last step of a concept card the demo's keys ("Start with ...") stood on the Close / Next row. A gap of at least 12 px now
## separates the keys' bottom from the foot row, for every card with keys, at 1920x1080 and 1280x800. Prints CARD-GAP-FLOW checks=N and CARD-GAP-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", "")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	var cat = app.b.q("primers")
	var ids: Array = (cat.cards as Array).map(func(c): return str(c.id))
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		for id in ids:
			PrimerCard.open(app, [id], Callable(), true); await frames(4)
			var n := 3
			for st in n:
				var ctl: Control = PrimerCard._d.get("ctl")
				var foot: Control = app.find_child("PrimerFoot", true, false)
				if ctl != null and foot != null and ctl.is_visible_in_tree():
					var low := -1e9
					for b in ctl.find_children("*", "Button", true, false): if (b as Control).is_visible_in_tree(): low = maxf(low, (b as Control).get_global_rect().end.y)
					var gap := foot.get_global_rect().position.y - low
					if gap < 12.0: print("GAP ", id, " ", st, " ", gap)
					check(gap >= 12.0, "%s step %d (%dx%d): %.1f px between the demo's keys and the foot row" % [id, st, sz.x, sz.y, gap])
				PrimerCard.next(app); await frames(3)
			PrimerCard.close(app); await frames(3)
	check(checks >= 3, "keys were measured (%d)" % checks)
	print("CARD-GAP-FLOW checks=%d" % checks)
	print("CARD-GAP-FLOW OK" if fails == 0 else "CARD-GAP-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
