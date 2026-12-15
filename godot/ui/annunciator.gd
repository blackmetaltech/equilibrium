class_name Annunciator
extends Control
## The annunciator (UI.md 4): 4-8 backlit windows with engraved caps legends, two rows. off = dark glass, normal = dark glass with a green-tinted legend (healthy), GOAL lit teal when met,
## high = amber flashing until acknowledged then steady, critical = red (klaxon cue on arrival). ISA-18.2 sequence: flash -> ack steady -> clear.
## K, pad A or a tap acknowledges. Windows come from `set_windows([{key, legend, state}])` (the engine's levelInfo.annunciators).
signal acked(key: String)
var app: CbApp
var wins: Array = []        ## {key, legend, state, acked, rect}
var demo := false
var sentence := false    ## the new look: no row of caps chips. Only the lit conditions (and one goal stamp) are written, in sentence case; the windows stay the same data
var max_windows := 8     ## phone: 4
var _t := 0.0
const FLASH_HZ := 2.0
const SQ := 0.8   ## a one-word legend is squeezed to this much of its width before it wraps (EqTheme.ds squeezes to 78 % at most)

func _init() -> void:
	EqStrings.load_strings()
	mouse_filter = Control.MOUSE_FILTER_STOP; focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(160, 60)
	set_demo()

func set_demo() -> void:
	demo = true
	wins = []
	for i in 4: wins.append({"key": "demo%d" % i, "legend": EqStrings.T("ANN_DEMO_%d" % (i + 1)), "state": "off", "acked": true})
	queue_redraw()

## Replace the windows. Keeps the ack state of a key whose alarm is still on; a new High/Critical arrives unacknowledged.
func set_windows(list: Array) -> void:
	if list.is_empty():
		if not demo: set_demo()
	else:
		demo = false
		var old := {}
		for w in wins: old[w.key] = w
		var nw: Array = []
		var alarmed := false
		var keep: Array = list.slice(0, max_windows)
		if list.size() > max_windows:   # phone pass 3: the goal window is never cut by the window cap (L02 has five windows, the phone kept four: "Goal not met yet" stayed under "Run complete")
			var goal_i := -1
			for i in list.size(): if str(list[i].get("key", "")) == "goal": goal_i = i
			if goal_i >= max_windows: keep = list.slice(0, max_windows - 1); keep.append(list[goal_i])
		for a in keep:
			var key := str(a.get("key", "")); var st := str(a.get("state", "off"))
			if a.has("lit") and not bool(a.lit) and (st == "high" or st == "critical"): st = "normal"   # the engine says this window is not lit: it never draws lit
			var prev: Dictionary = old.get(key, {})
			var ack := true
			if st == "high" or st == "critical":
				var ps := str(prev.get("state", "off"))
				var was := ps == "high" or ps == "critical"
				ack = was and bool(prev.get("acked", false)) and not (ps == "high" and st == "critical")
				if not ack and st == "critical": alarmed = true
			nw.append({"key": key, "legend": str(a.get("legend", "")), "state": st, "acked": ack})
		wins = nw
		if alarmed and app != null: app.sfx("alarm")
	queue_redraw()

func window_count() -> int: return wins.size()
func unacked() -> int:
	var n := 0
	for w in wins: if (w.state == "high" or w.state == "critical") and not w.acked: n += 1
	return n

## Acknowledge one window (or all when key is ""). Returns how many were acknowledged.
func ack(key := "") -> int:
	var n := 0
	for w in wins:
		if (key == "" or w.key == key) and (w.state == "high" or w.state == "critical") and not w.acked: w.acked = true; n += 1
	if n > 0:
		acked.emit(key); queue_redraw()
		if app != null: app.sfx("click")
	return n

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_t += dt
	if unacked() > 0 and not CbSettings.reduced_motion: queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if EqGesture.emulated(e): return   # the finger itself is read below; with its mouse copy too, a tap on one window acknowledged it and then all the others
	var p := Vector2.ZERO; var hit := false
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: p = e.position; hit = true
	elif e is InputEventScreenTouch and e.pressed: p = e.position; hit = true
	if not hit: return
	for w in wins:
		if (w.get("rect", Rect2()) as Rect2).has_point(p):
			if ack(str(w.key)) == 0: ack("")   # a tap on a quiet window acknowledges the rest
			accept_event(); return
	if ack("") > 0: accept_event()

