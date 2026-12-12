class_name Forest
extends Node3D
## 1.0's woods (FOREST_DECOR, buildForest): scattered pines and young trees just past the fence, a thicker wood behind them and
## a ring of cheap silhouettes fading into the fog. Same seed and same placement rules as 1.0 (`rng(2412)`, mulberry32), so the
## trees stand where they did. One MultiMesh per tree kind and shadow setting; the nearest ring gets trunk colliders.
## Add under the Inn node (inn coordinates). Replaces the spike's random `_pines()`.

const TREES := preload("res://assets/models/trees.gltf")
const BOULDERS := [[-11.5, 3.5], [11.8, -2.5], [10.2, 9.5], [-10.5, -6.5], [9.8, -9], [-9.5, 6], [9.4, 4.5]]
const M := 0xFFFFFFFF

## One entry per tree: {kind, x, z, s, sy, ry, cast}
var decor: Array = []
var _seed := 2412


## 1.0 rng(seed): mulberry32, to the bit.
func fr() -> float:
	_seed = (_seed + 0x6D2B79F5) & M
	var t := ((_seed ^ (_seed >> 15)) * (1 | _seed)) & M
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & M)) & M) ^ t
	return float((t ^ (t >> 14)) & M) / 4294967296.0


func clear_of(x: float, z: float) -> bool:
	if absf(absf(x) - 8.2) < 1.6 and z > -14.5 and z < 12.8:
		return false   # the fence line, the yard and the pond garden
	if (absf(z - 11.2) < 1.6 or absf(z + 13.0) < 1.6) and absf(x) < 9.8:
		return false
	if absf(x) < 8.2 and z > -13.0 and z < 11.2:
		return false
	if z > 3.0 and absf(x) < 7.0 and Vector2(x, z).length() < 16.0:
		return false   # the view out the front gate
	if z > 11.0 and absf(x - 1.0) < 2.2 and z < 30.0:
		return false   # and the lane past it
	if Vector2(x - 9.8, z - 17.0).length() < 7.0:
		return false   # the wagon's bay (2.0 only: 1.0 had no car)
	if Driveway.on_lane(x, z, 6.5 if (x < Driveway.cx(z) or z < 26.0 or z > 46.0) else 4.6):
		return false   # the driveway; on the bend's inside the wood comes closer, so the cabin hides until you round it
	if Driveway.in_layby(x, z, 2.5):
		return false   # the guests' lay-by
	for b in BOULDERS:
		if Vector2(x - b[0], z - b[1]).length() < 1.7:
			return false
	return true


func _kind_at() -> String:
	var k := fr()
	return "Tree_pine1" if k < .34 else ("Tree_pine2" if k < .58 else ("Tree_pine3" if k < .78 else "Tree_pine4"))


func _try_place(d0: float, d1: float, n: int, kind: String, s0: float, s1: float, gap: float, cast: bool, placed: Array) -> void:
	var i := 0
	var tries := 0
	while i < n and tries < n * 40:
		tries += 1
		var a := fr() * TAU
		var d := d0 + sqrt(fr()) * (d1 - d0)
		var x := cos(a) * d
		var z := sin(a) * d
		if not clear_of(x, z):
			continue
		var s := s0 + fr() * (s1 - s0)
		var r := gap * s
		var crowd := false
		for p in placed:
			if Vector2(p[0] - x, p[1] - z).length() < (p[2] + r) * .62:   # crowns may brush, trunks never crowd
				crowd = true
				break
		if crowd:
			continue
		var k := _kind_at() if kind == "" else kind
		placed.append([x, z, r])
		decor.append({"kind": k, "x": x, "z": z, "s": s, "sy": .88 + fr() * .26, "ry": fr() * TAU, "cast": cast})
		i += 1


func _ready() -> void:
	name = "Forest"
	var placed: Array = []
	_try_place(10.5, 20, 46, "", .7, 1.25, 1.5, true, placed)            # just past the fence: a loose scatter
	_try_place(10.5, 18, 22, "Tree_young", .7, 1.3, .8, true, placed)    # young pines at the wood's edge
	_try_place(20, 40, 95, "", .85, 1.4, 1.5, false, placed)             # the wood behind
	_try_place(38, 72, 150, "Tree_far", 1.0, 1.7, 1.6, false, placed)    # the far ring, fading into the fog
	for t in Driveway.SCREEN:   # 2.0: a stand of pines on the bend's inside, screening the cabin from the road end
		decor.append({"kind": "Tree_pine%d" % (1 + int(t[0] * 3.0) % 4), "x": t[0], "z": t[1], "s": t[2], "sy": 1.0, "ry": t[1] * 0.37, "cast": true})
	var src := TREES.instantiate()
	var groups := {}   # "kind|cast" -> [Transform3D]
	for t in decor:
		var key: String = "%s|%s" % [t.kind, t.cast]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, t.ry).scaled(Vector3(t.s, t.s * t.sy, t.s)), Vector3(t.x, 0, t.z)))
	for key in groups:
		var parts: PackedStringArray = key.split("|")
		var mesh_node := src.find_child(parts[0] + "Mesh", true, false) as MeshInstance3D
		if mesh_node == null:
			continue
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Pines.dress(mesh_node.mesh)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if parts[1] == "true" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if parts[1] == "true" and parts[0] != "Tree_young":
			for xf in list:
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.4 * xf.basis.get_scale().x
				cyl.height = 4.0
				shape.shape = cyl
				body.add_child(shape)
				body.position = xf.origin + Vector3.UP * 2.0
				add_child(body)
	src.free()
	add_child(PinePuffs.new())   # snow shaken off the boughs in gusts
