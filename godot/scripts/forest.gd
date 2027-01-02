class_name Forest
extends Node3D
## 1.0's woods (FOREST_DECOR, buildForest): scattered pines and young trees just past the fence, a thicker wood behind them and
## a ring of cheap silhouettes fading into the fog. Same seed and same placement rules as 1.0 (`rng(2412)`, mulberry32), so the
## trees stand where they did. One MultiMesh per tree kind, shadow setting and CELL square; the nearest ring gets trunk colliders.
## Add under the Inn node (inn coordinates). Replaces the spike's random `_pines()`.

const TREES := preload("res://assets/models/trees.gltf")
const BOULDERS := [[-11.5, 3.5], [11.8, -2.5], [10.2, 9.5], [-10.5, -6.5], [9.8, -9], [-9.5, 6], [9.4, 4.5]]
const M := 0xFFFFFFFF
const CELL := 10.0   ## m: a MultiMesh is culled whole, and one round the whole yard was drawn six times into the porch lantern's shadow map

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
	if DriveLane.on_lane(x, z, 6.5 if (x < DriveLane.cx(z) or z < 26.0 or z > 46.0) else 4.6):
		return false   # the driveway; on the bend's inside the wood comes closer, so the cabin hides until you round it
	if DriveLane.in_layby(x, z, 2.5):
		return false   # the guests' lay-by
	for b in BOULDERS:
		if Vector2(x - b[0], z - b[1]).length() < 1.7:
			return false
	return true


func _kind_at() -> String:
	var k := fr()
	# 1.0's split (1 .34, 2 .24, 3 .20, 4 .22), each kind sharing its slice with its 2.0 look-alike (Pines.VARIANT)
	for c in [[.2, 1], [.34, 5], [.48, 2], [.58, 6], [.70, 3], [.78, 8], [.90, 4]]:
		if k < c[0]:
			return "Tree_pine%d" % c[1]
	return "Tree_pine7"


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


## Juniper clumps (clay_stones.glb Prop_shrub, build_clay_outside.py) at the wood's edge: one to three together, between the pines.
var shrubs: Array[Transform3D] = []


func _shrubs(placed: Array) -> void:
	var tries := 0
	while shrubs.size() < 26 and tries < 400:
		tries += 1
		var a := fr() * TAU
		var d := 9.8 + fr() * 9.0
		var c := Vector2(cos(a), sin(a)) * d
		for k in 1 + int(fr() * 3.0):
			var p := c + Vector2(fr() - .5, fr() - .5) * 1.6
			var s := .7 + fr() * .5
			if not clear_of(p.x, p.y) or placed.any(func(q): return Vector2(q[0] - p.x, q[1] - p.y).length() < q[2] * .45 + .45 * s):
				continue
			placed.append([p.x, p.y, .45 * s])
			var shrub := Transform3D(Basis(Vector3.UP, fr() * TAU).scaled(Vector3(s, s * (.85 + fr() * .3), s)), Vector3(p.x, -0.04, p.y))
			if LostTrail.clear(p.x, p.y) and not Zipline.under(Vector3(p.x, 0, p.y), 2.0):   # after the draws, so every other plant keeps its spot
				shrubs.append(shrub)


func _plant_shrubs() -> void:
	var lib := (load("res://assets/models/clay_stones.glb") as PackedScene).instantiate()
	var shrub := lib.find_child("Prop_shrub", true, false) as Node3D
	for mi in shrub.find_children("*", "MeshInstance3D", true, false):
		var rel := _rel(shrub, mi)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (mi as MeshInstance3D).mesh
		mm.instance_count = shrubs.size()
		for i in shrubs.size():
			mm.set_instance_transform(i, shrubs[i] * rel)
		var inst := MultiMeshInstance3D.new()
		inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		inst.name = "Shrubs"
		ClayLook._added(mi)   # it only watches single meshes
		inst.material_override = (mi as MeshInstance3D).get_active_material(0)
		inst.multimesh = mm
		add_child(inst)
		_shrub_mms.append([mm, rel])
	lib.free()
	for xf in shrubs:   # you walk round a bush, not through it
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.38 * xf.basis.get_scale().x
		cyl.height = 0.9
		shape.shape = cyl
		body.add_child(shape)
		body.position = xf.origin + Vector3.UP * 0.45
		add_child(body)
		_bodies.append([body, -1 - _bodies.filter(func(b): return b[1] < 0).size(), 0.45])


