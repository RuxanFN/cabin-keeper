class_name Snowfall
extends Node3D
## 1.0's falling snow (Particles section: SNOW_L, updateSnowfall, SNOWWIND, tex.flakes). Layers of flakes (near,
## mid, far, ground wisps in the wind, flakes melting on the lens) in ONE quad mesh, animated in shaders/snowfall.gdshader;
## the nearest lamps, windows, lantern and headlights light the flakes, the sky's hour tints them (NightSky.snow_light); this script builds the flake sheet and the mesh and
## eases the weather: `Fire.storm()` and tonight's event set how much falls and how hard it blows, the Snowfall setting
## scales it. Add it under the Inn node (the cabin's no-flake box is in the inn's own coordinates).

const THICK := 1.8   ## a blizzard has this many times the flakes of a night that snows as hard as it can
const SNOW_L := [140, int(6500 * THICK), int(3200 * THICK), 3000, 14]   ## flakes per layer: near, mid, far, wisps, lens
const ROOMS := 10   ## as the shader's arrays
const LIGHTS := 8   ## lamps handed to the shader (the nearest to the camera)

## SNOWWIND: the wind right now (x, z m/s) for anything else that wants it (smoke, birds).
static var wind := Vector2(1, 0)
static var _ripple := Vector2.ZERO
static var amt := 0.4
static var speed := 1.0
static var dry := {}   ## rooms no flake is drawn in: any key -> [world -> box, half size] (town_home.gd)

var mat: ShaderMaterial
var mi: MeshInstance3D
var wind_acc := Vector3.ZERO
var fall_acc := 0.0
var _t := 0.0
var dens := Vector3(0.4, 0.4, 0.4)   ## near, mid, far: how much of each layer shows
var wisp := 0.0   ## ground wisps in the wind
var lens := 0.0   ## flakes on the lens
var _lights: Array = []
var _lights_found := false
var _cam_prev := Vector3.INF
var _cam_vel := Vector3.ZERO
var _car: Node3D
var _car_c := Vector3.ZERO
var _car_half := Vector3.ZERO


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	for c in SNOW_L:
		n += c
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cust := PackedFloat32Array()
	var idx := PackedInt32Array()
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in n:
		var layer := 0
		var acc: int = SNOW_L[0]
		while i >= acc:
			layer += 1
			acc += SNOW_L[layer]
		var sc: float
		var spd: float
		if layer == 0:
			sc = 0.8 + rng.randf() * 0.7
			spd = 0.32 + rng.randf() * 0.3
		elif layer == 1:
			sc = 0.42 + pow(rng.randf(), 2.4) * 1.75   # mostly small flakes, a few big soft ones
			spd = 0.5 + sc * 0.45 + rng.randf() * 0.35
		elif layer == 2:
			sc = 0.4 + pow(rng.randf(), 1.6) * 0.75
			spd = 0.7 + rng.randf() * 0.45
		else:
			sc = 0.35 + rng.randf() * 0.45
			spd = 1.0
		var pos := Vector3(rng.randf(), rng.randf(), rng.randf())
		var seed := rng.randf()
		for k in 4:
			verts.append(pos)
			uvs.append(corners[k])
			cust.append_array([sc, seed, float(layer), spd])
		var b := i * 4
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_CUSTOM0] = cust
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 200, 400))
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/snowfall.gdshader")
	mat.set_shader_parameter("flakes", flake_sheet())
	mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)


