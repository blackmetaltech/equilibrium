extends SceneTree
## Bug 177 (hand play 8, L14): after "Out of runs" the end card's Retry must reset the job (runs, Last run, RUN, the Kp box) like every other job's Retry,
## and entering the job again from the Works map must not show the old run.
## Run: godot --headless --path godot --script res://tests/bug177_flow.gd     Prints BUG177-FLOW OK / FAILED n.
var fails := 0
var checks := 0
var app
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(6); CbSettings.persist = false
	CbLayout.forced = "desktop"; root.size = Vector2i(1600, 900); await frames(10)
	app.new_game("learner"); await frames(4)
	await _l14()
	print("BUG177-FLOW checks=%d" % checks)
	print("BUG177-FLOW OK" if fails == 0 else "BUG177-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _fl() -> HoloFlask: return app.look2.hud._fl

func _state(tag: String, left: int, called: bool) -> void:
	var hud: HoloHud = app.look2.hud; var fl := _fl()
	var li = app.b.q("levelInfo")
	check(int(li.get("burns", -1)) == 6 - left, "%s: runs used %d (got %s)" % [tag, 6 - left, str(li.get("burns", -1))])
	check(fl._left_lbl.text == "Runs left: %d of 6" % left, "%s: the panel says runs left %d (%s)" % [tag, left, fl._left_lbl.text])
	check(not bool(fl.last.has) and fl._runs_lbl.text == "Last run: none yet", "%s: Last run is empty (%s)" % [tag, fl._runs_lbl.text])
	check(not fl.run_btn.disabled, "%s: RUN is enabled" % tag)
	if called: check(fl.call_edit.text != "", "%s: the call box shows the call" % tag)
	else: check(fl.call_edit.text == "", "%s: the call box is empty (%s)" % [tag, fl.call_edit.text])
	check(hud._end == null or not hud._end.shown, "%s: no end card" % tag)

func _l14() -> void:
	app.start_level("L14", true); await frames(8)
	var hud: HoloHud = app.look2.hud
	(hud._brief.content.get_node("Begin") as Button).pressed.emit(); await frames(3)
	var fl := _fl()
	check(fl.call_kp(85.87), "Kp called")
	for i in 6:
		check(fl.run(), "run %d" % (i + 1)); await frames(3)
	await frames(30)
	check(hud._end != null and hud._end.shown, "the end card is up after six runs")
	check(str(app.b.q("resultCard").get("verdictKey", "")) == "out_of_runs", "the verdict is out of runs")
	var retry := hud._end.find_child("Retry", true, false) as Button
	check(retry != null, "the card has Retry")
	if retry != null: retry.pressed.emit()
	await frames(30)
	hud = app.look2.hud
	_state("after Retry", 6, true)
	# leave and re-enter, as from the Works map: a fresh job
	app.start_level("L14", true); await frames(8)
	_state("re-entry", 6, false)
