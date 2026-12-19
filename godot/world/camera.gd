class_name PlantCamera
extends Node3D
## The orthographic camera rig: 35 degree pitch, yaw in 90 degree steps (animated), three zoom presets plus smooth zoom, pan bounded to
## the plot. Inputs: mouse (wheel zoom, right/middle drag pan), keyboard (WASD/arrows pan, +/- zoom; Q/E come from main.gd), touch
## (EqGesture: one finger drags the ground, two fingers pinch about their centre and carry the ground with them, or twist a quarter turn; never both),
## pad via pad_move(). Emits `tapped` for a short touch. Touch moves the view directly (no easing: the ground stays under the finger).
signal tapped(pos: Vector2)
const PITCH := 35.0
const YAW0 := 45.0
const ZOOMS: Array[float] = [36.0, 56.0, 80.0]   # view height in metres
const ZMIN := 24.0
const ZMAX := 90.0
var world: Node                      # PlantWorld (input gating, plot size)
var cam: Camera3D
var yaw_step := 0
var zoom_i := 1
var pan_limit := Vector2(24.0, 16.0)
var _yaw := YAW0
var _yaw_to := YAW0
var _size := 56.0
var _size_to := 56.0
var _pan := Vector3.ZERO
var _pan_to := Vector3.ZERO
var _instant := true
var gesture := EqGesture.new()       # the fingers this view owns (see _input)
var _flick := false
var h_shift_px := 0.0
## Hall look attempt 3: the holo-table's lens. fov 0 is the orthographic rig (the classic look); fov > 0 a perspective lens at the same view height
## through the focus point (size = the height of the view where the camera looks at the ground), so fit, zoom, pan and size checks keep their meaning.
var fov := 0.0
var pitch := PITCH   ## degrees down
var v_shift_px := 0.0   ## +px = the bottom of the screen is covered (console): the view centres in the space above

func _init() -> void:
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = _size; cam.near = 0.5; cam.far = 700.0
	cam.position = Vector3(0, 0, 120.0); add_child(cam)
	gesture.twist_deg = 30.0
	gesture.tapped.connect(func(p: Vector2) -> void: tapped.emit(p))
	gesture.dragged.connect(_finger_drag); gesture.pinched.connect(_finger_pinch)
	gesture.twisted.connect(func(dir: int) -> void: rotate_view(-dir))

func _ready() -> void: cam.current = true

func yaw_degrees() -> float: return YAW0 + 90.0 * yaw_step

func set_lens(fov_deg: float, pitch_deg: float) -> void:
	fov = fov_deg; pitch = pitch_deg
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE if fov > 0.0 else Camera3D.PROJECTION_ORTHOGONAL
	if fov > 0.0: cam.fov = fov
	_instant = true
	if is_inside_tree(): apply()
## The lens's distance from the focus point.
func lens_dist() -> float: return _size * 0.5 / tan(deg_to_rad(fov) * 0.5) if fov > 0.0 else 120.0
func ortho_size() -> float: return cam.size
func pan_target() -> Vector3: return _pan_to

func rotate_view(dir: int) -> void:
	yaw_step = posmod(yaw_step + dir, 4); _yaw_to += 90.0 * dir

func set_yaw_step(i: int) -> void:
	yaw_step = posmod(i, 4); _yaw_to = YAW0 + yaw_off + 90.0 * yaw_step
	_yaw = _yaw_to

## Sweep 2 (Sigrid: every job opened on the same angle): a job's own side, a few tens of degrees off the quarter view. Quarter turns (Q/E, twist, stick)
## still step by 90 from it; yaw_degrees() still names the quarter. Applied at once (a new job's table is framed before it shows).
var yaw_off := 0.0
func set_job_yaw(off_deg: float, step := 0) -> void:
	yaw_off = off_deg; yaw_step = posmod(step, 4); _yaw_to = YAW0 + yaw_off + 90.0 * yaw_step; _yaw = _yaw_to

