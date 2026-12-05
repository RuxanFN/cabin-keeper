class_name YardFence
extends Node3D
## 1.0's yard fence (cabin-keeper.html, the block after `updateGate`): posts every ~1.7 m with snow caps, two rails between them,
## a rectangle x +-8.2, z -13..11.2 with the gap for the gate at x 1.64..3.28 and two tall gate posts. Built from cylinders merged
## into three meshes (wood, dark wood, snow). The gate leaf stands open for now (1.0 swings it as you come near); no colliders,
## so guests' paths and the navmesh are untouched. Port PR 23.

const FX := 8.2
const FZ0 := -13.0
const FZ1 := 11.2
var _wood := SurfaceTool.new()
var _dark := SurfaceTool.new()
var _snow := SurfaceTool.new()


func _ready() -> void:
	for st in [_wood, _dark, _snow]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line(Vector2(-FX, FZ1), Vector2(FX, FZ1), true)
	_line(Vector2(-FX, FZ0), Vector2(FX, FZ0), false)
	_line(Vector2(-FX, FZ0), Vector2(-FX, FZ1), false)
	_line(Vector2(FX, FZ0), Vector2(FX, FZ1), false)
	for gx in [1.64, 3.28]:   # the tall gate posts
		_cyl(_wood, 0.08, 0.09, 1.25, Vector3(gx, 0.62, FZ1))
		_cap(Vector3(gx, 1.25, FZ1), 0.11)
	for b in 5:   # the leaf, standing open against the yard side
		_box(_wood if b % 2 else _dark, Vector3(0.25, 0.78, 0.04), Transform3D(Basis(Vector3.UP, -1.45), Vector3(1.71 + 0.0, 0.45, FZ1) + Vector3(0.0, 0.0, 0.0) + Vector3(0.18 + b * 0.29, 0.0, 0.0).rotated(Vector3.UP, -1.45)))
	var mats := [[_wood, Color("#6B4A33")], [_dark, Color("#55392A")], [_snow, Color("#EEF2F8")]]
	for m in mats:
		var mi := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = m[1]
		mat.roughness = 0.95
		(m[0] as SurfaceTool).generate_normals()
		mi.mesh = (m[0] as SurfaceTool).commit()
		mi.material_override = mat
		add_child(mi)


func _gate_gap(p: Vector2) -> bool:
	return absf(p.x - 2.46) < 0.5 and absf(p.y - FZ1) < 0.1


func _line(a: Vector2, b: Vector2, gate: bool) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.7))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if gate and _gate_gap(p):
			continue
		var h := 0.95 + sin(p.x * 3.1 + p.y * 1.7) * 0.05
		_cyl(_wood, 0.065, 0.075, h, Vector3(p.x, h / 2.0, p.y))
		_cap(Vector3(p.x, h, p.y), 0.09)
	for k in n:
		var pa := a.lerp(b, float(k) / n)
		var pb := a.lerp(b, float(k + 1) / n)
		if gate and _gate_gap((pa + pb) / 2.0):
			continue
		for r in [[0.38, k], [0.74, k + 7]]:
			var y: float = r[0] + sin(r[1] * 2.3) * 0.02
			var d := pb - pa
			var yaw := atan2(d.x, d.y)
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2.0)
			_cyl_b(_dark if r[1] % 2 else _wood, 0.04, 0.045, d.length() + 0.1, Transform3D(basis, Vector3((pa.x + pb.x) / 2.0, y, (pa.y + pb.y) / 2.0)))
			_cyl_b(_snow, 0.036, 0.036, d.length() - 0.02, Transform3D(basis, Vector3((pa.x + pb.x) / 2.0, y + 0.03, (pa.y + pb.y) / 2.0)))


func _cyl(st: SurfaceTool, r0: float, r1: float, h: float, at: Vector3) -> void:
	_cyl_b(st, r0, r1, h, Transform3D(Basis.IDENTITY, at))


func _cyl_b(st: SurfaceTool, r0: float, r1: float, h: float, t: Transform3D) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r0
	m.bottom_radius = r1
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	st.append_from(m, 0, t)


func _cap(at: Vector3, r: float) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.is_hemisphere = true
	m.radial_segments = 8
	m.rings = 4
	_snow.append_from(m, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 0.55, 1)), at))


func _box(st: SurfaceTool, size: Vector3, t: Transform3D) -> void:
	var m := BoxMesh.new()
	m.size = size
	st.append_from(m, 0, t)
