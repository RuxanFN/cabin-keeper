class_name BoughSnow
extends Node3D
## Snow off the boughs (2.0 felling): modelled lumps (yard_pines.glb SnowClump0-2) that slip off, tumble, land in the snow,
## flatten into it and are gone, and a drifting cloud of powder for when a whole pine comes down. Lit by the scene's own
## lights, so they belong to the hour. `drop` and `cloud` are in this node's space; the ground is y = 0.

const MODEL := preload("res://assets/models/yard_pines.glb")
const BILLOW := preload("res://shaders/snow_billow.gdshader")
const EACH := 60          ## lumps of each shape at once
const LIE := 2.2          ## s a lump shows in the snow before it has sunk in
const CLOUDS := 2
var _mm: Array[MultiMesh] = []
var _all: Array = [[], [], []]   ## per shape: {p, v, q, w, s, t (landed for, -1 in the air)}
var _clouds: Array[GPUParticles3D] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.90, 0.93, 0.98)
	snow.roughness = 0.95
	snow.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP   # light soaks through a lump of snow
	snow.emission_enabled = true   # as the pines' shaders: a little of the cold sky, so it does not go grey in the shade
	snow.emission = Color(0.05, 0.06, 0.085)
	snow.metallic_specular = 0.1
	snow.backlight_enabled = true
	snow.backlight = Color(0.30, 0.34, 0.42)
	var src := MODEL.instantiate()
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ((src.find_child("SnowClump%d" % k, true, false) as MeshInstance3D).mesh as Mesh).duplicate()
		mm.mesh.surface_set_material(0, snow)
		mm.instance_count = EACH
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 12, 40))
		add_child(mi)
		_mm.append(mm)
	src.free()
	for k in CLOUDS:
		var c := _make_cloud()
		add_child(c)
		_clouds.append(c)


## `n` lumps let go round `at`, scattered over `spread`, thrown with `vel`; `size` 1 is a lump of about 12 cm.
func drop(at: Vector3, n: int, spread: Vector3, vel := Vector3.ZERO, size := 1.0) -> void:
	for i in n:
		var list: Array = _all[_rng.randi() % 3]
		if list.size() >= EACH:
			list.pop_front()
		var small := _rng.randf()
		list.append({"p": at + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * spread,
			"v": vel * _rng.randf_range(0.5, 1.2) + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.1), _rng.randf_range(-0.3, 0.3)),
			"q": Quaternion(Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() + 0.01).normalized(), _rng.randf() * TAU),
			"w": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 2.5, "s": size * (0.22 + small * small * 0.95), "t": -1.0})


func _process(dt: float) -> void:
	for k in 3:
		var list: Array = _all[k]
		var mm := _mm[k]
		if list.is_empty():
			if mm.visible_instance_count != 0:
				mm.visible_instance_count = 0
			continue
		for i in range(list.size() - 1, -1, -1):
			var L: Dictionary = list[i]
			if L.t < 0.0:
				L.v.y -= 9.8 * dt
				L.v *= 1.0 - 0.35 * dt
				L.p += L.v * dt
				var w: Vector3 = L.w
				if w.length() > 0.01:
					L.q = Quaternion(w.normalized(), w.length() * dt) * (L.q as Quaternion)
				if L.p.y < 0.02:
					L.p.y = 0.02
					L.t = 0.0
					if L.s > 0.75 and list.size() < EACH - 4:   # a big one breaks as it lands
						for j in 3:
							list.append({"p": L.p + Vector3(0, 0.03, 0), "v": Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0.6, 1.3), _rng.randf_range(-0.9, 0.9)),
								"q": L.q, "w": L.w * 2.0, "s": L.s * _rng.randf_range(0.22, 0.4), "t": -1.0})
						L.s *= 0.7
			else:
				L.t += dt
				if L.t > LIE:
					list.remove_at(i)
		mm.visible_instance_count = mini(list.size(), EACH)
		for i in mm.visible_instance_count:
			var L: Dictionary = list[i]
			var b := Basis(L.q as Quaternion).scaled(Vector3.ONE * float(L.s))
			var p: Vector3 = L.p
			if L.t >= 0.0:   # pressed into the snow by its own fall, then settling out of sight
				b = Basis.from_scale(Vector3(1.12, 0.62, 1.12)) * b
				p.y -= 0.075 * float(L.s) * smoothstep(0.5, 1.0, L.t / LIE) + 0.01
			mm.set_instance_transform(i, Transform3D(b, p))


## The powder a falling pine throws up: billows along `length` from `at` toward `dir`, rolling out to both sides and settling.
func cloud(at: Vector3, dir: Vector3, length: float, strength := 1.0) -> void:
	var c := _clouds[_next]
	_next = (_next + 1) % CLOUDS
	c.transform = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), at + dir * length * 0.5 + Vector3.UP * 0.25)
	(c.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(length * 0.5, 0.12, 0.45)
	c.amount_ratio = strength
	c.restart()
	c.emitting = true


func _make_cloud() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 26
	p.lifetime = 3.4
	p.explosiveness = 0.97
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 6, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.direction = Vector3.UP
	pm.spread = 75.0
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 2.1
	pm.damping_min = 1.0
	pm.damping_max = 1.7
	pm.gravity = Vector3(0, -0.10, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.8
	pm.scale_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35), 0, 4.0)
	grow.add_point(Vector2(0.25, 0.85))
	grow.add_point(Vector2(1, 1.25))
	grow.max_value = 1.3
	pm.scale_curve = CurveTexture.new()
	pm.scale_curve.curve = grow
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var m := ShaderMaterial.new()
	m.shader = BILLOW
	m.set_shader_parameter("noise", _noise())
	q.material = m
	p.draw_pass_1 = q
	return p


static var _tex: NoiseTexture2D
static func _noise() -> NoiseTexture2D:
	if _tex == null:
		var f := FastNoiseLite.new()
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.frequency = 0.012
		f.fractal_octaves = 5
		f.fractal_gain = 0.55
		_tex = NoiseTexture2D.new()
		_tex.width = 256
		_tex.height = 256
		_tex.seamless = true
		_tex.noise = f
		_tex.generate_mipmaps = true
	return _tex
