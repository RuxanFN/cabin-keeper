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
## name, seconds, whose space ("town": Main Street's, "": the inn's, "train": m along the line from the engine, m out toward the
## inn, m up), the eye's way as a curve's three points, the gaze at the start and end, fov, the train's start past its mouth
const SHOTS := [
	["inn", 24.0],
	["train", 15.0, "", [Vector3(150, 62, 60), Vector3(155, 60, 40), Vector3(160, 58, 20)], [Vector3(235, 44, 10), Vector3(235, 44, 30)], 45.0, 200.0],
	["town", 16.0, "town", [Vector3(10, 34, 60), Vector3(20, 30, 50), Vector3(34, 26, 38)], [Vector3(66, 2, -18), Vector3(70, 2, -20)], 50.0],
	["valley", 16.0, "", [Vector3(40, 20, 90), Vector3(50, 14, 100), Vector3(60, 8, 110)], [Vector3(80, -15, 166), Vector3(85, -15, 180)], 50.0],
]

var title: Node3D
var cam: Camera3D
var world: World
var at := 0               ## the shot showing
var t := 0.0              ## s into it
var train: ValleyTrain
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


## The road and the town are in and everything has settled: there is more than the inn to show.
func ready_to_fly() -> bool:
	return train != null


func _process(dt: float) -> void:
	if train == null:
		if world._road_in:
			world._road_in.visible = false   # it comes in at the first cut, not over the inn's ridge while you look
		if world.road and world.town and world._reveal.is_empty():
			_settle()
		return
	t += dt
	if train.running:
		train.u = minf(train.u + ValleyTrain.SPEED * dt, train.u_end)
		train.show_at()
	if at > 0:
		_fly(clampf(t / SHOTS[at][1], 0.0, 1.0))
	if t > SHOTS[at][1] - DIP and not _cutting and title.far <= 0.0:
		cut((at + 1) % SHOTS.size())


func _settle() -> void:
	train = world.road.find_children("*", "ValleyTrain", true, false)[0]
	train.set_process(false)   # its timetable has no train while the hour is held
	for l: Light3D in world.find_children("*", "Light3D", true, false):
		if l.distance_fade_enabled:
			_lamps.append([l, l.distance_fade_begin])
	world.road.visible = false


## To shot `i` through the dark.
func cut(i: int) -> void:
	_cutting = true
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, DIP)
	await tw.finished
	place(i)
	var smooth := 0
	var waited := 0.0
	while smooth < 6 and waited < HELD_MAX:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var took := (Time.get_ticks_usec() - t0) / 1000000.0
		waited += took
		smooth = smooth + 1 if took < 0.04 else 0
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
	train._stop()
	if s.size() > 6:
		train.dir = 1
		train.start(false)
		train.u += s[6]
		train.show_at()
	cam.fov = s[5] if air else 68.0
	if air:
		_fly(0.0)


func _fly(k: float) -> void:
	var s: Array = SHOTS[at]
	var e: Array = s[3]
	var eye: Vector3 = e[0].lerp(e[1], k).lerp(e[1].lerp(e[2], k), k)
	var on: Vector3 = s[4][0].lerp(s[4][1], k)
	if s[2] == "town":
		eye = world.town.global_transform * eye
		on = world.town.global_transform * on
	elif s[2] == "train":
		eye = _by(eye)
		on = _by(on)
	cam.look_at_from_position(eye, on)


func _by(p: Vector3) -> Vector3:
	var s := clampf(train.u + p.x, 1.0, train.track_s[-1] - 1.0)
	var way := (train.point(s + 4.0) - train.point(s - 4.0)).normalized()
	return train.to_global(train.point(s) + way.cross(Vector3.UP).normalized() * p.y + Vector3.UP * p.z)


# --- checks and pictures ---

func _settled() -> void:
	while not ready_to_fly():
		await get_tree().process_frame


func shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _settled()
	set_process(false)
	# DEV LOOP
	print("DRONE READY")
	var last := ""
	while true:
		await get_tree().create_timer(0.3).timeout
		var txt := FileAccess.get_file_as_string(dir.path_join("try.json"))
		if txt == last or txt == "":
			continue
		last = txt
		var d = JSON.parse_string(txt)
		if d == null: continue
		if d.has("quit"):
			get_tree().quit()
			return
		if d.has("info"):
			var c := cam.global_position
			print("town_at ", world.town.global_transform)
		title._ui.visible = d.get("ui", true)
		NightClock.hold = d.get("hour", 21.5)
		GameState.n.event = d.get("event", "clear")
		NightSky.cloud_hold = 0.0 if d.get("event", "clear") == "clear" else -1.0
		for q in d.shots:
			place(1)
			train._stop()
			if q.has("train"):
				train.dir = int(q.get("dir", 1))
				train.start(false)
				train.u += q.train
				train.show_at()
			var v := func(a): return Vector3(a[0], a[1], a[2])
			var e: Vector3 = v.call(q.eye)
			var o: Vector3 = v.call(q.at)
			if q.get("space", "") == "town":
				e = world.town.global_transform * e
				o = world.town.global_transform * o
			elif q.get("space", "") == "train":
				e = _by(e)
				o = _by(o)
			elif q.get("space", "").begins_with("pass"):
				var px: Transform3D = world.road.global_transform * world.road.pass_views[int(q.space.right(1))]
				e = px * e
				o = px * o
			cam.fov = q.get("fov", 50)
			title.get_node("WorldEnvironment").environment.tonemap_exposure = q.get("exp", 1.35)
			if q.has("hour"): NightClock.hold = q.hour
			cam.look_at_from_position(e, o)
			await get_tree().create_timer(q.get("wait", 2.5)).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			img.save_jpg(dir.path_join(q.name + ".jpg"), 0.9)
			print("SAVED ", q.name, " fps ", Engine.get_frames_per_second(), " eye ", e)
		print("BATCH DONE")
