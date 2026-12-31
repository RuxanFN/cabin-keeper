@tool
extends EditorScenePostImport
## Cuts a model's town-sized meshes into blocks as it is imported. The camera always stands inside such a mesh, so all of it was drawn, at full detail,
## in the picture and in both of the sun's shadow maps: 7.4 million triangles of shadow on Main Street. A block out of view is not drawn at all, and
## a far one in fewer triangles. Set as `import_script/path` in the .import of the models it is for. The blocks hang under a plain node with the
## mesh's old name and are called <name>_b0, _b1... The road's snow is rounded off here too (SOFT).

const BLOCK := 30.0        ## m, or an eighth of a mesh that is longer than eight of these
const LONG := 60.0         ## a mesh longer than this...
const MANY := 25000        ## ...and with more triangles is cut
const KEEP := ["Ground", "Look_lanesnow", "Road_terrainvalley"]   ## the snow's own meshes: the ground map, the ring and the colliders know them by name
const TWIN := ["Road_terrainfar"]   ## scripts read these whole (the hillside's heightmap): the old mesh stays, hidden, and the blocks lie beside it
const SOFT := ["Road_berm", "Road_laneberm", "Road_spurberm", "Road_terrain"]   ## snow the model has in flat tiles, each with its own light: rounded off
const CREASE := 0.5        ## cosine: a sharper edge than this stays one
const DIP := [Rect2(75.8, 527.3, 4.5, 8.8), 10.67]   ## the gas station's shop (x, z in the road's space): its floor lies at 10.74, and the ground came up through it
const MERGE_ANGLE := 20.0  ## as the importer's lods/normal_merge_angle


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.get_surface_count() == 1 and SOFT.any(func(k): return String(mi.name).begins_with(k)):
			_soften(mi)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() != 1 or mi.get_child_count() > 0 or KEEP.any(func(k): return String(mi.name).begins_with(k)):
			continue
		var size := mi.mesh.get_aabb().size
		if maxf(size.x, size.z) > LONG and (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3 > MANY:
			_cut(mi, scene)
	return scene


## The normals of the tiles that meet in a corner become one, and so do the corners.
func _soften(mi: MeshInstance3D) -> void:
	var a := mi.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_TEX_UV] != null:
		return
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in pos.size():
		if DIP[0].has_point(Vector2(pos[i].x, pos[i].z)) and pos[i].y > DIP[1]:
			pos[i].y = DIP[1]
	a[Mesh.ARRAY_VERTEX] = pos
	var was: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var nor := was.duplicate()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var at := {}   # millimetre -> the corners there
	for i in pos.size():
		var key := Vector3i((pos[i] * 1000.0).round())
		if not at.has(key):
			at[key] = PackedInt32Array()
		at[key].append(i)
	var one := PackedInt32Array()
	one.resize(pos.size())
	for list: PackedInt32Array in at.values():
		for i in list:
			var sum := Vector3.ZERO
			for k in list:
				if was[k].dot(was[i]) > CREASE:
					sum += was[k]
			nor[i] = sum.normalized()
			one[i] = i
			for k in list:
				if k == i:
					break
				if nor[k].dot(nor[i]) > 0.9999:
					one[i] = one[k]
					break
	for t in idx.size():
		idx[t] = one[idx[t]]
	a[Mesh.ARRAY_NORMAL] = nor
	mi.mesh = _block(a, idx, mi.mesh.surface_get_material(0), mi.mesh.get("_surfaces")[0].has("lods"))


func _cut(mi: MeshInstance3D, scene: Node) -> void:
	var a := mi.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var corner := mi.mesh.get_aabb().position
	var size := mi.mesh.get_aabb().size
	var side := maxf(BLOCK, maxf(size.x, size.z) / 8.0)
	var coarse: bool = mi.mesh.get("_surfaces")[0].has("lods")   # some have none on purpose (the lane lines, and the street under them)
	var by := {}   # block -> its triangles' corners
	for t in range(0, idx.size(), 3):
		var mid := (pos[idx[t]] + pos[idx[t + 1]] + pos[idx[t + 2]]) / 3.0 - corner
		var key := Vector2i(floori(mid.x / side), floori(mid.z / side))
		if not by.has(key):
			by[key] = PackedInt32Array()
		by[key].append_array(idx.slice(t, t + 3))
	var nm := String(mi.name)
	var twin := nm in TWIN
	var root: Node = mi.get_parent()
	if twin:
		mi.visible = false
	else:
		root = Node3D.new()
		root.transform = mi.transform
		mi.replace_by(root)
		root.name = nm
		root.owner = scene
	var n := 0
	for key in by:
		var part := MeshInstance3D.new()
		part.mesh = _block(a, by[key], mi.mesh.surface_get_material(0), coarse)
		part.name = "%s_b%d" % [nm, n]
		part.set_meta("tri", true)   # StaticCollision: a scrap of a curb is still a curb, not a hull filled in to its corners
		if twin:
			part.transform = mi.transform
			part.visibility_range_end = 4000.0   # MountainRoad._draw_distances would let a small one go, and leave a hole
		root.add_child(part)
		part.owner = scene
		n += 1
	print("import blocks: %s, %d triangles in %d blocks" % [nm, idx.size() / 3, n])
	if not twin:
		mi.free()


## One block, with its own lower levels of detail (their edges stay, so no gap opens between two blocks) and a shadow mesh. Its vertices are
## not compressed: rounded to each block's own bounds, two that meet would no longer lie on the same spot.
func _block(a: Array, idx: PackedInt32Array, mat: Material, coarse: bool) -> ArrayMesh:
	var of := {}   # old vertex -> new
	var from := PackedInt32Array()
	var ni := PackedInt32Array()
	for v in idx:
		if not of.has(v):
			of[v] = from.size()
			from.append(v)
		ni.append(of[v])
	var count: int = a[Mesh.ARRAY_VERTEX].size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		assert(k < Mesh.ARRAY_CUSTOM0, "import blocks: custom vertex data is not carried over")
		var each: int = a[k].size() / count
		var arr = a[k].duplicate()
		arr.resize(from.size() * each)
		for i in from.size():
			for e in each:
				arr[i * each + e] = a[k][from[i] * each + e]
		out[k] = arr
	out[Mesh.ARRAY_INDEX] = ni
	var made := ImporterMesh.new()
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, mat, mat.resource_name if mat else "")
	if coarse:
		made.generate_lods(MERGE_ANGLE, 60.0, [])
	var mesh := made.get_mesh()
	var spots := {}   # the shadow mesh: corners in one place are one corner
	var at := PackedVector3Array()
	var to := PackedInt32Array()
	for p: Vector3 in out[Mesh.ARRAY_VERTEX]:
		if not spots.has(p):
			spots[p] = at.size()
			at.append(p)
		to.append(spots[p])
	var onto := func(list: PackedInt32Array) -> PackedInt32Array:
		var l := PackedInt32Array()
		for i in list:
			l.append(to[i])
		return l
	var lods := {}
	for l in made.get_surface_lod_count(0):
		lods[made.get_surface_lod_size(0, l)] = onto.call(made.get_surface_lod_indices(0, l))
	var sh := []
	sh.resize(Mesh.ARRAY_MAX)
	sh[Mesh.ARRAY_VERTEX] = at
	sh[Mesh.ARRAY_INDEX] = onto.call(ni)
	var shadow := ArrayMesh.new()
	shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sh, [], lods)
	mesh.shadow_mesh = shadow
	return mesh

