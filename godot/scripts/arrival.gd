class_name Arrival
extends Node
## The opening of a new game, played in the game's own world (Christian, 2026-12-25; it took the place of the pixel-art letter): the valley train carries the
## keeper over the viaduct, looking out of the window while Grandma Ada's letter goes by as subtitles, then the lamps of Maplewood Falls Station slide past and it stops
## (Christian, 2026-12-27: no tunnel and no snowfields in between); they and some of the others step down and walk along the platform, the view goes into the keeper's
## eyes and the game is theirs. "Paws in the Snow" plays through it all.
## title.gd sets GameState.arriving; mountain_inn.gd adds this. Esc goes straight to the platform.
## The train is a ValleyTrain of its own (`show_only`), its carriages drawn as a room close by (`close_up`) in the views from inside; the dark between two views hides its
## move from the viaduct's line to the station's. Dev: `-- --inn --arrival`, with `--opening-shots <dir>` a picture every few seconds.

signal over

const SONG := "Paws in the Snow"
const CPS := 25.0              ## letters a second: a letter read slowly
const LETTER := [[2.5, "My dear,"], [5.0, "If you're reading this, then the cabin is yours now."],
	[11.5, "I always hoped it would stay in the family, and there's no one I'd rather leave it to than you."],
	[20.0, "There's always room for one more by the fire."], [26.0, "Keep a pot on, keep the woodpile high, and always open the door."],
	[33.5, "Take good care of the place. And look after Biscuit for me."], [40.5, "She'll pretend she doesn't need you. She does."],
	[48.5, "I spent forty winters up here, keeping the fire going for whoever the snow sent my way."],
	[61.0, "They were the happiest years of my life, and I hope the place brings you as much happiness as it brought me."]]   ## [s in, words]: the last as they walk off, into the game (Christian)
const SHOTS := [0.0, 8.5, 16.0, 26.0, 37.0]   ## when each view of the ride starts: from the valley, the engine's cab, at the keeper's window, inside, through the window
const OUTSIDE := [0, 1]        ## the SHOTS of the train from outside
const SHADOW := [420.0, 60.0, 60.0, 60.0, 900.0]   ## m the sun's shadows reach in each of the SHOTS
const RIDE := 47.0             ## s on the viaduct, then the station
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
const AISLE := Vector3(-3.7, 1.60, 5.9)
const RIDERS := [["crowd5", 2, -1, 1, 3.4], ["crowd12", 2, 1, 0, 6.5], ["crowd9", 2, -1, 4, 0.0], ["crowd2", 1, 1, 2, 0.6], ["crowd4", 1, 1, 3, 2.6], ["crowd11", 3, 1, 1, 0.8], ["crowd8", 3, 1, 3, 2.7], ["crowd7", 4, 1, 2, 0.0]]
	## the others aboard: whose body (Guests.TRIPO_*), which of train.cars, right (1) or left (-1), the bench from the front, s after the doors open they set off (0: rides on)
const TO_TOWN := [Vector3(-18.0, 0.80, 2.9), Vector3(-19.1, 0.80, 2.8), Vector3(-20.6, 0.1, 2.5), Vector3(-23.8, 0.1, 2.2), Vector3(-27.0, 0.1, 2.8), Vector3(-31.0, 0.1, 1.9), Vector3(-35.0, 0.1, -1.7),
	Vector3(-39.5, 0.1, -3.5), Vector3(-45.0, 0.1, -5.9), Vector3(-49.8, 0.1, -9.2), Vector3(-53.9, 0.1, -13.5)]   ## their way off the platform and along the pavement (station space)

