extends Node
## Part of `-- --title --check`: waits (outside the title scene, which is gone by then) for the mountain inn to be the
## current scene, and checks the new run is what the title started: night 1, the keeper picked, saved to the scratch file.

var _t := 0.0
var _train := Vector2(-1, 0)   ## the loading screen's train: where it was first seen, how far it has come


func _process(dt: float) -> void:
	_t += dt
	var cur := get_tree().current_scene
	for ls in GameState.get_children():   # the road's mountains once popped up behind the cabin in the live loading view
		var world := cur.get_node_or_null("World") as World if cur else null
		var road: Node3D = (world.road if world.road else world._road_in) if world else null
		if ls is LoadingScreen and ls._cam and road and road.visible:
			push_error("CHECK FAILED: the road shows in the loading screen's view")
			get_tree().quit(1)
			set_process(false)
			return
		if ls is LoadingScreen and ls._view and ls._view.train:
			_train.x = ls._view.train.train.u if _train.x < 0.0 else _train.x
			_train.y = maxf(_train.y, absf(ls._view.train.train.u - _train.x))
	if cur != null and cur.name == "MountainInn" and cur.is_built and not GameState.get_children().any(func(c): return c is LoadingScreen):   # built, and the loading screen gone
		var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
		var yard := cur.find_child("Yard_terrain*", true, false) as MeshInstance3D   # built over many frames under the loading screen: SnowLook once ran before the yard was in
		if _train.y < 5.0:
			push_error("CHECK FAILED: no train crossed the loading screen (it came %.1f m)" % _train.y)
			get_tree().quit(1)
		elif get_viewport().disable_3d:
			push_error("CHECK FAILED: the loading screen left the 3D view switched off")
			get_tree().quit(1)
		elif not (cur.get_node("World") as World).road.visible:
			push_error("CHECK FAILED: the road stayed hidden after the loading screen")
			get_tree().quit(1)
		elif yard == null or not yard.get_surface_override_material(0) is ShaderMaterial:
			push_error("CHECK FAILED: the yard came through the loading screen without its snow shader")
			get_tree().quit(1)
		elif int(GameState.g.night) != 1 or GameState.g.keeper != "m" or saved == null or saved.g.keeper != "m":
			push_error("CHECK FAILED: the new game came out as night %s, keeper %s, saved %s" % [GameState.g.night, GameState.g.keeper, saved])
			get_tree().quit(1)
		elif ["veg", "bowl", "cup", "blanket", "dough", "cookies", "treat", "crate", "food", "togo"].any(func(k): return not Hands.carried.has(k)):   # the title's backdrop inn leaves after this one registered them
			push_error("CHECK FAILED: carried things lost on the way in from the title (have %s): the basket and the quilt would never show in the hands" % Hands.carried.keys())
			get_tree().quit(1)
		else:
			print("CHECK OK: splash, title, New game (opening skipped) and into the mountain inn")
			if "--hitch-log" in OS.get_cmdline_user_args():   # tools/hitch_log.gd: the inn's first seconds after the loading screen
				print("loading: the screen is gone at %.1f s" % (Time.get_ticks_msec() / 1000.0))
				set_process(false)
				await get_tree().create_timer(20.0).timeout
			if "--perf-spots" in OS.get_cmdline_user_args():   # perf_walk.gd quits when it has its numbers
				set_process(false)
				return
			get_tree().quit(0)
	elif _t > 160.0:   # (at 4x: 40 s) the loading screen also waits for the road and the town (world.gd settled)
		push_error("CHECK FAILED: the title never got to the mountain inn")
		get_tree().quit(1)
