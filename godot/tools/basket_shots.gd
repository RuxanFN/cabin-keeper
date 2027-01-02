extends Node3D
## Dev helper: shopping off the shelves in the grocery alone (no world around it), filmed ten pictures a second.
## `godot --path godot res://tools/basket_shots.tscn -- --qa-basket <out dir> [till] [--kinds turnip,barley,corn,milk]`

var dir := ""
var _n := 0
var _rec := false
var _a := 0.0
var player: CharacterBody3D
var cart: ShopBasket


func _process(dt: float) -> void:
	_a += dt
	if _rec and _a > 0.09:
		_a = 0.0
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		if "big" not in OS.get_cmdline_user_args():
			im.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		im.save_jpg(dir.path_join("b%03d.jpg" % _n))
		_n += 1


func stand(at: Vector3, look: Vector3) -> void:
	player.global_position = at
	var d := look - (at + Vector3.UP * 1.62)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().create_timer(0.35).timeout


func idle() -> void:
	await get_tree().process_frame
	while cart.busy:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[a.find("--qa-basket") + 1]
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	GameState.g.coins = 20
	var kinds: Array = ShopBasket.LIST
	if "--kinds" in a:   # a later day, every recipe known
		kinds = Array(a[a.find("--kinds") + 1].split(","))
		GameState.g.tutDone = true
		GameState.g.night = 5
		for d in Recipes.RECIPES:
			GameState.g.up[d] = 1
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.2, 0.25, 0.35)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(1, 0.95, 0.88)
	e.environment.ambient_light_energy = 0.45
	add_child(e)
	var shop: Node3D = load("res://scenes/shop_grocery.tscn").instantiate()
	shop.kind = ""   # no clerk or timetable without the town
	add_child(shop)
	cart = ShopBasket.new()
	shop.add_child(cart)
	add_child(TownFood.new())
	var b := Guest.new()
	var C: Dictionary = TownFolk.CLERKS.grocery
	b.data = {"look": C.look, "key": C.key, "name": C.name, "role": C.role}
	add_child(b)
	b.build(true)
	b.remove_from_group("guests")
	b.position = Vector3(0.4, 0.35, -6.1)
	b.stand_still()
	cart.walt = b
	player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().create_timer(0.6).timeout
	_rec = true
	await stand(Vector3(0.5, 0.35, -1.15), Vector3(0.8, 0.75, -0.4))
	cart.take_basket()
	await idle()
	for k in kinds if not "till" in a else []:
		var at: Vector3 = ShopBasket.GOODS[k].at
		await stand({"potatoes": Vector3(-2.7, 0.35, -1.45), "carrots": Vector3(3.0, 0.35, -1.45), "flour": Vector3(-0.35, 0.35, -2.5), "oats": Vector3(-0.35, 0.35, -3.2)}.get(k, Vector3(-0.35 if at.x < 0.0 else 0.15, 0.35, at.z)), at)
		cart.take(k)
		await idle()
	if "till" in a:   # straight to the counter
		for k in kinds:
			cart.taken.append(k)
			cart.box.add(k, ShopBasket.over(k))
			await get_tree().create_timer(0.4).timeout
		cart._hands().select_slot("shopbasket")
	await stand(Vector3(0.5, 0.35, -4.05), Vector3(0.55, 1.5, -5.2))
	cart.pay()
	await idle()
	while cart.till and cart.till.state == "ring":
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	cart.pay()
	while cart.till and cart.till.state != "take":
		await get_tree().process_frame
	await get_tree().create_timer(3.6).timeout   # he stows the basket and waves
	cart.pay()
	await idle()
	await stand(Vector3(0.0, 0.35, -3.0), Vector3(0.0, 1.5, -0.2))
	_rec = false
	print("BASKET: coins %d, togo %s, bag %s, frames %d" % [GameState.g.coins, GameState.g.togo, GameState.g.bag, _n])
	get_tree().quit()
