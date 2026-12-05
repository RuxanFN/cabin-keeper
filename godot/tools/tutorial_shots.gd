extends Node
## Dev helper: `godot --path godot -- --inn --tutorial-shots <existing dir>` saves the first tutorial card, the edge arrow (the
## door behind the keeper) and the Guide page. Added by Tutorial when the flag is given.

var dir := ""


func _snap(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func run() -> void:
	await get_tree().create_timer(2.0).timeout
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var inn: Node3D = get_parent().inn
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	get_tree().call_group("hud", "hide")
	player.global_position = inn.to_global(Vector3(2.4, 0.1, 6.5))
	player.rotation.y = 0.0   # facing the door
	await get_tree().create_timer(1.0).timeout
	await _snap("tut_card")
	player.rotation.y = PI * 0.8
	await get_tree().create_timer(0.5).timeout
	await _snap("tut_arrow")
	get_tree().call_group("hud", "show")
	var hud := get_tree().get_first_node_in_group("hud")
	hud.pause_menu.open()
	var guide: GuideScreen
	for c in hud.pause_menu.get_children():
		if c is GuideScreen:
			guide = c
	guide.open()
	await _snap("tut_guide")
	get_tree().quit()
