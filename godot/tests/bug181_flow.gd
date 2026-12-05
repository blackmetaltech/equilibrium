extends SceneTree
## Bug 181 (hand play 8, log): the L00 diagram's Q/K line used "%.0e", which Godot cannot format ("unsupported format character", 38 times from _draw).
## Run: godot --headless --path godot --script res://tests/bug181_flow.gd     Prints BUG181-FLOW OK / FAILED n.
var fails := 0
var checks := 0
func check(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; print("FAIL: ", msg)

func _initialize() -> void:
	var t := HoloDiagram.qk_text(0.00042)
	check(t == "Q/K 4e-4", "tiny Q/K prints in scientific form (%s)" % t)
	t = HoloDiagram.qk_text(0.0000096)
	check(t == "Q/K 1e-5", "the mantissa rounding up carries into the exponent (%s)" % t)
	check(HoloDiagram.qk_text(0.0) == "Q/K 0", "zero Q/K prints 0")
	check(HoloDiagram.qk_text(1.5) == "Q/K 1.50", "ordinary Q/K prints two decimals (%s)" % HoloDiagram.qk_text(1.5))
	print("BUG181-FLOW checks=%d" % checks)
	print("BUG181-FLOW OK" if fails == 0 else "BUG181-FLOW FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
