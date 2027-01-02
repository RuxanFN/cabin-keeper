class_name BedClimb
extends Node3D
## Getting into the keeper's bed for the night, through your own eyes (NightFlow._cine_update drives it, on NightFlow's camera): you walk up to the
## bed, turn the covers down, sit on the edge, swing your legs in, draw the covers up over you, and your eyes close.
## Everything is in the bed's own space (metres; yaw and pitch in degrees; the pillows are toward -Z, the room toward -X) on one clock.
## The quilt is the bed's own mesh with shaders/quilt.gdshader on it, only while this runs; `lie` is that shader's sum, for the hands on it.

const REACH := 0.5                               ## s the walk up to the bed takes, at least
const WALK := 2.4                                ## m/s from further off
const EYE := 1.62
const ARM_K := 0.92
const SIT := 2.95                                ## s: you are sitting on it
const COVERED := 5.55                            ## s: the covers are over you
const END := 7.7                                 ## s: your eyes are shut
const CORNER := Vector2(-0.78, -0.46)             ## the quilt's near top corner, laid out flat, where the right hand takes it
const SIDE := Vector2(-0.78, -0.2)               ## and its near edge, turned back beside your knee, where it takes it to draw it up
const FLAT := 0.96                               ## `crease` with nothing folded back
const DOWN := 0.25                               ## and turned down
const WAY := Vector2(-0.5587, -0.8294)           ## these as in shaders/quilt.gdshaderinc
const MID := 0.592
const AREA := Rect2(-1.0, -0.8, 1.6, 1.8)
const CELL := 0.02
const GRID := Vector2i(80, 90)
const UNDER := 0.572                             ## the quilt's underside, lying flat
const FALL := 1.5                                ## how steeply the cloth falls away beside you
const REST := 0.035                              ## m its hem sinks onto you, by its own weight
const R := 0.046
const EDGE := -0.69
const ROUND := 0.047

const AT := [[0.5, Vector3(-1.14, 1.5, -0.1)], [0.95, Vector3(-0.99, 0.97, -0.22)], [1.2, Vector3(-0.97, 0.97, -0.18)], [1.48, Vector3(-0.88, 1.08, -0.06)], [1.74, Vector3(-0.9, 1.2, -0.06)], [2.0, Vector3(-0.99, 1.48, -0.08)],
	[2.35, Vector3(-1.04, 1.5, -0.12)], [2.7, Vector3(-0.84, 1.42, -0.15)], [2.97, Vector3(-0.62, 1.31, -0.16)], [3.15, Vector3(-0.6, 1.345, -0.16)], [3.5, Vector3(-0.6, 1.345, -0.17)],
	[4.0, Vector3(-0.47, 1.3, -0.33)], [4.4, Vector3(-0.39, 1.23, -0.16)], [4.75, Vector3(-0.39, 1.18, -0.1)], [5.45, Vector3(-0.38, 1.24, -0.7)], [6.1, Vector3(-0.38, 1.16, -0.84)], [7.0, Vector3(-0.38, 1.13, -0.86)]]
const LOOK := [[0.5, Vector3(-36, -84, 0)], [0.95, Vector3(-23, -44, 0)], [1.45, Vector3(-25, -72, 0)], [1.85, Vector3(-27, -118, 0)],
	[2.35, Vector3(-16, -196, -2)], [2.75, Vector3(-9, -252, -1)], [2.97, Vector3(-13, -264, 0)], [3.2, Vector3(-7, -266, 0)], [3.5, Vector3(-6, -262, 0)],
	[4.0, Vector3(-4, -212, 3)], [4.3, Vector3(-9, -190, 1)], [4.62, Vector3(-19, -183, 0)], [4.75, Vector3(-20, -183, 0)], [5.45, Vector3(-27, -181, 0)], [6.1, Vector3(-19, -183, 0)], [7.0, Vector3(-13, -186, -2)], [7.7, Vector3(-15, -186, -3)]]
const CREASE := [[0.98, FLAT], [1.72, DOWN], [4.72, DOWN], [5.5, FLAT]]
const LIDS := [[5.95, 0.0], [6.2, 0.62], [6.42, 0.12], [6.7, 0.1], [7.45, 1.0]]

static var _made := {}                           ## the bed's mesh in pieces, worked out once
static var _task := -1

