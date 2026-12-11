class_name PeakPlumes
extends Node3D
## Spindrift: the wind tearing snow off the highest summits of the far ranges (road_vista.glb Vista_ridge*) and streaming it
## downwind. The summits are found once from the meshes (the highest point of each cell that tops its neighbours); each gets
## a ribbon on shaders/peak_plume.gdshader, which the wind (Snowfall.wind) turns and the weather thickens.

const SHADER := preload("res://shaders/peak_plume.gdshader")
const KEEP := 5   ## summits a range keeps: its tallest, spaced apart

var _mats: Array[ShaderMaterial] = []
var _wind := Vector2(1, 0)


## ranges: [MeshInstance3D, its transform in the zone, its height (massif_h), its haze (far_tint)] each.
## Each plume's length is its node's scale (instance uniforms set here, off the tree on world.gd's worker thread, never
## reached the GPU), its haze its range's material.
func _init(ranges: Array) -> void:
	name = "PeakPlumes"
	var quad := QuadMesh.new()
	quad.custom_aabb = AABB(Vector3(-1.5, -0.4, -1.5), Vector3(3, 0.8, 3))   # the vertex shader stretches it downwind (x scale)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r in ranges:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = 1   # after the ranges (transparent pass, alpha 1), so a range drawn later never paints over a plume
		m.set_shader_parameter("haze", r[3])
		_mats.append(m)
		for top in summits(r[0], r[1], r[2], KEEP):
			var p := MeshInstance3D.new()
			p.mesh = quad
			p.material_override = m
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.position = top
			p.scale = Vector3.ONE * r[2] * rng.randf_range(1.1, 1.7)
			add_child(p)


## The highest points of a range: the top of each cell (h wide) that no neighbouring cell tops, tallest first, h * 2.5 apart.
static func summits(mi: MeshInstance3D, xf: Transform3D, h: float, keep: int) -> Array:
	var best := {}
	var cell := h * 1.2
	for s in mi.mesh.get_surface_count():
		var vs: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in vs:
			var w: Vector3 = xf * v
			var k := Vector2i(floori(w.x / cell), floori(w.z / cell))
			if not best.has(k) or best[k].y < w.y:
				best[k] = w
	var tops := []
	for k in best:
		var w: Vector3 = best[k]
		var top := true
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var o = best.get(k + Vector2i(dx, dz))
				if o != null and o.y > w.y:
					top = false
		if top:
			tops.append(w)
	tops.sort_custom(func(a, b): return a.y > b.y)
	var out := []
	for w in tops:
		if out.size() >= keep:
			break
		if out.all(func(o): return Vector2(o.x - w.x, o.z - w.z).length() > h * 2.5):
			out.append(w)
	return out


## The wind up on the peaks backs round from the valley's: Snowfall.wind mostly blows along the lookout's view, which would
## stream every plume straight away from you, so up there it blows across it (toward -z), wandering with the valley's.
const ALOFT := -1.88

func _process(dt: float) -> void:
	var w := Snowfall.wind.rotated(ALOFT)
	_wind = _wind.lerp(w.normalized() if w.length() > 0.01 else _wind, 1.0 - pow(0.5, dt))
	for m in _mats:
		m.set_shader_parameter("wind", _wind.normalized())
		m.set_shader_parameter("amount", clampf(0.35 + w.length() * 0.25, 0.4, 1.0))
