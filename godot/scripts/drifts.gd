class_name Drifts
extends Node3D
## 1.0's drift heaps (`pileGeo`, `PILES`): big low drifts the wind banked up round the yard, each a heightfield (highest toward
## one side, tapering to nothing, the rim tucked under the yard's snow), in the same snow look as the ground (shaders/snow.gdshader
## through SnowLook). Placed on the same rules as 1.0: never against the porch, never on the path. Not yet: digging them with
## the shovel and the overnight refill (needs the shovel's heap target; see PORT_STATUS). Add under the Inn node.

const RN := 12
const SN := 36
const COUNT := 26

var heaps: Array[MeshInstance3D] = []
var _geo: ArrayMesh


static func g_hash(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)


static func g_noise(a: float, b: float) -> float:
	var i := floorf(a)
	var j := floorf(b)
	var u := a - i
	var v := b - j
	var su := u * u * (3.0 - 2.0 * u)
	var sv := v * v * (3.0 - 2.0 * v)
	return lerpf(lerpf(g_hash(i, j), g_hash(i + 1, j), su), lerpf(g_hash(i, j + 1), g_hash(i + 1, j + 1), su), sv)


static func make_geo() -> ArrayMesh:
	var pts: Array[Vector3] = [Vector3(0, 0.42, 0)]
	for k in range(1, RN + 1):
		for m in SN:
			var r := float(k) / RN
			var a := float(m) / SN * TAU
			var lump := 1.0 + (g_noise(cos(a) * r * 2.4 + 3.0, sin(a) * r * 2.4 + 7.0) - .5) * .35
			var f := pow(1.0 - r * r * (3.0 - 2.0 * r), 1.25)   # smooth all the way down to the rim
			var h := .42 * f * (1.0 + .22 * cos(a - .6) * r) * lump - .06 * r * r * r   # banked a little higher on one side; rim sinks
			var rr := r * (1.0 + (g_noise(cos(a) * 1.3 + 11.0, sin(a) * 1.3) - .5) * .3 * r)   # a wavy outline, not a circle
			pts.append(Vector3(cos(a) * rr, h, sin(a) * rr))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var tri := func(i: int, j: int, k: int):
		for q in [i, j, k]:
			st.set_uv(Vector2(pts[q].x / 1.6, pts[q].z / 1.6))
			st.add_vertex(pts[q])
	for m in SN:
		tri.call(0, 1 + m, 1 + (m + 1) % SN)
	for k in RN - 1:
		for m in SN:
			var a := 1 + k * SN + m
			var b := 1 + k * SN + (m + 1) % SN
			var c := a + SN
			var d := b + SN
			tri.call(a, c, d)
			tri.call(a, d, b)
	st.generate_normals()
	return st.commit()


func _ready() -> void:
	name = "Drifts"
	_geo = make_geo()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/snow.gdshader")
	mat.set_shader_parameter("base_color", Color("EFF3FA"))
	mat.set_shader_parameter("use_vertex_color", false)
	mat.resource_name = "DriftSnow"
	var rng := RandomNumberGenerator.new()
	rng.seed = 1999
	for i in COUNT:
		var x := (rng.randf() - .5) * 30.0
		var z := 4.0 + rng.randf() * 14.0
		var sx := .8 + rng.randf() * 1.6
		var sz := .8 + rng.randf() * 1.4
		var ry := rng.randf() * 6.0
		var r := Vector2(sx, sz).length()   # the widest the heap can reach at any rotation
		if x + r > -4.6 and x - r < 4.6 and z - r < 5.5:
			continue   # never against the porch: it would poke up through the deck
		if x + r > 1.4 and x - r < 3.3 and z - r < 11.4:
			continue   # nor on the path to the gate: that snow is the shovel's own
		if Driveway.on_lane(x, z, 4.0 + r) or Driveway.in_layby(x, z, r):
			continue   # 2.0: the plowed driveway and the lay-by
		if Vector2(x - 9.8, z - 17.0).length() < 4.0 + r:
			continue   # and the wagon's bay
		var mi := MeshInstance3D.new()
		mi.mesh = _geo
		mi.material_override = mat
		mi.position = Vector3(x, -0.04, z)
		mi.scale = Vector3(sx, .55, sz)
		mi.rotation.y = ry
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		heaps.append(mi)
