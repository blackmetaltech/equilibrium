extends SceneTree
## Bug 48 (pass-2 playtest, LIB_PROPYLENE): a heater standing behind its reactor bed could not be opened (the click went to the bed), and a pipe in hand
## was not dropped by Esc (the pause plate opened). This flow holds the fix for every unit of every build job, in the new look (the holo-table):
##  1. each job's solution plant is placed from the engine's blueprint; at every camera yaw, a click at the centre of each unit's own body picks that unit
##     (no unit is unreachable behind a bigger neighbour), and a click at the centre of the biggest unit still picks it;
##  2. a pipe in hand from any outlet is dropped by one Esc, the pause plate stays shut, a second Esc then opens it; the same with a faceplate open.
## Prints FIX48-FLOW checks=N and FIX48-FLOW OK / FIX48-FLOW FAILED n.
var fails := 0
var checks := 0
var app

const JOBS := ["L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L10", "L11", "L12", "L13", "L14", "L15", "L16", "L17", "L19", "L20", "L21",
	"L22", "L23", "L24", "L25", "L26", "L27", "L28",
	"LIB_ETHYL_ACETATE", "LIB_STYRENE", "LIB_DME", "LIB_CYCLOHEXANE", "LIB_ETHYLBENZENE", "LIB_PROPYLENE", "LIB_ETHYLENE", "LIB_ISOBUTENE"]

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func key(code: int) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = true; Input.parse_input_event(e)
	var r := InputEventKey.new(); r.keycode = code; r.physical_keycode = code; r.pressed = false; Input.parse_input_event(r)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_SEED", "1003")
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900)
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)   # headless: a size set before the first frames is not kept
	check(root.size == Vector2i(1600, 900), "the window is 1600x900 once the app is up (%s)" % str(root.size))
	for lid in JOBS: await _job(lid)
	print("FIX48-FLOW checks=%d" % checks)
	print("FIX48-FLOW OK" if fails == 0 else "FIX48-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## The screen point at the centre of a unit's body: the middle of its footprint, half way up its lower body.
func _body_centre(w: PlantWorld, id: String) -> Vector2:
	var m: UnitModel = w.unit_node(id)
	return w.world_to_screen(m.global_position + Vector3(0, minf(m.height * m.scale.y, PlantWorld.PICK_LOW) * 0.5, 0))

func _job(lid: String) -> void:
	app.start_level(lid, true); await frames(4)
	Notebook.close(app); await frames(2)
	if app.look2 != null: app.look2.sync(); await frames(2)
	var bp = app.b.q("blueprint")
	if not (bp is Array) or (bp as Array).is_empty(): print("note: %s has no blueprint" % lid); return
	for p in bp: app.b.act("placeUnit", [str(p.type), int(p.x), int(p.y), int(p.rot)])
	app.game_on_changed(); await frames(3)
	if app.look2 != null: app.look2.sync(); await frames(3)
	var w: PlantWorld = app.plant_world
	check(w != null and w.visible, "%s: the holo-table is up" % lid)
	if w == null: return
	var ids: Array = w.unit_ids()
	check(ids.size() >= (bp as Array).size(), "%s: the blueprint's %d parts stand on the table (%d)" % [lid, (bp as Array).size(), ids.size()])
	var hub = Faceplate.attach(app)
	var vr: Rect2 = app.get_viewport().get_visible_rect()
	for yaw in range(4):
		if yaw > 0: w.rotate_view(1); await frames(30)
		else: w.frame_plot(); await frames(30)
		var missed: Array = []
		for id in ids:
			var c := _body_centre(w, str(id))
			if not vr.has_point(c): continue
			var got := w.pick(c)
			if got != str(id): missed.append("%s->%s" % [id, got])
		check(missed.is_empty(), "%s yaw %d: a click on the middle of every unit's body opens that unit (%s)" % [lid, yaw, ", ".join(PackedStringArray(missed))])
	# Esc drops a pipe in hand, before the pause plate; with a faceplate open too
	var out_unit := ""; var out_port := ""
	for id in ids:
		for pn in (w.unit_node(str(id)) as UnitModel).ports:
			if str(pn).begins_with("in"): continue
			var lp = app.b.q("legalPorts", [str(id), str(pn)])
			if lp is Dictionary and not (lp.get("targets", []) as Array).is_empty(): out_unit = str(id); out_port = str(pn); break
		if out_unit != "": break
	if out_unit == "": print("note: %s has no outlet with a legal target" % lid); return
	if w.placing != "": w.cancel_place(); await frames(2)   # a job may open with a part in hand from the rack
	for with_plate in [false, true]:
		if with_plate: Faceplate.open(app, str(ids[0])); await frames(2)
		hub._on_port(out_unit, out_port, false); await frames(2)
		check(hub.from_unit == out_unit and w.pipe_ghost_active(), "%s: a pipe is in hand from %s:%s (hub %s, ghost %s, placing %s)" % [lid, out_unit, out_port, hub.from_unit, w.pipe_ghost_active(), w.placing])
		key(KEY_ESCAPE); await frames(3)
		check(hub.from_unit == "" and not w.pipe_ghost_active(), "%s%s: one Esc drops the pipe in hand" % [lid, " (faceplate open)" if with_plate else ""])
		check(app.menu_ui == null, "%s%s: ...and the pause plate stays shut" % [lid, " (faceplate open)" if with_plate else ""])
		if app.menu_ui != null: app.menus.close_menu(); await frames(2)
	Faceplate.close_all(); w.select(""); await frames(2)
	key(KEY_ESCAPE); await frames(3)
	check(app.menu_ui != null, "%s: with nothing in hand, Esc opens the pause plate" % lid)
	if app.menu_ui != null: app.menus.close_menu(); await frames(2)
