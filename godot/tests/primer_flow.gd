extends SceneTree
## Concept primers (owner 11-30), inside the full app, by presses on the card's own keys:
##  - the gate: every campaign stage with cards, played in order on a fresh save, opens its cards on top before the notebook; Skip closes them and the
##    notebook follows; the cards are marked seen; the same stage again goes straight to the notebook; the notebook's "Concepts for this job" opens them
##    again and the last Next comes back to the notebook. The lab path: a job picked in the lab opens its cards before the briefing card, and the
##    briefing card opens them again. A Chemical library stage on a fresh save owes its cards and every card they need: it opens its own newest
##    two in full and, before them, one "Basics this job uses" screen that lists the rest as rows (title and summary); a row opens its card and
##    comes back; Continue goes on; every owed card is marked offered, the unopened ones stay unread in the Concepts list. No stage on any path
##    opens more than two full cards plus one basics screen, and the basics screen fits at every size.
##  - Esc closes a card and what follows it still opens; Right / Left walk the steps.
##  - the Concepts list (pause menu) lists every card and opens each; closing the card comes back to the list.
##  - every card, every step, at 1920x1080, 1280x800, 2560x1440 and on the phone layout (2424x1080): the card fits the safe area, stays above the
##    console band in a level, every text is on the card at 16 px or more, the picture's labels are apart and inside, nothing is over the card,
##    and Skip, Back and Next keep the same place on every step of every card.
##  - "what you saw" (`pr.<id>.saw`): the verdict sentence is not on the card before the first press and is there after it (Show or a chip), at every size, and the card still fits.
##  - guess first: on a card's demo step the card asks its question and the readouts are dashes (names stay) until a chip or Show is pressed; Skip,
##    Back and Next do not move; after the press the numbers are the engine's.
##    The picture too: what answers the question (the ceiling curves, the "after" molecules, a bar's height, a ladder's later levels; PrimerPic.GUESS) is
##    not drawn before the press and is drawn after, asked of the node (answer_all / answer_drawn), not by pixels.
##  - the demo: every chip of every control, pressed, puts the engine's own answer (primerDemo) on the card: each readout's text is the engine's
##    number at the engine's decimals, and the chosen chip is the lit one.
##  - a card reopened (replay) shows one Close: the left key is gone on the last step, Back and Next do not move; no two visible keys share a label.
##  - a readout's name is never cut with an ellipsis (it wraps), at every size.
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
	await _reopen(); print("PRIMER-FLOW reopen: %d checks" % (checks - t0)); t0 = checks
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
	EqSettings.primers_seen.clear(); EqSettings.primers_read.clear()
	var seen: Array = []
	var basics_stages: Array = []
	var stages: Array = []
	for c in cat().cards:
		for st in c.stages: if not str(st).begins_with("LIB_") and not stages.has(str(st)): stages.append(str(st))
	stages.sort_custom(func(a, b):
		var ra := 1 if str(a).begins_with("CAREER") else 0
		var rb := 1 if str(b).begins_with("CAREER") else 0   # the Career stages come last, as in play
		if ra != rb: return ra < rb
		return a < b)
	check(stages.size() >= 40 and stages.has("L29") and stages.has("L39") and stages.has("CAREER"), "the campaign stages with cards, chapters 0 to 10 and the Career (%d): %s" % [stages.size(), str(stages)])
	for id in stages:
		var pl: Dictionary = app.b.q("primerDue", [id, seen.duplicate()])
		var want: Array = pl.due
		var expect_ids: Array = (["@basics"] if not (pl.basics as Array).is_empty() else []) + (pl.cards as Array)
		if not (pl.basics as Array).is_empty(): basics_stages.append(id)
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
		check(PrimerCard.ids == expect_ids, "%s: the card holds %s (%s)" % [id, str(expect_ids), str(PrimerCard.ids)])
		check(PrimerCard.ids.filter(func(x): return x != "@basics").size() <= 2 and PrimerCard.ids.count("@basics") <= 1, "%s: at most two full cards and one basics screen (%s)" % [id, str(PrimerCard.ids)])
		check(nb() == null, "%s: the notebook waits under the cards" % id)
		var title: Label = PrimerCard.host_node().find_child("PrimerTitle", true, false) if PrimerCard.is_open() else null
		var c0 := PrimerCard.card(app, str(expect_ids[0]))
		var t0 := PrimerCard.ui(app, "basics.title") if str(expect_ids[0]) == "@basics" else str(c0.get("title", "?"))
		check(title != null and title.text == t0, "%s: the first page shows its title (%s)" % [id, t0])
		if str(expect_ids[0]) == "@basics": await _basics_walk(id, pl)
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
		var opl: Dictionary = (app.b.q("primerDue", [id, []]) as Dictionary).ownPlan
		var own: Array = (["@basics"] if not (opl.basics as Array).is_empty() else []) + (opl.cards as Array)
		var again := btn(nb(), "Concepts")
		check(again != null, "%s: the notebook has Concepts for this job" % id)
		if again != null:
			await press(again)
			check(PrimerCard.is_open() and PrimerCard.ids == own and PrimerCard.replay, "%s: the notebook's key opens the job's cards again (%s)" % [id, str(PrimerCard.ids)])
			var total := 0
			for o in own: total += 1 if str(o) == "@basics" else steps_of(str(o))
			for k in total:
				var nx := btn(PrimerCard.host_node(), "PrimerNext")
				if nx != null: await press(nx)
			check(not PrimerCard.is_open() and nb() != null, "%s: the last Next closes the cards and the notebook is still there" % id)
		Notebook.close(app); await frames(2)
	check(basics_stages == ["L10"], "the campaign in order has one basics screen, at L10 (%s)" % str(basics_stages))
	app.to_title(); await frames(10)