## Four flake shapes in a 2x2 sheet (1.0 tex.flakes): bottom-left a lumpy soft flake, bottom-right a six-armed crystal,
## top-left a clump of two or three, top-right a very soft out-of-focus disc for the flakes that pass the lens.
static func flake_sheet() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var blob := func(x: float, y: float, r: float, a: float, stops := [0.45, 0.7]):
		for py in range(maxi(0, int(y - r)), mini(256, int(y + r) + 1)):
			for px in range(maxi(0, int(x - r)), mini(256, int(x + r) + 1)):
				var d := Vector2(px - x, py - y).length() / r
				if d >= 1.0:
					continue
				var f := lerpf(a, a * stops[1], d / stops[0]) if d < stops[0] else lerpf(a * stops[1], 0.0, (d - stops[0]) / (1.0 - stops[0]))
				var c := img.get_pixel(px, py)
				c.a = 1.0 - (1.0 - c.a) * (1.0 - f)
				img.set_pixel(px, py, c)
	for k in 5:   # lumpy flake (bottom-left)
		blob.call(64 + (rng.randf() - 0.5) * 22, 192 + (rng.randf() - 0.5) * 22, 22 + rng.randf() * 14, 0.8)
	for k in 6:   # crystal (bottom-right): six arms with two barbs each
		var ang := k * PI / 3.0
		var dir := Vector2(sin(ang), -cos(ang))
		var side := Vector2(-dir.y, dir.x)
		for s in 24:
			var p: Vector2 = Vector2(192, 192) + dir * (s * 40.0 / 23.0)
			blob.call(p.x, p.y, 3.6, 0.95, [0.6, 0.9])
		for sgn in [-1.0, 1.0]:
			for s in 8:
				var q: Vector2 = Vector2(192, 192) + dir * 22.0 + (dir * 10.0 + side * 11.0 * sgn) * (s / 7.0)
				blob.call(q.x, q.y, 2.6, 0.9, [0.6, 0.9])
	blob.call(192, 192, 16, 0.9)
	blob.call(52, 52, 26, 0.75)   # clump (top-left)
	blob.call(80, 62, 20, 0.7)
	blob.call(62, 84, 16, 0.6)
	blob.call(192, 64, 56, 0.75, [0.55, 0.667])   # soft disc (top-right)
	return ImageTexture.create_from_image(img)


## The day's snowfall multiplier, faded in over the first stretch of road (the inn's own night stays as it was).
func _day_k() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	return lerpf(1.0, DriveSeed.snow_mult(), clampf((to_local(cam.global_position).z - 25.0) / 35.0, 0.0, 1.0))


var _squalling := false
var _thick := 0.0   ## 1 with all of a blizzard's flakes out
var _squall_in := 8.0   ## s until a blizzard's next squall, or until this one is over

## A blizzard blows in squalls: 24 to 42 s you can see a little, then 4 to 6 s of whiteout.
func _squall_step(dt: float, blizzard: bool) -> void:
	var story: Node = get_tree().get_first_node_in_group("story_nights")   # not by its class: the title snows too, and would compile most of the game
	_squall_in -= dt
	if not blizzard:
		_squalling = false
		_squall_in = 8.0
	elif story and story.watching():   # Wren's light has to be seen from the window
		_squalling = false
		_squall_in = maxf(_squall_in, 8.0)
	elif _squall_in <= 0.0:
		_squalling = not _squalling
		_squall_in = randf_range(4.0, 6.0) if _squalling else randf_range(24.0, 42.0)
	SkyLook.squall = move_toward(SkyLook.squall, 1.0 if _squalling else 0.0, dt / (2.2 if _squalling else 4.0))


