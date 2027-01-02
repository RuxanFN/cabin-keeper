extends Node
## Part of `-- --title --check`: waits (outside the title scene, which is gone by then) for the mountain inn to be the
## current scene, watches the opening's first line, skips the rest and checks it leaves the keeper on the platform, and that the new run is what the title started: night 1, the keeper picked, saved to the scratch file.

var _t := 0.0
var _landed := 0.0   ## s since the opening was over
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
		var why := _opening(cur, dt)
		if why == "wait" and _t < 480.0:
			return
		if why != "":
			push_error("CHECK FAILED: the opening: " + why)
			get_tree().quit(1)
			set_process(false)
			return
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
			print("CHECK OK: splash, title, New game, the train into town, out onto the platform, a map from the stand and the taxi up to the inn")
			if "--hitch-log" in OS.get_cmdline_user_args():   # tools/hitch_log.gd: the inn's first seconds after the loading screen
				print("loading: the screen is gone at %.1f s" % (Time.get_ticks_msec() / 1000.0))
				set_process(false)
				await get_tree().create_timer(20.0).timeout
				if "--drive" in OS.get_cmdline_user_args():   # then up by the inn, into the wagon and to town, everything loaded as a player has it (QA_HITCH_SECS ends it)
					var world := cur.get_node("World") as World
					Engine.time_scale = 1.0
					var on: Vector3 = world.road.tangent(world.road.path_s[0] + 9.0)   # where the road starts: at this speed the autopilot hits the driveway's bend
					world.car.global_transform = Transform3D(Basis.looking_at(on), world.road.park_start + Vector3.UP * 0.35)
					world.car.reset_physics_interpolation()
					world.player.global_position = world.car.global_position + world.car.global_basis * Vector3(-2.6, 0.3, 0)
					world.player.look_at_from_position(world.player.global_position, world.car.global_position + Vector3.UP * 0.3)
					await get_tree().create_timer(15.0).timeout
					print("drive: into the car at %.1f s" % (Time.get_ticks_msec() / 1000.0))
					world.args = PackedStringArray(["--road"])   # no checks on the way
					world._start_autopilot()
					return
			if "--perf-spots" in OS.get_cmdline_user_args():   # perf_walk.gd quits when it has its numbers
				set_process(false)
				return
			get_tree().quit(0)
	elif _t > 480.0:   # (at 4x: 2 min, for a PC with other games running) the loading screen also waits for the road and the town (world.gd settled)
		push_error("CHECK FAILED: the title never got to the mountain inn")
		get_tree().quit(1)

## The train into town (arrival.gd): "" when it did all it should, "wait" while it is still at it, else what is wrong.
func _opening(inn: Node, dt: float) -> String:
	var a := inn.get_node_or_null("Arrival") as Arrival
	if a == null:
		return "a new game did not start on the train"
	if not a.done:
		if a.t > Arrival.LETTER[0][0] + 1.0:
			if a.sub.who.text != "Grandma Ada" or a.sub.line.text == "" or not Arrival.LETTER[0][1].begins_with(a.sub.line.text):
				return "the first line reads '%s: %s'" % [a.sub.who.text, a.sub.line.text]
			if not GameState.ui_open or a.player.visible:
				return "the player has the controls during it"
			var up := a.sky.check()
			if up != "":
				return up
			for e: Node3D in a.body.person.elbows:   # still in their seat, from the last view
				var x: float = (a._coach.global_transform.affine_inverse() * e.global_position).x + 0.08   # and half a sleeve
				if x > 1.05:
					return "the keeper's elbow is in the train's wall, %.2f m out from the aisle" % x
			a.skip()
		return "wait"
	_landed += dt
	if _landed < 2.0:   # long enough to fall through a platform that is not there
		return "wait"
	var at: Vector3 = a._station.affine_inverse() * a.player.global_position
	if a.train.cars.size() != 1 + ValleyTrain.COACHES or a.train.cars.any(func(c): return (c.node as Node).find_children("*Glass", "MeshInstance3D", true, false).is_empty()):
		return "a vehicle of the train has no windows to see through"
	for i in Arrival.LETTER.size():   # every line of it has the time to be written out, and to be read
		var next: float = Arrival.LETTER[i + 1][0] if i + 1 < Arrival.LETTER.size() else a.ends()
		if float(Arrival.LETTER[i][0]) + TalkType.secs(Arrival.LETTER[i][1], Arrival.CPS) + 0.6 > next:
			return "no time to read '%s'" % Arrival.LETTER[i][1]
	var off := a._riders.filter(func(q): return q.g != null and q.s > 0.3)
	if off.size() < 4:
		return "only %d of the others aboard are getting off" % off.size()
	for p: Vector3 in Arrival.TO_TOWN.slice(2):   # and there is ground to walk on, all the way into town
		if absf(a._floor(p) - p.y) < 0.0001 or absf(a._floor(p) - p.y) > 1.0:
			return "no ground under the others' way into town at %s" % p
	if absf(at.y - Station.DECK) > 0.1 or at.distance_to(Arrival.WAY[-1]) > 0.5:
		return "it left the keeper at %s on the station, not on its platform" % at
	if GameState.ui_open or GameState.arriving or not a.player.cam.current or not a.player.can_process():
		return "the controls did not come back after it"
	var map := inn.find_child("TouristMap", true, false) as TouristMap
	map.open_map()
	if map.open or GameState.g.hasMap:
		return "a new keeper has the town map before they took one"
	var stand := (get_tree().get_first_node_in_group("station") as Node3D).get_node("MapStand")
	(stand.get_child(-1) as Usable).interact(a.player)
	if not map.open or not GameState.g.hasMap:
		return "the stand on the platform gave no map"
	map.close()
	var taxi: Taxi = get_tree().get_first_node_in_group("taxi")
	var bad := taxi.check_ride() if taxi else "it is not there"
	return "" if bad == "" else "the taxi: " + bad
