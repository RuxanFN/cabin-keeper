class_name ValleyTrain
extends Node3D
## The valley train (2.0, mountain_road.gd adds one beside PeakLife; docs/superpowers/specs/2026-12-24-valley-train-design.md):
## a steam train that crosses the valley at set hours. The line is data/valley_track.json, which the viaduct is built from too;
## it is in the zone's own space, as this node is, and so is the bridge (valley_viaduct.glb, always there). Two clay models: the engine with its wheels and rods, a carriage's axle and
## the last one's tail (valley_train.glb, blender/build_train.py), and the carriage, inside and all, five times over (clay_coach.glb, build_coach.py). Front -Z, y 0 the rail top. Dev: `-- --train <seconds>` holds a crossing that far in;
## `-- --road --hour 22 --train-shots <dir>` takes pictures of the bridge.

signal whistled(late: bool)   ## as it comes out of the first mouth

const MODEL := preload("res://assets/models/valley_train.glb")
const COACH := preload("res://assets/models/clay_coach.glb")
const COACHES := 5
const FIRST := 9.30                         ## m from the engine's middle to the first carriage's, and from one to the next
const PITCH := 8.95
const AXLES := [-3.25, -2.25, 2.25, 3.25]   ## under a carriage
const DRIVER := "res://assets/models/riders/driver.scn"   ## at the open cab window (tools/bake_riders.gd)
const DRIVER_AT := Vector3(0.83, 2.19, 3.08)   ## forward on the engine's right-hand seat, the face in the open window
const VIADUCT := preload("res://assets/models/valley_viaduct.glb")   ## the bridge and both tunnel mouths (build_viaduct.py)
const NEAR := 190.0                         ## m: closer than this a stretch of the bridge shows its raised stones, farther its flat ones
const STONE := preload("res://assets/models/town_hardware_HwStoneTexAlbedo.webp")   ## the town buildings' stone, on the bridge's blocks
const STONE_N := preload("res://assets/models/town_hardware_HwStoneTexNormal.webp")
const TRACK := "res://data/valley_track.json"
const CLAY := preload("res://shaders/clay_vista.gdshader")
const GLOW := preload("res://shaders/village_glow.gdshader")
const LIGHT := preload("res://shaders/far_light.gdshader")
const BULB := preload("res://shaders/glass_bulb.gdshader")
const PRIORITY := -2                        ## mountain_road.VISTA_PRIORITY: after the night fog's quad
const SLOTS := [8.0, 13.0, 16.0, 22.0, 25.0]   ## sky hours
const SPEED := 10.0                         ## m/s
const ROD_R := 0.27                         ## the crank pins' circle
const STACK := Vector3(0, 4.25, -2.3)       ## the top of the chimney, in the engine's space
const SMOKE := [Color(0.37, 0.355, 0.37, 0.95), Color(0.86, 0.87, 0.92, 0.8)]   ## by day coal grey, or it is white on the white mountains; by night pale
const WHISTLE := [120.0, 0.7]               ## m within which it is at its full level, and that level; past it, quieter with the distance
const ROLL := [30.0, 0.8]
const LAMPLIGHT := 1.5                      ## the string lights' glow on the bridge's stone by night
const GLOWS := {"CoachWindow": [0.4, 1.3], "CoachLamp": [0.55, 2.0], "TrainFire": [0.7, 1.6], "TrainLamp": [0.55, 2.6], "TrainTail": [0.55, 2.6], "ViaductLamp": [0.4, 2.2], "ViaductBulb": [0.0, 1.0]}   ## level by day, by night
const CLEAR := 320.0                       ## m without haze, as fog.gdshader leaves the ground and the trees round the bridge: hazed any nearer, it went pale and see-through among them

