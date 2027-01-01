class_name RoadTraffic
extends Node3D
## Oncoming cars on the mountain road (Kevin's pick, 2026-12-10: the road felt empty): a different one to three each day (DriveSeed),
## coming down from the town in their own lane while the keeper drives up. Each fades in round a bend well ahead, keeps right
## (hugging the edge as the keeper nears), and, by night, flashes its headlights in greeting as it passes; by day it gives a little
## double toot. It slows for bends and stops for the keeper's car or the keeper on foot if they block its lane, toots once
## if kept waiting, and goes on when the way is clear: nothing is ever hit. Honk at one and it toots back.
## Model: one of the four other-people's cars (scenes/car.tscn, npc_car_model.gd, build_npc_cars.py), its paint varied per car; car.gd's street driving is not used.

const CAR := preload("res://scenes/car.tscn")
const CarModel := preload("res://scripts/npc_car_model.gd")
const ROADSIDE := preload("res://assets/models/roadside.glb")   ## the plow's blade and beacon (build_roadside.py)
const PLOW_HALF := 1.2        ## half the plow blade's width (wider than the wagon)
const PAINTS := [Color("9B3A2E"), Color("2F5E4E"), Color("3B4F72"), Color("C9A24A"), Color("6E4A6A"), Color("D8D2C4"), Color("4A4E55")]
const LANE := -1.6           ## its lane's middle, right of the keeper's direction of travel positive (it drives the other way)
const HUG := -2.15           ## ...pulled over to the edge as the keeper comes
const HALF_W := 0.9          ## half the wagon's width
const KEEPER_HALF := 0.9     ## half the keeper's car's width
const GAP := 0.3             ## clear air wanted between the two
const SPEED := 9.0           ## m/s on the straights
const BEND_SPEED := 5.0      ## m/s round the hairpins
const ACCEL := 2.5
const BRAKE := 5.0
const SPAWN_AHEAD := 130.0   ## m ahead of the keeper it appears (fading in, round a bend, behind trees)
const FADE := 1.2            ## s
const GREET_AT := 45.0       ## m apart when it flashes or toots
const STOP_SHORT := 9.0      ## m from a blocker it stops
const WAIT_TOOT := 2.5       ## s kept waiting before a polite toot
const GONE_BEHIND := 60.0    ## m behind the keeper it is put away
const WHEEL_R := 0.34
const LIGHT_E := 4.0

var road: Node3D
var cars: Array = []           ## {at (the keeper's s that sends it), s, v, lat, node, wheels, lights, fade, greeted, wait, tooted, state}
var passed := 0                ## cars that went by the keeper (--check)
var closest := INF             ## m between the two cars' sides at their nearest, while passing (--check)
var stuck := 0.0               ## s the longest any car stood waiting (--check)
var _car_s := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func setup(road_: Node3D) -> void:
	add_to_group("road_traffic")
	road = road_
	var rng := DriveSeed.rng("traffic")
	var end: float = road.path_s[-1]
	var n := 2 if "--check" in OS.get_cmdline_user_args() else rng.randi_range(1, 3)
	for k in n:   # spread over the drive: each one is sent when the keeper reaches its share of the road
		var at := (end - SPAWN_AHEAD - 20.0) * (k + rng.randf_range(0.1, 0.8)) / n
		cars.append({"at": at, "s": 0.0, "v": SPEED, "lat": LANE, "node": null, "wheels": [], "lights": [], "fade": 0.0, "roll": 0.0, "steer": CarSteer.new(),
			"greeted": false, "wait": 0.0, "tooted": false, "state": "due", "paint": PAINTS[rng.randi() % PAINTS.size()], "who": CarRider.made_up(rng)})   # loaded now: it would hitch the drive
		if k == 0 and ("--check" in OS.get_cmdline_user_args() or rng.randf() < 0.6):   # most days the first one down is the plow
			cars[-1]["plow"] = true
			cars[-1]["paint"] = Color("D9822B")
	print_verbose("traffic: ", cars.map(func(c): return "%d" % c.at))


func _spawn(c: Dictionary) -> void:
	var n := CAR.instantiate()
	n.set_script(null)   # this road drives it, not car.gd's street curve
	n.name = "Oncoming"
	if c.get("plow", false):
		n.get_node("Model").kind = "pickup"   # the blade and the beacon fit it
	add_child(n)
	CarRider.seat(c.who.instantiate(), n.get_node("Model"))
	var look := CarModel.paint(n, c.paint)
	for mi in look.meshes:
		mi.transparency = 1.0
	c.look = look
	c.node = n
	c.engine = TrafficMotor.new("plow" if c.get("plow", false) else n.get_node("Model").kind)
	n.add_child(c.engine)
	if c.get("plow", false):
		_fit_plow(n, c)
	c.wheels = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(w): return n.get_node("Model").find_child(w))
	c.lights = [n.get_node("HeadlightL"), n.get_node("HeadlightR")]
	c.s = minf(_car_s + SPAWN_AHEAD, road.path_s[-1] - 8.0)
	c.state = "drive"
	_ray.exclude = [n.get_rid()]