func set_zoom_index(i: int) -> void:
	zoom_i = clampi(i, 0, ZOOMS.size() - 1); _size_to = ZOOMS[zoom_i]

func zoom_step(dir: int) -> void:
	# nearest preset in the direction asked (dir > 0 = zoom in = smaller view)
	var best := zoom_i
	if dir > 0:
		for i in range(ZOOMS.size() - 1, -1, -1): if ZOOMS[i] < _size_to - 0.5: best = i; break
	else:
		for i in range(ZOOMS.size()): if ZOOMS[i] > _size_to + 0.5: best = i; break
	if best == zoom_i and ((dir > 0 and zoom_i == 0) or (dir < 0 and zoom_i == ZOOMS.size() - 1)): return
	set_zoom_index(best)

## The zoom buttons: a step of the view height from wherever the view is (a pinched or fitted size is not a preset, and a preset step could not move from it).
func zoom_by(f: float) -> void: set_size(_size_to * f)
func set_size(s: float) -> void: _size_to = clampf(s, ZMIN, ZMAX)
func look_at_ground(p: Vector3) -> void: _pan_to = Vector3(clampf(p.x, -pan_limit.x, pan_limit.x), 0, clampf(p.z, -pan_limit.y, pan_limit.y))
func pan_ground(d: Vector3) -> void: look_at_ground(_pan_to + d)
func snap() -> void: _instant = true

## Pan by a screen-space delta in logical pixels (drag the ground under the finger/cursor).
func pan_pixels(rel: Vector2) -> void:
	var mpp := _size / maxf(1.0, get_viewport().get_visible_rect().size.y)
	var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(_yaw)); var fwd := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw))
	pan_ground((-right * rel.x + fwd * rel.y / sin(deg_to_rad(pitch))) * mpp)
	_instant = false

## A GUI control (any that takes the mouse: a panel, a knob, the key switch) is under the cursor: the world camera must not zoom.
func _over_panel() -> bool:
	var h := get_viewport().gui_get_hovered_control()
	return h != null and h.is_visible_in_tree()

func _allowed() -> bool: return world != null and world.call("input_ok")

func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	# only a field that is being typed in owns the letter keys: a slider, list or button that merely kept focus must not freeze WASD (round 8: no pan on L09)
	if f is LineEdit: return (f as LineEdit).editable and (f as LineEdit).is_editing()
	if f is TextEdit: return (f as TextEdit).editable and (f as TextEdit).has_focus()
	return f is SpinBox

## Arrow keys belong to a focused slider / list / picker (they move its value); the letters never do.
func _arrows_taken() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is OptionButton or f is Slider or f is ItemList or f is Tree or f is TabBar

func _process(dt: float) -> void:
	var k := 1.0 - exp(-dt * 9.0)
	_yaw = lerpf(_yaw, _yaw_to, k); _pan = _pan.lerp(_pan_to, k)
	if absf(_size - _size_to) > 0.004: _size = lerpf(_size, _size_to, k)
	if _allowed() and not _typing() and not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_META)):
		var v := Vector2.ZERO
		var ar := not _arrows_taken()
		if Input.is_key_pressed(KEY_W) or (ar and Input.is_key_pressed(KEY_UP)): v.y -= 1
		if Input.is_key_pressed(KEY_S) or (ar and Input.is_key_pressed(KEY_DOWN)): v.y += 1
		if Input.is_key_pressed(KEY_A) or (ar and Input.is_key_pressed(KEY_LEFT)): v.x -= 1
		if Input.is_key_pressed(KEY_D) or (ar and Input.is_key_pressed(KEY_RIGHT)): v.x += 1
		if v != Vector2.ZERO:
			var sp := _size * 0.9 * dt * (2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
			var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(_yaw)); var fwd := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw))
			pan_ground((right * v.x - fwd * v.y) * sp); _instant = false
	apply()