## The basics screen on the card now: its rows are the plan's basics (title and summary each), a row opens its card and the screen comes back,
## Continue goes to the next page. Leaves the screen open on its first page.
func _basics_walk(id: String, pl: Dictionary) -> void:
	var host := PrimerCard.host_node()
	var basics: Array = pl.basics
	check(PrimerCard.basics_ids == basics, "%s: the screen lists %s (%s)" % [id, str(basics), str(PrimerCard.basics_ids)])
	var next_b := btn(host, "PrimerNext")
	check(next_b != null and next_b.text == PrimerCard.ui(app, "continue"), "%s: the one key to go on says Continue" % id)
	var bk := btn(host, "PrimerBack")
	check(bk != null and bk.disabled, "%s: Back is off on the basics screen" % id)
	for b in basics:
		var row := btn(host, "BasicsRow_" + str(b))
		check(row != null, "%s: a row for %s" % [id, b])
		if row == null: continue
		var item: Node = row.get_parent()
		var tl: Label = item.find_child("RowTitle", true, false); var sm: Label = item.find_child("RowSummary", true, false)
		check(tl != null and tl.text == str(PrimerCard.card(app, str(b)).title) and sm != null and sm.text == str(PrimerCard.card(app, str(b)).summary) and sm.text != "", "%s: row %s says its title and its one-line summary" % [id, b])
	var rows_before := PrimerCard.basics_ids.size()
	var pick := str(basics[basics.size() - 1])
	var read_before := EqSettings.primers_read.has(pick)
	await press(btn(host, "BasicsRow_" + pick))
	check(PrimerCard.is_open() and PrimerCard.ids == [pick] and PrimerCard.replay, "%s: row %s opens its card in full (%s)" % [id, pick, str(PrimerCard.ids)])
	check(EqSettings.primers_read.has(pick), "%s: opening %s marks it read" % [id, pick])
	check(not read_before, "%s: %s was unread before the row was opened" % [id, pick])
	for i in steps_of(pick): await press(btn(PrimerCard.host_node(), "PrimerNext"))
	await frames(4)
	check(PrimerCard.is_open() and PrimerCard.ids[0] == "@basics" and PrimerCard.page == 0 and PrimerCard.basics_ids.size() == rows_before, "%s: closing the card comes back to the basics screen (%s)" % [id, str(PrimerCard.ids)])
	check(PrimerCard.ids.slice(1) == pl.cards, "%s: the stage's own cards still follow (%s)" % [id, str(PrimerCard.ids)])

