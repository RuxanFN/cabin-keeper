class_name StaticBatch
extends Node
## Draws each still piece of the inn (a chair, the shelf of jars) and the town (a shop, a house) as one mesh per material instead of up to dozens. The
## pieces' own meshes stay in the tree, only switched off in the renderer, so colliders, lookups by name and scripts work as before. A piece
## that turns out not to be still (a part moves, hides, or gets another mesh or material) goes back to its own meshes at
## once and stays so. Added by PerfTune.batch, after it has chosen who casts shadows,
## and by World once the hidden town is all in.

signal joined(ms: float)   ## a stretch of merging is done

const OWNERS := ["Model", "Cooking", "Pond", "OutsideProps", "Bonfire", "YardFence"]   ## under the Inn; each child is a piece
const MOVING := ["Decor_clock", "Decor_gramophone", "DoorHinge", "GateLeaf"]   ## pieces with parts that swing: never merged
const DRIVEN := ["ShopDoor", "HomeDoor", "HomeInner"]      ## parts a script moves, by how their name starts; or give the node the meta "moves"
const MIN_SAVED := 3     ## surfaces a piece must save to be worth a merge
const PRIMITIVE := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV   ## what a PrimitiveMesh has
const PER_FRAME := 4     ## parts looked at per frame for a change: one hidden or shown is seen at once (40 cost 0.3 ms a frame, 12 0.1)

var pieces := {}         ## piece -> {"parts": [part], "merged": [MeshInstance3D]}
var dropped: Array[String] = []   ## why each piece went back (the check)
var saved := 0
var slowest := 0.0       ## ms, the longest stretch of merging in one frame (with a render thread, on that)
var _budget := 4000      ## us of merging a frame
var _t0 := 0
var _parts: Array = []   ## [mesh, piece, its transform in the piece, mesh resource, materials, layers]
var _at := 0
var _done := false


func start(inn: Node3D, budget: int) -> void:
	var list := []
	for o in OWNERS:
		if inn.has_node(o):
			list.append_array(inn.get_node(o).get_children())
	await merge(list, budget)


## The town's: the shops, each house, the inn, the street's furniture and the lamps. Not the arcade, church and gas station,
## full of moving parts.
func start_town(town: Node3D, budget: int) -> void:
	var list := town.get_node("Buildings").get_children()
	for c in town.get_children():
		var sc := c.get_script() as Script
		if c.name in ["Inn", "Street"] or sc and sc.resource_path.get_file() in ["shop.gd", "lamp.gd"]:
			list.append(c)
			if "sign" in c and c.sign:   # the board on the door: its rim, nails and twine, 14 little meshes; it turns as one, and flat on the door only the board throws a shadow
				for mi in c.sign.find_children("*", "MeshInstance3D", true, false):
					mi.set_meta("moves", String(mi.name).begins_with("SignText"))
					if not String(mi.name).begins_with("SignBoard"):
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				list.append(c.sign)
	await merge(list, budget)
	_twins(town.get_node("Houses").find_children("NoColHouse*Glow*", "MeshInstance3D", true, false))   # the porch lanterns' flames
	_twins(town.get_node("Buildings").find_children("Bld_lot*", "Node3D", true, false).reduce(func(all, b): return all + b.find_children("HomeLeafClay*", "MeshInstance3D", true, false), []))   # doors nobody opens (TownLots)
	var whole := []
	for c in town.get_children():
		if c.name in ["Buildings", "Houses"]:
			whole.append_array(c.get_children())
		elif c is Node3D and not c.name in NO_CAST:
			whole.append(c)
	var began := Time.get_ticks_msec()
	var jobs := []
	for piece in whole:
		if is_instance_valid(piece) and piece is Node3D and piece.visible:
			jobs.append_array(await _cast_read(piece))
			await _breathe()
	for job in jobs:   # the adding up is on other threads: 3 s of loading on this one
		for g in job.todo.values():
			if g.has("task"):
				while not Job.done(g.task):
					await get_tree().process_frame
					_t0 = Time.get_ticks_usec()
				Job.finish(g.task)
				g.erase("task")
		_cast(job)
		await _breathe()
	print("static batch: shadows in %d ms" % (Time.get_ticks_msec() - began))
	_known.clear()
	_slim.clear()
	print("static batch: %d buildings' shadows cast in one, %d draws fewer in each shadow map" % [_casts.size(), cast_saved])


