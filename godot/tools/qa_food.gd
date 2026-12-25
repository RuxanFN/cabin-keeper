extends Node
## Dev helper: `godot --path godot -- --inn --qa-food <dir>` (needs a window) shoots everything data/menus.gd sells as the keeper
## holds it (hold_<id>.png), a cup, a plate and a cone after a mouthful (bite_<id>.png), and at each food place the counter with
## its menu (counter_<place>.png) and the menu picked up (menu_<place>.png). QA_FOOD=hold|menus for one half, QA_ONLY=diner,pie for some.

var dir := ""


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	while get_parent().get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = get_parent().get_node("World")
	var half := OS.get_environment("QA_FOOD")
	if half != "hold":
		while w.road == null:
			await get_tree().process_frame
		w.keep_town = true
		w._stream(World.TOWN)
		while w.town == null:
			await get_tree().process_frame
	await get_tree().create_timer(5.0).timeout
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var only := OS.get_environment("QA_ONLY").split(",", false)
	GameState.g.coins = 12
	NightClock.hold = 16.0
	GameState.g.tutDone = true
	GameState.g.learned["notebook"] = true   # no hint card over the pictures
	GameState.n.wood = 0
	var town := w.town
	if half != "menus":
		for id: String in TownFood.HOLD:
			if not only.is_empty() and id not in only:
				continue
			GameState.g.food = []
			GameState.g.togo = []
			var it := Menus.item(id)
			TownFood.give(it if not it.is_empty() else {"id": id, "line": ""})
			await _snap("hold_" + id, 0.7)
			if not it.has("stock"):
				TownFood.inst._mouthful()
				await _snap("bite_" + id, 0.2)
				TownFood.inst._raise = 1.0
				await _snap("mouth_" + id, 0.1)
				TownFood.inst._raise = 0.0
	GameState.g.food = []
	GameState.g.togo = []
	if half != "hold":
		for n in CheckTownFood.AT:
			if not only.is_empty() and CheckTownFood.AT[n] not in only:
				continue
			var shop := town.get_node(n) as Node3D
			var c: FoodCounter = shop.food
			player.global_position = c.global_position + c.global_basis * Vector3(0.1, -0.9, 0.85)
			await get_tree().create_timer(1.0).timeout
			var d := c.global_position - player.global_position
			player.rotation.y = atan2(-d.x, -d.z)
			player.cam.rotation.x = -0.5
			await _snap("counter_" + CheckTownFood.AT[n], 1.0)
			c.pick_up()
			await _snap("menu_" + CheckTownFood.AT[n], 0.8)
			c.put_down()
	get_tree().quit()


func _snap(name: String, secs: float) -> void:
	await get_tree().create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("QA FOOD saved ", name)
