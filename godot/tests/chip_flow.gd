extends SceneTree
## Bug 56: the L35 status chips (SAFE / UNSAFE / READY / NOT READY / HALTED) read on one line, whole, inside the card rack,
## at 1280x800 (handheld), 2560x1440 (desktop) and the 2424x1080 phone. Run: core/qa/run-flow.sh chip_flow
var fails := 0
var checks := 0
var app: CbApp

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	for cfg in [["handheld", Vector2i(1280, 800)], ["desktop", Vector2i(2560, 1440)], ["phone", Vector2i(2424, 1080)]]:
		CbLayout.forced = cfg[0]; root.size = cfg[1]; await frames(4); CbLayout.update(root); app._relayout(); await frames(3)
		await _chips("%s %s" % [cfg[0], cfg[1]])
	CbLayout.forced = ""
	print("CHIP-FLOW checks=%d" % checks)
	print("CHIP-FLOW OK" if fails == 0 else "CHIP-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _chips(tag: String) -> void:
	app.start_level("L35", true); await frames(4)
	Notebook.close(app); await frames(3)
	app.lvbay.refresh(true); await frames(3)
	var cs := app.lvbay.panel as Ch9Cards
	check(cs != null, "L35 shows the card rack (%s)" % tag)
	if cs == null: return
	if CbLayout.phone:   # the phone folds the status block into one line: open it
		var ss := cs.find_child("StatusStrip", true, false) as Button
		check(ss != null, "the phone has its status strip (%s)" % tag)
		if ss != null: ss.pressed.emit(); await frames(4)
	for step in ["start", "cool_on", "circ_on"]:
		if step == "start": await frames(2)
		else:
			cs.act.emit("add", [step]); await frames(3)
		var seen := 0
		for p in cs.find_children("*", "PanelContainer", true, false):
			var l := (p as Node).get_child(0) as Label if (p as Node).get_child_count() > 0 else null
			if l == null or not ["SAFE", "UNSAFE", "READY", "NOT READY", "HALTED", "OUT OF SERVICE", "BACK IN SERVICE"].has(l.text): continue
			seen += 1
			var fh := float(l.get_theme_font("font").get_height(l.get_theme_font_size("font_size")))
			var pr := (p as Control).get_global_rect(); var par := ((p as Control).get_parent() as Control).get_global_rect()
			print("  chip %s [%s] rect %s parent %s label h %.0f font h %.0f" % [l.text, tag, pr, par, l.size.y, fh])
			check(l.size.y <= fh * 1.5, "chip %s is one line, not wrapped (%s: h %.0f of font %.0f)" % [l.text, tag, l.size.y, fh])
			check(l.size.x >= l.get_minimum_size().x - 1.0, "chip %s is whole (%s)" % [l.text, tag])
			check(pr.end.x <= par.end.x + 2.0, "chip %s stays inside the card rack (%s: right %.0f of %.0f)" % [l.text, tag, pr.end.x, par.end.x])
		if seen == 0:   # the calm sheet (1224): the two states are words on the sheet, not chips: the same checks on the labels
			for nm in ["HeroWord", "Safety"]:
				var w := cs.find_child(nm, true, false) as Label
				if w == null: continue
				seen += 1
				var wfh := float(w.label_settings.font.get_height(w.label_settings.font_size)); var wr := w.get_global_rect(); var wp := (w.get_parent() as Control).get_global_rect()
				check(["SAFE", "UNSAFE", "READY", "NOT READY", "HALTED"].has(w.text.to_upper()), "%s says a state (%s: %s)" % [nm, tag, w.text])
				check(w.size.y <= wfh * 1.5 and w.size.x >= w.get_minimum_size().x - 1.0, "%s is whole and on one line (%s)" % [nm, tag])
				check(wr.end.x <= wp.end.x + 2.0, "%s stays inside the card rack (%s)" % [nm, tag])
		check(seen >= 2, "the status chips are on the card (%s: %d seen)" % [tag, seen])
	# UNSAFE is the widest of the two safety chips and is not lit on L35 at the start: built the way the card builds it, it is one line and fits the row
	var u := Ch9Board.stamp("UNSAFE", Color.RED); cs.add_child(u); await frames(2)
	var ul := u.get_child(0) as Label; var ufh := float(ul.get_theme_font("font").get_height(ul.get_theme_font_size("font_size")))
	check(ul.size.y <= ufh * 1.5 and u.get_combined_minimum_size().x <= cs.size.x * 0.5, "an UNSAFE chip is one line and a fraction of the rack (%s: h %.0f, w %.0f of %.0f)" % [tag, ul.size.y, u.get_combined_minimum_size().x, cs.size.x])
	u.queue_free()
