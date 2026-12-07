extends Node
## Part of `-- --title --check`: waits (outside the title scene, which is gone by then) for the mountain inn to be the
## current scene, and checks the new run is what the title started: night 1, the keeper picked, saved to the scratch file.

var _t := 0.0


func _process(dt: float) -> void:
	_t += dt
	var cur := get_tree().current_scene
	if cur != null and cur.name == "MountainInn" and cur.is_built and not GameState.get_children().any(func(c): return c is LoadingScreen):   # built, and the loading screen gone
		var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
		if int(GameState.g.night) != 1 or GameState.g.keeper != "m" or saved == null or saved.g.keeper != "m":
			push_error("CHECK FAILED: the new game came out as night %s, keeper %s, saved %s" % [GameState.g.night, GameState.g.keeper, saved])
			get_tree().quit(1)
		else:
			print("CHECK OK: splash, title, New game (opening skipped) and into the mountain inn")
			get_tree().quit(0)
	elif _t > 60.0:
		push_error("CHECK FAILED: the title never got to the mountain inn")
		get_tree().quit(1)
