extends Node3D
## Makes the inn's inside usable: E at a dining chair sits you down (E again stands you up), E at the hearth lights or
## puts out the fire. Built by inn.gd; every position is in the inn's own space (the 1.0 cabin's coordinates).

const FIRE_AT := Vector3(0.38, 0.12, -2.5)     ## under the cauldron
const HEARTH_USE := Vector3(0.4, 0, -1.5)
const SEATS := [[Vector3(-2.75, 0, 0.95), Vector3(0, 0, 1)], [Vector3(-2.75, 0, 2.45), Vector3(0, 0, -1)]]   ## [where, facing]
const SEAT_EYE := 1.15
const COZY := 0.35                              ## the hearth light with the fire out
const BLAZE := 1.8

var lit := false
var _light: OmniLight3D
var _flames: GPUParticles3D
var _stand_at := {}                             ## player -> where they stood before sitting


func _ready() -> void:
	_light = get_parent().get_node("Hearth")
	_light.light_energy = COZY
	_build_flames()
	for s in SEATS:
		var u := _usable(s[0], 1.2)
		u.label = func(): return "E: stand up" if _sitting() else "E: sit down"
		u.used.connect(_seat.bind(s, u))
	var h := _usable(HEARTH_USE, 1.9)
	h.label = func(): return "" if _sitting() else ("E: put out the fire" if lit else "E: light the fire")
	h.used.connect(func(_p): set_lit(not lit))


func _usable(at: Vector3, radius: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	add_child(u)
	return u


func _sitting() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and p.seated


func _seat(p: Node3D, seat: Array, _u: Usable) -> void:
	if p.seated:
		p.stand(_stand_at.get(p, p.global_position))
		return
	_stand_at[p] = p.global_position
	var dir: Vector3 = get_parent().global_basis * seat[1]
	p.sit(get_parent().to_global(seat[0] + seat[1] * 0.05), atan2(-dir.x, -dir.z), SEAT_EYE)


func set_lit(on: bool) -> void:
	lit = on
	_flames.emitting = on
	if not on:
		_light.light_energy = COZY


func _process(_dt: float) -> void:
	if lit:
		var t := Time.get_ticks_msec() / 1000.0
		_light.light_energy = BLAZE + 0.25 * sin(t * 9.0) + 0.15 * sin(t * 23.0)


func _build_flames() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 0.85, 0.5, 1), Color(1, 0.45, 0.1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.28, 0.02, 0.12)
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, 0.2, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = shrink
	pm.scale_curve = ct
	_flames = GPUParticles3D.new()
	_flames.position = FIRE_AT
	_flames.amount = 40
	_flames.lifetime = 0.9
	_flames.process_material = pm
	_flames.draw_pass_1 = quad
	_flames.emitting = false
	_flames.local_coords = true
	add_child(_flames)
