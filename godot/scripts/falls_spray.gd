class_name FallsSpray
extends Node3D
## What a waterfall does where it lands (Christian, 2026-12-23: "make sure the water fall actual splashes the water and is not just a moving texture"):
## drops thrown up off the pool, drops shaken loose down its face, mist drifting off, and its roar (assets/sfx/falls/waterfall.mp3, his
## recording exactly as he gave it: no filter, no pitch change). `on()` reads where it lands from the mesh itself (blender/clay_rock.py waterfall: UV2.x is how far it has
## dropped), and tells the pool under it (shaders/falls_water.gdshader `land`).
## Its water has weight ("make sure it has real water physics"): what falls and what is thrown up move under gravity, and a pool you can walk to runs the
## lake's wave simulation (lake_sim.gd): the falls strike it all along their foot, each drop that comes down leaves its ring, waves run out at their
## own speeds and come back off the banks, and wading in it makes more.

const SPRAY := preload("res://shaders/falls_spray.gdshader")
const ROAR := preload("res://assets/sfx/falls/waterfall.mp3")
const ROAR_FADE := 0.4      ## s: the recording fades in and out at its ends; the next pass starts this long before the last one ends, so it never dips
const ROAR_GAIN := 8.5      ## dB: it is a quiet recording

var foot := Vector3.ZERO    ## the middle of where it lands, in the parent's space
var way := Vector3.RIGHT    ## along its foot
var half := 1.0             ## half its foot's width
var height := 1.0
var voice: AudioStreamPlayer3D
var sim: LakeSim            ## the pool's waves, while you are near
const CELLS := 192          ## 17 m of water
const AWAKE := 45.0         ## metres from the camera
const RATE := 9             ## strikes along the foot a tick
var _pool: ShaderMaterial
var _r := 0.0               ## the pool's radius
var _mid := Vector2.ZERO    ## its middle, in the world
var _size := 1.0
var _cam := Vector3.INF


## Dress the falls `water`: `size` how big its drops are (1: the village's), `near` how near you hear it at full, `far` where it is gone, `db` its loudness.
static func on(water: MeshInstance3D, pool: MeshInstance3D, size: float, near := 0.0, far := 0.0, db := 0.0, waves := false) -> FallsSpray:
	var a := water.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var drop: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var mid := Vector3.ZERO
	var top := -INF
	var low: Array[Vector3] = []
	for i in p.size():
		var q := water.transform * p[i]
		top = maxf(top, q.y)
		if drop[i].x > 0.985:
			low.append(q)
			mid += q
	mid /= low.size()
	var end := mid
	for q in low:
		if q.distance_to(mid) > end.distance_to(mid):
			end = q
	var s := FallsSpray.new()
	s.name = String(water.name) + "Spray"
	s.foot = mid
	s.way = ((end - mid) * Vector3(1, 0, 1)).normalized()
	s.half = (end - mid).length()
	s.height = top - mid.y
	if pool:
		var m := (pool.material_override if pool.material_override else pool.get_surface_override_material(0)) as ShaderMaterial
		s.foot.y = (pool.transform * pool.mesh.get_aabb().get_center()).y
		s._pool = m
		s._size = size
		if waves:
			s._r = pool.mesh.get_aabb().size.x * 0.5
			s.set_meta("mid", pool.transform * pool.mesh.get_aabb().get_center() - s.foot)
		m.set_shader_parameter("grain", size)
	s._build(size, near, far, db)
	water.get_parent().add_child(s)
	return s


