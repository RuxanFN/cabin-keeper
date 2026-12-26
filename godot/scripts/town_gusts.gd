class_name TownGusts
extends Node3D
## A gust in Maplewood Falls (2.0, Kevin 2026-12-23): as the wind rises (Snowfall.wind, the same gusts the trees sway in), powder
## blows off the roofs near the keeper and low sheets of it slide over the ground. The same lit powder as PinePuffs. town.gd adds it
## as `Gusts`, in town space.

const REACH := 32.0      ## m: roofs farther than this keep their snow
const EVERY := 1.3       ## s between puffs while it blows
const POOL := 4          ## of each kind
## shop node -> the middle of its roof ridge, in its own space (measured on the clay models)
const RIDGES := {"Records": Vector3(0, 4.9, -2.5), "Hardware": Vector3(0, 4.9, -2.5), "Library": Vector3(0, 7.85, -4.5), "Church": Vector3(0, 12.1, -11.0),
	"Post": Vector3(-2.0, 5.65, -2.6), "Bakery": Vector3(0, 6.4, 0.1), "Cafe": Vector3(0, 5.0, -0.2), "Grocery": Vector3(0, 5.9, 0.1), "Diner": Vector3(0, 3.7, -1.0)}

var roofs: Array[Vector3] = []
var blown := 0           ## puffs so far (the check)
var _roof: Array[GPUParticles3D] = []
var _sheet: Array[GPUParticles3D] = []
var _next := 0
var _avg := -1.0         ## the wind's slow average
var _cool := 0.0


func _ready() -> void:
	name = "Gusts"
	var town := get_parent()
	for b in town.layout.get("buildings", []):
		roofs.append(Vector3(float(b.x), float(b.h) + 0.45, float(b.z)))   # the snow on the ridge is about that much over `h`
	for k in RIDGES:
		roofs.append((town.get_node(k) as Node3D).transform * (RIDGES[k] as Vector3))
	for i in POOL:
		_roof.append(_powder(48, 3.0, 1.3, 0.85, Vector3(2.4, 0.1, 2.4)))
		_sheet.append(_powder(110, 2.4, 0.7, 0.16, Vector3(3.2, 0.02, 3.2)))   # thin and many: a sheet, not a cloud
		Fx.vapor_mat(_sheet[i]).set_shader_parameter("soft", 0.5)
		Fx.vapor_mat(_sheet[i]).set_shader_parameter("lumps", 0.2)   # lumpy ones this small look like popcorn on the road


func _powder(n: int, life: float, size: float, opacity: float, box: Vector3) -> GPUParticles3D:
	var p := Fx.powder(n, life, size, opacity)
	p.explosiveness = 0.35
	p.visibility_aabb = AABB(Vector3(-14, -5, -14), Vector3(28, 10, 28))
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.spread = 12.0
	add_child(p)
	return p


func gusting() -> bool:
	return _avg > 0.0 and Snowfall.wind.length() > _avg * 1.2 + 0.15


func _process(dt: float) -> void:
	var sp := Snowfall.wind.length()
	_avg = sp if _avg < 0.0 else lerpf(_avg, sp, 1.0 - exp(-dt / 6.0))
	_cool -= dt
	if _cool <= 0.0 and gusting():
		_cool = EVERY
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			blow(to_local(cam.global_position))


## One roof near `at` (town space) and one stretch of open ground let go of their loose snow.
func blow(at: Vector3) -> void:
	var w := (global_basis.inverse() * Vector3(Snowfall.wind.x, 0, Snowfall.wind.y)).limit_length(5.0)
	w = w.normalized() * maxf(w.length(), 1.8)   # a gust, however light the night's wind
	var near := roofs.filter(func(r): return Vector2(r.x - at.x, r.z - at.z).length() < REACH)
	if not near.is_empty():
		var roof: Vector3 = near.pick_random()
		_send(_roof[_next], roof, w, 0.55, -0.35)
		if randf() < 0.35:   # and a shop sign under it swings
			Sfx.play("sign_creak", to_global(Vector3(roof.x, 3.0, roof.z)), 1.0, 1.0, "SFX", 3.0)
	var a := randf() * TAU
	var spot := at + Vector3(cos(a), 0, sin(a)) * randf_range(5.0, 14.0)
	var q := PhysicsRayQueryParameters3D.create(to_global(Vector3(spot.x, at.y + 12.0, spot.z)), to_global(Vector3(spot.x, at.y - 6.0, spot.z)))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.normal.y > 0.9 and to_local(hit.position).y < at.y - 0.8 and to_local(hit.position).y < 1.0:   # the street, not a roof or a bench
		_send(_sheet[_next], to_local(hit.position) + Vector3.UP * 0.08, w, 1.5, 0.0)
	_next = (_next + 1) % POOL


func _send(p: GPUParticles3D, at: Vector3, w: Vector3, k: float, fall: float) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	p.position = at
	pm.direction = w.normalized() if w.length() > 0.01 else Vector3.RIGHT   # in the emitter's own space; gravity is the world's
	pm.initial_velocity_min = w.length() * k * 0.5
	pm.initial_velocity_max = w.length() * k * 0.9
	pm.gravity = global_basis * (w * k * 0.12) + Vector3.UP * fall
	p.restart()
	p.emitting = true
	blown += 1


## --inn --check (--only air): a rising wind blows snow about, a steady one does not.
func check(at: Vector3) -> String:
	var was := Snowfall.wind
	Snowfall.wind = Vector2(1.0, 0.5)
	_avg = -1.0
	_process(0.1)
	var n := blown
	_cool = 0.0
	_process(0.1)
	var calm := blown == n
	Snowfall.wind = Vector2(3.0, 1.5)
	_cool = 0.0
	_process(0.01)
	var before := blown
	blow(at)
	Snowfall.wind = was
	if roofs.size() < 15:
		return "gusts: only %d roofs" % roofs.size()
	if not calm or before == blown:
		return "gusts: calm %s, %d puffs in a gust" % [calm, blown - before]
	return ""