## A thick stand of pines round the frozen falls and down both sides of their river (Kevin, 2026-12-31: "a lot of trees around it"): tall ones close behind
## the cliff, all sizes among them, young ones at the river's edge. The river itself stays open, so you see the falls up along it.
const GROVE := Vector2(-52.0, 9.0)
const GROVE_R := 30.0


func _grove(placed: Array) -> void:
	for pass_ in [[175, 0.95, 1.55, 1.12, ""], [44, 0.7, 1.35, 0.7, "Tree_young"]]:
		var n := 0
		var tries := 0
		while n < pass_[0] and tries < 5000:
			tries += 1
			var a := fr() * TAU
			var p := GROVE + Vector2(cos(a), sin(a)) * GROVE_R * pow(fr(), 0.62)
			var s: float = pass_[1] + fr() * (pass_[2] - pass_[1])
			if p.y < 3.0:
				s *= 1.18   # behind the falls and beside them
			var k := _kind_at() if pass_[4] == "" else str(pass_[4])
			var sy := .9 + fr() * .3
			var ry := fr() * TAU
			if p.x < -67.0 or not clear_of(p.x, p.y) or not TunnelWay.clear(p.x, p.y) or not LostTrail.clear(p.x, p.y):
				continue
			var r: float = pass_[3] * s
			if placed.any(func(q): return Vector2(q[0] - p.x, q[1] - p.y).length() < (q[2] + r) * .62):
				continue
			placed.append([p.x, p.y, r])
			decor.append({"kind": k, "x": p.x, "z": p.y, "s": s, "sy": sy, "ry": ry, "cast": true})
			n += 1


static func _rel(root: Node3D, n: Node3D) -> Transform3D:   # n's transform in root's space, outside the tree
	var t := Transform3D.IDENTITY
	while n != root:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _ready() -> void:
	name = "Forest"
	add_to_group("woods")
	var placed: Array = []
	_try_place(10.5, 20, 46, "", .7, 1.25, 1.5, true, placed)            # just past the fence: a loose scatter
	_try_place(10.5, 18, 22, "Tree_young", .7, 1.3, .8, true, placed)    # young pines at the wood's edge
	_try_place(20, 40, 95, "", .85, 1.4, 1.5, false, placed)             # the wood behind
	_try_place(38, 72, 150, "Tree_far", 1.0, 1.7, 1.6, false, placed)    # the far ring, fading into the fog
	# 2.0, after 1.0's passes so every 1.0 tree keeps its spot: snowy birches among the near pines, juniper clumps at the edge
	_try_place(11, 26, 8, "Tree_snowbirch1", .85, 1.15, .9, true, placed)
	_try_place(11, 26, 7, "Tree_snowbirch2", .85, 1.2, .9, true, placed)
	_shrubs(placed)
	_grove(placed)
	for t in DriveLane.SCREEN:   # 2.0: a stand of pines on the bend's inside, screening the cabin from the road end
		decor.append({"kind": "Tree_pine%d" % (1 + int(t[0] * 3.0) % 4), "x": t[0], "z": t[1], "s": t[2], "sy": 1.0, "ry": t[1] * 0.37, "cast": true})
	for d in decor.size():   # you drive right past the far ring along the driveway: full pines there
		var t: Dictionary = decor[d]
		if t.kind == "Tree_far" and t.z > 8.0 and absf(t.x - DriveLane.cx(t.z)) < 26.0:
			t.kind = "Tree_pine%d" % (1 + d % 8)
		elif t.kind == "Tree_far" and Vector2(t.x, t.z).distance_to(GROVE) < GROVE_R + 6.0:
			t.kind = "Tree_pine%d" % (1 + d % 8)   # and where you come out of the tunnel
	var src := TREES.instantiate()
	var groups := {}   # "kind|cast|cell" -> [Transform3D]
	var owners := {}   # "kind|cast|cell" -> [decor index]
	for d in decor.size():
		var t: Dictionary = decor[d]
		if not LostTrail.clear(t.x, t.z) or not TunnelWay.clear(t.x, t.z) or Zipline.under(Vector3(t.x, 0, t.z)):
			continue
		var cx := floori(t.x / CELL)
		var cz := floori(t.z / CELL)
		var shape := 1 + posmod(cx * 3 + cz * 5 + d % 3, 8) if t.kind == "Tree_far" else 0   # the far ring: three kinds' plain versions to a cell
		var key: String = "%s|%s|%d|%d|%d" % [t.kind, t.cast, cx, cz, shape]
		if not groups.has(key):
			groups[key] = []
			owners[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, t.ry).scaled(Vector3(t.s, t.s * t.sy, t.s)), Vector3(t.x, 0, t.z)))
		owners[key].append(d)
	for key in groups:
		var parts: PackedStringArray = key.split("|")
		var mesh_node := src.find_child(parts[0] + "Mesh", true, false) as MeshInstance3D
		if mesh_node == null:
			continue
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Pines.look("Tree_pine%sFar" % parts[4] if parts[4] != "0" else parts[0], mesh_node.mesh)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		mi.multimesh = mm
		add_child(mi)
		_tree_mms.append([mm, owners[key]])
		Pines.tell(self, list, mm.mesh, Pines.Mini.BIRCH if parts[0].contains("birch") else Pines.Mini.PINE)
		if parts[1] == "true" and parts[0] != "Tree_young":
			for j in list.size():
				var xf: Transform3D = list[j]
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = (0.17 if parts[0].contains("birch") else 0.4) * xf.basis.get_scale().x
				cyl.height = 4.0
				shape.shape = cyl
				body.add_child(shape)
				body.position = xf.origin + Vector3.UP * 2.0
				add_child(body)
				_bodies.append([body, owners[key][j], 2.0])
	src.free()
	_plant_shrubs()
	add_child(PinePuffs.new())   # snow shaken off the boughs in gusts
	if is_inside_tree():
		_settle.call_deferred()


