class_name Pines
## Plants the 1.0 pines (Tree_pine1..4 from trees.gltf): one MultiMesh per kind, plus a trunk collider where `solid` says so.

const TREES := preload("res://assets/models/trees.gltf")
const CARDS := preload("res://assets/models/pine_cards.glb")
const CARD_SHADER := preload("res://shaders/pine_cards.gdshader")   ## build_pine_cards.py: the wild pines in spray cards (2.0)
static var _cards := {}   ## kind name -> the card pine's mesh, its sprays lit softly (or null: no card version)
const PINE := preload("res://shaders/pine.gdshader")
const SNOW := preload("res://shaders/tree_snow.gdshader")   ## the one snow, with the needles' sway
const PART := preload("res://shaders/tree_part.gdshader")   ## the bark: the same sway as the needles
static var _dressed := {}   ## source mesh -> the same mesh with shader needles


## The tree mesh on shaders/pine.gdshader: the Needles* surfaces get the per-tree colour, bough shading and wrap light; the
## snow goes on tree_snow.gdshader and the bark on tree_part.gdshader, which sway them the same, so the snow rides its boughs instead of hanging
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
		if not (needles or n == "TreeSnow" or n.ends_with("Bark")):
			continue
		var sm := ShaderMaterial.new()
		sm.resource_name = n   # code that looks surfaces up by material name still finds them
		sm.shader = PINE if needles else SNOW if n == "TreeSnow" else PART
		sm.set_shader_parameter("albedo", src.albedo_color)
		sm.set_shader_parameter("height", top)
		if n.ends_with("Bark"):
			sm.set_shader_parameter("roughness", src.roughness)
		m.surface_set_material(i, sm)
	_dressed[mesh] = m
	return m


## What to draw for tree `kind` ("Tree_pine3", "Tree_young", ...): the card pine where there is one, else `mesh` dressed.
## build_maples.py's clay maples (road_maples.glb), on the road and in town: coloured by their vertices, the leaves lit softly through, no self-shadow.
static func maple_leaves(src: Node) -> void:
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var lm := mi.mesh.surface_get_material(si) as BaseMaterial3D
			if lm:
				lm.vertex_color_use_as_albedo = true   # the import leaves it off the bark: white trunks
			if lm and lm.resource_name == "MapleLeaves" and not lm.disable_receive_shadows:
				lm.disable_receive_shadows = true   # the crown's own cards would shade it nearly black
				lm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				lm.backlight_enabled = true
				lm.backlight = Color(0.55, 0.22, 0.12)   # low sun glowing through the leaves


## A maple's bark and the snow on it as one surface: both are plain, their colours in their corners. A draw less in every pass for each clump.
static func one_wood(mesh: ArrayMesh) -> ArrayMesh:
	var wood: Array = range(mesh.get_surface_count()).filter(func(i): return mesh.surface_get_material(i).resource_name in ["Bark", "TreeSnow"])
	if wood.size() != 2:
		return mesh
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		if i in wood:
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i), [], TripoSkin.lods_of(mesh.surface_get_arrays(i)))
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
	var st := SurfaceTool.new()
	for i in wood:
		st.append_from(mesh, i, Transform3D.IDENTITY)
	var arr := st.commit_to_arrays()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], TripoSkin.lods_of(arr))
	out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(wood[0]))
	return out


const USE_CARDS := true   ## Christian 2026-12-13: the card pines, drawn like the maples; false = pines_smooth.glb
const SMOOTH := preload("res://assets/models/pines_smooth.glb")   ## build_trees.py --smooth: trees.gltf's pines, rounded (2.0)
static var _smooth := {}   ## kind name -> the smooth pine's dressed mesh (or null: none, use the 1.0 mesh)


const TRIPO := preload("res://assets/models/pines_tripo.glb")   ## build_tripo_pines.py: Kevin's own Tripo pine, and the ones modelled one by one beside it (2.0)
const TRIPO_SHADER := preload("res://shaders/pine_tripo.gdshader")
static var _tripo := {}   ## kind name -> Kevin's pine of that kind on its shader (or null: not made yet)


static func _tripo_mesh(kind: String) -> Mesh:
	if not _tripo.has(kind):
		var src := TRIPO.instantiate()
		var mi := src.find_child(kind + "Mesh", true, false) as MeshInstance3D
		if mi == null and kind.ends_with("Far"):   # Kevin's own tree and the sapling have none of their own
			mi = src.find_child("Tree_farMesh", true, false) as MeshInstance3D
		_tripo[kind] = null
		if mi:
			var far := _far_of(src, kind)
			var m := (_with_far(mi.mesh, far) if kind.begins_with("Tree_pine") and not kind.ends_with("Far") else mi.mesh.duplicate()) as Mesh
			var sm := ShaderMaterial.new()
			sm.resource_name = "TripoPine"
			sm.set_shader_parameter("tex_far", (far.surface_get_material(0) as BaseMaterial3D).albedo_texture)
			sm.shader = TRIPO_SHADER
			sm.set_shader_parameter("tex", (m.surface_get_material(0) as BaseMaterial3D).albedo_texture)
			sm.set_shader_parameter("height", m.get_aabb().end.y)
			m.surface_set_material(0, sm)
			_tripo[kind] = m
		src.free()
	return _tripo[kind]


