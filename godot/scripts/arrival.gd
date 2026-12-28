class_name Arrival
extends Node
## The opening of a new game, played in the game's own world (Christian, 2026-12-25; it took the place of the pixel-art letter): the valley train carries the
## keeper over the viaduct and across the snowfields at dusk, looking out of the window while Grandma Ada's letter goes by as subtitles, then the lamps of Maplewood
## Falls Station slide past and it stops; they step down and walk along the platform, the view goes into their eyes and the game is theirs. "Paws in the Snow" plays
## through it all.
## title.gd sets GameState.arriving; mountain_inn.gd adds this. Esc goes straight to the platform.
## The train is a ValleyTrain of its own (`show_only`), its three coaches changed for clay_coach.glb (blender/build_coach.py), which you see into, except in the views from OUTSIDE; the dark
## of a tunnel hides its moves from the viaduct's line to the snowfield's and on to the station's. Dev: `-- --inn --arrival`, with `--opening-shots <dir>` a picture every few seconds.

signal over

const SONG := "Paws in the Snow"
const COACH := preload("res://assets/models/clay_coach.glb")
const CPS := 25.0              ## letters a second: a letter read slowly
const LETTER := [[3.5, "My dear,"], [7.5, "If you're reading this, then the cabin is yours now."],
	[14.0, "I always hoped it would stay in the family, and there's no one I'd rather leave it to than you."],
	[26.0, "There's always room for one more by the fire."], [36.0, "Keep a pot on, keep the woodpile high, and always open the door."],
	[59.5, "Take good care of the place. And look after Biscuit for me."], [67.5, "She'll pretend she doesn't need you. She does."],
	[84.0, "I spent forty winters up here, keeping the fire going for whoever the snow sent my way."],
	[90.6, "They were the happiest years of my life, and I hope the place brings you as much happiness as it brought me."]]   ## [s in, words]: the last as they walk off, into the game (Christian)
const SHOTS := [0.0, 10.0, 21.0, 34.0, 47.0, 58.0, 66.0]   ## when each view of the ride starts: from the valley, at the window, inside, through the window, to the tunnel, then at the window again at dusk, and inside
const OUTSIDE := [0, 4]        ## the SHOTS of the whole train: its own coaches there, lit and shaded as its other cars
const SHADOW := [420.0, 60.0, 60.0, 900.0, 260.0, 45.0, 45.0]   ## m the sun's shadows reach in each of the SHOTS
const RIDE := 58.0             ## s on the viaduct
const OPEN := 16.0             ## s across the snowfields, then the station
const FIELD := [Vector3(596, 47.2, 50), Vector3(540, 44.8, 50), Vector3(500, 41.9, 50), Vector3(460, 38.9, 50), Vector3(420, 36.3, 50), Vector3(380, 34.9, 50), Vector3(330, 32.9, 50), Vector3(300, 31.4, 50)]   ## the way over them, on the upland behind the station's mountain (station space). shortcut: no rails there, so the views stay at the window
const WOODS := 330            ## tries at a tree or a rock at each of the points the woods line (_plant_woods)
const RIDE_FROM := 235.0       ## m along the line at the start
const BRAKE := 13.0            ## s from the tunnel to a stand
const INSIDE := 8.5            ## s of that seen from the seat
const BRAKE_M := 22.0        ## m: it starts with the keeper's coach at the tunnel's mouth
const DOOR := 0.9              ## s it takes to slide open
const WALK := 0.95             ## m/s
const EASE := 0.7              ## s to get walking, and to come to a stand
const INTO := 1.7              ## s the view takes to go into the keeper's eyes
const STEPS_SHOT := 4.6        ## s of the first view of the platform walk
const COACH_X := -1.2          ## where the keeper's coach stands, along the platform (station space)
const SEAT := Vector3(0.74, 1.10, -0.30)   ## in the coach: the fourth window on the right
const WAY := [Vector3(-3.7, 1.60, 5.9), Vector3(-5.1, 1.60, 5.9), Vector3(-5.1, 1.60, 5.2), Vector3(-5.1, 1.35, 5.03), Vector3(-5.1, 1.05, 4.78), Vector3(-5.1, 0.80, 4.42), Vector3(-5.1, 0.80, 3.0), Vector3(-6.0, 0.80, 2.2), Vector3(-9.0, 0.80, 2.1)]   ## out of the door, down the steps and along the platform (station space)

