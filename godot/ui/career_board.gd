class_name CareerBoard
extends Ch9Board
## CAREER: the plant manager's office. A calendar strip with the ADVANCE key, the cash ledger, four plant health cards (catalyst, exchanger U, compressor wear,
## inspection, rate knob, turnaround booking), the inbox of contract offers, investment keys, the annual review as typed memos and the ending stamp.
## Pure view of levelView(): every edit leaves as act(name, args) (accept, decline, setRate, inspect, buyCatalyst, turnaround, cancelTurnaround, hireCrew, invest, advance).
const MON := ["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]
const PLANT_COL := {"nh3": Color("#2D5DA8"), "acid": Color("#C8793C"), "meoh": Color("#2E8B57"), "etoh": Color("#8A5BA8")}
const PLANT_TAG := {"nh3": "Ammonia", "acid": "Sulfuric acid", "meoh": "Methanol", "etoh": "Ethanol"}   ## one name per product; the formula appears once, on the plant card
const END_NAME := {"chief": "Flagship", "steady": "Steady", "sold": "Sold", "shut": "Shut down"}
const INV_NAME := {"heat": "HEAT RECOVERY", "abate": "EMISSIONS ABATEMENT", "safety": "SAFETY SYSTEMS"}
var app_ref = null
var _ta := {}                 ## plant -> {m, crane, crew}: the turnaround being drafted
var _cards := {}              ## plant id -> its card (the alert strip scrolls to it)
var _lock_until := 0          ## msec: +3 MONTHS stays dark for about a second after a stop at a warning, so a double click cannot ride through it
var pin_scroll: ScrollContainer   ## F33: the pinned strip never grows past PIN_MAX of the board (warnings + the incident card and its slip): beyond that it scrolls on its own
const PIN_MAX := 0.6    ## bug 76: the pinned strip never takes more than 60 % (it was 85 %): the board below keeps room for its calendar and a card, and the strip scrolls on its own
var pin: VBoxContainer        ## the action row, the strike warning and a pending decision: outside the scroll, so they never move and never need a wheel
var _open := {}               ## plant id -> bool: the player's choice to open or fold a plant card (absent: the default, see _plant_open)
var _armed := {}              ## plant id -> true: BUY CATALYST was pressed once and waits (no timeout) for the confirming press or a CANCEL
var _book_msg := {}           ## plant id -> why BOOK did nothing (no catalyst charge yet), shown until the charge is bought
var _shown_warn: Array = []   ## the cores of the warnings drawn in this build: one warning is drawn once, however many notes carry it
var _below_warn: Array = []   ## the part of _shown_warn that is drawn BELOW the action row (the emissions and ending banners): a stop line that repeats one says "see below", never "see above"
var _lapse_warn := false     ## Advance was pressed with a Choose key armed: it did not run, the card says so (a second Advance lets the decision lapse)
var _dec_open := -1           ## the pending card's DETAILS: -1 default (open unless compact), 0 folded, 1 open
var _more := {}               ## banner or note name -> true: the player opened it past its two lines ("more")
var _hold_h := {}             ## plant id -> the card height before a purchase or a booking: the card never gets shorter under the cursor until the next month or until the player folds or opens a card
var _hold_month := -1
var _offer_lock_until := 0    ## msec: after an ACCEPT or DECLINE the other offers stay dark for under a second, so the next click cannot sign what slid up into the spot
var _insp_slot := {}          ## plant id -> {prefix, idx, size}: the Inspect key (or strike row) a second press just took away; its slot stays as an "Inspected" mark until the next month, so nothing slides under the cursor
var _alert_hold := {}         ## plant id -> {idx, h}: the alert row of a plant that was just inspected keeps its slot (an "inspected" line) until the next month
var _alert_rows := {}         ## plant id -> its row in the alert strip, as drawn now
var _hold_lbl := {}           ## pinned label name -> {h, idx}: the warning lines keep their height (or a spacer of it stays) until the next month, so an Inspect does not pull the keys under them up
var _last_run := "3"          ## the last multi-month key pressed ("3" or "next"): CONTINUE ANYWAY acknowledges and runs it again

## THE CALM DESK (interface pass, 12-23): one thing leads at a time. The waiting decision is a pair of cards; under it only the year strip, the cash and one row per plant; every other
## paper (offers, ledger, endings, investments, reviews, log) is one closed row that opens on a press. The phone's drawer and the classic look keep the old page.
func _calm() -> bool: return GlassSkin.on() and (CbLayout.phone or not _short())   # 1224: the phone's drawer has the same page, stacked, with thumb-high keys

func head(title: String, right := "") -> HBoxContainer:
	return super(title, right)

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

## One closed line: a colour mark (plants), the name with a dim line under it, one figure, one status word, a chevron. The whole line is the key.
func _row(nm: String, title: String, dim: String, figure: String, status: String, scol: Color, open: bool, cb: Callable, mark := Color(0, 0, 0, 0)) -> Button:
	var b := EqTheme.TapButton.new(); b.name = nm; b.focus_mode = Control.FOCUS_ALL; b.pressed.connect(cb); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new(); sb.bg_color = Color("#F4EEDC") if st == "normal" else Color("#FFFBEE"); sb.set_corner_radius_all(4)
		if st == "focus": sb.draw_center = false; sb.border_color = EqTheme.TEAL; sb.set_border_width_all(2)
		b.add_theme_stylebox_override(st, sb)
	var h := HBoxContainer.new(); h.name = "Line"; h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.offset_left = 12; h.offset_right = -10; h.add_theme_constant_override("separation", 12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h)
	if mark.a > 0.0:
		var m := ColorRect.new(); m.color = mark; m.custom_minimum_size = Vector2(6, 0); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(m); h.offset_left = 0
	var l := VBoxContainer.new(); l.name = "Names"; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.alignment = BoxContainer.ALIGNMENT_CENTER; l.add_theme_constant_override("separation", 0); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(l)
	l.add_child(lbl(title, 17, EqTheme.INK, "semi"))
	if dim != "":
		var dl := lbl(dim, 13, PENCIL, "sans"); dl.name = "Dim"; dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; dl.tooltip_text = dim; l.add_child(dl)
	if figure != "":
		var fl := lbl(figure, 19 if _big else 16, EqTheme.INK, "semi"); fl.name = "Figure"; fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(fl)
	if status != "":
		var sl := lbl(status, 14, scol, "semi"); sl.name = "Status"; sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; sl.custom_minimum_size.x = 128.0 if mark.a > 0.0 else 0.0; sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(sl)
	var ch := lbl("▴" if open else "▾", 15, PENCIL, "sans"); ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(ch)
	b.custom_minimum_size = Vector2(0, (62.0 if _big else 52.0) if dim != "" else (48.0 if _big else 42.0))
	if CbLayout.phone: b.custom_minimum_size.y = maxf(66.0 if dim != "" else 0.0, tmin())
	return b

## A closed paper: its row, and what `fill` builds under it (built either way: a warning may point at it), shown when the row is open.
func _section(id: String, title: String, status: String, fill: Callable) -> void:
	var open := _more.has("sec:" + id)
	body.add_child(_row("Section_" + id, title, "", "", status, PENCIL, open, func(): _toggle_more("sec:" + id)))
	var box := VBoxContainer.new(); box.name = "SectionBody_" + id; box.add_theme_constant_override("separation", 6); box.visible = open
	var page := body; page.add_child(box); body = box; fill.call(); body = page

## The page under the pinned strip on the calm desk.
func _calm_page(d: Dictionary) -> void:
	var over := bool(d.over)
	body.add_theme_constant_override("separation", 6)
	body.add_child(_calendar(d))
	if str(d.ending) != "": body.add_child(_ending(d))
	var al := _alerts(d); body.add_child(al)
	var cash := float(d.cashUSD); var last := float(d.lastMonthUSD)
	var hero := HBoxContainer.new(); hero.name = "CashHero"; hero.add_theme_constant_override("separation", 14); body.add_child(hero)
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 0); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hero.add_child(cv)
	var cn := lbl(_usd_m(cash / 1e6), 46 if _big else 36, STAMP_RED if cash < 0.0 else ink(), "head"); cn.name = "Cash"; cn.tooltip_text = _m(cash); cv.add_child(cn)
	cv.add_child(lbl("Cash", 14, ink(), "sans"))
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 0); sv.size_flags_vertical = Control.SIZE_SHRINK_END; hero.add_child(sv)
	var sn := lbl("%s of %s" % [_usd_m(float(d.get("opMarginTotalUSD", d.marginTotalUSD)) / 1e6), _usd_m(float(d.get("chiefMarginUSD", 140e6)) / 1e6, 0)], 22, ink(), "semi"); sn.name = "Score"; sn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; sv.add_child(sn)
	var sc := lbl("Earned, of the Flagship goal", 14, ink(), "sans"); sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; sv.add_child(sc)
	var nt := _advance_notes(d); body.add_child(nt)
	var nn := nt.find_child("NextNote", true, false) as Control
	if nn != null and _decision_pending(): nn.visible = false   # the card above says it
	if nn != null and CbLayout.phone:   # the drawer: seven lines on what stops a run wait behind one
		nn.visible = false; fold(body, "stops", "What stops a run", func(box: Control): var sl := lbl(str(d.get("nextNote", "")), 13, PENCIL, "sans"); sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sl.custom_minimum_size.x = 200; box.add_child(sl))
		(body.get_child(body.get_child_count() - 2) as Control).custom_minimum_size.y = tmin()
	var lm := nt.find_child("LastMonth", true, false) as Label
	if lm != null: lm.visible = absf(last) > 0.5 or str(d.get("lastEvent", "")) != ""; lm.text = lm.text.left(1).to_upper() + lm.text.substr(1)
	for p in view.get("plants", []):
		var c := _plant_card(p, d); body.add_child(c); _cards[str(p.id)] = c; _anchors["plant:" + str(p.id)] = c
	var n_off := (view.get("offers", []) as Array).size(); var n_con := (view.get("contracts", []) as Array).size()
	_section("offers", "Contracts", ("%d new offer%s" % [n_off, "" if n_off == 1 else "s"]) if n_off > 0 else ("%d active" % n_con if n_con > 0 else "none"), func(): _offers(); _contracts())
	_section("invest", "Investments and crews", "", func(): _invest())
	_section("ledger", "Ledger", "", func(): body.add_child(_ledger(d)))
	_section("endings", "Endings", "", func(): body.add_child(_endings()))
	var dc: Variant = d.get("decision", null)
	_section("review", "Reviews and decisions", "", func():
		if dc is Dictionary and not bool((dc as Dictionary).get("pending", false)): body.add_child(_decision_card(dc as Dictionary, over))
		_reviews(d))
	_section("log", "Site log", "", func(): _site_log())

func _site_log() -> void:
	var lg: Array = view.get("log", [])
	for i in range(lg.size() - 1, maxi(-1, lg.size() - 9), -1):
		var r: Dictionary = lg[i]; var sev := str(r.kind) in ["critical", "fine", "strike", "penalty", "notice"]
		var lr := lbl("%s  %s" % [str(r.get("stamp", "m%02d" % int(r.m))), str(r.label)], 12, STAMP_RED if sev else PENCIL); lr.name = "LogRow"
		lr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lr.custom_minimum_size = Vector2(160, 0); body.add_child(lr, true)   # F31: a long row (the plant fix, the contractor) used to stretch the whole board past the window after a resume

## Money on the calm desk: "$60.0M", "-$0.07M", "+$6.48M".
static func _usd_m(v: float, d := 1, plus := false) -> String:
	var a := "%.*f" % [d, absf(v)]
	return ("-" if v < 0.0 and a.to_float() > 0.0 else ("+" if plus else "")) + "$" + a + "M"
static func _tonnes(v: float) -> String:
	var t := str(int(round(v))); var i := t.length() - 3
	while i > 0: t = t.insert(i, ","); i -= 3
	return t + " t"

## "Sulfuric acid: DECISION: an economy catalyst grade, or the standard one" -> "An economy catalyst grade, or the standard one"
static func _plain_title(t: String) -> String:
	var i := t.find("DECISION: ")
	if i >= 0: t = t.substr(i + 10)
	return t.left(1).to_upper() + t.substr(1)
## The option's own name: the capitals its text opens with ("STAY ON SPOT: sell at...") in sentence case.
static func _option_name(o: Dictionary) -> String:
	var t := str(o.get("text", "")); var i := t.find(":")
	if i <= 0 or i > 28: return "Option " + str(o.label)
	return t.left(1) + t.substr(1, i - 1).to_lower()

## The waiting decision: a plain title, two equal cards (name, one figure, one line, its key), and the reading behind "Why".
func _decision_hero(dc: Dictionary, over: bool) -> Control:
	var det := _dec_open == 1; var tight := fit_h < 700.0
	var v := VBoxContainer.new(); v.name = "DecisionCard"; v.add_theme_constant_override("separation", 4 if tight else 8)
	var pn := str(dc.get("plantName", ""))
	var t := lbl((pn + ": " if pn != "" else "") + (_plain_title(str(dc.title)).left(1).to_lower() + _plain_title(str(dc.title)).substr(1) if pn != "" else _plain_title(str(dc.title))), 20 if tight else 26, EqTheme.INK, "semi"); t.name = "DecisionTitle"; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(220, 0); v.add_child(t)
	var pair := HBoxContainer.new(); pair.name = "DecisionCards"; pair.add_theme_constant_override("separation", 12); v.add_child(pair)
	var dv := VBoxContainer.new(); dv.name = "DecisionReading"; dv.add_theme_constant_override("separation", 6); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := lbl(str(dc.body), 14, PENCIL, "sans"); b.name = "DecisionBody"; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size = Vector2(220, 0); dv.add_child(b)
	var armed_lab := ""
	for o in dc.get("options", []):
		var ix := int(o.index); var lab := str(o.label); var ckey := "choose:%d" % ix; var carm := _armed.has(ckey); var cs := str(o.get("commitShort", "")); var eff := float(o.effMusd)
		if carm: armed_lab = lab
		var best := ix == int(dc.best) and bool(dc.get("learner", false))
		var cv := VBoxContainer.new(); cv.name = "OptionCard_" + lab; cv.add_theme_constant_override("separation", 0 if tight else 2)
		var nl := lbl(_option_name(o), 17, EqTheme.INK, "semi"); nl.name = "OptionName_" + lab; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; cv.add_child(nl)
		var cost := lbl(_usd_m(eff, 2, true) if absf(eff) >= 0.005 else "$0", 28 if tight else 42, STAMP_RED if eff < -0.005 else (OKGREEN if eff > 0.005 else EqTheme.INK), "head"); cost.name = "Cost_" + lab; cost.tooltip_text = "%+.2f MUSD against doing nothing" % eff
		if CbLayout.phone:   # the name and its figure share a line: title, cards and keys fit the drawer without a scroll
			var nr := HBoxContainer.new(); nr.add_theme_constant_override("separation", 8); cv.remove_child(nl); nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nr.add_child(nl); nr.add_child(cost); cv.add_child(nr)
		else: cv.add_child(cost)
		var mi := str(o.effectText).find(" over "); var span := str(o.effectText).substr(mi + 6).get_slice(" ", 0) if mi >= 0 else ""
		var line := cs if (cs != "" and cs.to_lower() != _option_name(o).to_lower()) else ("Expected over %s months" % span if span.is_valid_int() else "Nothing changes")
		var sub := lbl(line, 14, PENCIL, "sans"); sub.name = "CardNote_" + lab; sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.custom_minimum_size = Vector2(120, 0); sub.visible = not CbLayout.phone; cv.add_child(sub)
		var gap := Control.new(); gap.custom_minimum_size = Vector2(0, (2 if tight else 8) if not CbLayout.phone else 0); gap.size_flags_vertical = Control.SIZE_EXPAND_FILL; cv.add_child(gap)   # the two keys stand on one line whatever the line above them needs
		var k := key("Press again to confirm" if carm else "Choose " + lab, func(): _choose_press(ix, true, ckey), best or carm, 15); k.name = "Choose_" + lab; k.disabled = over or _busy; k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; k.custom_minimum_size.y = maxf(36 if tight else 44, tmin())
		k.tooltip_text = str(o.effectText) + (("\n" + str(o.get("commitText", ""))) if cs != "" else ""); cv.add_child(k)
		var pc := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color("#FFFBEE"); sb.border_color = Color("#C9B88F"); sb.set_border_width_all(1); sb.set_corner_radius_all(5)
		for sd in ["left", "right"]: sb.set("content_margin_" + sd, 12.0)
		for sd in ["top", "bottom"]: sb.set("content_margin_" + sd, 6.0 if tight else 10.0)
		pc.add_theme_stylebox_override("panel", sb); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(120, 0); pc.add_child(cv); pair.add_child(pc)
		var ef := lbl("%s: %s" % [_option_name(o), str(o.effectText)], 14, PENCIL, "sans"); ef.name = "Effect_" + lab; ef.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ef.custom_minimum_size = Vector2(220, 0); ef.visible = det; dv.add_child(ef)
		var ot := lbl(_option_name(o) + str(o.text).substr(maxi(str(o.text).find(":"), 0)), 14, PENCIL, "sans"); ot.name = "OptionText_" + lab; ot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ot.custom_minimum_size = Vector2(220, 0); ot.visible = det; dv.add_child(ot)
	# one row of one height under the cards, armed or not: Why, and (once a key is armed) the way back
	var foot := HBoxContainer.new(); foot.name = "DecisionFoot"; foot.add_theme_constant_override("separation", 10); foot.custom_minimum_size = Vector2(0, 34)
	if CbLayout.phone:   # the drawer is short: Why (or the way back) stands in the action row, where the two month keys that cannot be pressed now would be; the title keeps to one line: both keys stay above the fold
		t.autowrap_mode = TextServer.AUTOWRAP_OFF; t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; t.clip_text = true; t.tooltip_text = t.text; foot.custom_minimum_size.y = 0
		var ar := pin.find_child("ActionRow", false, false)
		if ar != null: (ar.get_child(0) as Control).add_child(foot)
		else: v.add_child(foot)
	else: v.add_child(foot)
	var kd := EqTheme.link_button("Why ▴" if det else "Why ▾", 18 if _big else 16); kd.name = "DecisionDetails"; kd.custom_minimum_size.y = maxf(32, tmin()); kd.tooltip_text = "The situation, each option in words and the advice."; kd.pressed.connect(func(): _dec_open = 0 if det else 1; _refresh_keep()); foot.add_child(kd)
	var fs := Control.new(); fs.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not CbLayout.phone else Control.SIZE_FILL; foot.add_child(fs)
	if armed_lab != "":
		if CbLayout.phone: kd.visible = false
		if not _lapse_warn and not CbLayout.phone: var al := lbl("Nothing is chosen yet", 14, AMBER_INK, "semi"); al.name = "DecisionArmed"; al.size_flags_vertical = Control.SIZE_SHRINK_CENTER; foot.add_child(al)
		var ax := int(str(_armed.keys()[0]).get_slice(":", 1)) if not _armed.is_empty() else 0
		var kx := EqTheme.link_button("Cancel", 18 if _big else 16); kx.name = "ChooseCancel_" + armed_lab; kx.custom_minimum_size.y = maxf(32, tmin()); kx.pressed.connect(func(): _armed.erase("choose:%d" % ax); _refresh_keep()); foot.add_child(kx)
	if _lapse_warn:
		var aw := lbl("Advance did not run: a decision is waiting. Choose A or B, or press Advance again and it lapses to B." if not _lapse_armed else "Advance did not run: your choice is not confirmed. Press the key again to confirm it, or Advance again and the decision lapses to B.", 14, STAMP_RED, "semi"); aw.name = "DecisionLapseWarn"; aw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; aw.custom_minimum_size = Vector2(220, 0); v.add_child(aw)
	if bool(dc.get("learner", false)): var hi := lbl(str(dc.hint), 14, OKGREEN, "sans"); hi.name = "DecisionHint"; hi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hi.custom_minimum_size = Vector2(220, 0); dv.add_child(hi)
	var bl := lbl(str(dc.blocks), 13, PENCIL, "sans"); bl.name = "DecisionBlocks"; bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bl.custom_minimum_size = Vector2(220, 0); dv.add_child(bl)
	var sc := ScrollContainer.new(); sc.name = "DecisionReadingScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.visible = det; sc.custom_minimum_size.y = 120.0 if tight else 210.0; sc.add_child(dv); v.add_child(sc)
	return _paper(v, Color("#F6E7B8"))