func apply() -> void:
	if _instant: _yaw = _yaw_to; _pan = _pan_to; _size = _size_to
	_place()
	_instant = false

func _place() -> void:
	position = _pan
	rotation_degrees = Vector3(-pitch, _yaw, 0.0)
	cam.size = _size
	if fov > 0.0: cam.position = Vector3(0, 0, lens_dist())
	var vr := get_viewport().get_visible_rect().size
	cam.h_offset = h_shift_px * _size / maxf(1.0, vr.y)
	cam.v_offset = -v_shift_px * 0.5 * _size / maxf(1.0, vr.y)

## Stick input (CbPad.enabled gates the call): left pans, right Y zooms, right X flicks a quarter turn.
func pad_move(left: Vector2, right: Vector2, dt: float, pan_enabled := true) -> void:
	if not _allowed(): return
	if pan_enabled and left.length() > 0.05:
		var r := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(_yaw)); var f := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw))
		pan_ground((r * left.x - f * left.y) * _size * 0.8 * dt); _instant = false
	if absf(right.y) > 0.2: set_size(_size_to * (1.0 + right.y * dt * 1.4))
	if absf(right.x) > 0.75 and not _flick: _flick = true; rotate_view(1 if right.x > 0 else -1)
	elif absf(right.x) < 0.3: _flick = false

func _unhandled_input(e: InputEvent) -> void:
	if not _allowed(): gesture.cancel(); return
	if e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		if (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN) and _over_panel(): return   # the wheel belongs to the panel under it (knobs, key, bays)
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_by(1.0 / 1.15)   # smooth wheel zoom, clamped ZMIN..ZMAX
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1.15)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and (e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)) != 0:
		pan_pixels(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo and not _typing() and not (e.ctrl_pressed or e.alt_pressed):
		match e.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom_step(1)
			KEY_MINUS, KEY_KP_SUBTRACT: zoom_step(-1)
	elif e is InputEventScreenTouch:
		# a press that reaches here fell on no control: the finger is the view's from now on. (Finger 0 on a list's pass-through panel is the list's.)
		if e.pressed and e.index == 0 and EqGesture.scroll_holds: return
		gesture.feed(e)
	elif e is InputEventScreenDrag: gesture.feed(e)   # (live drags of an owned finger are taken in _input; this serves events handed over directly)

## A finger that went down on the plot stays the view's until it lifts, wherever it goes (EqGesture.take): its drags and its lift are taken here, before the GUI.
func _input(e: InputEvent) -> void:
	if gesture.count() == 0: return
	if not _allowed(): gesture.cancel(); return
	if gesture.take(e, get_viewport()): get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE: gesture.cancel()   # the lift will never arrive

## The ground (y = 0) under a screen point, or null.
func ground_under(p: Vector2) -> Variant:
	if not is_inside_tree() or not cam.is_inside_tree(): return null
	var o := cam.project_ray_origin(p); var n := cam.project_ray_normal(p)
	if n.y > -0.05: return null
	return o + n * (-o.y / n.y)

## Touch is direct: what the finger did is on screen this frame (the eased follow is for keys, sticks and the wheel).
func _settle() -> void:
	_pan = _pan_to; _size = _size_to
	if is_inside_tree(): _place()

func _finger_drag(rel: Vector2, pos: Vector2) -> void:
	_settle()
	var a = ground_under(pos - rel); var b = ground_under(pos)
	if a != null and b != null: pan_ground(a - b)
	else: pan_pixels(rel)
	_settle()

## Two fingers: the ground point under their centre stays under it while the view scales (factor > 1: the fingers spread, the view comes closer).
func _finger_pinch(factor: float, centre: Vector2, pan: Vector2) -> void:
	_settle()
	var a = ground_under(centre - pan)
	set_size(_size_to / factor); _settle()
	var b = ground_under(centre)
	if a != null and b != null: pan_ground(a - b)
	elif pan != Vector2.ZERO: pan_pixels(pan)
	_settle()