var world: World
var player: CharacterBody3D
var t := -1.0                  ## s into it; below 0: waiting for the town
var done := false
var train: ValleyTrain
var body: KeeperBody
var cam: Camera3D
var sub: Subtitle
var _coach: Node3D             ## the keeper's
var _coaches: Array = []       ## [the train's own coach, the one you see into]
var _lamps: Array[OmniLight3D] = []   ## the coaches' ceiling lamps, all round
var _pools: Array[SpotLight3D] = []   ## and what the keeper's throw down
var _windows: Array[OmniLight3D] = [] ## daylight just inside its windows
var _reach := -1.0             ## how far the sun's shadows reached before the ride
var _side: OmniLight3D         ## outside the keeper's window
var _farm: Transform3D         ## the carrot farm by the river, in the road's space
var _woods: Node3D             ## pines on the open snow along the way, for the ride only
var _leaf: Node3D              ## its front door
var _black: ColorRect
var _layer: CanvasLayer
var _skip: Label
var _skip_t := 0.0
var _line := -1
var _station: Transform3D      ## the station's space
var _leg := 0                  ## 0 the viaduct, 1 the snowfields, 2 the station
var _up := false               ## out of the seat
var _way_s := 0.0
var _rest := {}                ## the arms' joints hanging: reach_arm turns them ways the gait does not turn back
var _way_len := 0.0


func _init(world_: World) -> void:
	name = "Arrival"
	world = world_
	player = world_.player


func _ready() -> void:
	GameState.arriving = true
	GameState.ui_open = true
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Sfx.radio(-1)
	for i in range(1, WAY.size()):
		_way_len += WAY[i].distance_to(WAY[i - 1])
	cam = Camera3D.new()
	cam.far = player.cam.far
	add_child(cam)
	cam.make_current()
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PixelUi.theme()
	_layer.add_child(root)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	sub = Subtitle.new()
	sub.modulate.a = 0.0
	root.add_child(sub)
	_skip = PixelUi.label("ESC TO SKIP", "PxSubName")
	_skip.modulate.a = 0.0
	_skip.position = Vector2(10, 8) * PixelUi.px()
	root.add_child(_skip)
	while world.road == null:   # it streams in behind the loading screen
		await get_tree().process_frame
	_station = world.road.town_at * Station.AT
	player.global_transform = Transform3D(_station.basis * Basis(Vector3.UP, PI / 2.0), _station * WAY[-1])   # and the town shows, as it does whenever they are there (world.gd)
	_make_train()
	_plant_woods()
	world.road.get_node("Life").pin = _farm.origin   # the farmer is out among the carrots as the train comes over


