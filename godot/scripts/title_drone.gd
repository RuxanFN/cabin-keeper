extends Node
## The menu's drone shots (Kevin, 2026-12-25): the inn, then the train, the town and the valley, round and round, always at
## night. The road and the town are the game's own zones, streamed in by a World behind the inn's first shot, so everything
## is live. A cut dips through the dark under the menu, and waits there until the frames run smoothly.
## title.gd loads this by its path, a moment after the menu is up: by class name the title would load the whole game first.
## `-- --title --drone-shots <dir>` saves the start, middle and end of every shot. `check()` runs in `--title --check`.

const DIP := 0.7          ## s into the dark, and out of it
const HELD_MAX := 4.0     ## the longest the dark waits for smooth frames
const LAMPS := 260.0      ## m a lamp shines from the air; PerfTune fades them at 45
const SHADOWS := 160.0    ## m the moon's shadows reach from the air; 45 at the inn
const EVERY := 0.04       ## s a frame may take to count as smooth
## name, seconds, whose space ("town": Main Street's; "line": m along the railway from the first tunnel, m out toward the inn,
## m up; "": the world's), the eye's way (a curve's three points), the gaze at the start and end, fov, and where the train is
## at the start (m out of the tunnel). The menu covers the left third, so what a shot shows stands in the middle and right.
const BOW := Vector3(0.34, 0.87, 2.42)   ## where he stands on the trawler (build_village.py: the foredeck, its bow +Z), beside the rope that runs down the middle to the stem
const OVER := 0.0                        ## he faces straight out over the bow (Kevin)
const LANTERN := Vector3(0.24, 0.87, 2.82)   ## on the deck before him: a dark coat on a dark lake does not read without it
const SHOTS := [
	["inn", 26.0],   # title.gd _drift
	["train", 15.0, "line", [Vector3(415, 62, -15), Vector3(405, 60, -14), Vector3(395, 57, -12)], [Vector3(300, 20, 27), Vector3(306, 18, 23)], 60.0, 245.0],
	["town", 16.0, "town", [Vector3(84, 19, 30), Vector3(78, 16, 23), Vector3(74, 15, 18)], [Vector3(53, 11, -50), Vector3(56, 9, -50)], 50.0],
	["lights", 18.0, "", [Vector3(82, -9, 199), Vector3(80, -10, 195), Vector3(78, -10.5, 191)], [Vector3(84, -9, 130), Vector3(88, 14, 130)], 60.0],
	["falls", 15.0, "town", [Vector3(48, 15, -76), Vector3(46, 16, -86), Vector3(42, 19, -98)], [Vector3(26, 26, -150), Vector3(28, 30, -150)], 60.0],
	["pass", 15.0, "line", [Vector3(330, 30, -2), Vector3(341, 25, 0), Vector3(352, 20, 2)], [Vector3(240, 18, 12), Vector3(290, 8, 9)], 48.0, 200.0],
]

var title: Node3D
var cam: Camera3D
var world: World
var at := 0               ## the shot showing
var t := 0.0              ## s into it
var train: ValleyTrain
var fisher: Guest         ## Elias on the trawler's bow, in the lights' shot (Kevin, 2026-12-26)
var _fishing := {}        ## his TownIdle dictionary
var _dark: ColorRect
var _cutting := false
var _lamps: Array = []    ## [light, its fade's start]
var _keep: Array = []     ## the zones' files, so the inn's World need not read them again


func _init(title_: Node3D, cam_: Camera3D, dark: ColorRect) -> void:
	name = "Drone"
	title = title_
	cam = cam_
	_dark = dark


func _ready() -> void:
	world = World.new(null, null)
	world.keep_town = true
	add_child(world)


