class_name SplitView
extends Node3D
## Splitting a log seen from close over it (chopping.gd; Christian, 2027-01-01: splitting is a 3D minigame). While the axe is up the view glides
## from your eyes to just over the log and back after the blow, and the sweet spot, the blade's line and the crack are drawn on the wood itself
## (split_guide.gdshader). This node stands in the middle of the log's upper end, its +z toward the keeper.

const SHADER := preload("res://shaders/split_guide.gdshader")
const EYE := Vector3(0, 0.50, 0.30)      ## of the view, from the log's end
const LOOK := Vector3(0, 0, 0.055)       ## what it looks at: a little this side of it, so the prompt stays under the log's end
const FOV := 46.0
const LIT := 1 << 1                      ## the render layer of the log, its pieces and the block: near them they are lit as your own arm is
const NEAR := Vector2(7.0, 4.0)          ## m from the block over which that light comes up
const FULL := 1.9                        ## ... and how strong it is: it stands in for the hands' brighter sky too
const GLIDE := 0.28                      ## s there, and back

var k := 0.0                             ## 0 your own eyes .. 1 over the log
var mat := ShaderMaterial.new()
var guide: MeshInstance3D
var _cam: Camera3D                       ## made when first needed: a camera added to a scene without one takes the picture
var _key := DirectionalLight3D.new()     ## ... by what the hands' moon (Hands._follow_world) is brighter than the yard's: nothing by day
var _crack_way := 0.0                    ## which way the crack runs, in the yard


func _init(r: float) -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	mat.shader = SHADER
	var end := PlaneMesh.new()
	end.size = Vector2.ONE * r * 2.0 * 1.05
	guide = MeshInstance3D.new()
	guide.name = "Guide"
	guide.mesh = end
	guide.material_override = mat
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guide.position.y = 0.004
	add_child(guide)
	_key.light_cull_mask = LIT
	_key.light_specular = 0.0
	_key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_key.visible = false
	add_child(_key)


## The blade bit here, its edge lying along `a` (as the shader's `grain`).
func cracked(a: float) -> void:
	_crack_way = a - rotation.y


## Every frame: `on` while the view belongs over the log, `crack` 0..1.
func tick(dt: float, on: bool, crack: float) -> void:
	mat.set_shader_parameter("crack", crack)
	mat.set_shader_parameter("crack_turn", _crack_way + rotation.y)
	var p := get_tree().get_first_node_in_group("player")
	var was := k
	k = move_toward(k, 1.0 if on and p else 0.0, dt / GLIDE)
	guide.visible = k > 0.0 or crack > 0.0
	var close := smoothstep(NEAR.x, NEAR.y, global_position.distance_to(p.global_position)) if p else 0.0
	_key.visible = close > 0.0 and p.get("hands") != null and p.hands._sky != null
	if _key.visible:
		var sun: DirectionalLight3D = p.hands._sky.sun
		_key.light_color = sun.light_color
		_key.light_energy = maxf(0.0, 1.5 * NightSky.I2E - sun.light_energy) * FULL * close
		_key.global_basis = Basis.looking_at(-(sun.global_basis.z * 0.6 + Vector3.UP * 0.8 + (p.global_position - global_position).normalized() * 0.6).normalized(), Vector3.UP.cross(p.global_basis.z))   # the moon's side, but from higher and more from yours: you see the log's end and its bark
	if k == 0.0:
		if was > 0.0 and _cam.current and p:
			p.cam.make_current()
		return
	if _cam == null:
		_cam = Camera3D.new()
		add_child(_cam)
	if was == 0.0:
		_cam.near = p.cam.near
		_cam.far = p.cam.far
		_cam.cull_mask = p.cam.cull_mask
		_cam.attributes = p.cam.attributes
		_cam.make_current()
		p.body.visible = false   # it hides itself a physics frame later: this one showed you the inside of your own face
	var e := smoothstep(0.0, 1.0, k)
	var there := global_transform * Transform3D(Basis.looking_at(LOOK - EYE), EYE)
	_cam.global_transform = (p.cam.get_global_transform_interpolated() as Transform3D).orthonormalized().interpolate_with(there.orthonormalized(), e)
	_cam.fov = lerpf(p.cam.fov, FOV, e)
