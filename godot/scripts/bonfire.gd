class_name Bonfire
extends Node3D
## 1.0's bonfire (Prop_firepit at PIT_AT, `N.pit`): a stone ring with three log seats behind the cabin, always there. E with a
## piece of firewood lights it; it throws warm light, flames and embers, and keeps the keeper warm within 3.2 m (`near()`).
## Add under the Inn node. Warming is read by the fire PR's body temperature through `near()`.

const AT := Vector3(5.9, 0, -5.9)
const LIB := preload("res://assets/models/props.gltf")

var light: OmniLight3D
var flames: GPUParticles3D
var embers: GPUParticles3D
var _t := 0.0


func _ready() -> void:
	name = "Bonfire"
	position = AT
	var src := LIB.instantiate()
	var m := src.get_node("Prop_firepit")
	src.remove_child(m)
	src.free()
	m.transform = Transform3D.IDENTITY
	add_child(m)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.0, 1.5)
	cs.shape = box
	body.add_child(cs)
	body.position.y = 0.5
	add_child(body)
	light = OmniLight3D.new()
	light.light_color = Color("FF9A4A")
	light.omni_range = 11.0
	light.omni_attenuation = 1.6
	light.position.y = 0.75
	light.light_energy = 0.0
	add_child(light)
	flames = _particles(90, 0.6, Vector2(0.28, 0.28), true)
	embers = _particles(24, 1.3, Vector2(0.04, 0.04), false)
	var u := Usable.new()
	u.position = Vector3(0, 0.3, 0)
	u.radius = 2.3
	u.pick_radius = 0.9
	u.label = _label
	u.used.connect(func(_p): light_it())
	add_child(u)
	OutsideProps.settle(self)   # onto the yard terrain, not hovering over it


func _label() -> String:
	if GameState.n.get("pit", false):
		return ""
	return "E: light the fire pit (1 firewood)" if int(GameState.n.get("wood", 0)) > 0 else "The fire pit needs a piece of firewood"


## 1.0 lightPit().
func light_it() -> bool:
	if GameState.n.get("pit", false) or int(GameState.n.get("wood", 0)) <= 0:
		return false
	GameState.n["wood"] = int(GameState.n.wood) - 1
	GameState.n["pit"] = true
	embers.restart()
	return true


## 1.0 nearPit(): lit and within 3.2 m.
func near(p: Vector3) -> bool:
	return GameState.n.get("pit", false) and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 3.2


func _particles(amount: int, life: float, size: Vector2, is_flame: bool) -> GPUParticles3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.85, 0.5, 1) if is_flame else Color(1, 0.7, 0.3, 1), Color(1, 0.45, 0.1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.22, 0.02, 0.22) if is_flame else Vector3(0.15, 0.02, 0.15)
	pm.direction = Vector3.UP
	pm.spread = 14.0 if is_flame else 40.0
	pm.initial_velocity_min = 0.3 if is_flame else 0.8
	pm.initial_velocity_max = 0.75 if is_flame else 1.8
	pm.gravity = Vector3(0, 0.2, 0) if is_flame else Vector3(0, -0.5, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = shrink
	pm.scale_curve = ct
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = pm
	p.draw_pass_1 = quad
	p.position = Vector3(0, 0.18 if is_flame else 0.5, 0)
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	add_child(p)
	return p


func _process(dt: float) -> void:
	_t += dt
	var lit: bool = GameState.n.get("pit", false)
	light.light_energy = (3.2 + sin(_t * 9.0) * 0.4 + sin(_t * 23.0) * 0.3) * NightSky.I2E if lit else 0.0
	flames.emitting = lit
	embers.emitting = lit
