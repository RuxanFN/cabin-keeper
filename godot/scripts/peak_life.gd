class_name PeakLife
extends Node3D
## The far peaks come alive on the drive (2.0, mountain_road.gd adds one): lenticular caps sat on a few summits, plumes of
## spindrift streaming off the crests in the wind, mist pooling in the valley as the night goes on, a fire lookout's lamp, far
## cabin windows and a car's lights crawling up a switchback after dark, and now and then an avalanche on a far face, its rumble
## arriving late. Alpenglow on the snow is vista.gdshader (ck_alpen), the northern lights sky.gdshader (both set in sky.gd).
## Everything is placed on the range meshes themselves (road_vista.glb Vista_ridge*), so a rebuilt range carries it along.
## Dev: `-- --road --mtn --shot <dir> [--hour 18.3] [--aurora] [--avalanche]` (mountain_road.gd shot_list).

const CLOUD := preload("res://shaders/far_cloud.gdshader")
const LIGHT := preload("res://shaders/far_light.gdshader")
const CELL := 20.0               ## the height lookup's grid (m)
const PRIORITY := -1             ## after the far ranges (mountain_road.VISTA_PRIORITY), before anything near
const SOUND := 343.0             ## m/s: the avalanche is seen first, heard later
const AVALANCHE_ODDS := 0.4      ## chance of one on a day's drive
const CAR_EVERY := Vector2(50, 110)   ## seconds between the far car's climbs
const CAR_TAKES := 55.0          ## seconds for one climb

var road: Node3D
var valley: Vector3                 ## the frozen lake's centre (mountain_road.VALLEY)
var summits: Array[Vector3] = []    ## the highest points of the near ranges, highest first (road space)
var caps: Array[Node3D] = []           ## each a bank of puffs
var plumes: Array[MeshInstance3D] = []
var mist: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = []   ## the lookout's lamp and the far cabins' windows
var car_path: Array[Vector3] = []       ## the far switchback, foot to top
var car: MeshInstance3D
var avalanche_at := -1.0                ## seconds into the drive it starts (< 0 none today)
var avalanche_path: Array[Vector3] = []
var avalanche_t := -1.0                 ## < 0 not yet, then seconds since it broke away
var puffs: Array = []                   ## [node, born, at, grow]
var rumbled := false
var _grid := {}                         ## Vector2i -> PackedVector3Array of range vertices
var _t := 0.0
var _car_next := 8.0
var _car_k := -1.0
var _car_up := true
var _cap_amt := 0.0
var _mats: Array[ShaderMaterial] = []   ## every cloud material, for the tint
var _task := -1                         ## the worker scanning the ranges (_ready), until _build has run


func _init(road_: Node3D, valley_: Vector3) -> void:
	road = road_
	valley = valley_
	name = "PeakLife"


func _ready() -> void:
	var meshes := []   # [mesh, transform in road space]: read here, scanned on a worker thread (about 100 ms of vertices)
	for mi in road.find_children("Vista_ridge*", "MeshInstance3D", true, false):
		if mi.name in [&"Vista_ridgeP", &"Vista_ridge0", &"Vista_ridge1"]:
			meshes.append([mi.mesh, road.global_transform.affine_inverse() * mi.global_transform])
	if meshes.is_empty():
		return
	var path: Array[Vector3] = road.path
	_task = WorkerThreadPool.add_task(func():
		for e in meshes:
			_index(e[0], e[1])
		_find_summits(path)
		_build.call_deferred())   # deferred calls run even while the tree is paused (the shot runner pauses it)


## Once the scan is done: the clouds, the mist and the lights (main thread, cheap).
func _build() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var rng := DriveSeed.rng("peaks")
	_build_caps(rng)
	_build_plumes()
	_build_mist()
	_build_lights(rng)
	if "--avalanche" in OS.get_cmdline_user_args():
		avalanche_at = 1.0
	elif rng.randf() < AVALANCHE_ODDS:
		avalanche_at = rng.randf_range(15.0, 45.0)
	if is_inside_tree() and not summits.is_empty():
		_tick(0.0)


## Every vertex of a range into the lookup grid (road space).
func _index(mesh: Mesh, xf: Transform3D) -> void:
	for si in mesh.get_surface_count():
		var vs: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in vs:
			var p := xf * v
			var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			if not _grid.has(c):
				_grid[c] = PackedVector3Array()
			_grid[c].append(p)


## The ground of the near ranges under (x, z): the vertices within 30 m, weighted to the nearest, or NAN off the ranges.
## `top` instead takes the highest of them: a light set on that never sinks into a crest between vertices.
func height_at(x: float, z: float, top := false) -> float:
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var w := 0.0
	var h := 0.0
	var hi := -INF
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for p in _grid.get(c + Vector2i(dx, dz), PackedVector3Array()):
				var d2: float = (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)
				if d2 < 900.0:
					var k := 1.0 / (d2 + 4.0)
					w += k
					h += p.y * k
					hi = maxf(hi, p.y)
	if w == 0.0:
		return NAN
	return hi if top else h / w


