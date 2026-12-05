class_name LibDressing
extends RefCounted
## 11-29: the Chemical Library stages (src/levels/lib_*.ts) are one equilibrium reactor each in the engine, so in the hall all eight stood as the same
## converter in the same corner. This dresses each stage as its own plant: non-interactive props beside the player's units that stand for what the stage's
## reactor really needs (the steam superheater and three-phase separator of a styrene unit, the hydrogen bullets and thick-walled reactor of a cyclohexane
## unit, the vacuum skid of an isobutene unit, ...), the feed racks painted by chemical, and a hero camera of its own.
## Props take no clicks (no anchors), no physics (meshes only) and at most one omni light per stage. They stand within ~3 m of the units, low or to the side.
## build(gw, lid) runs once per GenWorld.rebuild, after the units stand; live(gw, info, streams, running) on every snapshot reads the engine: the styrene
## superheater glows with the reactor's heat duty, the ethylene coils with the reactor's outlet temperature, the gauges with the reactor's pressure or duty.

## Feed rack paint by chemical (cylinder colours: hydrogen red, steam silver, the hydrocarbons each their own).
const CHEM := {
	"acetic_acid": Color(0.46, 0.3, 0.17), "ethanol": Color(0.2, 0.42, 0.5), "ethylbenzene": Color(0.66, 0.46, 0.12), "steam": Color(0.72, 0.72, 0.7),
	"methanol": Color(0.36, 0.55, 0.72), "benzene": Color(0.7, 0.6, 0.22), "hydrogen": Color(0.66, 0.12, 0.1), "ethylene": Color(0.42, 0.3, 0.56),
	"propane": Color(0.78, 0.42, 0.12), "ethane": Color(0.46, 0.15, 0.17), "butane": Color(0.42, 0.47, 0.2),
}
## The pre-placed feeds of each stage in id order (F-101, F-102), as the stage's setup puts them (src/levels/lib_*.ts, putFeed).
const FEEDS := {
	"LIB_ETHYL_ACETATE": ["acetic_acid", "ethanol"], "LIB_STYRENE": ["ethylbenzene", "steam"], "LIB_DME": ["methanol"],
	"LIB_CYCLOHEXANE": ["benzene", "hydrogen"], "LIB_ETHYLBENZENE": ["ethylene", "benzene"], "LIB_PROPYLENE": ["propane"],
	"LIB_ETHYLENE": ["ethane", "steam"], "LIB_ISOBUTENE": ["butane"],
}
## The hero view per stage: [yaw / PI, frac, pitch, tside]. Each from its own side, toward the props that tell its story.
const HERO := {   ## yaw kept in -0.05..0.42 PI: from further left the lens looks through the crane's hook block (-9, 9.5, 3) at the reactor
	"LIB_ETHYL_ACETATE": [0.14, 0.58, -0.5, -1.0], "LIB_STYRENE": [0.27, 0.55, -0.46, -1.0], "LIB_DME": [0.06, 0.6, -0.48, -1.0],
	"LIB_CYCLOHEXANE": [0.34, 0.6, -0.44, -1.0], "LIB_ETHYLBENZENE": [0.21, 0.62, -0.52, -1.0], "LIB_PROPYLENE": [0.18, 0.55, -0.46, -1.0],
	"LIB_ETHYLENE": [0.04, 0.5, -0.46, 1.0], "LIB_ISOBUTENE": [0.33, 0.5, -0.44, -1.0],
}
const ORANGE := Color(1.0, 0.45, 0.15)

var _g: GenWorld
var _lid := ""
var root: Node3D
var read := {}                 ## the last engine reads the props show: T (K), p_bar, q_mw (reactor duty), heat_mw (the heaters' duty)
var _rx := ""                  ## the reactor the live props read
var _glow_mat: StandardMaterial3D = null
var _glow_light: OmniLight3D = null
var _gauge_mat: ShaderMaterial = null
var _pts: Array = []           ## world points the hero view keeps in frame (the key props)
var _used: Array = []          ## slots already taken (world)

static func feed_colors(lid: String) -> Array:
	var r: Array = []
	for k in FEEDS.get(lid, []): r.append(CHEM[k])
	return r

## The paint of feed rack i (in unit order) on a library stage.
static func feed_color(lid: String, i: int, fallback: Color) -> Color:
	var a: Array = FEEDS.get(lid, [])
	return CHEM[a[i]] if i < a.size() else fallback

