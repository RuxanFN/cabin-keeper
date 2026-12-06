class_name Pines
## Plants the 1.0 pines (Tree_pine1..4 from trees.gltf): one MultiMesh per kind, plus a trunk collider where `solid` says so.

const TREES := preload("res://assets/models/trees.gltf")
const PINE := preload("res://shaders/pine.gdshader")
static var _dressed := {}   ## source mesh -> the same mesh with shader needles


## The tree mesh with its Needles* surfaces on shaders/pine.gdshader (per-tree colour, bough shading, wrap light).
static func dress(mesh: Mesh) -> Mesh:
	if mesh == null or _dressed.has(mesh):
		return _dressed.get(mesh, mesh)
	var m := mesh.duplicate() as Mesh
	var top := mesh.get_aabb().end.y
	for i in m.get_surface_count():
		var src := m.surface_get_material(i) as BaseMaterial3D
		if src == null or not src.resource_name.begins_with("Needles"):
			continue
		var sm := ShaderMaterial.new()
		sm.shader = PINE
		sm.set_shader_parameter("albedo", src.albedo_color)
		sm.set_shader_parameter("height", top)
		m.surface_set_material(i, sm)
	_dressed[mesh] = m
	return m


## Every mesh under a tree node (the yard pines are real groups) on the dressed needles.
static func dress_node(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = dress(mi.mesh)


static func plant(parent: Node3D, spots: Dictionary, solid: Callable = Callable()) -> void:
	var src := TREES.instantiate()
	for kind in spots:
		if spots[kind].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dress(src.find_child(("Tree_pine%dMesh" % kind) if kind is int else (kind + "Mesh")).mesh)   # kind: 1..4, or a node name such as "Tree_young"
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