## Many of one small thing, that never moves, all through the town: one draw for all that share a mesh and a material, not one for each. The nodes
## stay for whoever looks them up, with nothing to draw.
func _twins(all: Array) -> void:
	var by := {}
	for mi: MeshInstance3D in all:
		if mi.mesh and mi.mesh.get_surface_count() == 1 and mi.visible:
			by.get_or_add([mi.mesh, mi.get_active_material(0), mi.layers], []).append(mi)
	for k in by:
		if by[k].size() < 2:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = k[0]
		mm.instance_count = by[k].size()
		var out := MultiMeshInstance3D.new()
		out.name = "Twins"
		out.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		out.multimesh = mm
		out.material_override = k[1]
		out.layers = k[2]
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # a flame, or a shut door in its wall
		get_parent().add_child(out)
		var inv := out.global_transform.affine_inverse()
		for i in by[k].size():
			mm.set_instance_transform(i, inv * by[k][i].global_transform)
			by[k][i].mesh = null
		saved += by[k].size() - 1
	print("static batch: %d twins in %d draws" % [all.size(), by.size()])


## `mesh` with its plainly coloured surfaces (no picture on them, not see-through, no glow) as one, their colours in its corners; `cols`: {a
## material's name -> the colour to give it instead}. The surfaces named in `keep` stay as they are.
static func plain_one(mesh: Mesh, keep: Array, cols := {}) -> ArrayMesh:
	var out := ArrayMesh.new()
	var at := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	var rough := 0.0
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as BaseMaterial3D
		var a := mesh.surface_get_arrays(i)
		if m == null or m.resource_name in keep or not _plain(m) or m.emission_enabled or m.albedo_texture or m.normal_enabled or m.metallic > 0.0 or m.cull_mode != BaseMaterial3D.CULL_BACK \
				or m.vertex_color_use_as_albedo:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(out.get_surface_count() - 1, m)
			continue
		var first := at.size()
		at.append_array(a[Mesh.ARRAY_VERTEX])
		ns.append_array(a[Mesh.ARRAY_NORMAL])
		var c := PackedColorArray()
		c.resize(at.size() - first)
		c.fill(cols.get(m.resource_name, m.albedo_color))
		cs.append_array(c)
		for j in a[Mesh.ARRAY_INDEX]:
			ix.append(j + first)
		rough = maxf(rough, m.roughness)
	if at.is_empty():
		return out
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = ix
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var one := StandardMaterial3D.new()
	one.vertex_color_use_as_albedo = true
	one.vertex_color_is_srgb = true
	one.roughness = rough
	out.surface_set_material(out.get_surface_count() - 1, one)
	return out


func merge(list: Array, budget: int) -> void:
	add_to_group("static_batch")
	var began := Time.get_ticks_msec()
	_budget = budget
	_t0 = Time.get_ticks_usec()
	for piece in list:
		if is_instance_valid(piece) and piece is Node3D and String(piece.name) not in MOVING and piece.visible:
			await _merge(piece)
		await _breathe()
	_done = true
	print("static batch: %d pieces, %d surfaces fewer, %d ms, longest stretch %.0f ms" % [pieces.size(), saved, Time.get_ticks_msec() - began, slowest])


## Wait a frame once this one has spent its budget. The merging itself (_join) may run four times over: every extra frame is
## another whole render, and at one budget each the merge took twice as long.
func _breathe() -> void:
	var us := Time.get_ticks_usec() - _t0
	if us > _budget:
		slowest = maxf(slowest, us / 1000.0)
		await get_tree().process_frame
		_t0 = Time.get_ticks_usec()