var world: World
var player: CharacterBody3D
var t := -1.0                  ## s into it; below 0: waiting for the town
var done := false
var train: ValleyTrain
var body: KeeperBody
var cam: Camera3D
var sub: Subtitle
var sky: IntroSky              ## the plane and its banner, the balloons and the birds outside
var _coach: Node3D             ## the keeper's
var _lamps: Array[OmniLight3D] = []   ## the coaches' ceiling lamps, all round
var _pools: Array[SpotLight3D] = []   ## and what the keeper's throw down
var _windows: Array[OmniLight3D] = [] ## daylight just inside its windows
var _side: OmniLight3D         ## outside the keeper's window
var _reach := -1.0             ## how far the sun's shadows reached before the ride
var _woods: Node3D             ## trees on the open snow along the way, for the ride only
var _doors: Array = []         ## the front doors of the coaches somebody gets off
var _riders: Array = []        ## {seat (their seated self), g (their walking one), way, len, s, v, at}
var _black: ColorRect
var _layer: CanvasLayer
var _skip: Label
var _skip_t := 0.0
var _line := -1
var _station: Transform3D      ## the station's space
var _in := false               ## at the station
var _up := false               ## out of the seat
var _way_s := 0.0
var _rest := {}                ## the arms' joints hanging: reach_arm turns them, and they start the walk from here
var _way_len := 0.0


func _init(world_: World) -> void:
	name = "Arrival"
	world = world_
	player = world_.player


func _ready() -> void:
	process_priority = -1   # the snow keeps out of the coach where it is now, not a frame ago
	GameState.arriving = true
	GameState.ui_open = true
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Sfx.radio(-1)
	_way_len = length_of(WAY)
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


## The open snow under the bridge, filled: groves of pines, big in the middle and small at the edge, with glades between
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
	var space: PhysicsDirectSpaceState3D = world.road.get_world_3d().direct_space_state
	var back := world.road.global_transform.affine_inverse()
	var keep: Array[AABB] = []   # none in the carnival or among the balloons
	for nm in ["Carnival", "BalloonField"]:
		var box := AABB()
		for mi: MeshInstance3D in world.road.get_node(nm).find_children("*", "MeshInstance3D", true, false):
			var b := mi.global_transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		keep.append(box.grow(7.0))
	var grove := FastNoiseLite.new()   # where the woods are thick
	grove.seed = 7
	grove.frequency = 0.011
	var sort := FastNoiseLite.new()    # and what grows there
	sort.seed = 21
	sort.frequency = 0.017
	var pines := {}
	var others := {}   ## a mesh's name -> [Transform3D]
	var stand := {}    ## 4 m cells taken, so no two trunks touch
	for i in line.size():
		for _n in WOODS:
			var turn := rng.randf() * TAU
			var at := line[i] + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(26.0, 260.0)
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
			if hit.is_empty() or not (String(hit.collider.name).contains("terrain") or String(hit.collider.name).begins_with("Road_apron")) or hit.normal.y < 0.8 or hit.position.y > line[i].y - 2.0 or keep.any(func(b: AABB): return b.has_point(hit.position)):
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
	train.clear = true
	train._glass.metallic_specular = 0.0   # or the lamps' reflections hang in the sky like two suns
	for i in range(1, train.cars.size()):
		var c: Node3D = train.cars[i].node
		for z in [-2.32, 0.0, 2.32]:
			var o := OmniLight3D.new()
			o.light_color = Color(1, 0.74, 0.44)
			o.omni_range = 3.4
			o.position = Vector3(0, 2.75, z)   # well under the ceiling: up by the lamp it burned the boards white
			c.add_child(o)
			_lamps.append(o)
			if i != 2:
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
	var cab := OmniLight3D.new()   # and the driver's face in the cab
	cab.light_color = Color(1, 0.76, 0.48)
	cab.light_energy = 0.5   # by day: at 1.1 it burned their face white
	cab.omni_range = 1.9
	cab.position = Vector3(0.75, 2.95, 2.45)
	train.cars[0].node.add_child(cab)
	for q in RIDERS:
		_ride_along(q)
	_coach = train.cars[2].node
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
	sky = IntroSky.new(self)
	add_child(sky)
	_view()