var _roofed := false   ## the camera is under a town building's ceiling (a shop, the diner, the coffee shop)
var _roof_t := 0.0


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	var s := Fire.storm()
	var ev: String = GameState.n.get("event", "") if GameState.n.get("event") != null else ""
	_squall_step(dt, ev == "blizzard")
	var a := 0.4 + s * 0.65   # light ~.5, steady ~.6, heavy all of the flakes
	match ev:
		"clear": a *= 0.22
		"calm": a *= 0.5
		"fog": a *= 0.7
		"blizzard": a *= 1.15
	a *= float(GameState.settings.get("snow", 1.0)) * (1.0 if ev == "blizzard" else _day_k())   # the day's weather on the road (drive_seed.gd)   # the day's weather (drive_seed.gd)
	var wsp := maxf(0.15, 0.35 + s * 2.4 + (1.4 if ev == "wind" or ev == "drift" else (3.2 if ev == "blizzard" else 0.0)) - (0.3 if ev == "calm" or ev == "clear" else 0.0))
	var k := 1.0 - pow(0.6, dt)
	amt += (a - amt) * k
	speed += (wsp - speed) * k
	var ang := sin(_t * 0.043) * 0.45 + sin(_t * 0.11 + 2.0) * 0.15   # the wind wanders slowly about its usual quarter
	var gust := maxf(0.0, sin(_t * 0.37) * sin(_t * 0.151 + 1.3)) * (0.3 + minf(1.0, amt) * 1.4)
	if ev == "blizzard":   # its gusts are the squalls, so the trees bend as the white comes down
		gust = SkyLook.squall * 1.1
	var w := speed * (1.0 + gust)
	wind = Vector2(cos(ang) * w, sin(ang) * w)
	SkyLook.wind = wind
	RenderingServer.global_shader_parameter_set("ck_wind", Vector4(wind.x, 0.0, wind.y, 0.0))   # the pines sway with it
	_ripple += wind.normalized() * (0.03 + 0.24 * smoothstep(0.3, 5.0, w)) * dt
	RenderingServer.global_shader_parameter_set("ck_ripple", _ripple)   # how far it has carried the ripples on open water
	var cam := get_viewport().get_camera_3d()
	var outside := false
	if cam != null:
		outside = Fire.outside_at(to_local(cam.global_position).x, to_local(cam.global_position).z) or GameState.n.get("doorOpen", false)
		_roof_t -= dt
		if _roof_t <= 0.0:   # the near flakes ride with the camera: indoors in town they fell through the shop
			_roof_t = 0.2
			_roofed = NpcPrints.under_ceiling(cam.get_world_3d(), cam.global_position, [], false)
		outside = outside and not _roofed
	var near := clampf(amt * 0.9, 0.0, 1.0) if outside else 0.0
	dens = Vector3(near, clampf(amt, 0.0, 1.0), clampf(amt * 1.1, 0.0, 1.0)) * (0.0 if _roofed else 1.0)   # under a shop's ceiling the mid and far flakes fell through the room too
	var fall := 1.0 + s * 0.55
	wind_acc += Vector3(wind.x, 0, wind.y) * dt
	fall_acc += fall * dt
	_thick = move_toward(_thick, 1.0 if ev == "blizzard" else 0.0, dt / 3.0)
	mat.set_shader_parameter("dens", dens * Vector3(1.0, lerpf(1.0 / THICK, 1.0, _thick), lerpf(1.0 / THICK, 1.0, _thick)))
	mat.set_shader_parameter("t", _t)
	mat.set_shader_parameter("wind_acc", wind_acc)
	mat.set_shader_parameter("fall_acc", fall_acc)
	mat.set_shader_parameter("wind_speed", speed)
	mat.set_shader_parameter("size", 0.055 + s * 0.03)
	mat.set_shader_parameter("inn_xf", global_transform.affine_inverse())
	var inn_xf := global_transform.affine_inverse()
	var cam_in := inn_xf * cam.global_position if cam else Vector3.ZERO
	if cam:
		if _cam_prev.is_finite() and dt > 0.0:
			var v := (cam_in - _cam_prev) / dt
			_cam_vel = _cam_vel.lerp(v if v.length() < 60.0 else Vector3.ZERO, 1.0 - pow(0.001, dt))   # a teleport is no speed
		_cam_prev = cam_in
	var yard_k := 1.0 - smoothstep(40.0, 60.0, Vector2(cam_in.x, cam_in.z).length())
	var car := _player_car()
	var in_car: bool = car != null and (car.get("driving") == true or _cam_in_car(car, cam))
	SkyLook.sheltered = in_car or _roofed
	wisp = smoothstep(1.6, 3.4, speed) * clampf(amt, 0.0, 1.0) * yard_k
	lens = 0.0
	if cam and outside and not in_car:
		var fwd := -cam.global_basis.z
		var into := clampf(-(fwd.x * wind.x + fwd.z * wind.y) / maxf(0.3, wind.length()), 0.0, 1.0)
		lens = smoothstep(0.75, 1.15, amt) * (0.15 + 0.4 * into) * clampf(speed / 2.5, 0.3, 1.0)
	var boxes: Array = dry.values()
	if boxes.size() > ROOMS:
		boxes = boxes.slice(0, ROOMS)
	if boxes != _boxes:   # they stand still: only when a house comes or goes
		_boxes = boxes
		mat.set_shader_parameter("rcount", boxes.size())
		mat.set_shader_parameter("room_xf", boxes.map(func(b): return Projection(b[0])))
		mat.set_shader_parameter("room_half", PackedVector3Array(boxes.map(func(b): return b[1])))
	mat.set_shader_parameter("wisp", wisp)
	mat.set_shader_parameter("lens", lens)
	mat.set_shader_parameter("yard_k", yard_k)
	mat.set_shader_parameter("wind_now", Vector3(wind.x, 0, wind.y))
	mat.set_shader_parameter("fall_now", fall)
	mat.set_shader_parameter("cam_vel", _cam_vel)
	mat.set_shader_parameter("tint", NightSky.snow_light)
	if car:
		mat.set_shader_parameter("car_xf", car.global_transform.affine_inverse())
		mat.set_shader_parameter("car_c", _car_c)
		mat.set_shader_parameter("car_half", _car_half)
	else:
		mat.set_shader_parameter("car_half", Vector3.ZERO)
	if not _lights_found:   # once, then kept by node_added / node_removed: walking the whole tree twice a second (~20,000 nodes with the town in) was a 10-15 ms frame
		_lights_found = true
		_lights = get_tree().root.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D)
		get_tree().node_added.connect(_light_in)
		get_tree().node_removed.connect(_light_out)
	if Paced.spare:
		_feed_lights(cam_in, inn_xf)
	if cam:
		_far_lights(cam.global_position)