# ---- the lab path: a job picked in the lab opens its cards before the briefing card; the briefing card opens them again ----------------------------
func _lab() -> void:
	for i in 300:
		if LabHome.is_up() and app.root.get_node_or_null("title") != null: break
		await frames(1)
	check(LabHome.is_up(), "the lab is up behind the title")
	if not LabHome.is_up(): return
	EqSettings.primers_seen.clear(); EqSettings.primers_read.clear()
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
	EqSettings.primers_seen.clear(); EqSettings.primers_read.clear()
	var sid := "LIB_ETHYL_ACETATE"
	var pl: Dictionary = app.b.q("primerDue", [sid, []])
	var want: Array = pl.due
	var own: Array = pl.own
	check(want.size() > own.size(), "library: a fresh save owes the foundations (%s) as well as %s's own cards (%s)" % [str(want), sid, str(own)])
	var order := card_ids()
	var sorted_ok := true
	for i in range(1, want.size()): sorted_ok = sorted_ok and order.find(want[i]) > order.find(want[i - 1])
	check(sorted_ok, "library: foundations first (play order)")
	check((pl.cards as Array).size() == 2 and (pl.basics as Array).size() == want.size() - 2, "library: two full cards (%s) and the rest as basics rows (%s)" % [str(pl.cards), str(pl.basics)])
	for lid in lib_stages():
		var q: Dictionary = app.b.q("primerDue", [str(lid), []])
		check((q.cards as Array).size() <= 2 and ((q.cards as Array) + (q.basics as Array)).size() == (q.due as Array).size(), "library: %s opens at most two full cards (%s) and lists the rest (%d rows)" % [lid, str(q.cards), (q.basics as Array).size()])
	LabHome.brief(app, null, sid); await frames(8)
	var expect_ids: Array = ["@basics"] + (pl.cards as Array)
	check(PrimerCard.is_open() and PrimerCard.ids == expect_ids, "library: %s opens the basics screen and %s (%s)" % [sid, str(pl.cards), str(PrimerCard.ids)])
	check(app.root.get_node_or_null("homecard") == null, "library: the stage's briefing card waits behind the cards")
	for w in want: check(EqSettings.primers_seen.has(str(w)), "library: %s is marked offered as soon as the screen is up" % w)
	check(EqSettings.primers_read.is_empty(), "library: nothing is read yet (%s)" % str(EqSettings.primers_read))
	await _basics_walk(sid, pl)
	# open a second row too, then go on: Continue shows the stage's own first card
	var second := str(pl.basics[0])
	await press(btn(PrimerCard.host_node(), "BasicsRow_" + second))
	check(PrimerCard.ids == [second], "library: a second row opens %s" % second)
	await press(btn(PrimerCard.host_node(), "PrimerSkip")); await frames(4)
	check(PrimerCard.is_open() and PrimerCard.ids[0] == "@basics", "library: Skip on a row's card comes back to the basics screen as well")
	await press(btn(PrimerCard.host_node(), "PrimerNext"))
	check(PrimerCard.page == 1 and PrimerCard.ids[1] == str(pl.cards[0]) and PrimerCard.step == 0, "library: Continue goes to the stage's first full card (%s)" % str(PrimerCard.ids[PrimerCard.page]))
	await press(btn(PrimerCard.host_node(), "PrimerSkip")); await frames(6)
	check(app.root.get_node_or_null("homecard") != null, "library: Skip and the stage's briefing card follows")
	if app.root.get_node_or_null("homecard") != null: app.root.get_node("homecard").queue_free()
	await frames(6)
	# the Concepts list: the cards that were only listed say unread, the two opened do not
	PrimerList.open(app); await frames(4)
	var unread := 0
	for b in pl.basics:
		var lb := btn(PrimerList._host, "List_" + str(b))
		var has_mark := lb != null and lb.text.contains(PrimerCard.ui(app, "list.unread"))
		var opened := EqSettings.primers_read.has(str(b))
		check(lb != null and has_mark == (not opened), "library: the list marks %s %s" % [b, "read" if opened else "unread"])
		if not opened: unread += 1
	check(unread == (pl.basics as Array).size() - 2, "library: %d of the basics rows are still unread" % unread)
	PrimerList.close_now(); await frames(2)
	LabHome.brief(app, null, sid); await frames(8)
	check(not PrimerCard.is_open(), "library: the same stage again opens no cards (all offered)")
	if app.root.get_node_or_null("homecard") != null: app.root.get_node("homecard").queue_free()
	await frames(4)

func lib_stages() -> Array:
	var out: Array = []
	for c in cat().cards:
		for st in c.stages: if str(st).begins_with("LIB_") and not out.has(str(st)): out.append(str(st))
	return out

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

