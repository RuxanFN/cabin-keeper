class_name Snowfall
extends Node3D
## 1.0's falling snow (Particles section: SNOW_L, updateSnowfall, SNOWWIND, tex.flakes). Three layers of flakes (near,
## mid, far) in ONE quad mesh, animated in shaders/snowfall.gdshader; this script builds the flake sheet and the mesh and
## eases the weather: `Fire.storm()` and tonight's event set how much falls and how hard it blows, the Snowfall setting
## scales it. Add it under the Inn node (the cabin's no-flake box is in the inn's own coordinates).

const SNOW_L := [140, 6500, 3200]   ## flakes per layer: near, mid, far

## SNOWWIND: the wind right now (x, z m/s) for anything else that wants it (smoke, birds).
static var wind := Vector2(1, 0)
static var amt := 0.4
static var speed := 1.0

var mat: ShaderMaterial
var mi: MeshInstance3D
var wind_acc := Vector3.ZERO
var fall_acc := 0.0
var _t := 0.0
var dens := Vector3(0.4, 0.4, 0.4)   ## near, mid, far: how much of each layer shows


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
		var layer := 0 if i < SNOW_L[0] else (1 if i < SNOW_L[0] + SNOW_L[1] else 2)
		var sc: float
		var spd: float
		if layer == 0:
			sc = 0.8 + rng.randf() * 0.7
			spd = 0.32 + rng.randf() * 0.3
		elif layer == 1:
			sc = 0.42 + pow(rng.randf(), 2.4) * 1.75   # mostly small flakes, a few big soft ones
			spd = 0.5 + sc * 0.45 + rng.randf() * 0.35
		else:
			sc = 0.4 + pow(rng.randf(), 1.6) * 0.75
			spd = 0.7 + rng.randf() * 0.45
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


var _roofed := false   ## the camera is under a town building's ceiling (a shop, the diner, the coffee shop)
var _roof_t := 0.0


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	var s := Fire.storm()
	var ev: String = GameState.n.get("event", "") if GameState.n.get("event") != null else ""
	var a := 0.4 + s * 0.65   # light ~.5, steady ~.6, heavy all of the flakes
	match ev:
		"clear": a *= 0.22
		"calm": a *= 0.5
		"fog": a *= 0.7
		"blizzard": a *= 1.15
	a *= float(GameState.settings.get("snow", 1.0)) * _day_k()   # the day's weather on the road (drive_seed.gd)   # the day's weather (drive_seed.gd)
	var wsp := maxf(0.15, 0.35 + s * 2.4 + (1.4 if ev == "wind" or ev == "drift" else (2.2 if ev == "blizzard" else 0.0)) - (0.3 if ev == "calm" or ev == "clear" else 0.0))
	var k := 1.0 - pow(0.6, dt)
	amt += (a - amt) * k
	speed += (wsp - speed) * k
	var ang := sin(_t * 0.043) * 0.45 + sin(_t * 0.11 + 2.0) * 0.15   # the wind wanders slowly about its usual quarter
	var gust := maxf(0.0, sin(_t * 0.37) * sin(_t * 0.151 + 1.3)) * (0.3 + minf(1.0, amt) * 1.4)
	var w := speed * (1.0 + gust)
	wind = Vector2(cos(ang) * w, sin(ang) * w)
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
	dens = Vector3(near, clampf(amt, 0.0, 1.0), clampf(amt * 1.1, 0.0, 1.0))
	var fall := 1.0 + s * 0.55
	wind_acc += Vector3(wind.x, 0, wind.y) * dt
	fall_acc += fall * dt
	mat.set_shader_parameter("dens", dens)
	mat.set_shader_parameter("t", _t)
	mat.set_shader_parameter("wind_acc", wind_acc)
	mat.set_shader_parameter("fall_acc", fall_acc)
	mat.set_shader_parameter("wind_speed", speed)
	mat.set_shader_parameter("size", 0.07 + s * 0.035)
	mat.set_shader_parameter("inn_xf", global_transform.affine_inverse())
	mat.set_shader_parameter("warm", Vector4(2.85, 1.9, 3.7, 1.0))