## The peaks that stand tallest as seen from the road (height over distance to the nearest stretch of it), at least 150 m apart:
## the near ranges' crests, not the far ring's taller summits hidden behind them.
func _find_summits(path: Array[Vector3]) -> void:
	var probe: Array[Vector3] = []
	for i in range(0, path.size(), 10):
		probe.append(path[i])
	if probe.is_empty():
		return
	var scored := []
	for c in _grid:
		var p := Vector3(0, -INF, 0)   # each cell's highest point only
		for q: Vector3 in _grid[c]:
			if q.y > p.y:
				p = q
		if p.y < 40.0:
			continue
		var best := INF
		var by := 0.0
		for q in probe:
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < best:
				best = d
				by = q.y
		if best > 250.0:   # not right over the road's shoulder
			scored.append([(p.y - by) / best, p])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	for e in scored:
		if summits.size() >= 8:
			break
		var p: Vector3 = e[1]
		var ok := true
		for s in summits:
			if Vector2(s.x - p.x, s.z - p.z).length() < 150.0:
				ok = false
				break
		if ok:
			summits.append(p)


func _cloud_mat(kind: int, seed_: float, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOUD
	m.render_priority = PRIORITY
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", seed_)
	m.set_shader_parameter("glow_k", glow)
	_mats.append(m)
	return m


func _quiet(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 200.0


## Cloud caps: on a still day one to three summits wear a long soft bank of puffs (stretched billboards), sat low enough that
## the summit pokes into it; on a windy day none (the wind tears them into plumes). The far ranges draw simplified at a
## distance (mesh LODs), so the bank sits a little under the full-detail summit vertex.
func _build_caps(rng: RandomNumberGenerator) -> void:
	var n := rng.randi_range(0, 3)
	for i in mini(n, summits.size()):
		var s := summits[i]
		var cap := Node3D.new()
		cap.position = s + Vector3(0, -12.0, 0)
		cap.rotation.y = rng.randf() * TAU
		add_child(cap)
		var r := rng.randf_range(70.0, 110.0)
		for k in 9:
			var u := (float(k) / 8.0) * 2.0 - 1.0
			var q := QuadMesh.new()
			q.size = Vector2(1, 1)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			var m := _cloud_mat(2, rng.randf() * 40.0, 0.8)
			m.set_shader_parameter("stretch", rng.randf_range(2.0, 2.8))
			mi.material_override = m
			mi.position = Vector3(u * r, (1.0 - u * u) * r * 0.12 + rng.randf_range(-4, 4), rng.randf_range(-12, 12))
			mi.scale = Vector3.ONE * r * (0.55 - 0.25 * u * u) * rng.randf_range(0.85, 1.15)
			_quiet(mi)
			cap.add_child(mi)
		caps.append(cap)


## Plumes of spindrift off the four tallest crests: quads turned to the camera about the wind's line each frame.
func _build_plumes() -> void:
	for i in mini(4, summits.size()):
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.center_offset = Vector3(0.5, 0, 0)   # u runs from the crest downwind
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _cloud_mat(1, float(i) * 7.3, 0.6)
		mi.position = summits[i] + Vector3.UP * 2.0
		_quiet(mi)
		add_child(mi)
		plumes.append(mi)


## Mist over the valley's lake: three thin sheets that thicken from dusk to the small hours, and part round the car down there.
func _build_mist() -> void:
	var v := valley
	for i in 3:
		var pm := PlaneMesh.new()
		pm.size = Vector2(150.0 - i * 22.0, 150.0 - i * 22.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var m := _cloud_mat(3, float(i) * 3.1)
		m.set_shader_parameter("near_fade", 14.0)
		mi.material_override = m
		mi.position = v + Vector3(i * 4.0 - 4.0, 2.5 + i * 3.0, i * 3.0)
		_quiet(mi)
		add_child(mi)
		mist.append(mi)


func _light(col: Color, px: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.render_priority = PRIORITY
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("size_px", px * 1.6)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	_quiet(mi)
	mi.visible = false
	add_child(mi)
	return mi


## After dark: a fire lookout's lamp on the tallest summit, a few cabin windows low on the near range, and a far switchback
## (foot to two thirds up a face turned to the drive) that a car's lights climb now and then.
func _build_lights(rng: RandomNumberGenerator) -> void:
	if summits.is_empty():
		return
	var top := _light(Color(1.0, 0.72, 0.38), 3.5)
	top.position = summits[0] + Vector3.UP * 7.0
	lamps.append(top)
	var mid: Vector3 = road.path[road.path.size() / 2] if road.path.size() > 0 else Vector3.ZERO
	for i in 4:   # a cabin on the lower slope below a summit, toward the road
		var su := summits[(i + 1) % summits.size()]
		var tw := Vector3(mid.x - su.x, 0, mid.z - su.z).normalized()
		var at := su + tw * rng.randf_range(120.0, 190.0) + tw.cross(Vector3.UP) * rng.randf_range(-90.0, 90.0)
		var gh := height_at(at.x, at.z, true)
		if is_nan(gh) or gh > su.y * 0.6:
			continue
		var w := _light(Color(1.0, 0.66, 0.34), 2.5)
		w.position = Vector3(at.x, gh + 3.0, at.z)
		lamps.append(w)
	# the switchback: legs across the face, each a little higher
	var s := summits[mini(1, summits.size() - 1)]
	var to := Vector3(mid.x - s.x, 0, mid.z - s.z).normalized()
	var across := to.cross(Vector3.UP)
	for leg in 7:
		var k := 1.0 - float(leg) / 7.0
		var c := s + to * (60.0 + k * 160.0)
		for j in 6:
			var f := float(j) / 5.0
			if leg % 2 == 1:
				f = 1.0 - f
			var p := c + across * (f - 0.5) * 120.0
			var h := height_at(p.x, p.z, true)
			if not is_nan(h):
				car_path.append(Vector3(p.x, h + 2.0, p.z))
	if car_path.size() > 8:
		car = _light(Color(1.0, 0.95, 0.8), 3.0)
	_car_next = rng.randf_range(3.0, 20.0)


func _process(dt: float) -> void:
	if _task >= 0 or summits.is_empty():
		return
	_tick(dt)


## Every frame (and once when built, so a paused shot shows the hour's state).
func _tick(dt: float) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tint := NightSky.snow_light
	for m in _mats:
		m.set_shader_parameter("tint", tint)
	var sun_y := NightSky.sun_direction(NightClock.sky_hour()).y
	var dark := smoothstep(-0.02, -0.14, sun_y)
	var cl := clampf(NightSky.cloud(), 0.0, 1.0)
	var wind := Snowfall.wind
	var ws := wind.length()
	# caps: still air keeps them, wind and overcast take them
	var cap_amt := (1.0 - smoothstep(1.2, 2.4, ws)) * (1.0 - cl * 0.7)
	for c in caps:
		for mi: MeshInstance3D in c.get_children():
			(mi.material_override as ShaderMaterial).set_shader_parameter("amount", cap_amt * 0.8)
		c.rotate_y(dt * 0.004)
	# plumes: wind off the crests, laid along it and turned to the camera about it
	var p_amt := smoothstep(0.7, 2.2, ws) * (1.0 - cl * 0.5)
	var wd := Vector3(wind.x, 0, wind.y).normalized() if ws > 0.01 else Vector3.RIGHT
	for i in plumes.size():
		var pl := plumes[i]
		pl.visible = p_amt > 0.01
		if not pl.visible:
			continue
		var len_ := 140.0 + ws * 60.0 + i * 25.0
		var x := (wd + Vector3.DOWN * 0.18).normalized()
		var toc := (cam.global_position - pl.global_position)
		var z := (toc - x * toc.dot(x)).normalized()
		var y := z.cross(x)
		pl.global_basis = Basis(x * len_, y * (45.0 + ws * 12.0), z)
		(pl.material_override as ShaderMaterial).set_shader_parameter("amount", p_amt * (1.0 - i * 0.15))
	# valley mist: a little by day, thicker through the night, more on a foggy night, blown thin in a storm
	var h := NightClock.sky_hour()
	var ev: String = GameState.n.get("event", "")
	var m_amt := (0.2 + 0.55 * smoothstep(19.0, 26.0, h)) * (1.6 if ev == "fog" else 1.0) * (1.0 - Fire.storm() * 0.7)
	for i in mist.size():
		(mist[i].material_override as ShaderMaterial).set_shader_parameter("amount", m_amt * (0.55 - i * 0.12))
	# lights after dark
	for i in lamps.size():
		var l := lamps[i]
		l.visible = dark > 0.01
		(l.material_override as ShaderMaterial).set_shader_parameter("energy", dark * (1.4 + 0.15 * sin(_t * (1.3 + i) + i)) * (1.0 - cl * 0.6))
	_drive_car(dt, cam, dark * (1.0 - cl * 0.6))
	_avalanche(dt, cam)


## The far car: climbs the switchback (or comes down it), white lights on the legs toward you, a red tail light on the others.
func _drive_car(dt: float, cam: Camera3D, dark: float) -> void:
	if car == null:
		return
	if _car_k < 0.0:
		car.visible = false
		_car_next -= dt
		if _car_next <= 0.0 and dark > 0.1:
			_car_k = 0.0
			_car_up = randf() < 0.5
		return
	_car_k += dt / CAR_TAKES
	if _car_k >= 1.0:
		_car_k = -1.0
		_car_next = randf_range(CAR_EVERY.x, CAR_EVERY.y)
		return
	var n := car_path.size() - 1
	var f := (_car_k if _car_up else 1.0 - _car_k) * n
	var i := mini(int(f), n - 1)
	var p := car_path[i].lerp(car_path[i + 1], f - i)
	var dir := (car_path[i + 1] - car_path[i]) * (1.0 if _car_up else -1.0)
	var toward := dir.dot(cam.global_position - p) > 0.0
	car.visible = dark > 0.05
	car.position = p
	var m := car.material_override as ShaderMaterial
	m.set_shader_parameter("color", Color(1.0, 0.95, 0.8) if toward else Color(1.0, 0.18, 0.1))
	m.set_shader_parameter("energy", dark * (1.6 if toward else 0.8) * smoothstep(0.0, 0.04, _car_k) * smoothstep(1.0, 0.96, _car_k))


## Once on some drives: a slab breaks off near a summit in view and pours down the fall line as a growing powder cloud; the rumble
## comes after its distance over the speed of sound.
func _avalanche(dt: float, cam: Camera3D) -> void:
	if avalanche_at < 0.0:
		return
	if avalanche_t < 0.0:
		if _t < avalanche_at:
			return
		var best := -2.0
		var fwd := -cam.global_basis.z
		var start := Vector3.ZERO
		if "--avalanche" in OS.get_cmdline_user_args():   # shots: always the second summit (mountain_road.gd m_avalanche)
			best = 1.0
			start = summits[1]
		for s: Vector3 in ([] if best > 0.0 else summits):
			var d := s - cam.global_position
			var k := fwd.dot(d.normalized())
			if d.length() > 350.0 and d.length() < 1300.0 and k > best:
				best = k
				start = s
		if best < -1.5:
			avalanche_at = -1.0
			return
		avalanche_path = fall_line(start + (Vector3(cam.global_position.x - start.x, 0, cam.global_position.z - start.z)).normalized() * 25.0)
		if avalanche_path.size() < 4:
			avalanche_at = -1.0
			return
		avalanche_t = 0.0
		rumbled = false
	avalanche_t += dt
	var run := 14.0
	var k := clampf(avalanche_t / run, 0.0, 1.0)
	if k < 1.0 and fmod(avalanche_t, 0.45) < dt:   # a new puff at the front every ~half second
		var f := k * k * (3.0 - 2.0 * k) * (avalanche_path.size() - 1)
		var i := mini(int(f), avalanche_path.size() - 2)
		var at := avalanche_path[i].lerp(avalanche_path[i + 1], f - i)
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _cloud_mat(2, randf() * 40.0, 0.5)
		mi.position = at + Vector3(randf_range(-8, 8), 4.0, randf_range(-8, 8))
		_quiet(mi)
		add_child(mi)
		puffs.append([mi, avalanche_t, mi.position, randf_range(30.0, 55.0)])
	if not rumbled and avalanche_t > avalanche_path[0].distance_to(cam.global_position) / SOUND:
		rumbled = true
		Sfx.play("tree_fall", null, 0.55, 0.32)
		Sfx.play("gust_out", null, 0.4, 0.5)
	for pf in puffs.duplicate():
		var age: float = avalanche_t - pf[1]
		var mi: MeshInstance3D = pf[0]
		var life := 16.0
		if age > life:
			_mats.erase(mi.material_override)
			mi.queue_free()
			puffs.erase(pf)
			continue
		var g := 1.0 - exp(-age * 0.5)
		mi.scale = Vector3.ONE * (8.0 + pf[3] * g)
		mi.position = pf[2] + Vector3.UP * age * 1.2
		(mi.material_override as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 0.6, age) * (1.0 - age / life) * 0.85)
	if k >= 1.0 and puffs.is_empty():
		avalanche_at = -1.0   # once a drive


## Down the steepest way from `p`, 18 m a step, until the slope eases or the range runs out.
func fall_line(p: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := height_at(p.x, p.z)
	if is_nan(h):
		return out
	var cur := Vector3(p.x, h, p.z)
	out.append(cur)
	for _step in 40:
		var best := cur
		for a in 12:
			var d := Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0)) * 18.0
			var hh := height_at(cur.x + d.x, cur.z + d.z)
			if not is_nan(hh) and hh < best.y:
				best = Vector3(cur.x + d.x, hh, cur.z + d.z)
		if cur.y - best.y < 0.5:
			break
		cur = best
		out.append(cur)
	return out