# ---- the contract ------------------------------------------------------------------------------------------------------------------------------
func build(gw: GenWorld, lid: String) -> void:
	_g = gw; _lid = lid; _pts = []; _used = []; read = {}
	var old := gw.plant.get_node_or_null("LibDressing")
	if old != null: old.name = "LibDressingGone"   # the last rebuild's is queued for freeing: free the name for the new one
	root = Node3D.new(); root.name = "LibDressing"; root.set_meta("stage", lid); gw.plant.add_child(root)
	var feeds := _ids("feed"); var rx := _ids("eq_reactor")
	_rx = rx[0] if not rx.is_empty() else ""
	match lid:   # feed-side props stand from the start (the open view frames the feeds)
		"LIB_CYCLOHEXANE": if feeds.size() > 1: _h2_bullets(_slot([_at(feeds[1]) + Vector3(2.6, 0, 0.2), _at(feeds[1]) + Vector3(0, 0, 2.4)], 0.6))
		"LIB_DME": if not feeds.is_empty(): _day_tank(_slot([_at(feeds[0]) + Vector3(2.6, 0, 0.7), _at(feeds[0]) + Vector3(0, 0, 2.6)], 0.6))
	if _rx == "": return   # the rest dresses the reactor and what follows it
	var R := _at(_rx)
	var tk := _ids("product")
	var T := _at(tk[0]) if not tk.is_empty() else R + Vector3(8.1, 0, 0)
	var dx := signf(T.x - R.x) if absf(T.x - R.x) > 0.5 else 1.0
	var down := [R + Vector3(dx * 3.4, 0, 0), R + Vector3(dx * 3.2, 0, 2.4), R + Vector3(-dx * 3.4, 0, 0), R + Vector3(0, 0, 3.4)]   # between the reactor and the tank, else beside it
	var up := [R + Vector3(-dx * 3.4, 0, -0.6), R + Vector3(-dx * 3.4, 0, 0.4), R + Vector3(dx * 3.4, 0, 0), R + Vector3(0, 0, 3.4)]   # on the feed side
	match lid:
		"LIB_STYRENE":
			_superheater(_slot(up, 0.8))
			var d := _slot(down, 0.8)
			_condenser(d + Vector3(0, 0, -0.5)); _three_phase(d + Vector3(0, 0, 1.8))
		"LIB_ETHYL_ACETATE":
			_agitator(R); _column(_slot(down, 0.8))
		"LIB_CYCLOHEXANE":
			_flanges(R); _psv(R + Vector3(0.45, 0, -0.35)); _cooler("ProductCooler", _slot(down, 0.8))
		"LIB_DME":
			_jacket(R); _cooler("ReactorCooler", _slot(down, 0.8), true)
		"LIB_ETHYLBENZENE":
			_recycle_drum(_slot(up, 0.8)); _cooler("Cooler", _slot(down, 0.8))
		"LIB_PROPYLENE":
			_fuel_gas()
		"LIB_ETHYLENE":
			_furnace(_slot(up, 0.8)); _quench(_slot(down, 0.8))
		"LIB_ISOBUTENE":
			_vacuum_skid(_slot(down, 0.8), R, dx)

func live(gw: GenWorld, info: Dictionary, st: Dictionary, running: bool) -> void:
	_g = gw; read = {}
	if _rx == "": return
	var s: Dictionary = st.get(str(gw._out.get(_rx, "")), {})
	read.T = float(s.get("T", 0.0)); read.p_bar = float(s.get("P", 0.0)) / 1e5
	var need_q: bool = running and _lid in ["LIB_STYRENE", "LIB_DME", "LIB_PROPYLENE"]   # the snapshot carries no duty: the unit card does (one query per unit, only where a prop shows it)
	read.q_mw = _duty(gw, _rx) if need_q else 0.0
	var hq := 0.0
	if need_q and _lid == "LIB_PROPYLENE":
		for id in _ids("heater"): hq += _duty(gw, id)
	read.heat_mw = hq
	if _glow_mat != null:
		var e := 0.0; var col := ORANGE
		match _lid:
			"LIB_STYRENE": if running and float(read.q_mw) > 0.0: e = clampf(0.35 + float(read.q_mw) / 3.0, 0.0, 1.5)   # the superheater fires to carry the reactor's duty into the steam
			"LIB_ETHYLENE":
				var bb: Array = gw._blackbody(float(read.T)) if running else [Color(0.55, 0.07, 0.02), 0.0]   # the coils glow at the gas's outlet temperature
				col = bb[0]; e = float(bb[1])
		_glow_mat.emission = col; _glow_mat.emission_energy_multiplier = e
		_glow_mat.albedo_color = Color(0.5, 0.52, 0.55).lerp(Color(0.14, 0.12, 0.12), e / 1.5)
		if _glow_light != null: _glow_light.light_energy = e * 1.4; _glow_light.light_color = col.lerp(ORANGE, 0.5)
	if _gauge_mat != null:
		var v := 0.0
		match _lid:
			"LIB_ISOBUTENE": v = float(read.p_bar) / 2.0            # vacuum gauge, 0-2 bar(a)
			"LIB_CYCLOHEXANE": v = float(read.p_bar) / 40.0          # reactor pressure, 0-40 bar
			"LIB_DME": v = absf(float(read.q_mw)) / 2.0              # cooling water return: warmer the more heat the cooler takes out
			"LIB_PROPYLENE": v = hq / 4.0                            # fuel gas to the reheat burners
		_gauge_mat.set_shader_parameter("value", clampf(v, 0.0, 1.0) if running else 0.0)

## The unit's heat duty (MW) from the engine's unit card (results.info.Q, W); 0 when it has none.
func _duty(gw: GenWorld, id: String) -> float:
	if gw.app == null or gw.app.b == null: return 0.0
	var c = gw.app.b.q("unitCard", [id])
	if not (c is Dictionary) or not ((c as Dictionary).get("results") is Dictionary): return 0.0
	var inf = (c.results as Dictionary).get("info", {})
	return float((inf as Dictionary).get("Q", 0.0)) / 1e6 if inf is Dictionary else 0.0

func glow_e() -> float: return _glow_mat.emission_energy_multiplier if _glow_mat != null else 0.0

