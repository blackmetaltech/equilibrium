extends SceneTree
## Hand play 2 bugs 146-150, 152 (BUGS.md): what a learner reads must be true, and the control must do what it says.
##  149 L22 at 235 C: goals met, the copper over its limit: the card says "Goals met, but the copper is cooking" and gives the cause
##  148 L22 at 260 C: a loop that will not settle opens the result card with the reason in plain words (coolant), the job stays open; the intercom line has no "- failed to solve"
##  147 L23: the distillate purity knob steps by 1 between 70 and 85, so the spirit's 83 and the wall near 88 are reachable
##  146 L22: the cooled tube's catalyst is lit before any click; the coach load equals the checklist load
##  150 L20 run 1: the flask whose own condition is met is not drawn as a miss
## Run: godot --headless --path godot --script res://tests/hp2bugs_flow.gd
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String) -> void:
	_close_cards()
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)
func act(name: String, args: Array = []) -> Dictionary:
	var r: Dictionary = app.b.act(name, args); app.game_on_changed(); return r
## Free every open result card now (a level restart leaves the old one up).
func _close_cards() -> void:
	for n in app.root.get_children():
		if n is Control and n.has_meta("cb_modal") and n.name != "title" and n.find_child("Banner", true, false) != null: n.get_parent().remove_child(n); n.free()
	app.end_ui = null