func _process(dt: float) -> void:
	t += minf(dt, 0.034)   # after a slow frame the camera goes on where it was, never jumps
	if train == null:
		if world._road_in:
			world._road_in.visible = false   # it comes in at the first cut, not over the inn's ridge while you look
		if world.road and world.town and world._reveal.is_empty():
			_settle()
		return
	if at > 0:
		_fly()
	if t > SHOTS[at][1] - DIP and not _cutting and not title._busy:
		cut((at + 1) % SHOTS.size())


func _settle() -> void:
	train = world.road.find_children("*", "ValleyTrain", true, false)[0]
	train.set_process(false)   # its timetable has no train while the hour is held
	for l: Light3D in world.find_children("*", "Light3D", true, false):
		if l.distance_fade_enabled:
			_lamps.append([l, l.distance_fade_begin])
	world.road.visible = false


## Behind the splash: every shot drawn once, or its first frames held the menu up at the cut.
func warm() -> void:
	for i in range(SHOTS.size() - 1, -1, -1):   # the inn last: it stays
		place(i)
		for k in 3:
			await get_tree().process_frame
			if world == null:
				return


## To shot `i` through the dark.
func cut(i: int) -> void:
	_cutting = true
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, DIP)
	await tw.finished
	if world == null:   # a game began to load meanwhile (leave)
		return
	place(i)
	var smooth := 0
	var waited := 0.0
	while smooth < 6 and waited < HELD_MAX:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var took := (Time.get_ticks_usec() - t0) / 1000000.0
		waited += took
		smooth = smooth + 1 if took < EVERY else 0
		t = 0.0
	create_tween().tween_property(_dark, "color:a", 0.0, DIP)
	_cutting = false


## The camera, the light and the train as shot `i` starts.
func place(i: int) -> void:
	at = i
	t = 0.0
	var s: Array = SHOTS[i]
	var air := i > 0
	world.road.visible = true
	world.town.visible = air
	var sun: DirectionalLight3D = title.get_node("Sun")
	sun.directional_shadow_max_distance = SHADOWS if air else 45.0
	for l in _lamps:
		if is_instance_valid(l[0]):
			l[0].distance_fade_begin = LAMPS if air else l[1]
	GameState.n.event = "clear" if air else title.weather   # the valley and the northern lights need a clear night
	NightSky.cloud_hold = 0.0 if GameState.n.event == "clear" else -1.0
	train._stop()
	if s.size() > 6:
		train.dir = 1
		train.start(false)
	if s[0] == "lights" and fisher == null:
		_man_the_bow()
	if air:
		cam.fov = s[5]
		_fly()
	else:
		title._drift(title._t)


## Elias fishing off the trawler: her child, so he rides the waves with her.
func _man_the_bow() -> void:
	fisher = Guest.new()
	fisher.data = {"look": TownFolk.everyone().filter(func(f): return f.key == "elias")[0].look, "key": "bow", "name": "", "role": ""}
	world.road.village.trawler().add_child(fisher)
	fisher.build(true)
	fisher.remove_from_group("guests")
	fisher.stand_still()
	fisher.position = BOW
	fisher.rotation.y = OVER
	_fishing = TownIdle.fresh()
	_fishing.water = Lake.Y
	_fishing.out = OVER
	TownHold.give(fisher, _fishing, "rod")
	var rod: Node3D = _fishing.prop.get_node("Item")
	rod.scale.z = 2.0   # the ice rod is a short one: a boat's, that shows from across the water
	var line: CylinderMesh = rod.get_node("Line").mesh
	line.top_radius = 0.004
	line.bottom_radius = 0.004
	var lantern := Hands.clone_item("Item_lantern")
	lantern.position = LANTERN
	fisher.get_parent().add_child(lantern)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 1.1
	glow.omni_range = 4.5
	glow.position = LANTERN + Vector3(0.3, 0.6, 0.25)   # a little out from it: it reaches his face and coat
	fisher.get_parent().add_child(glow)


func _physics_process(dt: float) -> void:
	if fisher and SHOTS[at][0] == "lights":
		TownIdle.tick(fisher, _fishing, dt, "stand", null)