func _init() -> void:
	super()
	remove_child(scroll)
	var outer := VBoxContainer.new(); outer.name = "Outer"; outer.add_theme_constant_override("separation", 4); add_child(outer)
	pin_scroll = ScrollContainer.new(); pin_scroll.name = "PinScroll"; pin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; outer.add_child(pin_scroll)
	pin = VBoxContainer.new(); pin.name = "Pinned"; pin.add_theme_constant_override("separation", 4); pin.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pin_scroll.add_child(pin)
	pin.minimum_size_changed.connect(_cap_pin)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL; outer.add_child(scroll)

## Bug 155: the wheel over the sheet is the sheet's: a scroll that is already at its end used to fall through to the hall camera behind it.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]: accept_event()

func _shrinks() -> bool: return false   # the Career board keeps the full height: its cards fold and unfold

## The answer keys are placed by the layout one or two frames after the rebuild: the strip is sized again once they have a place.
func _cap_pin_late() -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(self) and is_inside_tree(): _cap_pin()

func _cap_pin() -> void:
	if pin_scroll == null or pin == null: return
	var cap := fit_h * (PIN_MAX if fit_h >= 400.0 else 0.45)   # a phone board is under 300 px tall: the pinned strip may take less than half, the cards below keep a window they can scroll in
	if _short() and _decision_pending(): cap = maxf(cap, fit_h - 140.0)   # bug 125 (the board page below keeps its 120 px): a decision waiting on a short sheet is what the sheet is for: its two cards are inside the strip, not below its fold
	var want := minf(pin.get_combined_minimum_size().y, cap)
	if pin.get_combined_minimum_size().y > cap:   # bug 72: the strip ends between two of its blocks, never through a line: it shows the whole blocks that fit and scrolls to the rest
		var y := 0.0; var best := 0.0; var sep := float(pin.get_theme_constant("separation"))
		for c in pin.get_children():
			if not (c is Control) or not (c as Control).visible: continue
			y += (c as Control).get_combined_minimum_size().y
			if y <= cap: best = y
			y += sep
		if best >= 100.0: want = best   # (when not even one whole block of any size fits, the strip takes its cap and the block scrolls)
	var reach: Array = []   # bug 153/154: the strip always reaches the answers of the waiting incident or contract offer (the card above them may scroll, the keys may not hide); fix49: and the strike banner's Inspect key
	for kn in ["IncidentIgnore", "StopDecline_", "StrikeInspect_", "Choose_"]:   # bug 185: and both Choose keys of a waiting yearly decision (the strip ended after the action row and hid them)
		for kb in pin.find_children(kn + ("*" if kn.ends_with("_") else ""), "Control", true, false): reach.append(kb)
	for kb0 in reach:
		var kb := kb0 as Control
		if not kb.is_visible_in_tree(): continue
		var need := kb.get_global_rect().end.y - pin.get_global_position().y + 8.0
		if need > want and need <= maxf(want, fit_h - 120.0): want = need
	if absf(pin_scroll.custom_minimum_size.y - want) > 0.5: pin_scroll.custom_minimum_size.y = want

## A short sheet (the phone's open Career sheet is under 400 px tall): a pending decision shows A and B as two equal cards with the cost large, first in the pinned strip, so both keys are above the fold.
func _short() -> bool: return fit_h < 400.0

## A handheld board (1280x800 leaves it about 570 px): plant cards fold and the pending card's long text hides behind DETAILS until asked for.
func _compact() -> bool: return fit_h < 700.0 or fit_w < 600.0

## Open every plant card (tests and the player's "show all"): the choice sticks until a card is folded again.
func open_all() -> void:
	_hold_h.clear()
	for p in view.get("plants", []): _open[str(p.id)] = true
	if _plain: for k in ["offers", "invest", "ledger", "endings", "review", "log"]: _more["sec:" + k] = true   # the calm desk's closed papers too
	_refresh_keep()

## Re-draw after a local change (fold, arm, draft) without the scroll jumping back to the top.
func _refresh_keep() -> void:
	_want_scroll = scroll.scroll_vertical; _snap_anchor(); _render(); _restore_scroll()

func set_view(d: Dictionary) -> void:
	_snap_anchor(); super(d)

## SCROLL ANCHOR: the topmost card (plant card or offer row) that is on screen keeps its screen position through every re-draw, whatever changed above or below it (an offer settled, a card folded, a note that got longer, the pinned decision card folded).
var _anchors := {}            ## anchor key -> the card or row now on the board ("plant:nh3", "offer:12")
var _anc_key := ""
var _anc_y := 0.0
func _snap_anchor() -> void:
	_anc_key = ""
	if _plain and scroll.scroll_vertical == 0: return   # the calm desk shows its rows from the top: a page at its top stays at its top when a card arrives above it
	var top := scroll.global_position.y; var best := INF
	for k in _anchors.keys():
		var c = _anchors[k]
		if c == null or not is_instance_valid(c) or not (c as Control).is_visible_in_tree(): continue
		var y := (c as Control).global_position.y
		if y + (c as Control).size.y <= top + 2.0 or y >= best or y >= top + scroll.size.y: continue   # bug 3: only a card that is on screen anchors; a card far below the view used to drag the whole board down by the height of a card that arrived in the pinned strip
		best = y; _anc_key = str(k); _anc_y = y

func _restore_scroll() -> void:
	var key := _anc_key; var y0 := _anc_y; _anc_key = ""
	await super()
	var sv := scroll.scroll_vertical
	await get_tree().process_frame; await get_tree().process_frame   # the strip is capped again two frames after the rebuild (_cap_pin_late): the anchor is read once it has its final height
	if not is_inside_tree() or key == "" or not _anchors.has(key) or scroll.scroll_vertical != sv: return   # (a scroll set meanwhile, e.g. to a refused BOOK's reason, is not undone)
	var c = _anchors[key]
	if c == null or not is_instance_valid(c) or not (c as Control).is_inside_tree(): return
	var dy := (c as Control).global_position.y - y0
	if absf(dy) > 0.5 and absf(dy) <= maxf(fit_h, 600.0): scroll.scroll_vertical = maxi(0, scroll.scroll_vertical + int(round(dy)))   # a card that was on screen can only have moved by what the strip above grew or shrank by; a bigger jump is a layout still settling, not a move to follow

## RESERVED WIDTHS: a key keeps one width through its states (idle, armed, done), and the CANCEL that appears beside it has its slot held open, so a press never widens a card or moves its neighbours.
func _tw(text: String, size: int) -> float:
	var b := EqTheme.key_button(text, false, _sz(size))
	var w := b.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	b.free()
	return ceilf(w) + 26.0
func _reserve(k: Button, texts: Array, size: int) -> void:
	var w := 0.0
	for t in texts: w = maxf(w, _tw(str(t), size))
	k.custom_minimum_size.x = maxf(k.custom_minimum_size.x, w)
## The CANCEL key when armed, an empty slot of the same width otherwise.
func _cancel_slot(armed_: bool, nm: String, cb: Callable, size: int) -> Control:
	if armed_:
		var kx := key("Cancel", cb, false, size); kx.name = nm; _reserve(kx, ["Cancel"], size); return kx
	var sp := Control.new(); sp.name = nm + "Slot"; sp.custom_minimum_size = Vector2(_tw("Cancel", size), maxf(32.0, Ch9Board.tmin()))   # as tall as the key that replaces it: a slot that wraps alone onto a second row must not make the card grow when it fills
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE; return sp

## The board is a column of cards: below 900 px the grids reflow to one or two columns so the contents never ask for more width than the panel has.
func fit(w: float, h: float, p_narrow: bool) -> void:
	super(w, h, p_narrow or w < 900.0)

func skin() -> String: return "desk"   ## look 3: the plant manager's desk: the papers lie in an open folder

func board_sb() -> StyleBoxFlat:
	var sb := EqTheme.porcelain_sb(4, 8.0); sb.bg_color = Color("#B79C78") if not GlassSkin.on() else Color("#EFE7D2"); return sb   # pass 2: the cork board is glass in the new look

func _paper(inner: Control, col := Color("#F4EEDC")) -> PanelContainer:
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.border_color = Color("#8A7352"); sb.set_border_width_all(1); sb.set_corner_radius_all(2)
	sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 6; sb.content_margin_bottom = 6; sb.shadow_color = Color(0, 0, 0, 0.3); sb.shadow_size = 3; sb.shadow_offset = Vector2(1, 2)
	p.add_theme_stylebox_override("panel", sb); p.add_child(inner); return p

func _m(v: float) -> String: return ("%.1f MUSD" % (v / 1e6))

func _build() -> void:
	_plain = _calm(); _big = _plain and fit_h >= 700.0 and not CbLayout.phone
	var d: Dictionary = view.get("dashboard", {})
	if d.is_empty(): body.add_child(lbl("The office is closed.", 14, PENCIL)); return
	var month := int(d.get("monthNow", int(d.month) + 1)); var yr := int(d.year)   # the month now in progress, 1-based (the engine's monthNow)
	if month != _hold_month: _hold_h.clear(); _armed.clear(); _insp_slot.clear(); _hold_lbl.clear(); _alert_hold.clear(); _hold_month = month
	if not _plain: body.add_child(head("PLANT MANAGER'S OFFICE", "YEAR %d of 5  ·  MONTH %d / %d" % [yr, month, int(d.months)]))
	_cards.clear(); _anchors.clear(); _shown_warn.clear(); _below_warn.clear(); _alert_rows.clear()
	for k in ["emWarn", "endAhead"]:   # the named warning banners are the ones that stay; the stopped / open-warning lines that repeat them are dropped
		var wt := str(d.get(k, ""))
		if wt != "" and not bool(d.over):
			var wcut := wt.left(wt.find(" Levers:") if wt.find(" Levers:") >= 0 else wt.length())
			_shown_warn.append(wcut); _below_warn.append(wcut)
	for c0 in pin.get_children(): pin.remove_child(c0); c0.queue_free()
	# pinned: the action row, the strike warning and a pending decision (they are what the manager acts on, so they stay where the thumb is)
	pin.add_child(_advance_row(d))
	var dc0: Variant = d.get("decision", null)
	var dec_first := _short() and not _plain and dc0 is Dictionary and bool((dc0 as Dictionary).get("pending", false)) and not bool(d.over)
	if dec_first: pin.add_child(_decision_card(dc0 as Dictionary, false))   # bug 125: on a short sheet the decision comes right under the action row, so Choose A / B are above the fold
	var sw: Array = d.get("strikeWarn", [])
	if (not sw.is_empty() or _has_slot("StrikeInspect_")) and not bool(d.over): pin.add_child(_strike_banner(d, sw))
	if not bool(d.over):
		for bn in [["emWarn", "EmWarn"], ["endAhead", "EndAhead"]]:
			var bt := str(d.get(bn[0], ""))
			if bt == "": continue
			var cut := bt.find(" Levers:")
			pin.add_child(_banner(str(bn[1]), bt.substr(0, cut) if cut >= 0 else bt, STAMP_RED, "mono_bold", 12))
	var dc: Variant = d.get("decision", null)
	var dpend := dc is Dictionary and bool((dc as Dictionary).get("pending", false))
	if dpend and not dec_first: pin.add_child(_decision_hero(dc as Dictionary, bool(d.over)) if _plain else _decision_card(dc as Dictionary, bool(d.over)))
	var icv: Variant = d.get("incident", null)
	if icv is Dictionary and not bool(d.over):
		if bool((icv as Dictionary).get("pending", false)):   # bug 154: the card with its three answers sits right under the action row, above the long warning lines: the strip's cap can no longer hide it
			pin.add_child(_incident_card(icv as Dictionary)); pin.move_child(pin.get_child(pin.get_child_count() - 1), 1)
		else: body.add_child(_incident_card(icv as Dictionary))
	var wo := int(d.get("whyOffer", -1))
	if wo >= 0 and not bool(d.over): _stop_offer(wo)
	var ewt := str(d.get("emWarn", ""))
	if ewt != "" and ewt.find(" Levers:") >= 0 and not bool(d.over):
		var el := lbl("EMISSIONS LEVERS:" + ewt.substr(ewt.find(" Levers:") + 8), 12, AMBER_INK, "sans"); el.name = "EmLevers"; el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; el.custom_minimum_size = Vector2(200, 0); body.add_child(_paper(el, Color("#F8EBD0")))
	if _plain:
		_calm_page(d); _apply_hold(); _wrap_long(body); _wrap_long(pin)
		call_deferred("_cap_pin"); _cap_pin_late(); return
	body.add_child(_calendar(d))   # bug 76: the calendar leads the board, so a tall strip of alerts below it never squeezes it
	body.add_child(_alerts(d))
	if dc is Dictionary and not dpend: body.add_child(_decision_card(dc as Dictionary, bool(d.over)))
	body.add_child(_advance_notes(d))
	if str(d.ending) != "": body.add_child(_ending(d))
	body.add_child(_ledger(d))
	body.add_child(head("ENDINGS", "where this Works is heading"))
	body.add_child(_endings())
	body.add_child(head("PLANT HEALTH", ""))
	var g := GridContainer.new(); g.columns = 1 if narrow else 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); body.add_child(g)
	for p in view.get("plants", []): var c := _plant_card(p, d); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(c); _cards[str(p.id)] = c; _anchors["plant:" + str(p.id)] = c
	body.add_child(head("INBOX: CONTRACT OFFERS", "%d waiting" % (view.get("offers", []) as Array).size()))
	_offers()
	_contracts()
	body.add_child(head("INVESTMENTS AND CREWS", ""))
	_invest()
	body.add_child(head("ANNUAL REVIEW", ""))
	_reviews(d)
	body.add_child(head("SITE LOG", ""))
	_site_log()
	_apply_hold()
	_wrap_long(body); _wrap_long(pin)
	call_deferred("_cap_pin"); _cap_pin_late()

## F31: no label may ask for more width than the board has. A long label that does not wrap (a log row of a plant fix after a resume, an offer line) sets the minimum width of the whole
## scroll column and pushed the board past the window edge: the keys at the right were cut ("AC") and the rate dial left the screen. Every such label now wraps and takes the width it is given.
func _wrap_long(n: Node) -> void:
	for c in n.get_children():
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text and l.get_minimum_size().x > maxf(240.0, fit_w * 0.45):
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = maxf(l.custom_minimum_size.x, 160.0)
				if l.get_parent() is HBoxContainer or l.get_parent() is HFlowContainer: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wrap_long(c)