func _process(dt: float) -> void:
	var cam := get_tree().get_first_node_in_group("chase_cam") as Node3D
	if cam == null or road == null:
		return
	dt = minf(dt, 0.1)
	var keeper := get_tree().get_first_node_in_group("player_car") as Node3D
	var me := keeper if keeper else cam
	_car_s = road.progress(me.global_position) * road.path_s[-1]
	var dark := CarParts.want_lights()
	for c in cars:
		if c.state == "due":
			if _car_s >= c.at and c.at + SPAWN_AHEAD < road.path_s[-1]:
				_spawn(c)
			continue
		if c.state in ["gone", "staged"]:
			continue
		var ds: float = c.s - _car_s   # metres between them along the road, positive while it is still coming
		if ds < -GONE_BEHIND or c.s < 4.0:
			c.node.queue_free()
			c.state = "gone"
			passed += 1
			continue
		_drive(c, ds, keeper, dt)
		_place(c, dt)
		c.engine.rev(c.v, SPEED)
		c.engine.volume_db = linear_to_db(maxf(c.fade * (0.18 + 0.25 * c.v / SPEED), 0.0001))
		if not c.engine.playing:
			c.engine.play()
		_lights(c, ds, dark, dt)
		if c.has("beacon"):   # the plow's amber beacon, turning
			(c.beacon as OmniLight3D).light_energy = lerpf(0.4, 3.0, NightSky.lamp_dark()) * maxf(0.0, sin(Time.get_ticks_msec() / 1000.0 * 8.0))   # at noon it painted the driver's sleeve olive
			(c.spray as GPUParticles3D).emitting = c.v > 2.0
			(c.plume as GPUParticles3D).emitting = c.v > 2.0


## Speed and lane: slow for bends, pull to the edge as the keeper nears, stop for anything left in its way.
func _drive(c: Dictionary, ds: float, keeper: Node3D, dt: float) -> void:
	var turn := absf(road.tangent(c.s).signed_angle_to(road.tangent(c.s - 12.0), Vector3.UP))
	var want := lerpf(SPEED, BEND_SPEED, clampf(turn / 0.6, 0.0, 1.0))
	var near := ds > -6.0 and ds < 70.0
	c.lat = move_toward(c.lat, HUG if near else LANE, 0.6 * dt)
	var block := INF   # metres along the road to the nearest thing in its lane ahead of it
	var lane_l: float = c.lat + c.get("half", HALF_W) + GAP   # its lane's inner side (toward the road's middle)
	if keeper:
		var lat_k := _lateral(keeper.global_position, _car_s)
		var side := lat_k - KEEPER_HALF   # the keeper's car's side toward it
		if ds > 0.0:
			closest = minf(closest, side - (c.lat + c.get("half", HALF_W))) if ds < 6.0 else closest
			if side < lane_l:
				block = ds
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node3D).is_visible_in_tree() and not (keeper and keeper.get("driving")):
			var ps: float = road.progress(p.global_position) * road.path_s[-1]
			var lat_p := _lateral(p.global_position, ps)
			if absf(lat_p - c.lat) < c.get("half", HALF_W) + 0.8 and c.s - ps > 0.0:
				block = minf(block, c.s - ps)
	if block < STOP_SHORT + 14.0:
		want = minf(want, maxf(0.0, (block - STOP_SHORT) * 0.6))
	if c.v < 0.05 and want < 0.05:
		c.wait += dt
		stuck = maxf(stuck, c.wait)
		if c.wait > WAIT_TOOT and not c.tooted:
			c.tooted = true
			_toot(c, 1)
	else:
		c.wait = 0.0
	c.v = move_toward(c.v, want, (ACCEL if want > c.v else BRAKE) * dt)
	c.s -= c.v * dt
	c.roll = fposmod(c.roll + c.v * dt / WHEEL_R, TAU)
	var on: float = c.s - c.v * CarSteer.AHEAD
	c.steer.aim(_right(on + 2.5).signed_angle_to(_right(on - 2.5), Vector3.UP) / 5.0, 2.6, dt)
	c.steer.turn(c.wheels, c.roll)


## On the road at its s and lane, facing down it (toward the inn), wheels on the ground: a ray under each axle.
func _place(c: Dictionary, dt: float) -> void:
	var n: Node3D = c.node
	var back: Vector3 = road.tangent(c.s) * -1.0   # its way
	var front_p := _ground(_at(c.s - 1.3, c.lat))
	var rear_p := _ground(_at(c.s + 1.3, c.lat))
	var mid := (front_p + rear_p) / 2.0
	var fwd: Vector3 = (front_p - rear_p).normalized() if front_p.distance_to(rear_p) > 0.5 else back
	n.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), mid)
	if c.fade < 1.0:
		c.fade = minf(1.0, c.fade + dt / FADE)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			mi.transparency = 1.0 - c.fade


