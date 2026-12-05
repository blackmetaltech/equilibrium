extends SceneTree
## Bug 178 (hand play 8, L14): releasing the clamp needs a no-argon run at the same T and V first. The rule must be on screen before the first run, in normal-size
## text (it showed only as a small toast after the first wasted click).
## Run: godot --headless --path godot --script res://tests/bug178_flow.gd     Prints BUG178-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	var app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	app.new_game("learner"); await frames(4)
	app.start_level("L14", true); await frames(8)
	var hud: HoloHud = app.look2.hud
	(hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	check(int(app.b.q("levelInfo").get("burns", -1)) == 0, "no run has been made yet")
	var found: Label = null
	for l in hud._fl.h.find_children("*", "Label", true, false):
		var lb := l as Label
		if lb.visible and lb.text.contains("clamp") and lb.text.contains("no argon") and lb.text.contains("same T and V"): found = lb
	check(found != null, "a visible label states the clamp rule before the first run")
	if found != null: check(found.get_theme_font_size("font_size") >= 16, "the clamp rule is normal-size text (%d)" % found.get_theme_font_size("font_size"))
	print("BUG178-FLOW checks=%d" % checks)
	print("BUG178-FLOW OK" if fails == 0 else "BUG178-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
