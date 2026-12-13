class_name PinePuffs
extends Node3D
## Snow shaken off the pine boughs when a gust rises: a few soft puffs drop from pines within REACH of the camera. A pool of
## one-shot GPUParticles3D, each moved onto a crown and restarted; the particles are round soft puffs (like the breath's), never
## sparkles. Add under the Forest (its `decor` gives the trees); the wind is `Snowfall.wind`, the same one `ck_wind` sways the pines with.

const REACH := 25.0   ## m: pines farther than this keep their snow
const POOL := 6
const COOLDOWN := 1.1

var trees: Array = []   ## [crown centre in this node's space, crown radius]
var fired := 0          ## puffs started so far (the check)
var _pool: Array[GPUParticles3D] = []
var _next := 0
var _avg := -1.0        ## the wind's slow average: a gust is the wind rising clear above it
var _cool := 0.0
var _idle := 8.0        ## seconds to the next light drop between gusts


func _ready() -> void:
	name = "PinePuffs"
	collect()
	for i in POOL:
		var p := _puff()
		add_child(p)
		_pool.append(p)


## The crowns from the Forest's trees (again once Forest has set them on the ground).
func collect() -> void:
	var src := (load("res://assets/models/trees.gltf") as PackedScene).instantiate()
	var tall := {}
	trees.clear()
	for t in (get_parent() as Forest).decor:
		if t.kind == "Tree_far":
			continue   # the far silhouettes are never within reach
		if not tall.has(t.kind):
			tall[t.kind] = (src.find_child(t.kind + "Mesh", true, false) as MeshInstance3D).mesh.get_aabb().end.y
		var h: float = tall[t.kind] * t.s * t.sy
		trees.append([Vector3(t.x, t.get("y", 0.0) + h * 0.42, t.z), h * 0.3])   # [mid-crown, crown reach]
	src.free()


static func _puff() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 24
	p.lifetime = 2.4
	p.explosiveness = 0.8
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.direction = Vector3.DOWN
	pm.spread = 40.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, -0.7, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 2.6))
	pm.scale_curve = CurveTexture.new()
	pm.scale_curve.curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.18, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	pm.color_ramp = GradientTexture1D.new()
	pm.color_ramp.gradient = g
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = CarCockpit._puff_tex()
	q.material = m
	p.draw_pass_1 = q
	return p


## True while the wind is clearly above its own slow average.
func gusting() -> bool:
	return _avg > 0.0 and Snowfall.wind.length() > _avg * 1.2 + 0.15


## Start one puff on tree `i` (also what the check calls). `light`: a little slip of snow, not a gust's shake.
func shake(i: int, night := 0.0, light := false) -> void:
	var p := _pool[_next]
	p.amount_ratio = 0.35 if light else 1.0
	_next = (_next + 1) % POOL
	var w := Snowfall.wind
	var a := randf() * TAU   # off the outer boughs, where the snow can be seen, not from inside the needles
	p.position = trees[i][0] + Vector3(cos(a), randf_range(-0.25, 0.3), sin(a)) * trees[i][1] * 1.05
	var pm := p.process_material as ParticleProcessMaterial
	pm.gravity = Vector3(w.x * 0.18, -0.7, w.y * 0.18)   # the gust carries it downwind as it falls
	(p.draw_pass_1.material as StandardMaterial3D).albedo_color = Color(0.9, 0.93, 0.97).lerp(Color(0.38, 0.43, 0.55), night) * Color(1, 1, 1, 0.5)
	p.restart()
	p.emitting = true
	fired += 1


func _process(dt: float) -> void:
	var sp := Snowfall.wind.length()
	_avg = sp if _avg < 0.0 else lerpf(_avg, sp, 1.0 - exp(-dt / 6.0))
	_cool -= dt
	_idle -= dt
	if not gusting():
		if _idle <= 0.0:   # now and then, gust or not, a little snow slips off a bough nearby
			_idle = randf_range(6.0, 15.0)
			var some := _near()
			if not some.is_empty():
				shake(some.pick_random(), _night(), true)
		return
	if _cool > 0.0:
		return
	var near := _near()
	if near.is_empty():
		return
	_cool = COOLDOWN
	var night := _night()
	near.shuffle()
	for k in mini(near.size(), randi_range(1, 3)):
		shake(near[k], night)


func _near() -> Array:
	var cam := get_viewport().get_camera_3d()
	var near := []
	if cam == null:
		return near
	var at := to_local(cam.global_position)
	for i in trees.size():
		if trees[i][0].distance_to(at) < REACH:
			near.append(i)
	return near


func _night() -> float:
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	return 1.0 - smoothstep(-0.15, 0.15, sky.sun_dir.y) if sky else 1.0
