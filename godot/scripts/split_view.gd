class_name SplitView
extends Node3D
## Splitting a log seen from close over it (chopping.gd; Christian, 2027-01-01: splitting is a 3D minigame). While the axe is up the view glides
## from your eyes to just over the log and back after the blow, and the sweet spot, the blade's line and the crack are drawn on the wood itself
## (split_guide.gdshader). This node stands in the middle of the log's upper end, its +z toward the keeper.

const SHADER := preload("res://shaders/split_guide.gdshader")
const EYE := Vector3(0, 0.50, 0.30)      ## of the view, from the log's end
const LOOK := Vector3(0, 0, 0.055)       ## what it looks at: a little this side of it, so the prompt stays under the log's end
const FOV := 46.0
const LIGHT := 0.55                      ## a little warm light on the log, so its end can be read at night
const GLIDE := 0.28                      ## s there, and back

var k := 0.0                             ## 0 your own eyes .. 1 over the log
var mat := ShaderMaterial.new()
var _cam: Camera3D                       ## made when first needed: a camera added to a scene without one takes the picture
var _lamp := OmniLight3D.new()
var _crack_way := 0.0                    ## which way the crack runs, in the yard


func _init(r: float) -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	mat.shader = SHADER
	var end := PlaneMesh.new()
	end.size = Vector2.ONE * r * 2.0 * 1.05
	var guide := MeshInstance3D.new()
	guide.name = "Guide"
	guide.mesh = end
	guide.material_override = mat
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guide.position.y = 0.004
	add_child(guide)
	_lamp.position = Vector3(-0.25, 0.55, 0.35)
	_lamp.omni_range = 1.3
	_lamp.light_color = Color("ffd9a8")
	_lamp.light_specular = 0.0
	_lamp.visible = false
	add_child(_lamp)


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
	visible = k > 0.0 or crack > 0.0
	_lamp.visible = k > 0.0
	_lamp.light_energy = LIGHT * k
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