var track := PackedVector3Array()
var track_s := PackedFloat32Array()         ## distance along it
var bounds := AABB()                        ## round the whole line, with room for someone on it
var mouths := Vector2.ZERO                  ## the two tunnel mouths, as distances along it
var cars: Array = []                        ## {node, z (place in the train), half, wheels: [node, rest basis, at, radius]}
var rods: Array = []                        ## [node, rest position]
var steam: ChimneySmoke
var lamp: MeshInstance3D                    ## the headlamp's glow, seen from far off
var bridge_lights: MultiMeshInstance3D      ## the bridge's string lights and the mouths' lanterns, seen from far off
var whistle: AudioStreamPlayer3D
var roll: AudioStreamPlayer3D               ## engine and wheels, a loop
var running := false
var show_only := false                      ## the loading screen's (loading_train.gd): no bridge, hours, haze or sound; it is moved from there
var dir := 1                                ## 1 along the track's points, -1 back
var u := 0.0                                ## m the train's front is along its way
var u_end := 0.0
var front := 0.0                            ## the train's foremost z in the model
var length := 0.0
var _last_h := -1.0                         ## < 0: only note the hour
var _late := false
var _whistle := false
var _hold_at := -1.0                        ## --train
var _glows := {}                            ## material name -> ShaderMaterial
var _clays := {}                            ## source material -> ShaderMaterial
var _glass: StandardMaterial3D              ## every window: see-through, with the lamplight in it by night
var clear := false                          ## its windows stay clear at night: somebody looks in from close by (arrival.gd)
var _coach_mats: Array = []                 ## [mesh, surface, material]: the carriages' on clay_vista
var _near := false


func _init() -> void:
	name = "ValleyTrain"


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACK))
	mouths = Vector2(data.mouths[0], data.mouths[1])
	for p in data.pts:
		var v := Vector3(p[0], p[1], p[2])
		track_s.append(0.0 if track.is_empty() else track_s[-1] + track[-1].distance_to(v))
		track.append(v)
		bounds = AABB(v, Vector3.ZERO) if track.size() == 1 else bounds.expand(v)
	bounds = bounds.grow(4.0)
	if show_only:
		_build()
		set_process(false)
		return
	_build_viaduct()
	_build()
	_stop()
	var args := OS.get_cmdline_user_args()
	var i := args.find("--train")
	if i >= 0 and i + 1 < args.size():
		_hold_at = float(args[i + 1])
		process_mode = Node.PROCESS_MODE_ALWAYS   # the shot runner pauses the tree
		start(false)
		u = minf(u + _hold_at * SPEED, u_end)
		_place()
	i = args.find("--train-shots")
	if i >= 0:
		_shots.call_deferred(args[i + 1])


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var mid := lerpf(mouths.x, mouths.y, 0.4)
	var side := func(s: float, out: float, up: float) -> Vector3:   # `out` m off the line, toward the inn
		return to_global(point(s) + (point(s + 2.0) - point(s - 2.0)).cross(Vector3.UP).normalized() * out + Vector3.UP * up)
	var foot := func(s: float, out: float) -> Vector3:   # the keeper's eyes on the ground beside it
		var at: Vector3 = side.call(s, out, -2.0)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 80.0))
		return (hit.position if hit else at + Vector3.DOWN * 25.0) + Vector3.UP * 1.7
	var bench := (get_parent().find_children("PropAt_bench*", "Node3D", true, false)[0] as Node3D).global_position
	var shots: Node = load("res://tools/shots.gd").new()
	shots.dir = dir
	shots.shots = [
		["bridge_yard.png", Vector3(9, 1.7, -4), side.call(mid, 0.0, -5.0), 8.0],
		["bridge_lookout.png", bench + Vector3.UP * 1.7, side.call(mid, 0.0, -5.0), 10.0],
		["bridge_side.png", side.call(mid, 90.0, -8.0), side.call(mid, 0.0, -8.0), 12.0],
		["bridge_back.png", side.call(mid, -60.0, -14.0), side.call(mid + 20.0, 0.0, -8.0), 14.0],
		["bridge_string.png", side.call(mid, 8.0, -2.5), side.call(mid + 7.0, 2.7, -1.6), 16.0],
		["bridge_bulb.png", side.call(mid + 2.5, 5.6, -2.2), side.call(mid + 4.0, 3.2, -2.1), 17.0],
		["bridge_mouth_n.png", side.call(mouths.x + 70.0, 25.0, -4.0), side.call(mouths.x + 12.0, 0.0, -4.0), 18.0],
		["bridge_mouth_e.png", side.call(mouths.y - 70.0, 25.0, -2.0), side.call(mouths.y - 12.0, 0.0, -4.0), 20.0],
		["bridge_foot.png", foot.call(mid, 24.0), foot.call(mid + 14.0, 4.0), 21.0],
		["bridge_foot_back.png", foot.call(mid, -26.0), foot.call(mid + 14.0, -6.0), 22.0],
		["bridge_under.png", foot.call(mid - 20.0, 12.0), foot.call(mid + 12.0, -6.0), 23.0],
		["bridge_deck.png", side.call(mid, 3.2, 1.9), side.call(mid + 14.0, -0.5, 0.2), 24.0],
	]
	add_child(shots)