func _merge(piece: Node3D) -> void:
	var groups := {}   # [material, format, casts, layers] -> [[mesh, surface, transform]]
	var parts := {}    # mesh node -> its part record
	for mi: MeshInstance3D in ([piece] if piece is MeshInstance3D else []) + _still(piece):
		var mesh := mi.mesh   # a model's, or a bulb or peg built in code (PrimitiveMesh)
		if mesh == null or not (mesh is ArrayMesh or mesh is PrimitiveMesh) or mi.skin != null or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0 \
				or mi.transparency > 0.0 or mi.material_overlay != null or (mesh is ArrayMesh and mesh.get_blend_shape_count() > 0):
			continue
		var xf := _rel(mi, piece)
		var sc := xf.basis.get_scale()
		if xf.basis.determinant() <= 0.0 or sc[sc.max_axis_index()] > sc[sc.min_axis_index()] * 1.01:
			continue   # mirrored or stretched: its normals would need more than a turn
		var mats := []
		for i in mesh.get_surface_count():
			mats.append(mi.get_active_material(i))
		if not mats.all(_plain):
			continue
		for i in mesh.get_surface_count():
			if mesh is ArrayMesh and mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				mats.clear()
		if mats.is_empty():
			continue
		for i in mats.size():
			var fmt: int = (mesh.surface_get_format(i) if mesh is ArrayMesh else PRIMITIVE) & (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2)
			groups.get_or_add([mats[i], fmt, mi.cast_shadow, mi.layers, mi.gi_mode], []).append([mesh, i, xf])
		parts[mi] = [mi, piece, xf, mesh, mats, mi.layers]
	var surfaces := 0
	for k in groups:
		surfaces += groups[k].size()
	if surfaces - groups.size() < MIN_SAVED:
		return
	var by_node := {}   # [casts, layers, gi] -> ArrayMesh: one node with a surface per material
	var todo := []   # [key, its surfaces]
	for k in groups:
		todo.append([k, groups[k].duplicate()])
	var st := SurfaceTool.new()
	while not todo.is_empty():
		RenderingServer.call_on_render_thread(_join.bind(todo, by_node, st, _budget * 4, joined.emit))
		slowest = maxf(slowest, await joined)
	_t0 = Time.get_ticks_usec()
	if not is_instance_valid(piece) or parts.values().any(func(p): return _changed(p) != ""):
		return   # it moved, hid or left while it was being merged: not a still piece
	var merged := []
	for k in by_node:
		var m := MeshInstance3D.new()
		m.name = "StaticBatch"
		m.mesh = by_node[k]
		m.cast_shadow = k[0]
		m.layers = k[1]
		m.gi_mode = k[2]
		piece.add_child(m)
		merged.append(m)
	for mi in parts:
		RenderingServer.instance_set_visible(mi.get_instance(), false)
		_parts.append(parts[mi])
		mi.visibility_changed.connect(_look.bind(parts[mi]), CONNECT_DEFERRED)
	piece.set_meta("batched", true)   # World shows and hides it whole
	pieces[piece] = {"parts": parts.values(), "merged": merged}
	saved += surfaces - groups.size()


const NO_CAST := ["Life", "Woods", "Ground", "Traffic", "Birds", "Smoke"]
const CAST_WIDE := 50.0 ## m: the yards and the river's banks, you are always in among them: as one they went into every shadow map whole, 400,000 triangles
const CAST_OFF := 0.012 ## m a building's shadow may be off by, close up
const CAST_BIG := 12000 ## triangles: a mesh with more throws its shadow as a simpler shape though it is the only one in its piece
var _casts := {}        ## piece -> [its shadow's mesh, [[mesh node, its transform in the piece, mesh]]]
var _cast_at := 0
var _jobs: Array[int] = []   ## the threads that add the shadows up
var cast_saved := 0

## A shadow has no colours: all that is still in `piece` and solid throws it as one mesh, whatever it is made of. House by house and material by
## material they were 350 of the 2,100 draw calls on Main Street. And it has no pictures either, whose seams keep a model from being simplified:
## welded together and a centimetre off, the grocery's 165,000 triangles are 41,000, and 10,000 from down the street.
func _cast_read(piece: Node3D) -> Array:
	var parts := []
	var todo := {}   # [back faces too, layers] -> [[mesh, surface, transform]]
	for mi: MeshInstance3D in _still(piece):
		if mi.mesh == null or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.skin or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0 \
				or _is_part(mi, piece) or String(piece.get_path_to(mi)).contains("Inside/"):   # a room throws one only near by (TownInsides)
			continue
		var kinds := range(mi.mesh.get_surface_count()).map(func(i): return _throws(mi.get_active_material(i)))
		if kinds.has(-1) or mi.mesh is ArrayMesh and (mi.mesh.get_blend_shape_count() > 0 or range(kinds.size()).any(func(i): return mi.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES)):
			continue
		var xf := _rel(mi, piece)
		if xf.basis.determinant() <= 0.0:
			continue
		for i in kinds.size():
			todo.get_or_add([kinds[i], mi.layers], []).append([mi.mesh, i, xf])
		parts.append([mi, xf, mi.mesh])
	var had := 0
	var all := AABB()
	for p in parts:
		var b: AABB = p[1] * p[2].get_aabb()
		all = b if all.size == Vector3.ZERO else all.merge(b)
	for k in todo:
		had += todo[k].size()
	if had - todo.size() < MIN_SAVED or maxf(all.size.x, all.size.z) > CAST_WIDE:   # each big one by itself
		var out := []
		for p in parts:
			var tris := 0
			for i in (p[2].get_surface_count() if p[2] is ArrayMesh else 0):
				tris += maxi(p[2].surface_get_array_index_len(i), 0) / 3
			if tris < CAST_BIG:
				continue
			if not _slim.has(p[2]):   # the street's houses share theirs
				var own := {}
				for i in p[2].get_surface_count():
					own.get_or_add([_throws(p[0].get_active_material(i)), p[0].layers], []).append([p[2], i, Transform3D.IDENTITY])
				await _cast_start(own)
				_slim[p[2]] = own
			out.append({"piece": p[0], "parts": [[p[0], Transform3D.IDENTITY, p[2]]], "todo": _slim[p[2]], "fewer": 0})
		return out
	await _cast_start(todo)
	return [{"piece": piece, "parts": parts, "todo": todo, "fewer": had - todo.size()}]


