extends "res://tools/guest_shots.gd"
## Dev helper: `godot --path godot -- --inn --ice-shots <existing dir>`: Old Halvard on night 2 lends his ice pick, the pond is broken open in three
## hits seen through the keeper's eyes (a strip of frames each), the list on Biscuit's slip, a cast, and the pick given back.

var player: Node3D


func _see(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(name_ + ".jpg"), 0.9)


func _strip(name_: String, frames: int, every := 3) -> void:
	for i in frames:
		for j in every:
			await get_tree().process_frame
		await _see("%s_%02d" % [name_, i])


func _stand(at: Vector3, look: Vector3) -> void:
	player.global_position = gs.to_global(at)
	var d := gs.to_global(look) - (player.global_position + Vector3.UP * 1.6)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func run() -> void:
	await get_tree().create_timer(2.0).timeout
	GameState.g = GameState.fresh_game()
	GameState.g.merge({"night": 2, "tutDone": true, "tutStep": 3, "wishTutDone": true, "learned": {"bed": true, "warm": true, "wood": true}}, true)
	GameState.n = GameState.fresh_night()
	player = get_tree().get_first_node_in_group("player")
	gs.reset_guests()
	var hal: Guest = gs.guests[0]
	print("first at the door on night 2: ", hal.data.name)
	Engine.time_scale = 3.0
	hal.knock_at = 0.0
	await _wait(func(): return hal.state == "knocking")
	gs.act(hal)
	await _wait(func(): return hal.state == "sitting")
	Engine.time_scale = 1.0
	_stand(Vector3(-0.2, 0.1, 0.9), hal.position + Vector3(0, 1.3, 0))
	gs.talk(hal)
	await get_tree().create_timer(2.0).timeout
	await _see("talk_0")
	for i in 40:
		if gs.convo.on:
			gs.convo.advance()
			await get_tree().create_timer(0.12).timeout
			if gs.convo.opts != null:
				await _see("talk_ask")
			if GameState.g.icePick == "lent" and not FileAccess.file_exists(dir.path_join("talk_lent.jpg")):
				await get_tree().create_timer(0.6).timeout
				await _see("talk_lent")
	var ice: PondIce = (get_tree().get_first_node_in_group("pond") as Pond).ice
	_stand(Vector3(Pond.DOCK_X, 0.15, Pond.DOCK1 + 0.45), Vector3(Pond.HOLE.x, 0.0, Pond.HOLE.y + 0.1))
	await get_tree().create_timer(1.5).timeout
	await _see("ice_0")
	for k in 3:
		ice.swing()
		await _strip("hit%d" % (k + 1), 26)
		await get_tree().create_timer(0.8).timeout
		await _see("ice_%d" % (k + 1))
	await _strip("sink", 14, 20)
	await get_tree().create_timer(3.0).timeout
	await _see("ice_open")
	GameState.g.hasRod = true
	await get_tree().create_timer(1.0).timeout
	await _see("rod")
	ice.pond.fishing.press_or_cast()
	await get_tree().create_timer(2.2).timeout
	await _see("cast")
	ice.pond.fishing.stop()
	GameState.g.fish.total = 1
	_stand(Vector3(-0.2, 0.1, 0.9), hal.position + Vector3(0, 1.3, 0))
	await get_tree().create_timer(1.2).timeout
	await _see("give_back")
	gs.talk(hal)
	for i in 12:
		if gs.convo.on:
			gs.convo.advance()
			await get_tree().create_timer(0.15).timeout
	await get_tree().create_timer(1.5).timeout
	await _see("given")
	print("pick ", GameState.g.icePick, ", ice ", GameState.g.ice)
	get_tree().quit()