## Stands all the time: ViaductN* close by, ViaductF* from afar, ViaductCol to walk into.
func _build_viaduct() -> void:
	var v := VIADUCT.instantiate()
	v.name = "Viaduct"
	add_child(v)
	var at := PackedVector3Array()
	for mi: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		if mi.name == &"ViaductCol":
			mi.create_trimesh_collision()
			mi.mesh = null
			continue
		if mi.name == &"LampAt":   # a speck of a triangle at each light
			at = mi.mesh.get_faces()
			mi.mesh = null
			continue
		_dress(mi)
		if String(mi.name).begins_with("ViaductN"):
			mi.visibility_range_end = NEAR
		else:
			mi.visibility_range_begin = NEAR
			Shade.twin(mi).visibility_range_end = 2000.0   # the far stones' shadow at any distance: a fifth of the near ones' triangles
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = at.size() / 3
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), (at[i * 3] + at[i * 3 + 1] + at[i * 3 + 2]) / 3.0))
	var m := _mat(LIGHT)
	m.set_shader_parameter("color", Color(1.0, 0.7, 0.32))
	m.set_shader_parameter("size_px", 3.5)
	m.set_shader_parameter("halo_m", 1.6)
	bridge_lights = MultiMeshInstance3D.new()
	bridge_lights.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
	bridge_lights.multimesh = mm
	bridge_lights.material_override = m
	bridge_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bridge_lights.visibility_range_end = 2000.0
	v.add_child(bridge_lights)


func _build() -> void:
	var back := -INF
	front = INF
	var vehicles := _vehicles()
	for v: Node3D in vehicles:
		var box := AABB()
		var wheels := []
		for n: Node3D in v.find_children("*", "Node3D", true, false):
			var xf := n.transform
			var p := n.get_parent() as Node3D
			while p != v:
				xf = p.transform * xf
				p = p.get_parent() as Node3D
			if String(n.name).begins_with("Driver") or n.name == &"PilotWheels" or String(n.name).contains("Axle"):
				wheels.append([n, n.basis, xf.origin, xf.origin.y])
			elif String(n.name).begins_with("SideRod"):
				rods.append([n, n.position])
			var mi := n as MeshInstance3D
			if mi:
				var b := xf * mi.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
				_dress(mi)
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:   # not the glass
					Shade.twin(mi).visibility_range_end = 2000.0
		cars.append({"node": v, "z": v.position.z, "half": box.size.z * 0.5, "wheels": wheels})
		front = minf(front, v.position.z + box.position.z)
		back = maxf(back, v.position.z + box.end.z)
	length = back - front
	var d := (load(DRIVER) as PackedScene).instantiate() as Node3D
	d.position = DRIVER_AT
	d.rotation.y = PI
	d.scale = Vector3.ONE * 0.8   # as in the cars, or the cap is in the roof
	cars[0].node.add_child(d)
	steam = ChimneySmoke.make_puffs(7.5, 14.0, 1.8, 3.1, 0.8)   # one every 0.7 m at speed: a trail, not beads; big, to show from 230 m
	steam.windy = true
	steam.visibility_aabb = AABB(Vector3.ONE * -900.0, Vector3.ONE * 1800.0)   # the keeper is always inside: out of view it stops, and you would turn to a train with no trail
	add_child(steam)
	_build_lamp(cars[0].node)
	whistle = _player("train_whistle_0")
	roll = _player("train_roll_0")
	var loop := roll.stream.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	roll.stream = loop