func all_text(n: Node) -> String:
	var s := ""
	if n is Label: s += (n as Label).text + "\n"
	elif n is Button: s += (n as Button).text + "\n"
	for c in n.get_children(): s += all_text(c)
	return s

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1600, 900); await frames(4)
	await _l22_pass_but_cooking(); await _l22_loop_fails(); await _l23_purity(); await _l22_catalyst(); await _l20_flasks()
	print("HP2BUGS-FLOW checks=%d" % checks)
	print("HP2BUGS-FLOW OK" if fails == 0 else "HP2BUGS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

## The L22 build the engine tests use: the tube, its two pipes, the coolant and the load.
func _l22_build(tc_c: float, w: float) -> void:
	await level("L22")
	act("callIt", [4.3333])
	var r: Dictionary = act("placeUnit", ["tubular", 10, 0, 0]); var tid := str(r.get("id", "R-118"))
	act("setParam", [tid, "Tc", tc_c + 273.15]); act("setParam", [tid, "W", w])
	act("connect", ["H-103", "out", tid, "in"]); act("connect", [tid, "out", "C-104", "in"])

func _l22_pass_but_cooking() -> void:
	await _l22_build(235.0, 6000.0)
	act("commission")
	var n := 0
	while str(app.b.g.get("status", "")) == "playing" and n < 60: act("tick", [10]); n += 1
	await frames(4)
	var rc: Dictionary = app.b.q("resultCard")
	check(bool(rc.get("won", false)) and str(rc.get("verdictKey", "")) == "sintered_met", "149: 235 C meets the goals and sinters (won=%s key=%s)" % [str(rc.get("won")), str(rc.get("verdictKey"))])
	var tid := "R-118"
	Faceplate.open(app, tid); await frames(6)
	var fpl: Faceplate = Faceplate.plates.get(tid)
	if fpl != null:
		for l in fpl.find_children("*", "Label", true, false):
			var lb := l as Label
			if lb.max_lines_visible > 0 and lb.text != "":
				check(lb.get_visible_line_count() >= lb.get_line_count(), "152: the panel sentence is not cut: '%s' (%d of %d lines)" % [lb.text.left(40), lb.get_visible_line_count(), lb.get_line_count()])
	Faceplate.close_all(); await frames(2)
	if app.end_ui == null: Printout.open(app)
	await frames(6)
	var v := app.find_child("Verdict", true, false) as Label
	check(v != null and v.text.begins_with("Goals met, but the copper is cooking"), "149: the card's title line says it: '%s'" % (v.text if v != null else "none"))
	var c := app.find_child("Cause", true, false) as Label
	check(c != null and c.text.contains("above the") and c.text.contains("280"), "149: and the cause names the limit: '%s'" % (c.text if c != null else "none"))
	_close_cards(); await frames(2)

func _l22_loop_fails() -> void:
	await _l22_build(260.0, 6000.0)
	var ch = app.chrome
	var r: Dictionary = ch.turn_key(true); await frames(6)
	check(not bool(r.get("commissioned", true)), "148: the loop does not settle at 260 C (%s)" % str(r).left(80))
	var card := app.find_child("Banner", true, false) as Label
	check(card != null and card.text.to_lower().contains("goals not met"), "148: the result card opens, the job still open: '%s'" % (card.text if card != null else "none"))
	var txt := all_text(app.end_ui) if app.end_ui != null else ""
	check(txt.contains("did not settle at 260") and txt.contains("Lower the coolant"), "148: it says what to change, in plain words")
	check(not txt.contains("ratio") and not txt.contains("steady states"), "148: no jargon on the card")
	var last := str(ch.intercom.last().text) if ch.intercom.last() != null else ""
	check(not last.begins_with("-") and not last.contains("- failed to solve"), "152: the intercom line does not start with '- failed to solve' ('%s')" % last.left(60))
	_close_cards(); await frames(2)

func _l23_purity() -> void:
	await level("L23")
	var r: Dictionary = act("placeUnit", ["column", 14, 4, 0]); var id := str(r.get("id", ""))
	Faceplate.open(app, id); await frames(5)
	var fp: Faceplate = Faceplate.plates.get(id)
	var kn: Knob = fp.knobs.get("xD") if fp != null else null
	check(kn != null, "147: the column plate has a purity knob")
	if kn == null: return
	kn.set_value(80.0)
	var seen: Array = []
	for i in 4: kn._step(1, false); seen.append(snappedf(kn.value, 0.01))
	check(seen == [81.0, 82.0, 83.0, 84.0], "147: from 80 the purity steps 81, 82, 83, 84 (%s)" % str(seen))
	kn.set_value(86.0); kn._step(1, false)
	check(absf(kn.value - 86.5) < 0.01, "147: near the top the step is finer still: 86 to 86.5 (%s)" % str(kn.value))
	kn.set_value(60.0); kn._step(1, false)
	check(absf(kn.value - 65.0) < 0.01, "147: low down it stays coarse: 60 to 65 (%s)" % str(kn.value))
	Faceplate.close_all(); await frames(2)

func _l22_catalyst() -> void:
	await level("L22")
	var r: Dictionary = act("placeUnit", ["tubular", 10, 0, 0]); var id := str(r.get("id", ""))
	Faceplate.open(app, id); await frames(5)
	var fp: Faceplate = Faceplate.plates.get(id)
	var b: Button = fp.pickers.get("catalyst", {}).get("cu_zn_meoh") if fp != null and fp.pickers.has("catalyst") else null
	check(b != null and b.button_pressed, "146: the cooled tube's Cu/ZnO catalyst is lit before any click")
	var li: Dictionary = app.b.q("levelInfo")
	var rows := ""
	for x in li.get("buildGuide", []): rows += str(x.text) + "\n"
	check(rows.contains("6000 kg"), "146: the checklist names 6000 kg")
	check(not (" ".join(PackedStringArray(li.get("note", [])))).contains("10 000 kg"), "146: the notebook does not name another load")
	Faceplate.close_all(); await frames(2)

func _l20_flasks() -> void:
	await level("L20")
	act("callIt", [1.6928361])   # the oracle: Ar at the converter inlet on paper, 1.6928 %
	act("setParam", ["X-108", "frac", 0.05])
	act("commission"); await frames(4)
	var rc: Dictionary = app.b.q("resultCard")
	var own: Array = rc.get("starOwn", [])
	check(own.size() == 3, "150: the card carries each flask's own condition (%s)" % str(own))
	if app.end_ui == null: Printout.open(app)
	await frames(6)
	var f2 := app.find_child("FlaskRule2", true, false) as Label
	if own.size() == 3 and bool(own[1]):
		check(f2 != null and f2.text.contains("met; it counts once the goals are met"), "150: a met flask condition says so: '%s'" % (f2.text if f2 != null else "none"))
		var red: Color = EqTheme.RED.darkened(0.15)
		check(f2 != null and f2.label_settings.font_color != red, "150: and it is not drawn in the miss colour")
	var f1 := app.find_child("FlaskRule1", true, false) as Label
	check(f1 != null and f1.label_settings.font_color == EqTheme.RED.darkened(0.15), "150: a missed flask stays red")
	_close_cards(); await frames(2)
