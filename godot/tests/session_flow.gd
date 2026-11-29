extends SceneTree
## Debug session (phone pass 2): a launch with --cb-session / --cb-level / --cb-unlock-all plays without touching the owner's save.
## The test runs the same code the Android debug build runs (EqDebugSession.begin with the intent's arguments) and checks every file the game writes is redirected.
## Run: godot --headless --path godot --script res://tests/session_flow.gd
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func _initialize() -> void:
	var p := EqDebugSession.parse(PackedStringArray(["--cb-level=L35", "--cb-unlock-all"]))
	check(bool(p.session) and p.level == "L35" and bool(p.unlock_all), "arguments parse (%s)" % str(p))
	check(not bool(EqDebugSession.parse(PackedStringArray(["--verbose"])).session), "no argument, no session")
	check(not EqDebugSession.begin(PackedStringArray(["--verbose"]), true) and not EqDebugSession.active, "a plain launch is not a session")
	var before_persist := CbSettings.persist
	var camp := WorksMap.Campaign.path; var career := CareerSave.path
	check(EqDebugSession.begin(PackedStringArray(["--cb-level=C", "--cb-unlock-all"]), true), "a session starts")
	check(EqDebugSession.active and EqDebugSession.level == "C", "session is active, level C")
	check(OS.get_environment("CB_LEVEL") == "C" and OS.get_environment("CB_NOAUTOSAVE") == "1" and OS.get_environment("CB_UNLOCK_ALL") == "1", "the desktop hooks are set (level, no autosave, unlock all)")
	check(before_persist and not CbSettings.persist, "settings are not written in a session")
	var d := EqDebugSession.dir
	check(d != "" and d.contains("cb_session"), "session folder %s" % d)
	for pth in [WorksMap.Campaign.path, EqSettings.path, CareerSave.path, CareerIncident.path]:
		check(str(pth).begins_with(d) and not str(pth).begins_with("user://"), "%s is under the session folder" % str(pth))
	check(camp.begins_with("user://") and career.begins_with("user://"), "(the owner's paths were the user:// ones)")
	# the Career's saving key (writes the engine slot) is refused; nothing appears in user://saves
	var app: CbApp = null
	check(not CareerSave.store(app), "CareerSave.store does nothing in a session")
	check(CareerSave.info().is_empty(), "the owner's Career file is not read (session folder is empty)")
	# a stale file in the folder is wiped by the next session
	var f := FileAccess.open(d.path_join("stale.txt"), FileAccess.WRITE); f.store_string("x"); f.close()
	EqDebugSession.begin(PackedStringArray(["--cb-session"]), true)
	check(not FileAccess.file_exists(d.path_join("stale.txt")), "a new session starts with an empty folder")
	# the one-shot launch file (what the phone uses): read, parsed, deleted
	var lf := EqDebugSession.file_path()
	var w := FileAccess.open(lf, FileAccess.WRITE); w.store_string("--cb-level=L35\n--cb-unlock-all\n"); w.close()
	check(EqDebugSession.begin(PackedStringArray(), true) and EqDebugSession.level == "L35" and EqDebugSession.unlock_all, "the launch file starts a session (level L35, unlock all)")
	check(not FileAccess.file_exists(lf), "the launch file is deleted once read (the next launch is a normal one)")
	check(not EqDebugSession.begin(PackedStringArray(), true), "no file and no argument: not a session")
	print("SESSION-FLOW checks=%d" % checks)
	print("SESSION-FLOW OK" if fails == 0 else "SESSION-FLOW FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