func _has_slot(prefix: String) -> bool:
	for k in _insp_slot.keys(): if str(_insp_slot[k].prefix) == prefix: return true
	return false

## The pinned warning lines keep their height after an act that shortens them (an Inspect clears a plant from them): the label keeps its height, or when the whole line went, a spacer of its height stays in its place.
const HOLD_NAMES := ["WhyStopped", "Stopped", "StrikeWarn", "EmWarn", "EndAhead"]
func _top_in_pin(n: Node) -> Node:
	while n != null and n.get_parent() != pin: n = n.get_parent()
	return n
## The block of a pinned line that stands directly in the pinned strip or in the action row (the stop line is in the row, under the keys): its spacer must go back in the same place, not above the keys (bug 155).
func _slot_of(l: Node) -> Node:
	var n := l
	while n != null and n.get_parent() != pin and not (n.get_parent() != null and str(n.get_parent().name) == "ActionRow"): n = n.get_parent()
	return n
func _apply_hold() -> void:
	for nm in _hold_lbl.keys():
		var rec: Dictionary = _hold_lbl[nm]
		var l := pin.find_child(str(nm), true, false) as Label
		if l != null:   # bug 155: the whole block holds its height (on a small screen the block is the line plus its "more" key, and the key goes when the text shrinks to fit)
			var blk := _slot_of(l) as Control; if blk != null: blk.custom_minimum_size.y = maxf(blk.custom_minimum_size.y, float(rec.h))
			continue
		var sp := Control.new(); sp.name = "Held_" + str(nm); sp.custom_minimum_size = Vector2(0, float(rec.h)); sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var host: Node = pin.find_child("ActionRow", false, false) if str(rec.get("host", "")) == "ActionRow" else pin
		if host == null: host = pin
		host.add_child(sp); host.move_child(sp, mini(int(rec.idx), host.get_child_count() - 1))

# ---- alert strip: what needs the manager now, each with a key that jumps to the plant ------------------------------------------------------------
func _alerts(d: Dictionary) -> Control:
	var al: Array = []; var handled: Array = []   # a warning a booked turnaround already takes care of is shown apart and does not count as needing the manager
	for a0 in d.get("alerts", []):
		if bool(a0.get("handled", false)): handled.append(a0)
		else: al.append(a0)
	var v := VBoxContainer.new(); v.name = "AlertStrip"; v.add_theme_constant_override("separation", 3)
	if al.is_empty() or bool(d.get("over", false)):
		var al_t := "ALERTS: none. Every inspection, catalyst and exchanger is in order." if handled.is_empty() else "ALERTS: none need you. A booked turnaround covers the rest."
		if bool(d.get("over", false)): al_t = "The Works is closed: no alerts are tracked."   # bug 188: "none" while the plant lights still burn was untrue
		v.add_child(lbl(al_t, 12, OKGREEN if not bool(d.get("over", false)) else PENCIL, "mono_bold"))
		for h0 in handled:
			var hl := lbl("%s: %s" % [str(PLANT_TAG.get(str(h0.plant), str(h0.plant))), str(h0.text).trim_prefix(str(h0.label) + ": ")], 11, OKGREEN, "sans"); hl.name = "Handled_%s" % str(h0.plant); hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hl.custom_minimum_size = Vector2(200, 0); v.add_child(hl)
		var r0 := lbl(str(d.get("strikeRule", "")), 11, PENCIL, "sans"); r0.name = "StrikeRule"; r0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; r0.custom_minimum_size = Vector2(200, 0); v.add_child(r0)
		if GlassSkin.on() and (not CbLayout.phone or _plain) and handled.is_empty() and not bool(d.get("over", false)):   # interface pass (1219): nothing wrong is one quiet line, no card; the strike rule is read when an alert is up
			(v.get_child(0) as Label).text = "No alerts."; (v.get_child(0) as Label).label_settings = EqTheme.settings(12, OKGREEN, "semi"); r0.visible = false
			if _plain: v.visible = false   # nothing wrong needs no line: every plant row says Healthy
			return v
		return _paper(v, Color("#EFF3E2"))
	var by := {}; var order: Array = []   # one row per plant: all of its alerts, one JUMP TO PLANT key
	for a in al:
		var pid0 := str(a.plant)
		if not by.has(pid0): by[pid0] = []; order.append(pid0)
		(by[pid0] as Array).append(str(a.text).trim_prefix(str(a.label) + ": "))
	v.add_child(lbl("ALERTS: %d plant%s need%s you" % [order.size(), "" if order.size() == 1 else "s", "s" if order.size() == 1 else ""], 12, STAMP_RED, "mono_bold"))
	for pid in order:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
		var nm: String = str(PLANT_TAG.get(pid, pid))
		var t := lbl("%s: %s" % [nm, "; ".join(PackedStringArray(by[pid]))], 12, AMBER_INK, "sans"); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(160, 0); h.add_child(t)
		var kj := key("Jump to plant", func(): jump_to(pid), false, 11); kj.name = "Jump_%s" % pid; kj.custom_minimum_size = Vector2(0, 28); h.add_child(kj)
		v.add_child(h); _alert_rows[pid] = h
	for pid in _alert_hold.keys():
		if order.has(pid): continue
		var hr := HBoxContainer.new(); hr.name = "AlertSettled_%s" % pid; hr.custom_minimum_size = Vector2(0, float(_alert_hold[pid].h))
		var hl := lbl("%s: inspected." % str(PLANT_TAG.get(pid, pid)), 12, OKGREEN, "sans"); hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; hr.add_child(hl)
		v.add_child(hr); v.move_child(hr, mini(int(_alert_hold[pid].idx), v.get_child_count() - 1))
	var rl := lbl(str(d.get("strikeRule", "")), 11, PENCIL, "sans"); rl.name = "StrikeRule"; rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rl.custom_minimum_size = Vector2(200, 0); v.add_child(rl)
	return _paper(v, Color("#F8EBD0"))

## Scroll the office to a plant's card.
func jump_to(pid: String) -> void:
	var c = _cards.get(pid)
	if c == null or not is_instance_valid(c): return
	scroll.scroll_vertical = maxi(0, int((c as Control).global_position.y - body.global_position.y) - 6)

# ---- calendar -------------------------------------------------------------------------------------------------------------------------------
func _calendar(d: Dictionary) -> Control:
	var c := Cal.new(); c.name = "Calendar"; c.view = view; c.custom_minimum_size = Vector2(300, 62 if (GlassSkin.on() and not CbLayout.phone) else 84)
	if _plain: c.plain = true; c.custom_minimum_size.y = 52.0   # one height, marked or not: a booking must not push the cards down
	return c   # pass 2: room for a two-line legend

var _busy := false            ## a month advance is running: input is ignored (never queued and replayed later)
func emit_act(name: String, args: Array = []) -> void:
	if _busy and name != "advance" and name != "advanceToDecision": return
	if name in ["buyCatalyst", "turnaround", "cancelTurnaround", "inspect", "setRate", "invest", "hireCrew", "accept", "decline"]: _hold_layout()
	if name == "inspect" and args.size() > 0 and _alert_rows.has(str(args[0])):
		var ar = _alert_rows[str(args[0])]
		if ar != null and is_instance_valid(ar): _alert_hold[str(args[0])] = {"idx": (ar as Control).get_index(), "h": (ar as Control).size.y}
	super(name, args)

## Remember how tall every plant card is now: a purchase or a booking changes the text inside a card, and a card that got shorter would slide the next one under the cursor, so a card keeps its height until the next month.
func _hold_layout() -> void:
	for nm in HOLD_NAMES:
		var l := pin.find_child(nm, true, false) as Label
		if l != null and l.is_visible_in_tree() and not _hold_lbl.has(nm): var sl := _slot_of(l); _hold_lbl[nm] = {"h": (sl as Control).size.y, "idx": sl.get_index(), "host": str(sl.get_parent().name) if sl.get_parent() != pin else "pin"}
	for id in _cards.keys():
		var c = _cards[id]
		if c != null and is_instance_valid(c): _hold_h[id] = maxf(float(_hold_h.get(id, 0.0)), (c as Control).size.y)

## One advance: show WORKING, let it draw, run the months, then keep ignoring input for a few frames so keys pressed during a long advance are dropped, not replayed.
var _lapse_armed := false   ## the lapse warning came from an armed (unconfirmed) choice, not from a decision left alone
func advance_months(n: int) -> void:
	if _busy: return
	if n > 1: _last_run = "3"
	if not _lapse_warn and (_choice_armed() or _decision_pending()):   # an armed Choose is not an answer, and an unanswered decision must not lapse to B without a word (bug 54): say so first
		_lapse_armed = _choice_armed(); _armed.clear(); _lapse_warn = true; _refresh_keep(); return
	_lapse_warn = false
	_armed.clear()
	var rv0 := (view.get("review", []) as Array).size()
	_busy = true; _render()
	await get_tree().process_frame; await get_tree().process_frame
	Input.flush_buffered_events()
	act.emit("advance", [n])
	if n > 1 and bool(view.get("dashboard", {}).get("needsAck", false)): _lock_until = Time.get_ticks_msec() + 1000
	Input.flush_buffered_events()
	for i in 4: await get_tree().process_frame
	_busy = false; _render()
	_year_popup(rv0)
	if _lock_until > Time.get_ticks_msec():
		await get_tree().create_timer(1.05).timeout
		if is_inside_tree(): _render()

## RATE DIALS (bug 85): open the plant cards that burn gas and scroll to the first, where its rate dial is.
func open_rate_dials(pids: Array) -> void:
	for p in pids: _open[str(p)] = true
	_hold_h.clear(); _refresh_keep()
	await get_tree().process_frame; await get_tree().process_frame
	if not pids.is_empty(): jump_to(str(pids[0]))

## CONTINUE ANYWAY: acknowledge the warnings that are open (each by its own key in the engine) and run what was stopped, in one press.
func continue_anyway() -> void:
	if _busy: return
	emit_act("ackWarning")
	if _last_run == "next": advance_to_decision()
	else: advance_months(3)

## NEXT DECISION: run months until something needs the manager (the engine says why it stopped); same busy/lock handling as advance_months.
func advance_to_decision() -> void:
	if _busy: return
	_last_run = "next"; _armed.clear()
	var rv0 := (view.get("review", []) as Array).size()
	_busy = true; _render()
	await get_tree().process_frame; await get_tree().process_frame
	Input.flush_buffered_events()
	act.emit("advanceToDecision", [])
	if bool(view.get("dashboard", {}).get("needsAck", false)): _lock_until = Time.get_ticks_msec() + 1000
	Input.flush_buffered_events()
	for i in 4: await get_tree().process_frame
	_busy = false; _render()
	_year_popup(rv0)
	if _lock_until > Time.get_ticks_msec():
		await get_tree().create_timer(1.05).timeout
		if is_inside_tree(): _render()

## A year ended during this advance: the annual review opens as a card over the board (NEXT DECISION stops there), with last year's card priced against the road not taken. CONTINUE closes it. The last year's review opens through review_first instead.
func _year_popup(before: int) -> void:
	var ys: Array = view.get("review", [])
	if app_ref == null or ys.size() <= before or ys.is_empty() or str(view.get("dashboard", {}).get("ending", "")) != "": return
	var old = app_ref.get_meta("career_year_popup") if app_ref.has_meta("career_year_popup") else null
	if old != null and is_instance_valid(old) and (old as Node).is_inside_tree(): (old as Node).queue_free()
	var y: Dictionary = ys[ys.size() - 1]
	var vh: float = app_ref.get_viewport().get_visible_rect().size.y
	var d: Dictionary = app_ref.dialog("career_year_review", 760.0, minf(vh - 48.0, 780.0), EqTheme.PEN_GREEN, 0.6)   # pass 2 (playtest): a fixed height inside the window; the memo scrolls, Continue stays in view
	var host: Control = d.host; var vb: VBoxContainer = d.vb
	if GlassSkin.on(): GlassSkin.apply(d.panel, true)   # opaque: it opens over the board
	app_ref.set_meta("career_year_popup", host)
	var sc := ScrollContainer.new(); sc.name = "YearReviewScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.custom_minimum_size = Vector2(0, minf(320.0, vh * 0.4)); vb.add_child(sc)
	var memo := _memo(y, "YEAR %d REVIEW" % int(y.year), ys[ys.size() - 2] if ys.size() > 1 else {}); memo.name = "YearReview"; memo.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(memo)
	var go := EqTheme.key_button("Continue", true, 16); go.name = "YearReviewContinue"
	go.pressed.connect(func(): host.queue_free())
	vb.add_child(go); go.grab_focus.call_deferred()

## The yearly decision card: a paper slip with the situation and two options, each with its expected MUSD from the engine and the terms that add up to it. Pending: amber paper (pinned above the scroll) and two CHOOSE keys; the long text sits behind DETAILS on a handheld. Answered: the chosen option stays on the slip.
func _decision_card(dc: Dictionary, over: bool) -> Control:
	var pending := bool(dc.get("pending", false))
	var det := true if not pending else (_dec_open == 1 if _dec_open >= 0 else (not _compact() and not GlassSkin.on()))   # pass 2: in the new look the long reading waits behind DETAILS, so the board is not a wall of text over the hall
	var v := VBoxContainer.new(); v.name = "DecisionCard"; v.add_theme_constant_override("separation", 4)
	var th := HBoxContainer.new(); th.add_theme_constant_override("separation", 8); v.add_child(th)
	# 0.12 (fix18's cause): the long reading (situation, each option in words, the advice) sits in one box under the keys, capped and scrolled when pinned, so a long
	# decision (the 18-month contract) cannot push the pinned area past the page. Keys and expected values stay first and always in view.
	var dv := VBoxContainer.new(); dv.name = "DecisionReading"; dv.add_theme_constant_override("separation", 4); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := lbl("YEAR %d  ·  %s" % [int(dc.year), str(dc.get("heading", dc.title))], 14, STAMP_RED if pending else PENCIL, "mono_bold"); t.name = "DecisionTitle"; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(220, 0); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; th.add_child(t)
	if pending:
		var kd := key("DETAILS ▴" if det else "DETAILS ▾", func(): _dec_open = 0 if det else 1; _refresh_keep(), false, 11); kd.name = "DecisionDetails"; kd.tooltip_text = "The situation, each option in words and the advice."; th.add_child(kd)
		var b := lbl(str(dc.body), 12, PENCIL, "sans"); b.name = "DecisionBody"; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size = Vector2(220, 0); b.visible = det; dv.add_child(b)
	var cards: HBoxContainer = null
	if pending and _short(): cards = HBoxContainer.new(); cards.name = "DecisionCards"; cards.add_theme_constant_override("separation", 8)   # bug 125
	for o in dc.get("options", []):   # (an option whose key says what it buys is long: its effect line takes the next row, never squeezed beside the key)
		var chosen := bool(o.chosen)
		if not pending and not chosen: continue
		if cards != null:
			cards.add_child(_option_card(o, dc, over, det, dv)); continue
		var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); v.add_child(h)
		var ix := int(o.index)
		if pending:
			var cs := str(o.get("commitShort", "")); var ckey := "choose:%d" % ix; var carm := _armed.has(ckey)   # F31: an option that buys or books says so on the key; bug 81: every Choose asks twice, so year 1 and later years answer the same way
			var base := "Choose %s  ·  %+.2f MUSD" % [str(o.label), float(o.effMusd)] + (("  ·  " + cs) if cs != "" else "")
			var k := key(("Press again: " + base) if carm else base, func(): _choose_press(ix, true, ckey), ix == int(dc.best) and bool(dc.get("learner", false)), 13); k.name = "Choose_%s" % str(o.label); k.disabled = over or _busy
			k.tooltip_text = str(o.effectText) + (("\n" + str(o.get("commitText", ""))) if cs != "" else ""); h.add_child(k)
			_reserve(k, [base, "Press again: " + base], 13)
			h.add_child(_cancel_slot(carm, "ChooseCancel_%s" % str(o.label), func(): _armed.erase(ckey); _refresh_keep(), 13))
		else:
			var tag := lbl("YOU CHOSE %s%s" % [str(o.label), "  (the decision lapsed)" if bool(dc.get("lapsed", false)) else ""], 12, OKGREEN if not bool(dc.get("lapsed", false)) else AMBER_INK, "mono_bold"); tag.name = "DecisionChosen"; h.add_child(tag)
		var ef := lbl(str(o.effectText), 13, STAMP_RED if (float(o.effectUSD) < 0.0 and not (GlassSkin.on() and not CbLayout.phone)) else PENCIL, "sans" if (GlassSkin.on() and not CbLayout.phone) else "semi"); ef.name = "Effect_%s" % str(o.label); ef.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ef.custom_minimum_size = Vector2(420 if str(o.get("commitShort", "")) != "" else 200, 0); ef.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(ef)
		var ot := lbl(("%s: " % str(o.label) if pending else "") + str(o.text), 12, PENCIL, "sans"); ot.name = "OptionText_%s" % str(o.label); ot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ot.custom_minimum_size = Vector2(220, 0); ot.visible = det; (dv if pending else v).add_child(ot)
	if cards != null: v.add_child(cards); v.move_child(cards, 0)   # the two cards lead the slip; the title and DETAILS follow them
	if pending and (_choice_armed() or _lapse_warn):
		var aw := lbl("Not answered yet: press the key again to confirm, or Cancel." if not _lapse_warn else ("Advance did not run: a decision is waiting. Choose A or B, or press Advance again and it lapses to B." if not _lapse_armed else "Advance did not run: your choice is not confirmed. Press Choose again to confirm it, or Advance again and the decision lapses to B."), 12, AMBER_INK, "mono_bold")
		aw.name = "DecisionLapseWarn" if _lapse_warn else "DecisionArmed"; aw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; aw.custom_minimum_size = Vector2(220, 0); aw.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_child(aw)
	if pending and not (_choice_armed() or _lapse_warn) and GlassSkin.on() and not CbLayout.phone:   # interface pass (1219): the "press again" line has its slot from the start, so arming a Choose key moves nothing under the pointer (the Ledger key stands in view below)
		var slot := lbl(" ", 12, AMBER_INK, "mono_bold"); slot.name = "DecisionArmedSlot"; v.add_child(slot)
	if pending:
		if bool(dc.get("learner", false)):
			var hi := lbl(str(dc.hint), 12, OKGREEN, "sans"); hi.name = "DecisionHint"; hi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hi.custom_minimum_size = Vector2(220, 0); hi.visible = det; dv.add_child(hi)
		var bl := lbl(str(dc.blocks), 11, AMBER_INK, "sans"); bl.name = "DecisionBlocks"; bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bl.custom_minimum_size = Vector2(220, 0); bl.visible = det; dv.add_child(bl)
		var sc := ScrollContainer.new(); sc.name = "DecisionReadingScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.visible = det
		sc.add_child(dv); v.add_child(sc)
		# weak references: fit also runs deferred, and a board rebuilt in the same frame has freed these nodes by then (bug 38: "Lambda capture ... was freed")
		var w_sc: WeakRef = weakref(sc); var w_dv: WeakRef = weakref(dv); var w_pin: WeakRef = weakref(pin) if pin != null else null
		var fit := func():   # the whole reading when the pinned area has the room (it stays under 57 % of the board), else what room there is, scrolled
			var sc_n: Variant = w_sc.get_ref(); var dv_n: Variant = w_dv.get_ref()
			if sc_n == null or dv_n == null: return
			var pin_n: Variant = w_pin.get_ref() if w_pin != null else null
			var other := maxf(0.0, pin_n.get_combined_minimum_size().y - sc_n.custom_minimum_size.y) if pin_n != null else 0.0
			var room := maxf(90.0, fit_h * 0.57 - other) if fit_h > 0.0 else 160.0
			sc_n.custom_minimum_size.y = minf(dv_n.get_combined_minimum_size().y, room)
		dv.minimum_size_changed.connect(fit); dv.resized.connect(fit); fit.call_deferred()
	return _paper(v, Color("#F6E7B8") if pending else Color("#F4EEDC"))