# ---- a reopened card (Concepts list, "Concepts for this job"): one Close, and the keys stay put ---------------------------------------------------
## The visible buttons on the card that are keys (not the demo's chips): their labels, in order.
func _key_labels() -> Array:
	var nodes: Array = []; _find(PrimerCard.host_node(), func(n): return n is Button and (n as Button).is_visible_in_tree() and not str(n.name).begins_with("PrimerChip_"), nodes)
	return nodes.map(func(b): return (b as Button).text)

func _dup_labels() -> Array:
	var seen := {}; var dup: Array = []
	for t in _key_labels():
		if t == "": continue
		if seen.has(t) and not dup.has(t): dup.append(t)
		seen[t] = true
	return dup

func _reopen() -> void:
	for id in card_ids():
		PrimerCard.open(app, [str(id)], Callable(), true); await frames(3)
		var host := PrimerCard.host_node()
		var back0: Rect2 = btn(host, "PrimerBack").get_global_rect(); var next0: Rect2 = btn(host, "PrimerNext").get_global_rect()
		var n := steps_of(str(id))
		for st in n:
			if st > 0: await press(btn(PrimerCard.host_node(), "PrimerNext"))
			host = PrimerCard.host_node()
			var last := st == n - 1
			var sk := btn(host, "PrimerSkip"); var nx := btn(host, "PrimerNext"); var bk := btn(host, "PrimerBack")
			check(_dup_labels().is_empty(), "reopen %s step %d: no two visible buttons share a label (%s)" % [id, st + 1, str(_key_labels())])
			check(sk.is_visible_in_tree() != last, "reopen %s step %d: the left Close is %s" % [id, st + 1, "gone on the last step" if last else "there"])
			check(nx.text == PrimerCard.ui(app, "close") if last else nx.text != PrimerCard.ui(app, "close"), "reopen %s step %d: the right key says %s" % [id, st + 1, "Close on the last step" if last else "Next"])
			check(bk.get_global_rect().is_equal_approx(back0) and nx.get_global_rect().is_equal_approx(next0), "reopen %s step %d: Back and Next did not move" % [id, st + 1])
		await press(btn(PrimerCard.host_node(), "PrimerNext"))
		check(not PrimerCard.is_open(), "reopen %s: the one Close closes the card" % id)
		PrimerCard.close_now(); await frames(2)
	# a first showing keeps both of its keys: Skip and "To the job" are different words
	PrimerCard.open(app, [str(card_ids()[0])], Callable(), false); await frames(3)
	for i in steps_of(str(card_ids()[0])) - 1: await press(btn(PrimerCard.host_node(), "PrimerNext"))
	check(btn(PrimerCard.host_node(), "PrimerSkip").is_visible_in_tree() and _dup_labels().is_empty(), "reopen: a first showing keeps Skip beside its last key (%s)" % str(_key_labels()))
	PrimerCard.close_now(); await frames(2)

