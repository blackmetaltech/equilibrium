extends SceneTree
## Concept primers (owner 11-30), inside the full app, by presses on the card's own keys:
##  - the gate: every campaign stage with cards, played in order on a fresh save, opens its cards on top before the notebook; Skip closes them and the
##    notebook follows; the cards are marked seen; the same stage again goes straight to the notebook; the notebook's "Concepts for this job" opens them
##    again and the last Next comes back to the notebook. The lab path: a job picked in the lab opens its cards before the briefing card, and the
##    briefing card opens them again. A Chemical library stage on a fresh save opens its cards and every card they need, foundations first.
##  - Esc closes a card and what follows it still opens; Right / Left walk the steps.
##  - the Concepts list (pause menu) lists every card and opens each; closing the card comes back to the list.
##  - every card, every step, at 1920x1080, 1280x800, 2560x1440 and on the phone layout (2424x1080): the card fits the safe area, stays above the
##    console band in a level, every text is on the card at 16 px or more, the picture's labels are apart and inside, nothing is over the card,
##    and Skip, Back and Next keep the same place on every step of every card.
##  - the demo: every chip of every control, pressed, puts the engine's own answer (primerDemo) on the card: each readout's text is the engine's
##    number at the engine's decimals, and the chosen chip is the lit one.
## Run: godot --headless --path godot --script res://tests/primer_flow.gd
var fails := 0
var checks := 0
var app

func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func frames(n := 3) -> void:
	for i in n: await process_frame

func _find(n: Node, pred: Callable, out: Array) -> void:
	if pred.call(n): out.append(n)
	for c in n.get_children(): _find(c, pred, out)

func btn(root: Node, nm: String) -> Button:
	if root == null: return null
	var b = root.find_child(nm, true, false)
	return b as Button if b is Button else null

func nb() -> Node: return app.root.get_node_or_null("notebook")

func cat() -> Dictionary: return app.b.q("primers")

func card_ids() -> Array: return (cat().cards as Array).map(func(c): return str(c.id))

func steps_of(id: String) -> int:
	for c in cat().cards: if str(c.id) == id: return (c.steps as Array).size()
	return 0

func demo_of(id: String) -> String:
	for c in cat().cards: if str(c.id) == id: return str(c.demo)
	return ""

func press(b: Button) -> void:
	if b != null and not b.disabled: b.pressed.emit()
	await frames(3)

func wait_notebook() -> void:
	for i in 120:
		if nb() != null: break
		await frames(1)

# ---------------------------------------------------------------------------------------------------------------------------------------------
func _initialize() -> void:
	OS.set_environment("CB_NOAUTOSAVE", "1"); OS.set_environment("CB_NOCOACH", "1"); OS.set_environment("CB_LOOK2", ""); OS.set_environment("CB_HOME", "")
	app = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(app)
	await frames(8); CbSettings.persist = false
	PrimerCard.auto = true
	root.size = Vector2i(1920, 1080); await frames(6)
	var t0 := checks
	await _gate(); print("PRIMER-FLOW gate: %d checks" % (checks - t0)); t0 = checks
	await _lab(); print("PRIMER-FLOW lab: %d checks" % (checks - t0)); t0 = checks
	await _library(); print("PRIMER-FLOW library: %d checks" % (checks - t0)); t0 = checks
	await _keys(); print("PRIMER-FLOW keys: %d checks" % (checks - t0)); t0 = checks
	await _list(); print("PRIMER-FLOW list: %d checks" % (checks - t0)); t0 = checks
	await _demos(); print("PRIMER-FLOW demos: %d checks" % (checks - t0)); t0 = checks
	for sz in [[Vector2i(1920, 1080), "desktop"], [Vector2i(1280, 800), "handheld"], [Vector2i(2560, 1440), "desktop"], [Vector2i(2424, 1080), "phone"]]:
		await _layout(sz[0], sz[1]); print("PRIMER-FLOW layout %s %s: %d checks" % [str(sz[0]), sz[1], checks - t0]); t0 = checks
	CbLayout.forced = ""
	print("PRIMER-FLOW checks=%d" % checks)
	print("PRIMER-FLOW OK" if fails == 0 else "PRIMER-FLOW FAILED %d" % fails)
	if app.b != null: app.b.stop()
	quit(0 if fails == 0 else 1)

