extends Node
## Dev helper: `godot --path godot -- --inn --qa-food <dir>` (needs a window) shoots everything data/menus.gd sells as the keeper
## holds it (hold_<id>.png), a cup, a plate and a cone after a mouthful (bite_<id>.png), and at each food place the counter with
## its menu (counter_<place>.png) and the menu picked up (menu_<place>.png). QA_FOOD=hold|menus for one half, QA_ONLY=diner,pie for some.
## QA_FOOD=treats: the inn's own plates (treats.gd) instead, in the hands (treat_<k>.png) and eaten by a guest (lap_<k>.png).

var dir := ""


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	while get_parent().get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = get_parent().get_node("World")
	var half := OS.get_environment("QA_FOOD")
	if half in ["", "menus"]:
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
	if half == "treats":
		await _treats(only)
		get_tree().quit()
		return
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


func _treats(only: PackedStringArray) -> void:
	var gs := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var hands := TownFood.inst._hands()
	var cam := Camera3D.new()
	cam.fov = 50
	gs.inn.add_child(cam)
	GameState.n["fire"] = 95.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = gs.inn.to_global(Vector3(0.6, 0.1, 1.0))
	for k: String in Treats.KINDS:
		if not only.is_empty() and k not in only:
			continue
		GameState.n["treat"] = {"k": k, "left": 5, "q": "good"}
		hands.select_slot("treat")
		await _snap("treat_" + k, 0.9)
		GameState.n["treat"] = null
		var d := gs.generic_guest()
		d.look = {"coat": 0x3F5E4A, "tripo": ["chef", "musician", "santa", "granddaughter"][Treats.KINDS.keys().find(k) % 4]}
		var g := Guest.new()
		g.data = d
		gs.add_child(g)
		g.build()
		g.set_process(false)
		g.position = gs.seat(0).p
		g.rotation.y = gs.seat(0).ry
		g.pose_sit_blend(1.0, gs.seat(0).h)
		g.dish_key = k
		g.course = {"k": "meal", "item": k, "total": 18.0}
		g._bowl_at(gs.seat(0).h, k)
		cam.current = true
		var at := g.position + g.basis.z * 1.25 + g.basis.x * 0.55
		cam.look_at_from_position(gs.to_global(at + Vector3(0, 1.45, 0)), gs.to_global(g.position + Vector3(0, 0.9, 0)))
		for i in 150:
			g._eating(1.0 / 60.0, i / 60.0)
			if i == 80:
				await _snap("lap_" + k, 0.1)
		await _snap("lift_" + k, 0.1)
		cam.current = false
		player.cam.current = true
		g.queue_free()


func _snap(name: String, secs: float) -> void:
	await get_tree().create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("QA FOOD saved ", name)