## One of RIDERS in their seat, and waiting out of sight the same person on their feet, if this is their stop.
func _ride_along(q: Array) -> void:
	var c: Node3D = train.cars[q[1]].node
	var seat := (load("res://assets/models/riders/lap_%s.scn" % q[0]) as PackedScene).instantiate() as Node3D
	seat.position = Vector3(0.68 * q[2], 1.60, -2.60 + 1.16 * q[3])
	seat.rotation.y = PI
	c.add_child(seat)
	var out := {"seat": seat, "g": null, "s": 0.0, "v": 0.0, "at": q[4]}
	_riders.append(out)
	if q[4] == 0.0:
		return
	var g := Guest.new()
	g.data = {"look": {"tripo": q[0], "coat": 0x8E3B35}, "key": q[0], "name": q[0]}
	g.visible = false
	world.road.add_child(g)
	g.build()
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var door := Vector3(train.cars[q[1]].node.position.z - train.cars[2].node.position.z, 0, 0)   # that coach's, from the keeper's
	var aside := Vector3(0, 0, 0.35 * (_riders.size() % 3 - 1))
	var way: Array = [AISLE + door + Vector3(1.0 + q[4] * 0.35, 0, 0)]
	for i in 6:
		way.append(WAY[i] + door)
	way.append(Vector3(way[-1].x - 0.9, Station.DECK, 3.3))   # past the keeper, on the track's side
	for p: Vector3 in TO_TOWN:
		way.append(p + aside)
	out.merge({"g": g, "way": way, "len": length_of(way)}, true)


static func length_of(way: Array) -> float:
	var l := 0.0
	for i in range(1, way.size()):
		l += way[i].distance_to(way[i - 1])
	return l


func _process(dt: float) -> void:
	if train == null:
		return
	if _up:
		_others(dt)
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
	sky.step(dt)
	_letter(dt)
	_skip_t = maxf(0.0, _skip_t - dt)
	_skip.modulate.a = clampf(_skip_t * 2.0, 0.0, 1.0)
	if t >= ends():
		finish()


## The afternoon over the valley; 8 PM, the first night's hour, at the station.
func _hour() -> float:
	return lerpf(14.6, 15.6, clampf(t / RIDE, 0.0, 1.0)) if t < RIDE else 20.0


func stopped() -> float:
	return RIDE + BRAKE


## When the keeper has walked to the end of WAY.
func ends() -> float:
	return stopped() + 1.0 + DOOR * 0.6 + _way_len / WALK + EASE


func _move(was: float) -> void:
	if t < RIDE:
		train.u = RIDE_FROM + t * ValleyTrain.SPEED
		if was < SHOTS[1] and t >= SHOTS[1]:
			train.whistle.volume_db = -9.0
			train.whistle.play()
	else:
		if not _in:   # straight out of the tunnel to the buffer stop
			_to_station()
		var k := clampf((t - RIDE) / BRAKE, 0.0, 1.0)
		train.u = _stop_u() - BRAKE_M * (1.0 - k) * (1.0 - k)
	train.show_at()
	Snowfall.dry[self] = [(_coach.global_transform.translated_local(Vector3(0, 2.3, 0))).affine_inverse(), Vector3(1.12, 1.6, 4.0)]   # no flakes in the coach
	var pace := 1.0 - clampf((t - RIDE) / BRAKE, 0.0, 1.0)
	train.roll.pitch_scale = lerpf(0.55, 1.0, pace)
	train.roll.volume_db = linear_to_db(maxf(0.0001, (0.16 if t < SHOTS[2] else 0.26) * clampf(pace * 3.0, 0.0, 1.0)))
	if _in:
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
		for d: Node3D in _doors:
			d.position.x = 0.70 * o * o * (3.0 - 2.0 * o)
		_walk()


