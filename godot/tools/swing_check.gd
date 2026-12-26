extends RefCounted
## The swings check on its own: `godot_console --headless --path godot --script tools/run_late.gd -- swing_check.gd`.
func run(_a: Array) -> void:
	var bad: String = load("res://scripts/check_swing.gd").new().run(Engine.get_main_loop())
	print("swings check " + ("ok" if bad == "" else "FAILED: " + bad))
