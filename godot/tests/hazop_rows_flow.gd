extends SceneTree
## L34 HAZOP (bug 157): after ADD ROW the new line of the worksheet is in view, not behind the sticky ADD ROW key. The key is pressed as a player does (a click on the window) at
## 1920x1080 and 1280x800; every row's centre must lie in the visible part of the scroll and above the footer. Prints HAZOP-ROWS-FLOW checks=N and OK / FAILED n.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String) -> void:
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
func click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for pr in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; e.position = p; e.global_position = p
		root.push_input(e); await frames(2)
	await frames(6)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(4)
		await _run("%dx%d" % [sz.x, sz.y])
	print("HAZOP-ROWS-FLOW checks=%d" % checks)
	print("HAZOP-ROWS-FLOW OK" if fails == 0 else "HAZOP-ROWS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _run(tag: String) -> void:
	await level("L34"); app.lvbay.refresh(true); await frames(4)
	var sk := app.lvbay.find_child("SheetKey", true, false) as Button
	check(sk != null and sk.is_visible_in_tree(), "%s: the Open the sheet key is up" % tag)
	if sk != null and sk.is_visible_in_tree(): await click(sk)
	var hz := app.lvbay.panel as Ch9Hazop
	check(hz != null, "%s: L34 shows the HAZOP worksheet" % tag)
	if hz == null: return
	var cells := ["temp:more", "temp:less", "flow:no", "flow:less"]
	var added := 0
	for cs in cells:
		var pg: PackedStringArray = str(cs).split(":")
		hz._on_cell(pg[0], pg[1]); await frames(4)
		var fo := hz.find_child("Footer", true, false)
		var add: Button = null
		if fo != null and fo.get_child_count() > 0 and fo.get_child(0) is Button: add = fo.get_child(0) as Button
		if add == null: continue
		var gr := hz.find_child("Grid", true, false) as Control
		if gr == null: for ch in hz.find_children("*", "Control", true, false): if ch is Ch9Hazop.Grid: gr = ch; break
		var g0 := gr.get_global_rect().position if gr != null else Vector2.ZERO
		var a0 := add.get_global_rect().position
		await click(add); await frames(6)
		## Bug 174: the keys the player presses next stay where they were: the grid cells and ADD ROW do not move when a row is added.
		if gr != null: check(gr.get_global_rect().position.distance_to(g0) < 1.0, "%s: the grid cells stay in place after ADD ROW (%s -> %s)" % [tag, str(g0), str(gr.get_global_rect().position)])
		var add2: Button = null
		var fo2 := hz.find_child("Footer", true, false)
		if fo2 != null and fo2.get_child_count() > 0 and fo2.get_child(0) is Button: add2 = fo2.get_child(0) as Button
		if add2 != null: check(add2.get_global_rect().position.distance_to(a0) < 1.0, "%s: ADD ROW stays in place (%s -> %s)" % [tag, str(a0), str(add2.get_global_rect().position)])
		var rows: Array = hz.view.get("rows", [])
		if rows.size() <= added: continue
		added = rows.size()
		var last: Array = hz.find_children("SheetRow_*", "", true, false)
		check(not last.is_empty(), "%s: the worksheet draws its rows (%d)" % [tag, added])
		if last.is_empty(): continue
		var r := last[last.size() - 1] as Control
		var foot := hz.find_child("Footer", true, false) as Control
		var sc := hz.scroll.get_global_rect()
		var cy := r.get_global_rect().get_center().y
		check(cy >= sc.position.y and cy <= sc.end.y and cy <= foot.get_global_rect().position.y, "%s: row %d is in view above ADD ROW (row y %.0f, scroll %.0f..%.0f, footer %.0f)" % [tag, added, cy, sc.position.y, sc.end.y, foot.get_global_rect().position.y])
	check(added >= 2, "%s: at least two rows were added by the key (%d)" % [tag, added])