## The same train on the station's line.
func _to_station() -> void:
	_in = true
	var inv := train.global_transform.affine_inverse()
	train.track = PackedVector3Array([inv * (_station * Vector3(100.0, Station.TRACK.y, Station.TRACK.z)), inv * (_station * Vector3(-30.0, Station.TRACK.y, Station.TRACK.z))])
	train.track_s = PackedFloat32Array([0.0, 130.0])
	train.mouths = Vector2(100.0 - Station.MOUTH, 130.0)
	train.steam.restart()


func _stand() -> void:
	_up = true
	for i in [1, 2, 3]:
		_doors.append(train.cars[i].node.find_child("CoachDoor", true, false))
	for q in _riders:
		if q.g:
			q.seat.visible = false
			q.g.visible = true
			q.g.process_mode = Node.PROCESS_MODE_INHERIT
	body.reparent(world.road, false)
	body.person.pose_sit(false)
	body.torso.rotation = Vector3.ZERO
	body.head.rotation = Vector3.ZERO
	for j: Node3D in _rest:
		j.quaternion = _rest[j]
	body.person._gaiter().st.out = 0.0   # toes straight ahead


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
	body.person._gaiter().walk(get_process_delta_time(), pace)
	if int(s / 0.62) != int(_way_s / 0.62):
		Sfx.step(at)
	_way_s = s


func _along(s: float, way: Array = WAY) -> Vector3:
	for i in range(1, way.size()):
		var l: float = way[i].distance_to(way[i - 1])
		if s <= l:
			return way[i - 1].lerp(way[i], s / l)
		s -= l
	return way[-1]


## The others who get off: down the steps, past the keeper and away into town, on after the game is the player's. Nobody walks into them.
func _others(dt: float) -> void:
	var on := t - stopped() - 1.0
	var me := _station.affine_inverse() * (player if done else body as Node3D).global_position
	for q in _riders:
		var g: Guest = q.g
		if g == null:
			continue
		var at := _along(q.s, q.way)
		var to := (_along(minf(q.s + 0.4, q.len), q.way) - _along(maxf(0.0, q.s - 0.1), q.way)) * Vector3(1, 0, 1)
		var off := (me - at) * Vector3(1, 0, 1)
		var blocked := done and off.length() < 1.3 and off.dot(to) > 0.0
		q.v = move_toward(q.v, 0.0 if blocked or on < q.at else WALK, dt * 1.6)
		q.s += q.v * dt
		if q.s >= q.len:   # round the bend, 50 m off
			g.queue_free()
			q.g = null
			continue
		at = _along(q.s, q.way)
		if at.x < TO_TOWN[2].x:
			at.y = _floor(at)
		g.global_position = _station * at
		g.global_rotation.y = _station.basis.get_euler().y + (atan2(to.x, to.z) if q.s < 0.05 else lerp_angle(g.global_rotation.y - _station.basis.get_euler().y, atan2(to.x, to.z), minf(1.0, dt * 6.0)))
		g._gaiter().walk(dt, q.v)


## The pavement's height there (station space).
func _floor(p: Vector3) -> float:
	var from := _station * (p + Vector3.UP * 1.5)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0)
	var skip: Array[RID] = []
	for _k in 4:
		ray.exclude = skip
		var hit: Dictionary = train.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
			return (_station.affine_inverse() * (hit.position as Vector3)).y
		skip.append(hit.rid)
	return p.y


## A point `s` m along the viaduct, `out` m off it toward the inn, `up` over the rails.
func _beside(s: float, out: float, up: float) -> Vector3:
	return train.to_global(train.point(s) + (train.point(s + 2.0) - train.point(s - 2.0)).cross(Vector3.UP).normalized() * out + Vector3.UP * up)


func _look(eye: Vector3, at: Vector3, fov: float) -> void:
	cam.look_at_from_position(eye, at, Vector3.UP)
	cam.fov = fov


## Which of SHOTS it is.
func shot() -> int:
	var i := SHOTS.size() - 1
	while i > 0 and t < SHOTS[i]:
		i -= 1
	return i


