class_name PhoneTier
extends RefCounted
## Phone quality tier (phone pass 2). On the Pixel 9a (Mali-G715) the title, the briefing and the hall ran at 40 fps with 50-70 ms spikes on the "compat" tier
## (auto_tier picks compat for a non-discrete adapter); the Career and the board halls (2000 draw calls, 400k primitives) ran at 31-41. The cost was measured with
## the debug FpsLog (gpu_ms from the viewport) and a set of switches (below): lights were the largest single cost (17.8 ms GPU on the title, 8.7 ms with every spot and
## omni light off), then render scale, then glow. `apply` runs at the end of LabWorld.set_quality on a phone (Android or iOS) and only trims; the desktop tiers never reach it.
## It adds a governor that watches the measured GPU time and steps down through three levels (light, then heavy, then heavy at a locked 30) when the scene needs it.
##   level 0  3D scale 0.8, FSR1, glow on, the 8 strongest lights, display rate (60)
##   level 1  3D scale 0.65, glow off, the 4 strongest lights
##   level 2  level 1 at a locked 30 fps (a steady 30 reads better than 41 that stutters)
## A scene starts at level 1 when its draw calls say it is heavy (a board hall, the Career), else at level 0; the governor steps down once a scene's GPU average over two
## seconds is above 12.5 ms and never steps back up within the scene (every level builds a new world, which starts again).
## Switches for one run (a debug session carries them as --env=CB_P_...=value):
##   CB_P_OFF=1 skip all of this (the old compat tier, for a baseline)     CB_P_LEVEL=0|1|2 pin a level (no governor)
##   CB_P_SCALE CB_P_GLOW=0|1 CB_P_LIGHTS=n CB_P_FPS=n CB_P_GLASS=0 CB_P_AA=none|fxaa|msaa2|fsr   override one knob of the level
static func on() -> bool: return OS.has_feature("android") or OS.has_feature("ios") or OS.get_environment("CB_PHONE_TIER") == "1"

static func f(name: String, def: float) -> float:
	var v := OS.get_environment(name)
	return float(v) if v != "" and v.is_valid_float() else def

static func s(name: String, def: String) -> String:
	var v := OS.get_environment(name)
	return v if v != "" else def

const GPU_LIMIT_MS := 12.5
const HEAVY_DRAWS := 1500
const LEVELS := [   # scale, glow, lights, fps cap (0 = the display's rate)
	{"scale": 0.8, "glow": true, "lights": 8, "fps": 0},
	{"scale": 0.65, "glow": false, "lights": 4, "fps": 0},
	{"scale": 0.65, "glow": false, "lights": 4, "fps": 30},
]

static func apply(w: Node3D, env: Environment, _t: String) -> void:
	if not on() or OS.get_environment("CB_P_OFF") == "1": return   # CB_P_OFF=1: the tier before this file (for measuring)
	var vp := w.get_viewport()
	var aa := s("CB_P_AA", "fsr")
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if aa == "fsr" else Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = Viewport.MSAA_2X if aa == "msaa2" else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	for n in w.find_children("*", "GPUParticles3D", true, false): (n as GPUParticles3D).amount_ratio = minf((n as GPUParticles3D).amount_ratio, 0.3)
	if s("CB_P_FOG", "") != "" and env != null: env.fog_enabled = s("CB_P_FOG", "1") == "1"
	if s("CB_P_GLASS", "1") == "0":
		for m in w.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh is BoxMesh and ((m as MeshInstance3D).mesh as BoxMesh).size.is_equal_approx(Vector3(60, 13.8, 0.03)): (m as MeshInstance3D).visible = false
	var old := w.get_node_or_null("PhoneGovernor")
	if old != null: old.queue_free()
	var g := Governor.new(); g.name = "PhoneGovernor"; g.world = w; g.env = env; w.add_child(g)

## Bug 118: with no touch for a few seconds the Pixel drops the panel to 30 Hz, and a static screen runs at 30 fps. The game asks the surface it draws on for 60 Hz
## (Surface.setFrameRate, Android 11+), through Godot's AndroidRuntime singleton and JavaClassWrapper; no Java in the export template. Once per run; logged in debug builds.
static var _asked := false
static func ask_frame_rate(hz := 60.0) -> String:
	if _asked or not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"): return "skip"
	_asked = true
	var rt = Engine.get_singleton("AndroidRuntime")
	var act = rt.getActivity() if rt != null else null
	if act == null: return "no activity"
	var root_v = act.getWindow().getDecorView()
	var sv = _find_surface(root_v, 0)
	if sv == null: return "no surface view (%s)" % ", ".join(PackedStringArray(trail.slice(0, 8)))
	var surf = sv.getHolder().getSurface()
	if surf == null: return "no surface"
	surf.setFrameRate(hz, 0)   # FRAME_RATE_COMPATIBILITY_DEFAULT
	return "asked %s for %.0f Hz" % [str(sv.getClass().getName()), hz]