# ---- the gate on the classic path: cards before the notebook, once; the notebook opens them again --------------------------------------------
func _gate() -> void:
	EqSettings.primers_seen.clear()
	var seen: Array = []
	var stages: Array = []
	for c in cat().cards:
		for st in c.stages: if not str(st).begins_with("LIB_") and not stages.has(str(st)): stages.append(str(st))
	stages.sort_custom(func(a, b): return a < b)
	check(stages.size() >= 15, "the campaign stages with cards (%d): %s" % [stages.size(), str(stages)])
	for id in stages:
		var want: Array = (app.b.q("primerDue", [id, seen.duplicate()]) as Dictionary).due
		app.start_level(id, true); await frames(10)
		if want.is_empty() and Look2.LEVELS.has(id) and app.look2 != null and app.look2.hud != null:
			for i in 60:
				if app.look2.hud._brief.shown: break
				await frames(1)
			check(not PrimerCard.is_open() and app.look2.hud._brief.shown, "%s: nothing new (all seen), the glass brief opens straight away" % id)
			continue
		if want.is_empty():
			await wait_notebook()
			check(not PrimerCard.is_open() and nb() != null, "%s: nothing new (all seen), the notebook opens straight away" % id)
			Notebook.close(app); await frames(2)
			continue
		check(PrimerCard.is_open() and app.modal() == PrimerCard.host_node(), "%s: a fresh stage opens its concept cards on top" % id)
		check(PrimerCard.ids == want, "%s: the card holds %s (%s)" % [id, str(want), str(PrimerCard.ids)])
		check(nb() == null, "%s: the notebook waits under the cards" % id)
		var title: Label = PrimerCard.host_node().find_child("PrimerTitle", true, false) if PrimerCard.is_open() else null
		var c0 := PrimerCard.card(app, str(want[0]))
		check(title != null and title.text == str(c0.get("title", "?")), "%s: the first page shows its title" % id)
		await press(btn(PrimerCard.host_node(), "PrimerSkip")); await frames(4)
		for w in want: check(EqSettings.primers_seen.has(str(w)), "%s: %s is marked seen" % [id, w])
		seen.append_array(want)
		if Look2.LEVELS.has(id) and app.look2 != null and app.look2.hud != null:   # the slice levels open their glass brief, not the notebook
			for i in 60:
				if app.look2.hud._brief.shown: break
				await frames(1)
			check(not PrimerCard.is_open() and app.look2.hud._brief.shown, "%s: Skip closes the cards and the stage's glass brief follows" % id)
			continue
		await wait_notebook()
		check(not PrimerCard.is_open() and nb() != null, "%s: Skip closes the cards and the notebook follows" % id)
		Notebook.close(app); await frames(2)
		Notebook._seen.clear()   # the watcher opens the notebook for a level start it has not seen
		app.start_level(id, true); await frames(10); await wait_notebook()
		check(not PrimerCard.is_open() and nb() != null, "%s: the same stage again goes straight to the notebook" % id)
		var own: Array = (app.b.q("primerDue", [id, []]) as Dictionary).own
		var again := btn(nb(), "Concepts")
		check(again != null, "%s: the notebook has Concepts for this job" % id)
		if again != null:
			await press(again)
			check(PrimerCard.is_open() and PrimerCard.ids == own and PrimerCard.replay, "%s: the notebook's key opens the job's cards again (%s)" % [id, str(PrimerCard.ids)])
			var total := 0
			for o in own: total += steps_of(str(o))
			for k in total:
				var nx := btn(PrimerCard.host_node(), "PrimerNext")
				if nx != null: await press(nx)
			check(not PrimerCard.is_open() and nb() != null, "%s: the last Next closes the cards and the notebook is still there" % id)
		Notebook.close(app); await frames(2)
	app.to_title(); await frames(10)