var _off := {}      ## lamps switched off in the renderer: farther than their light has faded out
var _off_at := 0
var _off_eye := Vector3.INF

## A lamp past its distance fade gives no light, yet all of them went through the renderer on every frame: 0.3 ms on Main Street. A few are looked at each
## frame, all of them when the camera jumps.
func _far_lights(eye: Vector3) -> void:
	var some := _lights.size() if eye.distance_squared_to(_off_eye) > 100.0 else mini(12, _lights.size())
	_off_eye = eye
	for _i in some:
		_off_at = (_off_at + 1) % _lights.size()
		var l = _lights[_off_at]
		if not is_instance_valid(l) or not l.is_inside_tree() or not l.distance_fade_enabled:
			continue
		var far: bool = l.global_position.distance_to(eye) > l.distance_fade_begin + l.distance_fade_length + 6.0
		if far:   # said again each time: a lamp lit since then has shown itself
			RenderingServer.instance_set_visible(l.get_instance(), false)
			_off[l] = true
		elif _off.erase(l):
			RenderingServer.instance_set_visible(l.get_instance(), l.is_visible_in_tree())


var _boxes: Array = [null]   ## the rooms the shader knows of
var _near_lights: Array = []
var _cand: Array = []   ## the ones the flakes are lit by
var _picked := 0
var _near_t := 0   ## ms: when to look for them again

func _light_in(n: Node) -> void:
	if n is Light3D and not n is DirectionalLight3D:
		_lights.append(n)


func _light_out(n: Node) -> void:
	if n is Light3D:
		_lights.erase(n)
		_off.erase(n)


func _exit_tree() -> void:
	if _lights_found:
		get_tree().node_added.disconnect(_light_in)
		get_tree().node_removed.disconnect(_light_out)
		_lights_found = false


