extends SceneTree
## Low bugs 138-140 (audit 1129). Run: godot --headless --path godot --script res://tests/lowbugs_flow.gd
##  138: the call-it field sits at the same height in every brief that has one (1920x1080).
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", ""); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6)
	CbLayout.forced = "desktop"
	root.size = Vector2i(1920, 1080); await frames(10)
	for i in 300:
		if LabHome.is_up(): break
		await frames(1)
	await _b138()
	print("LOWBUGS-FLOW checks=%d" % checks)
	print("LOWBUGS-FLOW OK" if fails == 0 else "LOWBUGS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _b138() -> void:
	var ys: Array = []; var ids: Array = []
	for l in app.b.levels():
		var id := str((l as Dictionary).get("id", ""))
		if id == "CAREER": continue
		LabHome.brief(app, null, id); await frames(4)
		var card = app.root.get_node_or_null("homecard")
		if card == null: continue
		var row := card.find_child("CardCallRow", true, false) as Control
		if row != null: ys.append(row.get_global_rect().position.y); ids.append(id)
		card.queue_free(); await frames(3)
	check(ys.size() >= 10, "enough briefs with a call-it row (%d)" % ys.size())
	var lo := 1e9; var hi := -1e9
	for y in ys: lo = minf(lo, y); hi = maxf(hi, y)
	print("138 spread lo=%.0f hi=%.0f n=%d" % [lo, hi, ys.size()])
	check(hi - lo <= 2.0, "the call-it row sits at one height in every brief (spread %.0f px)" % (hi - lo))
