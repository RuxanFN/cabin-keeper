extends Node
## `godot_console --path godot -- --inn --qa-town <dir> --qa-garage`: at the wheel, the map on the screen on Main Street, by the ski hill and
## in the east of town, then the wagon in Hollis's bay: his list, his paint page, and the list back after. Saved as garage_<view>.png.

var dir := ""


func _save(view: String) -> void:
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/garage_%s.png" % [dir, view])
	print("QA GARAGE %s, menu %s" % [view, GameState.ui_open])


func _press(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)


func run(w: World) -> void:
	NightClock.hold = 15.0
	get_tree().get_first_node_in_group("hud").visible = true   # qa_town.gd hides it for its own pictures
	GameState.g.hasMap = true
	GameState.g.coins = 200
	var car := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var garage: Garage = w.town.get_node("Gas").garage
	car.interact(player)
	await get_tree().create_timer(6.0).timeout
	var town: Transform3D = w.road.global_transform * w.road.town_at
	var ski := MapSites.at("ski")
	for v in [["map_main", town * Vector3(0, 0.6, 2)], ["map_ski", w.road.to_global(Vector3(ski.x, 16.5, ski.y))], ["map_east", town * Vector3(140, 0.6, 8)]]:
		car.global_position = v[1]
		car.linear_velocity = Vector3.ZERO
		await get_tree().create_timer(1.5).timeout
		_press(KEY_M)
		await _save(v[0])
		_press(KEY_M)
		await get_tree().process_frame
	garage._dents(car).levels()["front"] = 2
	garage._dents(car)._show()
	var spot := garage._spot
	car.global_transform = Transform3D(spot.global_basis.orthonormalized(), spot.global_position + Vector3.UP * 0.45)
	car.linear_velocity = Vector3.ZERO
	await get_tree().create_timer(4.0).timeout
	await _save("list")
	var hud = get_tree().get_first_node_in_group("hud")
	for it in hud._items:
		if it.id == "looks":
			hud._buy("Hollis Garage", it)
			break
	await get_tree().create_timer(1.5).timeout
	await _save("paint")
	for c in garage.get_children():
		if c is DecorScreen:
			c.set_tab("cardash")
			await get_tree().create_timer(1.5).timeout
			await _save("dash")
			c.close()
	await get_tree().create_timer(0.5).timeout
	await _save("list_again")
	for it in hud._items:
		if it.id == "repair":
			hud._buy("Hollis Garage", it)
			break
	await get_tree().create_timer(4.5).timeout
	await _save("mended")
