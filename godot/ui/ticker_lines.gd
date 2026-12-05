class_name TickerLines
extends RefCounted
## The phone ticker holds one short whole sentence (at most 30 characters, bug 128); the coach sheet has the full radio line.
## The line comes from the kind of coach step, not from cutting the long text at a word.
const MAX := 30
const NOUN := {"hx": "exchanger", "comp": "compressor", "conv": "converter", "sep": "separator", "ilk": "interlock", "kp": "gain", "sn": "number", "t": "temperature", "x": "number"}

static func _words(id: String) -> String:
	var w := id.replace("_", " ")
	return str(NOUN.get(w, w))

## step: the coach step id ("" for other radio lines); kind: coach | why | info | warn | bad; text: the full line.
static func line(step: String, kind: String, text: String) -> String:
	var s := ""
	if kind == "bad" or kind == "warn": s = "!! Alarm. Tap to read it."
	elif kind == "why": s = "Tap to read the reason."
	elif kind == "coach" and step != "":
		if step == "commission": s = "Tap the Commission key."
		elif step == "why": s = "Ask Why? for the reason."
		elif step == "start_shift": s = "Start the shift."
		elif step.begins_with("place_"): s = "Place the %s." % _words(step.trim_prefix("place_"))
		elif step.begins_with("pipe_"): s = "Pipe the units up." if step == "pipe_up" else "Pipe it up."
		elif step.begins_with("call_"): s = "Make your call."
		elif step.begins_with("read_"): s = "Read the %s." % _words(step.trim_prefix("read_"))
		elif step.begins_with("set_"): s = "Set the %s." % _words(step.trim_prefix("set_"))
		else: s = "Tap here for the next step."
	else:
		var first := text.strip_edges().get_slice(". ", 0)
		s = first if first.ends_with(".") else first + "."
		if s.length() > MAX or text.strip_edges() == "": s = "Tap to read the note."
	return s if s.length() <= MAX else "Tap here for the next step."