## The engine and the carriages behind it, each with its own wheels.
func _vehicles() -> Array[Node3D]:
	var model := MODEL.instantiate() as Node3D
	model.name = "Engine"
	add_child(model)
	var kit := {}
	for n in ["CoachAxle", "CoachTail", "TrainTail"]:
		kit[n] = model.get_node(n)
		model.remove_child(kit[n])
	var out: Array[Node3D] = [model]
	for k in COACHES:
		var v := COACH.instantiate() as Node3D
		v.name = "Coach%d" % k
		v.position.z = FIRST + PITCH * k
		add_child(v)
		for i in AXLES.size():
			var a: Node3D = kit.CoachAxle.duplicate()
			a.name = "Axle%d" % i
			a.position.z = AXLES[i]
			v.add_child(a)
		if k == COACHES - 1:
			v.add_child(kit.CoachTail)
			v.add_child(kit.TrainTail)
		out.append(v)
	kit.CoachAxle.free()
	return out


## The carriages as the clay of a room close by, for a look inside; else on clay_vista, which the valley's haze and the engine are drawn with.
func close_up(on: bool) -> void:
	if on == _near:
		return
	_near = on
	for x in _coach_mats:
		x[0].set_surface_override_material(x[1], null if on else x[2])


## The lights on village_glow, the windows' glass, anything painted on clay_vista; plain materials stay as they are until the model is baked.
func _dress(mi: MeshInstance3D) -> void:
	mi.visibility_range_end = 2000.0   # set, so no size rule (mountain_road.gd _draw_distances) can hide a wheel from across the valley
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if src == null:
			continue
		var m: ShaderMaterial
		var key := src.resource_name
		if key == "ClearGlass":
			if _glass == null:
				_glass = StandardMaterial3D.new()
				_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_glass.roughness = 0.05
				_glass.emission_enabled = true
				_glass.emission = Color(1.0, 0.62, 0.26)
				_glass.render_priority = PRIORITY + 1
			mi.set_surface_override_material(i, _glass)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if GLOWS.has(key):
			m = _glows.get(key)
			if m == null:
				m = _mat(BULB if key == "ViaductBulb" else GLOW)
				if m.shader == GLOW:
					m.set_shader_parameter("tint", src.emission if src.emission_enabled else src.albedo_color)
				_glows[key] = m
		elif src.albedo_texture:
			m = _clays.get(src)
			if m == null:
				m = _mat(CLAY)
				m.set_shader_parameter("albedo_tex", src.albedo_texture)
				m.set_shader_parameter("normal_tex", src.normal_texture)
				m.set_shader_parameter("rough", src.roughness)
				if key == "Viaduct":
					m.set_shader_parameter("stone", 1.0)
					m.set_shader_parameter("stone_tex", STONE)
					m.set_shader_parameter("stone_n", STONE_N)
				_clays[src] = m
		if m:
			mi.set_surface_override_material(i, m)
			if String(mi.name).contains("Coach") and mi.name != &"CoachTail":
				_coach_mats.append([mi, i, m])


func _mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = PRIORITY + 1 if shader in [LIGHT, BULB] else PRIORITY   # or the stone behind a light is drawn over it
	return m


