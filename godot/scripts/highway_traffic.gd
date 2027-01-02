class_name HighwayTraffic
extends Node3D
## The cars on the highway beyond the town (mountain_highway.gd adds this; docs/superpowers/specs/2026-12-25-mountain-highway-design.md).
## Two lanes on the road's line, everyone at one speed, more or fewer by the hour and the weather. A vehicle comes and goes
## only deep in a tunnel, so a change of hour shows as the road filling or emptying, never as a car popping up. Models:
## highway_cars.glb, a mesh a kind (cabin-keeper/blender/build_highway_cars.py), +X forward; their lamps: data/highway_cars.json.

const MODEL := preload("res://assets/models/highway_cars.glb")
const CARS := "res://data/highway_cars.json"
const CLAY := preload("res://shaders/clay_vista.gdshader")
const LIGHT := preload("res://shaders/far_light.gdshader")
const SPEED := 18.0                         ## m/s
const BRAKE := 5.0                          ## m/s2, for a keeper on the road or the car ahead
const LANE := 1.85                          ## m from the middle line to a lane's middle
const IN := 8.0                             ## m past a mouth's face, where even the longest is wholly inside and the bore's dark end hides the rest
const GAP := 7.0                            ## m kept bumper to bumper
const MANY := 14                            ## most of one kind at once
const WINDOWS := 5.0                        ## lit windows' glow by night (their share of the model's second UV)
const WHITE := Color(1.0, 0.76, 0.44)
const RED := Color(1.0, 0.1, 0.05)
const AMBER := Color(1.0, 0.5, 0.08)
## How often each kind comes, by day and in the small hours, when it is mostly trucks. The rest of a name is its paint.
const OFTEN := {"Sedan": [3.0, 1.0], "Sedan2": [2.0, 0.5], "Sedan3": [2.0, 0.5], "Wagon": [2.5, 0.5], "Wagon2": [2.0, 0.5], "Pickup": [2.0, 1.0], "Pickup2": [1.5, 1.0], "Camper": [1.5, 0.3], "Camper2": [1.0, 0.3], "Coach": [1.5, 0.5], "LogTruck": [1.5, 6.0], "Plow": [0.6, 1.0]}

var line := PackedVector3Array()            ## the road's middle, west to east (mountain_highway.gd)
var line_s := PackedFloat32Array()          ## distance along it
var from := 0.0                             ## where they come and go, as distances along the line
var to := 0.0
var lanes: Array = [[], []]                 ## eastbound, westbound; first the one farthest on: {kind, u (m along its way), v, half}
var wait := [0.0, 0.0]                      ## m until each lane's next one
var kinds := {}                             ## name -> {mm, half, wide, front, rear, beacon}
var shades: Array[GeometryInstance3D] = []  ## the cars' shadows, drawn only from close by: one box round the whole road is in every shadow map
var lamps: MultiMesh
var lamps_node: MultiMeshInstance3D
var clay := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var keeper := Vector2.INF                   ## (m along the line, m to the south of its middle) of a keeper on the road
var _t := 0.0


func _init() -> void:
	name = "HighwayTraffic"


func setup(pts: PackedVector3Array, mouths: Array) -> void:
	line = pts
	for i in line.size():
		line_s.append(0.0 if i == 0 else line_s[-1] + line[i - 1].distance_to(line[i]))
	from = mouths[0] - IN
	to = mouths[1] + IN


func _ready() -> void:
	clay.shader = CLAY
	clay.render_priority = MountainHighway.PRIORITY
	clay.set_shader_parameter("haze_k", 0.0)
	clay.set_shader_parameter("turned", 0.42)   # light on the sides in their own shade: black specks from the town without it
	var box := AABB(line[0], Vector3.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow(12.0)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CARS))
	var model := MODEL.instantiate()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		clay.set_shader_parameter("albedo_tex", src.albedo_texture)
		clay.set_shader_parameter("rough", src.roughness)
		var k: Dictionary = data[String(mi.name)]
		for part in ["front", "rear", "beacon"]:
			k[part] = k[part].map(func(p): return Vector3(p[0], p[1], p[2]))
		var many := _many(mi.mesh, MANY, clay, box)
		k.mm = many.multimesh
		shades.append(Shade.twin(many))
		shades[-1].visibility_range_end = 2000.0
		kinds[String(mi.name)] = k
	model.free()
	var glow := ShaderMaterial.new()
	glow.shader = LIGHT
	glow.render_priority = MountainHighway.PRIORITY + 1   # or the clay behind a light is drawn over it
	glow.set_shader_parameter("color", Color.WHITE)
	glow.set_shader_parameter("size_px", 7.0)
	glow.set_shader_parameter("halo_m", 3.6)
	glow.set_shader_parameter("over_m", 10.0)   # the far lane's lamps are 7 m behind the rail, and the town looks up at them
	lamps_node = _many(QuadMesh.new(), 160, glow, box, true)
	lamps = lamps_node.multimesh
	fill()
	_process(0.0)