## The hero view of a stage whose reactor stands: the reactor (propylene: the middle bed and the heater before it), from the stage's own side.
func hero(by: Dictionary) -> Dictionary:
	if not by.has("eq_reactor") or not HERO.has(_lid): return {}
	var r: Array = by.eq_reactor
	var rid: String = r[r.size() / 2] if _lid == "LIB_PROPYLENE" else r[0]
	var extra: Array = []
	if _lid == "LIB_PROPYLENE" and by.has("heater"):   # the reheat furnace that feeds this bed
		var best := 1e9; var hb := ""
		for h in by.heater:
			var d := _at(h).distance_to(_at(rid))
			if d < best: best = d; hb = h
		if hb != "": extra = [hb]
	var c: Array = HERO[_lid]
	return {"ids": [rid], "yaw": float(c[0]) * PI, "front": false, "frac": float(c[1]), "extra_ids": extra, "third": true, "pitch": float(c[2]), "tside": float(c[3]), "lift": 0.0, "extra_pts": _pts, "fixed": _lid != "LIB_PROPYLENE"}   # propylene's tall furnaces keep the sweep round them

# ---- placement -----------------------------------------------------------------------------------------------------------------------------------
func _ids(ty: String) -> Array:
	var r: Array = []
	for id in _g._types: if str(_g._types[id]) == ty: r.append(str(id))
	r.sort()
	return r

func _at(id: String) -> Vector3: return _g._at[id]

## The first candidate clear of every unit's footprint (by `pad`) and of the props already placed; the first one if none is.
func _slot(cands: Array, pad: float) -> Vector3:
	for p in cands:
		var ok: bool = _g._free(p, pad)
		for q in _used: if (q as Vector3).distance_to(p) < 2.6: ok = false
		if ok: _used.append(p); return p
	_used.append(cands[0]); return cands[0]

func _grp(nm: String, p: Vector3) -> Node3D:
	var n := Node3D.new(); n.name = nm; n.position = p; root.add_child(n); return n

## Keep a prop's box (half-widths hx, hz, height h round its floor point) in the hero frame.
func _key(n: Node3D, hx: float, hz: float, h: float) -> void:
	for x in [-hx, hx]: for z in [-hz, hz]: _pts.append(n.position + Vector3(x, 0, z)); _pts.append(n.position + Vector3(x, h, z))

## GenWorld's model helpers that draw into the plant node: run one, then move what it drew under the prop's group.
func _adopt(n: Node3D, f: Callable) -> void:
	var k0 := _g.plant.get_child_count()
	f.call()
	var kids := _g.plant.get_children().slice(k0)
	for k in kids:
		(k as Node).reparent(n, false)
		if k is Node3D: (k as Node3D).position -= n.position

var _metal_m: Material = null
func _metal() -> Material:   # painted steel for the small vessels (the hall's scanned stainless reads near black on a small shell)
	if _metal_m == null: _metal_m = _g._coat(Color(0.6, 0.62, 0.63), 0.3, 0.45, 0.4, 0.45)
	return _metal_m

func _glowmat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.52, 0.55); m.metallic = 0.5; m.roughness = 0.45
	m.emission_enabled = true; m.emission = ORANGE; m.emission_energy_multiplier = 0.0
	_glow_mat = m; return m

func _lamp(p: Vector3, rng: float) -> void:   # the stage's one omni light (a fire's glow on the floor), off until live() lights it
	var l := OmniLight3D.new(); l.name = "FireGlow"; l.light_color = ORANGE; l.light_energy = 0.0; l.light_specular = 0.0; l.omni_range = rng; l.shadow_enabled = false
	l.position = p; root.add_child(l); _glow_light = l

func _gauge(n: Node3D, local: Vector3, facing: Vector3) -> void:   # a dial on the prop, read by live()
	_gauge_mat = _g._gauge(n.position + local, facing, root, 0.0, 0.12)
	var gn := root.get_child(root.get_child_count() - 1) as Node3D
	var gx := gn.transform; root.remove_child(gn); n.add_child(gn); gx.origin -= n.position; gn.transform = gx

func _legs(n: Node3D, hx: float, hz: float, h: float, mat: Material) -> void:
	for x in [-hx, hx]:
		for z in [-hz, hz]:
			_g._box(Vector3(0.12, h, 0.12), Vector3(x, h * 0.5, z), mat, n); _g._box(Vector3(0.26, 0.02, 0.26), Vector3(x, 0.01, z), mat, n)

## A horizontal capsule (a bullet tank or drum) along x.
func _bullet(n: Node3D, c: Vector3, r: float, L: float, mat: Material) -> void:
	_g._cyl(r, L, c, mat, n, -1.0, 28).rotation_degrees.z = 90
	for s in [-1.0, 1.0]: _g._sph(r, c + Vector3(s * L * 0.5, 0, 0), mat, n)