func handle_key(e: InputEventKey) -> bool:
	if e.pressed and not e.echo and e.keycode == KEY_K: ack(""); return true
	return false

func _layout() -> void:
	var n := wins.size()
	var cols := maxi(2, int(ceil(n / 2.0)))
	var gap := 4.0
	var w := (size.x - gap * (cols - 1)) / cols
	var h := (size.y - gap) / 2.0
	for i in n:
		var cx := i % cols; var cy := i / cols
		wins[i]["rect"] = Rect2(cx * (w + gap), cy * (h + gap), w, h)

## KEEP: words that stay as written (formulas with digits stay by the digit rule; single letters stay). MAP: a short caps word that reads better in full.
const KEEP := ["CO", "IAE", "CW", "LOC", "BEP", "PV", "SP", "GJ", "PID"]
const MAP := {"HI": "high", "HH": "very high", "LO": "low", "T": "temp", "PCT": "percent", "AR": "Ar", "CU": "Cu", "CS": "Cs", "KP": "Kp", "CONV": "conversion", "CAT": "catalyst", "EXCH": "exchanger", "COMP": "compressor"}

## "NH3 OFF SPEC" -> "NH3 off spec", "BED T HI" -> "Bed temp high": the caps legends read as a sentence.
static func sentence_case(legend: String) -> String:
	var out: Array = []
	for tok in legend.split(" ", false):
		var t := str(tok)
		var has_digit := false
		for i in t.length(): if t[i] >= "0" and t[i] <= "9": has_digit = true
		if MAP.has(t): out.append(MAP[t])
		elif has_digit or t.length() == 1 or t in KEEP or t != t.to_upper(): out.append(t)
		else: out.append(t.to_lower())
	var s := " ".join(out)
	if s != "" and (s[0] < "A" or s[0] > "Z") and (s[0] < "0" or s[0] > "9"): s = s[0].to_upper() + s.substr(1)
	return s

## Conditions lit right now (high or critical), in window order.
func lit_windows() -> Array:
	var r: Array = []
	for w in wins: if w.state == "high" or w.state == "critical": r.append(w)
	return r

func goal_met() -> bool:
	for w in wins: if str(w.key) == "goal" and w.state == "normal": return true
	return false

## Every condition and its state in words, for the tooltip: the dark ones are reachable here, not drawn as dark chips.
func conditions_text() -> String:
	var lines: Array = []
	for w in wins:
		var st := "lit (alarm)" if w.state == "critical" else ("lit" if w.state == "high" else ("met" if str(w.key) == "goal" and w.state == "normal" else "quiet"))
		lines.append("%s: %s" % [sentence_case(str(w.legend)), st])
	return "\n".join(lines)

func _draw_sentence() -> void:
	var f := EqStrings.font("body"); var fsz := EqTheme.fs(EqTheme.BAR_PX)
	var flash := int(floor(_t * FLASH_HZ * 2.0)) % 2 == 0 or CbSettings.reduced_motion
	var row_h := float(fsz) + 8.0
	var rows := maxi(1, int(floor(size.y / row_h)))
	var lit := lit_windows()
	for w in wins: w["rect"] = Rect2()
	var alarm_rows := rows - 1   # the last row is the goal stamp
	var shown := mini(lit.size(), alarm_rows if lit.size() <= alarm_rows else alarm_rows - 1)
	var y := 0.0
	for i in shown:
		var w: Dictionary = lit[i]
		var crit: bool = w.state == "critical"
		var on: bool = w.acked or flash
		var col: Color = EqTheme.RED if crit else EqTheme.AMBER
		w["rect"] = Rect2(0, y, size.x, row_h)
		draw_circle(Vector2(10, y + row_h * 0.5), 6.0, col if on else Color(col, 0.3))
		EqTheme.ds(self, f, Vector2(26, y + row_h * 0.5 + fsz * 0.35), sentence_case(str(w.legend)), HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, fsz, EqTheme.TEXT)
		y += row_h
	if lit.size() > shown:
		EqTheme.ds(self, f, Vector2(26, y + row_h * 0.5 + fsz * 0.35), "and %d more lit" % (lit.size() - shown), HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, fsz, EqTheme.TEXT)
		y += row_h
	if lit.is_empty():
		EqTheme.ds(self, f, Vector2(26, y + row_h * 0.5 + fsz * 0.35), "Nothing is alarming.", HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, fsz, EqTheme.BAR_DIM)
		y += row_h
	var gy := maxf(y, (rows - 1) * row_h)
	var met := goal_met()
	var gc: Color = EqTheme.TEAL
	if met:
		draw_circle(Vector2(10, gy + row_h * 0.5), 6.0, gc)
		EqTheme.ds(self, EqStrings.font("cap"), Vector2(26, gy + row_h * 0.5 + fsz * 0.35), "Goal met", HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, fsz, gc)
	else:
		draw_arc(Vector2(10, gy + row_h * 0.5), 5.0, 0, TAU, 20, Color("#7C8F8A"), 1.5)
		EqTheme.ds(self, f, Vector2(26, gy + row_h * 0.5 + fsz * 0.35), "Goal not met yet", HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, fsz, EqTheme.BAR_DIM)

