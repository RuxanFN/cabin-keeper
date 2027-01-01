class_name RoofSnow
extends Node3D
## 2.0: now and then a clump of snow lets go of the cabin roof, slides off the eave and thumps into the yard (real rigid
## bodies on the roof's own colliders). More often with a big fire warming the roof, never in the first minute of a night.
## Child of the inn, so positions are inn-local. At most MAX clumps at once; each sleeps or times out, sinks and is freed.
## The eave is found at run time: march outward from the roof's middle with downward rays until the roof ends.

const MAX := 6
const LIFE := 7.0
const DIRS := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]   ## back and the two gable ends; the front is the porch

var _t := 60.0
var _mesh: Mesh
var _mat: ShaderMaterial
var _live: Array = []         ## [{body, age, hit, mi, base, sq}]
var dropped := 0              ## for the check


func _init() -> void:
	name = "RoofSnow"


func _ready() -> void:
	var sm := SphereMesh.new()   # low-poly lump
	sm.radius = 0.16
	sm.height = 0.22
	sm.radial_segments = 7
	sm.rings = 3
	_mesh = sm
	_mat = SnowLook.make()


func _physics_process(dt: float) -> void:
	for c in _live.duplicate():
		c.age += dt
		var b: RigidBody3D = c.body
		if not c.hit and b.global_position.y < global_position.y + 0.6 and b.get_colliding_bodies().size() > 0:
			c.hit = true   # landed in the yard: a soft thump where it fell
			if not c.slid:
				Sfx.play("land_out", b.global_position, 0.8, 0.8)
		if c.age > LIFE or (c.hit and b.sleeping):
			b.freeze = true
			b.collision_layer = 0   # Jolt can't scale a body unevenly: the mesh squashes, the body just stops colliding
			c.sq = c.sq.lerp(Vector3(1.3, 0.05, 1.3), 1.0 - exp(-dt * 2.0))   # settles into the drift
			c.mi.scale = c.base * c.sq
			if c.sq.y < 0.08:
				_live.erase(c)
				b.queue_free()
	if not GameState.n.get("live", false):
		return
	_t -= dt * (1.0 + float(GameState.n.get("fire", 0)) / 100.0)
	if _t <= 0.0:
		_t = 35.0 + randf() * 70.0
		drop()


## Let a clump go from a random spot along one eave. Returns false when no roof was found there.
func drop() -> bool:
	if _live.size() >= MAX:
		return false
	var dir: Vector3 = DIRS.pick_random()
	var side := Vector3(dir.z, 0, dir.x)
	var start := side * randf_range(-3.2, 3.2) if dir.x == 0.0 else side * randf_range(-2.4, 2.4)
	var eave := _eave(start, dir)
	if eave == Vector3.INF:
		return false
	var b := RigidBody3D.new()
	b.collision_layer = 0   # nothing bumps into a clump; it only lands on the cabin and the yard
	b.collision_mask = 1
	b.mass = 2.0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.6
	b.physics_material_override.bounce = 0.05
	b.contact_monitor = true
	b.max_contacts_reported = 2
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.scale = Vector3(randf_range(0.8, 1.4), randf_range(0.7, 1.0), randf_range(0.8, 1.3))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	add_child(b)
	b.global_position = to_global(eave - dir * 0.5 + Vector3(0, 0.2, 0))
	b.linear_velocity = global_basis * (dir * randf_range(1.2, 2.0))
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-1, 1), randf_range(-3, 3))
	var slid := randf() < 0.5 and not Sfx._outside()   # from indoors: the long hush down the roof, its own thump at the end
	if slid:
		Sfx.play("roof_slide", b.global_position + Vector3.DOWN, 0.9, 1.0, "Ambience", 6.0)
	_live.append({"body": b, "age": 0.0, "hit": false, "mi": mi, "base": mi.scale, "sq": Vector3.ONE, "slid": slid})
	dropped += 1
	return true


## The last roof point when marching from `start` along `dir` (inn-local), or INF when there is no roof there.
func _eave(start: Vector3, dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var last := Vector3.INF
	for i in 40:
		var p := to_global(start + dir * (i * 0.2))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 12, 0), p + Vector3(0, 2.2, 0))   # roof only: above the walls' tops
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			if last != Vector3.INF:
				return last
			continue
		last = to_local(hit.position)
	return Vector3.INF
