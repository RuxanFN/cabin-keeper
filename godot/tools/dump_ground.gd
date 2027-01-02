extends Node
## For tools/bake_minimap_land.py: everything big that stands in the running valley, as triangles in the road's own space.
##   godot_console --headless --path godot -- --inn --ground-dump <existing dir>
## Writes ground.bin (float32, nine a triangle) and ground.json: for each surface its path, material, box, and where it is in the file.

const BIG := 5.0   ## m: what is smaller is no landmark
var dir := ""


func _ready() -> void:
	var scene := get_tree().current_scene
	while scene.get_node_or_null("World") == null or scene.get_node("World")._resident == null or get_tree().get_nodes_in_group("planted").size() < 4:
		await get_tree().create_timer(0.5).timeout
	var road: Node3D = scene.get_node("World").road
	var back := road.global_transform.affine_inverse()
	var out := FileAccess.open(dir.path_join("ground.bin"), FileAccess.WRITE)
	var index := []
	var at := 0
	for g: Node3D in scene.find_children("*", "MeshInstance3D", true, false) + scene.find_children("*", "MultiMeshInstance3D", true, false):
		var many: MultiMesh = g.multimesh if g is MultiMeshInstance3D else null
		var mesh: Mesh = many.mesh if many else g.mesh
		if mesh == null:
			continue
		var put: Array[Transform3D] = []
		for i in many.instance_count if many else 1:
			put.append(back * g.global_transform * (many.get_instance_transform(i) if many else Transform3D.IDENTITY))
		for s in mesh.get_surface_count():
			var k: Material = g.material_override if g.material_override else g.get_active_material(s) if not many else mesh.surface_get_material(s)
			var own := mesh.surface_get_material(s)
			for xf in put:
				var box := xf * mesh.get_aabb()
				if maxf(box.size.x, maxf(box.size.y, box.size.z)) < BIG or mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var a := mesh.surface_get_arrays(s)
				var V: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var T := V
				if a[Mesh.ARRAY_INDEX] != null and not a[Mesh.ARRAY_INDEX].is_empty():
					T = PackedVector3Array()
					T.resize(a[Mesh.ARRAY_INDEX].size())
					for i in T.size():
						T[i] = V[a[Mesh.ARRAY_INDEX][i]]
				if T.size() > 1500000 or T.is_empty() or T.size() % 3 != 0:   # a stray corner would shift all that follows
					continue
				out.store_buffer(T.to_byte_array())
				index.append({"path": str(scene.get_path_to(g)), "mat": [k.resource_name if k else "", own.resource_name if own else ""], "seen": g.visible, "from": at, "n": T.size() / 3,
						"box": [box.position.x, box.position.y, box.position.z, box.end.x, box.end.y, box.end.z]})
				at += T.size() / 3
	FileAccess.open(dir.path_join("ground.json"), FileAccess.WRITE).store_string(JSON.stringify(index))
	print("ground dump: %d surfaces, %d triangles" % [index.size(), at])
	get_tree().quit()
