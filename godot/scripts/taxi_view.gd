class_name TaxiView
extends Node3D
## The film of the taxi ride (taxi.gd; Christian, 2026-12-27: a cinematic camera, not the keeper locked in the back seat): SHOTS follow one another from getting in to
## the inn's lay-by, in the car and out on the road. And the car's three mirrors, which show what is behind it: cheap pictures, one every 1/MIRROR_HZ s, and only of the
## mirrors the shot looks at. Off the tree when nobody rides.

const MIRROR_HZ := 24.0       ## looks a second, all three together
const FAR := 90.0             ## m a mirror sees
const MIRRORS := [["", Vector3(0, 1.432, -0.1245), Vector2(0.236, 0.060), Vector2i(236, 60), 13.0, 2.75], ["MirrorL", Vector3.ZERO, Vector2(0.142, 0.142), Vector2i(112, 112), 26.0, 0.12],
	["MirrorR", Vector3.ZERO, Vector2(0.142, 0.142), Vector2i(112, 112), 26.0, 0.12]]   ## the car's node it is at, or where, its size (m, px), how tall it sees (degrees), and from how far
const GLASS := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D view : source_color, filter_linear;
uniform float round_ = 0.0;
void fragment() {
	if (round_ > 0.5 && length(UV - 0.5) > 0.5) { discard; }
	ALBEDO = texture(view, vec2(1.0 - UV.x, UV.y)).rgb * vec3(0.86, 0.88, 0.9);
}"
## [s, kind, eye from, eye to, look from, look to, fov]. Kinds: "car" (all in the car's space), "track" (behind it on its own way: x aside, y up, z m back; it looks that far ahead),
## "pass" (standing by the road ahead as it comes by: x aside, y up, z m ahead of it at the start).
const SHOTS := [
	[5.5, "stand", Vector3(3.6, 1.55, 2.9), Vector3(3.6, 1.55, 2.9), Vector3(0.3, 0.9, 0.3), Vector3(0.3, 0.9, -0.6), 48.0],
	[9.0, "car", Vector3(0.36, 1.20, -0.22), Vector3(0.28, 1.22, -0.28), Vector3(0.02, 1.06, 1.0), Vector3(-0.04, 1.07, 1.0), 62.0],
	[9.0, "car", Vector3(-0.10, 1.27, 1.42), Vector3(-0.16, 1.25, 1.26), Vector3(0.0, 1.16, -0.4), Vector3(0.02, 1.16, -0.4), 60.0],
	[8.0, "car", Vector3(-2.3, 2.35, -5.6), Vector3(-2.0, 2.3, -4.6), Vector3(0.1, 0.8, 0.0), Vector3(0.1, 0.9, 0.0), 44.0],
	[7.0, "car", Vector3(0.34, 1.20, 0.52), Vector3(0.38, 1.20, 0.46), Vector3(0.92, 1.10, -0.05), Vector3(0.90, 1.10, -0.05), 40.0],
	[9.0, "track", Vector3(0.0, 3.4, 9.0), Vector3(-0.4, 6.0, 13.0), Vector3(0, 0.6, 10.0), Vector3(0, 0.6, 16.0), 52.0],
	[8.0, "car", Vector3(1.75, 1.50, 0.35), Vector3(1.62, 1.42, 0.75), Vector3(0.24, 1.17, 1.32), Vector3(0.24, 1.17, 1.32), 44.0],
	[7.0, "car", Vector3(0.16, 1.27, 0.62), Vector3(0.12, 1.29, 0.50), Vector3(0.0, 1.36, -0.14), Vector3(0.0, 1.36, -0.14), 36.0],
	[9.0, "pass", Vector3(1.9, 2.0, 34.0), Vector3(1.9, 2.0, 34.0), Vector3(0, 0.8, 0), Vector3(0, 0.8, 0), 40.0],
	[8.0, "car", Vector3(-0.42, 1.18, 0.62), Vector3(-0.36, 1.20, 0.70), Vector3(0.45, 1.14, 1.22), Vector3(0.50, 1.14, 1.12), 50.0],
]
const AGAIN := 3              ## after the last, on from this one
const LAST := [[62.0, "track", Vector3(0.0, 2.7, 7.5), Vector3(0.0, 3.6, 8.5), Vector3(0, 0.9, 12.0), Vector3(0, 1.4, 14.0), 52.0],
	[20.0, "slot", Vector3(-6.5, 2.3, 6.5), Vector3(-6.0, 1.9, 5.0), Vector3(0, 0.8, 0), Vector3(0, 0.8, 0), 46.0]]   ## the end of the ride: [m to go when it starts, ...]

var taxi: Taxi
var cam: Camera3D
var shot := -1                ## in SHOTS, or SHOTS.size() + in LAST
var seen := {}                ## every shot that was shown (the check)
var looks := 0                ## pictures the mirrors took
var _t := 0.0
var _at := Transform3D()      ## where the camera of a "stand", "pass" or "slot" shot is
var _mirrors: Array = []      ## {vp, cam, quad}
var _next := 0.0
var _turn := 0