## One option as a card of the pair on a short sheet: the cost large, the Choose key as wide as the card, what it buys under it. The option's words go to the reading box behind DETAILS.
func _option_card(o: Dictionary, dc: Dictionary, over: bool, det: bool, dv: VBoxContainer) -> Control:
	var ix := int(o.index); var ckey := "choose:%d" % ix; var carm := _armed.has(ckey); var cs := str(o.get("commitShort", ""))
	var v := VBoxContainer.new(); v.name = "OptionCard_%s" % str(o.label); v.add_theme_constant_override("separation", 3); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cost := lbl("%+.2f MUSD" % float(o.effMusd), 26, STAMP_RED if float(o.effMusd) < 0.0 else PENCIL, "mono_bold"); cost.name = "Cost_%s" % str(o.label); cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(cost)
	var base := "Choose %s" % str(o.label)
	var k := key(("Press again: " + base) if carm else base, func(): _choose_press(ix, true, ckey), ix == int(dc.best) and bool(dc.get("learner", false)), 15)
	k.name = "Choose_%s" % str(o.label); k.disabled = over or _busy; k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; k.tooltip_text = str(o.effectText) + (("\n" + str(o.get("commitText", ""))) if cs != "" else "")
	_reserve(k, [base, "Press again: " + base], 15); v.add_child(k)
	var pn := str(dc.get("plantName", "")); var sub := lbl((pn + ": " if pn != "" else "") + (cs if cs != "" else "no spend"), 11, PENCIL, "sans"); sub.name = "CardNote_%s" % str(o.label); sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.custom_minimum_size = Vector2(100, 0); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sub)
	if carm:
		var kx := key("Cancel", func(): _armed.erase(ckey); _refresh_keep(), false, 11); kx.name = "ChooseCancel_%s" % str(o.label); v.add_child(kx)
	var ef := lbl(str(o.effectText), 13, STAMP_RED if float(o.effectUSD) < 0.0 else PENCIL, "semi"); ef.name = "Effect_%s" % str(o.label); ef.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ef.custom_minimum_size = Vector2(220, 0); ef.visible = det; dv.add_child(ef)
	var ot := lbl("%s: %s" % [str(o.label), str(o.text)], 12, PENCIL, "sans"); ot.name = "OptionText_%s" % str(o.label); ot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ot.custom_minimum_size = Vector2(220, 0); ot.visible = det; dv.add_child(ot)
	var pc := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color("#FBF3D2"); sb.border_color = Color("#8A7352"); sb.set_border_width_all(1); sb.set_corner_radius_all(3)
	sb.content_margin_left = 6; sb.content_margin_right = 6; sb.content_margin_top = 4; sb.content_margin_bottom = 4; pc.add_theme_stylebox_override("panel", sb); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.size_flags_stretch_ratio = 1.0
	pc.add_child(v); return pc

func _decision_pending() -> bool:
	var dcv: Variant = view.get("dashboard", {}).get("decision", null)
	return dcv is Dictionary and bool((dcv as Dictionary).get("pending", false))

func _choice_armed() -> bool:
	for k in _armed.keys():
		if str(k).begins_with("choose:"): return true
	return false

func _choose_press(ix: int, commits: bool, ckey: String) -> void:
	_lapse_warn = false
	if commits and not _armed.has(ckey): _armed.clear(); _armed[ckey] = true; _refresh_keep(); return
	_armed.erase(ckey); emit_act("answer", [ix])

## F29: the plant incident card. Waiting: red paper pinned above the scroll with GO TO THE PLANT (the incident level, pre-loaded with this plant's state; the month does not move), CALL THE CONTRACTOR (cash) and
## IGNORE IT, each with what it does to the plant and about what it costs. Answered: what was done and what it realises, until the incident's months are over.
func _incident_card(ic: Dictionary) -> Control:
	var pending := bool(ic.get("pending", false))
	var v := VBoxContainer.new(); v.name = "IncidentCard"; v.add_theme_constant_override("separation", 4)
	var t := lbl(str(ic.get("title", "")), 14, STAMP_RED if pending else PENCIL, "mono_bold"); t.name = "IncidentTitle"; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(220, 0); v.add_child(t)
	if not pending:
		var dn := lbl(str(ic.get("done", "")), 12, PENCIL, "sans"); dn.name = "IncidentDone"; dn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dn.custom_minimum_size = Vector2(220, 0); v.add_child(dn)
		if ic.get("slip") is Dictionary: v.add_child(CompareSlip.make(ic.slip, "", _compact()))   # F33: the three answers side by side while the incident's months run
		return _paper(v)
	var b := lbl(str(ic.get("body", "")), 12, PENCIL, "sans"); b.name = "IncidentBody"; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size = Vector2(220, 0); b.visible = not _compact() or _more.has("IncidentBody"); v.add_child(b)
	var rows := [["IncidentPlant", str(ic.get("plantKey", "Go to the plant")), str(ic.get("plantText", "")), func(): _go_plant(ic), true]]
	for o in ic.get("options", []):
		var kk := str(o.key)
		rows.append(["Incident" + kk.capitalize(), str(o.label), str(o.text), func(): _confirm("incident:" + kk, "incident", [kk]), false, "incident:" + kk])
	var one_row := ic.get("slip") is Dictionary and not _more.has("IncidentBody")   # F33: the three answers are one row of keys and the slip below says what each does (their texts stay in the tooltips and behind "more")
	var kf: HFlowContainer = null
	if one_row: kf = HFlowContainer.new(); kf.name = "IncidentKeys"; kf.add_theme_constant_override("h_separation", 8); kf.add_theme_constant_override("v_separation", 6); v.add_child(kf)
	for r in rows:
		var h: HFlowContainer = kf
		if not one_row: h = HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); v.add_child(h)
		var ak := str(r[5]) if r.size() > 5 else ""; var iarm := ak != "" and _armed.has(ak)   # F31: the contractor's bill and "ignore it" commit the plant: they ask twice (GO TO THE PLANT costs nothing)
		var k := key(("Press again: " + str(r[1])) if iarm else str(r[1]), r[3], bool(r[4]), 13); k.name = str(r[0]); k.disabled = _busy; k.tooltip_text = str(r[2]); k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(k)
		if ak != "":
			_reserve(k, [str(r[1]), "Press again: " + str(r[1])], 13)
			h.add_child(_cancel_slot(iarm, str(r[0]) + "Cancel", func(): _armed.erase(ak); _refresh_keep(), 13))
		if one_row: continue
		var tx := lbl(str(r[2]), 12, PENCIL, "sans"); tx.name = str(r[0]) + "Text"; tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tx.custom_minimum_size = Vector2(220, 0); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.visible = not _compact() or _more.has("IncidentBody"); h.add_child(tx)
	if _compact() or ic.get("slip") is Dictionary:
		var km := key("less" if _more.has("IncidentBody") else "more", func(): _toggle_more("IncidentBody"), false, 11); km.name = "IncidentMore"
		if kf != null: kf.add_child(km)   # folded: "more" rides in the row of answers
		else: v.add_child(km)
	if ic.get("slip") is Dictionary: v.add_child(CompareSlip.make(ic.slip, "", _compact()))   # F33: the comparison as a slip: your fix (not yet run) | the contractor | ignore it
	return _paper(v, Color("#F8D9CF"))

## GO TO THE PLANT: the run is saved, the incident remembered, and the incident level opens with this plant's state (see CareerIncident).
func _go_plant(ic: Dictionary) -> void:
	if _busy or app_ref == null: return
	CareerIncident.go(app_ref, ic)

func _musd_short(x: float) -> String: return "%s%.1f MUSD" % ["+" if x >= 0.0 else "-", absf(x) / 1e6]

## A warning banner. On a handheld it is cut at two lines with the full text in its tooltip and a "more" key that opens it in full (and "less" to fold it again); on a desktop it is shown whole.
func _banner(nm: String, text: String, col: Color, kind := "mono_bold", size := 12, dedupe := true) -> Control:
	var core := text.trim_prefix("Stopped: ").trim_prefix("Open warning: ").strip_edges()
	var named := nm == "EmWarn" or nm == "EndAhead" or not dedupe
	for prev in ([] if named else _shown_warn):   # BUG 20: the same warning came as "Stopped: ...", "Open warning: ..." and the banner itself, pushing the keys down: the first one stays
		if str(prev).contains(core.left(60)) or core.contains(str(prev).left(60)):
			var dup := Control.new(); dup.name = nm + "Dup"; dup.visible = false; return dup
	if not named: _shown_warn.append(core)
	var l := lbl(text, size, col, kind); l.name = nm; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(200, 0); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not _compact(): return l
	var v := VBoxContainer.new(); v.name = nm + "Box"; v.add_theme_constant_override("separation", 0)
	var open := _more.has(nm)
	if not open: l.max_lines_visible = 2; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text = text; l.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(l)
	var k := key("less ▴" if open else "more ▾", func(): _toggle_more(nm), false, 11); k.name = nm + "More"; k.tooltip_text = "Show the whole warning." if not open else "Fold the warning back to two lines."
	k.custom_minimum_size = Vector2(0, 24); k.size_flags_horizontal = Control.SIZE_SHRINK_END; k.visible = open; v.add_child(k)
	_show_more_key.call_deferred(l, k, open)
	return v

## STRIKE AHEAD, one banner for all plants: one headline and one short line per plant (plant, due month, months over); the full paragraphs sit behind a "more" key (on every screen size, so the controls never leave the screen).
func _strike_banner(d: Dictionary, full: Array) -> Control:
	var v := VBoxContainer.new(); v.name = "StrikeWarnBox"; v.add_theme_constant_override("separation", 1)
	var open := _more.has("StrikeWarn")
	var head_l := lbl(str(d.get("strikeHead", "")) if str(d.get("strikeHead", "")) != "" else "No strike ahead now.", 12, STAMP_RED if str(d.get("strikeHead", "")) != "" else OKGREEN, "semi"); head_l.name = "StrikeWarn"; head_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; head_l.custom_minimum_size = Vector2(200, 0); head_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_l.tooltip_text = "\n".join(PackedStringArray(full)); head_l.mouse_filter = Control.MOUSE_FILTER_PASS
	var hrow := HBoxContainer.new(); hrow.add_theme_constant_override("separation", 8); v.add_child(hrow); hrow.add_child(head_l)   # pass 3: "more" sits beside the headline, so the plant lines (with their Inspect keys) get the full width
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row)
	var lines := VBoxContainer.new(); lines.add_theme_constant_override("separation", 0); lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(lines)
	var sp: Array = d.get("strikePlants", [])
	var sl: Array = d.get("strikeLines", [])
	for i in sl.size():
		var ln := str(sl[i])
		if i < sp.size():   # bug 49: the fix sits on the warning itself, not on a card far down the scroll: the plant's line starts with its Inspect key (the key names the plant)
			var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 6); lines.add_child(lr)
			var ik := _insp_key(str(sp[i]), d, "StrikeInspect_", true, true); ik.custom_minimum_size.y = 22.0; lr.add_child(ik)
			var rest := ln.substr(ln.find(":") + 1).strip_edges() if ln.find(":") >= 0 else ln
			var l := lbl(rest, 12, STAMP_RED, "semi"); l.name = "StrikeLine"; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(160, 0); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.tooltip_text = ln; l.mouse_filter = Control.MOUSE_FILTER_PASS; lr.add_child(l, true)
		else:
			var l := lbl("•  " + ln, 12, STAMP_RED, "semi"); l.name = "StrikeLine"; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(200, 0); lines.add_child(l, true)
	for pid in _insp_slot.keys():
		var sl2: Dictionary = _insp_slot[pid]
		if str(sl2.prefix) != "StrikeInspect_" or sp.has(pid): continue
		var mr := HBoxContainer.new(); mr.name = "StrikeSettledRow_" + str(pid); mr.custom_minimum_size = Vector2(0, (sl2.size as Vector2).y); mr.add_child(_inspected_mark(str(pid), Vector2(160, (sl2.size as Vector2).y)))
		lines.add_child(mr); lines.move_child(mr, mini(int(sl2.idx), lines.get_child_count() - 1))
	var k := key("less ▴" if open else "more ▾", func(): _toggle_more("StrikeWarn"), false, 11); k.name = "StrikeWarnMore"; k.custom_minimum_size = Vector2(maxf(78.0, _tw("less ▴", 11)), 24); k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	k.tooltip_text = "The full explanation of each strike warning."; hrow.add_child(k)
	if open:
		for para in full:
			var pl := lbl(str(para), 11, STAMP_RED, "sans"); pl.name = "StrikeDetail"; pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.custom_minimum_size = Vector2(200, 0); v.add_child(pl, true)
	return v

func _toggle_more(nm: String) -> void:
	if _more.has(nm): _more.erase(nm)
	else: _more[nm] = true
	_refresh_keep()

## The "more" key shows only when the text really runs past two lines (known once the label has been laid out).
# l and k are untyped: called deferred, they may be freed by then (a typed parameter fails before the is_instance_valid check)
func _show_more_key(l, k, open: bool) -> void:
	await get_tree().process_frame
	if not is_instance_valid(l) or not is_instance_valid(k): return
	k.visible = open or l.get_line_count() > 2
	# the wrap depends on the width the label gets, which can still change after this frame (the board settles): follow it, so a cut banner always has its key
	if not open:
		# weak references: a lambda that captures a node which is freed before the signal fires logs "Lambda capture ... was freed" and does not run (bug 38)
		var wl: WeakRef = weakref(l); var wk: WeakRef = weakref(k)
		l.resized.connect(func():
			var ll: Variant = wl.get_ref(); var kk: Variant = wk.get_ref()
			if ll != null and kk != null: kk.visible = ll.get_line_count() > 2)

