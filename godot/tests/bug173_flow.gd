extends SceneTree
## Bug 173 (audit 1129):
##  L07: the notebook said "the answer box locks when you commission" but the engine locks a call-it when it is entered (one per attempt, DESIGN 7.4), so a second
##       entry looked ignored. The note now says when it locks, and the locked box looks locked.
##  L09: the call-it rows scroll inside the page; entering a number rebuilt the page and sent them back to the top. The scroll position is kept.
## Run: godot --headless --path godot --script res://tests/bug173_flow.gd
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
	CbLayout.forced = "desktop"
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	root.size = Vector2i(1280, 800); await frames(6)
	await _l07()
	await _l09()
	print("BUG173-FLOW checks=%d" % checks)
	print("BUG173-FLOW OK" if fails == 0 else "BUG173-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)
func _open(id: String) -> Node:
	for n in app.root.get_children(): if n.has_meta("cb_modal"): n.queue_free()
	app.end_ui = null; await frames(3)
	app.start_level(id, true); await frames(8); Notebook.close(app); await frames(3)
	Notebook.open(app); await frames(14)
	return app.root.get_node_or_null("notebook")
func _enter(an: Node, digits: Array) -> void:
	an.tapped.emit(); await frames(3)
	var pad: Node = app.root.get_node_or_null("keypad")
	check(pad != null, "the keypad opens")
	if pad == null: return
	for d in digits:
		var b := pad.find_child("Key_" + str(d), true, false) as Button
		if b != null: b.pressed.emit()
		await frames(1)
	for c in pad.find_children("*", "Button", true, false): if (c as Button).text == PaperStrings.t("KEYPAD_OK"): (c as Button).pressed.emit(); break
	await frames(6)
func _l07() -> void:
	var nb := await _open("L07")
	check(nb != null, "L07 notebook opens")
	if nb == null: return
	var note := nb.find_child("PredictNote", true, false) as Label
	check(note != null, "L07 shows the call-it note")
	if note != null:
		check(not note.text.contains("locks when you commission"), "the note does not promise a lock at commission (%s)" % note.text)
		check(note.text.contains("locks when you enter"), "the note says the box locks when the number is entered (%s)" % note.text)
	var an := nb.find_child("Answer", true, false)
	await _enter(an, [9, 0])
	nb = app.root.get_node_or_null("notebook")
	an = nb.find_child("Answer", true, false)
	check(an.locked and an.focus_mode == Control.FOCUS_NONE, "after the first entry the box is locked and takes no focus")
	var r: Dictionary = app.b.act("callIt", [91.5])
	check(not bool(r.get("ok", true)), "the engine refuses a second call on the same attempt (the note names why)")
func _l09() -> void:
	var nb := await _open("L09")
	check(nb != null, "L09 notebook opens")
	if nb == null: return
	var csc := nb.find_child("CallScroll", true, false) as ScrollContainer
	check(csc != null, "L09 has the call-it sheet")
	if csc == null: return
	var ans := nb.find_children("Answer*", "", true, false)
	check(ans.size() >= 2, "L09 has several call-it rows (%d)" % ans.size())
	csc.scroll_vertical = 100000; await frames(3)
	var s0 := csc.scroll_vertical
	check(s0 > 0, "the call-it sheet can scroll (%d)" % s0)
	await _enter(ans[ans.size() - 1], [3, 1, 5])
	await frames(6)
	var nb2 := app.root.get_node_or_null("notebook")
	csc = (nb2 if nb2 != null else nb).find_child("CallScroll", true, false) as ScrollContainer
	check(csc != null, "the call-it sheet is still there after an entry")
	if csc == null: return
	check(absi(csc.scroll_vertical - s0) <= 2, "the call-it sheet keeps its scroll after an entry (%d -> %d)" % [s0, csc.scroll_vertical])
