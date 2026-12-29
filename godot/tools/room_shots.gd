extends Node
## Dev helper: `godot --path godot -- --inn --all-up --room-shots <existing dir>`: the cabin's room from straight above (the roof cut
## away) and from standing height, to see where everything is. QA_ROOM="name|x,y,z|x,y,z;..." shoots only those views (from | to).

const VIEWS := [
	["door", Vector3(2.0, 1.65, 2.7), Vector3(-1.2, 0.9, -2.2)], ["kitchen", Vector3(0.3, 1.65, 1.2), Vector3(0.3, 0.9, -2.9)],
	["kitchen_left", Vector3(-0.6, 1.65, 0.0), Vector3(-2.8, 0.9, -2.8)], ["kitchen_right", Vector3(0.6, 1.65, 0.2), Vector3(2.8, 0.9, -2.8)],
	["right", Vector3(-1.2, 1.65, 0.6), Vector3(4.0, 0.8, 0.2)], ["left", Vector3(1.4, 1.65, 0.6), Vector3(-4.0, 0.8, 0.6)],
	["front_left", Vector3(0.8, 1.65, -1.0), Vector3(-3.2, 0.8, 2.8)], ["front", Vector3(0.0, 1.65, -1.6), Vector3(0.8, 0.9, 3.0)],
	["front_right", Vector3(-0.6, 1.65, -0.6), Vector3(3.2, 0.8, 2.8)]]

var dir := ""


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameState.n["fire"] = 95.0
	GameState.n["handsFree"] = true
	GameState.g["fishBag"] = ["perch", "trout"]   # the pail stands there only with fish in it
	inn.find_children("*", "", true, false).filter(func(x): return x.has_method("sync_pail")).map(func(x): x.sync_pail())
	if not "--asleep" in OS.get_cmdline_user_args():   # the lit, swept room; --asleep: as the first night finds it
		for j in Wake.JOBS:
			Wake.inst.do_for_you(j)
		await get_tree().create_timer(6.0).timeout
		GameState.n["fire"] = 95.0
		GameState.g.shelves = null   # every food, not only the first night's
		get_tree().call_group("cooking", "show_shelves")
	if "--bare" in OS.get_cmdline_user_args():   # nothing left to cook
		GameState.g.pantry = {}
	player.global_position = inn.to_global(Vector3(2.0, 0.1, 5.0))
	player.hands.set_shown(false)
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		h.visible = false
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.fov = 70
	add_child(cam)
	cam.make_current()
	var views := VIEWS
	if OS.has_environment("QA_ROOM"):
		views = []
		for v in OS.get_environment("QA_ROOM").split(";"):
			var p := v.split("|")
			views.append([p[0], _v(p[1]), _v(p[2])])
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 6.6
		cam.near = 2.45   # below the rafters and the string lights
		cam.global_transform = inn.global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 4.7, 0))
		var sun := DirectionalLight3D.new()   # the fire alone leaves the corners black from up here
		sun.light_energy = 0.8
		sun.rotation = Vector3(-PI / 2, 0, 0)
		add_child(sun)
		await _snap("top")
		sun.queue_free()
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.03
	for v in views:
		cam.look_at_from_position(inn.to_global(v[1]), inn.to_global(v[2]))
		await _snap(v[0])
	get_tree().quit()


func _v(s: String) -> Vector3:
	var a := s.split_floats(",")
	return Vector3(a[0], a[1], a[2])


func _snap(file: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))
