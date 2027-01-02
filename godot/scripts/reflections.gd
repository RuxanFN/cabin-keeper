class_name Reflections
## What the water, the shop windows and the damp spots under the lamps mirror (shaders/mirror.gdshaderinc). No probes: the shader
## works the sky out itself, and this hands it the places of the lamps and lit windows near by, once, when a scene is built.

const GLINTS := 24      ## mirror.gdshaderinc GLINTS
const REACH := 45.0     ## m from the water a lamp still shows in it
const LAMP := preload("res://scripts/lamp.gd")
const WATERS := [preload("res://shaders/town_water.gdshader"), preload("res://shaders/falls_water.gdshader")]
const GLASS := preload("res://shaders/shop_glass.gdshader")
const DAMP := preload("res://shaders/road_patch.gdshader")


## Every lamp (a street lamp's head, a lantern, a "Lamp" mark of the village's cabins) and lit window ("...Glow") under `root`: xyz, how bright.
static func lights(root: Node3D) -> Array[Vector4]:
	var found: Array[Vector4] = []
	for n: Node3D in root.find_children("*", "Node3D", true, false):
		var s := String(n.name)
		if n is OmniLight3D or (n is SpotLight3D and n.get_parent().get_script() == LAMP):
			_add(found, n.global_position, 1.0)
		elif n is MeshInstance3D and s.contains("Glow"):
			var box: AABB = n.global_transform * (n as MeshInstance3D).get_aabb()
			var long := 0 if box.size.x > box.size.z else 2
			var count := clampi(roundi(box.size[long] / 3.0), 1, 4)   # a string of lanterns is one mesh
			for i in count:
				var p := box.get_center()
				p[long] = box.position[long] + box.size[long] * (i + 0.5) / count
				_add(found, p, 0.7)
		elif s.begins_with("Lamp") and n.get_class() == "Node3D" and n.get_child_count() == 0:
			_add(found, n.global_position, 1.0)
	return found


static func _add(found: Array[Vector4], p: Vector3, bright: float) -> void:
	for f in found:
		if p.distance_squared_to(Vector3(f.x, f.y, f.z)) < 2.25:
			return
	found.append(Vector4(p.x, p.y, p.z, bright))


## Each running water under `root` gets the GLINTS lights nearest to it.
static func light_water(root: Node3D) -> void:
	var all := lights(root)
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var m := mi.get_active_material(0) as ShaderMaterial
		if m == null or not m.shader in WATERS:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		var off := func(f: Vector4) -> float:
			var p := Vector3(f.x, f.y, f.z)
			return p.distance_to(p.clamp(box.position, box.end))
		var near := all.filter(func(f): return off.call(f) < REACH)
		near.sort_custom(func(a, b): return off.call(a) < off.call(b))
		near.resize(mini(near.size(), GLINTS))
		m.set_shader_parameter("glints", near.size())
		m.set_shader_parameter("glint_at", PackedVector4Array(near))


## A see-through shop window (the "ClearGlass" of a model) that mirrors the street and sky, faintly.
static func glass(src: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("tint", src.albedo_color)
	return m


## A damp spot with a puddle or two on the ground under some of the lamps: `spots` are [where on the ground, the lamp]. Draped like the road's
## patches (road_patches.gd); one that would hang over an edge or lie on something raised is left out.
static func wet(parent: Node3D, spots: Array) -> int:
	var space := parent.get_world_3d().direct_space_state
	var laid := 0
	for k in spots.size():
		var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(spots[k][0] + Vector3.UP * 2.0, spots[k][0] + Vector3.DOWN * 3.0, 1))
		if not under:
			continue
		var at: Vector3 = under.position
		var lamp: Vector3 = spots[k][1]
		var fwd := Vector3(cos(k * 2.4), 0, sin(k * 2.4))
		var mesh := RoadPatches.drape(space, at, fwd, fwd.cross(Vector3.UP), Vector2(0.8 + 0.25 * sin(k * 1.7), 1.25 + 0.35 * cos(k * 2.9)), 0.012, 0.09)
		if mesh == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = DAMP
		m.set_shader_parameter("kind", 3)
		m.set_shader_parameter("seed", k * 7.31)
		m.set_shader_parameter("glints", 1)
		m.set_shader_parameter("glint_at", PackedVector4Array([Vector4(lamp.x, lamp.y, lamp.z, 1.0)]))
		var mi := MeshInstance3D.new()
		mi.name = "Damp%d" % k
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 70.0
		parent.add_child(mi)
		mi.global_position = at
		laid += 1
	return laid