## The action row, pinned: ADVANCE 1 MONTH, NEXT DECISION, +3 MONTHS and CONTINUE ANYWAY with what stopped the last run (the banners are about the keys, so they sit under them).
func _advance_row(d: Dictionary) -> Control:
	var v := VBoxContainer.new(); v.name = "ActionRow"; v.add_theme_constant_override("separation", 3)
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); v.add_child(h)
	var over := bool(d.over)
	if _plain:
		var mn := int(d.get("monthNow", int(d.month) + 1))
		var yl := lbl("%s, year %d" % [str(MONTHS[(mn - 1) % 12]) if not CbLayout.phone else str(MONTHS[(mn - 1) % 12]).left(3), int(d.year)], 20 if _big else (17 if not CbLayout.phone else 22), ink(), "semi"); yl.name = "Month"; yl.custom_minimum_size = Vector2(218 if _big else (186 if not CbLayout.phone else 104), 0); h.add_child(yl)   # one width in every month: the keys beside it never move
	var k1 := key("Advance 1 month", func(): advance_months(1), true, 15); k1.name = "Advance1"; k1.disabled = over or _busy; h.add_child(k1)
	k1.tooltip_text = "One month. A waiting yearly decision lapses to option B."
	var gap := Control.new(); gap.custom_minimum_size = Vector2(28 if not _plain else 0, 1); h.add_child(gap)   # keeps the multi-month keys a thumb away from ADVANCE
	var ack := bool(d.get("needsAck", false)); var locked := Time.get_ticks_msec() < _lock_until
	var dcv: Variant = d.get("decision", null); var pend := dcv is Dictionary and bool((dcv as Dictionary).get("pending", false))
	var kn := key("Next decision ▸", func(): advance_to_decision(), true, 15); kn.name = "NextDecision"; kn.disabled = over or _busy or ack or locked or pend
	kn.tooltip_text = str(d.get("nextNote", "")); h.add_child(kn)
	var k3 := key("+3 months", func(): advance_months(3), false, 13); k3.name = "Advance3"; k3.disabled = over or _busy or ack or locked or pend
	k3.tooltip_text = "Stops early at an inspection coming due, a worn catalyst, a fouled exchanger and the annual review. A warning that is open (and not covered by a booked turnaround) must be acknowledged first: Continue anyway."; h.add_child(k3)
	if _plain:   # while a decision (or an incident) waits, its keys are the teal ones: the months step back to plain keys; the run keys are text until they can be pressed
		if pend or (d.get("incident", null) is Dictionary and bool((d.incident as Dictionary).get("pending", false))): _outline(k1)
		_outline(kn); _outline(k3)
		if CbLayout.phone and pend: kn.visible = false; k3.visible = false
	if ack and not over:
		var kc := key("Continue anyway", func(): continue_anyway(), true, 12); kc.name = "ContinueAnyway"; kc.disabled = _busy or locked or pend
		kc.tooltip_text = "Acknowledge the open warnings (each one, by plant and due date) and keep running, in one press. Advance 1 month always works."; h.add_child(kc)
	if over and app_ref != null:   # bug 183: the Works is sold or shut: the ledger offers the way forward (a new Career), never a dead board
		var kne := key("Start a new Career", func(): BuildKeeper.clear_log(); app_ref._career_fresh(), true, 15); kne.name = "CareerNewRun"
		kne.tooltip_text = "The Works is closed. This starts month 1 of a new Career."; h.add_child(kne)
	if _busy:
		var w := lbl("WORKING... running the months, input is paused", 13, AMBER_INK, "mono_bold"); w.name = "Working"; h.add_child(w)
	var wn := str(d.get("whyNote", ""))
	var icv: Variant = d.get("incident", null); var inc_up := icv is Dictionary and bool((icv as Dictionary).get("pending", false))
	if wn != "" and not over:
		var wcore := wn.trim_prefix("Stopped: ").strip_edges(); var wdup := false
		for prev in _shown_warn: if str(prev).contains(wcore.left(60)) or wcore.contains(str(prev).left(60)): wdup = true
		if wdup: wn = "Stopped: " + wcore.get_slice(":", 0).to_lower() + " (%s)." % _see(wcore)   # the stop is always named, short when a banner above already says it (the em stop hid it: fix14)
		if not wdup: _shown_warn.append(wcore)   # the open-warning line below names this one short
		v.add_child(_banner("WhyStopped", wn, STAMP_RED, "mono_bold", 12, false))
		if str(d.get("whyKind", "")) == "gas":   # bug 85: the warning about the gas price carries the key that does what it says: the rate dials of the gas-burning plants, one press away
			var kr := key("Rate dials", func(): open_rate_dials(d.get("gasPlants", [])), false, 12); kr.name = "RateDials"; kr.tooltip_text = "Open the rate dial of each gas-burning plant and scroll to the first."
			v.add_child(kr)
	var sn: Array = d.get("stoppedNotes", [])
	var sn_noinc: Array = d.get("stoppedNotesNoInc", sn)
	if ack and not over and not sn.is_empty():
		# bug 45: the dedupe used to run on the whole joined line, so ONE note that repeated a banner above (the emissions warning) hid every other open
		# warning with it (seen 4 runs in 9: the Career seed decides whether emissions are lit). Each note is checked on its own; a repeated one is named short.
		var items: Array = []
		for n in sn:
			var nt := str(n); var dup := false
			for prev in _shown_warn: if str(prev).contains(nt.left(60)) or nt.contains(str(prev).left(60)): dup = true
			if inc_up and not sn_noinc.has(n): items.append(nt.get_slice(":", 0) + " incident (see its card)"); continue   # bug 53: the incident card carries the whole text
			items.append((nt.get_slice(":", 0) + " (%s)" % _see(nt)) if dup else (nt.get_slice(". Press ", 0) if nt.contains(". Press ") else nt))   # bug 155: the how-to ("Press Inspect beside it...") is on the keys below, not in the line
		var only_inc := true
		for it in items: if not str(it).ends_with("incident (see its card)"): only_inc = false
		if only_inc and inc_up:   # bug 155: an open warning that is only the incident does not repeat the card above; the stop is still named, in one short line (fix13)
			v.add_child(_banner("Stopped", "Stopped: see the card above.", STAMP_RED, "mono_bold", 12, false))
		else:
			v.add_child(_banner("Stopped", "Open warning: " + "; ".join(PackedStringArray(items)) + ". Deal with it (or book its turnaround), or press Continue anyway.", STAMP_RED, "mono_bold", 12, false))
		var ik := HFlowContainer.new(); ik.name = "StoppedInspect"; ik.add_theme_constant_override("h_separation", 6); ik.add_theme_constant_override("v_separation", 4)
		var shown := {}
		for sk in d.get("stoppedKeys", []):   # bug 49: an inspection coming due stops the run, and its INSPECT key stands right under the stop line
			var parts := str(sk).split(":")
			if parts.size() >= 2 and parts[0] == "insp" and not shown.has(parts[1]) and not (d.get("strikePlants", []) as Array).has(parts[1]): shown[parts[1]] = true; ik.add_child(_insp_key(parts[1], d, "StopInspect_"))
		_stop_marks(ik, shown)
		if ik.get_child_count() > 0: v.add_child(ik)
		else: ik.free()
	elif _has_slot("StopInspect_"):   # the last warning was inspected away: its key's slot stays
		var ik2 := HFlowContainer.new(); ik2.name = "StoppedInspect"; ik2.add_theme_constant_override("h_separation", 6); ik2.add_theme_constant_override("v_separation", 4)
		_stop_marks(ik2, {}); v.add_child(ik2)
	return v

## A secondary key on the desk: a thin line, no fill, no cap edge. The width it had stays.
func _outline(b: Button) -> void:
	if b.has_meta("no_glass"): b.remove_meta("no_glass")
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(1, 1, 1, 0.0 if st in ["normal", "disabled"] else 0.35); sb.border_color = Color(ink(), 0.45 if st != "disabled" else 0.15); sb.set_border_width_all(1); sb.set_corner_radius_all(4)
		sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 2; sb.content_margin_bottom = 2; b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, ink())
	b.add_theme_color_override("font_disabled_color", Color(ink(), 0.45))

## Where the banner that a stop line repeats stands: the emissions and ending banners are under the action row, the stop and warning lines above them.
func _see(text: String) -> String:
	for prev in _below_warn:
		if str(prev).contains(text.left(60)) or text.contains(str(prev).left(60)): return "see below"
	return "see above"

func _stop_marks(ik: HFlowContainer, shown: Dictionary) -> void:
	for pid in _insp_slot.keys():
		var sl2: Dictionary = _insp_slot[pid]
		if str(sl2.prefix) != "StopInspect_" or shown.has(pid): continue
		ik.add_child(_inspected_mark(str(pid), sl2.size)); ik.move_child(ik.get_child(ik.get_child_count() - 1), mini(int(sl2.idx), ik.get_child_count() - 1))

## INSPECT for one plant, away from its card (the strike banner, the stop line): the same two-press key as the card's, sharing its armed state.
func _insp_key(pid: String, d: Dictionary, prefix: String, named := true, bare := false) -> Button:
	var pl := {}
	for p in view.get("plants", []): if str(p.id) == pid: pl = p
	var nm := str(PLANT_TAG.get(pid, pl.get("label", pid))); var arm := _armed.has("inspect:" + pid)   # bug 82: the plant's name, never its formula in lower case ("h2so4")
	var who := (" " + nm.to_lower()) if named else ""
	var idle := ("Inspect%s $150k" % who) if not bare else ("Inspect %s" % nm.to_lower())
	var armed_t := ("Press again: inspect%s $150k" % who) if not bare else "Press again: $150k"
	var holder := [null]
	var k := key(armed_t if arm else idle, func(): _insp_press(pid, holder[0], prefix), arm, 11)
	holder[0] = k
	_reserve(k, [idle, armed_t], 11)   # bug 76: the key keeps one width when it asks "Press again", so the keys beside it stay where they are
	k.name = prefix + pid; k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	k.disabled = bool(d.get("over", false)) or _busy or str(pl.get("inspectionState", "ok")) == "locked"
	k.tooltip_text = "Inspect this plant now: $150k, one day down; it resets the inspection clock. It pays, so the key asks twice."
	return k

## The second press takes the plant off the warning: remember where its key (or its strike row) stood, so the slot stays until the next month.
func _insp_press(pid: String, k, prefix: String) -> void:
	if _armed.has("inspect:" + pid) and k != null and is_instance_valid(k):
		var row: Control = (k as Control).get_parent() if prefix == "StrikeInspect_" else (k as Control)
		_insp_slot[pid] = {"prefix": prefix, "idx": row.get_index(), "size": row.size}
	_confirm("inspect:" + pid, "inspect", [pid])

## What stands where an inspected plant's key stood.
func _inspected_mark(pid: String, size: Vector2) -> Control:
	var l := lbl("%s inspected" % str(PLANT_TAG.get(pid, pid)), 11, OKGREEN, "mono_bold"); l.name = "InspSettled_" + pid; l.custom_minimum_size = size; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER   # bug 188: named, so four of them say which plant
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## The notes that go with the keys but need not stay in view: what NEXT DECISION will stop at, last month, the flags +3 MONTHS stops at.
func _advance_notes(d: Dictionary) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3)
	var over := bool(d.over)
	var dcv: Variant = d.get("decision", null); var pend := dcv is Dictionary and bool((dcv as Dictionary).get("pending", false))
	var nn := lbl(str(d.get("nextNote", "")), 11, AMBER_INK if pend else PENCIL, "sans"); nn.name = "NextNote"; nn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nn.custom_minimum_size = Vector2(200, 0); v.add_child(nn)
	var ev := str(d.get("lastEvent", ""))
	var st := lbl("last month %s%s" % [_m(float(d.lastMonthUSD)), ("  ·  %s%s" % [str(d.get("lastEventLabel", "")), (" at " + str(d.get("lastEventPlantLabel", ""))) if str(d.get("lastEventPlantLabel", "")) != "" else " (the whole site)"]) if ev != "" else ""], 12, PENCIL)
	st.name = "LastMonth"; st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; st.size_flags_horizontal = Control.SIZE_EXPAND_FILL; st.custom_minimum_size = Vector2(200, 0); v.add_child(st)   # a long event wraps here and never pushes the keys around
	var an: Array = d.get("attentionNotes", [])
	if not an.is_empty() and not over and not bool(d.get("needsAck", false)):
		var al := lbl("+3 months stops here: " + "; ".join(PackedStringArray(an)), 11, AMBER_INK, "sans"); al.name = "Attention"; al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; al.custom_minimum_size = Vector2(200, 0); v.add_child(al)
	return v

func _ending(d: Dictionary) -> Control:
	var e := str(d.ending); var good := e == "chief" or e == "steady"
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER
	var st := stamp(str(END_NAME.get(e, e)), OKGREEN if good else STAMP_RED, 26); st.custom_minimum_size = Vector2(240, 44); h.add_child(st)
	var why := str(d.get("endingWhy", ""))
	if why == "": return h
	var v := VBoxContainer.new(); v.name = "EndingCard"; v.add_theme_constant_override("separation", 4); v.add_child(h)
	var wl := lbl(why, 12, OKGREEN if good else STAMP_RED, "mono_bold"); wl.name = "EndingWhy"; wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wl.custom_minimum_size = Vector2(240, 0); v.add_child(wl)
	return v

# ---- ledger ---------------------------------------------------------------------------------------------------------------------------------
func _ledger(d: Dictionary) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2)
	# interface pass (1219): two figures lead (the cash, the score); the twelve-cell ledger, the notes, the spot prices and the chart wait behind one text key
	var calm := GlassSkin.on() and not CbLayout.phone and not _plain
	var fold := VBoxContainer.new(); fold.name = "LedgerFold"; fold.add_theme_constant_override("separation", 2); fold.visible = (not calm) or _more.has("Ledger")
	if calm:
		var hero := HBoxContainer.new(); hero.name = "LedgerHero"; hero.add_theme_constant_override("separation", 36); v.add_child(hero)
		var cash0 := float(d.cashUSD)
		for hr in [["Cash", _m(cash0), STAMP_RED if cash0 < 0 else (AMBER_INK if cash0 < 1e7 else OKGREEN), 30], ["Score: operating margin so far", _m(float(d.get("opMarginTotalUSD", d.marginTotalUSD))), PENCIL, 22]]:
			var hc := VBoxContainer.new(); hc.add_theme_constant_override("separation", 0); hero.add_child(hc)
			hc.add_child(lbl(str(hr[0]), 12, PENCIL, "sans")); var hn := lbl(str(hr[1]), int(hr[3]), hr[2], "head"); hn.size_flags_vertical = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND; hc.add_child(hn)
		var sp0 := Control.new(); sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hero.add_child(sp0)
		var lk := EqTheme.link_button("Ledger ▴" if fold.visible else "Ledger ▾", 16, PENCIL); lk.name = "LedgerKey"; lk.size_flags_vertical = Control.SIZE_SHRINK_END; lk.pressed.connect(func(): _toggle_more("Ledger")); hero.add_child(lk)
	v.add_child(fold); var v_out := v; v = fold
	v.add_child(lbl("CASH LEDGER", 12, PENCIL, "semi"))
	var g := GridContainer.new(); g.name = "LedgerGrid"; g.columns = 4 if (not narrow and fit_w >= 1000.0) else 2; g.add_theme_constant_override("h_separation", 18); v.add_child(g)   # four columns of long captions are wider than an 800 px board: two there
	var cash := float(d.cashUSD)
	for r in [["CASH", _m(cash), STAMP_RED if cash < 0 else (AMBER_INK if cash < 1e7 else OKGREEN)], ["OPERATING MARGIN, TOTAL (the score)", _m(float(d.get("opMarginTotalUSD", d.marginTotalUSD))), PENCIL], ["OPERATING MARGIN, THIS YEAR", _m(float(d.get("opMarginYtdUSD", d.marginYtdUSD))), PENCIL], ["ON THIS PACE, FIVE YEARS (extrapolation)", _m(float(d.get("paceUSD", 0.0))), PENCIL], ["FLAGSHIP NEEDS (operating margin)", _m(float(d.chiefMarginUSD)), PENCIL], ["INVESTMENTS, THIS YEAR", _m(float(d.get("investmentsYtdUSD", 0.0))), PENCIL], ["INVESTMENTS, TOTAL (catalyst, inspections, programmes)", _m(float(d.get("investmentsTotalUSD", 0.0))), PENCIL], ["AFTER INVESTMENTS, TOTAL", _m(float(d.marginTotalUSD)), PENCIL], ["AFTER INVESTMENTS, THIS YEAR", _m(float(d.marginYtdUSD)), PENCIL], ["GAS", "$%.2f / GJ" % float(d.gasUSDPerGJ), PENCIL],
			["REGULATOR STRIKES", "%d / %d" % [int(d.strikes), int(d.strikesMax)], STAMP_RED if int(d.strikes) > 0 else PENCIL], ["CRITICAL ALARMS", str(int(d.criticals)), STAMP_RED if int(d.criticals) > 0 else PENCIL],
			["EMISSIONS YTD", "%.0f / %.0f kt" % [float(d.emissionsYtdT) / 1000.0, float(d.emissionsCapT) / 1000.0], PENCIL]]:
		var cell := VBoxContainer.new(); cell.add_theme_constant_override("separation", 0); cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(cell)
		var cap := lbl(r[0], 10, PENCIL, "semi"); cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cap.custom_minimum_size = Vector2(120, 0); cell.add_child(cap); cell.add_child(lbl(r[1], 14, r[2], "mono_bold"))
	var ln := lbl(str(d.get("paceNote", "")) + "  " + str(d.get("ledgerNote", "")), 10, PENCIL, "sans"); ln.name = "LedgerNote"; ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ln.custom_minimum_size = Vector2(200, 0); v.add_child(ln)
	var pr := HFlowContainer.new(); pr.add_theme_constant_override("h_separation", 14); v.add_child(pr)
	pr.add_child(lbl("SPOT:", 11, PENCIL, "semi"))
	for p in view.get("prices", []): pr.add_child(lbl("%s $%s/t" % [str(PLANT_TAG.get(str(p.plant), str(p.label))), fnum(float(p.spotUSDPerT))], 12, PLANT_COL.get(str(p.plant), PENCIL), "mono_bold"))
	var sp := Spark.new(); sp.hist = view.get("history", []); sp.custom_minimum_size = Vector2(300, 70); v.add_child(sp)
	return _paper(v_out)