## The open snow under the bridge and along the snowfields, filled: groves of pines, big in the middle and small at the edge, with glades between
## them; birches in stands of their own, a few red maples, young pines straying out into the open, and snowy boulders.
func _plant_woods() -> void:
	_woods = Node3D.new()
	_woods.name = "RideWoods"
	world.road.add_child(_woods)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var line: Array[Vector3] = []   # what they line, in the world
	for i in 46:
		line.append(train.to_global(train.point(RIDE_FROM + i * 15.0)))
	var valley := line.size()
	for i in range(1, FIELD.size()):
		for k in 3:
			line.append(_station * FIELD[i - 1].lerp(FIELD[i], k / 3.0))
	var space: PhysicsDirectSpaceState3D = world.road.get_world_3d().direct_space_state
	var back := world.road.global_transform.affine_inverse()
	var keep: Array[AABB] = []   # none in the carnival or among the balloons
	for nm in ["Carnival", "BalloonField"]:
		var box := AABB()
		for mi: MeshInstance3D in world.road.get_node(nm).find_children("*", "MeshInstance3D", true, false):
			var b := mi.global_transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		keep.append(box.grow(7.0))
	_farm = world.road.props_at["fvfarm"][0]   # nor on the carrot farm, nor close before it, where they would hide it from the train
	keep.append((world.road.global_transform * _farm) * AABB(Vector3(-15, -12, -13), Vector3(30, 40, 43)))
	var grove := FastNoiseLite.new()   # where the woods are thick
	grove.seed = 7
	grove.frequency = 0.011
	var sort := FastNoiseLite.new()    # and what grows there
	sort.seed = 21
	sort.frequency = 0.017
	var pines := {}
	var others := {}   ## a mesh's name -> [Transform3D]
	var stand := {}    ## 4 m cells taken, so no two trunks touch
	for mi: MeshInstance3D in world.road.find_children("FallsRiver*", "MeshInstance3D", true, false):   # nor in the water
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var w := mi.global_transform * v
			stand[Vector2i(floori(w.x / 4.0), floori(w.z / 4.0))] = Vector2(w.x, w.z)
	for i in line.size():
		for _n in WOODS:
			var turn := rng.randf() * TAU
			var at := line[i] + Vector3(cos(turn), 0, sin(turn)) * (rng.randf_range(26.0, 260.0) if i < valley else rng.randf_range(26.0, 170.0))
			var thick := grove.get_noise_2d(at.x, at.z) + 0.5   # about 0.2 to 0.8
			if rng.randf() > lerpf(0.07, 1.0, smoothstep(0.38, 0.56, thick)):
				continue
			var flat := Vector2(at.x, at.z)
			var cell := Vector2i(floori(at.x / 4.0), floori(at.z / 4.0))
			var crowded := false
			for cx in [-1, 0, 1]:
				for cz in [-1, 0, 1]:
					crowded = crowded or flat.distance_to(stand.get(cell + Vector2i(cx, cz), Vector2.INF)) < 3.6
			if crowded or stand.has(cell) or line.any(func(p: Vector3): return flat.distance_to(Vector2(p.x, p.z)) < 24.0):
				continue
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 120.0, at + Vector3.DOWN * 150.0))
			if hit.is_empty() or not (String(hit.collider.name).contains("terrain") or String(hit.collider.name).begins_with("Road_apron")) or hit.normal.y < 0.8 or (i < valley and hit.position.y > line[i].y - 2.0) or keep.any(func(b: AABB): return b.has_point(hit.position)):
				continue
			stand[cell] = flat
			var deep := smoothstep(0.45, 0.68, thick)   # 0 at a grove's edge, 1 in its middle
			var what := sort.get_noise_2d(at.x, at.z)
			var size := lerpf(0.55, 1.35, deep) * rng.randf_range(0.8, 1.25)
			var roll := rng.randf()
			var kind := ""
			if roll < 0.06 and deep < 0.6:
				kind = "V_rock%d" % rng.randi_range(1, 3)
				size = rng.randf_range(0.8, 2.4)
			elif what > 0.24 and roll < 0.75:
				kind = "Tree_snowbirch%d" % rng.randi_range(1, 2)
				size = rng.randf_range(0.85, 1.5)
			elif what < -0.36 and roll < 0.25:
				kind = "Maple_%d" % rng.randi_range(1, 3)
				size = rng.randf_range(0.8, 1.15)
			var xf := back * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), hit.position + Vector3.DOWN * 0.25)
			if kind != "":
				others.get_or_add(kind, []).append(xf)
			else:
				pines.get_or_add("Tree_young" if deep < 0.25 and roll > 0.6 else rng.randi_range(1, 4), []).append(xf)
	Pines.plant(_woods, pines, Callable(), 85.0)
	var road = world.road   # mountain_road.gd
	var trees := Pines.TREES.instantiate()
	var maples := (load("res://assets/models/road_maples.glb") as PackedScene).instantiate()
	Pines.maple_leaves(maples)
	var clay := (road.models.VILLAGE as PackedScene).instantiate()
	for kind: String in others:
		if kind.begins_with("V_rock"):   # the wild rivers' rocks (mountain_road.gd _wild_rocks)
			var src := clay.find_child(kind, false, false).find_child("*Clay", true, false) as MeshInstance3D
			road._vista(src, 0.15)
			var rocks := Pines._mmi(src.mesh, others[kind])
			rocks.material_override = src.get_surface_override_material(0)
			_woods.add_child(rocks)
		else:
			road._multi(_woods, trees if kind.begins_with("Tree_") else maples, kind, others[kind], true)
	trees.free()
	maples.free()
	clay.free()
	print("arrival: %d pines, %s, clear of %s" % [pines.values().reduce(func(a, v): return a + v.size(), 0), others.keys().map(func(k): return "%d %s" % [others[k].size(), k]), keep])