# ---- styrene: steam superheater, condenser, three-phase separator -------------------------------------------------------------------------------
func _superheater(p: Vector3) -> void:
	var n := _grp("Superheater", p)
	var M := _g.M
	_legs(n, 0.7, 0.55, 0.5, M.steel_dull)
	_g._box(Vector3(1.6, 2.2, 1.3), Vector3(0, 1.6, 0), M.heat_paint, n)                         # the radiant box
	_g._box(Vector3(1.66, 0.06, 1.36), Vector3(0, 0.53, 0), M.steel_dull, n)                     # the floor plate
	var gm := _glowmat()
	for x in [-0.4, 0.4]: _g._box(Vector3(0.24, 0.18, 0.03), Vector3(x, 1.05, 0.66), gm, n)     # peep windows on the front: the fire
	_g._box(Vector3(1.4, 0.06, 0.03), Vector3(0, 0.62, 0.66), gm, n)                              # the burner row's glow under the box
	_g._box(Vector3(1.2, 0.55, 1.0), Vector3(0, 2.98, 0), M.steel_dull, n)                       # the convection section
	_g._cyl(0.2, 1.9, Vector3(0, 4.2, 0), M.rust, n, 0.18, 20)                                    # the stack
	_g._cyl(0.27, 0.12, Vector3(0, 3.3, 0), M.steel_dull, n, -1.0, 20)                           # its damper collar
	for z in [-0.25, 0.25]: _g._seg(Vector3(0.6, 3.0, z), Vector3(1.15, 3.0, z), 0.07, M.clad, n)   # steam in, superheated steam out (toward the mixer)
	_g._flange(Vector3(1.15, 3.0, 0.25), Vector3.RIGHT, 0.07, n); _g._flange(Vector3(1.15, 3.0, -0.25), Vector3.RIGHT, 0.07, n)
	_lamp(p + Vector3(0, 1.0, 1.3), 3.2)
	_key(n, 0.9, 0.7, 5.1)

func _condenser(p: Vector3) -> void:
	var n := _grp("Condenser", p)
	_adopt(n, func() -> void: _g._exchanger(p, 2.0, 0.32, _g.M.enamel_green, true))

func _three_phase(p: Vector3) -> void:   # a horizontal decanter: off-gas off the top, styrene-rich oil over the weir, water from the boot
	var n := _grp("ThreePhaseSeparator", p)
	var M := _g.M
	_bullet(n, Vector3(0, 0.95, 0), 0.42, 1.8, _g._coat(Color(0.56, 0.58, 0.58), 0.35, 0.5, 0.45, 0.4))   # painted, not the mirror stainless (it read black)
	for x in [-0.6, 0.6]: _g._box(Vector3(0.2, 0.62, 0.7), Vector3(x, 0.31, 0), M.paint_grey, n)   # saddles
	_g._cyl(0.17, 0.42, Vector3(0.55, 0.4, 0), _metal(), n, -1.0, 20)                                 # the water boot
	var water := _g._coat(Color(0.2, 0.36, 0.62)); var oil := _g._coat(Color(0.7, 0.5, 0.15)); var gas := _g._coat(Color(0.62, 0.63, 0.62))
	_g._seg(Vector3(-0.55, 1.3, 0), Vector3(-0.55, 1.75, 0), 0.05, gas, n); _g._flange(Vector3(-0.55, 1.75, 0), Vector3.UP, 0.05, n)   # off-gas
	_g._seg(Vector3(1.32, 0.75, 0), Vector3(1.75, 0.75, 0), 0.06, oil, n); _g._flange(Vector3(1.75, 0.75, 0), Vector3.RIGHT, 0.06, n)   # styrene-rich oil
	_g._seg(Vector3(0.55, 0.19, 0), Vector3(0.55, 0.19, 0.5), 0.045, water, n); _g._flange(Vector3(0.55, 0.19, 0.5), Vector3.BACK, 0.045, n)   # water
	_g._seg(Vector3(-1.2, 1.1, 0), Vector3(-1.2, 1.1, -0.9), 0.07, M.steel_dull, n)               # in from the condenser
	_key(n, 1.4, 0.5, 1.8)

# ---- ethyl acetate: a stirred liquid reactor and a short column ---------------------------------------------------------------------------------
func _agitator(R: Vector3) -> void:   # the converter's top head is at 6.5-7.0 m (gen_world _converter: base 0.9, shell 5.6)
	var n := _grp("Agitator", R)
	var M := _g.M
	var drive := _g._coat(Color(0.27, 0.34, 0.41), 0.2, 0.25, 0.5, 0.25); var motor := _g._coat(Color(0.2, 0.3, 0.27), 0.18, 0.2, 0.5, 0.2)
	_g._cyl(0.34, 0.4, Vector3(0, 7.15, 0), M.steel_dull, n, -1.0, 28)                            # the mounting nozzle and lantern
	_g._cyl(0.42, 0.06, Vector3(0, 7.38, 0), M.steel_dull, n, -1.0, 28)
	_g._box(Vector3(0.6, 0.46, 0.52), Vector3(0, 7.64, 0), drive, n)                               # the gearbox
	_g._cyl(0.25, 0.8, Vector3(0, 8.27, 0), motor, n, -1.0, 28)                                    # the motor, standing
	for f in 12: var a := TAU * f / 12.0; _g._box(Vector3(0.03, 0.7, 0.06), Vector3(cos(a) * 0.27, 8.25, sin(a) * 0.27), motor, n).rotation.y = -a   # its fins
	_g._cyl(0.26, 0.14, Vector3(0, 8.74, 0), M.black, n, -1.0, 28)                                # fan cowl
	_g._box(Vector3(0.2, 0.18, 0.16), Vector3(0, 8.2, 0.33), motor, n)                             # terminal box, to the front
	_key(n, 0.5, 0.5, 8.9)

