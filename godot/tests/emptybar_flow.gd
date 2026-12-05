extends SceneTree
## 0.14 (Kofi), decision 2026-12-06: before the first run of a job the bottom bar hides the strip chart ("No runs yet") and the annunciator
## ("Nothing is alarming.", "Goal not met yet") and gives the room back (Mara's line widens). Both appear with the first run and stay after a Retry.
## An alarm that fires before any run shows the annunciator at once. Desktop and phone layouts.
## Prints EMPTYBAR-FLOW checks=N and EMPTYBAR-FLOW OK / EMPTYBAR-FLOW FAILED n.
var fails := 0
var checks := 0
var app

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
	root.size = Vector2i(1600, 900); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	await _kind("desktop")
	CbLayout.forced = "phone"; root.size = Vector2i(2424 / 2, 1080 / 2); await frames(6); app._on_resized(CbLayout.kind); await frames(4)
	check(CbLayout.kind == "phone", "the phone layout is on (%s)" % CbLayout.kind)
	await _kind("phone")
	print("EMPTYBAR-FLOW checks=%d" % checks)
	print("EMPTYBAR-FLOW OK" if fails == 0 else "EMPTYBAR-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## every text the control (and its children) drew
func _texts(ci: Control) -> Array:
	EqTheme.drawn.clear(); EqTheme.audit = true; ci.queue_redraw(); await frames(2); EqTheme.audit = false
	var r: Array = []
	for k in EqTheme.drawn: if str(k).contains(str(ci.get_path())): r.append(str(EqTheme.drawn[k][1]))
	return r

func _kind(tag: String) -> void:
	BuildKeeper.run_prior.erase("L01"); BuildKeeper.run_prior.erase("L02")   # a fresh job from the Works map forgets its earlier runs (works_map.gd)
	app.start_level("L01", true); await frames(8); Notebook.close(app); await frames(3)
	var ch: EqConsole = app.chrome
	check(ch.engine_phase() == "design", "%s: L01 opens in design" % tag)
	check(not ch.recorder.is_visible_in_tree() and not ch.annunciator.is_visible_in_tree(), "%s: L01 open: no strip chart and no annunciator in the tree (chart %s, annunciator %s)" % [tag, str(ch.recorder.visible), str(ch.annunciator.visible)])
	check(not ch.recorder.visible and not ch.annunciator.visible, "%s: L01 open: both are hidden by the bar (the phone hides the whole console, so the flags are read too)" % tag)
	var t: Array = await _texts(ch.annunciator)
	check(not t.has("Nothing is alarming.") and not t.has("Goal not met yet"), "%s: L01 open: neither quiet line is drawn: %s" % [tag, str(t)])
	var t2: Array = await _texts(ch.recorder)
	check(not t2.has("No runs yet"), "%s: L01 open: no 'No runs yet': %s" % [tag, str(t2)])
	if tag == "phone":
		check(not str(app.chrome.phone_hud.tool_key.text).begins_with("Chart"), "%s: L01 open: the tool key is not the strip chart (%s)" % [tag, app.chrome.phone_hud.tool_key.text])
	else:
		check(ch.intercom.size_flags_horizontal == Control.SIZE_EXPAND_FILL, "%s: the room goes to Mara's line" % tag)
	# an alarm before any run shows at once
	var li := {"id": "L01", "phase": "design", "annunciators": [{"key": "vent", "legend": "VENT FLOW HI", "state": "high"}, {"key": "goal", "legend": "GOAL MET", "state": "off"}]}
	ch.qa_li = li; ch.refresh(); await frames(3)
	check(ch.annunciator.visible and not ch.recorder.visible, "%s: an alarm before any run shows the annunciator at once and not the chart" % tag)
	ch.qa_li = {"id": "L01", "phase": "design", "annunciators": []}; ch.refresh(); await frames(3)
	check(not ch.annunciator.visible, "%s: the alarm clears before any run: hidden again" % tag)
	ch.qa_li = {}; ch.refresh(); await frames(2)
	# the first run
	app.b.env("autoplay", ["expert", 4000]); app._on_changed(); await frames(30)
	check(ch.recorder.visible and ch.annunciator.visible and ch.recorder.is_visible_in_tree() == (tag == "desktop"), "%s: after the expert run both are visible (chart %s, annunciator %s)" % [tag, str(ch.recorder.visible), str(ch.annunciator.visible)])
	if tag == "desktop":
		var ta: Array = await _texts(ch.annunciator)
		check(ta.has("Goal met") or ta.has("Goal not met yet"), "%s: after the run the annunciator draws its goal line: %s" % [tag, str(ta)])
		var tr: Array = await _texts(ch.recorder)
		check(not tr.has("No runs yet"), "%s: after the run the chart has a trace, not the empty line: %s" % [tag, str(tr)])
		check(ch.intercom.size_flags_horizontal != Control.SIZE_EXPAND_FILL, "%s: Mara's line is back to its width" % tag)
	else:
		check(str(app.chrome.phone_hud.tool_key.text).begins_with("Chart") or ch.phase != "design", "%s: after the run the strip chart is reachable (%s)" % [tag, app.chrome.phone_hud.tool_key.text])
	# Retry: they stay
	if app.end_ui != null and is_instance_valid(app.end_ui):
		app.end_ui.queue_free(); app.end_ui = null
	app.stop_and_edit() if app.has_method("stop_and_edit") else ch.stop_and_edit()
	await frames(10)
	check(ch.recorder.visible and ch.annunciator.visible, "%s: after the run is put away and the plant is back in design, both stay (phase %s)" % [tag, ch.engine_phase()])
	# a new job starts bare again
	app.start_level("L02", true); await frames(8)
	check(not app.chrome.recorder.visible and not app.chrome.annunciator.visible, "%s: a new job starts without them" % tag)