## A far light at the foremost TrainLamp on the engine: the lamp itself is under a pixel from the inn.
func _build_lamp(engine: Node3D) -> void:
	var at := Vector3(0, 0, INF)
	for mi: MeshInstance3D in engine.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and src.resource_name == "TrainLamp":
				for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var p := mi.transform * v
					if p.z < at.z:
						at = Vector3(0, p.y, p.z)
	if at.z == INF:
		return
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := _mat(LIGHT)
	m.set_shader_parameter("color", Color(1.0, 0.72, 0.38))
	m.set_shader_parameter("size_px", 5.0)
	lamp = MeshInstance3D.new()
	lamp.mesh = q
	lamp.material_override = m
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visibility_range_end = 2000.0
	lamp.extra_cull_margin = 5.0
	lamp.position = at + Vector3(0, 0, -0.1)
	engine.add_child(lamp)


## Where `u` has it, lit for the night (loading_train.gd).
func show_at() -> void:
	_light()
	_place()


## A crossing, from wholly inside one mountain; `dir` is set by the caller's turn (it alternates, _stop).
func start(late: bool) -> void:
	var total := track_s[-1]
	var entry := mouths.x if dir > 0 else total - mouths.y
	u = entry - 1.0
	u_end = (mouths.y if dir > 0 else total - mouths.x) + length + 1.0
	running = true
	_late = late
	_whistle = true
	for c in cars:
		c.node.visible = true
	steam.visible = true
	_place()
	steam.restart()


func _stop() -> void:
	roll.stop()
	if running:
		dir = -dir   # it turns round out of sight
	running = false
	for c in cars:
		c.node.visible = false
	steam.visible = false
	steam.emitting = false


func _process(dt: float) -> void:
	tick(dt)


func tick(dt: float) -> void:
	_light()
	if _hold_at >= 0.0:
		_place()   # the hour may be changed under it: the lights follow
		return
	if NightClock.hold >= 0.0:   # sleeping or opening sweeps the sky: no train, and one out there is gone
		_last_h = -1.0
		whistle.stop()
		if running:
			_stop()
		return
	var h := NightClock.sky_hour()
	var last := _last_h
	_last_h = h
	if not running:
		if last < 0.0 or h <= last or h - last > 0.25 or GameState.n.get("event", "") == "blizzard":
			return
		for s: float in SLOTS:
			if last < s and h >= s and _keeper_at() < 0.0:
				start(s == 25.0)
		return
	var to := u + SPEED * dt
	var keeper := _keeper_at()
	if keeper > u - 1.0:   # on the line ahead: stop short
		to = minf(to, maxf(u, keeper - 3.0))
	u = minf(to, u_end)
	_place()
	if _whistle and u >= (mouths.x if dir > 0 else track_s[-1] - mouths.y):
		_whistle = false
		whistle.play()
		roll.play()
		whistled.emit(_late)
	_sound()
	if u >= u_end:
		_stop()


