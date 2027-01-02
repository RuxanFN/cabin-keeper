class_name MinimapWorld
extends Node3D
## The valley in miniature, for the car's minimap (hud_minimap.gd): the tourist map stood up in 3D. Every building is the game's own, cut down
## and painted in the map's inks (blender/build_minimap.py), at its own place (data/drive_map.json), on the valley's own snow with the map's roads and water.
## The land is the real one too (blender/build_minimap_land.py): its heights, and its cliffs, crags and mountains cut down.
## It is in the road's own space, and lives in the minimap's viewport, a world of its own: one unshaded draw a thing, no lights, no shadow maps.

const SNOW := Color("#F3F6FC")     ## white, not the paper map's mint (Kevin, 2027-01-01)
# each road in what it is made of: ploughed asphalt with its paint, packed snow with ruts, a street between pavements
const ASPHALT := Color("#6F7686")
const BANK := Color("#C6D1E8")      ## the ploughed snow along it
const LINE := Color("#F1EEE4")      ## its edge lines
const DASH := Color("#EDBE4E")      ## and its middle line
const PACK := Color("#E3EAF8")       ## trodden snow: nearly as white as the rest, between ploughed banks
const PACK_EDGE := Color("#B4C3E4")
const PACK_BANK := Color("#FFFFFF")
const RUT := Color("#C2CFEA")
const WALK := Color("#DDD2C7")
const KERB := Color("#9C959B")
const FLAGS := Color("#D9BFAE")     ## the market square
const JOINT := Color("#B3968A")
const TIE := Color("#7A5646")
const STEEL := Color("#4E566E")
const TOWN := 6                      ## DriveMap.roads: the drive, the village lane, the pass, three side roads, then the town's
# the hour: what the whole picture is multiplied by
const NIGHT := Color("#4F63A3")
const BEAM := Color("#DCE6F5")
const BLUE := Color("#8C9BE2")
const DEEP := Color("#6272C6")
const ICE := Color("#BCC8F4")
const WHITE := Color("#FBFBF6")
const WOOD := Color("#8A5038")
const RED := Color("#D9533F")
const WAY_INK := Color("#E99B43")    ## the way
const WAY_EDGE := Color("#8A4B2A")     ## and its edge
const CELL := 48.0        ## m: the pines are drawn by the square
const REACH := 24.0       ## m: the longest shadow, which must not go before its thing has left the picture
const LAND := Vector4(-480, -260, 2, 2)   ## build_minimap_land.py: where its heights begin (x, z), and m between them
const WAY_Y := 0.5        ## what lies on what: snow, water, packed snow (0.19), pavements (0.23), asphalt (0.30), paint, shadows (0.36), the way