func _view() -> void:
	var c := _coach.global_transform
	var i := shot()
	var from: float = SHOTS[i]
	var till: float = SHOTS[i + 1] if i + 1 < SHOTS.size() else RIDE
	var k := clampf((t - from) / (till - from), 0.0, 1.0)
	var dark := clampf(1.0 - t / 2.0, 0.0, 1.0)
	train.close_up(i not in OUTSIDE)
	var by_day := smoothstep(0.05, 0.25, NightSky.sun_direction(NightClock.sky_hour()).y)   # the lamps carry the coach at dusk, the windows by day
	for l in _lamps:
		l.light_energy = lerpf(0.36, 0.2, by_day)
	for l in _pools:
		l.light_energy = lerpf(1.7, 1.1, by_day)
	for l in _windows:
		l.light_energy = lerpf(0.08, 0.5, by_day)
	_side.visible = i == 2 and t < RIDE
	_side.light_energy = 1.3
	var night_sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	if night_sky:
		if _reach < 0.0:
			_reach = night_sky.sun.directional_shadow_max_distance   # the Shadows setting's own
		night_sky.sun.directional_shadow_max_distance = SHADOW[i] if t < RIDE and Quality.pick("q_shadow") > 0 else _reach
	RenderingServer.global_shader_parameter_set("snow_dunes", 1.0 if t < RIDE else 0.0)
	if _woods:
		_woods.visible = t < RIDE
	if t < RIDE:
		body.visible = i != 4
		match i:
			0:   # over the valley, the train on the viaduct
				_look(_beside(RIDE_FROM + 95.0, 62.0 - 10.0 * k, 7.0), _coach.global_position + Vector3.UP * 1.0, 46.0)
			1:   # keeping pace with the engine, the driver at the window of the cab
				var e: Transform3D = train.cars[0].node.global_transform
				_look(e * Vector3(lerpf(6.4, 4.0, k), lerpf(2.7, 2.9, k), lerpf(-1.0, 1.6, k)), e * Vector3(0.8, 2.4, lerpf(2.4, 3.5, k)), 46.0)
			2:   # at the keeper's window, coming closer
				_look(c * Vector3(lerpf(5.2, 2.9, k), lerpf(2.9, 2.5, k), lerpf(-3.0, -1.5, k)), c * Vector3(0.8, 2.25, -0.35), 42.0)
			3:   # inside, over the aisle
				_look(c * Vector3(-0.62, 2.62, lerpf(1.25, 0.75, k)), c * Vector3(0.95, 2.22, -0.75), 58.0)
			4:   # what they see
				var turn := lerpf(-0.75, 0.15, k * k * (3.0 - 2.0 * k))
				var eye := Vector3(0.72, 2.33 + sin(t * 9.0) * 0.003, -0.42)
				_look(c * eye, c * (eye + Vector3(1.0, -0.05, turn)), 62.0)
				dark = clampf((t - RIDE + 1.0) / 0.9, 0.0, 1.0)
	else:
		var s := _station
		var off := t - stopped() - 1.0
		dark = clampf(1.0 - (t - RIDE - 0.7) / 0.9, 0.0, 1.0)
		body.visible = true
		if t < RIDE + INSIDE:   # the station's lamps going by the window
			_look(c * Vector3(-0.35, 2.62, 1.0), c * Vector3(1.3, 2.2, -0.9), 58.0)
		elif off < 0.0:   # from the platform as it comes to a stand
			var q := smoothstep(INSIDE, BRAKE, t - RIDE)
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
	sky.queue_free()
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
		var night_sky := get_tree().get_first_node_in_group("night_sky") as NightSky
		if night_sky and _reach >= 0.0:
			night_sky.sun.directional_shadow_max_distance = _reach
		NightClock.hold = -1.0
		GameState.arriving = false
	RenderingServer.global_shader_parameter_set("snow_dunes", 0.0)
	if is_instance_valid(_woods):
		_woods.queue_free()
	for q in _riders:
		if is_instance_valid(q.g):
			q.g.queue_free()
	if is_instance_valid(train):
		train.queue_free()