# ---- endings strip: Sold / Shut / Steady / Flagship, the state of each and what it needs ---------------------------------------------------------
const END_STATE_COL := {"achieved": Color("#2E7D4F"), "course": Color("#2E7D4F"), "open": Color("#4A4A48"), "danger": Color("#C8323C"), "closed": Color("#9A9A94")}
const END_STATE_TAG := {"achieved": "Reached", "course": "On course", "open": "Open", "danger": "At risk", "closed": "Closed"}
func _endings() -> Control:
	var e: Dictionary = view.get("endings", {})
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4)
	if e.is_empty(): return _paper(lbl("The endings appear when the career starts.", 12, PENCIL))
	var note := lbl(str(e.get("note", "")), 12, PENCIL, "sans"); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(note)
	var lv: Array = e.get("levers", [])
	var v_out := v
	if GlassSkin.on() and not CbLayout.phone and not _plain:   # interface pass (1219): the course in one paragraph; the levers and the four endings open on a text key
		var eopen := _more.has("Endings")
		var ek := EqTheme.link_button("Levers and the four endings ▴" if eopen else "Levers and the four endings ▾", 16, PENCIL); ek.name = "EndingsKey"; ek.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; ek.custom_minimum_size.y = 32
		ek.pressed.connect(func(): _toggle_more("Endings")); v.add_child(ek)
		v = VBoxContainer.new(); v.name = "EndingsFold"; v.add_theme_constant_override("separation", 4); v.visible = eopen; v_out.add_child(v)
	if not lv.is_empty():
		v.add_child(lbl("WHAT WOULD MOVE YOU", 11, PENCIL, "semi"))
		for x in lv: var ll := lbl("•  " + str(x), 12, EqTheme.INK, "sans"); ll.name = "Lever"; ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ll.custom_minimum_size = Vector2(200, 0); v.add_child(ll)
	var g := GridContainer.new(); g.columns = 1 if narrow else 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 6); v.add_child(g)
	for r in e.get("rows", []):
		var st := str(r.get("state", "open")); var col: Color = END_STATE_COL.get(st, PENCIL)
		var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 1); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
		h.add_child(lbl(str(r.label).to_upper(), 13, col, "mono_bold")); h.add_child(stamp(str(END_STATE_TAG.get(st, st)), col, 10)); c.add_child(h)
		for n in r.get("needs", []):
			var t := lbl(("%s  %s" % ["[x]" if bool(n.met) else "[ ]", str(n.text)]), 11, OKGREEN if bool(n.met) else PENCIL, "sans"); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; c.add_child(t)
		g.add_child(_paper(c, Color("#FBF8EC")))
	return _paper(v_out)

# ---- plant cards -----------------------------------------------------------------------------------------------------------------------------
func _plant_card(p: Dictionary, d: Dictionary) -> Control:
	var id := str(p.id); var col: Color = PLANT_COL.get(id, PENCIL); var m := int(d.month); var over := bool(d.over)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3)
	var row: Button = null
	if _plain:
		var popen := _plant_open(id, d); var ist1 := str(p.get("inspectionState", "ok")); var w1 := "Healthy"; var wc := OKGREEN
		if int(p.downDays) > 0: w1 = "Down %d d" % int(p.downDays); wc = STAMP_RED
		elif ist1 == "overdue": w1 = "Inspection late"; wc = STAMP_RED
		elif int(p.turnaroundMonth) >= 0: w1 = "Booked"; wc = OKGREEN
		elif ist1 == "due": w1 = "Inspect"; wc = AMBER_INK
		elif float(p.catalyst) < 0.7: w1 = "Catalyst worn"; wc = AMBER_INK
		elif float(p.exchangerU) < 0.75: w1 = "Fouled"; wc = AMBER_INK
		elif float(p.compressorWear) > 0.5: w1 = "Worn"; wc = AMBER_INK
		row = _row("PlantToggle_" + id, str(PLANT_TAG.get(id, p.label)), "catalyst %d%%, exchanger %d%%, wear %d%%" % [int(round(float(p.catalyst) * 100.0)), int(round(float(p.exchangerU) * 100.0)), int(round(float(p.compressorWear) * 100.0))], _tonnes(float(p.outputT)), w1, wc, popen, func(): _open[id] = not popen; _hold_h.clear(); _refresh_keep(), col)
		row.tooltip_text = "Output a month, and what this plant needs. Press to open its dial, inspection, catalyst and turnaround."
		var dm := row.find_child("Dim", true, false); if dm != null: dm.name = "Summary_" + id
		var ss := row.find_child("Status", true, false) as Label
		if int(p.turnaroundMonth) >= 0: ss.name = "Booked_" + id
		elif not popen: ss.name = "InspNote_" + id; row.tooltip_text += "\nInspection " + str(p.get("inspectionNote", ""))
		if not popen: return row
	var hh := HBoxContainer.new(); v.add_child(hh)
	var dl_note := ""
	var tg := lbl("%s" % str(p.label).to_upper(), 14, col, "mono_bold"); tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hh.add_child(tg)
	if int(p.downDays) > 0:
		var db := stamp("DOWN %dd" % int(p.downDays), STAMP_RED, 11); db.tooltip_text = str(p.get("downNote", "")); db.mouse_filter = Control.MOUSE_FILTER_PASS
		if _plain: db.free()   # the row above says Down, in the place where it always says how the plant is
		else: hh.add_child(db)
		dl_note = str(p.get("downNote", ""))   # F31: drawn at the foot of the card, so a plant that goes down never shifts the rate dial and the keys by a line
	if _plain: tg.visible = false
	if int(p.turnaroundMonth) >= 0 and not _plain:   # the booking, stamped on the card itself (folded or open): BOOK is never silent
		var bs := stamp("BOOKED month %d" % (int(p.turnaroundMonth) + 1), OKGREEN, 11); bs.name = "Booked_" + id; bs.tooltip_text = "The turnaround of this plant is booked. CANCEL is on the open card."; bs.mouse_filter = Control.MOUSE_FILTER_PASS; hh.add_child(bs)
	var open := _plant_open(id, d)
	if not _plain:
		var kt := key("▾ FOLD" if open else "▸ OPEN", func(): _open[id] = not open; _hold_h.clear(); _refresh_keep(), false, 11); kt.name = "PlantToggle_" + id; kt.tooltip_text = "Fold or open this plant card."; hh.add_child(kt); hh.move_child(kt, 1)
	if not open:   # folded: the numbers that matter, the inspection state and the booking in two lines
		var ist0 := str(p.get("inspectionState", "ok")); var icol0: Color = STAMP_RED if ist0 == "overdue" else (AMBER_INK if ist0 == "due" else PENCIL)
		var sm := lbl("catalyst %d%% · exchanger U %d%% · wear %d%% · rate ×%.2f · risk %s%%" % [int(round(float(p.catalyst) * 100.0)), int(round(float(p.exchangerU) * 100.0)), int(round(float(p.compressorWear) * 100.0)), float(p.rate), fnum(float(p.risk) * 100.0, 1)], 11, PENCIL, "mono"); sm.name = "Summary_" + id; sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sm.custom_minimum_size = Vector2(160, 0); v.add_child(sm)
		var il0 := lbl("INSPECTION %s" % str(p.get("inspectionNote", "")), 11, icol0, "mono_bold"); il0.name = "InspNote_" + id; il0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; il0.custom_minimum_size = Vector2(160, 0); v.add_child(il0)
		if int(p.turnaroundMonth) >= 0: v.add_child(lbl("TURNAROUND booked: month %d" % (int(p.turnaroundMonth) + 1), 11, OKGREEN, "mono_bold"))
		_down_note(v, dl_note)
		var fc := _paper(v)
		if _hold_h.has(id): fc.custom_minimum_size = Vector2(0, float(_hold_h[id]))
		return fc
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 6); v.add_child(top)
	var bars := VBoxContainer.new(); bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bars.add_theme_constant_override("separation", 2); top.add_child(bars)
	for r in [["CATALYST ACTIVITY", float(p.catalyst), 0.7, true], ["EXCHANGER U", float(p.exchangerU), 0.75, true], ["COMPRESSOR WEAR", float(p.compressorWear), 0.5, false]]:
		var b := Bar.new(); b.cap = r[0]; b.v = r[1]; b.limit = r[2]; b.high_good = r[3]; b.custom_minimum_size = Vector2(150, 24); bars.add_child(b)
	var kn := Knob.new(); kn.app = app_ref; kn.setup("RATE", "×", float(p.rateMin), float(p.rateMax), 0.05, 0.05, float(p.rate)); kn.tooltip_text = "Run rate against capacity. Higher output wears the plant faster."
	kn.committed.connect(func(x: float): emit_act("setRate", [id, x])); kn.editable = not over; kn.custom_minimum_size = Vector2(92, 128); top.add_child(kn)
	var ist := str(p.get("inspectionState", "ok"))   # ONE state: locked / ok / due / overdue
	var icol: Color = STAMP_RED if ist == "overdue" else (AMBER_INK if ist == "due" else PENCIL)
	var il := lbl("INSPECTION %s" % str(p.get("inspectionNote", "")), 12, icol, "mono_bold")
	il.name = "InspNote_" + id; il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; il.custom_minimum_size = Vector2(160, 0); v.add_child(il)
	var ol := lbl("output %s t/mo of %s nominal%s · risk %s%%" % [fnum(float(p.outputT)), fnum(float(p.nominalT)), (" · contracted %s t" % fnum(float(p.contractedT))) if float(p.contractedT) > 0.0 else "", fnum(float(p.risk) * 100.0, 1)], 11, PENCIL, "sans"); ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(ol)
	var keys := HFlowContainer.new(); keys.add_theme_constant_override("h_separation", 6); keys.add_theme_constant_override("v_separation", 4); v.add_child(keys)
	var iarm := _armed.has("inspect:" + id)
	var ki := key(("Press again: inspect $150k" if iarm else "Inspect $150k"), func(): _confirm("inspect:" + id, "inspect", [id]), iarm, 11); ki.name = "Inspect_" + id; ki.disabled = over or ist == "locked"; ki.tooltip_text = "Needs six months since the last one. The plant is down a day. It pays $150k, so the key asks twice. " + str(p.get("inspectDoes", "")); keys.add_child(ki)
	_reserve(ki, ["Inspect $150k", "Press again: inspect $150k"], 11)
	if ist == "locked": ki.tooltip_text = str(p.get("inspectionNote", ""))
	keys.add_child(_cancel_slot(iarm, "InspectCancel_" + id, func(): _armed.erase("inspect:" + id); _refresh_keep(), 11)); ki.get_parent().move_child(keys.get_child(keys.get_child_count() - 1), ki.get_index() + 1)
	var price := "$" + fnum(float(p.catalystPriceUSD) / 1e6, 1) + "M"
	var armed := _armed.has(id) and int(p.catalystStock) == 0
	var kc := key(("Catalyst: 1 charge in stock" if int(p.catalystStock) > 0 else (("Press again to buy %s" % price) if armed else "Buy catalyst " + price)), func(): _buy_catalyst(id), armed, 11); kc.disabled = over or int(p.catalystStock) > 0; kc.name = "Catalyst_" + id
	kc.tooltip_text = "A charge in the warehouse is what a turnaround loads. Buy it before you book. It cannot be taken back, so the key asks twice: press it again to pay %s, or Cancel." % price; keys.add_child(kc)
	_reserve(kc, ["Catalyst: 1 charge in stock", "Press again to buy %s" % price, "Buy catalyst " + price], 11)
	var kcx := _cancel_slot(armed, "CatalystCancel_" + id, func(): _armed.erase(id); _refresh_keep(), 11); keys.add_child(kcx)
	if armed: (kcx as Button).tooltip_text = "Do not buy the catalyst."
	var idn := str(p.get("inspectDoes", ""))
	if idn != "": v.add_child(_banner("InspectDoes_" + id, idn, PENCIL, "sans", 11))
	v.add_child(_ta_row(p, m, over))
	_down_note(v, dl_note)
	var card: Control = _paper(v)
	if row != null:
		if hh.get_child_count() == 1: hh.visible = false
		var wrap := VBoxContainer.new(); wrap.add_theme_constant_override("separation", 0); wrap.add_child(row); wrap.add_child(card); card = wrap
	if _hold_h.has(id): card.custom_minimum_size = Vector2(0, float(_hold_h[id]))
	return card

func _down_note(v: VBoxContainer, text: String) -> void:
	if text == "": return
	var dl := lbl(text, 11, STAMP_RED, "sans"); dl.name = "DownNote"; dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size = Vector2(160, 0); v.add_child(dl)

## BUY CATALYST asks twice: the first press arms the key (it says so and stays armed, with a CANCEL key beside it), the second press pays. A stray click, or a click that lands where a layout shift put the key, buys nothing, and nothing re-arms or disarms it on a timer.
func _buy_catalyst(id: String) -> void:
	if _armed.has(id):
		_armed.erase(id); emit_act("buyCatalyst", [id]); return
	_armed.clear(); _armed[id] = true; _refresh_keep()

## Every purchase that costs cash asks twice: the first press arms the key (it says what it will pay, stays armed, and a CANCEL key appears beside it), the second press pays. Arming one key disarms the others; nothing disarms it on a timer, and the next month clears it.
func _confirm(akey: String, act_name: String, args: Array) -> void:
	if _armed.has(akey): _armed.erase(akey); emit_act(act_name, args); return
	_armed.clear(); _armed[akey] = true; _refresh_keep()

## Open by the player's choice; otherwise open on a desktop, and on a handheld only where the plant has an alert that a booked turnaround does not already cover.
func _plant_open(id: String, d: Dictionary) -> bool:
	if _open.has(id): return bool(_open[id])
	if not _compact() and not _plain: return true   # the calm desk: a plant is one row until it has an alert or the player opens it
	for a in d.get("alerts", []):
		if str(a.plant) == id and not bool(a.get("handled", false)): return true
	return false

