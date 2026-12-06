extends Node
## Dev helper: `godot --path godot -- --inn --print-shots <dir>` lays a line of boot prints (alternating feet) and paw
## prints on the yard snow, saves a close-up, then quits.

var dir := ""


func _ready() -> void:
	GameState.n["day"] = 20.0
	NightClock.hold = 23.0
	await get_tree().create_timer(2.0).timeout
	var pr: NpcPrints = NpcPrints._inst
	for i in 8:
		var side := 1.0 if i % 2 == 0 else -1.0
		print(pr.print_at("boot", 9.0 + side * 0.1, 14.0 - i * 0.45, PI, side))
	for i in 6:
		print(pr.print_at("paw", 11.0 + (0.12 if i % 2 == 0 else -0.12), 14.0 - i * 0.4, PI, 1.0 if i % 2 == 0 else -1.0))
	var cam := Camera3D.new()
	get_parent().add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(10.0, 2.2, 15.5), Vector3(10.0, 0, 12.5))
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("prints.png"))
	print("saved prints")
	get_tree().quit()