## Where shot `at` has the camera and the train, `t` seconds in.
func _fly() -> void:
	var s: Array = SHOTS[at]
	var k := clampf(t / s[1], 0.0, 1.0)
	if s.size() > 6:
		train.u = train.mouths.x + s[6] + t * ValleyTrain.SPEED
		train.show_at()
	var e: Array = s[3]
	var eye: Vector3 = e[0].lerp(e[1], k).lerp(e[1].lerp(e[2], k), k)
	var on: Vector3 = s[4][0].lerp(s[4][1], k)
	if s[2] == "town":
		eye = world.town.global_transform * eye
		on = world.town.global_transform * on
	elif s[2] == "line":
		eye = _by_line(eye)
		on = _by_line(on)
	cam.look_at_from_position(eye, on)


func _by_line(p: Vector3) -> Vector3:
	var s := train.mouths.x + p.x
	var way := (train.point(s + 4.0) - train.point(s - 4.0)).normalized()
	return train.to_global(train.point(s) + way.cross(Vector3.UP).normalized() * p.y + Vector3.UP * p.z)


## A game is loading (loading_screen.gd): the zones go before it builds its own. What a worker is still building, it takes over.
func leave() -> void:
	set_process(false)
	for q in [world._road_pieces, world._pieces]:   # still out of the tree
		for pc in q:
			pc[1].free()
		q.clear()
	world.free()
	world = null


func _exit_tree() -> void:
	if world:   # the game is closing: a zone still being built on a worker crashed it
		World.stop()


# --- checks and pictures ---

## Every shot, at its start, middle and end: by night, clear of walls and the ground, and the train where it should be.
func check() -> String:
	while train == null:
		await get_tree().process_frame
	set_process(false)
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.8
	for i in range(1, SHOTS.size()):
		place(i)
		var from := cam.global_position
		var seen := fisher != null and cam.is_position_in_frustum(fisher.global_position)
		for k in [0.0, 0.5, 1.0]:
			t = k * SHOTS[i][1]
			_fly()
			ball.transform.origin = cam.global_position
			await get_tree().physics_frame
			await get_tree().physics_frame
			var hit := cam.get_world_3d().direct_space_state.intersect_shape(ball, 1)
			if not hit.is_empty():
				return "drone shot '%s' runs into %s %.0f%% of the way" % [SHOTS[i][0], hit[0].collider.get_path(), k * 100.0]
			if NightSky.sun_direction(NightClock.sky_hour()).y > -0.3 or NightSky.aurora_tonight() < 1.0:
				return "drone shot '%s' is not on a clear night with the northern lights" % SHOTS[i][0]
			if SHOTS[i].size() > 6 and (not train.cars[0].node.visible or not cam.is_position_in_frustum(train.cars[-1].node.global_position)):
				return "drone shot '%s' does not see the train" % SHOTS[i][0]
		if SHOTS[i][0] == "lights" and (fisher == null or _fishing.hold != "rod" or not seen):
			return "nobody fishes off the trawler's bow in the lights' shot"
		if from.distance_to(cam.global_position) < 3.0:
			return "drone shot '%s' stands still" % SHOTS[i][0]
	await cut(0)   # and back to the inn by the real way
	if at != 0 or train.running or GameState.n.event != title.weather:
		return "the drone shots do not come back to the inn"
	set_process(true)
	return ""


func shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	while train == null:
		await get_tree().process_frame
	set_process(false)
	for i in SHOTS.size():
		place(i)
		await get_tree().create_timer(1.5).timeout
		for k in 3:
			t = k * 0.5 * SHOTS[i][1]
			if i > 0:
				_fly()
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(dir.path_join("%d_%s_%d.jpg" % [i, SHOTS[i][0], k]), 0.92)
		print("saved drone shot ", SHOTS[i][0])
	get_tree().quit()