## Placed sounds elsewhere fall silent past 40 m (audio.gd): these must carry across the valley, so the level is set here.
func _player(sound: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sfx/baked/%s.wav" % sound)
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.bus = "SFX"
	p.volume_db = -80.0
	add_child(p)
	return p


## The whistle at the engine, the rolling at the vehicle nearest the keeper, as loud as the train is out of the tunnels.
func _sound() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ear := to_local(cam.global_position)
	var near: Vector3 = cars[0].node.position
	for c in cars:
		if ear.distance_squared_to(c.node.position) < ear.distance_squared_to(near):
			near = c.node.position
	roll.position = near
	whistle.position = cars[0].node.position
	var entry := mouths.x if dir > 0 else track_s[-1] - mouths.y
	var out := clampf((minf(u, entry + mouths.y - mouths.x) - maxf(u - length, entry)) / length, 0.0, 1.0)
	for x in [[whistle, WHISTLE, 1.0], [roll, ROLL, out]]:
		var p: AudioStreamPlayer3D = x[0]
		p.volume_db = linear_to_db(maxf(x[1][1] * x[2] * minf(1.0, x[1][0] / ear.distance_to(p.position)), 0.0001))
		p.bus = "Muffled" if Sfx._through_wall(p.global_position) else "SFX"


## Where the keeper stands on the line, in m along the train's way; -1 off it.
func _keeper_at() -> float:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return -1.0
	var at := to_local(p.global_position)
	if not bounds.has_point(at):   # nearly always: spares the walk along the line
		return -1.0
	var near := nearest(at)
	var on := point(near.y)
	if Vector2(at.x - on.x, at.z - on.z).length() > 2.2 or at.y < on.y - 1.5 or at.y > on.y + 3.0:
		return -1.0
	return near.y if dir > 0 else track_s[-1] - near.y


## The track `s` m along.
func point(s: float) -> Vector3:
	var i := clampi(track_s.bsearch(s), 1, track.size() - 1)
	return track[i - 1].lerp(track[i], clampf((s - track_s[i - 1]) / (track_s[i] - track_s[i - 1]), 0.0, 1.0))


## (distance from the track, m along it) for a point.
func nearest(p: Vector3) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in range(1, track.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, track[i - 1], track[i])
		var d := p.distance_to(q)
		if d < best.x:
			best = Vector2(d, track_s[i - 1] + track[i - 1].distance_to(q))
	return best


## Every vehicle on two points of the curve, its wheels and rods turned, its steam and lights as the hour has them.
func _place() -> void:
	var total := track_s[-1]
	var a := 0.0   # the drivers' turn
	for c in cars:
		var mid: float = u - (c.z - front)
		var h: float = c.half * 0.6
		var p := point(mid + h if dir > 0 else total - mid - h)
		var q := point(mid - h if dir > 0 else total - mid + h)
		var v: Node3D = c.node
		v.transform = Transform3D(Basis.looking_at(p - q), (p + q) * 0.5)
		for w in c.wheels:
			w[0].basis = w[1] * Basis(Vector3.RIGHT, fposmod(-u / w[3], TAU))
			if String(w[0].name).begins_with("Driver"):
				a = fposmod(-u / w[3], TAU)
	for r in rods:
		r[0].position = r[1] + Vector3(0, ROD_R * (1.0 - cos(a)), -ROD_R * sin(a))
	var engine: Node3D = cars[0].node
	steam.position = engine.transform * STACK
	var out: float = u - (cars[0].z - front) - STACK.z - (mouths.x if dir > 0 else total - mouths.y)   # the stack, past the mouth
	steam.emitting = out > 0.0 and out < mouths.y - mouths.x
	steam.amount_ratio = lerpf(1.0, 0.65, clampf(out / 80.0, 0.0, 1.0))   # a great burst out of the tunnel


## The lamps and windows by the hour, and the fog's haze: the bridge has them with no train on it too.
func _light() -> void:
	var dark := smoothstep(0.02, -0.12, SkyLook.sun_direction(NightClock.sky_hour()).y)
	Fx.vapor_mat(steam).set_shader_parameter("tint", SMOKE[0].lerp(SMOKE[1], dark))
	for key in _glows:
		_glows[key].set_shader_parameter("level", lerpf(GLOWS[key][0], GLOWS[key][1], dark))
	var lit := 0.0 if clear else dark
	_glass.albedo_color = Color(0.81, 0.89, 0.92).lerp(Color(1.0, 0.62, 0.26), lit)
	_glass.albedo_color.a = lerpf(0.07 if clear else 0.12, 0.42, lit)
	_glass.emission_energy_multiplier = lit * 0.8
	var fog: bool = GameState.n.get("event", "") == "fog"
	for m: ShaderMaterial in _clays.values():   # a dim shape in fog
		m.set_shader_parameter("haze_k", 0.0 if show_only else 0.36 if fog else 0.18)
		m.set_shader_parameter("haze_max", 0.8 if fog else 0.3)   # fair weather's as fog.gdshader's
		m.set_shader_parameter("haze_from", CLEAR)
		m.set_shader_parameter("lamplight", dark * LAMPLIGHT)
	if bridge_lights:
		bridge_lights.visible = dark > 0.01
		(bridge_lights.material_override as ShaderMaterial).set_shader_parameter("energy", dark * 1.3)
	if lamp:
		lamp.visible = dark > 0.01
		(lamp.material_override as ShaderMaterial).set_shader_parameter("energy", dark * 1.6)
