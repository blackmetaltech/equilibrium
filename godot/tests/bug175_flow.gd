extends SceneTree
## Bug 175 (hand play 7, L25): the bottom tray must tell the truth. The PARTS tab shows the arrow of the tray's state and opens and folds it; the first tile keeps its label
## (Feed bank) after the tray folds and opens again; every tile's count and availability equal the engine's palette, and a tile is lit only while its part is the one being placed.
## Run: godot --headless --path godot --script res://tests/bug175_flow.gd     Prints BUG175-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6); app._on_resized(CbLayout.kind); await frames(4)
		await _tray("%dx%d" % [sz.x, sz.y])
	print("BUG175-FLOW checks=%d" % checks)
	print("BUG175-FLOW OK" if fails == 0 else "BUG175-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _tiles() -> Array:
	var rack: PartsRack = app.root.find_child("PartsRack", true, false)
	return rack.tiles if rack != null else []

func _truth(tag: String) -> void:
	var pal: Dictionary = app.b.q("palette")
	var by := {}
	for c in pal.get("cats", []): for it in c.items: by[str(it.type)] = it
	for t in _tiles():
		var it: Dictionary = by.get((t as PartsRack.Tile).type, {})
		check(not it.is_empty() and int(it.count) == (t as PartsRack.Tile).count and bool(it.available) == (t as PartsRack.Tile).available, "%s: tile %s shows count %d / available %s, the engine says %s" % [tag, (t as PartsRack.Tile).type, (t as PartsRack.Tile).count, str((t as PartsRack.Tile).available), str(it.get("count", "?")) + "/" + str(it.get("available", "?"))])

func _tray(tag: String) -> void:
	app.start_level("L25", true); await frames(4)
	Notebook.close(app); await frames(3)
	await frames(10)
	var ch = app.chrome
	var first0: String = (_tiles()[0] as PartsRack.Tile).label if not _tiles().is_empty() else ""
	check(first0 != "", "%s: the first tile has a label (%s, %d tiles)" % [tag, first0, _tiles().size()])
	if ch.rack_tab:
		for want_open in [true, false, true, false]:
			if ch.rack_open != want_open: ch.toggle_rack(); await frames(4)
			check(ch.parts_btn.visible and ch.parts_btn.text.ends_with("▾" if want_open else "▴"), "%s: the PARTS tab says %s ('%s')" % [tag, "open" if want_open else "folded", ch.parts_btn.text])
			check(ch.rack_wrap.visible == want_open, "%s: the tray is %s with the tab (visible %s)" % [tag, "shown" if want_open else "hidden", str(ch.rack_wrap.visible)])
			if want_open:
				var f: PartsRack.Tile = _tiles()[0]
				check(f.label == first0 and f.is_visible_in_tree() and f.get_global_rect().size.x > 20.0, "%s: the first tile keeps its label '%s' after a fold ('%s')" % [tag, first0, f.label])
	else:
		check(ch.rack_wrap.visible, "%s: L25 shows the tray (no tab): %s" % [tag, str(ch.rack_wrap.visible)])
	if ch.rack_tab and not ch.rack_open: ch.toggle_rack(); await frames(4)
	_truth(tag + " at the start")
	# pick a tile: only it is lit; place a unit through the engine: counts follow
	var rack: PartsRack = app.root.find_child("PartsRack", true, false)
	var tp := ""
	for t in _tiles(): if (t as PartsRack.Tile).available and (t as PartsRack.Tile).type != "feed": tp = (t as PartsRack.Tile).type; break
	if tp != "":
		rack.pick(tp); await frames(6)
		var lit := []
		for t in _tiles(): if (t as PartsRack.Tile).selected: lit.append((t as PartsRack.Tile).type)
		check(lit == [tp], "%s: after picking %s only that tile is lit (%s)" % [tag, tp, str(lit)])
		app.world.cancel_place()
		await frames(6)
		app.b.act("placeUnit", [tp, 12, 6, 0]); app.game_on_changed(); await frames(8); rack.refresh(); await frames(4)
		_truth(tag + " after a placement")