func _ta_row(p: Dictionary, m: int, over: bool) -> Control:
	var id := str(p.id); var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 4)
	# bug 79: the advice lines sit in a column of their own under the keys, at the card's full width (inside the flow each took its minimum width and wrapped into 13 lines, so booking made the card 400 px shorter)
	var nt := VBoxContainer.new(); nt.name = "TaNotes_" + id; nt.add_theme_constant_override("separation", 2)
	var wrap := VBoxContainer.new(); wrap.add_theme_constant_override("separation", 3); wrap.add_child(h); wrap.add_child(nt)
	var tam := int(p.turnaroundMonth)
	if tam >= 0:
		h.add_child(lbl("TURNAROUND booked: month %d · crane %d%s" % [tam + 1, int(p.turnaroundCrane), (" · +%d crew" % int(p.turnaroundCrew)) if int(p.turnaroundCrew) > 0 else ""], 12, OKGREEN, "mono_bold"))
		var kx := key("Cancel", func(): emit_act("cancelTurnaround", [id]), false, 11); kx.disabled = over; h.add_child(kx)
		var bo := str(p.get("bookedOverlapNote", ""))
		if bo != "": var bol := lbl(bo, 11, AMBER_INK, "sans"); bol.name = "BookedOverlap_" + id; bol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bol.custom_minimum_size = Vector2(220, 0); nt.add_child(bol)
		var dn0 := str(p.get("taDaysNote", ""))   # what was booked, kept on the card: the outage with and without the catalyst charge
		if dn0 != "": var dl0 := lbl(dn0, 11, PENCIL, "sans"); dl0.name = "TaDays_" + id; dl0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl0.custom_minimum_size = Vector2(220, 0); nt.add_child(dl0)
		return wrap
	var dr: Dictionary = _ta.get(id, {"m": m + 2, "crane": 1, "crew": 0, "touched": false})
	if not bool(dr.get("touched", false)): dr.m = int(p.get("suggestedTaMonth", m + 2))   # until the player picks a month, the draft sits on the first month with no other turnaround: booking one plant never makes the next card grow an overlap warning
	dr.m = maxi(int(dr.m), m); _ta[id] = dr
	h.add_child(lbl("TURNAROUND", 11, PENCIL, "semi"))
	var dn := key("◀", func(): dr.m = maxi(m, int(dr.m) - 1); dr.touched = true; _refresh_keep(), false, 11); dn.custom_minimum_size = Vector2(maxf(26.0, Ch9Board.tmin()), maxf(26.0, Ch9Board.tmin())); h.add_child(dn)
	h.add_child(lbl("month %d" % (int(dr.m) + 1), 12, EqTheme.INK, "mono_bold"))
	var up := key("▶", func(): dr.m = mini(59, int(dr.m) + 1); dr.touched = true; _refresh_keep(), false, 11); up.custom_minimum_size = Vector2(maxf(26.0, Ch9Board.tmin()), maxf(26.0, Ch9Board.tmin())); h.add_child(up)
	var kc := key("Crane %d" % int(dr.crane), func(): dr.crane = 2 if int(dr.crane) == 1 else 1; _refresh_keep(), false, 11); kc.tooltip_text = "Second crane: faster, extra hire cost."; h.add_child(kc)
	var kw := key("+4 crew" if int(dr.crew) == 0 else "No extra crew", func(): dr.crew = 4 if int(dr.crew) == 0 else 0; _refresh_keep(), false, 11); h.add_child(kw)
	var stock := int(p.catalystStock) > 0
	var bkey := "book:%s:%d:%d:%d" % [id, int(dr.m), int(dr.crane), int(dr.crew)]; var barm := stock and _armed.has(bkey)   # F31: a booking commits the plant to an outage and its hire costs: it asks twice, like INSPECT and BUY
	var kb := key(("Press again: book month %d" % (int(dr.m) + 1)) if barm else ("Book month %d" % (int(dr.m) + 1)), func(): _book_press(p, dr, bkey), stock and not over, 11); kb.name = "Book_" + id; kb.disabled = over; h.add_child(kb)
	_reserve(kb, ["Book month %d" % (int(dr.m) + 1), "Press again: book month %d" % (int(dr.m) + 1)], 11)   # one width for both states, as wide as its words and no wider
	h.add_child(_cancel_slot(barm, "BookCancel_" + id, func(): _armed.erase(bkey); _refresh_keep(), 11))   # teal only when it can be booked; pressed without a catalyst charge it says why (it is never silent)
	var days := float(p.taDaysWithCatalyst) if stock else float(p.taDaysWithout)
	if stock: _book_msg.erase(id)
	for w in _book_warnings(p, int(dr.m)):
		var wl2 := lbl(w, 11, STAMP_RED, "sans"); wl2.name = "BookWarn_" + id; wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wl2.custom_minimum_size = Vector2(220, 0); nt.add_child(wl2)
	var wn: Array = p.get("taWeighNote", [])   # booking in this month against the expected cost of not booking (outage, contract penalty and hire, against incident risk)
	if int(dr.m) >= 0 and int(dr.m) < wn.size() and str(wn[int(dr.m)]) != "":
		var wg := lbl(str(wn[int(dr.m)]), 11, OKGREEN if str(wn[int(dr.m)]).begins_with("Worth") else AMBER_INK, "sans"); wg.name = "BookWeigh_" + id; wg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wg.custom_minimum_size = Vector2(260, 0); nt.add_child(wg)
	var dn2 := str(p.get("taDaysNote", ""))   # the outage with and without the catalyst charge, and why they differ
	if dn2 != "": var dl2 := lbl(dn2, 11, PENCIL, "sans"); dl2.name = "TaDays_" + id; dl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl2.custom_minimum_size = Vector2(220, 0); nt.add_child(dl2)
	if not stock:   # a turnaround without a catalyst charge changes nothing the plant needs: BOOK waits for the charge and says why, on the key and when it is pressed
		kb.tooltip_text = str(p.get("bookLockedNote", "Book needs a catalyst charge in the warehouse: press Buy catalyst first."))
		var wl := lbl("Book waits for a catalyst charge: press Buy catalyst first (the outage would take %s d)." % fnum(days), 11, AMBER_INK, "sans"); wl.name = "BookWhy_" + id; wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wl.custom_minimum_size = Vector2(180, 46); nt.add_child(wl)   # one slot of two lines: buying the catalyst swaps this line for BookReady and the card keeps its height
		if _book_msg.has(id): var wm := lbl(str(_book_msg[id]), 12, STAMP_RED, "mono_bold"); wm.name = "BookMsg_" + id; wm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wm.custom_minimum_size = Vector2(220, 0); wrap.add_child(wm); wrap.move_child(wm, 1)   # bug 186: the line right under the key row, at the card width (it sat under the advice lines, below the fold of the sheet)
	else:   # the same slot, filled: the charge is in stock, so BOOK is ready (the card keeps its shape when the catalyst is bought)
		var rl := lbl("Book is ready: a catalyst charge is in stock (the outage would take %s d). Press Book to book month %d." % [fnum(days), int(dr.m) + 1], 11, OKGREEN, "sans"); rl.name = "BookReady_" + id; rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rl.custom_minimum_size = Vector2(180, 46); nt.add_child(rl)
	return wrap

func _book_press(p: Dictionary, dr: Dictionary, bkey: String) -> void:
	if int(p.catalystStock) > 0 and not _armed.has(bkey): _armed.clear(); _armed[bkey] = true; _refresh_keep(); return
	_armed.erase(bkey); _book(p, dr)

## BOOK: with a catalyst charge it books; without one it shows, in red where the player is looking, why nothing was booked.
func _book(p: Dictionary, dr: Dictionary) -> void:
	var id := str(p.id)
	if int(p.catalystStock) <= 0:
		_book_msg[id] = str(p.get("bookLockedNote", "Book needs a catalyst charge in the warehouse: press Buy catalyst first.")); _refresh_keep()
		await get_tree().process_frame; await get_tree().process_frame
		var wm := find_child("BookMsg_" + id, true, false) as Control   # the reason is scrolled into view, next to the key that was pressed
		if wm != null and scroll.is_ancestor_of(wm): scroll.ensure_control_visible(wm)
		return
	emit_act("turnaround", [id, int(dr.m), int(dr.crane), int(dr.crew)])
	for q in view.get("plants", []):   # BOOK is never silent: the stamp on the card, and one line on the intercom and a toast
		if str(q.id) == id and int(q.turnaroundMonth) == int(dr.m):
			var msg := "BOOKED: the %s turnaround is booked for month %d (crane %d%s)." % [str(PLANT_TAG.get(id, id)).to_lower(), int(dr.m) + 1, int(dr.crane), (", +%d crew" % int(dr.crew)) if int(dr.crew) > 0 else ""]
			if app_ref != null:
				if app_ref.chrome != null: app_ref.chrome.toast(msg, "info")   # the toast is an intercom line too

## What the BOOK key would do to the Works in month `m`: when another turnaround falls in the same month, the extra outage days and MUSD of sharing the crews and the crane (the engine prices them), and which month has no overlap.
func _book_warnings(p: Dictionary, m: int) -> Array:
	var out: Array = []; var on: Array = p.get("taOverlapNote", [])
	if m >= 0 and m < on.size() and str(on[m]) != "": out.append(str(on[m]))
	return out

# ---- inbox --------------------------------------------------------------------------------------------------------------------------------
var _settled := {}            ## offer id -> {idx, h, text, col}: the slot an accepted or declined offer leaves, kept until the next month so the list never reflows under the cursor
var _settled_month := -1
func _accept_press(o: Dictionary, idx: int, holder: Array, cant: bool) -> void:
	var akey := "accept:%d" % int(o.id)
	if not _armed.has(akey): _armed.clear(); _armed[akey] = true; _refresh_keep(); return   # F31: a contract commits the plant for its whole term: every ACCEPT asks twice
	_armed.erase(akey); _settle(o, idx, holder, "accept")

## ACCEPT / DECLINE: act on THIS offer's own id. The offer collapses to a one-line "signed" / "declined" row (no empty card is left), nothing is reordered, and for under a second the offers below are dark, so a second click at the same spot can never sign the offer that slid up into it.
func _settle(o: Dictionary, idx: int, holder: Array, verdict: String) -> void:
	if _busy or Time.get_ticks_msec() < _offer_lock_until: return
	var h := 0.0
	if holder.size() > 0 and holder[0] != null and is_instance_valid(holder[0]): h = (holder[0] as Control).size.y   # the settled row keeps the card's height until the next month: the offers below stay where they are
	var tag := "%s  %s t/mo  @ $%s/t" % [str(PLANT_TAG.get(str(o.plant), str(o.plant))), fnum(float(o.tpm)), fnum(float(o.priceUSD))]
	_settled[int(o.id)] = {"id": int(o.id), "idx": idx, "h": h, "text": ("SIGNED: " if verdict == "accept" else "DECLINED: ") + tag, "col": OKGREEN if verdict == "accept" else PENCIL}
	_offer_lock_until = Time.get_ticks_msec() + 700   # the offers below slide up now: they stay dark until the cursor has had time to leave
	emit_act(verdict, [o.id])
	get_tree().create_timer(0.75).timeout.connect(func(): if is_inside_tree() and not _busy: _refresh_keep())

func _offers() -> void:
	var offers: Array = view.get("offers", []); var over := bool(view.get("dashboard", {}).get("over", false))
	var mn := int(view.get("dashboard", {}).get("monthNow", -1))
	if mn != _settled_month: _settled.clear(); _settled_month = mn
	for k in _settled.keys():   # an id that is still on the desk was not settled (the engine refused): drop its placeholder
		for o in offers:
			if int(o.id) == int(k): _settled.erase(k); break
	if offers.is_empty() and _settled.is_empty(): body.add_child(_paper(lbl("No offers on the desk. New ones arrive each month.", 13, PENCIL))); return
	var ph := {}   # slot index -> settled record
	for k in _settled.keys(): ph[int(_settled[k].idx)] = _settled[k]
	var rows: Array = []; var oi := 0
	while oi < offers.size() or not ph.is_empty():
		var slot := rows.size()
		if ph.has(slot): rows.append({"ph": ph[slot]}); ph.erase(slot)
		elif oi < offers.size(): rows.append({"o": offers[oi]}); oi += 1
		else: rows.append({"ph": ph[ph.keys().min()]}); ph.erase(ph.keys().min())
	for idx in rows.size():
		var row: Dictionary = rows[idx]
		if row.has("ph"):
			var pl := lbl(str(row.ph.text), 13, row.ph.col, "mono_bold"); pl.name = "OfferSettled"; pl.tooltip_text = "Now under active contracts." if str(row.ph.text).begins_with("SIGNED") else ""; pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.custom_minimum_size = Vector2(160, 0)   # bug 71: wraps whole, never cut
			var ppl := _paper(pl)
			if float(row.ph.h) > 0.0: ppl.custom_minimum_size = Vector2(0, float(row.ph.h))
			body.add_child(ppl); _anchors["offer:%d" % int(row.ph.id)] = ppl; continue
		var o: Dictionary = row.o
		var holder := [null]
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h)
		var prem := float(o.premium); var pc: Color = PLANT_COL.get(str(o.plant), PENCIL)
		var t := lbl("%s  %s t/mo  @ $%s/t" % [str(PLANT_TAG.get(str(o.plant), str(o.plant))), fnum(float(o.tpm)), fnum(float(o.priceUSD))], 13, pc, "mono_bold"); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(120, 0); h.add_child(t)
		var olock := Time.get_ticks_msec() < _offer_lock_until
		var cant := bool(o.get("overCapacity", false)) or str(o.get("taNote", "")) != ""   # accept-time capacity check: the plant cannot fill it (nominal output, or a booked turnaround inside the term): the key asks twice
		var akey := "accept:%d" % int(o.id); var aarm := _armed.has(akey)
		var ka := key(("Press again: accept" if aarm else "Accept"), func(): _accept_press(o, idx, holder, cant), true, 12); ka.disabled = over or olock; ka.name = "Accept_%d" % int(o.id); h.add_child(ka)
		_reserve(ka, ["Accept", "Press again: accept"], 12)
		var kax := _cancel_slot(aarm, "AcceptCancel_%d" % int(o.id), func(): _armed.erase(akey); _refresh_keep(), 12); h.add_child(kax)
		var kd := key("Decline", func(): _settle(o, idx, holder, "decline"), false, 12); kd.disabled = olock; kd.name = "Decline_%d" % int(o.id); h.add_child(kd)
		v.add_child(lbl("%+.0f%% vs spot ($%s)  ·  %d months  ·  %s of this plant's nominal output (%s t/mo)  ·  penalty $%s/t short" % [prem * 100.0, fnum(float(o.spotUSD)), int(o.term), fnum(float(o.get("shareOfNominal", o.shareOfCap)) * 100.0) + "%", fnum(float(o.get("nominalT", 0))), fnum(float(o.penaltyUSDPerT))], 11, OKGREEN if prem > 0 else STAMP_RED, "sans"))
		var ex := lbl(str(o.get("exposureNote", "")), 11, STAMP_RED if bool(o.get("overCapacity", false)) else PENCIL, "sans"); ex.name = "Exposure"; ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ex.custom_minimum_size = Vector2(220, 0); v.add_child(ex)
		var tn := str(o.get("taNote", ""))
		if tn != "":
			var tl := lbl(tn, 11, STAMP_RED, "mono_bold"); tl.name = "TaNote"; tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tl.custom_minimum_size = Vector2(220, 0); v.add_child(tl)
		ka.tooltip_text = (str(o.get("exposureNote", "")) + ("\n" + tn if tn != "" else ""))
		var pp := _paper(v); holder[0] = pp; body.add_child(pp); _anchors["offer:%d" % int(o.id)] = pp

## Bug 153: the run stopped for a contract offer: its Accept and Decline keys stand in the pinned strip, under the action row, so the stop never names a decision whose keys are 5000 px down the inbox.
func _stop_offer(oid: int) -> void:
	var offers: Array = view.get("offers", []); var idx := -1
	for i in offers.size(): if int(offers[i].id) == oid: idx = i
	if idx < 0: return
	var o: Dictionary = offers[idx]; var over := bool(view.get("dashboard", {}).get("over", false)); var holder := [null]
	var v := VBoxContainer.new(); v.name = "StopOfferCard"; v.add_theme_constant_override("separation", 4)
	var t := lbl("%s  %s t/mo  @ $%s/t  ·  %d months" % [str(PLANT_TAG.get(str(o.plant), str(o.plant))), fnum(float(o.tpm)), fnum(float(o.priceUSD)), int(o.term)], 13, PLANT_COL.get(str(o.plant), PENCIL), "mono_bold"); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(200, 0); v.add_child(t)
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); v.add_child(h)
	var olock := Time.get_ticks_msec() < _offer_lock_until
	var cant := bool(o.get("overCapacity", false)) or str(o.get("taNote", "")) != ""
	var akey := "accept:%d" % int(o.id); var aarm := _armed.has(akey)
	var ka := key(("Press again: sign" if aarm else "Sign the contract"), func(): _accept_press(o, idx, holder, cant), true, 13); ka.disabled = over or olock or _busy; ka.name = "StopAccept_%d" % int(o.id)
	ka.tooltip_text = str(o.get("exposureNote", "")); h.add_child(ka); _reserve(ka, ["Sign the contract", "Press again: sign"], 13)
	h.add_child(_cancel_slot(aarm, "StopAcceptCancel_%d" % int(o.id), func(): _armed.erase(akey); _refresh_keep(), 13))
	var kd := key("Decline", func(): _settle(o, idx, holder, "decline"), false, 13); kd.disabled = over or olock or _busy; kd.name = "StopDecline_%d" % int(o.id); h.add_child(kd)
	pin.add_child(_paper(v, Color("#F8EBD0"))); pin.move_child(pin.get_child(pin.get_child_count() - 1), 1)

func _contracts() -> void:
	var cs: Array = view.get("contracts", [])
	if cs.is_empty(): return
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 1); v.add_child(lbl("ACTIVE CONTRACTS", 11, PENCIL, "semi"))
	for k in cs: v.add_child(lbl("%s  %s t/mo @ $%s  ·  %d mo left  ·  penalty $%s/t" % [str(PLANT_TAG.get(str(k.plant), str(k.plant))), fnum(float(k.tpm)), fnum(float(k.priceUSD)), int(k.monthsLeft), fnum(float(k.penaltyUSDPerT))], 11, PENCIL))
	body.add_child(_paper(v))

# ---- investments ---------------------------------------------------------------------------------------------------------------------------
func _invest() -> void:
	var opt: Dictionary = view.get("options", {}); var over := bool(view.get("dashboard", {}).get("over", false))
	var g := GridContainer.new(); g.columns = 1 if narrow else 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 6); body.add_child(g)
	var inv: Dictionary = opt.get("invest", {})
	for k in ["heat", "abate", "safety"]:
		var o: Dictionary = inv.get(k, {}); var lvl := int(o.get("level", 0)); var mx := int(o.get("max", 3))
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6)
		var nm := lbl(str(INV_NAME[k]), 12, EqTheme.INK, "mono_bold"); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(nm)
		h.add_child(lbl("LEVEL %d/%d" % [lvl, mx], 12, OKGREEN, "mono_bold"))
		var iarm := _armed.has("invest:" + str(k)) and lvl < mx; var ipr := _m(float(o.get("nextUSD", 0)))
		var kb := key("Maxed" if lvl >= mx else (("Press again to buy " + ipr) if iarm else "Buy " + ipr), func(): _confirm("invest:" + str(k), "invest", [k]), iarm, 12); kb.name = "Invest_" + str(k); kb.disabled = over or lvl >= mx; kb.tooltip_text = "A programme costs the plant's cash and cannot be taken back, so the key asks twice: press it again to pay %s, or Cancel." % ipr; h.add_child(kb)
		_reserve(kb, ["Maxed", "Buy " + ipr, "Press again to buy " + ipr], 12)
		h.add_child(_cancel_slot(iarm, "InvestCancel_" + str(k), func(): _armed.erase("invest:" + str(k)); _refresh_keep(), 12))
		var iv := VBoxContainer.new(); iv.add_theme_constant_override("separation", 1); iv.add_child(h)
		var rl := str(o.get("realised", ""))
		if rl != "": var rll := lbl(rl, 11, OKGREEN, "sans"); rll.name = "Realised_" + str(k); rll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rll.custom_minimum_size = Vector2(200, 0); iv.add_child(rll)
		var pv := str(o.get("preview", ""))
		if pv != "" and lvl < mx: var pl := lbl(pv, 11, PENCIL, "sans"); pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.custom_minimum_size = Vector2(200, 0); iv.add_child(pl)
		g.add_child(_paper(iv))
	var cr: Dictionary = opt.get("crews", {})
	var h2 := HBoxContainer.new(); h2.add_theme_constant_override("separation", 6)
	var nm2 := lbl("TURNAROUND CREWS  %d of %d hired (limit %d people)" % [int(cr.get("hired", 0)), int(cr.get("max", 3)), int(cr.get("limit", 0))], 12, EqTheme.INK, "mono_bold"); nm2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm2.custom_minimum_size = Vector2(120, 0); h2.add_child(nm2)
	var harm := _armed.has("crew") and int(cr.get("hired", 0)) < int(cr.get("max", 3)); var hpr := "$%s" % fnum(float(cr.get("nextMonthlyUSD", 3.2e5)) / 1e6, 2) + "M a month"
	var kh := key(("Press again to hire: %s" % hpr) if harm else "Hire crew", func(): _confirm("crew", "hireCrew", []), harm, 12); kh.name = "HireCrew"; kh.disabled = over or int(cr.get("hired", 0)) >= int(cr.get("max", 3)); kh.tooltip_text = "Four more hands cost %s for the rest of the game, so the key asks twice: press it again to hire, or Cancel." % hpr; h2.add_child(kh)
	_reserve(kh, ["Hire crew", "Press again to hire: %s" % hpr], 12)
	h2.add_child(_cancel_slot(harm, "HireCancel", func(): _armed.erase("crew"); _refresh_keep(), 12))
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 1); cv.add_child(h2)
	var cl := lbl("Hired crews are the hands a turnaround can draw on: the +4 CREW key on a plant card adds four of them to its outage.", 11, PENCIL, "sans"); cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cl.custom_minimum_size = Vector2(200, 0); cv.add_child(cl)
	g.add_child(_paper(cv))