func _init(taxi_: Taxi) -> void:
	name = "View"
	taxi = taxi_
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	cam = Camera3D.new()
	cam.far = taxi.keeper.cam.far
	cam.near = 0.04
	add_child(cam)
	set_process(false)
	var car: Node3D = taxi.car.node
	var shader := Shader.new()
	shader.code = GLASS
	for m in MIRRORS:
		var quad := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = m[2]
		quad.mesh = q
		quad.layers = CarCockpit.MIRROR_LAYER
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var on := car.find_child(m[0], true, false) as Node3D if m[0] else car
		on.add_child(quad)
		quad.position = m[1]
		quad.visible = false   # plain glass until its first look: an undrawn picture is noise
		var out := {"quad": quad, "vp": null, "cam": null}
		_mirrors.append(out)
		if DisplayServer.get_name() == "headless":   # as car_cockpit.gd: nothing to see, and it crashed there
			continue
		var vp := SubViewport.new()
		vp.size = m[3]
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.mesh_lod_threshold = 6.0
		vp.positional_shadow_atlas_size = 0
		add_child(vp)
		var c := Camera3D.new()
		c.fov = m[4]
		c.near = m[5]
		c.far = FAR
		c.cull_mask = 0xFFFFF & ~CarCockpit.MIRROR_LAYER
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		vp.add_child(c)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("view", vp.get_texture())
		mat.set_shader_parameter("round_", 1.0 if m[0] else 0.0)
		quad.material_override = mat
		out.vp = vp
		out.cam = c


func start() -> void:
	_cut(0)
	_aim()
	cam.make_current()
	set_process(true)
	_hud(true)


## Back to the keeper's own eyes.
func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	_hud(false)
	taxi.keeper.cam.make_current()


func rolling() -> bool:
	return is_processing()


func _exit_tree() -> void:
	if is_processing():
		_hud(false)


func _hud(away: bool) -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		h.drive_fp = away


func _process(dt: float) -> void:
	tell(dt)
	_aim()
	_reflect(dt)


## On to the next shot when this one has run, or the end of the way is near.
func tell(dt: float) -> void:
	_t += dt
	var left := taxi.to_go()
	for i in range(LAST.size() - 1, -1, -1):
		if left < LAST[i][0] and taxi.state != "board":
			if shot != SHOTS.size() + i:
				_cut(SHOTS.size() + i)
			return
	if shot >= SHOTS.size():
		return
	var gone: bool = SHOTS[shot][1] == "pass" and _t > 1.0 and _car().basis.z.dot(_at.origin - _car().origin) > 9.0   # it has come by
	if (_t > SHOTS[shot][0] or gone) and taxi.state != "board":
		_cut(shot + 1 if shot + 1 < SHOTS.size() else AGAIN)


func _spec() -> Array:
	return SHOTS[shot] if shot < SHOTS.size() else LAST[shot - SHOTS.size()]


func _car() -> Transform3D:
	return (taxi.car.node as Node3D).get_global_transform_interpolated()


func _cut(i: int) -> void:
	shot = i
	seen[i] = true
	_t = 0.0
	var q := _spec()
	match q[1]:
		"stand":
			_at = _car()
		"pass":
			var p := taxi.way_at(q[2].z)
			var to := (taxi.way_at(q[2].z + 1.0) - p).normalized()
			_at = Transform3D(Basis(), p + to.cross(Vector3.UP) * q[2].x + Vector3.UP * q[2].y)
		"slot":
			_at = taxi.slot_at()


func _aim() -> void:
	var q := _spec()
	var long: float = q[0] if shot < SHOTS.size() else 7.0
	var k := smoothstep(0.0, 1.0, clampf(_t / long, 0.0, 1.0))
	var eye: Vector3 = (q[2] as Vector3).lerp(q[3], k)
	var at: Vector3 = (q[4] as Vector3).lerp(q[5], k)
	var car := _car()
	match q[1]:
		"car":
			cam.look_at_from_position(car * eye, car * at, car.basis.y)
		"track":
			var p := taxi.way_at(-eye.z)
			cam.look_at_from_position(p + Vector3.UP * eye.y + car.basis.x * eye.x, taxi.way_at(at.z) + Vector3.UP * at.y)
		"stand", "slot":
			cam.look_at_from_position(_at * eye, car * at)
		"pass":
			cam.look_at_from_position(_at.origin, car * at)
	cam.fov = q[6]


## The next mirror in the picture looks again.
func _reflect(dt: float) -> void:
	_next -= dt
	if _next > 0.0 or _mirrors[0].vp == null:
		return
	_next = maxf(_next + 1.0 / MIRROR_HZ, 0.0)
	for _k in _mirrors.size():
		_turn = (_turn + 1) % _mirrors.size()
		var m: Dictionary = _mirrors[_turn]
		var g: Transform3D = m.quad.get_global_transform_interpolated()
		var to: Vector3 = g.origin - cam.global_position
		if to.length() > 2.2 or to.dot(g.basis.z) > 0.0 or not cam.is_position_in_frustum(g.origin):
			continue
		var c: Camera3D = m.cam
		if c.environment == null:
			var world := cam.get_world_3d().environment
			if world == null or world.sky == null:
				return
			c.environment = CarCockpit.mirror_env(world)
		var car := _car()
		var n := g.basis.z.normalized()
		var d := to.normalized()
		var r := car.basis.inverse() * (d - 2.0 * d.dot(n) * n)
		r.x *= 0.25   # as in the keeper's own car: mostly straight back, as he has them set
		r.y = -0.02
		c.global_transform = Transform3D(Basis.looking_at(car.basis * r.normalized(), car.basis.y), g.origin)
		m.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		m.quad.visible = true
		looks += 1
		return