## Headlights after dusk; a double flash (by night) or a double toot (by day) as it nears the keeper.
func _lights(c: Dictionary, ds: float, dark: bool, _dt: float) -> void:
	for l in c.lights:
		l.visible = dark
	c.look.head.emission_energy_multiplier = 2.5 if dark else 0.0
	c.look.tail.emission_energy_multiplier = 1.0 if dark else 0.0
	if c.greeted or ds > GREET_AT or ds < 8.0:
		return
	c.greeted = true
	if dark:
		var tw := create_tween()
		for k in 2:
			for l in c.lights:
				tw.parallel().tween_property(l, "light_energy", LIGHT_E * 3.0, 0.08)
			tw.tween_interval(0.12)
			for l in c.lights:
				tw.parallel().tween_property(l, "light_energy", LIGHT_E, 0.1)
			tw.tween_interval(0.15)
	else:
		_toot(c, 2)


func _toot(c: Dictionary, times: int) -> void:
	for k in times:
		get_tree().create_timer(0.22 * k).timeout.connect(func():
			if is_instance_valid(c.node):
				Sfx.play("honk", (c.node as Node3D).global_position, 0.6, c.engine.tone, "SFX", 14.0))


## The keeper's horn (car_trip.honk): a car within earshot toots back.
func scare(at: Vector3) -> void:
	for c in cars:
		if c.state == "drive" and (c.node as Node3D).global_position.distance_to(at) < 60.0:
			get_tree().create_timer(0.5).timeout.connect(_toot.bind(c, 1))


func _at(s: float, lat: float) -> Vector3:
	var i := clampi(road.path_s.bsearch(s), 1, road.path.size() - 1)
	var f := clampf((s - road.path_s[i - 1]) / maxf(0.01, road.path_s[i] - road.path_s[i - 1]), 0.0, 1.0)
	var p: Vector3 = road.path[i - 1].lerp(road.path[i], f)
	return p + _right(s) * lat


## Across the road at `s`, turning evenly from one of its points to the next: in steps, a car out in its lane was thrown sideways at every one.
func _right(s: float) -> Vector3:
	var i := clampi(road.path_s.bsearch(s), 1, road.path.size() - 1)
	return road.path_r(i - 1).lerp(road.path_r(i), clampf((s - road.path_s[i - 1]) / maxf(0.01, road.path_s[i] - road.path_s[i - 1]), 0.0, 1.0)).normalized()


func _ground(p: Vector3) -> Vector3:
	_ray.from = p + Vector3.UP * 2.0
	_ray.to = p + Vector3.DOWN * 2.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.position if hit else p


func _lateral(p: Vector3, s: float) -> float:
	return (p - _at(s, 0.0)).dot(road.tangent(s).cross(Vector3.UP))


## For shots: the first car parked in its lane at road distance `s`, fully faded in, lights as the hour wants.
func stage(s: float) -> void:
	var c: Dictionary = cars[0]
	if c.node == null:
		_spawn(c)
	c.state = "staged"
	c.engine.stop()
	c.s = s
	c.lat = LANE
	c.fade = 0.0
	_place(c, FADE)
	for l in c.lights:
		l.visible = CarParts.want_lights()


## The snowplow (Kevin 2026-12-13, life on the drive): the pickup painted plow orange with build_roadside.py's blade on its nose and
## the beacon bar on its roof, an amber light turning, and snow curling off the blade's trailing end while it moves.
func _fit_plow(n: Node3D, c: Dictionary) -> void:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (n.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var src := ROADSIDE.instantiate()
	var blade: Node3D = src.get_node("Road_plowblade").duplicate()
	var bar: Node3D = src.get_node("Road_beacon").duplicate()
	src.free()
	n.add_child(blade)
	blade.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, box.position.y, box.position.z - 0.35))   # its front faces the wagon's (-Z)
	n.add_child(bar)
	bar.position = Vector3(0, 1.67, 0.28)   # on the pickup's roof
	var l := OmniLight3D.new()
	l.light_color = Color("FFA020")
	l.omni_range = 9.0
	l.position = bar.position + Vector3(0, 0.25, 0)
	n.add_child(l)
	var p := Fx.crumbs(90, 1.1, 0.03, Fx.snow_crumb())
	var pw := Fx.powder(40, 1.8, 0.8, 0.5)   # the plume the clods fly in
	for e: GPUParticles3D in [p, pw]:
		var pm := e.process_material as ParticleProcessMaterial
		pm.direction = Vector3(-1, 0.8, 0.2)
		pm.spread = 25.0
		pm.initial_velocity_min = 2.5
		pm.initial_velocity_max = 4.5
		pm.gravity = Vector3(0, -6.0 if e == p else -1.2, 0)
		e.one_shot = false
		e.explosiveness = 0.0
		e.position = Vector3(-PLOW_HALF, box.position.y + 0.4, box.position.z - 0.1)
		n.add_child(e)
	(pw.process_material as ParticleProcessMaterial).damping_min = 0.8
	(pw.process_material as ParticleProcessMaterial).damping_max = 1.6
	c["plume"] = pw
	c["beacon"] = l
	c["spray"] = p
	c["half"] = PLOW_HALF
	c["blade"] = blade
