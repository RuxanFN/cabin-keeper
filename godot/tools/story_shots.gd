extends "res://tools/guest_shots.gd"
## Dev helper: `godot --path godot -- --inn --story-shots <existing dir>` seats a story traveler (thanks and gift), Mr. Flurry
## one after another in the armchair, then shows the visitors' shelf, the mantel, the sword and the painting. Added by Guests.


func _seat_one(d: Dictionary) -> Guest:
	var g := gs.add_guest(d, 0)
	g.avoid = null
	g.knock_at = 0.0
	await _wait(func(): return g.state == "knocking")
	gs.act(g)
	await _wait(func(): return g.state == "sitting")
	return g


func run() -> void:
	await get_tree().create_timer(1.5).timeout
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.n = GameState.fresh_night()
	get_tree().call_group("hud", "hide")
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = gs.to_global(Vector3(2, 0.3, 9.5))
	Engine.time_scale = 3.0
	var cam_from := Vector3(-0.6, 1.8, 0.4)
	var cam_to := Vector3(1.37, 1.35, -0.91)
	var w := await _seat_one(gs.traveler(1))
	w.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
	Engine.time_scale = 1.0
	await get_tree().create_timer(3.0).timeout
	await _snap("story_gift_thanks", cam_from, cam_to)
	Engine.time_scale = 4.0
	await get_tree().create_timer(14.0).timeout
	Engine.time_scale = 1.0
	await _snap("story_gift_given", cam_from, cam_to)
	gs.clear_guests()
	var flurry: Dictionary = {}
	for o in gs.story.SD.SPECIALS:
		if o.key == "snowman":
			flurry = gs.story.special_guest(o)
	Engine.time_scale = 3.0
	var f := await _seat_one(flurry)
	Engine.time_scale = 1.0
	gs.talk(f)
	await get_tree().create_timer(2.5).timeout
	await _snap("special_flurry", cam_from, cam_to)
	await get_tree().create_timer(5.0).timeout
	await _snap("special_flurry_gift", cam_from, cam_to)
	await _snap("visitors_shelf", Vector3(-1.6, 1.7, 1.2), Vector3(-3.98, 1.1, 2.35))
	gs.clear_guests()
	gs.story.add_keepsake("globe", "Ada")
	gs.story.add_keepsake("bird", "Test")
	gs.story.add_keepsake("star", "Test")
	await get_tree().create_timer(0.5).timeout
	await _snap("mantel_keepsakes", Vector3(0.0, 1.9, -0.2), Vector3(-0.3, 1.65, -2.43))
	var props: Node = gs.story.props
	GameState.g.sword = {"night": 1}
	GameState.g.painting = {"night": 1}
	props.hang_sword()
	props.hang_painting()
	await _snap("sword", Vector3(0.2, 1.9, -0.9), StoryProps.SWORD_AT)
	await _snap("painting", Vector3(2.6, 1.7, 0.6), StoryProps.PAINTING_AT + Vector3(0, -0.4, 0))
	get_tree().quit()
