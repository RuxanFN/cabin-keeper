class_name MinimapWorld
extends Node3D
## The valley in miniature, for the car's minimap (hud_minimap.gd): the tourist map stood up in 3D. Every building is the game's own, cut down
## and painted in the map's inks (blender/build_minimap.py), at its own place (data/drive_map.json), on flat snow with the map's roads and water.
## It is in the road's own space, and lives in the minimap's viewport, a world of its own: one unshaded draw a thing, no lights, no shadow maps.

const SNOW := Color("#F3F6FC")     ## white, not the paper map's mint (Kevin, 2027-01-01)
const DABS := [Color("#FDFDFD"), Color("#FDFDFD"), Color("#E2EAF7")]
const KERB := Color("#AE9688")
const LANE := Color("#DCCAB6")
const BLUE := Color("#8C9BE2")
const DEEP := Color("#6272C6")
const ICE := Color("#BCC8F4")
const WHITE := Color("#FBFBF6")
const WOOD := Color("#8A5038")
const RED := Color("#D9533F")
const WAY_INK := Color("#E99B43")    ## the way
const WAY_EDGE := Color("#8A4B2A")     ## and its edge
const CELL := 48.0        ## m: the pines are drawn by the square
const WAY_Y := 0.5        ## what lies on what: snow, water, kerbs, lanes, shadows (0.36), the way

var paint: ShaderMaterial
var flat: ShaderMaterial
var _pine: ShaderMaterial  ## `paint`, told where the car is
var minis := {}           ## name -> Mesh
var way: MeshInstance3D
var car: Node3D
var flag: MeshInstance3D
var _woods := {}          ## a planted node's id -> its pines here
var _tool := SurfaceTool.new()