func _draw() -> void:
	if sentence and not demo:
		tooltip_text = conditions_text()
		_draw_sentence(); return
	tooltip_text = ""
	_layout()
	var f := EqStrings.font("cap"); var fsz := EqTheme.fs(EqTheme.BAR_PX)
	var flash := int(floor(_t * FLASH_HZ * 2.0)) % 2 == 0 or CbSettings.reduced_motion
	for w in wins:
		var r: Rect2 = w.rect
		var st: String = w.state
		var lit: Color = Color("#2A3532")
		var back: Color = EqTheme.LAMP_OFF
		var txt := Color("#52625E")
		var glow := 0.0
		match st:
			"normal":   # a healthy condition is DARK glass on a real panel; only the GOAL window lights (teal) when the job is done
				if str(w.get("key", "")) == "goal": lit = EqTheme.TEAL; back = EqTheme.TEAL; txt = Color("#08201D"); glow = 0.3
				else: back = Color("#121A18"); txt = Color("#46544F")   # a healthy window is dark glass with a dim legend: never green
			"high":
				var on: bool = w.acked or flash
				lit = EqTheme.AMBER; back = EqTheme.AMBER if on else Color("#4A3A0C"); txt = Color("#2A1D00") if on else Color("#8A6F1E"); glow = 0.28 if on else 0.0
			"critical":
				var on2: bool = w.acked or flash
				lit = EqTheme.RED; back = EqTheme.RED if on2 else Color("#4A1A1E"); txt = Color("#FFF1F1") if on2 else Color("#9A4A52"); glow = 0.3 if on2 else 0.0
		if demo: back = EqTheme.LAMP_OFF; txt = Color("#52625E"); glow = 0.0
		draw_rect(r.grow(1.5), Color("#0B1413"))          # bezel
		draw_rect(r, back)
		if st != "off" and not demo:
			draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 2.0)), Color(1, 1, 1, 0.22))   # glass highlight
			if glow > 0.0: draw_rect(r.grow(2.5), Color(lit, glow), false, 2.0)
		else:
			draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 1.0)), Color(1, 1, 1, 0.06))
		# window frame cross-bar (the lens divider of a real window)
		draw_rect(r, Color(0, 0, 0, 0.55), false, 1.0)
		var legend := str(w.legend)
		var avail := r.size.x - 6.0
		var tw := f.get_string_size(legend, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		if tw <= avail or (legend.find(" ") < 0 and tw * SQ <= avail):   # one line (a one-word legend squeezes a little before it breaks)
			EqTheme.ds(self, f, Vector2(r.position.x + 3.0, r.position.y + r.size.y * 0.5 + fsz * 0.35), legend, HORIZONTAL_ALIGNMENT_CENTER, avail, fsz, txt)
		else:
			var l1 := ""; var l2 := ""
			for pt in legend.split(" "):
				if f.get_string_size((l1 + " " + pt).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x <= avail and l2 == "": l1 = (l1 + " " + pt).strip_edges()
				else: l2 = (l2 + " " + pt).strip_edges()
			var cy := r.position.y + r.size.y * 0.5
			EqTheme.ds(self, f, Vector2(r.position.x + 3.0, cy - 2.0), l1, HORIZONTAL_ALIGNMENT_CENTER, avail, fsz, txt)
			EqTheme.ds(self, f, Vector2(r.position.x + 3.0, cy + fsz * 0.95), l2, HORIZONTAL_ALIGNMENT_CENTER, avail, fsz, txt)
