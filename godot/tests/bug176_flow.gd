extends SceneTree
## Bug 176 (hand play 7): wording of the locked call-it note under the notebook's answer line.
## Run: godot --headless --path godot --script res://tests/bug176_flow.gd     Prints BUG176-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func _initialize() -> void:
	var ci := {"value": 12.3, "unit": "MW", "ok": true, "truth": 12.1, "tol": "within ±5 %"}
	var t: String = Notebook.call_note(ci)
	check(t.begins_with("predicted"), "the note starts with the player's call: " + t)
	check(t.contains("graded within ±5 %"), "the tolerance says it grades the call, not a bare 'within': " + t)
	check(not t.contains("· within"), "no bare '· within' after the number: " + t)
	check(t.contains("actual 12.1"), "the engine value is on the line: " + t)
	var u: String = Notebook.call_note({"value": 8.2, "unit": "", "ok": false, "tol": "exactly"})
	check(u.contains("graded exactly"), "an exact call reads 'graded exactly': " + u)
	print("BUG176-FLOW checks=%d" % checks)
	print("BUG176-FLOW OK" if fails == 0 else "BUG176-FLOW FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
