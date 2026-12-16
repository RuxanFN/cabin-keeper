class_name TripoSkin
extends Node
## A Tripo person (assets/models/tripo/*.glb, built by tools/tripo/stage3.py) is one skinned mesh. Guest still poses the
## plain joint nodes people.gltf has (Torso, Head, ArmL, ElbowL, LegL, KneeL...); this copies them onto the bones
## (b_Torso...) after Guest has moved them each frame.

var skel: Skeleton3D
var person: Node3D
var pairs := []   ## [bone index, joint, joint-to-bone offset at rest], parents before children
var _skel_inv: Transform3D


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
