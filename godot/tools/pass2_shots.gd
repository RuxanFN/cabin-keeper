extends Node
## Dev helper: `godot --path godot --screen 1 --audio-driver Dummy -- --inn --pass2-shots <dir> [--hour 17.8]` saves one shot of each
## graphics-pass-2 piece (`--sky-only`: just the four sky shots; window snow, wool, curtains in a draught, footprint shade, pine puffs, icicle drips) and quits.
## Added by mountain_inn.gd; positions are in the Inn node's space.

var dir := ""
var cam: Camera3D


func _shot(name: String, at: Vector3, look: Vector3, wait := 3) -> void:
	var inn := get_parent().get_node("Inn") as Node3D
	cam.global_position = inn.to_global(at)
	cam.look_at(inn.to_global(look))
	for f in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--clear"):   # clear weather: golden hour at full strength
		NightSky.cloud_hold = 0.0
	await get_tree().create_timer(6.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var player := get_tree().get_first_node_in_group("player") as Node3D
	cam = Camera3D.new()
	cam.fov = 60
	get_tree().root.add_child(cam)
	cam.make_current()
	await _shot("sky", Vector3(0, 1.7, 9), Vector3(6, 9, 30), 3)   # the volumetric clouds: up over the yard
	await _shot("view", Vector3(0, 1.6, 20), Vector3(0, 5.5, -30), 3)   # the dusk view toward the cabin and range
	await _shot("sky_low", Vector3(0, 1.7, 9), Vector3(-30, 7, 30), 3)
	await _shot("sky_up", Vector3(0, 1.7, 9), Vector3(0.4, 60, 10), 3)   # straight up: clouds overhead too
	await _shot("sky_hi", Vector3(0, 1.7, 14), Vector3(20, 30, 50), 3)   # 45 degrees up, away from the cabin
	if OS.get_cmdline_user_args().has("--sky-only"):
		get_tree().quit()
		return
	await _shot("sill_front", Vector3(-1.7, 1.55, 4.7), Vector3(-1.7, 1.2, 3.1))
	await _shot("sill_left", Vector3(-6.0, 1.6, 0.3), Vector3(-4.1, 1.15, 0.3))
	await _shot("sill_right", Vector3(6.0, 1.6, -1.9), Vector3(4.1, 1.2, -1.9))
	await _shot("sill_front_close", Vector3(-1.2, 1.4, 4.0), Vector3(-1.5, 1.1, 3.1))
	# the wool: the bed's quilt and pillows
	var bed := inn.find_child("Item_bed", true, false) as Node3D
	var bp := inn.to_local(bed.global_position)
	await _shot("wool_bed", bp + Vector3(1.9, 1.5, 0.2), bp + Vector3(0, 0.5, 0.2))
	await _shot("wool_bed2", bp + Vector3(-1.9, 1.3, 0.5), bp + Vector3(0, 0.5, 0.0))
	# the curtains: still, then a gust through the open door
	var stir: CurtainStir = inn.dress.stir
	await _shot("curtains_still", Vector3(-1.2, 1.5, 0.6), Vector3(-1.7, 1.2, 2.74))
	stir._v = 14.0
	await _shot("curtains_draught", Vector3(-1.2, 1.5, 0.6), Vector3(-1.7, 1.2, 2.74), 8)
	stir._v = 0.0
	stir.draught = 0.0
	await _shot("curtains_a", Vector3(0.9, 1.5, 2.45), Vector3(-1.7, 1.4, 2.6), 4)
	stir._v = 14.0
	await _shot("curtains_b", Vector3(0.9, 1.5, 2.45), Vector3(-1.7, 1.4, 2.6), 5)
	# footprints at a low sun
	var trails := get_parent().get_node("SnowTrails") if get_parent().has_node("SnowTrails") else null
	if trails == null:
		for c in get_parent().get_children():
			if c is SnowTrails:
				trails = c
	if trails:
		for i in 10:
			trails.stamp("boot", NpcPrints.PADS.boot, -1.0 + i * 0.4, 7.6 + sin(i) * 0.1, 0.0, 1.0 if i % 2 == 0 else -1.0)
		await get_tree().process_frame
		await _shot("prints", Vector3(0.3, 0.55, 8.9), Vector3(0.6, 0.0, 7.5), 6)
		await _shot("prints_far", Vector3(-3.0, 1.2, 9.4), Vector3(0.8, 0.0, 7.5), 3)
	# snow shaken off the pines
	var pp := inn.find_child("PinePuffs", true, false) as PinePuffs
	var from := inn.to_local(player.global_position) if player else Vector3(0, 0, 8)
	var near := []
	for i in pp.trees.size():
		if pp.trees[i][0].distance_to(from) < 24.0 and pp.trees[i][0].distance_to(from) > 11.0 and pp.trees[i][0].z > 12.0:
			near.append(i)
	for k in mini(3, near.size()):
		pp.shake(near[k], 0.0)
		pp.shake(near[k], 0.0)
	var c0: Vector3 = pp.trees[near[0]][0]
	print("pines near ", near.size(), " from ", from, " tree ", c0)
	await get_tree().create_timer(0.7).timeout   # by the clock: a frame can take long here, and a puff lives 2.4 s
	await _shot("pine_puffs", from + Vector3(0, 1.6, 3.0), c0, 1)
	# icicle drips: one bead swelling, one drop on its way and a wet patch where one landed
	var dr := inn.find_child("IcicleDrips", true, false) as IcicleDrips
	var d0: Dictionary = dr.drippers[4]
	d0.state = 1
	d0.t = IcicleDrips.FORM * 0.98
	d0.bead.visible = true
	var tip: Vector3 = inn.to_local(d0.tip)
	print("drippers ", dr.drippers.size(), " tips ", dr.drippers.map(func(d): return inn.to_local(d.tip)))
	await _shot("drip_bead", tip + Vector3(0.45, -0.1, 0.45), tip + Vector3(0, -0.04, 0), 4)
	if dr.drippers.size() > 5:
		var d1: Dictionary = dr.drippers[5]
		d1.state = 2
		d1.v = 6.0
		d1.bead.visible = true
		d1.bead.global_position = d1.tip + Vector3(0, -0.5, 0)
		await get_tree().create_timer(0.6).timeout
		var fl: Vector3 = inn.to_local(Vector3(d1.tip.x, d1.floor_y, d1.tip.z))
		await _shot("drip_wet", fl + Vector3(0.0, 0.5, 0.7), fl, 8)
	get_tree().quit()