# ---- the lab path: a job picked in the lab opens its cards before the briefing card; the briefing card opens them again ----------------------------
func _lab() -> void:
	for i in 300:
		if LabHome.is_up() and app.root.get_node_or_null("title") != null: break
		await frames(1)
	check(LabHome.is_up(), "the lab is up behind the title")
	if not LabHome.is_up(): return
	EqSettings.primers_seen.clear()
	EqSettings.primers_seen.append_array(["night", "moles", "recipe"])   # chapter 1 under way: L02 brings air
	LabHome.brief(app, null, "L02"); await frames(8)
	check(PrimerCard.is_open() and PrimerCard.ids == ["air"] and app.root.get_node_or_null("homecard") == null, "lab: L02 opens its card (air) before the briefing card (%s)" % str(PrimerCard.ids))
	await press(btn(PrimerCard.host_node(), "PrimerSkip")); await frames(6)
	var card = app.root.get_node_or_null("homecard")
	check(not PrimerCard.is_open() and card != null, "lab: Skip and the briefing card follows")
	var pc := btn(card, "CardConcepts")
	check(pc != null, "lab: the briefing card has Concepts for this job")
	if pc != null:
		await press(pc)
		check(PrimerCard.is_open() and PrimerCard.ids == ["air"] and PrimerCard.replay, "lab: the briefing card's key opens the card again")
		app.back(); await frames(4)
		check(not PrimerCard.is_open() and app.root.get_node_or_null("homecard") != null, "lab: Esc closes it and the briefing card is still there")
	if app.root.get_node_or_null("homecard") != null: app.root.get_node("homecard").queue_free()
	await frames(6)

# ---- a Chemical library stage on a fresh save: its cards and every card they need, foundations first -----------------------------------------
func _library() -> void:
	EqSettings.primers_seen.clear()
	var sid := "LIB_ETHYL_ACETATE"
	var want: Array = (app.b.q("primerDue", [sid, []]) as Dictionary).due
	var own: Array = (app.b.q("primerDue", [sid, []]) as Dictionary).own
	check(want.size() > own.size(), "library: a fresh save adds the foundations (%s) to %s's own cards (%s)" % [str(want), sid, str(own)])
	var order := card_ids()
	var sorted_ok := true
	for i in range(1, want.size()): sorted_ok = sorted_ok and order.find(want[i]) > order.find(want[i - 1])
	check(sorted_ok, "library: foundations first (play order)")
	LabHome.brief(app, null, sid); await frames(8)
	check(PrimerCard.is_open() and PrimerCard.ids == want, "library: %s opens %s (%s)" % [sid, str(want), str(PrimerCard.ids)])
	await press(btn(PrimerCard.host_node(), "PrimerSkip")); await frames(6)
	check(app.root.get_node_or_null("homecard") != null, "library: Skip and the stage's briefing card follows")
	if app.root.get_node_or_null("homecard") != null: app.root.get_node("homecard").queue_free()
	await frames(6)

# ---- keys: Right / Left walk the steps, Esc skips and what follows still opens ---------------------------------------------------------------
func _keys() -> void:
	var done := [false]
	PrimerCard.open(app, ["moles", "recipe"], func(): done[0] = true, true); await frames(4)
	var ev := func(k: Key) -> void:
		var e := InputEventKey.new(); e.keycode = k; e.pressed = true; Input.parse_input_event(e)
		var u := InputEventKey.new(); u.keycode = k; u.pressed = false; Input.parse_input_event(u)
	app.get_viewport().gui_release_focus()
	ev.call(KEY_RIGHT); await frames(4)
	check(PrimerCard.page == 0 and PrimerCard.step == 1, "keys: Right goes one step on (page %d step %d)" % [PrimerCard.page, PrimerCard.step])
	ev.call(KEY_LEFT); await frames(4)
	check(PrimerCard.step == 0, "keys: Left goes one step back")
	var bk := btn(PrimerCard.host_node(), "PrimerBack")
	check(bk != null and bk.disabled, "keys: Back is off on the very first step")
	for i in steps_of("moles"): await press(btn(PrimerCard.host_node(), "PrimerNext"))
	check(PrimerCard.page == 1 and PrimerCard.step == 0, "keys: after the last step Next opens the next card")
	await press(btn(PrimerCard.host_node(), "PrimerBack"))
	check(PrimerCard.page == 0 and PrimerCard.step == steps_of("moles") - 1, "keys: Back from a card's first step goes to the last step of the card before")
	app.back(); await frames(4)
	check(not PrimerCard.is_open() and done[0], "keys: Esc closes the card and its follow-up runs")