func _many(mesh: Mesh, most: int, mat: Material, box: AABB, colours := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colours
	mm.mesh = mesh
	mm.instance_count = most
	mm.visible_instance_count = 0
	mm.custom_aabb = box
	var n := MultiMeshInstance3D.new()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed on drawn frames (_process)
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 2000.0   # set, so no size rule (mountain_road.gd _draw_distances) can hide it
	add_child(n)
	return n


## About how many are on the road at this hour, in this weather.
static func busy() -> float:
	var h := NightClock.sky_hour()
	var n := 12.0 if h < 16.0 else 18.0 if h < 22.0 else 7.0 if h < 25.0 else 1.5
	var event = GameState.n.get("event", "")
	return 1.0 if event == "blizzard" else n * 0.5 if event == "fog" else n


## The whole road as it would be at this hour (nobody is looking yet).
func fill() -> void:
	for l in 2:
		lanes[l].clear()
		wait[l] = rng.randf() * 60.0
		var at := to - from - rng.randf() * 2.0 * (to - from) / busy()
		while at > 0.0:
			var c := _pick(l)
			if c.is_empty():
				break
			c.u = at
			lanes[l].append(c)
			at -= _gap(l)


## The next one's kind; {} when none is to come in this lane.
func _pick(l: int) -> Dictionary:
	var kind := "Plow"
	if GameState.n.get("event", "") == "blizzard":
		if l == 1:
			return {}   # one plow, one way
	else:
		var late := 1 if NightClock.sky_hour() >= 25.0 else 0
		var sum := 0.0
		for k in OFTEN:
			sum += OFTEN[k][late]
		var x := rng.randf() * sum
		for k in OFTEN:
			x -= OFTEN[k][late]
			if x <= 0.0:
				kind = k
				break
	return {"kind": kind, "u": 0.0, "v": SPEED, "half": kinds[kind].half}


## Metres from one to the next, middle to middle: loose groups with room between them, as many on the road as busy() says.
func _gap(l: int) -> float:
	var mean := (to - from) / busy() * 2.0
	if busy() < 2.0:   # nobody to follow at 3 AM or in a snowstorm
		return mean * rng.randf_range(0.6, 1.4)
	var near := minf(32.0, mean)
	if rng.randf() < 0.5:
		return near * rng.randf_range(0.8, 1.2)
	return (2.0 * mean - near) * rng.randf_range(0.7, 1.3)


var _owed := 0.0
var _afar := false   ## nobody near enough to see the difference: every other frame will do


func _process(dt: float) -> void:
	_owed += dt
	if _afar and not Paced.spare:
		return
	dt = _owed
	_owed = 0.0
	keeper = _keeper_at()
	tick(dt)
	_place()


func tick(dt: float) -> void:
	_t += dt
	var whole := to - from
	for l in 2:
		var lane: Array = lanes[l]
		var stop := INF   # how far the front bumper may come
		var on := Vector2.INF   # the keeper, along this lane's way
		if keeper != Vector2.INF and absf(keeper.y - (LANE if l == 0 else -LANE)) < 2.4:
			on.x = keeper.x - from if l == 0 else to - keeper.x
		for c in lane:
			var room := stop
			if on.x < INF and on.x > c.u - c.half:   # ahead of it, or beside it: it waits
				room = minf(room, on.x - 3.0)
			var left := maxf(0.0, room - c.u - c.half)
			c.v = minf(minf(SPEED, c.v + 3.0 * dt), sqrt(2.0 * BRAKE * left))
			c.u += minf(c.v * dt, left)
			stop = c.u - c.half - GAP
		while not lane.is_empty() and lane[0].u >= whole:
			lane.pop_front()
		wait[l] -= SPEED * dt
		if wait[l] <= 0.0:
			var c := _pick(l)
			if c.is_empty():
				wait[l] = 60.0
			elif lane.is_empty() or lane[-1].u - lane[-1].half - GAP > c.half:   # not into a queue that reaches the tunnel
				lane.append(c)
				wait[l] = _gap(l)


## Where one stands, in this node's space.
func transform_of(l: int, c: Dictionary) -> Transform3D:
	var d := 1.0 if l == 0 else -1.0
	var s: float = from + c.u if l == 0 else to - c.u
	var a := point(s + d * c.half * 0.6)
	var b := point(s - d * c.half * 0.6)
	var x := (a - b).normalized()
	var z := x.cross(Vector3.UP).normalized()   # its right
	return Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + z * LANE)