func _build(size: float, near: float, far: float, db: float) -> void:
	position = foot
	basis = Basis(way, Vector3.UP, way.cross(Vector3.UP))
	if has_meta("mid") and basis.z.dot(get_meta("mid")) < 0.0:   # z: out over the pool, away from the rock
		basis = Basis(-way, Vector3.UP, (-way).cross(Vector3.UP))
	# How hard it lands goes by how far it fell (Christian, 2026-12-24: "bigger and realistic according to how tall the waterfall is"): `k` is the
	# speed it hits with, 1 off a 10 m fall, and what it throws up reaches a fifth of the way back up.
	var g := 9.8
	var k := sqrt(height / 10.0)
	var fine := pow(size, 0.6)
	var leap := sqrt(2.0 * g * clampf(height * 0.22, 1.1, 14.0))
	var many := k * sqrt(size)
	_puffs("Drops", int(900 * many), 2.0 * leap / g, 0.09 * fine * sqrt(k), 1.0, 0.95, Vector3(half, 0.05, 0.3 * size), Vector3(0, 1, 0.3), 36.0, leap * 0.4, leap, Vector3(0, -g, 0))
	_puffs("Fan", int(700 * many), 1.3 * leap / g, 0.10 * fine * sqrt(k), 1.4, 0.9, Vector3(half, 0.05, 0.3 * size), Vector3(0, 0.62, 1), 34.0, leap * 0.3, leap * 0.72, Vector3(0, -g, 0))   # shot out low across the pool
	_puffs("Burst", int(420 * many), 1.1 * leap / g + 0.3, 1.1 * fine * k, 0.0, 0.62, Vector3(half, 0.1, 0.5 * size), Vector3(0, 1, 0.35), 32.0, leap * 0.3, leap * 0.68, Vector3(0, -g * 0.55, 0))
	_puffs("Boil", int(200 * many), 1.0, 0.95 * fine * k, 0.0, 0.85, Vector3(half * 1.1, 0.05, 0.6 * size * k), Vector3(0, 0.35, 1), 75.0, 0.4 * k, 1.5 * k, Vector3(0, -0.6, 0))   # white water heaving round its foot
	_puffs("Mist", int(75 * many), 6.5, 2.7 * fine * k, 0.0, 0.2, Vector3(half * 1.4, 0.4 * k * size, 0.9 * k * size), Vector3(0, 1, 0.5), 62.0, 0.35 * k, 1.1 * k, Vector3(0.12, 0.05, 0.0))
	var t := sqrt(2.0 * height * 0.6 / g)
	var loose := _puffs("Loose", int(120 * many), t, 0.05 * size, 2.6, 0.75, Vector3(half * 0.95, height * 0.05, 0.12 * size), Vector3(0, -1, 0), 6.0, 2.0, 4.5, Vector3(0, -g, 0))
	loose.position.y = height * 0.72
	var floor_ := GPUParticlesCollisionBox3D.new()   # the pool's surface: the drops end on it
	floor_.size = Vector3(half * 2.0 + 24.0 * sqrt(size) * k, 1.0, 24.0 * sqrt(size) * k)
	floor_.position.y = -0.55
	add_child(floor_)
	if far > 0.0:
		voice = AudioStreamPlayer3D.new()
		voice.name = "Roar"
		voice.stream = ROAR
		voice.max_polyphony = 2
		voice.bus = "Ambience"   # its low-pass shuts it out indoors
		voice.unit_size = near
		voice.max_distance = far
		voice.volume_db = db + ROAR_GAIN
		voice.max_db = db + ROAR_GAIN
		voice.attenuation_filter_cutoff_hz = 20500.0   # off: far away it is only quieter
		voice.position.y = minf(height * 0.15, 3.0)
		add_child(voice)


func _ready() -> void:
	if voice:
		var from := randf() * 20.0
		var again := Timer.new()
		again.ignore_time_scale = true
		again.timeout.connect(func():
			voice.play()
			again.start(ROAR.get_length() - ROAR_FADE))
		add_child(again)
		voice.play(from)
		again.start(ROAR.get_length() - ROAR_FADE - from)
	set_physics_process(_r > 0.0)
	if _pool:   # in the world now: the pool's ripples are drawn in world space
		var m := _pool
		if _r > 0.0:
			var c: Vector3 = (get_parent() as Node3D).global_transform * (position + get_meta("mid"))
			_mid = Vector2(c.x, c.z)
		var w := global_position
		var x := global_basis.x
		m.set_shader_parameter("land", Vector4(w.x, w.z, half * 0.85, maxf(half * 1.3, 2.2)))
		m.set_shader_parameter("land_way", Vector2(x.x, x.z).normalized())


