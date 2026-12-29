extends Node
## Dev helper: `godot --screen 1 --path godot --audio-driver Dummy -- --inn --pine-shots <dir>` saves the pines side by side (near, then their
## plain far versions) and the woods round the inn, by day, on a clear night and in fog, then quits.

const KINDS := ["Tree_pine1", "Tree_pine2", "Tree_pine3", "Tree_pine4", "Tree_pine5", "Tree_pine6", "Tree_pine7", "Tree_pine8", "Tree_young"]
const UP := 60.0   ## the row stands on a slab of its own in the air, clear of the woods
const WOODS := [["woods", Vector3(0, 1.7, 14), Vector3(-14, 3, 24)], ["edge", Vector3(-6.5, 1.7, -4), Vector3(-18, 2.6, -9)],
	["lane", Vector3(3, 1.7, 40), Vector3(5, 3, 75)], ["yard", Vector3(1.5, 1.7, 6), Vector3(-5.5, 2.2, 9)]]
var dir := ""
var cam: Camera3D


func _shot(file: String, at: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(at, to)
	for f in 6:
		cam.make_current()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	img.save_png(dir.path_join(file + ".png"))


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(7.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	cam = Camera3D.new()
	cam.fov = 62
	get_tree().root.add_child(cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var slab := MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	(slab.mesh as BoxMesh).size = Vector3(60, 0.2, 40)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.75, 0.78, 0.84)
	slab.material_override = white
	slab.position = Vector3(0, UP - 0.1, 0)
	inn.add_child(slab)
	for i in KINDS.size():
		for far in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = Pines._tripo_mesh(KINDS[i] + ("Far" if far else ""))
			mi.position = Vector3((i - 4) * 3.4, UP, -9.0 * far)
			inn.add_child(mi)
	for set_ in [["day", 12.0, ""], ["night", 23.0, "clear"], ["fog", 23.0, "fog"]]:
		NightClock.hold = set_[1]
		GameState.n["event"] = set_[2]
		await get_tree().create_timer(3.0).timeout   # the sky and the fog ease over
		for v in WOODS:
			await _shot("%s_%s" % [v[0], set_[0]], inn.to_global(v[1]), inn.to_global(v[2]))
		if set_[0] != "fog":
			await _shot("row_" + set_[0], inn.to_global(Vector3(0, UP + 2.6, 15)), inn.to_global(Vector3(0, UP + 2.4, 0)))
			await _shot("far_" + set_[0], inn.to_global(Vector3(0, UP + 2.6, 6)), inn.to_global(Vector3(0, UP + 2.4, -9)))
		if set_[0] == "day":
			for k in [0, 3, 6]:
				await _shot("close_%d" % k, inn.to_global(Vector3((k - 3) * 3.4, UP + 2.4, 6.2)), inn.to_global(Vector3((k - 3) * 3.4, UP + 2.4, 0)))
	NightClock.hold = -1.0
	get_tree().quit()
