extends SceneTree
## Bug 171 (L08 result): the red pen ring round the last number ("3.1" of "0.463 + 2.64 = 3.1") ran through the "1" and into the unit after it. The ring keeps a clear gap to the digits.
## Run: godot --headless --path godot --script res://tests/bug171_flow.gd     Prints BUG171-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a; var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0); return p.distance_to(a + ab * t)
## Smallest distance from the ring's stroke to the digits' box (corners, where an ellipse comes closest).
func clearance(pts: PackedVector2Array, box: Rect2) -> float:
	var best := INF
	for c in [box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
		for i in range(pts.size() - 1): best = minf(best, seg_dist(c, pts[i], pts[i + 1]))
	return best - 1.25   # half the pen width
func _initialize() -> void:
	var app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await process_frame; await process_frame
	var f := EqTheme.font("print")
	for line in ["0.463 + 2.64 = 3.1 MW of heat to the synthesis gas", "3 + 4 = 7", "-885.3 kJ/mol"]:
		var re := RegEx.new(); re.compile("[-+]?[0-9][0-9,]*\\.?[0-9]*")
		var last: RegExMatch = null
		for m in re.search_all(line): last = m
		for fs in [14, 18, 22]:
			var pts: PackedVector2Array = Printout.Circled.ring_points(f, fs, line, last.get_start(), last.get_string())
			var x0 := f.get_string_size(line.substr(0, last.get_start()), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var w := f.get_string_size(last.get_string(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var box := Rect2(x0, fs * 0.35, w, fs * 0.55)   # the digits' ink: x-height to baseline
			var cl := clearance(pts, box)
			check(cl >= 3.0, "'%s' at %d px: the ring clears the digits by %.1f px (>= 3)" % [last.get_string(), fs, cl])
	print("BUG171-FLOW checks=%d" % checks)
	print("BUG171-FLOW OK" if fails == 0 else "BUG171-FLOW FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
