extends Node
## Dev helper: `godot --path godot -- --inn --chop-shots <dir>` puts a log on the block, raises the axe, swings a perfect blow
## and saves frames of the split as the pieces fly and land (chop_<ms>.png), with the pad, then quits. mountain_inn.gd adds it.

var dir := ""


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name))
	print("saved ", name)


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var ch: Chopping = inn.get_node("Chopping")
	GameState.g["hasAxe"] = true
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	GameState.n["log"] = true
	NightClock.hold = 21.0
	var player: Node3D = get_parent().get_node("Player")
	await get_tree().create_timer(2.0).timeout
	ch.block_use()
	GameState.n["logKind"] = null
	var at := inn.to_global(Chopping.BLOCK + Vector3(0.75, 0, 0.75))
	player.global_position = Vector3(at.x, player.global_position.y, at.z)
	var to := inn.to_global(Chopping.BLOCK) - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.cam.rotation = Vector3(-0.55, 0, 0)
	await get_tree().create_timer(0.5).timeout
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the panels would cover the arms
		if not player.is_ancestor_of(c):
			c.visible = false
	ch.raise_axe(false)
	await get_tree().create_timer(0.4).timeout
	await _snap("chop_raised.png")
	ch.chop_now("perfect")
	var t0 := Time.get_ticks_msec()
	for ms in [60, 90, 110, 130, 150, 170, 190, 230, 300, 420, 600, 900, 1300, 1700]:
		while Time.get_ticks_msec() - t0 < ms:
			await get_tree().process_frame
		await _snap("chop_%04d.png" % ms)
	get_tree().quit()
