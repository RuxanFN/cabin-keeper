class_name Pines
## Plants the 1.0 pines (Tree_pine1..4 from trees.gltf): one MultiMesh per kind, plus a trunk collider where `solid` says so.

const TREES := preload("res://assets/models/trees.gltf")
const PINE := preload("res://shaders/pine.gdshader")
const PART := preload("res://shaders/tree_part.gdshader")   ## snow and bark: the same sway as the needles
static var _dressed := {}   ## source mesh -> the same mesh with shader needles


## The tree mesh on shaders/pine.gdshader: the Needles* surfaces get the per-tree colour, bough shading and wrap light; the
## snow and the bark go on tree_part.gdshader, which sways them the same, so the snow rides its boughs instead of hanging
## still in the air while the needles lean.
static func dress(mesh: Mesh) -> Mesh:
	if mesh == null or _dressed.has(mesh):
		return _dressed.get(mesh, mesh)
	var m := mesh.duplicate() as Mesh
	var top := mesh.get_aabb().end.y
	for i in m.get_surface_count():
		var src := m.surface_get_material(i) as BaseMaterial3D
		if src == null:
			continue
		var n := String(src.resource_name)
		var needles := n.begins_with("Needles")
		if not (needles or n == "TreeSnow" or n.ends_with("Bark") or n.ends_with("Leaves")):   # (the maples' leaves sway too)
			continue
		var sm := ShaderMaterial.new()
		sm.resource_name = n   # code that looks surfaces up by material name still finds them
		sm.shader = PINE if needles else PART
		sm.set_shader_parameter("albedo", src.albedo_color)
		sm.set_shader_parameter("height", top)
		if not needles:
			sm.set_shader_parameter("roughness", src.roughness)
		m.surface_set_material(i, sm)
	_dressed[mesh] = m
	return m


## Every mesh under a tree node (the yard pines are real groups) on the dressed needles.
static func dress_node(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = dress(mi.mesh)


## `lod` > 0 (the drive): trees are grouped in CELL-metre clusters. Each cluster draws Tree_far (285 tris) past `lod` m,
## and its detailed pines are visibility children of that far cluster, so the two crossfade (FADE) instead of popping.
## `lod_of(cell_centre) -> float`, if given, overrides `lod` per cluster (a cluster sitting in the fade band shimmers).
const CELL := 40.0
const FADE := 12.0


static func plant(parent: Node3D, spots: Dictionary, solid: Callable = Callable(), lod: float = 0.0, lod_of: Callable = Callable()) -> void:
	spots = vary(spots)
	var src := TREES.instantiate()
	var far_mesh: Mesh = dress(src.find_child("Tree_farMesh").mesh) if lod > 0.0 else null
	var far_h: float = far_mesh.get_aabb().end.y if far_mesh else 1.0
	var cells := {}   ## Vector2i -> {kind: [xf]}
	for kind in spots:
		for xf in spots[kind]:   # a kind with no spots adds nothing
			var c := Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)) if lod > 0.0 else Vector2i.ZERO
			cells.get_or_add(c, {}).get_or_add(kind, []).append(xf)
	for c in cells:
		var far: MultiMeshInstance3D = null
		if far_mesh:
			var fx := []
			for kind in cells[c]:
				var k: float = _kind_mesh(src, kind).get_aabb().end.y / far_h   # same height as the pine it stands for
				for xf in cells[c][kind]:
					fx.append(xf * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
			far = _mmi(far_mesh, fx)
			far.name = "FarPines_%d_%d" % [c.x, c.y]
			far.visibility_range_begin = lod_of.call(Vector3((c.x + 0.5) * CELL, 0, (c.y + 0.5) * CELL)) if lod_of.is_valid() else lod
			far.visibility_range_begin_margin = FADE
			far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES   # fades its near pines in as it fades out
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # past the LOD distance, beyond the moon's 45 m shadow reach
			parent.add_child(far)
		for kind in cells[c]:
			var mi := _mmi(dress(_kind_mesh(src, kind)), cells[c][kind])
			parent.add_child(mi)
			if far:
				mi.visibility_parent = mi.get_path_to(far)
	for kind in spots:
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


static func _mmi(mesh: Mesh, xfs: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


## Kinds 1..4 are what the scatterers pick; about 40% of each becomes its look-alike 5..8 (by where it stands, so the same
## spot always grows the same tree): 1 classic -> 5 round fir, 2 slender -> 6 twin top, 3 short wide -> 8 snow gumdrop,
## 4 old -> 7 wind-swept.
const VARIANT := {1: 5, 2: 6, 3: 8, 4: 7}


static func vary(spots: Dictionary) -> Dictionary:
	var out := {}
	for kind in spots:
		for xf in spots[kind]:
			var k = kind
			if kind is int and VARIANT.has(kind) and fposmod(sin(xf.origin.x * 12.9898 + xf.origin.z * 78.233) * 43758.5453, 1.0) < 0.4:
				k = VARIANT[kind]
			out.get_or_add(k, []).append(xf)
	return out


## `kind` is 1..8 (Tree_pine<kind>) or a node name such as "Tree_young" (PR #127, drive-variety).
static func _kind_mesh(src: Node, kind) -> Mesh:
	return (src.find_child(("Tree_pine%dMesh" % kind) if kind is int else (kind + "Mesh")) as MeshInstance3D).mesh
