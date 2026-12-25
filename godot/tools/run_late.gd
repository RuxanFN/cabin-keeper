extends SceneTree
## Runs a tool that needs the game's autoloads (Sfx, GameState): they only exist once the tree has started, too late for a
## `--script` that names them itself. godot_console --headless --path godot --script tools/run_late.gd -- <tool.gd> [its arguments]


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://tools/" + a[0]).new().run(a.slice(1))
	quit()