func _make_train() -> void:
	train = ValleyTrain.new()
	train.show_only = true
	world.road.add_child(train)
	for i in range(2, 5):   # baggage first, then the three coaches
		var v: Node3D = train.cars[i].node
		var c := COACH.instantiate()
		_coaches.append([v.find_child("Coach*Body", true, false), c])
		v.add_child(c)
		for mi: MeshInstance3D in c.find_children("*Glass", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.81, 0.89, 0.92, 0.07)
			m.roughness = 0.05
			m.metallic_specular = 0.0   # or the lamps' reflections hang in the sky like two suns
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for z in [-2.32, 0.0, 2.32]:
			var o := OmniLight3D.new()
			o.light_color = Color(1, 0.74, 0.44)
			o.omni_range = 3.4
			o.position = Vector3(0, 2.75, z)   # well under the ceiling: up by the lamp it burned the boards white
			c.add_child(o)
			_lamps.append(o)
			if i > 2:
				continue   # the keeper's coach only, from here
			var s := SpotLight3D.new()   # what the shade throws down: a pool on the seats and the aisle, with shadows
			s.light_color = Color(1, 0.72, 0.42)
			s.spot_range = 3.2
			s.spot_angle = 62.0
			s.spot_angle_attenuation = 0.8
			s.shadow_enabled = true
			s.shadow_blur = 2.0
			s.position = Vector3(0, 3.26, z)
			s.rotation.x = -PI / 2.0
			c.add_child(s)
			_pools.append(s)
		if i == 2:
			for x in [-0.95, 0.95]:   # the day in at the windows, cool off the snow
				for z in [-2.0, 0.0, 2.0]:
					var w := OmniLight3D.new()
					w.light_color = Color(0.66, 0.83, 1.0)
					w.omni_range = 2.2
					w.position = Vector3(x, 2.35, z)
					c.add_child(w)
					w.light_specular = 0.0
					_windows.append(w)
	_coach = train.cars[2].node
	_leaf = _coach.find_child("CoachDoor", true, false)
	var glow := OmniLight3D.new()   # the lamp by the keeper's seat: their face shows through the window
	glow.light_color = Color(1, 0.8, 0.56)
	glow.light_energy = 0.6
	glow.omni_range = 2.0
	glow.position = Vector3(0.86, 2.7, -1.2)
	_coach.add_child(glow)
	_side = OmniLight3D.new()   # the snowfields' light on the coach's shaded side, for the view in at the window
	_side.light_color = Color(0.9, 0.94, 1.0)
	_side.omni_range = 9.0
	_side.position = Vector3(5.0, 1.2, -1.6)
	_side.visible = false
	_coach.add_child(_side)
	_side.light_specular = 0.0   # after it is in: NightSky gives every new light its full specular
	body = KeeperBody.new(null)
	body.keeper = GameState.g.keeper
	_coach.add_child(body)
	body.position = SEAT
	for j: Node3D in body.person.arms + body.person.elbows:
		_rest[j] = j.quaternion
	body.person.pose_sit(true, 0.5)
	train.u = RIDE_FROM
	train.show_at()
	_view()


