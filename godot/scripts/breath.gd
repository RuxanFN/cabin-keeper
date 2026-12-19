class_name Breath
extends Node3D
## Breath showing in the cold: a soft puff every few seconds from the keeper's mouth while outside, and from everyone
## else walking about outdoors (the "walkers" group: guests, visitors, road people) within 18 m. Brighter after dusk.
## Reuses the car's breath puff (CarCockpit.breath_puff). Add one to any outdoor scene.

const EVERY := 3.6       ## s between breaths
const NEAR := 18.0       ## m: walkers farther than this keep their breath to themselves
const POOL := 8

var _pool: Array[GPUParticles3D] = []
var _next := 0
var _due := {}           ## walker instance id -> seconds until its next breath


func _ready() -> void:
	for i in POOL:
		var p := CarCockpit.breath_puff()
		add_child(p)
		_pool.append(p)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	var night := 1.0 - smoothstep(-0.15, 0.15, sky.sun_dir.y) if sky else 1.0
	var inn := sky.inn if sky else null
	for w in get_tree().get_nodes_in_group("walkers"):
		var n := w as Node3D
		if n == null or not n.is_visible_in_tree():
			continue
		var id := n.get_instance_id()
		_due[id] = float(_due.get(id, randf() * EVERY)) - dt
		if _due[id] > 0.0:
			continue
		_due[id] = EVERY * randf_range(0.8, 1.2)
		if inn != null:
			var q := inn.to_local(n.global_position)
			if not Fire.outside_at(q.x, q.z):
				continue
		var at: Vector3
		var fwd: Vector3
		if n.is_in_group("player"):
			if n.get("cam") != cam:   # in the car: its own breath mists the glass
				continue
			if Chopping.holding_axe() and cam.global_rotation.x < -0.1:   # looking down at the cut: the puff would hang over it
				continue
			at = cam.global_position + cam.global_basis * Vector3(0, -0.12, -0.16)
			fwd = -cam.global_basis.z
		else:
			if n.global_position.distance_to(cam.global_position) > NEAR:
				continue
			var head := n.get("head") as Node3D
			at = head.global_position if head else n.global_position + Vector3(0, 1.55, 0)
			fwd = (head if head else n).global_basis.z
			at += fwd.normalized() * 0.12
		_puff(at, fwd, 0.13 + 0.12 * night)


func _puff(at: Vector3, fwd: Vector3, alpha: float) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % POOL
	p.global_position = at
	var f := Vector3(fwd.x, 0.15, fwd.z).normalized()
	(p.process_material as ParticleProcessMaterial).direction = p.global_basis.inverse() * f
	(p.draw_pass_1.material as StandardMaterial3D).albedo_color.a = alpha
	p.restart()
	p.emitting = true