var _tree_mms: Array = []   ## [MultiMesh, [decor index per instance]]
var _shrub_mms: Array = []  ## [MultiMesh, the shrub part's transform in the prop]
var _bodies: Array = []     ## [StaticBody3D, decor index (or -1 - shrub index), height of its centre]
## Each pine's crown, for a snowball (Snowballs._pines): birches have no snowy boughs to shake.
func crowns() -> Array:
	var out := []
	for g in _tree_mms:
		var mm: MultiMesh = g[0]
		var box := mm.mesh.get_aabb()
		for i in mm.instance_count:
			if not String(decor[g[1][i]].kind).contains("birch"):
				var xf := global_transform * mm.get_instance_transform(i)
				out.append({"foot": xf.origin, "tall": box.end.y * xf.basis.get_scale().y, "wide": box.size.x * 0.5 * xf.basis.get_scale().x})
	return out


var settled := 0            ## trees and shrubs moved onto the ground (the check)


## 1.0 planted every tree at y 0, but the yard's terrain rises out in the woods (half a metre and more 20 m out), so the
## woods' feet were buried and a juniper clump could vanish. Once the yard's colliders are in, each tree and shrub sits on
## the lowest ground under its footprint (so nothing floats on a slope), and its collider and its snow puffs move with it.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sd := get_parent().get_node_or_null("SnowDress") as SnowDress
	if sd == null:
		return
	for t in decor:
		var y := sd._seat(t.x, t.z, 0.3 * float(t.s))
		t["y"] = 0.0 if is_nan(y) else y
	for i in shrubs.size():
		var y := sd._seat(shrubs[i].origin.x, shrubs[i].origin.z, 0.4 * shrubs[i].basis.get_scale().x)
		shrubs[i].origin.y = (0.0 if is_nan(y) else y) - 0.05
	for g in _tree_mms:
		var mm: MultiMesh = g[0]
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			xf.origin.y = decor[g[1][i]].y
			mm.set_instance_transform(i, xf)
	for g in _shrub_mms:
		for i in shrubs.size():
			g[0].set_instance_transform(i, shrubs[i] * g[1])
	for b in _bodies:
		var at: Vector3 = Vector3(decor[b[1]].x, decor[b[1]].y, decor[b[1]].z) if b[1] >= 0 else shrubs[-1 - b[1]].origin
		b[0].position = at + Vector3.UP * b[2]
	settled = decor.size() + shrubs.size()
	var pp := get_node_or_null("PinePuffs") as PinePuffs
	if pp:
		pp.collect()
