class_name CarRider
extends RefCounted
## Somebody in another driver's car (npc_car_model.gd): a guest's own body, or one of the made-up people, posed once in the
## seat and baked to one still mesh. A live body is a skeleton, twenty joints and a script a frame, for a face behind glass.

const ROOM := {"wagon": 0.92, "sedan": 0.875, "pickup": 1.02, "hatch": 0.90, "taxi": 0.95}   ## m from the top of the cushion to the headlining
const CABBIE := "res://assets/models/riders/cabbie.scn"   ## the taxi's own driver (tools/tripo/sculpt_cabbie.py), never picked at random
const CABBIE_GRIP := Vector3(0.16, 0.34, 0.44)   ## from the taxi's SeatL to its steering wheel's rim (build_npc_cars.py, wheel_y), at four and eight
const FACE_LAYER := 1 << 19   ## Guest.FACE_LAYER: the eyes are decals that only paint this layer


## `g` (in the tree) as they sit: hands forward on the wheel for a driver, in the lap beside one. Origin: under them on the cushion.
## `grip`: where the left hand holds the wheel, from there (the right one mirrors it); without it the arms just reach forward.
static func of(g: Guest, driver := true, grip := Vector3.ZERO) -> Node3D:
	var root := Node3D.new()
	root.name = "Rider"
	var rot := g.arms.map(func(a): return a.rotation) + g.elbows.map(func(e): return e.rotation)
	var was := g.gaiter   # pose_sit eases out of a walk; there is none here
	g.gaiter = null
	g.pose_sit(true, 0.0)
	for i in 2:
		g.arms[i].rotation = Vector3(-1.05 if driver else -0.45, 0, (-0.4 if i == 0 else 0.4))   # hands in: the door is close
		g.elbows[i].rotation.x = -0.45 if driver else -0.95
		if grip != Vector3.ZERO:
			g.reach_arm(i, g.global_position + g.global_basis.orthonormalized() * Vector3(signf(g.arms[i].position.x) * grip.x, grip.y, grip.z))
	if g.skin:
		for p in g.skin.pairs:
			g.skin.skel.set_bone_global_pose(p[1], g.skin._skel_inv * g.skin._rel(p[2]) * p[3])
		g.skin.skel.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)   # now, not at the end of the frame: the bake reads it
	var inv := g.global_transform.affine_inverse()
	var up := Transform3D(Basis.from_scale(g.scale), Vector3.ZERO) * inv
	for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not _shown(mi, g.person):
			continue
		var m := MeshInstance3D.new()
		m.mesh = mi.bake_mesh_from_current_skeleton_pose() if mi.skin else mi.mesh
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, mi.get_active_material(i))
		m.transform = up * mi.global_transform
		m.layers |= FACE_LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the car's own shadow covers them
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(m)
	if g.skin and g.skin.eyes:
		var e := g.skin.skel.get_bone_global_pose(g.skin._head[1]) * (g.skin._head[3] as Transform3D).affine_inverse()
		for d in g.skin.eyes.get_children():
			if d is Decal and d.visible:
				var c := d.duplicate() as Decal
				c.transform = up * g.skin.skel.global_transform * e * (d as Decal).transform
				root.add_child(c)
	g.pose_sit(false)
	g.gaiter = was
	for i in 2:
		g.arms[i].rotation = rot[i]
		g.elbows[i].rotation = rot[2 + i]
	return root


## One of the made-up people at the wheel, a different one each time (tools/bake_riders.gd saves them), to instantiate.
static func made_up(rng: RandomNumberGenerator) -> PackedScene:
	var keys: Array = Guests.TRIPO_FEMALE + Guests.TRIPO_MALE
	return load("res://assets/models/riders/%s.scn" % keys[rng.randi() % keys.size()])


## How high they reach above the cushion.
static func top(r: Node3D) -> float:
	var y := 0.0
	for m in r.get_children():
		if m is MeshInstance3D:
			y = maxf(y, (m.transform * m.get_aabb()).end.y)
	return y


## Sit `r` in the car's left (0) or right seat, a size smaller if their hat would touch the headlining.
static func seat(r: Node3D, model: Node3D, side := 0) -> void:
	var at := model.find_child("SeatL" if side == 0 else "SeatR") as Node3D
	r.scale = Vector3.ONE * minf(1.0, float(ROOM[model.kind]) / maxf(0.1, top(r)))
	r.rotation.y = PI   # people face +Z, cars -Z
	at.add_child(r)


static func _shown(n: Node3D, body: Node) -> bool:
	var p: Node = n
	while p and p != body:
		if p is Node3D and not p.visible:
			return false
		p = p.get_parent()
	return true
