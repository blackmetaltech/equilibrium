extends SceneTree
## Bug 56 (audit 1129): a coach tip starts at its first word and stays there. A tip too long for the strip is cut at its end on a word boundary
## (the whole text is behind a click), it is never scrolled on by itself, and no ellipsis sits in the middle of it.
## Run: godot --headless --path godot --script res://tests/bug56_flow.gd
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false; CbSettings.last_mode = "learner"
	for sz in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = sz; await frames(6)
		for id in ["L01", "L21", "L09"]: await _tip(id, sz)
	await _long()
	print("BUG56-FLOW checks=%d" % checks)
	print("BUG56-FLOW OK" if fails == 0 else "BUG56-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _tip(id: String, sz: Vector2i) -> void:
	for n in app.root.get_children(): if n.has_meta("cb_modal"): n.queue_free()
	app.end_ui = null; await frames(3)
	app.start_level(id, true); await frames(6)
	Notebook.close(app); await frames(3)
	var ic: Intercom = app.chrome.intercom
	var c = app.b.q("levelInfo").get("coach")
	var src := str(c.text) if c is Dictionary else ""
	check(src != "", "%s %s: a coach tip is up" % [id, sz])
	ic.chars = 1.0e6; ic._show_last(); await frames(2)
	for i in 40: ic._process(1.2)   # about fifty seconds of the strip's own clock
	var t := ic._text
	var first := src.get_slice(" ", 0)
	check(t.lines_skipped == 0, "%s %s: the tip is not scrolled on by itself (skipped %d of %d lines)" % [id, sz, t.lines_skipped, t.get_line_count()])
	check(str(t.text).begins_with(first), "%s %s: the tip begins with its first word '%s'" % [id, sz, first])
	if t.get_line_count() > t.max_lines_visible: check(t.text_overrun_behavior == TextServer.OVERRUN_TRIM_WORD_ELLIPSIS, "%s %s: a tip that does not fit is cut at its end" % [id, sz])
	# 0.14: before the first run the strip is wide (chart and alarm line hidden); the run-state strip is narrow, where long tips overrun: the same rules there
	app.chrome._ran = true; app.chrome._bar_parts([]); await frames(3); ic._show_last(); await frames(2)
	for i in 40: ic._process(1.2)
	check(t.lines_skipped == 0, "%s %s (run strip): the tip is not scrolled on by itself (skipped %d of %d lines)" % [id, sz, t.lines_skipped, t.get_line_count()])
	check(str(t.text).begins_with(first), "%s %s (run strip): the tip begins with its first word '%s'" % [id, sz, first])
	if t.get_line_count() > t.max_lines_visible: check(t.text_overrun_behavior == TextServer.OVERRUN_TRIM_WORD_ELLIPSIS, "%s %s (run strip): a tip that does not fit is cut at its end" % [id, sz])
	app.chrome._ran = false

## The wheel still reads down a long line (that is the player's own scroll), and the ellipsis is not drawn while it is scrolled.
func _long() -> void:
	var ic: Intercom = app.chrome.intercom
	ic.say("MARA", "A long line on purpose: it goes on and on past three lines of the strip so that it has to be cut, and it ends with the word omega. " .repeat(2), "info")
	ic.chars = 1.0e6; await frames(2)
	var t := ic._text
	var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_WHEEL_DOWN; ev.pressed = true
	ic._gui_input(ev); ic._gui_input(ev); ic._gui_input(ev); ic._gui_input(ev)
	check(t.lines_skipped > 0 or t.get_line_count() <= t.max_lines_visible, "the wheel scrolls a long tip (skipped %d)" % t.lines_skipped)
	if t.lines_skipped > 0: check(t.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "a scrolled tip draws no ellipsis in its middle")