# ---- the demos: every chip puts the engine's own numbers on the card --------------------------------------------------------------------
func _demos() -> void:
	for id in card_ids():
		PrimerCard.stops.erase(str(id))
		PrimerCard.open(app, [str(id)], Callable(), true); await frames(3)
		for i in steps_of(str(id)) - 1: await press(btn(PrimerCard.host_node(), "PrimerNext"))
		var kind := demo_of(str(id))
		var base: Dictionary = app.b.q("primerDemo", [kind, -1, -1])
		var host := PrimerCard.host_node()
		var qtxt := str(PrimerCard.card(app, str(id)).get("question", ""))
		var g: Node = host.find_child("PrimerGuess", true, false)
		var ql: Label = host.find_child("PrimerQuestion", true, false)
		check(g != null and ql != null and qtxt != "" and ql.text == qtxt and btn(host, "PrimerShow") != null, "demo %s: the demo step asks its question (%s) and has a Show key" % [id, qtxt])
		check(_dashes(base), "demo %s: the readouts are dashes before the first press (%s)" % [id, _txt()])
		var pic0: PrimerPic = host.find_child("PrimerPic", true, false)
		check(pic0 != null and pic0.hide_nums, "demo %s: the picture leaves its numerals off before the first press" % id)
		# guess first, the picture too: what answers the question is not drawn before the first press (a query on the node, no pixels)
		var ans_all: Array = pic0.answer_all(); ans_all.sort()
		if kind in ["duty", "hx", "kp"]: check(ans_all.is_empty(), "demo %s: the question is answered by a readout, the picture draws nothing that answers it (%s)" % [id, str(ans_all)])
		else: check(not ans_all.is_empty(), "demo %s: the picture has answer-bearing elements to hide" % id)
		check(pic0.answer_drawn().is_empty(), "demo %s: no answer-bearing element is drawn before the first press (%s)" % [id, str(pic0.answer_drawn())])
		# the caption names a kind of drawing (a line, a shaded band) only when the picture draws one at entry: no "Solid line" or "its curve" over a picture
		# that leaves the curves off until the first press (nits 1 and 2: night, shift, bed)
		var capn: Node = host.find_child("PrimerCaption", true, false)
		if capn != null:
			var cap_words := {"series": "\\b(line|lines|curve|curves|solid|dashed)\\b", "band": "\\b(shaded|shade|band|bands)\\b"}
			var cap_scene := {"series": "series", "band": "bands"}
			for k in cap_words.keys():
				var total := (pic0.scene.get(cap_scene[k], []) as Array).size()
				var hidden := 0
				for a in ans_all: if str(a).begins_with(str(k) + ":"): hidden += 1
				var rx := RegEx.create_from_string("(?i)" + str(cap_words[k]))
				if rx.search((capn as Label).text) != null:
					check(total - hidden > 0, "demo %s: the caption names a %s but the picture draws none before the first press (%s)" % [id, k, (capn as Label).text])
		if id == "bed":
			check(ans_all.has("band:0") and ans_all.has("band:1"), "demo bed: the asleep and sinter bands answer the question, so they wait for the first press (%s)" % str(ans_all))
		var saw_txt := str(PrimerCard.card(app, str(id)).get("saw", ""))
		check(host.find_child("PrimerSaw", true, false) == null, "demo %s: the \"what you saw\" sentence is not on the card before the first press" % id)
		var foot0 := {}
		for nm in ["PrimerSkip", "PrimerBack", "PrimerNext"]: foot0[nm] = btn(host, nm).get_global_rect()
		await press(btn(host, "PrimerShow"))
		var sawn: Node = host.find_child("SawText", true, false)
		if saw_txt != "": check(sawn != null and (sawn as Label).text == saw_txt and (sawn as Label).is_visible_in_tree(), "demo %s: after the first press the card says what you saw" % id)
		else: check(sawn == null, "demo %s: a card without a saw sentence draws none" % id)
		var ans_after: Array = pic0.answer_drawn(); ans_after.sort()
		check(ans_after == ans_all, "demo %s: after Show every answer-bearing element is drawn (%s of %s)" % [id, str(ans_after), str(ans_all)])
		check(host.find_child("PrimerGuess", true, false) == null, "demo %s: Show takes the question away" % id)
		check(_same(PrimerCard.last, base) and _shown(base), "demo %s: after Show the card shows the engine's answer at the default stops (%s)" % [id, _txt()])
		check(not pic0.hide_nums, "demo %s: after Show the picture has its numerals" % id)
		var still := true
		for nm in foot0.keys(): still = still and (foot0[nm] as Rect2).is_equal_approx(btn(host, nm).get_global_rect())
		check(still, "demo %s: Skip, Back and Next did not move" % id)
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
		# a chip is a first press too: the question goes and the numbers are the engine's at that stop
		PrimerCard.open(app, [str(id)], Callable(), true); await frames(3)
		for i in steps_of(str(id)) - 1: await press(btn(PrimerCard.host_node(), "PrimerNext"))
		check(_dashes(base) and PrimerCard.host_node().find_child("PrimerGuess", true, false) != null, "demo %s: asked again on a new opening, dashes again" % id)
		var c0: Dictionary = ctls[0]
		var last_stop: int = (c0.stops as Array).size() - 1
		await press(btn(PrimerCard.host_node(), "PrimerChip_%s_%d" % [str(c0.id), last_stop]))
		var s0: Array = PrimerCard.stops.get(str(id), [-1, -1])
		var e0: Dictionary = app.b.q("primerDemo", [kind, int(s0[0]), int(s0[1])])
		check(PrimerCard.host_node().find_child("PrimerGuess", true, false) == null and _same(PrimerCard.last, e0) and _shown(e0), "demo %s: a chip pressed first shows the engine's numbers at that stop (%s)" % [id, _txt()])
		PrimerCard.close_now(); await frames(2)
		PrimerCard.stops.erase(str(id))