func _process(dt: float) -> void:
	if train == null:
		return
	if done:
		if player.global_position.distance_to(_station.origin) > 160.0:   # out of sight: the train goes with this
			queue_free()
		return
	if t < 0.0:
		NightClock.hold = _hour()
		if world.town == null or LoadingScreen.covering:
			return
		t = 0.0
		world.add_child(Taxi.new(world))   # waiting by the steps
		if OS.has_feature("movie"):
			print("arrival: starts at frame %d" % Engine.get_process_frames())
		Sfx.radio(Sfx.RECORDS.keys().find(SONG))
		train.roll.play()
		train.steam.restart()
	var was := t
	t += dt
	NightClock.hold = _hour()
	_move(was)
	_view()
	_letter(dt)
	_skip_t = maxf(0.0, _skip_t - dt)
	_skip.modulate.a = clampf(_skip_t * 2.0, 0.0, 1.0)
	if t >= ends():
		finish()


## The late afternoon over the valley, dusk over the snowfields; 8 PM, the first night's hour, at the station.
func _hour() -> float:
	if t < RIDE:
		return lerpf(14.6, 15.6, clampf(t / RIDE, 0.0, 1.0))
	return 17.9 if t < pull_in() else 20.0


## Out of the hill at the station.
func pull_in() -> float:
	return RIDE + OPEN


func stopped() -> float:
	return pull_in() + BRAKE


## When the keeper has walked to the end of WAY.
func ends() -> float:
	return stopped() + 1.0 + DOOR * 0.6 + _way_len / WALK + EASE


func _move(was: float) -> void:
	if t < RIDE:
		train.u = RIDE_FROM + t * ValleyTrain.SPEED
		if was < RIDE - 10.0 and t >= RIDE - 10.0:
			train.whistle.volume_db = -9.0
			train.whistle.play()
	elif t < pull_in():
		if _leg == 0:
			_to_line(1, FIELD)
		train.u = 60.0 + (t - RIDE) * ValleyTrain.SPEED
	else:
		if _leg < 2:   # straight out of the tunnel to the buffer stop
			_to_line(2, [Vector3(100.0, Station.TRACK.y, Station.TRACK.z), Vector3(-30.0, Station.TRACK.y, Station.TRACK.z)])
		var k := clampf((t - pull_in()) / BRAKE, 0.0, 1.0)
		train.u = _stop_u() - BRAKE_M * (1.0 - k) * (1.0 - k)
	train.show_at()
	Snowfall.dry[self] = [(_coach.global_transform.translated_local(Vector3(0, 2.3, 0))).affine_inverse(), Vector3(1.12, 1.6, 3.46)]   # no flakes in the coach
	var pace := 1.0 - clampf((t - pull_in()) / BRAKE, 0.0, 1.0)
	train.roll.pitch_scale = lerpf(0.55, 1.0, pace)
	train.roll.volume_db = linear_to_db(maxf(0.0001, (0.16 if t < SHOTS[1] or t > SHOTS[4] else 0.26) * clampf(pace * 3.0, 0.0, 1.0)))
	if _leg == 2:
		for c in train.cars:   # the hill over the tunnel is shorter than the train
			c.node.visible = (_station.affine_inverse() * (c.node as Node3D).global_position).x < Station.MOUTH + 9.0
		train.steam.emitting = true
		train.steam.amount_ratio = lerpf(0.25, 1.0, pace)
	if t <= stopped() + 1.0:
		body.torso.rotation.y = -0.2
		for i in 2:   # mittens in the lap, clear of the window
			body.person.reach_arm(i, _coach.to_global(SEAT + Vector3(-0.12 + 0.24 * i, 0.74, -0.34)))
		var look := sin(t * 0.23) * 0.16
		body.head.rotation = Vector3(-0.05 + sin(t * 0.31) * 0.05, -0.75 + look, 0.0)
	else:
		if not _up:
			_stand()
		var o := clampf((t - stopped() - 1.0) / DOOR, 0.0, 1.0)
		_leaf.position.x = _leaf.get_meta("x", _leaf.position.x) + 0.70 * o * o * (3.0 - 2.0 * o)
		_walk()