var bed: MeshInstance3D
var t := 0.0
var _shift := 0.0
var _at := []
var _look := []
var _steps := 0
var _whole: Mesh
var _painted: Array                               ## and the materials Decorate has put on it
var _quilt: MeshInstance3D
var _throw: MeshInstance3D
var _flap: MeshInstance3D                         ## the quilt's corner, folded back
var _arms: Array[Node3D] = []
var _you: KeeperBody
var _lids: ShaderMaterial
var _crease := FLAT
var _legs := 0.0
var _body := 0.0
var _pull := 0.0
var _heights := PackedFloat32Array()             ## `_settle`, a cell of the bed each


# ---------------------------------------------------------------- the bed in pieces

## The bed's mesh with its quilt and throw taken out, each as its own, the quilt fine enough to roll over a crease. Off the main thread, at load.
static func prepare(from: MeshInstance3D) -> void:
	if _made.is_empty() and _task < 0:
		var names := range(from.mesh.get_surface_count()).map(func(i): return from.mesh.surface_get_material(i).resource_name)
		_task = WorkerThreadPool.add_task(_cut.bind(from.mesh, names))


static func _cut(mesh: Mesh, names: Array) -> void:
	var rest := ArrayMesh.new()
	var kept := []   # which surface of the bed's own each of the rest is
	for i in names.size():
		var arr := mesh.surface_get_arrays(i)
		if names[i] == "Paint":   # the quilt
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _fine(_fine(arr)))
			_made["quilt"] = [m, i]
		elif names[i] == "Throw":
			for n in 6:
				arr = _fine(arr)
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_made["throw"] = [m, i]
		else:
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			kept.append(i)
	_made["rest"] = [rest, kept]
	_made["flap"] = [_flap_mesh((_made.quilt[0] as Mesh).get_aabb()), 0]


