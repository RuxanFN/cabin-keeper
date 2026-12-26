class_name CrashFx
extends Node3D
## What a crash throws about and how it feels, a child of the car's CarDents: glass, flakes of the car's own paint and snow
## from the spot that touched, the knock's sound by its strength, and a short kick to the driver's view. Only looks and
## sound; what is damaged is car_dents.gd's business.

const MEDIUM := 6.0       ## m/s: the sounds' steps, the same as the damage's
const HARD := 11.0
const KICK := 0.011       ## m the view is thrown for each m/s of the knock
const KICK_MAX := 0.08
const SPRING := 190.0     ## the view's way back: a stiff spring, damped so it is still again in half a second
const DAMP := 17.0
const GONE := 4.0         ## s until a burst is cleared away
const LAMPS := {"left": Vector3(-0.62, 0.71, -1.98), "right": Vector3(0.62, 0.71, -1.98), "rear_left": Vector3(-0.66, 0.8, 1.96), "rear_right": Vector3(0.66, 0.8, 1.96)}

var car: VehicleBody3D
var _sounds: Array = []   ## held, so the first crash reads none from disk
var _paint: Array = []    ## [mesh instance, surface] that wears the car's paint
var _off := Vector3.ZERO  ## the view's kick, car-local m, and its speed
var _v := Vector3.ZERO

static var _glass: ShaderMaterial
static var _snowy: ShaderMaterial
static var _shard: ArrayMesh
static var _chip: ArrayMesh
static var _lump: ArrayMesh   ## broken-off snow


func _ready() -> void:
	car = get_parent().get_parent()
	for mi: MeshInstance3D in car.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m and m.resource_name == "CarPaintMustard" and _paint.is_empty():
				_paint = [mi, i]
	if _glass == null:
		_glass = _stuff(Color(0.8, 0.93, 0.93, 0.6), 0.06, 0.9)
		_shard = _splinter([Vector2(-0.5, -0.35), Vector2(0.6, -0.1), Vector2(-0.1, 0.5)], 0.12)
		_snowy = _stuff(Color(0.93, 0.95, 0.99), 1.0, 0.0)
		_snowy.set_shader_parameter("glow", 0.33)
		_lump = _splinter([Vector2(-0.5, -0.25), Vector2(-0.05, -0.5), Vector2(0.5, -0.2), Vector2(0.35, 0.4), Vector2(-0.3, 0.45)], 0.55)
		_chip = _splinter([Vector2(-0.5, -0.3), Vector2(0.2, -0.45), Vector2(0.55, 0.15), Vector2(-0.15, 0.45)], 0.05)


	_warm.call_deferred()


