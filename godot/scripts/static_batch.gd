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
const PER_FRAME := 12    ## parts looked at per frame for a change: all of them in a few seconds (40 cost 0.3 ms a frame)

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
	await merge(list, budget)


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
	_known.clear()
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
			for l: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
				var raw: PackedByteArray = l.index_data
				var to := PackedInt32Array()
				if out.corners > 65536:
					to = raw.to_int32_array()
				else:
					to.resize(raw.size() / 2)
					for n in to.size():
						to[n] = raw.decode_u16(n * 2)
				out.far.append([l.edge_length, to])
		_known[key] = out
	return _known[key].merged({"sc": xf.basis.get_scale().x})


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
				or c.has_meta("moves") or DRIVEN.any(func(d): return String(c.name).begins_with(d)):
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
			return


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
