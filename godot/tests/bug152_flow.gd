extends SceneTree
## Bug 152 (audit 1129): clicking a placed cooler on L21 opened its card at the click point and the card ran off the bottom of the screen, cutting its warning sentence.
## The card is inside the viewport at 1280x800 and 1920x1080, and what does not fit scrolls inside it.
## Run: godot --headless --path godot --script res://tests/bug152_flow.gd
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
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = sz; await frames(6)
		await _cooler("%dx%d" % [sz.x, sz.y], sz)
	print("BUG152-FLOW checks=%d" % checks)
	print("BUG152-FLOW OK" if fails == 0 else "BUG152-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _cooler(tag: String, sz: Vector2i) -> void:
	for n in app.root.get_children(): if n.has_meta("cb_modal"): n.queue_free()
	Faceplate.close_all(); app.end_ui = null; await frames(3)
	app.start_level("L21", true); await frames(8); Notebook.close(app); await frames(3)
	var id := ""
	for u in (app.b.q("plant").units as Array): if str(u.type) == "cooler": id = str(u.id); break
	check(id != "", "%s: L21 has a cooler" % tag)
	if id == "": return
	# the cooler the way the player left it: refrigerant at a design pressure past the cost range, which adds a long warning line to the card
	app.b.act("setParam", [id, "utility", "refrig"]); app.b.act("setParam", [id, "T", 253.15]); app.game_on_changed(); await frames(4)
	var fp := Faceplate.open(app, id); await frames(10)
	var r := Rect2(fp.global_position, fp.size.max(fp.get_combined_minimum_size()))
	print("%s card %s" % [tag, str(r)])
	var vr := Rect2(Vector2.ZERO, Vector2(sz))
	check(vr.encloses(r), "%s: the cooler card %s is inside the viewport %s" % [tag, str(r), str(vr)])
	var top := float(sz.y) - float(app.chrome.console_height())
	check(r.end.y <= top + 1.0, "%s: the cooler card ends at %.0f, above the console (top %.0f)" % [tag, r.end.y, top])
	var sc := fp.find_child("PlateScroll", true, false) as ScrollContainer
	if sc != null: check(sc.get_v_scroll_bar().max_value <= sc.size.y or sc.get_v_scroll_bar().visible, "%s: what does not fit scrolls inside the card" % tag)
	Faceplate.close_all(); await frames(2)