## The same train on another line, through `pts` (station space).
func _to_line(leg: int, pts: Array) -> void:
	_leg = leg
	var inv := train.global_transform.affine_inverse()
	var line := PackedVector3Array()
	var at := PackedFloat32Array()
	for p: Vector3 in pts:
		at.append(at[-1] + line[-1].distance_to(inv * (_station * p)) if at.size() else 0.0)
		line.append(inv * (_station * p))
	train.track = line
	train.track_s = at
	train.mouths = Vector2(100.0 - Station.MOUTH if leg == 2 else 0.0, at[-1])
	train.steam.restart()


func _stand() -> void:
	_up = true
	_leaf.set_meta("x", _leaf.position.x)
	body.reparent(world.road, false)
	body.person.pose_sit(false)
	body.torso.rotation = Vector3.ZERO
	body.head.rotation = Vector3.ZERO


func _stop_u() -> float:
	return 100.0 - COACH_X + train.cars[2].z - train.front


func _walk() -> void:
	body.visible = true
	var all := _way_len / WALK + EASE
	var u := clampf(t - stopped() - 1.0 - DOOR * 0.6, 0.0, all)
	var pace := WALK * minf(1.0, minf(u, all - u) / EASE)
	var s := pace * u * 0.5 if u < EASE else _way_len - pace * (all - u) * 0.5 if u > all - EASE else WALK * (u - EASE * 0.5)
	var at := _station * _along(s)
	var to := _along(minf(s + 0.35, _way_len)) - _along(maxf(0.0, minf(s, _way_len - 0.35)))
	body.global_position = at
	var yaw := atan2(-to.x, -to.z)
	body.global_basis = _station.basis * Basis(Vector3.UP, yaw)
	var dt := get_process_delta_time()
	for j: Node3D in _rest:
		j.quaternion = _rest[j]
	body.person._gaiter().walk(dt, pace)
	var tuck := clampf((_off_steps() + 0.6 - s) / 0.5, 0.0, 1.0)   # the way out is 0.8 m wide: arms in until they are down
	if tuck > 0.0:
		for i in 2:
			var arm: Node3D = body.person.arms[i]
			var elbow: Node3D = body.person.elbows[i]
			var was := [arm.quaternion, elbow.quaternion]
			body.person.reach_arm(i, body.to_global(Vector3(-0.13 + 0.26 * i, 0.80, -0.30)))
			arm.quaternion = (was[0] as Quaternion).slerp(arm.quaternion, tuck)
			elbow.quaternion = (was[1] as Quaternion).slerp(elbow.quaternion, tuck)
	if int(s / 0.62) != int(_way_s / 0.62):
		Sfx.step(at)
	_way_s = s


## How far along WAY the platform is.
func _off_steps() -> float:
	var s := 0.0
	for i in range(1, WAY.size()):
		s += WAY[i].distance_to(WAY[i - 1])
		if WAY[i].y == Station.DECK:
			return s
	return s


func _along(s: float) -> Vector3:
	for i in range(1, WAY.size()):
		var l: float = WAY[i].distance_to(WAY[i - 1])
		if s <= l:
			return WAY[i - 1].lerp(WAY[i], s / l)
		s -= l
	return WAY[-1]


## A point `s` m along the viaduct, `out` m off it toward the inn, `up` over the rails.
func _beside(s: float, out: float, up: float) -> Vector3:
	return train.to_global(train.point(s) + (train.point(s + 2.0) - train.point(s - 2.0)).cross(Vector3.UP).normalized() * out + Vector3.UP * up)


