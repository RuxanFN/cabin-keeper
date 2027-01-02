class_name RoadPatches
extends Node3D
## Black ice on the mountain road (no slush or puddles: Kevin took them out) (a child of mountain_road.gd), placed fresh each day
## (DriveSeed) between the bays. Each is a thin mesh draped on the asphalt by raycasts (road_patch.gdshader draws it), and
## `at(p)` says which kind lies under a point, for the car (drive_car.gd):
##   ice     the tyres on it lose most of their grip: the tail wants to step out and the wheel goes light
##   slush   it drags at the wheels in it, so a car with one side in slush is tugged that way; it sprays from the tyres
## The tug shows on the steering wheel and the keeper's mittens (drive_car `tug`, car_cockpit `_jolt`).

const KINDS := ["ice"]   ## slush and puddles taken out (Kevin, 2026-12-10)
const SHADER := preload("res://shaders/road_patch.gdshader")
const FROM_BAYS := 45.0          ## m kept clear at each end (the bays and pulling out of them)
const GAP := Vector2(28.0, 70.0) ## m between patches
const SIZE := {"ice": Vector2(2.2, 7.0), "slush": Vector2(1.6, 5.0), "puddle": Vector2(1.3, 2.4)}   ## half width across, half length along
const OFF := 1.6                 ## m either side of the centreline a patch may sit (a lane is about 3.4 wide)

var patches: Array = []          ## {kind, at (Vector3), fwd, right, half (Vector2), mat}
var road: Node3D


func _ready() -> void:
	add_to_group("road_patches")
	road = get_parent()
	_lay.call_deferred()


func _lay() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var path: Array = road.path
	var path_s: Array = road.path_s
	if path.size() < 4:
		return
	var rng := DriveSeed.rng("patches")
	var total: float = path_s[-1]
	var s := FROM_BAYS + rng.randf_range(0.0, GAP.x)
	while s < total - FROM_BAYS:
		var k := _index(path_s, s)
		var kind: String = KINDS[rng.randi() % KINDS.size()]
		var fwd: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)])
		fwd.y = 0
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		var at: Vector3 = path[k] + right * rng.randf_range(-OFF, OFF)
		var half: Vector2 = SIZE[kind] * rng.randf_range(0.8, 1.2)
		_add(kind, at, fwd, right, half, rng.randf() * 100.0)
		s += rng.randf_range(GAP.x, GAP.y)
	if "--patch-shots" in OS.get_cmdline_user_args():
		print("road patches: %d (%s)" % [patches.size(), ", ".join(patches.map(func(p): return p.kind))])


static func _index(path_s: Array, s: float) -> int:
	for i in path_s.size():
		if path_s[i] >= s:
			return i
	return path_s.size() - 1


## A grid over the patch, each vertex dropped onto the road by a ray (a hair above it), so it lies on the camber.
func _add(kind: String, at: Vector3, fwd: Vector3, right: Vector3, half: Vector2, sd: float) -> void:
	var lift := 0.012 if kind == "ice" else (0.02 if kind == "slush" else 0.015)
	var mesh := drape(get_world_3d().direct_space_state, at, fwd, right, half, lift)
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("kind", KINDS.find(kind))
	m.set_shader_parameter("seed", sd)
	mi.material_override = m
	add_child(mi)
	patches.append({"kind": kind, "at": at, "fwd": fwd, "right": right, "half": half, "mat": m, "wake": 0.0})


## The sheet itself, round `at`. null where too little of it finds ground, or (`bumps` m) the ground is not one flat piece there.
static func drape(space: PhysicsDirectSpaceState3D, at: Vector3, fwd: Vector3, right: Vector3, half: Vector2, lift: float, bumps := INF) -> ArrayMesh:
	var nx := 8
	var nz := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ok := 0
	var verts := []
	for j in nz + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / nz
			var p := at + right * (u * 2.0 - 1.0) * half.x + fwd * (v * 2.0 - 1.0) * half.y
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0, 1))
			if hit and absf(hit.position.y - at.y) < bumps:
				p = hit.position + hit.normal * lift
				ok += 1
			verts.append([p - at, Vector2(u, v)])
	if ok < (nx + 1) * (nz + 1) * (0.8 if bumps == INF else 1.0):   # off the road's collider (the model moved): leave it out
		return null
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for t in [a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2]:
				st.set_uv(verts[t][1])
				st.add_vertex(verts[t][0])
	st.generate_normals()
	return st.commit()


## The kind of patch under a world point ("" for none), inside its ragged edge give or take.
func at(p: Vector3) -> String:
	for pt in patches:
		var d: Vector3 = p - pt.at
		if absf(d.y) > 1.0:
			continue
		var q := Vector2(d.dot(pt.right) / pt.half.x, d.dot(pt.fwd) / pt.half.y)
		if q.length() < 0.85:
			return pt.kind
	return ""


## A tyre went through the puddle at p: its rings run out from there.
func splash(p: Vector3) -> void:
	for pt in patches:
		if pt.kind != "puddle":
			continue
		var d: Vector3 = p - pt.at
		var q := Vector2(d.dot(pt.right) / pt.half.x, d.dot(pt.fwd) / pt.half.y)
		if q.length() < 1.0:
			pt.wake = 1.0
			pt.mat.set_shader_parameter("wake_at", q)


func _process(dt: float) -> void:
	for pt in patches:
		if pt.wake > 0.0:
			pt.wake = maxf(0.0, pt.wake - dt * 0.6)
			pt.mat.set_shader_parameter("wake", pt.wake)
