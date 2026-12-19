class_name TripoSkin
extends Node
## A Tripo person (assets/models/tripo/*.glb, built by tools/tripo/stage3.py) is one skinned mesh. Guest still poses the
## plain joint nodes people.gltf has (Torso, Head, ArmL, ElbowL, LegL, KneeL...); this copies them onto the bones
## (b_Torso...) after Guest has moved them each frame.

var skel: Skeleton3D
var person: Node3D
var pairs := []   ## [bone index, joint, joint-to-bone offset at rest], parents before children
var _skel_inv: Transform3D
static var _cloth := {}   ## original mesh -> its re-weighted copy (built once per model, shared by every body)


func _init(p: Node3D) -> void:
	person = p
	skel = p.find_children("*", "Skeleton3D", true, false)[0]
	process_priority = 100   # after Guests has posed everyone this frame
	_skel_inv = _rel(skel).affine_inverse()
	for i in skel.get_bone_count():
		var j := p.find_child(skel.get_bone_name(i).trim_prefix("b_"), true, false) as Node3D
		if j:
			pairs.append([_depth(i), i, j, _rel(j).affine_inverse() * skel.get_bone_global_rest(i)])
	pairs.sort_custom(func(a, b): return a[0] < b[0])   # set_bone_global_pose reads the parent's pose
	assert(pairs.size() == 10, "a Tripo person needs all ten joints")
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			if not _cloth.has(mi.mesh):
				_cloth[mi.mesh] = _reweight(mi)
			mi.mesh = _cloth[mi.mesh]


## stage3.py splits everything below the hips between the legs at a 6 cm line down the middle, so a long coat, skirt,
## cape or apron tore open between the knees as they parted (walking) and sitting pulled the back of a skirt forward
## through the seat. As Biscuit's hips are weighted across (cat_rig.gd), cloth here is weighted by how far it hangs
## from the legs: on a leg it stays with that leg as before; further out it blends left to right across the full hip
## width, leaves the knee to the thigh (cloth does not fold at the knee) and gives part of its share to the hips, most
## of it behind the legs (so a seat does not pull a skirt's back forward through it; the front still lies on the lap).
## The snowman's ball has no legs in it at all. Only the leg weights change; arms and head stay as stage3 made them.
func _reweight(mi: MeshInstance3D) -> Mesh:
	var src: Mesh = mi.mesh
	var sk: Skin = mi.skin
	var idx := {}
	for i in sk.get_bind_count():
		idx[String(sk.get_bind_name(i)).trim_prefix("b_")] = i
	for j in ["Torso", "LegL", "LegR", "KneeL", "KneeR"]:
		if not idx.has(j):
			return src
	var hipL := _rel(person.find_child("LegL", true, false) as Node3D).origin
	var hipR := _rel(person.find_child("LegR", true, false) as Node3D).origin
	var knee_y := _rel(person.find_child("KneeL", true, false) as Node3D).origin.y
	var xl := absf(hipL.x - hipR.x) / 2.0
	var rl := xl * 0.95                # a leg's own radius: chibi legs touch in the middle
	var no_legs := String(src.resource_path).contains("snowman")
	var xf := _rel(mi)
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / maxi(1, vs.size())
		for v in vs.size():
			var w := {}
			for k in per:
				var b := bo[v * per + k]
				w[b] = w.get(b, 0.0) + we[v * per + k]
			var lL: float = w.get(idx.LegL, 0.0) + w.get(idx.KneeL, 0.0)
			var lR: float = w.get(idx.LegR, 0.0) + w.get(idx.KneeR, 0.0)
			var legs := lL + lR
			if legs < 0.002:
				continue
			var p := xf * vs[v]
			var kf: float = (w.get(idx.KneeL, 0.0) + w.get(idx.KneeR, 0.0)) / legs
			var toe := 0.14 * (1.0 - smoothstep(0.3 * knee_y, 0.6 * knee_y, p.y))   # a boot's toe reaches this far in front of its leg
			var dz := p.z - hipL.z
			dz = maxf(0.0, dz - toe) if dz > 0.0 else dz
			var d := minf(Vector2(p.x - hipL.x, dz).length(), Vector2(p.x - hipR.x, dz).length())
			var on := 1.0 - smoothstep(rl, rl + 0.06, d)      # 1 on a leg, 0 on cloth hanging clear of them
			var hard := lL / legs                             # stage3's own left share
			var soft := smoothstep(-1.4 * xl, 1.4 * xl, p.x * signf(hipL.x))
			var side := on * hard + (1.0 - on) * soft
			var back := 1.0 - smoothstep(-0.04, 0.06, p.z - hipL.z)   # cloth behind the legs; in front it rides on the lap
			var keep := legs * (on + (1.0 - on) * (1.0 - (0.15 + 0.4 * back) * smoothstep(rl, rl + 0.16, d)))
			if no_legs:
				keep = 0.0
			var knee := kf * on
			w[idx.Torso] = w.get(idx.Torso, 0.0) + legs - keep
			w[idx.LegL] = keep * side * (1.0 - knee)
			w[idx.KneeL] = keep * side * knee
			w[idx.LegR] = keep * (1.0 - side) * (1.0 - knee)
			w[idx.KneeR] = keep * (1.0 - side) * knee
			var top := w.keys()
			top.sort_custom(func(a, b): return w[a] > w[b])
			var sum := 0.0
			for k in mini(per, top.size()):
				sum += w[top[k]]
			for k in per:
				var has := k < top.size()
				bo[v * per + k] = top[k] if has else 0
				we[v * per + k] = (w[top[k]] / sum) if has and sum > 0.0 else 0.0
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(si, src.surface_get_material(si))
	return out


func _depth(i: int) -> int:
	var d := 0
	while skel.get_bone_parent(i) >= 0:
		i = skel.get_bone_parent(i)
		d += 1
	return d


## `n`'s transform in the person's space (works off the tree too, unlike global_transform).
func _rel(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != person:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _process(_dt: float) -> void:
	for p in pairs:
		skel.set_bone_global_pose(p[1], _skel_inv * _rel(p[2]) * p[3])
