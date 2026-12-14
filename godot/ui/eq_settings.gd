class_name EqSettings
extends RefCounted
## EQUILIBRIUM's own preferences (user://eq_settings.cfg): Cute mode (UI.md "Cute mode", default on). The shell's CbSettings has no game hook, so the
## toggle lives in the pause menu and on the title. `EqSettings.cute` is read by the world and the critters. Smoke runs never touch the file
## (CbSettings.persist is false there). CB_CUTE=0|1 overrides it for one run without saving.
static var cute := true
static var home_lab := true    ## 0.12: the title, the chapter map and the briefing live in the private lab (look2/home.gd). Off: the classic screens. CB_HOME=0 forces off for one run.
static var primers_seen: Array = []   ## concept cards already shown on this save (PrimerCard); in memory only when settings do not persist (tests, smoke)
static var primers_read: Array = []   ## concept cards actually opened (a card page shown, or a basics row opened); an offered card not in here is "unread" in the Concepts list
static var path := "user://eq_settings.cfg"
static var _loaded := false

static func load_all() -> void:
	if _loaded: return
	_loaded = true
	if CbSettings.persist:
		var c := ConfigFile.new()
		if c.load(path) == OK:
			cute = bool(c.get_value("a", "cute", true)); home_lab = bool(c.get_value("a", "home_lab", true))
			primers_seen = Array(c.get_value("a", "primers", PackedStringArray()))
			primers_read = Array(c.get_value("a", "primers_read", PackedStringArray())) if c.has_section_key("a", "primers_read") else primers_seen.duplicate()   # a save from before the basics screen: every card it offered was shown
	var env := OS.get_environment("CB_CUTE")
	if env != "": cute = env != "0"
	if OS.get_environment("CB_HOME") == "0": home_lab = false

static func save_all() -> void:
	if not CbSettings.persist: return
	var c := ConfigFile.new()
	c.set_value("a", "cute", cute)
	c.set_value("a", "home_lab", home_lab)
	c.set_value("a", "primers", PackedStringArray(primers_seen))
	c.set_value("a", "primers_read", PackedStringArray(primers_read))
	BmSave.write_text(path, c.encode_to_text())   # atomic, with backups (addons/blackmetal)

## A concept card has been shown: it does not open by itself again on this save (the Concepts list still has it).
static func mark_primer(id: String) -> void:
	load_all()
	if primers_seen.has(id): return
	primers_seen.append(id); save_all()

## A concept card has been opened (shown on screen): it is read. An offered card that was only listed on a basics screen stays unread.
static func mark_primer_read(id: String) -> void:
	load_all()
	if primers_read.has(id): return
	primers_read.append(id); save_all()

## Flip Cute mode, persist it and tell the world (duck-typed: any world node with `cute` or `set_cute`).
static func set_cute(app: CbApp, on: bool) -> void:
	cute = on; save_all()
	var w = app.world if app != null else null
	if w != null:
		if w.has_method("set_cute"): w.call("set_cute", on)
		elif "cute" in w: w.set("cute", on)
