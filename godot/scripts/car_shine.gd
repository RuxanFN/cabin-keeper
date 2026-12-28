class_name CarShine
extends ReflectionProbe
## The sky, a treeline and the snow mirrored in car bodies: paint, chrome, glass. The game has no sky reflections (sky.gd
## `three_look`), so only meshes on LAYER (`on`) pick this probe up and nothing else changes. It draws the sky and one small
## dome (`_ground`) no camera sees, one face a frame, and again when the sky's colour has moved on, so it costs next to nothing. sky.gd adds one.

const LAYER := 1 << 11
const UNSEEN := 1 << 20      ## past the 20 layers a camera draws: only the probe asks for it
const REACH := 20000.0   ## m, the whole map
const MOVED := 0.12      ## share of its brightness the sky changes by before it is drawn again
const EVERY := 4.0       ## s at least between two drawings

var _sky: NightSky
var _was := Color(-1, -1, -1)
var _wait := 0.0
var _ground := ShaderMaterial.new()


func _init(sky: NightSky = null) -> void:
	_sky = sky
	name = "CarShine"
	size = Vector3.ONE * REACH
	cull_mask = UNSEEN
	reflection_mask = LAYER
	ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	update_mode = ReflectionProbe.UPDATE_ONCE
	intensity = 0.8
	var dome := MeshInstance3D.new()
	dome.mesh = SphereMesh.new()
	(dome.mesh as SphereMesh).radius = 20.0
	(dome.mesh as SphereMesh).height = 40.0
	_ground.shader = preload("res://shaders/car_shine.gdshader")
	dome.material_override = _ground
	dome.layers = UNSEEN
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dome)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or _sky == null:
		return
	var now := _sky.hor + _sky.top
	if absf(now.r - _was.r) + absf(now.g - _was.g) + absf(now.b - _was.b) < MOVED * maxf(now.r + now.g + now.b, 0.02):
		return
	_was = now
	_wait = EVERY
	var lit := now * 0.5   # the snow has the sky's light, a little bluer than its horizon
	_ground.set_shader_parameter("snow", _v(_sky.hor.lerp(lit, 0.5)) * 0.95)
	_ground.set_shader_parameter("snow_near", _v(lit) * 0.45)
	_ground.set_shader_parameter("trees", _v(lit) * Vector3(0.10, 0.13, 0.14))
	position.y = 0.0 if position.y > 0.0 else 0.01   # a moved probe draws itself again, one face a frame


static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## Lets everything under `n` that `wants` (all of it by default) mirror the sky.
static func on(n: Node, wants := Callable()) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not wants.is_valid() or wants.call(mi):
			mi.layers |= LAYER