var _slim := {}   ## mesh -> its `todo`, for the meshes that throw theirs alone


func _cast_start(todo: Dictionary) -> void:
	for k in todo:
		var g := {"left": todo[k], "read": []}
		while not g.left.is_empty():
			RenderingServer.call_on_render_thread(_gather.bind(g, _budget * 4, joined.emit))
			slowest = maxf(slowest, await joined)
		g.task = Job.start(_add_up.bind(g))
		_jobs.append(g.task)
		todo[k] = g
	_t0 = Time.get_ticks_usec()


func _cast(job: Dictionary) -> void:
	var parts: Array = job.parts
	var piece = job.piece
	var made := {}   # layers -> ArrayMesh
	for k in job.todo:
		var g: Dictionary = job.todo[k]
		if g.has("mesh"):   # the same house, one door on
			made[k[1]] = g.mesh
			continue
		var m: ArrayMesh = made.get_or_add(k[1], ArrayMesh.new())
		g.mesh = m
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.arr, [], g.far)
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED if k[0] == 1 else BaseMaterial3D.CULL_BACK
		m.surface_set_material(m.get_surface_count() - 1, mat)
	if not is_instance_valid(piece) or parts.any(func(p): return _cast_changed(p, piece)):
		return
	var nodes := []
	for layers in made:
		var n := MeshInstance3D.new()
		n.name = "StaticShadow"
		n.mesh = made[layers]
		n.layers = layers
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		piece.add_child(n)
		nodes.append(n)
	for p in parts:
		p[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_casts[piece] = [nodes, parts]
	cast_saved += job.fewer


## 1 a solid material that shows its back faces, 0 one that does not, -1 one that is see-through or moves its corners.
static func _throws(m: Material) -> int:
	if m is ShaderMaterial and m.shader and m.shader.resource_path.ends_with("/clay.gdshader"):
		return 1
	return -1 if not _plain(m) else int((m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED)


func _is_part(mi: MeshInstance3D, piece: Node3D) -> bool:   # drawn merged: that mesh throws it
	return pieces.has(piece) and pieces[piece].parts.any(func(p): return is_same(p[0], mi))


static func _gather(g: Dictionary, us: int, done: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	while not g.left.is_empty() and Time.get_ticks_usec() - t0 < us:
		var s: Array = g.left.pop_back()
		var a: Array = s[0].surface_get_arrays(s[1])
		g.read.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX], s[2]])
	done.call_deferred((Time.get_ticks_usec() - t0) / 1000.0)


func _exit_tree() -> void:
	for j in _jobs:
		Job.finish(j)
	_jobs.clear()


