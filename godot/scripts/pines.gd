class_name Pines
## Plants the 1.0 pines (Tree_pine1..4 from trees.gltf): one MultiMesh per kind, plus a trunk collider where `solid` says so.

const TREES := preload("res://assets/models/trees.gltf")


static func plant(parent: Node3D, spots: Dictionary, solid: Callable = Callable()) -> void:
	var src := TREES.instantiate()
	for kind in spots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.find_child("Tree_pine%dMesh" % kind).mesh
		mm.instance_count = spots[kind].size()
		for i in spots[kind].size():
			mm.set_instance_transform(i, spots[kind][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		parent.add_child(mi)
		for xf in spots[kind]:
			if solid.is_valid() and solid.call(xf):
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.4
				cyl.height = 4.0
				shape.shape = cyl
				body.add_child(shape)
				body.position = xf.origin + Vector3.UP * 2.0
				parent.add_child(body)
	src.free()