static var trail: Array = []   ## debug: the view classes walked
static func _find_surface(v, depth: int):
	if v == null or depth > 10: return null
	var cn := str(v.getClass().getName())
	trail.append(cn)
	if cn.contains("SurfaceView") or cn.contains("GodotView") or cn.contains("RenderView"): return v
	var n = v.getChildCount() if (cn.contains("Layout") or cn.contains("DecorView") or cn.contains("ViewGroup") or cn.contains("Frame") or cn.contains("Content")) else 0
	for i in int(n if n != null else 0):
		var r = _find_surface(v.getChildAt(i), depth + 1)
		if r != null: return r
	return null

## Spends the light budget and steps the level. Lights come and go with every rebuild of the plant, so the budget is re-spent twice a second.
class Governor extends Node:
	var world: Node3D
	var env: Environment
	var level := 0
	var pinned := false
	var _t := 0.0
	var _acc := 0.0
	var _n := 0
	var _age := 0.0
	var _vp := RID()
	var _last_total := -1
	func _ready() -> void:
		var fr := PhoneTier.ask_frame_rate()
		if OS.is_debug_build() and fr != "skip": print("PhoneTier frame rate: ", fr)
		_vp = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_vp, true)
		var pin := int(PhoneTier.f("CB_P_LEVEL", -1.0))
		pinned = pin >= 0
		level = clampi(pin, 0, 2) if pinned else 0
		_apply()
	func _exit_tree() -> void:
		if Engine.max_fps != 0: Engine.max_fps = 0
	func _apply() -> void:
		var L: Dictionary = PhoneTier.LEVELS[level]
		var vp := get_viewport()
		var sc := PhoneTier.f("CB_P_SCALE", float(L.scale))
		vp.scaling_3d_scale = sc
		if sc >= 0.999: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		if env != null: env.glow_enabled = PhoneTier.s("CB_P_GLOW", "1" if L.glow else "0") == "1"
		Engine.max_fps = int(PhoneTier.f("CB_P_FPS", float(L.fps)))
		_spend()
		print("PHONE-TIER level %d: scale %.2f, glow %s, %d lights, fps cap %d" % [level, sc, str(env.glow_enabled) if env != null else "-", _lights(), Engine.max_fps])
	func _lights() -> int: return int(PhoneTier.f("CB_P_LIGHTS", float(PhoneTier.LEVELS[level].lights)))
	func _process(dt: float) -> void:
		_age += dt; _t -= dt
		if _t <= 0.0: _t = 0.5; _spend()
		if pinned or level >= 2 or _age < 3.0: return   # a new scene is loading for its first seconds: not measured
		_acc += RenderingServer.viewport_get_measured_render_time_gpu(_vp); _n += 1
		if _acc / maxf(_n, 1.0) > PhoneTier.GPU_LIMIT_MS and _n >= 60:
			level += 1; _acc = 0.0; _n = 0; _age = 3.0; _apply()
		elif _n >= 120: _acc = 0.0; _n = 0
		# a heavy scene (draw calls) starts a level down at once instead of waiting for the average
		if level == 0 and _age < 6.0 and int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)) > PhoneTier.HEAVY_DRAWS: level = 1; _acc = 0.0; _n = 0; _apply()
	## The N lights that matter most to the picture now (energy x reach, nearer the camera counts more) stay on; the rest are hidden and come back when they rank again.
	## Directional lights are never touched.
	func _spend() -> void:
		var n := _lights()
		var cam := get_viewport().get_camera_3d()
		var cp := cam.global_position if cam != null else Vector3.ZERO
		var rank := []
		for l in world.find_children("*", "Light3D", true, false):
			var li := l as Light3D
			if li is DirectionalLight3D: continue
			if li.has_meta("budget_off"): li.visible = true; li.remove_meta("budget_off")   # re-rank everyone, the hidden ones too
			if not li.visible or li.light_energy <= 0.001: continue
			var reach := 4.0
			if li is SpotLight3D: reach = (li as SpotLight3D).spot_range
			elif li is OmniLight3D: reach = (li as OmniLight3D).omni_range
			var d := li.global_position.distance_to(cp)
			rank.append([li.light_energy * minf(reach, 30.0) * minf(reach, 30.0) / (4.0 + d * d), li])
		rank.sort_custom(func(a, b): return a[0] > b[0])
		if rank.size() != _last_total: print("PHONE-TIER lights %d, kept %d" % [rank.size(), mini(n, rank.size())])
		_last_total = rank.size()
		for i in range(n, rank.size()):
			var li2 := rank[i][1] as Light3D
			li2.visible = false; li2.set_meta("budget_off", true)
