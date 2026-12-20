class_name CheckTownHome
## Town homes (town_home.gd), part of `-- --inn --check`: house 12, where Hazel and June live. Who is in the front room by
## the hour, the front door for someone going out and coming home, bedtime's lamp and upstairs window, and nobody
## appearing in a room the keeper can see into.

const HOUSE := "house12"


static func run(life: TownLife, player: Node3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var was := player.get_viewport().get_camera_3d()
	player.cam.make_current()   # "looking" is the current camera's frustum
	life.crowd.enable(false)
	var why = await _run(life, player)   # untyped: a script error inside returns null
	NightClock.hold = -1.0
	life.crowd.enable(true)
	player.global_position = at
	player.rotation.y = yaw
	if is_instance_valid(was):
		was.make_current()
	return why if why is String else "town home: the check stopped on a script error"


## Physics frames until `done` or `secs` game seconds pass (--check runs at time_scale 4). False on time out.
static func _until(player: Node3D, secs: float, done: Callable) -> bool:
	for _k in int(secs * Engine.physics_ticks_per_second / Engine.time_scale):
		if done.call():
			return true
		await player.get_tree().physics_frame
	return done.call()


## The keeper `off` m out in front of the house, facing it or away.
static func _stand(life: TownLife, player: Node3D, off: float, facing: bool) -> void:
	var xf: Transform3D = life.homes.rooms[HOUSE].xf
	var front := (life.global_basis * xf.basis.z).normalized()
	player.global_position = life.to_global(xf.origin) + front * off + Vector3(0, 0.3, 0)
	var dir := front if facing else -front
	player.rotation.y = atan2(dir.x, dir.z)


static func _inside(life: TownLife) -> Array:
	var out: Array = life.homes.inside.keys()
	out.sort()
	return out


static func _seated(life: TownLife, key: String, hold: String) -> bool:
	var st: Dictionary = life.homes.inside.get(key, {})
	return not st.is_empty() and st.todo[0][0] == "sit" and st.sit_k >= 1.0 and st.idle.hold == hold


static func _run(life: TownLife, player: Node3D):
	if life.homes == null or not life.homes.rooms.has(HOUSE):
		return "town home: no room in %s" % HOUSE
	var homes: TownHome = life.homes
	var room: Dictionary = homes.rooms[HOUSE]
	var door: Node3D = room.door
	if door == null or room.inner == null:
		return "town home: %s has no HomeDoor or HomeInner (rebuild the town)" % HOUSE
	var hazel: Dictionary = life._folk.hazel
	var june: Dictionary = life._folk.cafe_clerk

	# 8 AM, the keeper watching the window from the street: nobody appears in it; turned away, Hazel is by the fire
	NightClock.hold = 29.0
	_stand(life, player, 90.0, false)
	await _until(player, 2.0, func(): return homes.inside.is_empty() and not life.bodies.has("hazel"))
	NightClock.hold = 8.0
	_stand(life, player, 14.0, true)
	await _until(player, 1.5, func(): return false)
	if not homes.inside.is_empty():
		return "town home: %s appeared in the room while the keeper looked in" % _inside(life)
	_stand(life, player, 14.0, false)
	if not await _until(player, 3.0, func(): return _seated(life, "hazel", "knit")):
		return "town home: at 8 AM Hazel isn't knitting by the fire (inside: %s)" % [_inside(life)]
	if _inside(life) != ["hazel"]:
		return "town home: at 8 AM the room has %s, want Hazel alone (June is at the cafe)" % [_inside(life)]
	if not homes.lamp_on(HOUSE):
		return "town home: someone home and the lamp is out"
	var b: Guest = homes.inside.hazel.body
	var rel: Vector3 = room.xf.affine_inverse() * b.position
	if absf(rel.x) > 3.7 or rel.z > -0.4 or rel.z < -3.5:
		return "town home: Hazel is not in the front room (%s)" % rel
	var q := PhysicsRayQueryParameters3D.create(life.to_global(room.xf * Vector3(0, 1.0, 1.5)), life.to_global(room.xf * Vector3(0, 1.0, -1.0)))
	if life.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return "town home: nothing stops the keeper walking in at the front door"

	# she goes out at 9 AM: the door opens, she steps out, it shuts
	_stand(life, player, 14.0, true)
	NightClock.hold = 9.02
	var widest := [0.0]
	var went := await _until(player, 20.0, func():
		widest[0] = maxf(widest[0], door.rotation.y)
		return life.bodies.has("hazel") and not homes.inside.has("hazel"))
	if not went:
		return "town home: Hazel never came out at 9 AM (%s)" % [homes.inside.get("hazel", {}).get("todo", "gone")]
	if widest[0] < 1.2:
		return "town home: she came out through a door open %.2f rad" % widest[0]
	rel = room.xf.affine_inverse() * (life.bodies.hazel as Guest).position
	if rel.z < 0.3:
		return "town home: Hazel handed back to the street while still indoors (%s)" % rel
	if not await _until(player, 15.0, func(): return absf(door.rotation.y) < 0.05):
		return "town home: the door stayed open after she left"
	life._free("hazel", "checked")

	# June walks home from the cafe: the door opens for her, it shuts behind her, she sits down with a cup
	var wh := life.walk_hours("cafe_clerk", "home_house12")
	NightClock.hold = 24.0 + wh * 0.985
	_stand(life, player, 90.0, false)
	await _until(player, 2.0, func(): return homes.inside.is_empty() and not life.bodies.has("cafe_clerk"))
	_stand(life, player, 50.0, false)
	if not await _until(player, 3.0, func(): return life.bodies.has("cafe_clerk")):
		return "town home: no June walking home"
	_stand(life, player, 14.0, true)
	NightClock.hold = 24.0 + wh + 0.01
	widest = [0.0]
	var sat := await _until(player, 90.0, func():
		widest[0] = maxf(widest[0], door.rotation.y)
		return _seated(life, "cafe_clerk", "mug"))
	if not sat:
		return "town home: June never sat down (%s, %s)" % [homes.inside.get("cafe_clerk", {}).get("todo", "not inside"), life._st.get("cafe_clerk", {})]
	if widest[0] < 1.2:
		return "town home: June came in through a door open %.2f rad" % widest[0]
	if not await _until(player, 15.0, func(): return absf(door.rotation.y) < 0.05):
		return "town home: the door stayed open behind June"

	# bedtime: both go by the inner door, the lamp goes out, an upstairs window glows a while, then the house is dark
	NightClock.hold = 28.5
	if not await _until(player, 40.0, func(): return homes.inside.is_empty()):
		return "town home: still up after bedtime: %s" % [_inside(life)]
	await _until(player, 1.0, func(): return false)
	if homes.lamp_on(HOUSE):
		return "town home: the lamp is still lit after bedtime"
	if not homes.upstairs_lit(HOUSE):
		return "town home: no upstairs window after bedtime"
	NightClock.hold = 29.0
	await _until(player, 1.0, func(): return false)
	if homes.upstairs_lit(HOUSE):
		return "town home: the upstairs window never goes dark"
	for f in [hazel, june]:
		if life.bodies.has(f.key):
			return "town home: %s has a body in bed" % f.name

	# far off, no bodies and no lamp
	NightClock.hold = 8.0
	_stand(life, player, 90.0, false)
	if not await _until(player, 3.0, func(): return homes.inside.is_empty() and not homes.lamp_on(HOUSE)):
		return "town home: the room keeps its people with the keeper 90 m off"
	print("town home: house 12 in, out, lamp and bed; June walks %.1f h" % wh)
	return ""
