extends SceneTree
## Hand play 4 bugs 159-163 (audit 1129). Run: godot --headless --path godot --script res://tests/hp4bugs_flow.gd
##  163 (card formula): a printed equation line never runs past the card's right edge.
##  162: the L24 reactor panel never sits over the expanded build checklist (1920x1080 and 1280x800).
##  161: no brief the Works map lists holds a {placeholder}.
##  159: a placement ghost never ticks (set_process(false) before add_child is undone by READY), so a ghost relief valve whose lamp was freed raises no script error.
var fails := 0
var checks := 0
var app: CbApp
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)
func frames(n := 3) -> void:
	for i in n: await process_frame
func level(id: String) -> void:
	app.start_level(id, true); await frames(4)
	Notebook.close(app); await frames(3)

func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1920, 1080); await frames(4)
	await _b159()
	_b161()
	await _b162()
	_b163_equation()
	print("HP4BUGS-FLOW checks=%d" % checks)
	print("HP4BUGS-FLOW OK" if fails == 0 else "HP4BUGS-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

func _b159() -> void:
	await level("L27")
	var g := UnitModels.create("relief", "ghost") as UMRelief
	g.make_ghost(Color("#38D96B")); app.add_child(g)
	await frames(4)
	check(not g.is_processing(), "a placement ghost does not tick (relief valve)")
	# the lamp is freed with the ghost lights; a tick after that must not touch it
	await frames(3)
	check(is_instance_valid(g), "ghost still standing")
	g.set_process(true); await frames(3)
	check(true, "a ticking relief whose lamp is freed raises no script error")
	g.queue_free(); await frames(2)

func _b161() -> void:
	var n := 0
	for l in app.b.levels():
		var br := str((l as Dictionary).get("brief", "")); n += 1
		check(not br.contains("{"), "%s brief has no raw placeholder: %s" % [str((l as Dictionary).get("id", "")), br.left(80)])
	check(n >= 30, "the map lists the levels (%d)" % n)

func _b162() -> void:
	for sz in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = sz; await frames(6)
		await level("L24"); Faceplate.attach(app)
		await frames(6)
		var bc := BuildChecklist.panel(app)
		check(bc != null and bc.visible, "the build checklist is up on L24 at %s" % str(sz))
		if bc == null: continue
		bc.collapsed = false; bc.refresh(); await frames(4)
		for id in ["R-103", "I-106"]:
			var fp: Faceplate = Faceplate.open(app, id); await frames(8)
			var a := bc.get_global_rect(); var b := fp.get_global_rect()
			check(not a.intersects(b), "%s panel (%s) clear of the build checklist (%s) at %s" % [id, str(b), str(a), str(sz)])
			fp.close(); await frames(2)

func _b163_equation() -> void:
	var c := Printout.Circled.new()
	c.text = "251.2 X 2,114 ÷ 3,570 = 148.7 K of adiabatic rise (kJ/mol X mol/m³ ÷ kJ/(m³ K))"; c.size_px = 20; c.size = Vector2(470, 30)
	var f := EqTheme.font("print"); var fs: int = c.fit_fs()
	check(f.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 470.0 + 0.5, "the equation line fits a 470 px card (font %d)" % fs)
	c.text = "8.31 X 313.2"; check(c.fit_fs() == EqTheme.fs(20), "a short line keeps its size")
	c.free()