func _look(eye: Vector3, at: Vector3, fov: float) -> void:
	cam.look_at_from_position(eye, at, Vector3.UP)
	cam.fov = fov


func _view() -> void:
	var c := _coach.global_transform
	var i := SHOTS.size() - 1
	while i > 0 and t < SHOTS[i]:
		i -= 1
	var from: float = SHOTS[i]
	var till: float = SHOTS[i + 1] if i + 1 < SHOTS.size() else pull_in()
	var k := clampf((t - from) / (till - from), 0.0, 1.0)
	var dark := clampf(1.0 - t / 2.0, 0.0, 1.0)
	var outside := i in OUTSIDE
	var by_day := smoothstep(0.05, 0.25, NightSky.sun_direction(NightClock.sky_hour()).y)   # the lamps carry the coach at dusk, the windows by day
	for l in _lamps:
		l.light_energy = lerpf(0.36, 0.2, by_day)
	for l in _pools:
		l.light_energy = lerpf(1.7, 1.1, by_day)
	for l in _windows:
		l.light_energy = lerpf(0.08, 0.5, by_day)
	_side.visible = i in [1, 5]
	_side.light_energy = 1.3 if i == 1 else 0.4   # by day, and at dusk
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	if sky:
		if _reach < 0.0:
			_reach = sky.sun.directional_shadow_max_distance   # the Shadows setting's own
		sky.sun.directional_shadow_max_distance = SHADOW[i] if t < RIDE and Quality.pick("q_shadow") > 0 else _reach
	RenderingServer.global_shader_parameter_set("snow_dunes", 1.0 if t < pull_in() else 0.0)
	if _woods:
		_woods.visible = t < pull_in()
	for pair in _coaches:
		pair[0].visible = outside
		pair[1].visible = not outside
	if t < pull_in():
		body.visible = i != 3 and not outside
		match i:
			0:   # over the valley, the train on the viaduct
				_look(_beside(RIDE_FROM + 95.0, 62.0 - 10.0 * k, 7.0), _coach.global_position + Vector3.UP * 1.0, 46.0)
			1:   # at the keeper's window, coming closer
				_look(c * Vector3(lerpf(5.2, 2.9, k), lerpf(2.9, 2.5, k), lerpf(-3.0, -1.5, k)), c * Vector3(0.8, 2.25, -0.35), 42.0)
			2:   # inside, over the aisle
				_look(c * Vector3(-0.62, 2.62, lerpf(1.25, 0.75, k)), c * Vector3(0.95, 2.22, -0.75), 58.0)
			3:   # what they see
				var turn := lerpf(-0.75, 0.15, k * k * (3.0 - 2.0 * k))
				var eye := Vector3(0.72, 2.33 + sin(t * 9.0) * 0.003, -0.42)
				_look(c * eye, c * (eye + Vector3(1.0, -0.05, turn)), 62.0)
			4:   # the engine making for the tunnel
				_look(_beside(train.mouths.y - 62.0, 17.0, 3.5), train.cars[0].node.global_position + Vector3.UP * 2.0, 50.0)
				dark = clampf((t - RIDE + 1.2) / 1.0, 0.0, 1.0)
			5:   # dusk, close to the glass
				_look(c * Vector3(lerpf(3.0, 2.4, k), 2.55, lerpf(-2.0, -1.1, k)), c * Vector3(0.75, 2.3, -0.3), 38.0)
				dark = clampf(1.0 - (t - RIDE - 0.4) / 1.2, 0.0, 1.0)
			6:   # over their shoulder
				_look(c * Vector3(lerpf(-0.45, -0.25, k), 2.58, lerpf(0.75, 0.6, k)), c * Vector3(1.3, 2.2, -0.75), 58.0)
				dark = clampf((t - pull_in() + 0.9) / 0.8, 0.0, 1.0)
	else:
		var s := _station
		var off := t - stopped() - 1.0
		dark = clampf(1.0 - (t - pull_in() - 0.7) / 0.9, 0.0, 1.0)
		if t < pull_in() + INSIDE:   # the station's lamps going by the window
			_look(c * Vector3(0.12, 2.55, 0.62), c * Vector3(1.3, 2.25, -0.9), 60.0)
		elif off < 0.0:   # from the platform as it comes to a stand
			var q := smoothstep(INSIDE, BRAKE, t - pull_in())
			_look(s * Vector3(lerpf(-13.5, -11.0, q), 2.7, lerpf(1.9, 2.3, q)), s * Vector3(lerpf(8.0, -2.5, q), lerpf(2.6, 2.3, q), 5.4), 58.0)
		elif off < STEPS_SHOT:   # they step down
			_look(s * Vector3(-7.7, 2.15, lerpf(1.5, 1.3, off / STEPS_SHOT)), s * Vector3(-5.0, 1.95, 5.0), 52.0)
		else:   # behind them, and into their eyes
			var e := smoothstep(ends() - INTO, ends(), t)
			var at := body.global_position
			var eye := at + Vector3.UP * 1.62
			var ahead := s.basis * Vector3(-1, 0, 0)
			var behind := at - ahead * 2.1 + Vector3.UP * 1.8 + s.basis * Vector3(0, 0, 0.45)
			_look(behind.lerp(eye, e), (eye + ahead * lerpf(3.0, 10.0, e)).lerp(eye + ahead * 10.0, e), lerpf(56.0, float(GameState.settings.get("fov", 68.0)), e))
			body.visible = e < 0.72
	_black.color.a = dark