# ---- the Concepts list from the pause menu ------------------------------------------------------------------------------------------------
func _list() -> void:
	app.start_level("L03", true); await frames(10); await wait_notebook(); Notebook.close(app); await frames(3)
	PauseMenu.toggle(app); await frames(4)
	var s := btn(app.menu_ui, "Strip_concepts") if app.menu_ui != null else null
	check(s != null, "list: the pause menu has Concepts")
	if s == null: return
	await press(s); await frames(3)
	check(PrimerList.is_open(), "list: Concepts opens the list")
	for id in card_ids(): check(btn(PrimerList._host, "List_" + str(id)) != null, "list: lists %s" % id)
	var first := str(card_ids()[0])
	await press(btn(PrimerList._host, "List_" + first)); await frames(3)
	check(PrimerCard.is_open() and PrimerCard.ids == [first] and not PrimerList.is_open(), "list: an entry opens its card")
	for i in steps_of(first): await press(btn(PrimerCard.host_node(), "PrimerNext"))
	await frames(4)
	check(not PrimerCard.is_open() and PrimerList.is_open(), "list: closing the card comes back to the list")
	await press(btn(PrimerList._host, "ListClose"))
	check(not PrimerList.is_open(), "list: Close closes it")

# ---- the demos: every chip puts the engine's own numbers on the card --------------------------------------------------------------------
func _demos() -> void:
	for id in card_ids():
		PrimerCard.stops.erase(str(id))
		PrimerCard.open(app, [str(id)], Callable(), true); await frames(3)
		for i in steps_of(str(id)) - 1: await press(btn(PrimerCard.host_node(), "PrimerNext"))
		var kind := demo_of(str(id))
		var base: Dictionary = app.b.q("primerDemo", [kind, -1, -1])
		check(_same(PrimerCard.last, base) and _shown(base), "demo %s: the card shows the engine's answer at the default stops" % id)
		var ctls: Array = base.get("controls", [])
		for ci in ctls.size():
			var cd: Dictionary = ctls[ci]
			for k in (cd.stops as Array).size():
				var chip := btn(PrimerCard.host_node(), "PrimerChip_%s_%d" % [str(cd.id), k])
				check(chip != null and chip.mouse_filter != Control.MOUSE_FILTER_IGNORE, "demo %s: chip %s %d is live on the demo step" % [id, cd.id, k])
				if chip == null: continue
				await press(chip)
				var s: Array = PrimerCard.stops.get(str(id), [-1, -1])
				var eng: Dictionary = app.b.q("primerDemo", [kind, int(s[0]), int(s[1])])
				check(int(s[ci]) == k, "demo %s: the press chose stop %d of %s" % [id, k, cd.id])
				check(_same(PrimerCard.last, eng) and _shown(eng), "demo %s %s=%s: the readouts are the engine's (%s)" % [id, cd.id, str(cd.stops[k]), _txt()])
				var lit := btn(PrimerCard.host_node(), "PrimerChip_%s_%d" % [str(cd.id), k])
				check(lit != null and lit.has_meta("no_glass"), "demo %s: the chosen chip is the lit one" % id)
		PrimerCard.close_now(); await frames(2)
		PrimerCard.stops.erase(str(id))

func _same(a: Dictionary, b: Dictionary) -> bool: return JSON.stringify(a) == JSON.stringify(b)

## Every readout row on the card says the engine's label and value.
func _shown(eng: Dictionary) -> bool:
	var reads: Node = PrimerCard.host_node().find_child("PrimerReadouts", true, false) if PrimerCard.is_open() else null
	if reads == null: return false
	var rl: Array = eng.get("read", [])
	if reads.get_child_count() != rl.size(): return false
	for i in rl.size():
		var row: Node = reads.get_node_or_null("PrimerRead%d" % i)
		if row == null: return false
		var v: Label = row.find_child("Value", true, false)
		if v == null or v.text != PrimerCard.value_text(rl[i]): return false
	return true

func _txt() -> String:
	var reads: Node = PrimerCard.host_node().find_child("PrimerReadouts", true, false) if PrimerCard.is_open() else null
	if reads == null: return "no readouts"
	var out: Array = []
	for r in reads.get_children():
		var v: Label = r.find_child("Value", true, false)
		if v != null: out.append(v.text)
	return ", ".join(out)

