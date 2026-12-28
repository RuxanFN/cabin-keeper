extends Node
## `-- --inn --music-shots <dir>`: the guitar carried and played (guitar.gd), then each kind of plane, up close and as the keeper
## sees it from the yard with a banner (planes.gd). Then quits.

var dir := ""


func _ready() -> void:
	var main := get_parent()
	await get_tree().create_timer(8.0).timeout
	var player: Node3D = main.player
	var inn := main.get_node("Inn") as Node3D
	NightClock.hold = 12.0
	GameState.n["event"] = "clear"
	GameState.g.gifts["guitar"] = true
	player.global_position = inn.to_global(Vector3(0, 0.1, 9.0))
	player.hands.select_slot("guitar")
	await _save("guitar_held", 60)
	var guitar := get_tree().get_first_node_in_group("guitar") as Guitar
	guitar.start()
	await _save("guitar_open", 60)
	guitar.finger("G")
	await _save("guitar_g", 30)
	guitar._songbook()
	guitar.strum()
	await _save("guitar_strum", 4)
	guitar.finger("C")
	guitar._down = true
	guitar.sweep(2.4, 0.05)
	await _save("guitar_c", 40)
	guitar.wheel = 2
	guitar.finger("C#m")
	await _save("guitar_csm", 40)
	guitar.leave()
	GameState.g.gifts.erase("guitar")
	var planes := main.get_node("Planes") as Planes
	var cam := Camera3D.new()
	cam.fov = 68
	add_child(cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var eye := inn.to_global(Vector3(3, 1.7, 13.0))
	for i in 3:
		if not planes.flying.is_empty():
			planes.flying.at = INF
			planes._fly(0.0)
		planes.send(eye, Planes.ADS[i], Planes.KINDS[i])
		planes.flying.at = Planes.REACH - 10.0
		planes._fly(0.0)
		var ends: Array[Vector3] = planes.flying.plane.ends()
		var mid := ends[0].lerp(ends[1], 0.5)
		cam.look_at_from_position(eye, mid.lerp(planes.flying.plane.global_position, 0.5))
		cam.make_current()
		await _save("plane_%d" % i, 12)
		cam.fov = 25
		cam.look_at(planes.flying.plane.global_position + planes.flying.dir * 4.0)
		await _save("plane_%d_near" % i, 6)
		cam.fov = 68
	NightClock.hold = 24.0
	for i in 3:   # and by night, under their lights
		planes.flying.at = INF
		planes._fly(0.0)
		planes.send(eye, "", Planes.KINDS[i])
		planes.flying.at = Planes.REACH - 10.0
		planes.flying.plane._t = 0.0
		planes._fly(0.0)
		planes.set_process(false)   # held at the beacon's flash
		cam.look_at(planes.flying.plane.global_position)
		await _save("plane_night_%d" % i, 90 if i == 0 else 12)
		cam.fov = 14
		await _save("plane_night_%d_near" % i, 6)
		cam.fov = 68
	get_tree().quit()


func _save(shot: String, frames: int) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot + ".png"))
	print("saved ", shot)