func _column(p: Vector3) -> void:   # the ester leaves wet with water and acid: a short tower before the tank
	var n := _grp("Column", p)
	var M := _g.M
	var top: float = _g._vessel(Vector3.ZERO, 0.42, 4.4, M.clad, n, {"base": 1.0, "clad": true, "manway_ang": PI * 0.5 + 0.12, "davit_side": -1.0})   # jacketed like the hall's other towers; no platform (a 2 m ring dwarfed it)
	_bullet(n, Vector3(0.0, 0.55, 1.05), 0.26, 1.0, M.clad)                                       # the reboiler at its foot
	_g._seg(Vector3(0, 0.75, 0.7), Vector3(0, 1.2, 0.36), 0.06, M.clad, n)
	_g._seg(Vector3(0, top + 0.45, 0), Vector3(0.75, top + 0.45, 0), 0.07, M.clad, n)           # the overhead vapour line to the condenser
	_g._seg(Vector3(0.75, top + 0.45, 0), Vector3(0.75, 1.6, 0), 0.07, M.clad, n)
	_bullet(n, Vector3(0.75, 1.25, -0.2), 0.24, 0.8, _metal())                                        # the reflux drum
	_g._box(Vector3(0.12, 1.0, 0.5), Vector3(0.75, 0.5, -0.2), M.paint_grey, n)
	_key(n, 1.0, 1.0, top + 0.6)

# ---- cyclohexane: hydrogen bullets, a thick-walled reactor with its relief valve, a product cooler -----------------------------------------------
func _h2_bullets(p: Vector3) -> void:
	var n := _grp("HydrogenBullets", p)
	var M := _g.M
	var red := _g._coat(CHEM.hydrogen, 0.4, 0.4, 0.45, 0.2)
	for x in [-1.0, 1.0]: for z in [-0.75, 0.75]: _g._box(Vector3(0.1, 1.6, 0.1), Vector3(x, 0.8, z), M.galv, n)   # the frame
	for y in [0.32, 1.02]: for z in [-0.75, 0.75]: _g._box(Vector3(2.1, 0.08, 0.08), Vector3(0, y, z), M.galv, n)
	for q in [[0.55, -0.4], [0.55, 0.4], [1.25, 0.0]]: _bullet(n, Vector3(0, float(q[0]), float(q[1])), 0.3, 1.5, red)   # three bullets, two low and one on top
	_g._seg(Vector3(-1.2, 0.55, -0.4), Vector3(-1.2, 1.25, 0.0), 0.03, M.brass, n); _g._seg(Vector3(-1.2, 0.55, 0.4), Vector3(-1.2, 1.25, 0.0), 0.03, M.brass, n)   # the manifold
	_g._seg(Vector3(-1.2, 1.25, 0.0), Vector3(-1.2, 1.7, 0.0), 0.04, M.brass, n); _g._cyl(0.06, 0.1, Vector3(-1.2, 1.75, 0.0), M.red, n, -1.0, 12)
	_key(n, 1.3, 0.9, 1.8)

func _flanges(R: Vector3) -> void:   # heavy girth flanges and stud rings: a vessel built for the pressure that drives 4 mol of gas into 1
	var n := _grp("PressureFlanges", R)
	var M := _g.M
	for y in [1.15, 6.25]:
		_g._cyl(1.16, 0.2, Vector3(0, y, 0), M.steel_dull, n, -1.0, 48)
		for k in 24: var a := TAU * k / 24.0; _g._cyl(0.024, 0.34, Vector3(cos(a) * 1.11, y, sin(a) * 1.11), M.black, n, -1.0, 6)
	for a in [PI * 0.25, PI * 0.85]: _g._box(Vector3(0.06, 4.6, 0.04), Vector3(cos(a) * 1.04, 3.7, sin(a) * 1.04), M.seam, n).rotation.y = -a   # thick long seams
	_key(n, 1.2, 1.2, 7.0)

func _psv(p: Vector3) -> void:   # the relief valve on the top head, its tailpipe up
	var n := _grp("ReliefValve", p)
	var M := _g.M
	var red := _g._coat(Color(0.62, 0.12, 0.08), 0.3, 0.3, 0.45, 0.2)
	_g._seg(Vector3(0, 6.86, 0), Vector3(0, 7.12, 0), 0.07, M.steel_dull, n); _g._flange(Vector3(0, 7.12, 0), Vector3.UP, 0.07, n)
	_g._cyl(0.11, 0.24, Vector3(0, 7.3, 0), red, n, -1.0, 16)
	_g._cyl(0.065, 0.42, Vector3(0, 7.63, 0), red, n, 0.05, 16)                                    # the spring bonnet
	_g._cyl(0.03, 0.1, Vector3(0, 7.89, 0), M.steel_dull, n, -1.0, 8)
	_g._seg(Vector3(0, 7.3, 0), Vector3(0.36, 7.3, 0), 0.06, M.steel_dull, n)
	_g._seg(Vector3(0.36, 7.3, 0), Vector3(0.36, 8.7, 0), 0.06, M.steel_dull, n)                 # the tailpipe
	_key(n, 0.4, 0.2, 8.7)

func _cooler(nm: String, p: Vector3, gauge := false) -> void:
	var n := _grp(nm, p)
	_adopt(n, func() -> void: _g._exchanger(p, 2.2, 0.34, _g.M.enamel_green, true))
	if gauge: _gauge(n, Vector3(-1.5, 1.85, 0.25), Vector3.BACK)
	_key(n, 1.6, 0.5, 1.5)