# ---- layout at one size: every card, every step --------------------------------------------------------------------------------------------
func _layout(sz: Vector2i, kind: String) -> void:
	CbLayout.forced = kind
	root.size = sz; await frames(4); CbLayout.update(root); app._relayout(); await frames(4)
	app.start_level("L10", true); await frames(10); await wait_notebook(); Notebook.close(app); await frames(4)
	var tag := "%dx%d %s" % [sz.x, sz.y, kind]
	var keys0 := {}
	for id in card_ids():
		PrimerCard.open(app, [str(id)], Callable(), false); await frames(4)
		for st in steps_of(str(id)):
			if st > 0: await press(btn(PrimerCard.host_node(), "PrimerNext"))
			await frames(2)
			_check_layout("%s %s step %d" % [tag, id, st + 1], kind, keys0)
		PrimerCard.close_now(); await frames(2)
	# the Concepts list fits too
	PrimerList.open(app); await frames(4)
	if PrimerList.is_open():
		var pn: Control = PrimerList._host.get_child(1) as Control
		var vp := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		check(pn != null and vp.grow(1.0).encloses(pn.get_global_rect()), "%s: the Concepts list fits the window" % tag)
	PrimerList.close_now(); await frames(2)
	Notebook.close(app); await frames(2)

func _check_layout(tag: String, kind: String, keys0: Dictionary) -> void:
	var host := PrimerCard.host_node(); var pn := PrimerCard.panel()
	if host == null or pn == null: check(false, "%s: no card" % tag); return
	var vs: Vector2 = app.get_viewport().get_visible_rect().size
	var ins: Vector4 = app.inset
	var safe := Rect2(Vector2(ins.x, ins.y), vs - Vector2(ins.x + ins.z, ins.y + ins.w))
	var pr := pn.get_global_rect()
	check(safe.grow(1.0).encloses(pr), "%s: the card %s fits the safe area %s" % [tag, str(pr), str(safe)])
	if kind != "phone" and app.chrome != null and app.chrome.panel != null and (app.chrome.panel as Control).is_visible_in_tree():
		var band := (app.chrome.panel as Control).get_global_rect()
		check(pr.end.y <= band.position.y + 0.5, "%s: the card ends above the console band (%.0f <= %.0f)" % [tag, pr.end.y, band.position.y])
	check(app.modal() == host, "%s: nothing is over the card (it is the top modal)" % tag)
	var small: Array = []; var out: Array = []
	var nodes: Array = []; _find(host, func(n): return (n is Label or n is Button) and (n as Control).is_visible_in_tree(), nodes)
	for l in nodes:
		var fs := 0
		if l is Label: fs = (l as Label).label_settings.font_size if (l as Label).label_settings != null else (l as Label).get_theme_font_size("font_size")
		else: fs = (l as Button).get_theme_font_size("font_size")
		if str(l.text) != "" and fs < 16: small.append("%s (%d px)" % [str(l.text).left(20), fs])
		if str(l.text) != "" and not pr.grow(2.0).encloses((l as Control).get_global_rect()): out.append(str(l.text).left(24))
	check(small.is_empty(), "%s: no text under 16 px %s" % [tag, str(small)])
	check(out.is_empty(), "%s: every text is on the card %s" % [tag, str(out)])
	var pic: PrimerPic = host.find_child("PrimerPic", true, false)
	if pic != null:
		var rs: Array = pic.label_rects(); var box := Rect2(Vector2.ZERO, pic.size)
		var bad := 0
		for i in rs.size():
			if not box.grow(1.0).encloses(rs[i]): bad += 1
			for j in range(i + 1, rs.size()): if (rs[i] as Rect2).grow(-1.0).intersects((rs[j] as Rect2).grow(-1.0)): bad += 1
		check(bad == 0, "%s: the picture's %d labels are apart and inside (%d clashes)" % [tag, rs.size(), bad])
		check(pic.size.y >= 120.0, "%s: the picture has room (%.0f px)" % [tag, pic.size.y])
	for nm in ["PrimerSkip", "PrimerBack", "PrimerNext"]:
		var b := btn(host, nm)
		check(b != null and b.is_visible_in_tree(), "%s: %s is there" % [tag, nm])
		if b == null: continue
		var r := b.get_global_rect()
		if not keys0.has(nm): keys0[nm] = r
		check((keys0[nm] as Rect2).is_equal_approx(r), "%s: %s stays in place (%s, first %s)" % [tag, nm, str(r), str(keys0[nm])])
		if kind == "phone": check(r.size.y >= EqTheme.PHONE_TAP - 0.5, "%s: %s is a thumb-size key (%.0f px)" % [tag, nm, r.size.y])
