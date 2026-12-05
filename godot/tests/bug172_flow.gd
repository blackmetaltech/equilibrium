extends SceneTree
## Bug 172 (hand play 6): (a) Works map: a click on a job, then the pointer travelling to START over other jobs, must leave START on the clicked job (hover used to
## re-select on the way); (b) with a result card up, Esc and the pause gear still work (the card is dismissed by Esc, the gear opens the pause plate).
## Run: godot --headless --path godot --script res://tests/bug172_flow.gd     Prints BUG172-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func hover(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(3)
func click_at(p: Vector2) -> void:
	await hover(p)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(e); await frames(1)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_LEFT; r.position = p; r.global_position = p; r.pressed = false; Input.parse_input_event(r); await frames(3)
func esc() -> void:
	var e := InputEventKey.new(); e.keycode = KEY_ESCAPE; e.physical_keycode = KEY_ESCAPE; e.pressed = true; Input.parse_input_event(e); await frames(1)
	var r := InputEventKey.new(); r.keycode = KEY_ESCAPE; r.physical_keycode = KEY_ESCAPE; r.pressed = false; Input.parse_input_event(r); await frames(4)
func at(c: Control) -> Vector2: return c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))

const L01_SCRIPT := [["callIt", [30.24]], ["placeUnit", ["feed", 0, 0, 0]], ["placeUnit", ["feed", 0, 4, 0]], ["placeUnit", ["mixer", 4, 2, 0]], ["placeUnit", ["stoich_reactor", 8, 0, 0]],
	["placeUnit", ["nh3_sep", 14, 0, 0]], ["placeUnit", ["product", 18, 0, 0]], ["placeUnit", ["vent", 18, 4, 0]], ["setBank", ["F-101", "N2", 140.1]], ["setBank", ["F-102", "H2", 30.24]],
	["connect", ["F-101", "out", "M-103", "in1"]], ["connect", ["F-102", "out", "M-103", "in2"]], ["connect", ["M-103", "out", "R-104", "in"]], ["connect", ["R-104", "out", "D-105", "in"]],
	["connect", ["D-105", "liq", "T-106", "in"]], ["connect", ["D-105", "vap", "Y-107", "in"]], ["commission", []]]

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", ""); OS.set_environment("CB_UNLOCK_ALL", ""); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	await _map()
	await _card()
	print("BUG172-FLOW checks=%d" % checks)
	print("BUG172-FLOW OK" if fails == 0 else "BUG172-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _map() -> void:
	var C := WorksMap.Campaign
	C.attach(app); C.unlock_all = false; C.stars.clear()
	var sm: Control = app.root.get_node("title").find_child("Strip_map", true, false)
	await frames(20)
	await click_at(at(sm)); await frames(4)
	var map = app.root.get_node_or_null("levels")
	check(map != null, "the Works map opens")
	if map == null: return
	var s2 := map.find_child("Stop_2", true, false) as Control
	if s2 != null: await hover(at(s2) + Vector2(0, s2.size.y * 0.3))
	# chapter 2 is locked on a fresh save: its sheet lists several locked jobs
	var nodes: Array = []
	for nb in map.find_children("Level_*", "", true, false): if nb is WorksMap.NodeBtn and (nb as WorksMap.NodeBtn).is_visible_in_tree(): nodes.append(nb)
	var locked: WorksMap.NodeBtn = null; var other: WorksMap.NodeBtn = null
	for nb in nodes:
		if (nb as WorksMap.NodeBtn).state != "locked": continue
		if locked == null: locked = nb
		elif other == null: other = nb
	check(locked != null and other != null, "two locked jobs are on the shown sheet (%d visible)" % nodes.size())
	if locked == null or other == null: return
	var start: Button = map.find_child("Start", true, false) as Button
	await click_at(at(locked))
	check(WorksMap.sel_id == locked.lid, "a click on %s selects it (sel %s)" % [locked.lid, WorksMap.sel_id])
	await hover(at(other)); await hover(at(other) + Vector2(4, 0))   # on the way to START the pointer crosses another job
	check(WorksMap.sel_id == locked.lid, "after crossing %s the clicked job %s is still the selected one (sel %s)" % [other.lid, locked.lid, WorksMap.sel_id])
	if start != null: await hover(at(start))
	check(WorksMap.sel_id == locked.lid, "with the pointer on START the selection is still %s (sel %s)" % [locked.lid, WorksMap.sel_id])
	if app.root.get_node_or_null("levels") != null: app.root.get_node("levels").queue_free(); await frames(3)

func _card() -> void:
	app.start_level("L01", true); await frames(6)
	Notebook.close(app); await frames(3)
	for a in L01_SCRIPT: app.b.act(a[0], a[1])
	for i in 60:
		if str(app.b.g.get("status", "")) != "playing": break
		app.b.act("tick", [10])
	await frames(30)
	var ph = app.get("end_ui")
	check(ph != null and is_instance_valid(ph), "the result card is up")
	await esc()
	var gone: bool = app.end_ui == null or not is_instance_valid(app.end_ui) or not app.end_ui.visible
	check(gone, "Esc with the result card up dismisses it")
	# a new card, then the gear
	Printout.open(app); await frames(10)
	check(app.end_ui != null and is_instance_valid(app.end_ui), "the card can be shown again")
	var gear: Control = app.chrome.gear if app.chrome != null else null
	check(gear != null, "the pause gear exists")
	if gear != null:
		await click_at(at(gear)); await frames(4)
		check(app.menu_ui != null and is_instance_valid(app.menu_ui), "the pause gear opens the pause plate while the result card is up")