# ---- DME: the cooling jacket and the methanol day tank ------------------------------------------------------------------------------------------
func _jacket(R: Vector3) -> void:   # half-pipe coils round the shell, in and out on cooling water: the lever is a cooler reactor
	var n := _grp("CoolingJacket", R)
	var M := _g.M
	var y := 1.4
	while y < 6.2:
		if y < 2.05 or y > 2.75: _g._torus(1.05, 0.045, Vector3(0, y, 0), M.paint_green, n)   # leave the reading band clear
		y += 0.42
	for a in [PI * 0.62, PI * 0.38]:
		var d := Vector3(cos(a), 0, sin(a))
		_g._seg(d * 1.05 + Vector3(0, 1.3, 0), d * 1.05 + Vector3(0, 6.1, 0), 0.06, M.paint_green, n)   # the coil headers
	_g._seg(Vector3(cos(PI * 0.62), 0, sin(PI * 0.62)) * 1.05 + Vector3(0, 1.3, 0), Vector3(cos(PI * 0.62), 0, sin(PI * 0.62)) * 1.6 + Vector3(0, 1.3, 0), 0.06, M.paint_green, n)
	_key(n, 1.1, 1.1, 6.2)

func _day_tank(p: Vector3) -> void:
	var n := _grp("MethanolDayTank", p)
	var M := _g.M
	var paint := _g._coat(Color(0.5, 0.56, 0.58), 0.4, 0.6, 0.5, 0.2)
	_g._vessel(Vector3.ZERO, 0.7, 1.7, paint, n, {"legs": true, "base": 0.5})
	_g._cyl(0.712, 0.22, Vector3(0, 1.6, 0), _g._coat(CHEM.methanol), n, -1.0, 36)                   # the methanol band
	for q in [[0.0, 1.1, 2.2, 0.08], [0.0, -1.1, 2.2, 0.08], [1.1, 0.0, 0.08, 2.2], [-1.1, 0.0, 0.08, 2.2]]:   # a low bund kerb round it
		_g._box(Vector3(float(q[2]), 0.3, float(q[3])), Vector3(float(q[0]), 0.15, float(q[1])), _g._flat(Color(0.5, 0.49, 0.47), 0.0, 0.9), n)
	_key(n, 1.1, 1.1, 3.0)

# ---- ethylbenzene: the benzene recycle drum -----------------------------------------------------------------------------------------------------
func _recycle_drum(p: Vector3) -> void:   # the excess benzene, separated and pumped back to the mixer: the lever is how much goes round
	var n := _grp("BenzeneRecycleDrum", p)
	var M := _g.M
	_bullet(n, Vector3(0, 1.05, 0), 0.5, 1.9, _metal())
	for x in [-0.65, 0.65]: _g._box(Vector3(0.22, 0.7, 0.8), Vector3(x, 0.35, 0), M.paint_grey, n)
	_g._cyl(0.512, 0.2, Vector3(0, 1.05, 0), _g._coat(CHEM.benzene), n, -1.0, 32).rotation_degrees.z = 90   # the benzene band
	var pc := _g._coat(Color(0.27, 0.34, 0.41), 0.2, 0.25, 0.5, 0.25)
	_g._cyl(0.18, 0.3, Vector3(0.35, 0.3, 0.85), pc, n, -1.0, 16); _g._cyl(0.15, 0.45, Vector3(0.75, 0.3, 0.85), _g._coat(Color(0.2, 0.3, 0.27)), n, -1.0, 16).rotation_degrees.z = 90   # the recycle pump and motor
	_g._seg(Vector3(-0.9, 0.7, 0), Vector3(-0.9, 0.3, 0.85), 0.05, M.steel_dull, n); _g._seg(Vector3(-0.9, 0.3, 0.85), Vector3(0.2, 0.3, 0.85), 0.05, M.steel_dull, n)
	_g._seg(Vector3(0.35, 0.45, 0.85), Vector3(0.35, 2.4, 0.85), 0.06, M.steel_dull, n)          # the return line up toward the mixer
	_key(n, 1.3, 0.9, 2.4)

