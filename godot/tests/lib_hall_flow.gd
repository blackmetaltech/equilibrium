extends SceneTree
## 11-29: the eight Chemical Library stages each stand in the hall as their own plant. For each stage the expert persona (the stage's own solver) builds and
## commissions the plant; then the hall must show the stage's dressing (godot/look2/lib_dressing.gd): the props that stand for what its reactor needs
## (steam superheater and three-phase separator for styrene, hydrogen bullets and a thick-walled reactor for cyclohexane, a vacuum skid for isobutene, ...),
## placed beside the player's units, taking no clicks, no physics and at most one light; the feed racks painted by chemical; and a hero camera of its own.
## The live props read the engine: the styrene superheater glows with the reactor's heat duty, the ethylene coils with the reactor's outlet temperature,
## the vacuum and pressure gauges with the reactor's pressure.
## Prints LIB-HALL-FLOW checks=N and LIB-HALL-FLOW OK / LIB-HALL-FLOW FAILED n.
var fails := 0
var checks := 0
var app

const STAGES := {   ## stage -> the props its dressing must hold (node names under LibDressing)
	"LIB_ETHYL_ACETATE": ["Agitator", "Column"],
	"LIB_STYRENE": ["Superheater", "Condenser", "ThreePhaseSeparator"],
	"LIB_DME": ["CoolingJacket", "ReactorCooler", "MethanolDayTank"],
	"LIB_CYCLOHEXANE": ["HydrogenBullets", "PressureFlanges", "ReliefValve", "ProductCooler"],
	"LIB_ETHYLBENZENE": ["BenzeneRecycleDrum", "Cooler"],
	"LIB_PROPYLENE": ["FuelGasDrum", "FuelGasHeader"],
	"LIB_ETHYLENE": ["CrackingFurnace", "QuenchExchanger"],
	"LIB_ISOBUTENE": ["VacuumSkid"],
}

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
	await _pressure_knob()
	print("LIB-HALL-FLOW checks=%d" % checks)
	print("LIB-HALL-FLOW OK" if fails == 0 else "LIB-HALL-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## Bug 59: the isobutane feed's pressure knob steps 0.1 bar under 2 bar, so the 0.3 to 2 bar vacuum window is reachable by click.
func _pressure_knob() -> void:
	app.start_level("LIB_ISOBUTENE", true); await frames(6)
	Notebook.close(app); await frames(3)
	Faceplate.attach(app)
	var fp := Faceplate.open(app, "F-101"); await frames(3)
	var kn: Knob = fp.knobs.get("P") if fp != null else null
	check(kn != null, "the isobutane feed has a pressure knob")
	if kn == null: return
	kn.set_value(0.5); kn._step(1, false); check(is_equal_approx(kn.value, 0.6), "+ from 0.5 bar goes to 0.6 bar (%s)" % str(kn.value))
	kn.set_value(1.9); kn._step(1, false); check(is_equal_approx(kn.value, 2.0), "+ from 1.9 bar goes to 2.0 bar (%s)" % str(kn.value))
	kn._step(1, false); check(is_equal_approx(kn.value, 2.5), "above 2 bar the notch is 0.5 bar (%s)" % str(kn.value))
	kn._step(-1, false); kn._step(-1, false); check(is_equal_approx(kn.value, 1.9), "back across 2 bar is 0.1 bar again (%s)" % str(kn.value))
	kn.set_value(0.3); var steps := 0
	while kn.value < 1.99 and steps < 40: kn._step(1, false); steps += 1
	check(steps == 17, "the 0.3 to 2 bar window is 17 clicks wide (%d)" % steps)
	check(kn.tooltip_text.contains("Click the number to type it"), "the tooltip says how to type a value (%s)" % kn.tooltip_text)

func _play(lid: String) -> GenWorld:
	app.start_level(lid, true); await frames(4)
	app.b.env("autoplay", ["expert", 40]); app._on_changed(); await frames(4)
	app.look2.sync(); await frames(6)
	var gw: GenWorld = app.look2.gen
	check(gw != null, "%s: the hall world is up" % lid)
	if gw != null: gw.set_snapshot(app.b.g); await frames(2)
	return gw

func _info(id: String) -> Dictionary:
	for u in app.b.g.get("units", []): if str(u.get("id", "")) == id: return u.get("info", {}) if u.get("info", {}) is Dictionary else {}
	return {}

func _of(gw: GenWorld, ty: String) -> Array:
	var r: Array = []
	for id in gw._types: if str(gw._types[id]) == ty: r.append(id)
	return r

## Distance (plan view, m) from p to the nearest unit's footprint box (0 inside one).
func _near_unit(gw: GenWorld, p: Vector3) -> float:
	var best := 1e9
	for id in gw._at:
		var e: Array = gw._ext(str(gw._types[id])); var c: Vector3 = gw._at[id]
		var dx := maxf(maxf(c.x + float(e[0]) - p.x, p.x - c.x - float(e[1])), 0.0)
		var dz := maxf(maxf(c.z + float(e[2]) - p.z, p.z - c.z - float(e[3])), 0.0)
		best = minf(best, Vector2(dx, dz).length())
	return best

## Bug 180 (hand play 8, propylene: pipes through equipment): no prop's mesh runs through a unit (propylene's fuel-gas drum and header; the other
## stages' props are fitted to their reactor on purpose: the agitator, the jacket, the flanges). Each mesh's box in the plant's frame (6 cm in from
## its faces, so a pipe may touch a face) must miss every unit's footprint box (GenWorld._ext) below the unit's top.
func _clear_of_units(gw: GenWorld, dr: Node3D, lid: String) -> void:
	var hits: Array = []
	var inv := gw.plant.global_transform.affine_inverse()
	for mi in dr.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var bb: AABB = (inv * m.global_transform) * m.mesh.get_aabb()
		var x0 := bb.position.x + 0.06; var x1 := bb.end.x - 0.06; var z0 := bb.position.z + 0.06; var z1 := bb.end.z - 0.06
		if x1 < x0: x0 = bb.get_center().x; x1 = x0
		if z1 < z0: z0 = bb.get_center().z; z1 = z0
		for id in gw._at:
			var e: Array = gw._ext(str(gw._types[id])); var c: Vector3 = gw._at[id]
			if x0 < c.x + float(e[1]) and x1 > c.x + float(e[0]) and z0 < c.z + float(e[3]) and z1 > c.z + float(e[2]) and bb.position.y < c.y + float(e[4]):
				hits.append("%s/%s %s through %s at %s" % [m.get_parent().name, m.name, str(bb), id, str(c)]); break
	check(hits.is_empty(), "%s: no prop runs through a unit (%d: %s)" % [lid, hits.size(), ", ".join(hits.slice(0, 6))])

func _run() -> void:
	var eyes := {}; var palettes := {}
	for lid in STAGES:
		var gw := await _play(lid)
		if gw == null: continue
		var rx := _of(gw, "eq_reactor")
		check(rx.size() >= 1, "%s: the expert's plant has its reactor in the hall" % lid)
		if rx.is_empty(): continue
		var dr: Node3D = gw.plant.get_node_or_null("LibDressing")
		check(dr != null, "%s: the hall holds the stage's dressing" % lid)
		if dr == null: continue
		check(str(dr.get_meta("stage", "")) == lid, "%s: the dressing is this stage's (%s)" % [lid, str(dr.get_meta("stage", ""))])
		for nm in STAGES[lid]: check(dr.get_node_or_null(nm) != null, "%s: the dressing shows the %s" % [lid, nm])
		check(dr.find_children("*", "CollisionObject3D", true, false).is_empty(), "%s: the props have no physics bodies or click areas" % lid)
		var lights := dr.find_children("*", "Light3D", true, false)
		var omni := 0
		for l in lights: if l is OmniLight3D: omni += 1
		check(lights.size() == omni and omni <= 1, "%s: the props carry at most one omni light (%d lights)" % [lid, lights.size()])
		for p in dr.get_children():
			var d := _near_unit(gw, (p as Node3D).position)
			check(d <= 3.0, "%s: %s stands within 3 m of the player's units (%.2f m)" % [lid, p.name, d])
		if lid == "LIB_PROPYLENE": _clear_of_units(gw, dr, lid)
		check(gw.anchors.size() == gw._types.size(), "%s: only the player's units can be picked (%d anchors, %d units)" % [lid, gw.anchors.size(), gw._types.size()])
		# feed racks painted by chemical
		var want: Array = LibDressing.feed_colors(lid)
		var got: Array = gw._feed_cols
		check(want.size() >= 1 and got.size() == _of(gw, "feed").size(), "%s: every feed rack has a paint (%d of %d)" % [lid, got.size(), _of(gw, "feed").size()])
		var same := got.size() > 0
		for i in got.size(): same = same and i < want.size() and (got[i] as Color).is_equal_approx(want[i])
		check(same, "%s: the feed racks wear the stage's chemical colours" % lid)
		palettes[lid] = str(want)
		# the hero camera: the reactor, from the stage's own side
		var h: Dictionary = gw._pick_hero()
		var has_rx := false
		for id in h.get("ids", []): if str(gw._types.get(id, "")) == "eq_reactor": has_rx = true
		check(has_rx, "%s: the hero view frames a reactor (%s)" % [lid, str(h.get("ids", []))])
		gw.set_camera("plant"); await frames(2)
		var dir := Basis(Vector3.UP, gw.t_yaw) * Basis(Vector3.RIGHT, gw.t_pitch) * Vector3(0, 0, 1)
		eyes[lid] = gw.t_focus + dir * gw.t_dist
		print("LIBCAM %s yaw=%.3f pitch=%.3f dist=%.2f eye=%s" % [lid, gw.t_yaw / PI, gw.t_pitch, gw.t_dist, str(eyes[lid])])
		# the live props read the engine
		var dz: LibDressing = gw._lib
		check(dz != null, "%s: the hall keeps the dressing's live handle" % lid)
		if dz == null: continue
		var r0: String = rx[0]
		match lid:
			"LIB_STYRENE":
				var q := float(dz.read.get("q_mw", 0.0))
				var card = app.b.q("unitCard", [r0])
				var cq := float(((card.results as Dictionary).get("info", {}) as Dictionary).get("Q", 0.0)) / 1e6 if card is Dictionary and card.get("results") is Dictionary else -1.0
				check(absf(q - cq) < 1e-6, "%s: the dressing reads the reactor's duty from the engine (%.3f MW, card %.3f MW)" % [lid, q, cq])
				check(q > 0.5 and dz.glow_e() > 0.0, "%s: the superheater glows while the reactor takes in heat (Q %.2f MW, glow %.2f)" % [lid, q, dz.glow_e()])
			"LIB_ETHYLENE":
				var T := float(dz.read.get("T", 0.0))
				check(T > 1073.0 and dz.glow_e() > 0.0, "%s: the coils glow at the reactor's outlet temperature (%.0f K, glow %.2f)" % [lid, T, dz.glow_e()])
			"LIB_ISOBUTENE", "LIB_CYCLOHEXANE":
				var st := {}
				for s in app.b.g.get("streams", []): st[str(s.get("id", ""))] = s
				var P := float((st.get(gw._out.get(r0, ""), {}) as Dictionary).get("P", 0.0)) / 1e5
				check(P > 0.0 and absf(float(dz.read.get("p_bar", -1.0)) - P) < 1e-3, "%s: the gauge reads the reactor's pressure (%.3f bar, gauge %.3f)" % [lid, P, float(dz.read.get("p_bar", -1.0))])
				if lid == "LIB_ISOBUTENE": check(P < 1.0, "%s: the expert's reactor runs under vacuum (%.3f bar)" % [lid, P])
	var ks := eyes.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			check((eyes[ks[i]] as Vector3).distance_to(eyes[ks[j]]) > 1.0, "%s and %s: the hero cameras differ (%.2f m apart)" % [ks[i], ks[j], (eyes[ks[i]] as Vector3).distance_to(eyes[ks[j]])])
			check(palettes.get(ks[i], "a") != palettes.get(ks[j], "b"), "%s and %s: the feed colours differ" % [ks[i], ks[j]])
	# a campaign level carries no library dressing
	var g10 := await _play("L10")
	if g10 != null:
		check(g10.plant.get_node_or_null("LibDressing") == null and g10._lib == null, "L10: no library dressing on a campaign level")
