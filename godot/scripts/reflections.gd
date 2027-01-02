class_name Reflections
## What the water, the shop windows and the damp spots under the lamps mirror (shaders/mirror.gdshaderinc). No probes: the shader
## works the sky out itself, and this hands it the places of the lamps and lit windows near by, once, when a scene is built.

const GLINTS := 16      ## mirror.gdshaderinc GLINTS
const NEAR := 8         ## lamps and windows a damp spot mirrors
const REACH := 35.0     ## m from the water a lamp still shows in it
const LAMP := preload("res://scripts/lamp.gd")
const WATER := &"mirror_water"   ## the group of running waters that mirror their surroundings
const GLASS := preload("res://shaders/shop_glass.gdshader")
const DAMP := preload("res://shaders/road_patch.gdshader")


## Every lamp (a street lamp's head, a lantern, a "Lamp" mark of the village's cabins) and lit window ("...Glow") under `root`: xyz in its space, how bright.
## Works off the tree too: the town does this on world.gd's worker thread.
static func lights(root: Node3D) -> Dictionary:
	var found := {}   # one to each metre and a half -> Vector4
	for l: Node3D in root.find_children("*", "OmniLight3D", true, false):
		_add(found, _under(root, l).origin, 1.0)
	for l: Node3D in root.find_children("*", "SpotLight3D", true, false):
		if l.get_parent().get_script() == LAMP:
			_add(found, _under(root, l).origin, 1.0)
	for g: MeshInstance3D in root.find_children("*Glow*", "MeshInstance3D", true, false):
		var box: AABB = _under(root, g) * g.get_aabb()
		var long := 0 if box.size.x > box.size.z else 2
		var count := clampi(roundi(box.size[long] / 3.0), 1, 4)   # a string of lanterns is one mesh
		for i in count:
			var p := box.get_center()
			p[long] = box.position[long] + box.size[long] * (i + 0.5) / count
			_add(found, p, 0.7)
	for n: Node3D in root.find_children("Lamp*", "Node3D", true, false):
		if n.get_class() == "Node3D" and n.get_child_count() == 0:
			_add(found, _under(root, n).origin, 1.0)
	return found


static func _under(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != root:
		t = n.transform * t
		n = n.get_parent_node_3d()
		if n == null:   # under a plain Node
			break
	return t


static func _add(found: Dictionary, p: Vector3, bright: float) -> void:
	found.get_or_add(Vector3i((p / 1.5).round()), Vector4(p.x, p.y, p.z, bright))


## Each running water under `root` (the group WATER: town.gd, mountain_road.gd) gets the GLINTS of `found` (lights()) nearest to it, one water a
## frame: a whole town's at once is a hitch. Returns all the lights in the world's space, for wet().
static func light_water(root: Node3D, found: Dictionary) -> Array:
	var all := []
	for f: Vector4 in found.values():
		var p := root.to_global(Vector3(f.x, f.y, f.z))
		all.append(Vector4(p.x, p.y, p.z, f.w))
	var waters := []
	for mi: MeshInstance3D in root.get_tree().get_nodes_in_group(WATER):
		if root.is_ancestor_of(mi):
			waters.append([mi.get_active_material(0), mi.global_transform * mi.get_aabb()])
	for w in waters:
		await root.get_tree().process_frame
		_give(w[0], all, w[1], GLINTS, REACH)
	return all


static func _give(m: ShaderMaterial, all: Array, box: AABB, most: int, reach: float) -> void:
	var near := []
	for f: Vector4 in all:
		var p := Vector3(f.x, f.y, f.z)
		var off := p.distance_to(p.clamp(box.position, box.end))
		if off < reach:
			near.append([off, f])
	near.sort_custom(func(a, b): return a[0] < b[0])
	near = near.slice(0, most).map(func(n): return n[1])
	m.set_shader_parameter("glints", near.size())
	m.set_shader_parameter("glint_at", PackedVector4Array(near))


## For the checks (`--only water`): under each root the water was handed some lamps, and a few damp spots were laid. "" or what is not so.
static func wrong(roots: Array) -> String:
	for root: Node3D in roots:
		var damp := root.find_children("Damp*", "MeshInstance3D", false, false).size()
		var lit := root.get_tree().get_nodes_in_group(WATER).filter(func(mi): return root.is_ancestor_of(mi) and int(mi.get_active_material(0).get_shader_parameter("glints")) > 0).size()
		print("reflections in %s: %d water sheets with lamps in them, %d damp spots" % [root.name, lit, damp])
		if lit == 0:
			return "no water in %s was handed a lamp to mirror" % root.name
		if damp < 2 or damp > 20:
			return "%d damp spots in %s, not a few" % [damp, root.name]
	return ""


## A see-through shop window (the "ClearGlass" of a model) that mirrors the street and sky, faintly.
static func glass(src: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("tint", src.albedo_color)
	return m


## A damp spot with a puddle or two on the ground at each of `spots` ([where, which way the road runs]), mirroring the NEAR of `all` nearest to it. Draped like the road's patches
## (road_patches.gd); one that would hang over an edge, or lie on snow or something raised, is left out. One a physics step: a town's at once is a hitch.
static func wet(parent: Node3D, spots: Array, all: Array) -> void:
	for k in spots.size():
		await parent.get_tree().physics_frame
		var space := parent.get_world_3d().direct_space_state
		var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(spots[k][0] + Vector3.UP * 2.0, spots[k][0] + Vector3.DOWN * 3.0, 1))
		if not under or Sfx._paved(under.position, "") not in ["step_road", "step_walk"]:
			continue
		var at: Vector3 = under.position
		var fwd: Vector3 = (spots[k][1] * Vector3(1, 0, 1)).normalized()
		var mesh := RoadPatches.drape(space, at, fwd, fwd.cross(Vector3.UP), Vector2(0.9 + 0.15 * sin(k * 1.7), 1.6 + 0.4 * cos(k * 2.9)), 0.03, 0.09)
		if mesh == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = DAMP
		m.set_shader_parameter("kind", 3)
		m.set_shader_parameter("seed", k * 7.31)
		_give(m, all, AABB(at, Vector3.ZERO), NEAR, REACH)
		var mi := MeshInstance3D.new()
		mi.name = "Damp%d" % k
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 70.0
		mi.set_meta("moves", true)   # StaticBatch leaves it alone
		parent.add_child(mi)
		mi.global_position = at