## Made on a worker thread (hud_minimap.gd): `back` turns the world into the road's space, `town` the town's into it.
func _init(map: DriveMap, back: Transform3D, town_at: Transform3D) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DriveMap.DATA))
	paint = ShaderMaterial.new()
	paint.shader = preload("res://shaders/minimap_mini.gdshader")
	paint.set_shader_parameter("ink", load(TouristMap.ART + "minimap_ink.png"))
	paint.set_shader_parameter("relief", load(TouristMap.ART + "minimap_normal.png"))
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/minimap_shade.gdshader")
	paint.next_pass = shade
	flat = ShaderMaterial.new()
	flat.shader = preload("res://shaders/minimap_ground.gdshader")
	var lib := (load("res://assets/models/minimap.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		minis[String(m.name)] = m.mesh
	lib.free()
	_ground(map, back, town_at, d)
	for s in d.stands:
		_stand(s[0], Transform3D(Basis(Vector3.UP, s[3]).scaled(Vector3.ONE * (s[4] if s.size() > 4 else 1.0)), Vector3(s[1], 0, s[2])))
	_pine = paint.duplicate()
	_pine.next_pass = shade.duplicate()
	way = MeshInstance3D.new()
	way.material_override = flat
	add_child(way)
	flag = _stand("flag", Transform3D(Basis().scaled(Vector3.ONE * 17.0), Vector3.ZERO))
	flag.visible = false
	car = Node3D.new()
	add_child(car)
	var body := _stand("car", Transform3D(Basis().scaled(Vector3.ONE * 2.6), Vector3(0, 0.6, 0)))
	remove_child(body)
	car.add_child(body)


func _stand(key: String, at: Transform3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = minis[key]
	m.material_override = paint
	m.transform = at
	m.extra_cull_margin = 8.0   # its shadow
	add_child(m)
	return m


## The trees that stand in the world right now (Pines.tell leaves them on what was planted): the road's are others every day, and the town's come
## and go with it. One planting at a time, on a worker thread.
const TALL := 1.6         ## the truck is 2.6 times its size, so the trees beside it are bigger too
var _task := -1
var _made := []           ## [planted node's id, its trees here], from the thread

func grow(tree: SceneTree, back: Transform3D) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_woods[_made[0]] = _made[1]
		add_child(_made[1])
	var here := {}
	for n: Node3D in tree.get_nodes_in_group("planted"):
		here[n.get_instance_id()] = n
	for id: int in _woods.keys():
		if not here.has(id) or _woods[id].get_meta("of") != here[id].get_meta("trees").size():   # gone, or a pine was felled
			_woods[id].queue_free()
			_woods.erase(id)
	for id: int in here:
		if not _woods.has(id):
			var trees: PackedVector4Array = here[id].get_meta("trees")
			var at: Transform3D = back * here[id].global_transform
			_task = WorkerThreadPool.add_task(func(): _made = [id, _wood(trees, at)])
			return


## Waits for a task that makes meshes. It asks the renderer things only this thread can answer, so just waiting for it here froze the game.
static func finish(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(task)


func _exit_tree() -> void:
	if _task >= 0:
		finish(_task)
		_task = -1
		_made[1].free()


func _wood(trees: PackedVector4Array, at: Transform3D) -> Node3D:
	var cells := {}
	for i in trees.size():
		var t := trees[i]
		var p := at * Vector3(t.x, 0, t.y)
		p.y = 0.0
		var c := Vector3i(floori(p.x / CELL), floori(p.z / CELL), i % 3 if t.w < 1.0 else 2 + int(t.w))
		if not cells.has(c):
			cells[c] = []
		cells[c].append(Transform3D(Basis(Vector3.UP, float(i * 7 % 628) / 100.0).scaled(Vector3.ONE * t.z * TALL), p))
	var all := Node3D.new()
	all.set_meta("of", trees.size())
	for c: Vector3i in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = minis[["pine0", "pine1", "pine2", "birch", "maple"][c.z]]
		mm.instance_count = cells[c].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, cells[c][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _pine
		node.extra_cull_margin = 8.0
		all.add_child(node)
	return all


# ---------------------------------------------------------------- the painted ground

func _ground(map: DriveMap, back: Transform3D, town_at: Transform3D, d: Dictionary) -> void:
	var line := func(P: Array): return PackedVector2Array(P.map(func(q): return Vector2(q[0], q[1])))
	var town := func(P: Array): return PackedVector2Array(P.map(func(q): return DriveMap._flat(town_at * Vector3(q[0], 0, q[1]))))
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_fan(PackedVector2Array([Vector2(-900, -700), Vector2(900, -700), Vector2(900, 1500), Vector2(-900, 1500)]), 0.0, SNOW)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 900:   # the map's long dabs of two more mints
		var c := Vector2(rng.randf_range(-330, 330), rng.randf_range(-130, 920))
		var s := Vector2(rng.randf_range(5, 17), rng.randf_range(2, 5))
		_fan(PackedVector2Array(range(14).map(func(k): return c + Vector2.from_angle(k * TAU / 14) * s * rng.randf_range(0.85, 1.12))), 0.03 + i * 0.00005, DABS[i % 3])
	var lake: PackedVector2Array = line.call(d.lake)
	var pond: PackedVector2Array = town.call(d.pond)
	var river: PackedVector2Array = town.call(d.river)
	_ribbon(river, 7.6, 0.10, DEEP)
	_ribbon(river, 5.6, 0.14, BLUE)
	_ribbon(river, 0.7, 0.18, ICE, 1.9)
	_ribbon(river, 0.45, 0.18, ICE, -2.4)
	for w in [lake, pond]:
		_ribbon(w + PackedVector2Array([w[0]]), 2.2, 0.10, DEEP)
		_fan(w, 0.15, BLUE)
		var c := Vector2.ZERO
		for q in w:
			c += q / w.size()
		for k: Vector2 in [Vector2(-0.3, -0.25), Vector2(0.15, 0.1), Vector2(-0.1, 0.4)]:   # skate lines on the ice
			var at := c + k * 14.0
			_ribbon(PackedVector2Array([at + Vector2(-5, 1), at + Vector2(-1, -0.4), at + Vector2(4, 0.8)]), 0.45, 0.18, ICE)
	_fan(town.call(d.square), 0.34, Color("#CFAE9C"))   # the market square's flagstones
	_ribbon(line.call(d.piste), 15.0, 0.10, ICE)
	_ribbon(line.call(d.piste), 12.0, 0.14, WHITE)
	_ribbon(line.call(d.piste), 0.5, 0.18, BLUE, -3.0)
	_ribbon(line.call(d.sled), 4.6, 0.10, DEEP)
	_ribbon(line.call(d.sled), 3.2, 0.14, ICE)
	var rails: PackedVector2Array = line.call([[171, 700], [171, 840]])
	_ribbon(rails, 3.4, 0.10, DEEP, -4.2)
	_ribbon(rails, 0.4, 0.2, ICE, -3.4)
	_ribbon(rails, 0.4, 0.2, ICE, -5.0)
	for i in map.roads.size():
		var P := PackedVector2Array()
		for q in map.roads[i]:
			P.append(DriveMap._flat(back * Vector3(q.x, 0, q.y)))
		var half := 4.3 if i < 6 else 3.4 if i < 8 else 3.9 if i < 12 else 3.5   # the drive, the lane and the pass, the rest
		_ribbon(P, half + 1.1, 0.22, KERB)
		_ribbon(P, half, 0.28, LANE)
	_tool.index()
	var m := MeshInstance3D.new()
	m.mesh = _tool.commit()
	m.material_override = flat
	add_child(m)
	for P in map.roads:   # the bridges' rails, where the town's roads cross the river
		for i in range(1, P.size() - 1):
			var a := DriveMap._flat(back * Vector3(P[i].x, 0, P[i].y))
			var b := DriveMap._flat(back * Vector3(P[i + 1].x, 0, P[i + 1].y))
			for j in river.size() - 1:
				var x = Geometry2D.segment_intersects_segment(a, b, river[j], river[j + 1])
				if x != null:
					_rails(x, (b - a).normalized(), RED if m.get_child_count() else WOOD, m)


func _rails(at: Vector2, t: Vector2, ink: Color, under: Node3D) -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-5.0, 5.0]:
		var o := at + t.orthogonal() * s
		for k in 5:
			_post(o + t * (k - 2) * 4.4, t, Vector2(0.55, 0.55), 0.2, 2.6, ink)
		_post(o, t, Vector2(9.6, 0.4), 1.9, 2.6, ink)
		_post(o, t, Vector2(9.6, 0.5), 2.6, 2.9, WHITE)
	var m := MeshInstance3D.new()
	m.mesh = _tool.commit()
	m.material_override = flat
	under.add_child(m)


## A beam along `t`, `half` its half length and width; its far side in the shade.
func _post(at: Vector2, t: Vector2, half: Vector2, y0: float, y1: float, ink: Color) -> void:
	var u := t * half.x
	var v := t.orthogonal() * half.y
	var P := [at - u - v, at + u - v, at + u + v, at - u + v]
	_fan(PackedVector2Array(P), y1, ink)
	for i in 4:
		var a: Vector2 = P[i]
		var b: Vector2 = P[(i + 1) % 4]
		_tool.set_color((ink * Color(0.72, 0.66, 0.94) if i < 2 else ink).srgb_to_linear())
		for q in [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]:
			_tool.add_vertex(q)


func _fan(P: PackedVector2Array, y: float, ink: Color) -> void:
	_tool.set_color(ink.srgb_to_linear())
	for i in Geometry2D.triangulate_polygon(P):
		_tool.add_vertex(Vector3(P[i].x, y, P[i].y))


## A stroke of a loaded brush along `P`, round at both ends, `aside` of its line.
func _ribbon(P: PackedVector2Array, half: float, y: float, ink: Color, aside := 0.0, st: SurfaceTool = _tool) -> void:
	st.set_color(ink.srgb_to_linear())
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	var n := P.size()
	for i in n:
		var t := (P[mini(i + 1, n - 1)] - P[maxi(i - 1, 0)]).normalized()
		var o := t.orthogonal()
		L.append(P[i] + o * (aside + half))
		R.append(P[i] + o * (aside - half))
	for i in n - 1:
		for q: Vector2 in [L[i], R[i], R[i + 1], L[i], R[i + 1], L[i + 1]]:
			st.add_vertex(Vector3(q.x, y, q.y))
	for e in [0, n - 1]:
		var c := (L[e] + R[e]) / 2.0
		for k in 12:
			for q: Vector2 in [c, c + Vector2.from_angle(k * TAU / 12) * half, c + Vector2.from_angle((k + 1) * TAU / 12) * half]:
				st.add_vertex(Vector3(q.x, y, q.y))


## The car at `at`, turned `turn`, seen from `eye`'s side (x, z).
func drive(at: Vector3, turn: float, eye: Vector2) -> void:
	car.transform = Transform3D(Basis(Vector3.UP, turn), at)
	for m: ShaderMaterial in [_pine, _pine.next_pass]:
		m.set_shader_parameter("seat", Vector4(at.x, at.z, eye.x, eye.y))


## The way there, `P` in the road's space: with its edge, over the lanes.
func lead(P: PackedVector2Array) -> void:
	way.visible = P.size() > 1
	if not way.visible:
		return
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(P, 2.9, WAY_Y - 0.06, WAY_EDGE)
	_ribbon(P, 2.1, WAY_Y, WAY_INK)
	way.mesh = _tool.commit()