func _same(a: Dictionary, b: Dictionary) -> bool: return JSON.stringify(a) == JSON.stringify(b)

## Every readout row shows the engine's name and a dash for its number (the demo step before the first press).
func _dashes(eng: Dictionary) -> bool:
	var reads: Node = PrimerCard.host_node().find_child("PrimerReadouts", true, false) if PrimerCard.is_open() else null
	if reads == null: return false
	var rl: Array = eng.get("read", [])
	if reads.get_child_count() != rl.size(): return false
	for i in rl.size():
		var row: Node = reads.get_node_or_null("PrimerRead%d" % i)
		if row == null: return false
		var v: Label = row.find_child("Value", true, false); var n: Label = row.find_child("Name", true, false)
		if v == null or v.text != "–" or n == null or n.text != str(rl[i].label): return false
	return true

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
	var plate = app.look2._banner_lbl if app.look2 != null and "_banner_lbl" in app.look2 else null   # the view plate ("Drafting table · B: the hall") above the level
	check(plate != null, "%s: the level has its view plate" % tag)
	if plate != null and kind != "phone": check((plate as Label).is_visible_in_tree(), "%s: the view plate shows while no card is open" % tag)
	for id in card_ids():
		PrimerCard.open(app, [str(id)], Callable(), false); await frames(4)
		if plate != null: check(not (plate as Label).is_visible_in_tree(), "%s %s: the view plate is hidden while the card is open" % [tag, id])
		for st in steps_of(str(id)):
			if st > 0: await press(btn(PrimerCard.host_node(), "PrimerNext"))
			await frames(2)
			_check_layout("%s %s step %d" % [tag, id, st + 1], kind, keys0)
			if st == steps_of(str(id)) - 1 and str(PrimerCard.card(app, str(id)).get("saw", "")) != "":   # the demo step after the first press: the verdict is there, and the card still fits
				var host2 := PrimerCard.host_node()
				check(host2.find_child("PrimerSaw", true, false) == null, "%s %s: no \"what you saw\" before the first press" % [tag, id])
				await press(btn(host2, "PrimerShow")); await frames(2)
				check(PrimerCard.host_node().find_child("SawText", true, false) != null, "%s %s: \"what you saw\" is there after the first press" % [tag, id])
				_check_layout("%s %s step %d after the first press" % [tag, id, st + 1], kind, keys0)
		PrimerCard.close_now(); await frames(2)
	await frames(3)
	if plate != null and kind != "phone": check((plate as Label).is_visible_in_tree(), "%s: the view plate is back when the card is closed" % tag)
	# the basics screen at its fullest (the library stage with the most owed cards) fits, and every row is there, whole and reachable
	var bp: Dictionary = app.b.q("primerDue", ["LIB_PROPYLENE", []])
	PrimerCard.open(app, bp.cards, Callable(), false, bp.basics); await frames(4)
	check(PrimerCard.is_open() and PrimerCard.ids[0] == "@basics", "%s: the basics screen is up (%s)" % [tag, str(PrimerCard.ids)])
	_check_layout("%s basics" % tag, kind, keys0)
	await _check_basics("%s basics" % tag, kind, (bp.basics as Array).size())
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
	var nodes: Array = []; _find(host, func(n): return (n is Label or n is Button) and (n as Control).is_visible_in_tree() and not _in_scroll(n), nodes)   # a scrolling list is checked by its own test (_check_basics)
	for l in nodes:
		var fs := 0
		if l is Label: fs = (l as Label).label_settings.font_size if (l as Label).label_settings != null else (l as Label).get_theme_font_size("font_size")
		else: fs = (l as Button).get_theme_font_size("font_size")
		if str(l.text) != "" and fs < 16: small.append("%s (%d px)" % [str(l.text).left(20), fs])
		if str(l.text) != "" and not pr.grow(2.0).encloses((l as Control).get_global_rect()): out.append(str(l.text).left(24))
	check(small.is_empty(), "%s: no text under 16 px %s" % [tag, str(small)])
	check(out.is_empty(), "%s: every text is on the card %s" % [tag, str(out)])
	var cut: Array = []
	var rd: Node = host.find_child("PrimerReadouts", true, false)
	if rd != null: for l in _all_labels(rd): if (l as Label).get_line_count() > (l as Label).get_visible_line_count() or (l as Label).text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS: cut.append((l as Label).text.left(24))
	check(cut.is_empty(), "%s: no readout name is cut %s" % [tag, str(cut)])
	var pic: PrimerPic = host.find_child("PrimerPic", true, false)
	if pic != null:
		var rs: Array = pic.label_rects(); var box := Rect2(Vector2.ZERO, pic.size)
		var bad := 0
		for i in rs.size():
			if not box.grow(1.0).encloses(rs[i]): bad += 1
			for j in range(i + 1, rs.size()): if (rs[i] as Rect2).grow(-1.0).intersects((rs[j] as Rect2).grow(-1.0)): bad += 1
		check(bad == 0, "%s: the picture's %d labels are apart and inside (%d clashes)" % [tag, rs.size(), bad])
		check(pic.size.y >= 120.0, "%s: the picture has room (%.0f px)" % [tag, pic.size.y])
	check(_dup_labels().is_empty(), "%s: no two visible buttons share a label (%s)" % [tag, str(_key_labels())])
	for nm in ["PrimerSkip", "PrimerBack", "PrimerNext"]:
		var b := btn(host, nm)
		check(b != null and b.is_visible_in_tree(), "%s: %s is there" % [tag, nm])
		if b == null: continue
		var r := b.get_global_rect()
		if not keys0.has(nm): keys0[nm] = r
		check((keys0[nm] as Rect2).is_equal_approx(r), "%s: %s stays in place (%s, first %s)" % [tag, nm, str(r), str(keys0[nm])])
		if kind == "phone": check(r.size.y >= EqTheme.PHONE_TAP - 0.5, "%s: %s is a thumb-size key (%.0f px)" % [tag, nm, r.size.y])