func _physics_process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and is_visible_in_tree() and cam.global_position.distance_to(global_position) < AWAKE
	if near and sim == null:
		var side := 49
		var span := CELLS * LakeSim.CELL
		var shore := PackedFloat32Array()
		for j in side:
			for i in side:
				shore.append(_r - (Vector2(i, j) / (side - 1.0) - Vector2(0.5, 0.5)).length() * span)
		sim = LakeSim.make(shore, side, CELLS)
		set_physics_process(sim != null)   # no rendering device (headless): it keeps its drawn ripples
	elif not near and sim:
		_still()
	if sim == null:
		return
	var out := Vector2(global_basis.z.x, global_basis.z.z).normalized()
	if out.dot(_mid - Vector2(global_position.x, global_position.z)) < 0.0:
		out = -out   # from the fall toward the pool's middle
	var along := Vector2(global_basis.x.x, global_basis.x.z).normalized()
	var at := Vector2(global_position.x, global_position.z)
	var drops := PackedVector4Array()
	for i in RATE:
		var p := at + along * randf_range(-half, half) * 0.95 + out * randfn(0.0, 0.22) * _size
		drops.append(Vector4(p.x, p.y, randf_range(0.18, 0.5) * sqrt(_size), randf_range(-0.05, 0.13) * sqrt(_size)))
	for i in 3:   # the thrown drops coming down
		var p := at + along * randf_range(-half, half) * 1.3 + out * absf(randfn(0.0, 1.0)) * minf(height * 0.14, 2.2)
		drops.append(Vector4(p.x, p.y, 0.16, randf_range(0.015, 0.045)))
	var c := cam.global_position
	if _cam != Vector3.INF and Vector2(c.x, c.z).distance_to(_mid) < _r and absf(c.y - global_position.y) < 2.2:   # you, wading
		var v := Vector2(c.x - _cam.x, c.z - _cam.z).length() * Engine.physics_ticks_per_second
		if v < 12.0:
			drops.append(Vector4(c.x, c.z, 0.35, minf(v * 0.012, 0.05)))
	_cam = c
	var none := PackedVector4Array()
	var span := CELLS * LakeSim.CELL
	sim.step(_mid, Time.get_ticks_msec() * 0.001, 0.0, Vector4(_mid.x - span * 0.5, _mid.y - span * 0.5, span / 48.0, 49.0), none, none, drops, none, none)
	_pool.set_shader_parameter("sim", sim.tex[sim.at])
	_pool.set_shader_parameter("win", Vector3(sim.origin.x, sim.origin.y, span))


func _process(_dt: float) -> void:
	if sim:
		_pool.set_shader_parameter("tick", Engine.get_physics_interpolation_fraction())


func _still() -> void:
	if sim:
		_pool.set_shader_parameter("win", Vector3.ZERO)
		_pool.set_shader_parameter("sim", null)
		sim.free_all()
		sim = null


func _exit_tree() -> void:
	_still()


func _puffs(n: String, count: int, life: float, size: float, streak: float, alpha: float, box: Vector3, dir: Vector3, spread: float, v0: float, v1: float, pull: Vector3) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = pull
	pm.scale_min = 0.45
	pm.scale_max = 1.25
	pm.particle_flag_align_y = streak > 0.0
	if streak > 0.0:
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.18, 1.0))
	fade.add_point(Vector2(0.6, 0.75))
	fade.add_point(Vector2(1.0, 0.0))
	var ft := CurveTexture.new()
	ft.curve = fade
	pm.alpha_curve = ft
	if streak == 0.0:   # spray and mist spread as they go
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.35))
		grow.add_point(Vector2(1.0, 1.0))
		var gt := CurveTexture.new()
		gt.curve = grow
		pm.scale_curve = gt
	var m := ShaderMaterial.new()
	m.shader = SPRAY
	m.set_shader_parameter("streak", streak)
	m.set_shader_parameter("soft_m", size * 0.6)
	m.set_shader_parameter("tint", Color(0.86, 0.93, 0.97, alpha))
	m.render_priority = 3   # over the falls themselves
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = m
	var gp := GPUParticles3D.new()
	gp.name = n
	gp.amount = count
	gp.lifetime = life
	gp.preprocess = life
	gp.randomness = 0.4
	# Given on the main thread, as it enters the tree: the zones are built on a worker (world.gd), and Godot 4.7.2 crashes when two threads
	# compile a new particle shader at once (the inn's fire and smoke are made meanwhile). No emitter may get its material in prepare_zone.
	gp.ready.connect(func():
		gp.process_material = pm
		gp.fixed_fps = gp.fixed_fps,   # drops the buffers the renderer already made without a material. It only remade them on the first showing, and kept
		CONNECT_ONE_SHOT)   # drawing from the freed ones: "uniform_set is null" for every emitter every frame, 10 ms each (BUGS.md, main menu)
	gp.draw_pass_1 = quad
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.visibility_aabb = AABB(Vector3(-half - height * 0.5 - 5.0, -height, -height * 0.5 - 5.0), Vector3(2.0 * half + height + 10.0, height * 2.0 + 6.0, height + 10.0))
	add_child(gp)
	return gp