# ---- annual review ---------------------------------------------------------------------------------------------------------------------------
func _reviews(d: Dictionary) -> void:
	var ys: Array = view.get("review", [])
	if ys.is_empty(): body.add_child(_paper(lbl("The first review is at the end of month 12.", 13, PENCIL))); return
	for i in range(ys.size() - 1, -1, -1): body.add_child(_memo(ys[i], "MEMO · ANNUAL REVIEW · YEAR %d" % int(ys[i].year), ys[i - 1] if i > 0 else {}))

func _memo(y: Dictionary, title: String, prev: Dictionary = {}) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3)
	v.add_child(lbl(title, 13, EqTheme.INK, "mono_bold"))
	v.add_child(lbl("TO: Plant manager     CC: Board", 11, PENCIL))
	v.add_child(HSeparator.new())
	# MARGIN DRIVERS: one small table, this year against last (MUSD)
	v.add_child(lbl("MARGIN DRIVERS (MUSD)", 11, PENCIL, "semi"))
	var g := GridContainer.new(); g.name = "MemoMoney"; g.columns = 4; g.add_theme_constant_override("h_separation", 10 if CbLayout.phone else 16); g.add_theme_constant_override("v_separation", 1); v.add_child(g)
	for h in ["", "THIS YEAR", "LAST YEAR", "CHANGE"]: g.add_child(lbl(h, 10, PENCIL, "semi"))
	var op := float(y.get("opMarginUSD", float(y.rev) - float(y.cost) - float(y.pen)))   # one number: the table, the Victor line and the score all read the engine's operating margin
	var rows := [["REVENUE", float(y.rev), float(prev.get("rev", 0.0)), false], ["OPERATING COST", float(y.cost), float(prev.get("cost", 0.0)), false], ["PENALTIES", float(y.pen), float(prev.get("pen", 0.0)), false],
		["OPERATING MARGIN (the score)", op, float(prev.get("opMarginUSD", 0.0)), true], ["INVESTMENTS incl. catalyst (apart)", float(y.get("investmentsUSD", y.inv)), float(prev.get("inv", 0.0)), false], ["NET", float(y.get("netUSD", y.margin)), float(prev.get("margin", 0.0)), false]]
	for r in rows:
		var bold := bool(r[3]); var f := "mono_bold" if bold else "mono"
		var l0 := lbl(str(r[0]), 11, EqTheme.INK if bold else PENCIL, f)
		if CbLayout.phone: l0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l0.custom_minimum_size.x = 190.0; l0.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # at 21 px the long row names ran the CHANGE column off the card: the name wraps, the numbers stay
		g.add_child(l0)
		g.add_child(lbl("%.1f" % (float(r[1]) / 1e6), 11, EqTheme.INK, f))
		g.add_child(lbl(("%.1f" % (float(r[2]) / 1e6)) if not prev.is_empty() else "-", 11, PENCIL, f))
		g.add_child(lbl(("%+.1f" % ((float(r[1]) - float(r[2])) / 1e6)) if not prev.is_empty() else "-", 11, PENCIL, f))
	if float(y.get("fine", 0.0)) > 0.0: v.add_child(lbl("Year-end emissions fine %.1f MUSD is inside the operating cost." % (float(y.fine) / 1e6), 11, STAMP_RED, "sans"))
	for sn in y.get("strikeNotes", []): var sl := lbl(str(sn), 11, STAMP_RED, "mono_bold"); sl.name = "StrikeNote"; sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sl.custom_minimum_size = Vector2(200, 0); v.add_child(sl)
	# the three reviewers: name, score, one note
	var rg := GridContainer.new(); rg.name = "MemoScores"; rg.columns = 3; rg.add_theme_constant_override("h_separation", 12); rg.add_theme_constant_override("v_separation", 3); v.add_child(rg)
	var lines := [
		["VICTOR (finance)", int(y.victor), str(y.get("victorNote", "Operating margin %s." % _m(float(y.get("opMarginUSD", y.margin)))))],
		["NOOR (safety, environment)", int(y.noor), "%d critical alarm%s. Emissions at %.0f%% of the cap.%s" % [int(y.criticals), "" if int(y.criticals) == 1 else "s", float(y.emRatio) * 100.0, "  The regulator issued %d strike%s." % [int(y.strike), "" if int(y.strike) == 1 else "s"] if int(y.strike) > 0 else ""]],
		["MARA (operations)", int(y.mara), str(y.get("maraNote", "Energy at %.0f%% of design." % (float(y.effRatio) * 100.0)))],
	]
	for r in lines:
		var sc := int(r[1]); var col := OKGREEN if sc >= 80 else (AMBER_INK if sc >= 50 else STAMP_RED)
		rg.add_child(lbl(str(r[0]), 11, EqTheme.INK, "mono_bold")); rg.add_child(lbl("%d/100" % sc, 12, col, "mono_bold"))
		var t := lbl(str(r[2]), 11, PENCIL, "sans"); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size = Vector2(160, 0); rg.add_child(t)
	if str(y.get("revenueNote", "")) != "":
		var rn := lbl(str(y.revenueNote), 11, PENCIL, "sans"); rn.name = "RevenueNote"; rn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(rn)
	if str(y.get("cardNote", "")) != "":
		var cnl := lbl(str(y.cardNote).replace("LAST YEAR'S CARD", "This year's card"), 11, EqTheme.INK, "sans"); cnl.name = "CardNote"; cnl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cnl.custom_minimum_size = Vector2(200, 0); v.add_child(cnl)   # bug 187: the card priced is the one answered at the start of the year under review (year 1 had no last year)
	if str(y.get("outlookNote", "")) != "":
		var on := lbl(str(y.outlookNote), 12, EqTheme.INK, "sans"); on.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(on)
	if str(y.get("capNote", "")) != "":
		var cn := lbl(str(y.capNote), 12, AMBER_INK, "sans"); cn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(cn)
	return _paper(v, Color("#FBF8EC"))

## The last annual review (year 5 when the career ran its course) is shown BEFORE the end card. Returns true when it opened (the shell then waits); CONTINUE opens the printout.
static func review_first(app) -> bool:
	if app == null or app.b == null or str(app.b.g.get("level", "")) != "CAREER": return false
	var lv = app.b.q("levelView")
	if not (lv is Dictionary): return false
	var ys: Array = (lv as Dictionary).get("review", [])
	if ys.is_empty(): return false
	var old = app.get_meta("career_review_host") if app.has_meta("career_review_host") else null
	if old != null and is_instance_valid(old) and (old as Node).is_inside_tree(): return true   # already up
	var y: Dictionary = ys[ys.size() - 1]
	var tmp := CareerBoard.new()
	var vh: float = app.get_viewport().get_visible_rect().size.y
	var d: Dictionary = app.dialog("career_review", 760.0, minf(vh - 48.0, 780.0), EqTheme.PEN_GREEN, 0.6)   # bug 184: a fixed height inside the window; the memo scrolls, Continue stays in view
	var host: Control = d.host; var vb: VBoxContainer = d.vb
	app.end_ui = host; app.set_meta("career_review_host", host)
	var ed := str((lv as Dictionary).get("dashboard", {}).get("ending", ""))
	var title := "YEAR %d REVIEW · THE LAST ONE BEFORE THE RESULT" % int(y.year) if ed == "chief" or ed == "steady" else "LAST ANNUAL REVIEW · YEAR %d" % int(y.year)
	var sc := ScrollContainer.new(); sc.name = "ReviewScroll"; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.custom_minimum_size = Vector2(0, minf(320.0, vh * 0.4)); vb.add_child(sc)
	var memo := tmp._memo(y, title, ys[ys.size() - 2] if ys.size() > 1 else {}); memo.name = "Year5Review"; memo.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(memo)
	var go := EqTheme.key_button("Continue to the result", true, 16); go.name = "ReviewContinue"
	go.pressed.connect(func(): host.queue_free(); app.end_ui = null; Printout.open(app))
	vb.add_child(go); go.grab_focus.call_deferred()
	return true

# ---- widgets ------------------------------------------------------------------------------------------------------------------------------
class Cal extends Control:
	var view := {}
	var plain := false   ## the calm desk: twelve letters, the month in hand filled, what is due as dots under it
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_PASS
	func _base() -> int: var d: Dictionary = view.get("dashboard", {}); return mini(int((int(d.get("monthNow", int(d.get("month", 0)) + 1)) - 1) / 12), 4) * 12
	func _draw_plain() -> void:
		var d: Dictionary = view.get("dashboard", {}); var m := int(d.get("monthNow", int(d.get("month", 0)) + 1)) - 1; var base := _base()
		var w := size.x / 12.0; var f := EqTheme.font("semi"); var fs := 18; var ink := Color("#3A3328")
		for i in 12:
			var mo := base + i; var r := Rect2(i * w + 2, 2, w - 4, 34)
			if mo == m: draw_style_box(HoloTheme.box(ink, ink, 0, 5, 0), r)
			else: draw_style_box(HoloTheme.box(Color(1, 1, 1, 0.28 if mo > m else 0.0), Color(0, 0, 0, 0), 0, 5, 0), r)
			EqTheme.ds(self, f, Vector2(r.position.x, 26), CareerBoard.MON[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color("#FFFBEE") if mo == m else Color(ink, 1.0 if mo > m else 0.55))
			var n := 0
			for c in view.get("calendar", []):
				var pc: Color = CareerBoard.PLANT_COL.get(str(c.plant), Color.BLACK)
				if int(c.turnaroundMonth) == mo: draw_rect(Rect2(r.position.x + 4 + n * 12, 41, 9, 9), pc); n += 1
				if int(c.inspectionDueMonth) == mo: draw_circle(Vector2(r.position.x + 9 + n * 12, 45), 4.5, pc); n += 1
	func _get_tooltip(_p: Vector2) -> String: return "Dot: an inspection is due. Square: a turnaround is booked. The colour is the plant's." if plain else ""
	func _draw() -> void:
		if plain: _draw_plain(); return
		var d: Dictionary = view.get("dashboard", {}); var m := int(d.get("monthNow", int(d.get("month", 0)) + 1)) - 1; var base := mini(int(m / 12), 4) * 12   # the strip follows the month in progress across every year turn
		var w := size.x / 12.0; var f := EqTheme.font("mono_bold"); var fs := EqTheme.fs(12)
		for i in 12:
			var mo := base + i; var r := Rect2(i * w + 1, 2, w - 2, 36)
			var col := Color("#E8DFC4") if mo >= m else Color("#CFC6AA")
			draw_rect(r, col); draw_rect(r, Color("#8A7352"), false, 1.0)
			if mo == m: draw_rect(r, Color("#C8323C"), false, 3.0)
			EqTheme.ds(self, f, Vector2(r.position.x + 3, r.position.y + 14), Ch9Board.fnum(mo + 1), HORIZONTAL_ALIGNMENT_LEFT, w, fs, Color("#1E2A2E"))
			EqTheme.ds(self, EqTheme.font("mono"), Vector2(r.position.x + 3, r.position.y + 29), CareerBoard.MON[i], HORIZONTAL_ALIGNMENT_LEFT, w, EqTheme.fs(10), Color("#6A6A60"))
			for c in view.get("calendar", []):
				var pc: Color = CareerBoard.PLANT_COL.get(str(c.plant), Color.BLACK)
				var k := ["nh3", "acid", "meoh", "etoh"].find(str(c.plant))
				if int(c.turnaroundMonth) == mo: draw_rect(Rect2(r.position.x + w - 14, r.position.y + 2 + k * 8, 10, 7), pc); EqTheme.ds(self, f, Vector2(r.position.x + w - 12, r.position.y + 9 + k * 8), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(8), Color.WHITE)
				if int(c.inspectionDueMonth) == mo: draw_circle(Vector2(r.position.x + w - 20, r.position.y + 6 + k * 8), 3.0, pc)
		var lg := "dot = inspection due   T = turnaround booked   (colours: ammonia blue, sulfuric acid orange, methanol green, ethanol purple)"
		var lf := EqTheme.font("sans")
		if GlassSkin.on() and not CbLayout.phone:   # interface pass (1219): one short key line; the plant colours are on every plant card
			EqTheme.ds(self, lf, Vector2(2, 54), "dot: inspection due     T: turnaround booked", HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(10), Color("#4A4A48"))
		elif lf.get_string_size(lg, HORIZONTAL_ALIGNMENT_LEFT, -1, EqTheme.fs(10)).x <= size.x: EqTheme.ds(self, lf, Vector2(2, 54), lg, HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(10), Color("#4A4A48"))
		else:   # pass 2: the narrower glass board: the legend on two lines (it was clipped at 660 px)
			EqTheme.ds(self, lf, Vector2(2, 54), "dot = inspection due   T = turnaround booked", HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(10), Color("#4A4A48"))
			EqTheme.ds(self, lf, Vector2(2, 74), "ammonia blue, sulfuric acid orange, methanol green, ethanol purple", HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(10), Color("#4A4A48"))

class Bar extends Control:
	var cap := ""
	var v := 0.0
	var limit := 0.0
	var high_good := true
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var f := EqTheme.font("mono_bold")
		EqTheme.ds(self, f, Vector2(0, 10), "%s %d%%" % [cap, int(round(v * 100.0))], HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(10), Color("#1E2A2E"))
		var r := Rect2(0, 14, size.x, 8); draw_rect(r, Color("#3A3020"))
		var bad := v < limit if high_good else v > limit
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), Color("#C8323C") if bad else Color("#2E8B57"))
		var lx := size.x * limit; draw_line(Vector2(lx, 12), Vector2(lx, 24), Color("#E0A020"), 2.0)

class Spark extends Control:
	var hist: Array = []
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	static func _mu(x: float) -> String:
		var r := int(round(x / 1e6)); return "%d" % (0 if r == 0 else r)   # never "-0"
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#FBF8EC")); draw_rect(Rect2(Vector2.ZERO, size), Color("#B8A888"), false, 1.0)
		if hist.size() < 2: EqTheme.ds(self, EqTheme.font("sans"), Vector2(6, 28), "Cash and margin history builds as the months pass.", HORIZONTAL_ALIGNMENT_LEFT, size.x, EqTheme.fs(11), Color("#6A6A60")); return
		var f := EqTheme.font("mono"); var fs := EqTheme.fs(9); var lw := 34.0; var top := 16.0   # axis labels live in side gutters and a title band: nothing is drawn over the lines
		for k in [["cashUSD", Color("#2D5DA8"), true], ["marginUSD", Color("#C8793C"), false]]:
			var lo := INF; var hi := -INF
			for h in hist: lo = minf(lo, float(h[k[0]])); hi = maxf(hi, float(h[k[0]]))
			if hi - lo < 1.0: hi = lo + 1.0
			var pts := PackedVector2Array(); var x0 := lw; var x1 := size.x - lw; var y0 := top; var y1 := size.y - 4.0
			for i in hist.size(): pts.append(Vector2(x0 + (x1 - x0) * i / float(hist.size() - 1), y1 - (y1 - y0) * (float(hist[i][k[0]]) - lo) / (hi - lo)))
			draw_polyline(pts, k[1], 1.8, true)
			var left: bool = k[2]
			var tx := 2.0 if left else size.x - lw + 2.0
			EqTheme.ds(self, f, Vector2(tx, y0 + 8.0), _mu(hi), HORIZONTAL_ALIGNMENT_LEFT, lw - 4.0, fs, k[1]); EqTheme.ds(self, f, Vector2(tx, y1), _mu(lo), HORIZONTAL_ALIGNMENT_LEFT, lw - 4.0, fs, k[1])
		EqTheme.ds(self, EqTheme.font("mono"), Vector2(lw, 11), "cash (blue, left axis)   operating margin per month (orange, right axis), MUSD", HORIZONTAL_ALIGNMENT_LEFT, size.x - 2.0 * lw, EqTheme.fs(10), Color("#4A4A48"))
