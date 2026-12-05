extends "res://tools/guest_shots.gd"
## Dev helper: `godot --path godot -- --inn --quest-shots <existing dir>` seats Bram in the armchair with his "!" up, then opens
## his first quest conversation: close-ups of the mark and of the subtitles with the reply choice. Added by Guests.


func run() -> void:
	await get_tree().create_timer(1.5).timeout
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.n = GameState.fresh_night()
	get_tree().call_group("hud", "hide")
	var g := gs.add_guest(gs.unique_guest(gs.QD.UNIQUES[0]), 0)
	g.avoid = null
	g.knock_at = 0.0
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = gs.to_global(Vector3(2, 0.3, 9.5))
	Engine.time_scale = 3.0
	await _wait(func(): return g.state == "knocking")
	gs.act(g)
	await _wait(func(): return g.state == "sitting")
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0).timeout
	await _snap("quest_mark", Vector3(-0.6, 1.8, 0.4), Vector3(1.37, 1.45, -0.91))
	gs.talk(g)
	await get_tree().create_timer(4.0).timeout
	await _snap("convo_line", Vector3(0.2, 1.55, -0.1), Vector3(1.37, 1.0, -0.91))
	while gs.convo.opts == null and gs.convo.on:
		gs.convo.advance()
		await get_tree().create_timer(0.3).timeout
	await _snap("convo_ask", Vector3(0.2, 1.55, -0.1), Vector3(1.37, 1.0, -0.91))
	get_tree().quit()