## The keeper's car, and once: the half-size of its cabin (its meshes' box, shrunk a little), where no flake may drift.
func _player_car() -> Node3D:
	if _car == null or not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		if _car:
			var box := AABB()
			var first := true
			for m in _car.find_children("*", "MeshInstance3D", true, false):
				var bb: AABB = (_car.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform) * (m as MeshInstance3D).get_aabb()
				box = bb if first else box.merge(bb)
				first = false
			_car_c = box.get_center()
			_car_half = box.size * 0.5 * 0.92 if not first else Vector3.ZERO
	return _car


func _cam_in_car(car: Node3D, cam: Camera3D) -> bool:
	if cam == null or _car_half == Vector3.ZERO:
		return false
	var q := (car.global_transform.affine_inverse() * cam.global_position - _car_c).abs()
	return q.x < _car_half.x and q.y < _car_half.y and q.z < _car_half.z


## The nearest lit lamps outdoors (in the inn's space): omni lights by range, spots with their cone. The cabin's indoor lights
## stay out (the walls hide them from the flakes).
func _feed_lights(cam_in: Vector3, inn_xf: Transform3D) -> void:
	_picked -= 1
	var cand := _cand
	if _picked <= 0 or cand.any(func(c): return not is_instance_valid(c[1])):   # which of them: every few times. Where they are: every time
		_picked = 4
		cand = _pick_lights(cam_in, inn_xf)
		_cand = cand
	var pos := PackedVector4Array()
	var col := PackedVector4Array()
	var dir := PackedVector4Array()
	pos.resize(LIGHTS)
	col.resize(LIGHTS)
	dir.resize(LIGHTS)
	var n := mini(LIGHTS, cand.size())
	for i in n:
		var lt: Light3D = cand[i][1]
		var c := lt.light_color.srgb_to_linear() * lt.light_energy * 0.35
		var p := inn_xf * lt.global_position if lt.is_inside_tree() else cand[i][2] as Vector3
		pos[i] = Vector4(p.x, p.y, p.z, cand[i][3])
		col[i] = Vector4(c.r, c.g, c.b, 0.0)
		if lt is SpotLight3D:
			var f := (inn_xf.basis * -lt.global_basis.z).normalized()
			dir[i] = Vector4(f.x, f.y, f.z, cos(deg_to_rad((lt as SpotLight3D).spot_angle)))
		else:
			dir[i] = Vector4(0, 0, 0, -2.0)
	mat.set_shader_parameter("lcount", n)
	mat.set_shader_parameter("lpos", pos)
	mat.set_shader_parameter("lcol", col)
	mat.set_shader_parameter("ldir", dir)


## The nearest of them: [how far off, the light, where, its reach]
func _pick_lights(cam_in: Vector3, inn_xf: Transform3D) -> Array:
	var cand := []
	if Time.get_ticks_msec() > _near_t and Paced.turn((Time.get_ticks_msec() - _near_t) / 1000.0):   # there are hundreds: the far ones are asked again a few times a second
		_near_t = Time.get_ticks_msec() + 250
		var at := inn_xf.affine_inverse() * cam_in
		_near_lights = _lights.filter(func(l) -> bool: return is_instance_valid(l) and l.is_visible_in_tree() and l.global_position.distance_to(at) < 45.0 + (l.omni_range if l is OmniLight3D else l.spot_range))
	for l in _near_lights:
		if not is_instance_valid(l) or not l.is_inside_tree():   # a light freed since the list was gathered (an oncoming car gone, road_traffic.gd)
			continue
		var lt := l as Light3D
		if not lt.is_visible_in_tree() or lt.light_energy < 0.01:
			continue
		var p := inn_xf * lt.global_position
		if not Fire.outside_at(p.x, p.z):
			continue
		var rng: float = lt.omni_range if lt is OmniLight3D else lt.spot_range
		var d := p.distance_to(cam_in) - rng
		if d > 30.0:
			continue
		cand.append([d, lt, p, rng])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	return cand.slice(0, LIGHTS)
