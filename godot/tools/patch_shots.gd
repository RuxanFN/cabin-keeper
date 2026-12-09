extends Node
## Dev helper: `godot --path godot -- --road --patch-shots <dir> [--hour 13]` looks at the first few road patches (black
## ice, slush, puddles) from a standing height beside each and saves patch_<n>.png.

var dir := ""


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var rp: RoadPatches = get_tree().get_first_node_in_group("road_patches")
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.make_current()
	for i in mini(6, rp.patches.size()):
		var p: Dictionary = rp.patches[i]
		var at: Vector3 = rp.global_transform * p.at
		cam.global_position = at - p.fwd * 4.5 + p.right * 1.2 + Vector3.UP * 1.7
		cam.look_at(at)
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("patch_%d_%s.png" % [i, p.kind]))
	get_tree().quit()
