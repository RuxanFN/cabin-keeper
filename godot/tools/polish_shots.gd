extends Node
## Dev helper: `godot --path godot -- --inn --polish-shots <dir>` saves close-ups of the 2.0 polish pass: wet boot marks by
## the door with the fire lit, low sun shafts in the room, a roof snow clump falling. Then quits.

var dir := ""


func _shot(cam: Camera3D, from: Vector3, at: Vector3, name: String, inn: Node3D) -> void:
	cam.look_at_from_position(inn.to_global(from), inn.to_global(at))
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name))
	print("saved ", name)


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	GameState.n["day"] = 20.0
	NightClock.hold = 23.0
	GameState.n["fire"] = 90.0
	await get_tree().create_timer(2.5).timeout
	var pl := get_tree().get_first_node_in_group("player")
	if pl:
		pl.process_mode = Node.PROCESS_MODE_DISABLED   # its camera would take the view back
	get_tree().root.find_child("HUD", true, false).visible = false
	for n in ["Hands", "Tutorial", "TutorialCard"]:
		var h := get_tree().root.find_child(n, true, false)
		if h and "visible" in h:
			h.visible = false
	var cam := get_viewport().get_camera_3d()   # the keeper's own (the game draws through it), moved by hand
	var wet: WetPrints = inn.get_node("WetPrints")
	for i in 7:
		var side := 1.0 if i % 2 == 0 else -1.0
		wet.mark("boot", 2.0 + side * 0.1, 2.7 - i * 0.38, PI, side)   # walking in from the door
	await _shot(cam, Vector3(1.0, 1.3, 0.4), Vector3(2.0, 0, 2.0), "wet_prints.png", inn)
	await _shot(cam, Vector3(-2.5, 1.5, 1.5), Vector3(0, 0.8, -2.6), "hearth.png", inn)
	for h in [16.6, 17.3]:   # a low afternoon sun through the windows
		NightClock.hold = h
		GameState.n["day"] = h
		await get_tree().create_timer(1.0).timeout
		var sky: NightSky = null
		for c in get_parent().get_children():
			if c is NightSky:
				sky = c
		print("SHAFT hour ", NightClock.sky_hour(), " sun y ", sky.sun_dir.y if sky else -9.0, " fog e ", sky.sun.light_volumetric_fog_energy if sky else -1.0, " room ", inn.get_node("RoomAir").visible)
		await _shot(cam, Vector3(-3.0, 1.5, 2.3), Vector3(1.0, 1.0, -2.0), "shafts_%d.png" % int(h * 10), inn)
	NightClock.hold = 23.0
	GameState.n["day"] = 20.0
	var rs: RoofSnow = inn.get_node("RoofSnow")
	for i in 6:
		rs.drop()
	await get_tree().create_timer(0.25).timeout
	await _shot(cam, Vector3(-7.5, 2.0, -6.0), Vector3(-4.0, 2.5, -3.0), "roof_snow.png", inn)
	get_tree().quit()