static func _stuff(tint: Color, rough: float, gloss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shard.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("gloss", gloss)
	return m


## One small quiet burst inside the car as she comes in, behind the loading screen: the first crash was a 33 ms frame.
func _warm() -> void:
	for s in ["light", "medium", "hard", "glass"]:
		for i in 3:
			if i < int(Sfx.index.get("crash_" + s, 0)):
				_sounds.append(load(Sfx.file("crash_" + s, i)))
	_snow(Vector3(0, 0.4, 0), Vector3.FORWARD, 0.2)
	_throw(_pieces(6, 0.3, _shard, _glass, Vector2(0.004, 0.008)), Vector3(0, 0.4, 0), Vector3.FORWARD, 0.1, 0.05)
	for stage in [1, 2, 3]:   # and the broken glass, which reads the screen: drawn first in a crash it held a frame too
		car.parts.crack(stage)
		await get_tree().process_frame
		await get_tree().process_frame
	car.parts.crack(get_parent().level("front"))


## A flat jagged piece 1 m across with some thickness: its two faces and its broken sides.
static func _splinter(rim: Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat faces, so each one flashes by itself
	var up := Vector3(0, thick * 0.5, 0)
	for i in range(1, rim.size() - 1):
		for side in [1.0, -1.0]:
			var tri := [rim[0], rim[i], rim[i + 1]] if side < 0.0 else [rim[0], rim[i + 1], rim[i]]
			for p: Vector2 in tri:
				st.add_vertex(Vector3(p.x, 0, p.y) + up * side)
	for i in rim.size():
		var a := Vector3(rim[i].x, 0, rim[i].y)
		var b := Vector3(rim[(i + 1) % rim.size()].x, 0, rim[(i + 1) % rim.size()].y)
		for p in [a + up, b + up, b - up, a + up, b - up, a - up]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


## A knock of `speed` m/s at `at` (car-local). `broke`: lamps (LAMPS), "windshield" or a door's "wood" that gave way in it;
## `hurt`: it marked the car, so paint flew. Softer knocks only shake the snow off and thump.
func burst(at: Vector3, speed: float, hurt: bool, broke: Array = []) -> void:
	var k := clampf(speed / 15.0, 0.2, 1.2)
	var away := Vector3(at.x * 0.6, 0.0, at.z).normalized()   # out from the car's middle, through the spot
	var here := car.to_global(at)
	if speed < MEDIUM:
		Sfx.play("crash_light", here, 1.0, randf_range(0.95, 1.05))
	elif speed < HARD:
		Sfx.play("crash_medium", here, 1.0, randf_range(0.95, 1.05))
	else:
		Sfx.play("crash_hard", here, 1.0, randf_range(0.95, 1.05))
	_v += -away * minf(speed * KICK, 0.16) * 10.0 * float(GameState.settings.get("bob", 1.0))   # head bob off: no kick
	if car.cockpit:
		car.cockpit.jolt(Vector3(0.0, 0.004, 0.012) * k)
	_snow(at, away, k)
	if hurt:
		var col: Color = (_paint[0] as MeshInstance3D).get_active_material(_paint[1]).albedo_color if _paint else Color.WHITE
		var mat := _stuff(col, 0.4, 0.5)
		_throw(_pieces(int(60 * k), 1.5, _chip, mat, Vector2(0.012, 0.045)), at, away, 2.2 + 3.2 * k, 0.15)
	if broke == ["wood"]:   # a door's panels splinter
		_throw(_pieces(40, 1.5, _shard, _stuff(Color("b98a55"), 0.8, 0.2), Vector2(0.02, 0.07)), at, away, 2.0 + 2.4 * k, 0.2)
		Sfx.play("fell_crack", here, 0.6, randf_range(1.1, 1.25))
	elif broke:
		Sfx.play("crash_glass", here, 1.0, randf_range(0.95, 1.05))
	for b in broke:
		if LAMPS.has(b):
			_throw(_pieces(80, 1.6, _shard, _glass, Vector2(0.012, 0.05)), LAMPS[b], Vector3(0, 0, signf(LAMPS[b].z)), 2.0 + 2.6 * k, 0.09)


func _pieces(n: int, life: float, mesh: ArrayMesh, mat: Material, size: Vector2) -> GPUParticles3D:
	var p := Fx.crumbs(maxi(6, n), life, 0.01, mat)
	p.draw_pass_1 = mesh
	p.material_override = mat
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -700.0
	pm.angular_velocity_max = 700.0
	return p


func _throw(p: GPUParticles3D, at: Vector3, away: Vector3, speed: float, spot: float) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spot
	pm.direction = car.global_basis * (away + Vector3(0, 0.75, 0)).normalized()   # global_basis: the pieces live in the world
	pm.spread = 48.0
	pm.initial_velocity_min = speed * 0.35
	pm.initial_velocity_max = speed
	_place(p, at)


## Snow off the roof and hood, and a cloud where she struck.
func _snow(at: Vector3, away: Vector3, k: float) -> void:
	for spot in [[at + away * 0.1, int(40 * k), 0.42], [Vector3(0, 1.65, 0), int(28 * k), 0.36]]:
		var p := Fx.powder(maxi(4, spot[1]), 1.5, spot[2], 0.55)
		var pm := p.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.45, 0.08, 0.35)
		pm.direction = car.global_basis * (away + Vector3(0, 0.6, 0)).normalized()
		pm.spread = 55.0
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.6 + 1.5 * k
		pm.damping_min = 0.8
		pm.damping_max = 1.4
		pm.gravity = Vector3(0, -1.2, 0)
		_place(p, spot[0])
	_throw(_pieces(int(110 * k), 1.3, _lump, _snowy, Vector2(0.006, 0.03)), at, away, 2.0 + 3.0 * k, 0.35)


func _place(p: GPUParticles3D, at: Vector3) -> void:
	p.top_level = true   # what flew off stays where it flew
	add_child(p)
	p.global_position = car.to_global(at)
	p.visibility_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 8, 12))
	p.emitting = true
	get_tree().create_timer(GONE).timeout.connect(p.queue_free)


## The view with the kick on it, for the seat and the chase camera alike.
func kicked(view: Transform3D) -> Transform3D:
	if _off.is_zero_approx():
		return view
	var o := car.global_basis * _off
	return Transform3D(view.basis * Basis(Vector3.BACK, -_off.x * 0.35) * Basis(Vector3.RIGHT, _off.z * 0.3), view.origin + o)


func _process(dt: float) -> void:
	var left := minf(dt, 0.1)
	while left > 0.0:   # small steps: one long frame must not throw the spring
		var h := minf(left, 0.008)
		_v += (-_off * SPRING - _v * DAMP) * h
		_off = (_off + _v * h).limit_length(KICK_MAX)
		left -= h
	if _off.length() < 0.0002 and _v.length() < 0.002:
		_off = Vector3.ZERO
		_v = Vector3.ZERO