## The part of the quilt that is ever folded back, laid out flat: its lining (y -1) and its other side (1), from its near top corner.
static func _flap_mesh(quilt: AABB) -> ArrayMesh:
	var from := Vector2(EDGE - ROUND * PI / 2.0 - (MID - ROUND - quilt.position.y), quilt.position.z)
	var to := Vector2((DOWN + from.y * -WAY.y) / WAY.x, (DOWN - from.x * WAY.x) / WAY.y) + Vector2(0.05, 0.05)
	var n := Vector2i(((to - from) / 0.02).ceil())
	var vs := PackedVector3Array()
	var ix := PackedInt32Array()
	for y in [-1.0, 1.0]:
		var first := vs.size()
		for z in n.y + 1:
			for x in n.x + 1:
				vs.append(Vector3(from.x + 0.02 * x, y, from.y + 0.02 * z))
		for z in n.y:
			for x in n.x:
				var a := first + z * (n.x + 1) + x
				var b := a + n.x + 1
				ix.append_array([a, b, a + 1, a + 1, b, b + 1] if y < 0.0 else [a, a + 1, b, a + 1, b + 1, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Every edge longer than 3 cm split in two.
static func _fine(arr: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ts: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var mids := {}
	var out := PackedInt32Array()
	for f in range(0, ix.size(), 3):
		var c := [ix[f], ix[f + 1], ix[f + 2]]
		var m := [-1, -1, -1]   # the middle of the edge from corner j to the next
		for j in 3:
			var a: int = c[j]
			var b: int = c[(j + 1) % 3]
			if vs[a].distance_squared_to(vs[b]) < 0.0009:
				continue
			var k := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(k):
				mids[k] = vs.size()
				vs.append((vs[a] + vs[b]) * 0.5)
				ns.append((ns[a] + ns[b]).normalized())
				uv.append((uv[a] + uv[b]) * 0.5)
				for q in 3:
					ts.append((ts[a * 4 + q] + ts[b * 4 + q]) * 0.5)
				ts.append(ts[a * 4 + 3])
			m[j] = mids[k]
		var ring := []
		for j in 3:
			ring.append(c[j])
			if m[j] >= 0:
				ring.append(m[j])
		if ring.size() == 6:
			out.append_array([c[0], m[0], m[2], m[0], c[1], m[1], m[2], m[1], c[2], m[0], m[1], m[2]])
		else:   # a fan from a middle, so no sliver has all its corners on one edge
			var s := 0
			for j in ring.size():
				if ring[j] not in c:
					s = j
					break
			for j in range(1, ring.size() - 1):
				out.append_array([ring[s], ring[(s + j) % ring.size()], ring[(s + j + 1) % ring.size()]])
	var got := []
	got.resize(Mesh.ARRAY_MAX)
	got[Mesh.ARRAY_VERTEX] = vs
	got[Mesh.ARRAY_NORMAL] = ns
	got[Mesh.ARRAY_TANGENT] = ts
	got[Mesh.ARRAY_TEX_UV] = uv
	got[Mesh.ARRAY_INDEX] = out
	return got


# ---------------------------------------------------------------- the start and the end

func start(of: MeshInstance3D, who: Node3D, eye: Transform3D) -> void:
	bed = of
	bed.add_child(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed every frame
	prepare(bed)
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_take_apart()
	for i in 2:
		var a: Node3D = who.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": 0.012}, i == 0) if who and who.hands else null
		if a:
			add_child(a)
			FpArm.make(a)
			a.visible = false
			_arms.append(a)
	_make_you(who)
	_settle()
	_you.visible = false
	var l := CanvasLayer.new()
	l.layer = 49
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids = ShaderMaterial.new()
	_lids.shader = preload("res://shaders/eyelids.gdshader")
	r.material = _lids
	l.add_child(r)
	add_child(l)
	var from := bed.global_transform.affine_inverse() * eye
	var side: Vector3 = AT[0][1]
	_at = [[0.0, from.origin]]
	_look = [[0.0, Keyed.angles(from.basis.orthonormalized(), -92.0)]]
	var way := Vector2(from.origin.x - side.x, from.origin.z - side.z).length()
	if from.origin.z > 0.95 and from.origin.x > -1.1:   # round the foot of the bed, not over it
		var turn := Vector3(-1.2, EYE, 1.25)
		var first := Vector2(from.origin.x - turn.x, from.origin.z - turn.z).length()
		way = first + Vector2(turn.x - side.x, turn.z - side.z).length()
		_shift = maxf(0.0, way / WALK - REACH)
		_at.append([(_shift + REACH) * first / way, turn])
	_shift = maxf(0.0, way / WALK - REACH)
	for k in AT:
		_at.append([float(k[0]) + _shift, k[1]])
	for k in LOOK:
		_look.append([float(k[0]) + _shift, k[1]])


func _take_apart() -> void:
	_whole = bed.mesh
	_painted = range(_whole.get_surface_count()).map(func(i): return bed.get_surface_override_material(i))
	var own := range(_whole.get_surface_count()).map(func(i): return bed.get_active_material(i))
	bed.mesh = _made.rest[0]
	for i in _made.rest[1].size():
		var mat: Material = own[_made.rest[1][i]]
		bed.set_surface_override_material(i, _cloth(mat, "clean") if _whole.surface_get_material(_made.rest[1][i]).resource_name == "Linen" else mat)
	get_tree().call_group("static_batch", "look_all")   # the bed is drawn merged with its frame: back to its own meshes now, not in a moment
	_quilt = _piece("quilt", own)
	_throw = _piece("throw", own)
	_flap = MeshInstance3D.new()
	_flap.mesh = _made.flap[0]
	_flap.layers = bed.layers
	_flap.cast_shadow = bed.cast_shadow
	_flap.custom_aabb = AABB(Vector3(-1.2, 0.0, -1.0), Vector3(2.0, 1.6, 2.2))
	var s := ShaderMaterial.new()
	s.shader = preload("res://shaders/quilt_flap.gdshader")
	var box := _flap.mesh.get_aabb()
	s.set_shader_parameter("from", Vector2(box.position.x, box.position.z))
	_flap.material_override = s
	add_child(_flap)


func _piece(key: String, own: Array) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _made[key][0]
	m.layers = bed.layers
	m.cast_shadow = bed.cast_shadow
	m.material_override = _cloth(own[_made[key][1]], "folds" if key == "quilt" else "")
	m.custom_aabb = m.mesh.get_aabb().grow(0.35)
	add_child(m)
	return m


func _cloth(of: Material, which: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = preload("res://shaders/quilt.gdshader")
	if of is ShaderMaterial:   # a bought fabric (Decor, decor.gdshader)
		var to := {"tone": "albedo_tex", "relief": "normal_tex", "albedo": "albedo_col"}
		for k in ["tone", "relief", "albedo", "rough", "pat", "amt", "sec", "origin"]:
			s.set_shader_parameter(to.get(k, k), of.get_shader_parameter(k))
	else:
		var mat := of as BaseMaterial3D
		s.set_shader_parameter("albedo_tex", mat.albedo_texture)
		s.set_shader_parameter("normal_tex", mat.normal_texture)
		s.set_shader_parameter("normal_depth", mat.normal_scale)
		s.set_shader_parameter("albedo_col", mat.albedo_color)
		s.set_shader_parameter("rough", mat.roughness)
	s.set_shader_parameter("folds", which == "folds")
	s.set_shader_parameter("clean", which == "clean")
	s.set_shader_parameter("least", 0.62 if which == "" else 0.0)
	return s


## Your own body in bed, for your eyes: the coat and the legs.
func _make_you(who: Node3D) -> void:
	_you = KeeperBody.new(who)
	add_child(_you)
	_you.bare()
	_you._legs.set_surface_override_material(1, _none())   # not the scarf: it is up against your eyes here
	_you._eyes = true
	_you.person.skin.posed = true
	_you.visible = false
	for m: MeshInstance3D in _you.person.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _none() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.albedo_color.a = 0.0
	return m


## Everything back as it was (NightFlow, once it is dark; or a night cut short).
func stop() -> void:
	if is_instance_valid(bed) and _whole:
		bed.mesh = _whole
		for i in _painted.size():
			bed.set_surface_override_material(i, _painted[i])
	queue_free()


# ---------------------------------------------------------------- every frame

## Moves on by `dt` and puts `cam` where your eyes are; true once they are shut.
func step(dt: float, cam: Camera3D) -> bool:
	var was := t - _shift
	t += dt
	var s := t - _shift
	_show(s, cam)
	_beats(was, s)
	return s >= END


const SEAT := 2.97                                ## s: sitting on the edge, facing the room
const STAND := 0.9                               ## s to get up from there
var _up := 0.0

## The same moves backward, on `cam`: your eyes open, the covers go back, your legs swing out and you stand up. True once you stand.
func rise(dt: float, cam: Camera3D) -> bool:
	if t > SEAT:
		var was := t
		t = maxf(SEAT, t - dt * lerpf(1.35, 0.8, smoothstep(5.9, 7.4, t)))   # slowly while your eyes open
		_show(t, cam)
		for b in [[5.5, "quilt", 0.34], [4.3, "bed_turn", 0.22], [3.3, "mattress", 0.2]]:
			if was >= b[0] and t < b[0]:
				Sfx.play(b[1], null, b[2])
		return false
	if _up == 0.0:
		Sfx.play("mattress", null, 0.2)
	_up = minf(1.0, _up + dt / STAND)
	cam.global_transform = (bed.global_transform * Keyed.pose(Keyed.at(AT, SEAT), Keyed.at(LOOK, SEAT))).orthonormalized().interpolate_with(up(), smoothstep(0.0, 1.0, _up))
	return _up >= 1.0


## Your eyes once you stand beside the bed, level, looking into the room.
func up() -> Transform3D:
	return (bed.global_transform * Keyed.pose(Vector3(AT[0][1].x, EYE, AT[0][1].z), Vector3(-3, -270, 0))).orthonormalized()


## Everything as it is `s` seconds into getting in, and `cam` where your eyes are.
func _show(s: float, cam: Camera3D) -> void:
	var breath := sin(maxf(0.0, s - COVERED) * 2.1) * 0.004
	cam.global_transform = (bed.global_transform * Keyed.pose(Keyed.at(_at, t) + Vector3(0, breath, 0), Keyed.at(_look, t))).orthonormalized()
	_crease = Keyed.at(CREASE, s)
	_legs = smoothstep(3.7, 4.2, s)
	_body = smoothstep(4.4, 4.75, s) + breath * 3.0
	_pull = 0.07 * smoothstep(5.75, 6.15, s)
	for m in [_quilt, _throw, _flap]:
		var q := m.material_override as ShaderMaterial
		q.set_shader_parameter("crease", _crease)
		q.set_shader_parameter("legs", _legs)
		q.set_shader_parameter("body", _body)
		q.set_shader_parameter("pull", _pull)
	_lids.set_shader_parameter("shut", Keyed.at(LIDS, s))
	_pose_you(s)
	_hands(s, cam)


static func _passed(at: float, was: float, now: float) -> bool:
	return was < at and now >= at


func _beats(was: float, now: float) -> void:
	if _shift > 0.1 and was < 0.0:
		var n := int((t / (_shift + REACH)) * ceilf((_shift + REACH) / 0.42))
		if n > _steps:
			_steps = n
			Sfx.step(bed.to_global(Vector3(-1.1, 0.05, 0.0)))
	for b in [[0.98, "quilt", 0.3], [SIT - 0.03, "mattress", 0.3], [3.75, "bed_turn", 0.22], [4.78, "quilt", 0.34], [5.8, "quilt", 0.16], [5.95, "mattress", 0.14]]:
		if _passed(b[0], was, now):
			Sfx.play(b[1], null, b[2])


## Your legs swing in over the edge and slide down under the covers; you lean back against the pillow.
func _pose_you(s: float) -> void:
	_you.visible = s > 4.2   # not before the boots are under the covers
	if not _you.visible:
		return
	var k := smoothstep(3.4, 4.2, s)
	var yaw := lerpf(-270.0, -180.0, smoothstep(3.4, 4.1, s))
	var hip := Vector3(-0.46, 0.665, -0.18).lerp(Vector3(-0.38, 0.665, -0.33), k)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_you.transform = Transform3D(turn, hip) * Transform3D(Basis(), Vector3(0, -0.64, 0))
	var lean := lerpf(0.2, 0.6, k) + 0.35 * smoothstep(4.7, 5.5, s)
	var h := Vector3(0, 0.64, 0)
	_you.torso.transform = Transform3D(Basis(Vector3.RIGHT, -lean).scaled(Vector3.ONE * 0.62), h) * Transform3D(Basis(), -h)
	for i in 2:
		_you.legs[i].rotation = Vector3(-1.5 - 0.25 * sin(k * PI), 0, 0.05 * (1 if i == 0 else -1))
		_you.knees[i].rotation = Vector3(lerpf(1.45, 0.06, k), 0, 0)
		_you.feet[i].rotation.x = 0.75 * k   # toes pointed
		_you.arms[i].scale = CarCockpit.GONE   # the two in front of you stand in for them


## Where a point of the quilt is now, given laid out flat (shaders/quilt.gdshaderinc) and how far over the middle of the cloth.
func lie(p: Vector2, h := 0.0) -> Vector3:
	p.y -= _pull * smoothstep(0.35, -0.45, p.y)
	var s := p.dot(WAY) - _crease
	if s > 0.0:
		var a := s / R
		p += WAY * (((R - h) * sin(a) if a < PI else PI * R - s) - s)
		h = R - (R - h) * cos(a) if a < PI else 2.0 * R - h
	var at := Vector3(p.x, MID + h, p.y)
	if p.x < EDGE:
		var d := EDGE - p.x
		var a := minf(d / ROUND, PI / 2.0)
		at = Vector3(EDGE - (ROUND + h) * sin(a), MID - ROUND + (ROUND + h) * cos(a) - maxf(0.0, d - ROUND * PI / 2.0), p.y)
	var over := _over(Vector2(at.x, at.z))
	at.y += over - minf(over, REST * smoothstep(-0.38, -0.47, p.y + _pull))
	return at


## How high you lift the covers there.
func _over(p: Vector2) -> float:
	if _heights.is_empty():
		return 0.0
	var g := (p - AREA.position) / CELL - Vector2(0.5, 0.5)
	var x := clampi(floori(g.x), 0, GRID.x - 2)
	var z := clampi(floori(g.y), 0, GRID.y - 2)
	var u := clampf(g.x - x, 0.0, 1.0)
	var i := z * GRID.x + x
	var h := lerpf(lerpf(_heights[i], _heights[i + 1], u), lerpf(_heights[i + GRID.x], _heights[i + GRID.x + 1], u), clampf(g.y - z, 0.0, 1.0))
	return h * lerpf(_body, _legs, smoothstep(-0.10, 0.12, p.y))


## The covers rest on you: how high your body, as it will lie, holds them at each spot of the bed, the cloth between running straight down to the sheet.
func _settle() -> void:
	_pose_you(END)
	_you.person.skin._process(1.0)   # the pose onto the bones now, not on the next frame
	var skel: Skeleton3D = _you.person.skin.skel
	skel.force_update_all_bone_transforms()
	var skin := _you._legs.skin
	var to := bed.global_transform.affine_inverse() * _you._legs.global_transform
	var bones: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var n := skin.get_bind_name(i)
		bones.append(to * skel.get_bone_global_pose(skel.find_bone(n) if n else skin.get_bind_bone(i)) * skin.get_bind_pose(i))
	var arr := _you._legs.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bo.size() / vs.size()
	for v in vs.size():
		var p := Vector3.ZERO
		for k in range(v * per, (v + 1) * per):
			if we[k] > 0.0:
				p += (bones[bo[k]] * vs[v]) * we[k]
		vs[v] = p
	var top := PackedFloat32Array()
	top.resize(GRID.x * GRID.y)
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for f in range(0, ix.size(), 3):
		var a := vs[ix[f]]
		var b := vs[ix[f + 1]]
		var c := vs[ix[f + 2]]
		for q: Vector3 in [a, b, c, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5, (a + b + c) / 3.0]:
			var g := Vector2i((Vector2(q.x, q.z) - AREA.position) / CELL)
			if g.x >= 0 and g.y >= 0 and g.x < GRID.x and g.y < GRID.y:
				top[g.y * GRID.x + g.x] = maxf(top[g.y * GRID.x + g.x], q.y - UNDER)
	_heights = top.duplicate()
	var down := FALL * CELL
	for z in range(1, GRID.y):   # from every spot you hold up it falls away as steeply as cloth will
		for x in range(1, GRID.x - 1):
			var i := z * GRID.x + x
			_heights[i] = maxf(_heights[i], maxf(maxf(_heights[i - 1], _heights[i - GRID.x]) - down, maxf(_heights[i - GRID.x - 1], _heights[i - GRID.x + 1]) - down * 1.41))
	for z in range(GRID.y - 2, -1, -1):
		for x in range(GRID.x - 2, 0, -1):
			var i := z * GRID.x + x
			_heights[i] = maxf(_heights[i], maxf(maxf(_heights[i + 1], _heights[i + GRID.x]) - down, maxf(_heights[i + GRID.x + 1], _heights[i + GRID.x - 1]) - down * 1.41))
	for n in 5:   # and soft: no fold of the coat shows through
		var was := _heights.duplicate()
		for z in range(1, GRID.y - 1):
			for x in range(1, GRID.x - 1):
				var i := z * GRID.x + x
				_heights[i] = maxf(top[i], (was[i] * 2.0 + was[i - 1] + was[i + 1] + was[i - GRID.x] + was[i + GRID.x]) / 6.0)
	var tex := ImageTexture.create_from_image(Image.create_from_data(GRID.x, GRID.y, false, Image.FORMAT_RF, _heights.to_byte_array()))
	for m in [_quilt, _throw, _flap]:
		(m.material_override as ShaderMaterial).set_shader_parameter("drape", tex)


## The mittens, always from above, the back of the hand up: the right on the quilt's corner, both on its hem at the end.
func _hands(s: float, cam: Camera3D) -> void:
	if _arms.size() < 2:
		return
	var eye := bed.global_transform.affine_inverse() * cam.global_transform
	var hem := smoothstep(5.55, 5.85, s)
	var up := smoothstep(4.9, 5.5, s)   # along the cloth to the hem in front of you
	var held := lie(CORNER) if s < 3.0 else lie(SIDE.lerp(Vector2(-0.48, -0.475), up), 0.02 * up)
	var r := smoothstep(0.62, 0.96, s) * (1.0 - smoothstep(1.46, 1.72, s)) + smoothstep(4.3, 4.7, s)
	_hand(0, eye, lie(Vector2(-0.28, -0.475), 0.02), Vector3.LEFT, hem)
	_hand(1, eye, held, Vector3.FORWARD if s < 3.0 else Vector3.RIGHT, r)


func _hand(i: int, eye: Transform3D, at: Vector3, thumb: Vector3, k: float) -> void:
	_arms[i].visible = k > 0.001
	if k <= 0.001:
		return
	var side := -1.0 if i == 0 else 1.0
	var sh := eye.origin + Basis(Vector3.UP, eye.basis.get_euler().y) * Vector3(0.21 * side, -0.3, 0.06)
	var rest := eye.origin + eye.basis * Vector3(0.34 * side, -0.62, -0.28)
	var xf := bed.global_transform
	FpArm.hold(_arms[i], xf * rest.lerp(at, k), xf.basis * thumb, xf * sh, ARM_K)
