extends RefCounted
## The liquids check on its own: `godot_console --headless --path godot --script tools/run_late.gd -- liquid_check.gd`.
func run(_a: Array) -> void:
	var bad: String = load("res://scripts/check_liquids.gd").new().run()
	print("liquids check " + ("ok" if bad == "" else "FAILED: " + bad))
