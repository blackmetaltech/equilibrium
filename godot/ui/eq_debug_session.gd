class_name EqDebugSession
extends RefCounted
## Debug builds only (an Android debug APK, or any editor / debug run): a session that plays without touching the owner's save.
## Android has no environment variables and the launcher activity does not pass intent extras on, so the arguments come from a one-shot file in the app's own
## cache dir (the debug build is debuggable, so `run-as` can write it; the game deletes it when it reads it, so only the launch that follows is a session):
##   adb shell "run-as <package> sh -c 'printf \"--cb-level=L35\n--cb-unlock-all\n\" > cache/cb_session.args'"; then start the app (am start / tap the icon).
## On the desktop the same arguments work after the --:  godot --path godot -- --cb-level=L35 --cb-unlock-all
## Arguments:  --env=CB_NAME=value (any desktop CB_ switch, e.g. the phone-tier knobs CB_P_*)  --cb-session  --cb-level=<id> (L28, C for the Career, LIB_PROPYLENE)  --cb-unlock-all
## What a session does: sets the desktop hooks CB_LEVEL / CB_UNLOCK_ALL / CB_NOAUTOSAVE (no autosave, no Continue slot), stops the shell writing settings
## (CbSettings.persist off) and points the game's own files (campaign stars, Cute mode, Career resume, incident marker) at a folder under the app's CACHE dir,
## wiped at every session start. The owner's settings are still read. The engine's slot files in user://saves are never written: autosave is off and
## the Career's "go to the plant" key (which saves) is refused in a session.
## A release build ignores all of this (OS.is_debug_build() is false).
static var active := false
static var level := ""
static var unlock_all := false
static var dir := ""

static func file_path() -> String: return OS.get_cache_dir().path_join("cb_session.args")

## The one-shot launch file: one argument per line. Read, then deleted.
static func _read_file() -> PackedStringArray:
	var f := file_path()
	if not FileAccess.file_exists(f): return PackedStringArray()
	var h := FileAccess.open(f, FileAccess.READ)
	var lines := PackedStringArray()
	if h != null:
		for l in h.get_as_text().split("\n"): if l.strip_edges() != "": lines.append(l.strip_edges())
		h.close()
	DirAccess.remove_absolute(f)
	return lines

static func parse(args: PackedStringArray) -> Dictionary:
	var out := {"session": false, "level": "", "unlock_all": false, "env": {}}
	for a in args:
		if a == "--cb-session": out.session = true
		elif a == "--cb-unlock-all": out.session = true; out.unlock_all = true
		elif a.begins_with("--cb-level="): out.session = true; out.level = a.substr(11).strip_edges()
		elif a.begins_with("--env=CB_") and a.count("=") >= 2:   # --env=CB_P_SCALE=0.6: any CB_ switch of the desktop hooks (frame-rate experiments on the phone)
			var kv := a.substr(6).split("=", true, 1)
			out.session = true; (out.env as Dictionary)[kv[0]] = kv[1]
	return out

## Called from main.gd _init, before the shell reads any environment. `args` and `force_debug` are for tests.
static func begin(args: PackedStringArray = PackedStringArray(), force_debug := false) -> bool:
	if not (OS.is_debug_build() or force_debug): return false
	var p := parse(args if not args.is_empty() else OS.get_cmdline_args())
	if not bool(p.session) and args.is_empty(): p = parse(_read_file())
	if not bool(p.session): return false
	active = true; level = str(p.level); unlock_all = bool(p.unlock_all)
	dir = OS.get_cache_dir().path_join("cb_session")
	DirAccess.make_dir_recursive_absolute(dir)
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files(): d.remove(f)   # a new session starts clean (these files are ours, not the owner's)
	OS.set_environment("CB_NOAUTOSAVE", "1")
	if level != "":
		OS.set_environment("CB_AUTOSTART", "learner")
		OS.set_environment("CB_LEVEL", level)
	if unlock_all: OS.set_environment("CB_UNLOCK_ALL", "1")
	for k in (p.env as Dictionary): OS.set_environment(str(k), str(p.env[k]))
	CbSettings.persist = false
	WorksMap.Campaign.path = dir.path_join("eq_campaign.cfg")
	EqSettings.path = dir.path_join("eq_settings.cfg")
	EqOnboard.path = dir.path_join("eq_onboard.cfg")
	CareerSave.path = dir.path_join("eq_career_resume.json")
	CareerIncident.path = dir.path_join("eq_career_incident.json")
	print("[session] debug session: level=%s unlock_all=%s, files in %s (the save is not touched)" % [level, str(unlock_all), dir])
	return true