var paint: ShaderMaterial
var flat: ShaderMaterial
var minis := {}           ## name -> Mesh
var way: MeshInstance3D
var car: Node3D
var flag: MeshInstance3D
var _lamps: ShaderMaterial
var _beams: MeshInstance3D
var _bright: Array[ShaderMaterial] = []   ## the truck and the flag: easy to find at night
var _woods := {}          ## a planted node's id -> its pines here
var _tool := SurfaceTool.new()
var _high: PackedFloat32Array      ## the ground's heights, row after row
var _level := NAN                  ## m: what is painted lies this high, not on the ground: water
var _row := 0                      ## how many in a row
var _lie: Array[ShaderMaterial] = []   ## every material that follows the lie of the land (minimap_land.gdshaderinc)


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
	_lie = [paint, shade, flat]
	_land()
	var lib := (load("res://assets/models/minimap.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		minis[String(m.name)] = m.mesh
	lib.free()
	_ground(map, back, town_at, d)
	for s in d.stands:
		_stand(s[0], Transform3D(Basis(Vector3.UP, s[3]).scaled(Vector3.ONE * (s[4] if s.size() > 4 else 1.0)), Vector3(s[1], high(Vector2(s[1], s[2])), s[2])))
	way = MeshInstance3D.new()
	way.material_override = flat.duplicate()   # the way shines by night too
	add_child(way)
	flag = _stand("flag", Transform3D(Basis().scaled(Vector3.ONE * 17.0), Vector3.ZERO))
	flag.visible = false
	flag.material_override = paint.duplicate()
	car = Node3D.new()
	add_child(car)
	var body := _stand("car", Transform3D(Basis().scaled(Vector3.ONE * 2.6), Vector3(0, 0.6, 0)))
	body.material_override = paint.duplicate()
	body.material_override.set_shader_parameter("front", 0.5)   # no tree hides it
	remove_child(body)
	car.add_child(body)
	_bright = [flag.material_override, body.material_override]
	_headlights()
	_lie.append_array([way.material_override, _lamps] + _bright)


func _stand(key: String, at: Transform3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = minis[key]
	m.material_override = paint
	m.transform = at
	m.extra_cull_margin = REACH   # its shadow
	add_child(m)
	return m


## The trees that stand in the world right now (Pines.tell leaves them on what was planted): the road's are others every day, and the town's come
## and go with it. One planting at a time, on a worker thread.
const TALL := 1.6         ## the truck is 2.6 times its size, so the trees beside it are bigger too
var _task := -1
var _made := []           ## [planted node's id, its trees here], from the thread

## True when every tree is in.
func grow(tree: SceneTree, back: Transform3D) -> bool:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _woods.has(_made[0]):   # a pine was felled: the old wood stood until now, so nothing blinks
			_woods[_made[0]].queue_free()
		_woods[_made[0]] = _made[1]
		add_child(_made[1])
	var here := {}
	for n: Node3D in tree.get_nodes_in_group("planted"):
		here[n.get_instance_id()] = n
	for id: int in _woods.keys():
		if not here.has(id):
			_woods[id].queue_free()
			_woods.erase(id)
	for id: int in here:
		var trees: PackedVector4Array = here[id].get_meta("trees")
		if not _woods.has(id) or _woods[id].get_meta("of") != trees.size():
			var at: Transform3D = back * here[id].global_transform
			_task = WorkerThreadPool.add_task(func(): _made = [id, _wood(trees, at)])
			return false
	return true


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
		p.y = high(Vector2(p.x, p.z))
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
		node.material_override = paint
		node.extra_cull_margin = REACH
		all.add_child(node)
	return all


# ---------------------------------------------------------------- the land

## The valley's own snow, rock and wild rivers, and its heights.
func _land() -> void:
	var sheet := (load(TouristMap.ART + "minimap_height.png") as Texture2D).get_image()   # each pixel's four bytes are one float, 256 m up
	_row = sheet.get_width()
	_high = sheet.get_data().to_float32_array()
	for i in _high.size():
		_high[i] -= 256.0
	paint.set_shader_parameter("heights", ImageTexture.create_from_image(Image.create_from_data(_row, sheet.get_height(), false, Image.FORMAT_RF, _high.to_byte_array())))
	paint.next_pass.set_shader_parameter("heights", paint.get_shader_parameter("heights"))
	var ink := {"snow": ShaderMaterial.new(), "rock": ShaderMaterial.new(), "wate": flat}
	ink.snow.shader = preload("res://shaders/minimap_snow.gdshader")
	ink.snow.set_shader_parameter("light", load(TouristMap.ART + "minimap_light.png"))
	ink.snow.set_shader_parameter("heights", paint.get_shader_parameter("heights"))
	ink.rock.shader = preload("res://shaders/minimap_rock.gdshader")
	ink.peak = ink.rock
	_lie.append_array([ink.snow, ink.rock])
	var lib := (load("res://assets/models/minimap_land.glb") as PackedScene).instantiate()
	for n: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new()
		m.mesh = n.mesh
		m.material_override = ink[String(n.name).left(4)]
		add_child(m)
	lib.free()


## How high the ground is at `p`, in the road's space.
func high(p: Vector2) -> float:
	if not is_nan(_level):
		return _level
	var q := ((p - Vector2(LAND.x, LAND.y)) / LAND.z).clamp(Vector2.ZERO, Vector2(_row - 1.001, _high.size() / _row - 1.001))
	var i := int(q.x) + int(q.y) * _row
	var k := q - q.floor()
	return lerpf(lerpf(_high[i], _high[i + 1], k.x), lerpf(_high[i + _row], _high[i + _row + 1], k.x), k.y)


## Where the picture is taken from, so that no hill behind the truck hides it: `behind` from the truck to the camera.
func lie(behind: Vector2, wide: float) -> void:
	for m in _lie:
		m.set_shader_parameter("truck", car.position)
		m.set_shader_parameter("behind", behind)
		m.set_shader_parameter("wide", wide)


# ---------------------------------------------------------------- the painted ground

func _ground(map: DriveMap, back: Transform3D, town_at: Transform3D, d: Dictionary) -> void:
	var line := func(P: Array): return PackedVector2Array(P.map(func(q): return Vector2(q[0], q[1])))
	var town := func(P: Array): return PackedVector2Array(P.map(func(q): return DriveMap._flat(town_at * Vector3(q[0], 0, q[1]))))
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lake: PackedVector2Array = line.call(d.lake)
	var pond: PackedVector2Array = town.call(d.pond)
	var river: PackedVector2Array = town.call(d.river)
	_ribbon(river, 7.6, 0.10, DEEP)
	_ribbon(river, 5.6, 0.14, BLUE)
	_ribbon(river, 0.7, 0.18, ICE, 1.9)
	_ribbon(river, 0.45, 0.18, ICE, -2.4)
	for w in [lake, pond]:
		var c := Vector2.ZERO
		for q in w:
			c += q / w.size()
		_level = high(c)
		_ribbon(w + PackedVector2Array([w[0]]), 2.2, 0.10, DEEP)
		_fan(w, 0.15, BLUE)
		for k: Vector2 in [Vector2(-0.3, -0.25), Vector2(0.15, 0.1), Vector2(-0.1, 0.4)]:   # skate lines on the ice
			var at := c + k * 14.0
			_ribbon(PackedVector2Array([at + Vector2(-5, 1), at + Vector2(-1, -0.4), at + Vector2(4, 0.8)]), 0.45, 0.18, ICE)
	_level = NAN
	var square: PackedVector2Array = town.call(d.square)
	_fan(square, 0.34, FLAGS)
	for k in range(-12, 13):   # its flagstones
		for l: Array in [[Vector2(-40, k * 3.0), Vector2(40, k * 3.0)], [Vector2(k * 3.0, -40), Vector2(k * 3.0, 40)]]:
			for cut in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([square[0] + l[0], square[0] + l[1]]), square):
				_ribbon(cut, 0.16, 0.345, JOINT)
	for s: float in [-13.4, 13.4]:
		_ribbon(line.call(d.piste), 1.6, 0.10, ICE, s)
	_ribbon(line.call(d.piste), 12.0, 0.14, WHITE)
	_ribbon(line.call(d.piste), 0.5, 0.18, BLUE, -3.0)
	_ribbon(line.call(d.sled), 4.6, 0.10, DEEP)
	_ribbon(line.call(d.sled), 3.2, 0.14, ICE)
	var rails: PackedVector2Array = line.call([[171, 700], [171, 840]])
	_ribbon(rails, 2.9, 0.10, BANK, -4.2)
	for k in 64:   # sleepers, and the two rails on them
		_ribbon(PackedVector2Array([Vector2(164.8, 701 + k * 2.2), Vector2(168.8, 701 + k * 2.2)]), 0.42, 0.14, TIE, 0.0, false)
	_ribbon(rails, 0.28, 0.2, STEEL, -3.2)
	_ribbon(rails, 0.28, 0.2, STEEL, -5.2)
	var roads: Array[PackedVector2Array] = []   # in the road's space
	for R in map.roads:
		roads.append(PackedVector2Array(Array(R).map(func(q): return DriveMap._flat(back * Vector3(q.x, 0, q.y)))))
	for i in roads.size():
		var P := roads[i]
		if i == 1:
			_packed(P)
		elif i < TOWN:
			var from := 0
			while i == 0 and P[from].y < DriveLane.Z1:   # the cabin's own lane, before the road proper
				from += 1
			if from > 0:
				_packed(P.slice(0, from + 1))
			_highway(P.slice(from))
			_dashes(roads, i, from)
		else:
			var from := 0
			while i == TOWN and d.town[0][from][0] < -20.0:   # the street's first stretch is still the mountain road
				from += 1
			if from > 0:
				_highway(P.slice(0, from + 1))
			_street(P.slice(from), 4.6 if i == TOWN else 3.5)
			if P[0].distance_to(P[-1]) > 1.0:   # the rounds have no middle line
				_dashes(roads, i, 0)
			elif i == TOWN + 8:   # the lake's round, with the big maple's island in it
				var mid := Vector2.ZERO
				for q in P.slice(1):
					mid += q / (P.size() - 1)
				_dot(mid, 2.1, 0.315, KERB)
				_dot(mid, 1.6, 0.32, SNOW)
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
	var foot := high(at)
	_tool.set_uv(Vector2.ZERO)
	for i in 4:
		var a: Vector2 = P[i]
		var b: Vector2 = P[(i + 1) % 4]
		_tool.set_color((ink * Color(0.72, 0.66, 0.94) if i < 2 else ink).srgb_to_linear())
		for q in [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]:
			_tool.add_vertex(q + Vector3.UP * foot)


## Level, at the height of its middle.
func _fan(P: PackedVector2Array, y: float, ink: Color) -> void:
	_tool.set_color(ink.srgb_to_linear())
	_tool.set_uv(Vector2(minf(y, 0.5), 0))
	var mid := Vector2.ZERO
	for q in P:
		mid += q / P.size()
	var foot := high(mid)
	for i in Geometry2D.triangulate_polygon(P):
		_tool.add_vertex(Vector3(P[i].x, foot + y, P[i].y))


## The mountain road, the pass and the side roads. Every road's lower layers lie under every road's asphalt, so where two meet no line runs across.
func _highway(P: PackedVector2Array) -> void:
	P = _soft(P)
	_ribbon(P, 5.3, 0.235, BANK)
	_ribbon(P, 4.4, 0.25, ASPHALT)
	_ribbon(P, 3.9, 0.27, LINE, 0.0, false)
	_ribbon(P, 3.35, 0.30, ASPHALT)


func _street(P: PackedVector2Array, half: float) -> void:
	P = _soft(P)
	_ribbon(P, half + 1.9, 0.23, WALK)
	_ribbon(P, half + 0.45, 0.26, KERB)
	_ribbon(P, half, 0.30, ASPHALT)


## Never ploughed to the ground: the cabin's lane and the one down to the village.
func _packed(P: PackedVector2Array) -> void:
	P = _soft(P)
	_ribbon(P, 5.0, 0.16, PACK_EDGE)
	_ribbon(P, 4.7, 0.18, PACK_BANK)
	_ribbon(P, 3.7, 0.20, PACK_EDGE)
	_ribbon(P, 3.35, 0.215, PACK)
	for s: float in [-1.4, 1.4]:
		_ribbon(P, 0.55, 0.23, RUT, s)


func _dot(at: Vector2, half: float, y: float, ink: Color) -> void:
	_fan(PackedVector2Array(range(20).map(func(k): return at + Vector2.from_angle(k * TAU / 20) * half)), y, ink)


## The middle line of road `i` from its point `from` on, left out where another road comes in.
func _dashes(roads: Array[PackedVector2Array], i: int, from: int) -> void:
	for k in range(from + 1, roads[i].size() - 1, 2):
		var a := roads[i][k]
		if range(roads.size()).any(func(j): return j != i and Array(roads[j]).any(func(q): return a.distance_squared_to(q) < 64.0)):
			continue
		var t := (roads[i][k + 1] - roads[i][k - 1]).normalized() * 1.9
		_ribbon(PackedVector2Array([a - t, a + t]), 0.27, 0.32, DASH, 0.0, false)


## `P` with its corners cut round, its ends where they were.
static func _soft(P: PackedVector2Array) -> PackedVector2Array:
	for turn in 2:
		var Q := PackedVector2Array([P[0]])
		for i in P.size() - 1:
			Q.append_array([P[i].lerp(P[i + 1], 0.25), P[i].lerp(P[i + 1], 0.75)])
		Q.append(P[-1])
		P = Q
	return P


## A stroke of a loaded brush along `P`, `aside` of its line, round at both ends if `round_`.
func _ribbon(P: PackedVector2Array, half: float, y: float, ink: Color, aside := 0.0, round_ := true, st: SurfaceTool = _tool) -> void:
	st.set_color(ink.srgb_to_linear())
	st.set_uv(Vector2(y, 0))
	if half > 10.0:   # a piste lies on the hill as the snow does: in narrow strips
		var strips := ceili(half / 2.0)
		for k in strips:
			_ribbon(P, half / strips, y, ink, aside + half * ((2 * k + 1.0) / strips - 1.0), false, st)
		return
	var Q := PackedVector2Array([P[0]])
	for i in P.size() - 1:   # no longer than 4 m a piece, or it does not follow the ground
		for k in ceili(P[i].distance_to(P[i + 1]) / 4.0):
			Q.append(P[i].lerp(P[i + 1], (k + 1.0) / ceilf(P[i].distance_to(P[i + 1]) / 4.0)))
	P = Q
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	var n := P.size()
	for i in n:
		var t := (P[mini(i + 1, n - 1)] - P[maxi(i - 1, 0)]).normalized()
		var o := t.orthogonal()
		L.append(P[i] + o * (aside + half))
		R.append(P[i] + o * (aside - half))
	for i in n - 1:
		var a := high((L[i] + R[i]) / 2.0) + y   # level from side to side, every layer of a road as high as the others
		var b := high((L[i + 1] + R[i + 1]) / 2.0) + y
		for q: Vector3 in [Vector3(L[i].x, a, L[i].y), Vector3(R[i].x, a, R[i].y), Vector3(R[i + 1].x, b, R[i + 1].y), Vector3(L[i].x, a, L[i].y), Vector3(R[i + 1].x, b, R[i + 1].y), Vector3(L[i + 1].x, b, L[i + 1].y)]:
			st.add_vertex(q)
	for e in [0, n - 1] if round_ else []:
		var c := (L[e] + R[e]) / 2.0
		for k in 12:
			for q: Vector2 in [c, c + Vector2.from_angle(k * TAU / 12) * half, c + Vector2.from_angle((k + 1) * TAU / 12) * half]:
				st.add_vertex(Vector3(q.x, high(P[e]) + y, q.y))


# ---------------------------------------------------------------- the hour

## The truck's beams, strongest down the middle. No pools under the street lamps: they looked like blobs (Kevin, 2027-01-01).
func _headlights() -> void:
	_lamps = ShaderMaterial.new()
	_lamps.shader = preload("res://shaders/minimap_glow.gdshader")
	_lamps.set_shader_parameter("heights", paint.get_shader_parameter("heights"))
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := BEAM.srgb_to_linear()
	for k in 12:
		var a := lerpf(-0.42, 0.42, k / 12.0) - PI / 2
		for i in 9:   # in short pieces, so it follows the ground
			for q: Vector2 in [Vector2(a, i), Vector2(a, i + 1), Vector2(a + 0.07, i + 1), Vector2(a, i), Vector2(a + 0.07, i + 1), Vector2(a + 0.07, i)]:
				var p := Vector2.from_angle(q.x) * q.y * 4.0
				_tool.set_color(Color(ink, sin(PI * (k + 0.5) / 12.0) * (1.0 - q.y / 9.0)))
				_tool.add_vertex(Vector3(p.x, 0.42, p.y - 3.0))
	_beams = MeshInstance3D.new()
	_beams.mesh = _tool.commit()
	_beams.material_override = _lamps
	car.add_child(_beams)


## What the light does to the map's colours at this hour: nothing by day, moonlit blue by night. No orange at sunset (Kevin, 2027-01-01).
static func light(h: float) -> Color:
	return Color.WHITE.lerp(NIGHT, dark(h))


## 0 by day, 1 by night, when the windows are lit.
static func dark(h: float) -> float:
	return 1.0 - smoothstep(0.0, 0.2, SkyLook.sun_direction(h).y)


## Lights everything for the hour; returns the colour of the snow.
func shine(h: float) -> Color:
	var c := light(h)
	var k := dark(h)
	for m in _lie:
		m.set_shader_parameter("hour", c)
	way.material_override.set_shader_parameter("hour", Color.WHITE)
	for m in _bright:
		m.set_shader_parameter("hour", c.lerp(Color.WHITE, 0.6))
	for m: ShaderMaterial in [paint] + _bright:
		m.set_shader_parameter("lit", k)
	_lamps.set_shader_parameter("lit", k)
	return SNOW * c


## The car at `at`, turned `turn`, its headlights on or off.
func drive(at: Vector3, turn: float, beams: bool) -> void:
	car.transform = Transform3D(Basis(Vector3.UP, turn), at)
	_beams.visible = beams


## The way there, `P` in the road's space: with its edge, over the lanes.
func lead(P: PackedVector2Array) -> void:
	way.visible = P.size() > 1
	if not way.visible:
		return
	P = _soft(P)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(P, 2.2, WAY_Y - 0.06, WAY_EDGE)
	_ribbon(P, 1.6, WAY_Y, WAY_INK)
	way.mesh = _tool.commit()