## The plain version of pine `kind` in pines_tripo.glb: its own, or for Kevin's tree the far woods' pine.
static func _far_of(src: Node, kind: String) -> Mesh:
	var own := src.find_child(kind + "FarMesh", true, false) as MeshInstance3D
	return (own if own else src.find_child("Tree_farMesh", true, false) as MeshInstance3D).mesh


## `near` with the far pine (1,300 triangles for 7,000) as its simpler version: the importer could make none for these. Godot swaps it in by
## size on screen and the Detail setting: at 1080p from about 200 m on High (at 120 m you saw them change shape), 50 m on Med and 20-30 m on Low.
## shortcut: read when the pines are first planted, so a change of Detail in the menu moves it only after the next load.
static func far_edge() -> float:
	return 0.05 if Quality.pick("q_lod") == 2 else 0.085
static func _with_far(near: Mesh, far: Mesh) -> ArrayMesh:
	var a := near.surface_get_arrays(0)
	var b := far.surface_get_arrays(0)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var size := near.get_aabb().size / far.get_aabb().size   # as tall and as wide as the pine it stands for
	size.x = (size.x + size.z) * 0.5
	size.z = size.x
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX] + Transform3D(Basis.from_scale(size), Vector3.ZERO) * (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
	for i in normals.size():
		normals[i] = (normals[i] / size).normalized()   # stretched the other way round, or the light and snow fall wrong
	out[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL] + normals
	out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV] + Transform2D(0.0, Vector2(4.0, 0.0)) * (b[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
	out[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	for i in b[Mesh.ARRAY_INDEX]:
		idx.append(i + n)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {far_edge(): idx})
	m.surface_set_material(0, near.surface_get_material(0))
	return m


## Kevin's pine `kind` for the hills half a kilometre off (mountain_road.gd `_hill_pines`): the whole tree near by, his far pine from about 150 m,
## `low` (build_ranges.py) from about 350, on `mat`, which hazes it with the hill it stands on.
static func hill_mesh(kind: String, low: Mesh, mat: ShaderMaterial) -> ArrayMesh:
	var m := _tripo_mesh(kind) as ArrayMesh
	var a := m.surface_get_arrays(0)
	a[Mesh.ARRAY_TANGENT] = null   # for the near pine only, and nothing here uses it
	var far := {}
	var src := TRIPO.instantiate()
	var near := (src.find_child(kind + "Mesh", true, false) as MeshInstance3D).mesh
	var fm := _far_of(src, kind)
	var at: int = near.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	var idx := PackedInt32Array()
	for i in fm.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
		idx.append(i + at)
	src.free()
	far[0.02] = idx
	var b := low.surface_get_arrays(0)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var size := near.get_aabb().size / low.get_aabb().size
	size.x = (size.x + size.z) * 0.5
	size.z = size.x
	a[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX] + Transform3D(Basis.from_scale(size), Vector3.ZERO) * (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
	for i in normals.size():
		normals[i] = (normals[i] / size).normalized()
	a[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL] + normals
	a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV] + Transform2D(0.0, Vector2(4.0, 0.0)) * (b[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
	var li := PackedInt32Array()
	for i in b[Mesh.ARRAY_INDEX]:
		li.append(i + n)
	far[0.045] = li
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], far)
	var sm := mat.duplicate() as ShaderMaterial
	sm.set_shader_parameter("tex", _tripo[kind].surface_get_material(0).get_shader_parameter("tex"))
	sm.set_shader_parameter("rock_tex", _tripo[kind].surface_get_material(0).get_shader_parameter("tex_far"))
	out.surface_set_material(0, sm)
	return out


static func look(kind: String, mesh: Mesh) -> Mesh:
	var own := _tripo_mesh(kind)
	if own:
		return own
	if not USE_CARDS:
		if not _smooth.has(kind):
			var src := SMOOTH.instantiate()
			var mi := src.find_child(kind + "Mesh", true, false) as MeshInstance3D
			_smooth[kind] = dress(mi.mesh) if mi else null
			src.free()
		return _smooth[kind] if _smooth[kind] else dress(mesh)
	if not _cards.has(kind):
		var src := CARDS.instantiate()
		var mi := src.find_child(kind + "Mesh", true, false) as MeshInstance3D
		_cards[kind] = null
		if mi:
			var m := dress(mi.mesh)   # the trunk and its snow on their shaders, swaying with the sprays
			for si in m.get_surface_count():   # the sprays on pine_cards.gdshader: pine.gdshader's light, on the atlas
				var std := m.surface_get_material(si) as BaseMaterial3D
				if std and std.resource_name == "PineNeedles":
					var sm := ShaderMaterial.new()
					sm.resource_name = "PineNeedles"
					sm.shader = CARD_SHADER
					sm.set_shader_parameter("tex", std.albedo_texture)
					sm.set_shader_parameter("height", m.get_aabb().end.y)
					m.surface_set_material(si, sm)
			_cards[kind] = m
		src.free()
	return _cards[kind] if _cards[kind] else dress(mesh)


## Every mesh under a tree node (the yard pines are real groups) on the dressed needles.
static func dress_node(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = dress(mi.mesh)


## Trees are grouped in CELL-metre clusters. `lod` > 0 (the drive): each cluster draws the plain version of its commonest kind past `lod` m,
## and its detailed pines are visibility children of that far cluster, so the two crossfade (FADE) instead of popping.
## `lod_of(cell_centre) -> float`, if given, overrides `lod` per cluster (a cluster sitting in the fade band shimmers).
const CELL := 40.0
const FADE := 30.0


enum Mini {PINE, BIRCH, MAPLE}

## Leaves on `parent` where these trees stand: x, z, how tall, and a Mini. The car's minimap shows these very trees (minimap_world.gd), so whatever
## plants a tree without `plant` must tell it too.
static func tell(parent: Node, xfs: Array, mesh: Mesh, kind := Mini.PINE) -> void:
	var stand: PackedVector4Array = parent.get_meta("trees", PackedVector4Array())
	var tall := mesh.get_aabb().end.y
	for xf: Transform3D in xfs:
		stand.append(Vector4(xf.origin.x, xf.origin.z, tall * xf.basis.y.length(), kind))
	parent.set_meta("trees", stand)
	parent.add_to_group("planted")


static func plant(parent: Node3D, spots: Dictionary, solid: Callable = Callable(), lod: float = 0.0, lod_of: Callable = Callable()) -> void:
	spots = vary(spots)
	var src := TREES.instantiate()
	for kind in spots:
		if not spots[kind].is_empty():
			tell(parent, spots[kind], look(_kind_name(kind), _kind_mesh(src, kind)))
	var cells := {}   ## Vector2i -> {kind: [xf]}
	for kind in spots:
		for xf in spots[kind]:   # a kind with no spots adds nothing
			var c := Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))   # a MultiMesh is culled, and simplified far off, whole: the town's woods in one piece were 5 million triangles a frame
			cells.get_or_add(c, {}).get_or_add(kind, []).append(xf)
	for c in cells:
		_few(cells[c], src)
		var far: MultiMeshInstance3D = null
		if lod > 0.0:
			var most = cells[c].keys().reduce(func(a, b): return b if cells[c][b].size() > cells[c][a].size() else a)
			var far_mesh := _tripo_mesh(_kind_name(most) + "Far")   # one for the whole cluster: one for each kind was 700 more draw calls from the hearth
			var fx := []
			for kind in cells[c]:
				var k := look(_kind_name(kind), _kind_mesh(src, kind)).get_aabb().end.y / far_mesh.get_aabb().end.y   # as tall as the pine it stands for
				for xf in cells[c][kind]:
					fx.append(xf * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
			far = _mmi(far_mesh, fx)
			far.name = "FarPines_%d_%d" % [c.x, c.y]
			far.visibility_range_begin = lod_of.call(Vector3((c.x + 0.5) * CELL, 0, (c.y + 0.5) * CELL)) if lod_of.is_valid() else lod
			far.visibility_range_begin_margin = FADE
			far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES   # fades its near pines in as it fades out
			far.add_to_group("fades")
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # past the LOD distance, beyond the moon's 45 m shadow reach
			parent.add_child(far)
		for kind in cells[c]:
			var mi := _mmi(look(_kind_name(kind), _kind_mesh(src, kind)), cells[c][kind])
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


## Each kind in a cluster is a draw of its own, in every pass: nine kinds to a cluster were a fifth of all the town's draws. A cluster keeps its
## KINDS commonest; the odd ones out become those in turn, as tall as they were. The next cluster has others, so the woods stay mixed.
const KINDS := 3
static func _few(cell: Dictionary, src: Node) -> void:
	var pines := cell.keys().filter(func(k): return k is int)
	pines.sort_custom(func(a, b): return a < b if cell[a].size() == cell[b].size() else cell[a].size() > cell[b].size())
	var n := 0
	for kind in pines.slice(KINDS):
		for xf in cell[kind]:
			var to = pines[n % KINDS]
			n += 1
			var k := look(_kind_name(kind), _kind_mesh(src, kind)).get_aabb().end.y / look(_kind_name(to), _kind_mesh(src, to)).get_aabb().end.y
			cell[to].append(xf * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
		cell.erase(kind)


static func _mmi(mesh: Mesh, xfs: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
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
	return (src.find_child(_kind_name(kind) + "Mesh") as MeshInstance3D).mesh


static func _kind_name(kind) -> String:
	return ("Tree_pine%d" % kind) if kind is int else String(kind)