func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

## The basics screen: the list is on the card; every row is reachable (scrolled into view it sits inside the list), whole text (no ellipsis), a phone
## row is a thumb-size target; on the desktop and handheld sizes every row is in view without scrolling.
func _check_basics(tag: String, kind: String, n: int) -> void:
	var host := PrimerCard.host_node()
	if host == null: check(false, "%s: no screen" % tag); return
	var pn := PrimerCard.panel().get_global_rect()
	var sc: ScrollContainer = host.find_child("BasicsScroll", true, false)
	var rows: Node = host.find_child("BasicsRows", true, false)
	check(sc != null and rows != null and rows.get_child_count() == n, "%s: %d rows (%d)" % [tag, n, rows.get_child_count() if rows != null else -1])
	if sc == null or rows == null: return
	var vis := sc.get_global_rect()
	check(pn.grow(2.0).encloses(vis) and vis.size.y >= 120.0, "%s: the list is on the card and has room (%s on %s)" % [tag, str(vis), str(pn)])
	var cut: Array = []
	for r in rows.get_children():
		if not vis.grow(1.0).encloses((r as Control).get_global_rect()): cut.append(r.name)
	if kind != "phone": check(cut.is_empty(), "%s: every row is in view without scrolling (%d of %d cut: %s; list %s)" % [tag, cut.size(), n, str(cut), str(vis)])
	var unreached: Array = []
	for r in rows.get_children():
		sc.ensure_control_visible(r as Control); await frames(2)
		if not vis.grow(1.0).encloses((r as Control).get_global_rect()): unreached.append(r.name)
	sc.scroll_vertical = 0; await frames(2)
	check(unreached.is_empty(), "%s: every row can be scrolled into view %s" % [tag, str(unreached)])
	var trimmed: Array = []
	for l in _all_labels(rows): if (l as Label).get_line_count() > (l as Label).get_visible_line_count(): trimmed.append((l as Label).text.left(20))
	check(trimmed.is_empty(), "%s: no row text is cut %s" % [tag, str(trimmed)])
	if kind == "phone":
		var small: Array = []
		for r in rows.get_children(): if (r as Control).size.y < EqTheme.PHONE_TAP - 0.5: small.append(r.name)
		check(small.is_empty(), "%s: every row is a thumb-size target %s" % [tag, str(small)])

func _all_labels(n: Node) -> Array:
	var out: Array = []
	_find(n, func(x): return x is Label, out)
	return out
