extends Node
## Dev helper: `godot --path godot -- --inn --hud-shots <existing dir>` saves the HUD normal, with the survival warnings and low bars,
## and hidden with H. Added by Hud when the flag is given.

var dir := ""


func _snap(name: String) -> void:
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func run() -> void:
	await get_tree().create_timer(3.0).timeout
	var hud: Node = get_parent()
	GameState.g["hasAxe"] = true
	GameState.g["hasShovel"] = true
	GameState.n["day"] = 20.0
	GameState.n["time"] = 120.0
	await _snap("hud_normal")
	GameState.n["fire"] = 15.0
	GameState.n["body"] = 20.0
	GameState.n["cabin"] = 25.0
	await _snap("hud_low")
	hud.toggle_ui(true)
	await _snap("hud_hidden")
	hud.toggle_ui(false)
	hud.pause_menu.open()
	await _snap("hud_pause")
	hud.pause_menu._show_settings(true)
	await _snap("hud_settings")
	hud.pause_menu.close()
	get_tree().quit()