## On a worker thread: what _gather read, as one mesh's arrays and its simplified versions.
static func _add_up(g: Dictionary) -> void:
	var at := PackedVector3Array()
	var all := PackedInt32Array()
	for s in g.read:
		var first := at.size()
		var v: PackedVector3Array = s[2] * (s[0] as PackedVector3Array)
		var ix: PackedInt32Array = s[1].duplicate() if s[1] != null else PackedInt32Array(range(v.size()))
		if first > 0:
			for i in ix.size():
				ix[i] += first
		at.append_array(v)
		all.append_array(ix)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_INDEX] = all
	g.read = []
	var st := SurfaceTool.new()   # corners in one place become one
	st.create_from_arrays(arr)
	st.deindex()
	st.index()
	arr = st.commit_to_arrays()
	var up := PackedVector3Array()   # the simplifier wants normals: all the same, so none keeps it from a corner
	up.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	up.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = up
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	arr[Mesh.ARRAY_NORMAL] = null
	g.far = {}
	for l in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, l) <= CAST_OFF:   # as near as a shadow map's dot shows
			arr[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, l)
		else:
			g.far[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
	g.arr = arr


static func _cast_changed(p: Array, piece: Node3D) -> bool:
	if not is_instance_valid(p[0]):
		return true
	var mi: MeshInstance3D = p[0]
	if not mi.is_inside_tree() or not piece.is_inside_tree():
		return false
	if mi != piece and not piece.is_ancestor_of(mi) or mi.mesh != p[2] or not _rel(mi, piece).is_equal_approx(p[1]):
		return true
	var n: Node3D = mi
	while n != piece:
		if not n.visible:
			return true
		n = n.get_parent() as Node3D
	return false


## One piece a frame: something in it moved or went, so its parts throw their own shadows again.
func _look_cast() -> void:
	if _casts.is_empty():
		return
	_cast_at = (_cast_at + 1) % _casts.size()
	var piece = _casts.keys()[_cast_at]
	if not is_instance_valid(piece):
		_casts.erase(piece)
		return
	var c: Array = _casts[piece]
	var i := randi() % (c[1] as Array).size()
	if not _cast_changed(c[1][i], piece):
		return
	print("static batch: %s throws its shadows piece by piece again: %s" % [piece.name, c[1][i][0].name if is_instance_valid(c[1][i][0]) else "a part went"])
	for p in c[1]:
		if is_instance_valid(p[0]):
			p[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for n in c[0]:
		n.queue_free()
	_casts.erase(piece)


## Each group of surfaces as one, in `by_node`, for up to `us` at a time (the pantry's jars in one go were a 290 ms frame).
## On the render thread: read from any other, each of the town's 1,900 surfaces waits for a whole frame to be drawn.
static func _join(todo: Array, by_node: Dictionary, st: SurfaceTool, us: int, done: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	while not todo.is_empty() and Time.get_ticks_usec() - t0 < us:
		var k: Array = todo[0][0]
		var g: Array = todo[0][1].pop_back()
		st.append_from(g[0], g[1], g[2])
		if todo[0].size() < 3:
			todo[0].append([])
		todo[0][2].append(_far_of(g[0], g[1], g[2]))
		if todo[0][1].is_empty():
			var arr := st.commit_to_arrays()
			var m: ArrayMesh = by_node.get_or_add(k.slice(2), ArrayMesh.new())
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], _far(arr, todo[0][2]))
			m.surface_set_material(m.get_surface_count() - 1, k[0])
			st.clear()
			todo.pop_front()
	done.call_deferred((Time.get_ticks_usec() - t0) / 1000.0)


static var _known := {}   ## [mesh, surface] -> what _far_of read: a street's houses share theirs

## A surface's simplified versions (Godot's own, made at import), to carry over into the merged mesh: without them every house was
## drawn down to its last board from the other end of the valley. {corners, triangles' corners, far: [[error in m, its triangles]]}
static func _far_of(mesh: Mesh, i: int, xf: Transform3D) -> Dictionary:
	var key := [mesh, i]
	if not _known.has(key):
		var a := mesh.surface_get_arrays(i)
		var ix: Variant = a[Mesh.ARRAY_INDEX]
		var out := {"corners": (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "tris": (ix as PackedInt32Array).size() if ix != null else 0, "far": []}
		if mesh is ArrayMesh and out.tris > 0:
			out.far = _lods(RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []), out.corners)
		_known[key] = out
	return _known[key].merged({"sc": xf.basis.get_scale().x})


static func _lods(raws: Array, corners: int) -> Array:
	var out := []
	for l: Dictionary in raws:
		var raw: PackedByteArray = l.index_data
		var to := PackedInt32Array()
		if corners > 65536:
			to = raw.to_int32_array()
		else:
			to.resize(raw.size() / 2)
			for n in to.size():
				to[n] = raw.decode_u16(n * 2)
		out.append([l.edge_length, to])
	return out


## The merged mesh's own: at each error (metres) every part's coarsest version that is no further off than that. {error -> triangles}
static func _far(arr: Array, parts: Array) -> Dictionary:
	var ix: Variant = arr[Mesh.ARRAY_INDEX]
	if ix == null or parts.any(func(p): return p.tris == 0):
		return {}
	var whole: PackedInt32Array = ix
	var out := {}
	var had := whole.size()
	for e: float in [0.03, 0.08, 0.2, 0.5, 1.5, 5.0, 15.0]:
		var to := PackedInt32Array()
		var worst := 0.0
		var corner := 0
		var at := 0
		for p in parts:
			var pick: Variant = null
			for l in p.far:
				if l[0] * p.sc <= e:
					pick = l
			if pick == null:
				to.append_array(whole.slice(at, at + p.tris))
			else:
				worst = maxf(worst, pick[0] * p.sc)
				var n := to.size()
				to.append_array(pick[1])
				if corner > 0:
					for j in range(n, to.size()):
						to[j] += corner
			corner += p.corners
			at += p.tris
		if to.size() < had * 0.8 and to.size() > 0:
			out[maxf(worst, out.keys()[-1] * 1.01 if not out.is_empty() else 0.0)] = to
			had = to.size()
	return out


## The meshes under `n` that nothing drives: not under a script, a moving body or an animation, nor hidden.
static func _still(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if not c is Node3D or not (c as Node3D).visible or c.get_script() != null or c is CollisionObject3D or c is Skeleton3D \
				or c.get_meta("moves", false) or DRIVEN.any(func(d): return String(c.name).begins_with(d)):
			continue
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_still(c))
	return out


static func _plain(m: Material) -> bool:
	var b := m as BaseMaterial3D
	return b != null and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED \
			and not b.grow and not (b.uv1_triplanar and not b.uv1_world_triplanar) and b.next_pass == null


static func _rel(n: Node3D, piece: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != piece:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf


func _process(_dt: float) -> void:
	for _i in mini(PER_FRAME, _parts.size()):
		_at = (_at + 1) % _parts.size()
		_look(_parts[_at])
		if _parts.is_empty():
			break
	_look_cast()


func look_all() -> void:
	for p in _parts.duplicate():
		_look(p)


## The check: most of the inn is merged, and a piece with a part moved goes back to its own meshes, with its merged ones gone.
func check(least := 6) -> String:   # 8 of the inn since the clay yard (18 before it): most are one surface already
	if not _done or pieces.size() < least:
		return "only %d pieces merged (done %s)" % [pieces.size(), _done]
	var piece: Node3D = pieces.keys()[-1]
	var part: Array = pieces[piece].parts.filter(func(p): return p[0] != piece)[0]
	var was: Vector3 = part[0].position
	part[0].position.y += 0.1
	look_all()
	part[0].position = was
	if pieces.has(piece) or _parts.any(func(p): return is_same(p[1], piece)):
		return "%s kept its merged mesh though a part of it moved" % piece.name
	return ""


## Has this part changed since it was merged? Then its whole piece goes back.
func _look(p: Array) -> void:
	if not is_instance_valid(p[1]):
		_parts = _parts.filter(func(q): return is_instance_valid(q[1]))
		return
	if not pieces.has(p[1]):
		return
	var why := _changed(p)
	if why == "":   # Godot shows it again whenever the piece is shown or comes back into the tree
		RenderingServer.instance_set_visible(p[0].get_instance(), false)
	else:
		drop(p[1], "%s: %s %s" % [p[1].name, p[0].name if is_instance_valid(p[0]) else "?", why])


static func _changed(p: Array) -> String:
	if not is_instance_valid(p[0]) or not p[0].is_inside_tree() or not p[1].is_ancestor_of(p[0]) and p[0] != p[1]:
		return "" if is_instance_valid(p[0]) and not p[1].is_inside_tree() else "gone"
	var mi: MeshInstance3D = p[0]
	var n: Node3D = mi
	while n != p[1]:
		if not n.visible:
			return "hidden"
		n = n.get_parent() as Node3D
	if not _rel(mi, p[1]).is_equal_approx(p[2]):
		return "moved"
	if mi.mesh != p[3]:
		return "mesh"
	for i in p[4].size():
		if mi.get_active_material(i) != p[4][i]:
			return "material"
	return "layers" if mi.layers != p[5] else ""


func drop(piece: Node3D, why: String) -> void:
	for p in pieces[piece].parts:
		if is_instance_valid(p[0]) and p[0].is_inside_tree():
			RenderingServer.instance_set_visible(p[0].get_instance(), p[0].is_visible_in_tree())
	for m in pieces[piece].merged:
		if is_instance_valid(m):
			m.queue_free()
	pieces.erase(piece)
	_parts = _parts.filter(func(q): return not is_same(q[1], piece))
	dropped.append(why)
	print("static batch: put back ", why)