func _letter(dt: float) -> void:
	if _line + 1 < LETTER.size() and t >= LETTER[_line + 1][0]:
		_line += 1
		sub.say("Grandma Ada", LETTER[_line][1])
	if _line < 0:
		return
	sub.type(dt, CPS, TalkType.voice("Grandma Ada"))
	var words: String = LETTER[_line][1]
	sub.modulate.a = clampf((float(LETTER[_line][0]) + TalkType.secs(words, CPS) + 2.8 + words.length() * 0.012 - t) * 3.0, 0.0, 1.0)


func _input(e: InputEvent) -> void:
	if done or t < 0.0 or not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE:
		skip()
	else:
		_skip_t = 3.0


func skip() -> void:
	if done or train == null:
		return
	t = ends()
	_move(t)
	_view()   # the coaches you see into, whichever view it was
	finish()
	_black.color.a = 1.0
	create_tween().tween_property(_black, "color:a", 0.0, 0.8)


## The game is the player's: on the platform, looking along it, the train standing beside them.
func finish() -> void:
	done = true
	GameState.arriving = false
	NightClock.hold = -1.0
	body.queue_free()
	Snowfall.dry.erase(self)
	sub.create_tween().tween_property(sub, "modulate:a", 0.0, 0.5)
	_skip.visible = false
	_black.color.a = 0.0
	train.roll.stop()
	train.steam.amount_ratio = 0.25
	player.global_transform = Transform3D(_station.basis * Basis(Vector3.UP, PI / 2.0), _station * WAY[-1])
	player.reset_physics_interpolation()
	player.cam.rotation = Vector3.ZERO
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.cam.make_current()
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	over.emit()
	if OS.has_feature("movie"):   # --write-movie: a moment of play, then the end of the clip
		await get_tree().create_timer(4.0).timeout
		get_tree().quit()


func _exit_tree() -> void:
	Snowfall.dry.erase(self)
	if not done:   # quit or left half way
		var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
		if sky and _reach >= 0.0:
			sky.sun.directional_shadow_max_distance = _reach
		NightClock.hold = -1.0
		GameState.arriving = false
	RenderingServer.global_shader_parameter_set("snow_dunes", 0.0)
	if is_instance_valid(world.road):
		world.road.get_node("Life").pin = null
	if is_instance_valid(_woods):
		_woods.queue_free()
	if is_instance_valid(train):
		train.queue_free()