# ---- propylene: the reheat furnaces' fuel gas -----------------------------------------------------------------------------------------------------
func _fuel_gas() -> void:   # every reheat furnace burns fuel: a knock-out drum and a low header with a riser to each furnace's burners
	var hs := _ids("heater")
	if hs.is_empty(): return
	var h0 := _at(hs[0])
	var p := _slot([h0 + Vector3(-0.6, 0, 3.4), h0 + Vector3(-0.6, 0, -2.6), h0 + Vector3(-3.0, 0, 0)], 0.5)
	var n := _grp("FuelGasDrum", p)
	var M := _g.M
	_g._cyl(0.36, 1.3, Vector3(0, 1.25, 0), _metal(), n, -1.0, 24)
	for s in [-1.0, 1.0]: _g._sph(0.36, Vector3(0, 1.25 + s * 0.65, 0), _metal(), n, false)
	_legs(n, 0.24, 0.24, 0.6, M.paint_grey)
	_gauge(n, Vector3(0, 1.3, 0.42), Vector3.BACK)
	_key(n, 0.5, 0.5, 2.3)
	var hd := _grp("FuelGasHeader", p)
	# Bug 180 (hand play 8): the header ran straight along the drum's line, through the beds standing between the furnaces. It now runs on the floor
	# 0.7 m clear of every unit's footprint along its span, in front of them or, where a bed stands in front of a furnace, behind them; a leg joins the
	# drum to it, and each riser reaches its furnace's face along a line no other unit stands on.
	var x0 := 0.0; var x1 := 0.0
	for h in hs: x0 = minf(x0, (_at(h) - p).x); x1 = maxf(x1, (_at(h) - p).x)
	var zf := -1e9; var zb := 1e9
	for id in _g._at:
		var e: Array = _g._ext(str(_g._types[id])); var c: Vector3 = _at(str(id)) - p
		if c.x + float(e[1]) > x0 - 2.5 and c.x + float(e[0]) < x1 + 2.5: zf = maxf(zf, c.z + float(e[3])); zb = minf(zb, c.z + float(e[2]))
	var plan := {}   # heater -> [riser x, face z]
	var hz := 0.0
	for side in [maxf(zf + 0.7, 0.0), minf(zb - 0.7, 0.0)]:
		hz = side; plan = {}
		var lx := _leg_x(p, hz); var ok := not is_nan(lx)   # the drum's leg
		for h in hs:
			var c := _at(h) - p
			var ez := c.z + 2.35 if hz > c.z else c.z - 1.55   # the furnace's face toward the header (heater footprint z -1.5 to +2.3), 5 cm off it
			var rx := c.x; var free := false
			for k in 15:   # the furnace's centre line first, then out along its width
				var cx: float = c.x + 0.25 * ((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
				if cx < c.x - 1.5 or cx > c.x + 2.0: continue
				if _riser_free(p, h, cx, ez, hz): rx = cx; free = true; break
			ok = ok and free
			plan[h] = [rx, ez]
		plan["leg"] = 0.0 if is_nan(lx) else lx
		if ok: break
	var lg: float = plan.leg
	if absf(lg) > 0.01: _g._seg(Vector3(0, 0.4, 0), Vector3(lg, 0.4, 0), 0.07, M.yellow, hd)   # the drum's outlet, out to a clear lane
	if absf(hz) > 0.01: _g._seg(Vector3(lg, 0.4, 0), Vector3(lg, 0.4, hz), 0.07, M.yellow, hd)   # and along it to the header
	x0 = minf(x0, lg); x1 = maxf(x1, lg)
	for h in hs:
		var rx: float = plan[h][0]; var ez: float = plan[h][1]
		_g._seg(Vector3(rx, 0.4, hz), Vector3(rx, 0.4, ez), 0.05, M.yellow, hd); _g._seg(Vector3(rx, 0.4, ez), Vector3(rx, 0.9, ez), 0.05, M.yellow, hd)
		_g._valve(Vector3(rx, 0.4, (ez + hz) * 0.5), Vector3(0, 0, 1), 0.05, hd)
		x0 = minf(x0, rx); x1 = maxf(x1, rx)
	_g._seg(Vector3(x0, 0.4, hz), Vector3(x1, 0.4, hz), 0.07, M.yellow, hd)
	var x := x0
	while x <= x1: _g._box(Vector3(0.12, 0.3, 0.4), Vector3(x, 0.15, hz), M.paint_grey, hd); x += 3.0   # sleepers

## The x (relative to p) of a clear lane for the drum's leg: out from the drum along x at its own z, then along z to the header; NAN if none within 6 m.
func _leg_x(p: Vector3, hz: float) -> float:
	for k in 49:
		var lx: float = 0.25 * ((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		if _riser_free(p, "", lx, 0.0, hz) and _cross_free(p, 0.0, lx): return lx
	return NAN

## True when a run along x at the drum's z (relative to p) from xa to xb crosses no unit's footprint.
func _cross_free(p: Vector3, xa: float, xb: float) -> bool:
	for id in _g._at:
		var e: Array = _g._ext(str(_g._types[id])); var c: Vector3 = _at(str(id)) - p
		if 0.0 > c.z + float(e[2]) - 0.1 and 0.0 < c.z + float(e[3]) + 0.1 and minf(xa, xb) < c.x + float(e[1]) and maxf(xa, xb) > c.x + float(e[0]): return false
	return true

## True when a run at x = rx (relative to p) from the header (z = hz) to z = ez crosses no unit's footprint but its own furnace's ("" for none).
func _riser_free(p: Vector3, own: String, rx: float, ez: float, hz: float) -> bool:
	for id in _g._at:
		if str(id) == own: continue
		var e: Array = _g._ext(str(_g._types[id])); var c: Vector3 = _at(str(id)) - p
		if rx > c.x + float(e[0]) - 0.1 and rx < c.x + float(e[1]) + 0.1 and minf(ez, hz) < c.z + float(e[3]) and maxf(ez, hz) > c.z + float(e[2]): return false
	return true

# ---- ethylene: the cracking furnace and the quench exchanger ------------------------------------------------------------------------------------
func _furnace(p: Vector3) -> void:
	var n := _grp("CrackingFurnace", p)
	var M := _g.M
	var gm := _glowmat()
	_g._box(Vector3(2.2, 0.4, 1.4), Vector3(0, 0.2, 0), M.steel_dull, n)                         # the burner floor
	_g._box(Vector3(2.2, 2.6, 0.2), Vector3(0, 1.7, -0.6), M.refractory, n)                      # the back wall, refractory
	for x in [-1.0, 1.0]: _g._box(Vector3(0.2, 2.6, 1.4), Vector3(x, 1.7, 0), M.heat_paint, n)   # the side walls
	_g._box(Vector3(2.2, 0.3, 1.4), Vector3(0, 3.15, 0), M.heat_paint, n)                        # the roof
	_g._box(Vector3(1.8, 0.6, 0.2), Vector3(0, 0.7, 0.6), M.heat_paint, n)                       # the front sill; above it the open sight of the coils
	for k in 5:   # the coil: five vertical passes with return bends at the top
		var x := -0.64 + k * 0.32
		_g._seg(Vector3(x, 0.5, -0.15), Vector3(x, 2.85, -0.15), 0.055, gm, n)
		if k < 4:
			var by := 2.85 if k % 2 == 0 else 0.5
			_g._seg(Vector3(x, by, -0.15), Vector3(x + 0.32, by, -0.15), 0.05, gm, n)
	for x in [-0.6, -0.2, 0.2, 0.6]: _g._cyl(0.08, 0.1, Vector3(x, 0.45, 0.3), M.refractory, n, -1.0, 12)   # floor burners
	_g._box(Vector3(1.6, 0.7, 1.0), Vector3(0, 3.65, 0), M.steel_dull, n)                       # the convection section
	_g._cyl(0.26, 1.6, Vector3(0, 4.8, 0), M.rust, n, 0.24, 20)                                    # the stack
	_lamp(p + Vector3(0, 1.5, 1.1), 3.4)
	_key(n, 1.1, 0.7, 5.6)

func _quench(p: Vector3) -> void:   # the cracked gas must be cooled at once or it reacts on: a transfer-line exchanger raising steam
	var n := _grp("QuenchExchanger", p)
	var M := _g.M
	_legs(n, 0.3, 0.3, 0.55, M.paint_grey)
	_g._cyl(0.3, 2.0, Vector3(0, 1.55, 0), _metal(), n, -1.0, 24)
	_g._cyl(0.12, 0.4, Vector3(0, 2.75, 0), _metal(), n, 0.3, 24)                                     # the inlet cone
	_g._seg(Vector3(0, 2.95, 0), Vector3(-0.9, 2.95, 0), 0.1, M.clad, n)                         # from the furnace side
	_bullet(n, Vector3(0.0, 3.45, 0.55), 0.26, 1.2, _g._coat(Color(0.32, 0.42, 0.36)))           # the steam drum
	for z in [0.15, 0.3]: _g._seg(Vector3(0, 2.4, z), Vector3(0, 3.2, z + 0.25), 0.035, M.steel_dull, n)   # risers
	_g._seg(Vector3(0, 0.7, 0), Vector3(0.9, 0.7, 0), 0.08, M.steel_dull, n)                     # the cooled gas on toward the tank
	_key(n, 0.9, 0.8, 3.8)

# ---- isobutene: the vacuum skid on the reactor outlet -------------------------------------------------------------------------------------------
func _vacuum_skid(p: Vector3, R: Vector3, dx: float) -> void:   # the lever is the vacuum the plant pulls on the reactor: a liquid-ring pump and a steam ejector
	var n := _grp("VacuumSkid", p)
	var M := _g.M
	_g._box(Vector3(2.6, 0.14, 1.3), Vector3(0, 0.07, 0), _g._flat(Color(0.42, 0.41, 0.39), 0.0, 0.92), n)   # grout pad
	_g._box(Vector3(2.4, 0.12, 1.1), Vector3(0, 0.2, 0), _g._coat(Color(0.16, 0.17, 0.18), 0.25, 0.35, 0.6, 0.2), n)   # baseplate
	var pump := _g._coat(Color(0.27, 0.34, 0.41), 0.2, 0.25, 0.5, 0.25)
	_g._cyl(0.34, 0.55, Vector3(-0.55, 0.62, 0), pump, n, -1.0, 28).rotation_degrees.z = 90       # the liquid-ring pump
	var mo := _g._cyl(0.27, 0.8, Vector3(0.2, 0.56, 0), _g._coat(Color(0.2, 0.3, 0.27)), n, -1.0, 28); mo.rotation_degrees.z = 90   # its motor
	_g._cyl(0.2, 0.25, Vector3(-0.17, 0.56, 0), M.yellow, n, -1.0, 16).rotation_degrees.z = 90     # coupling guard
	_g._cyl(0.24, 0.9, Vector3(0.95, 0.85, 0.25), _metal(), n, -1.0, 20); _g._sph(0.24, Vector3(0.95, 1.3, 0.25), _metal(), n, true)   # the seal-liquid separator
	for x in [-0.9, 0.3]: _g._box(Vector3(0.08, 1.5, 0.08), Vector3(x, 0.95, -0.42), M.galv, n)   # the ejector stand
	_g._cyl(0.12, 0.35, Vector3(-0.75, 1.75, -0.42), _metal(), n, -1.0, 16).rotation_degrees.z = 90   # the ejector: steam chest, throat, diffuser
	_g._cyl(0.05, 0.55, Vector3(-0.3, 1.75, -0.42), _metal(), n, 0.13, 16).rotation_degrees.z = -90
	_g._cyl(0.13, 0.4, Vector3(0.15, 1.75, -0.42), _metal(), n, 0.05, 16).rotation_degrees.z = -90
	var edge := R.x + dx * 1.12 - p.x   # the suction line from the reactor's foot (its skirt's edge toward the skid)
	_g._seg(Vector3(-0.55, 0.96, 0), Vector3(-0.55, 1.2, 0), 0.07, M.steel_dull, n)
	_g._seg(Vector3(-0.55, 1.2, 0), Vector3(edge, 1.2, 0), 0.07, M.steel_dull, n)
	_gauge(n, Vector3(-1.15, 1.25, 0.5), Vector3.BACK)
	_g._box(Vector3(0.06, 1.15, 0.06), Vector3(-1.15, 0.6, 0.47), M.galv, n)
	_key(n, 1.3, 0.7, 2.0)
