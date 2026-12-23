extends Node
## Dev helper: `godot --path godot -- --inn --winter-shots <dir> [--event fog]`: the inn from the yard and the lane on nights 1, 11 and
## 21 (Winter), and each of the solstice's things from close by. The banks keep the depth of the night the scene loaded in.

var dir := ""
var cam: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(5.0).timeout.connect(_go)


func _snap(name: String, at: Vector3, look: Vector3, fov := 60.0) -> void:
	var inn := get_parent().get_node("Inn") as Node3D
	cam.fov = fov
	cam.global_position = inn.to_global(at)
	cam.look_at(inn.to_global(look))
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	GameState.g["tutDone"] = true
	(get_tree().get_first_node_in_group("hud") as CanvasLayer).hide()
	(get_tree().get_first_node_in_group("player").hands as Hands).set_shown(false)
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	var w := get_tree().get_first_node_in_group("winter") as Winter
	for n in [1, 11, 21]:
		GameState.g.night = n
		w.refresh()
		await get_tree().create_timer(0.6).timeout
		await _snap("w%02d_a_yard" % n, Vector3(-0.5, 1.65, 13.5), Vector3(0.0, 2.3, 0))
		await _snap("w%02d_b_eave" % n, Vector3(-3.4, 1.65, 7.6), Vector3(-1.5, 2.5, 4.5))
		await _snap("w%02d_c_lane" % n, Vector3(6.0, 1.9, 24.0), Vector3(0.5, 2.4, 3.0))
	await _snap("z_gate", Vector3(2.6, 1.3, 13.8), Vector3(2.5, 0.3, 11.5), 45)
	await _snap("z_icelantern", Vector3(1.9, 0.75, 12.7), Vector3(1.28, 0.15, 11.75), 35)
	await _snap("z_sheaf", Vector3(3.7, 1.7, 8.6), Vector3(5.0, 1.0, 6.5), 50)
	await _snap("z_garland", Vector3(0.4, 1.65, 7.4), Vector3(0.0, 2.2, 5.2), 50)
	await _snap("z_window_out", Vector3(-1.3, 1.6, 5.0), Vector3(-1.7, 1.5, 3.0), 50)
	await _snap("z_window_in", Vector3(-1.0, 1.6, 1.2), Vector3(-1.7, 1.45, 2.9), 50)
	await _snap("z_window_left", Vector3(-2.3, 1.6, 0.7), Vector3(-3.95, 1.55, 0.3), 50)
	await _snap("z_window_right", Vector3(2.4, 1.6, -1.6), Vector3(3.95, 1.45, -1.9), 50)
	await _snap("z_path", Vector3(2.4, 1.65, 11.0), Vector3(2.2, 0.6, 5.0), 65)
	await _snap("z_star", Vector3(-3.5, 3.2, 9.0), Vector3(-2.3, 5.5, 0.0), 40)
	get_tree().quit(0)