func point(s: float) -> Vector3:
	var i := clampi(line_s.bsearch(s), 1, line.size() - 1)
	return line[i - 1].lerp(line[i], clampf((s - line_s[i - 1]) / (line_s[i] - line_s[i - 1]), 0.0, 1.0))


## Lights on: after dark, and by day in fog and snowstorms.
static func lights_on() -> float:
	var dark := smoothstep(0.02, -0.12, NightSky.sun_direction(NightClock.sky_hour()).y)
	return maxf(dark, 0.7 if GameState.n.get("event", "") in ["fog", "blizzard"] else 0.0)


func _place() -> void:
	var on := lights_on()
	clay.set_shader_parameter("lamplight", on * WINDOWS)
	var cam := get_viewport().get_camera_3d()
	var eye := to_local(cam.global_position) if cam else Vector3.ZERO
	_afar = not lanes.any(func(l): return l.any(func(c): return point(from + c.u if is_same(l, lanes[0]) else to - c.u).distance_to(eye) < 150.0))
	for shade in shades:
		shade.visible = not _afar
	var count := {}
	var n := 0
	for l in 2:
		for c in lanes[l]:
			var k: Dictionary = kinds[c.kind]
			var i: int = count.get(c.kind, 0)
			if i >= MANY:
				continue
			var xf := transform_of(l, c)
			k.mm.set_instance_transform(i, xf)
			count[c.kind] = i + 1
			var facing := xf.basis.x.dot((eye - xf.origin).normalized())   # 1 coming at you, -1 going away
			if on > 0.01:
				for s in [["front", WHITE, smoothstep(-0.35, 0.05, facing) * 2.4], ["rear", RED, smoothstep(0.35, -0.05, facing) * 1.8], ["beacon", AMBER, 3.0 * pow(maxf(cos(_t * 5.0), 0.0), 3.0)]]:
					if s[2] <= 0.01:
						continue
					for p: Vector3 in k[s[0]]:
						var at: float = c.u + p.x
						var out := smoothstep(-1.0, 1.0, minf(at, to - from - at) - IN)   # none through the stone of a tunnel
						if out > 0.01 and n < lamps.instance_count:
							lamps.set_instance_transform(n, Transform3D(Basis(), xf * p))
							lamps.set_instance_color(n, s[1] * (s[2] * on * out))
							n += 1
	for k in kinds:
		kinds[k].mm.visible_instance_count = count.get(k, 0)
	lamps.visible_instance_count = n


## Where the keeper stands on the road, if they climbed up to it.
func _keeper_at() -> Vector2:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return Vector2.INF
	var at := to_local(p.global_position)
	if at.y < 70.0:   # nearly always: the road is 78 m up
		return Vector2.INF
	for i in range(1, line.size()):
		var a := line[i - 1]
		if absf(at.x - a.x) + absf(at.z - a.z) > 12.0 or absf(at.y - a.y) > 3.0:
			continue
		var x := (line[i] - a).normalized()
		var along := (at - a).dot(x)
		if along >= 0.0 and along <= 2.2:
			return Vector2(line_s[i - 1] + along, (at - a).dot(x.cross(Vector3.UP).normalized()))
	return Vector2.INF
