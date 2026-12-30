extends Node
## Dev helper: `godot --path godot -- --inn --dent-shots <existing dir>` saves the pickup's crash damage (car_dents.gd) at the
## inn: every zone at levels 1 to 3 as dent_<zone>.png (three across), the fallen bumper, an open dented door, and the
## driver's view with the nose wrecked. Then it quits. It runs on your save's scratch copy of g.dents only.

var dir := ""
var _hour := 13.0
const VIEWS := {
	"front": [Vector3(1.9, 1.5, -4.6), Vector3(0, 0.75, -1.5)], "rear": [Vector3(-1.9, 1.5, 5.1), Vector3(0, 0.75, 2.0)],
	"left": [Vector3(-2.8, 1.4, -3.8), Vector3(-0.6, 0.75, -1.5)], "right": [Vector3(2.8, 1.4, -3.8), Vector3(0.6, 0.75, -1.5)],
	"side_left": [Vector3(-3.4, 1.4, -0.9), Vector3(-0.8, 0.8, 0.1)], "side_right": [Vector3(3.4, 1.4, -0.9), Vector3(0.8, 0.8, 0.1)],
	"rear_left": [Vector3(-2.9, 1.4, 4.3), Vector3(-0.6, 0.75, 2.0)], "rear_right": [Vector3(2.9, 1.4, 4.3), Vector3(0.6, 0.75, 2.0)]}


func _process(_dt: float) -> void:
	NightClock.hold = _hour
	GameState.n["day"] = _hour


func _grab(small := true) -> Image:
	for _i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if small:
		img.resize(800, 450)
	return img


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	var d: CarDents = car.get_children().filter(func(c): return c is CarDents)[0]
	var had: Dictionary = d.levels().duplicate()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	pl.hands.set_shown(false)
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	if OS.has_environment("QA_DENT_TIME"):
		await _time(d)
		return
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	if OS.has_environment("QA_DENT_CRASH"):
		await _crash(car, pl, cam)
		get_tree().quit()
		return
	if OS.has_environment("QA_DENT_GLASS"):
		await _glass(car, pl, cam)
		get_tree().quit()
		return
	if OS.has_environment("QA_DENT_ZONE"):   # one zone (or several, with commas) close up at each level, by day and at night
		for z in OS.get_environment("QA_DENT_ZONE").split(","):
			await _zone(car, cam, z)
		get_tree().quit()
		return
	for z in VIEWS:
		var row := Image.create(2400, 450, false, Image.FORMAT_RGBA8)
		for l in [1, 2, 3]:
			GameState.g["dents"] = {z: l}
			d._show()
			cam.current = true
			cam.look_at_from_position(car.to_global(VIEWS[z][0]), car.to_global(VIEWS[z][1]))
			row.blit_rect(await _grab(), Rect2i(0, 0, 800, 450), Vector2i((l - 1) * 800, 0))
		row.save_png(dir.path_join("dent_%s.png" % z))
	GameState.g["dents"] = {"front": 3, "side_left": 3, "left": 3, "right": 3}
	d._show()
	d._drop("front")
	await get_tree().create_timer(2.5).timeout
	cam.look_at_from_position(car.to_global(Vector3(2.6, 2.0, -6.0)), car.to_global(Vector3(0, 0.3, -2.0)))
	(await _grab()).save_png(dir.path_join("dent_fallen.png"))
	var door: Node3D = car.get_node("Model").find_child("DoorL")
	var shut := door.rotation.y
	door.rotation.y = CarClimb.OPEN
	cam.look_at_from_position(car.to_global(Vector3(-3.0, 1.4, -1.2)), car.to_global(Vector3(-0.7, 0.8, 0.2)))
	(await _grab()).save_png(dir.path_join("dent_door.png"))
	door.rotation.y = shut
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)
	await get_tree().create_timer(4.0).timeout
	(await _grab()).save_png(dir.path_join("dent_driver.png"))
	GameState.g["dents"] = had
	get_tree().quit()


## QA_DENT_TIME=1: how long a knock holds the game up. Each part of it in ms, then the longest frames after real hits.
func _time(d: CarDents) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ms := func(what: String, f: Callable) -> void:
		var t := Time.get_ticks_usec()
		f.call()
		print("DENT %s %.1f ms" % [what, (Time.get_ticks_usec() - t) / 1000.0])
	ms.call("save_snow", func(): get_tree().call_group("snow", "save_snow"))
	ms.call("save_game (scratch: no picture)", func(): GameState.save_game())
	for i in 2:
		GameState._thumb_at = -1e9
		GameState._scratch = false   # the picture only; save_path stays the scratch one
		ms.call("save picture", func(): GameState._save_thumb())
		GameState._scratch = true
		await get_tree().create_timer(1.0).timeout
	var pipes := func() -> int:
		return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	await get_tree().create_timer(6.0).timeout   # the world still streams in before this
	GameState.g["dents"] = {}
	d._show()
	for z in ["", "", "", "left", "left", "side_left", "rear", "rear", "rear", "front", "front", "front", ""]:   # "": nothing hit, to compare
		var had: int = pipes.call()
		var t := Time.get_ticks_usec()
		if z != "":
			GameState._thumb_at = -1e9   # as in a real game: a picture is due, and only _scratch holds it back
			GameState._scratch = false
			d.hit(z)
			GameState._scratch = true
		var own := (Time.get_ticks_usec() - t) / 1000.0
		var all := []
		for _i in 90:
			t = Time.get_ticks_usec()
			await get_tree().process_frame
			all.append(snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1))
		var first := all.slice(0, 5)
		all.sort()
		print("DENT %s level %d: hit() %.1f ms, first frames %s, longest %s, median %.1f, pipelines %d" % [z if z else "(idle)", d.level(z) if z else 0, own, first, all.slice(-2), all[45], pipes.call() - had])
	get_tree().quit()


## QA_DENT_GLASS=1: only the windshield's three stages, from the driver's seat and from outside, by day and at night.
func _glass(car: VehicleBody3D, pl: Node3D, cam: Camera3D) -> void:
	var d: CarDents = car.get_children().filter(func(c): return c is CarDents)[0]
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)
	await get_tree().create_timer(3.0).timeout
	car.parts.dust(0.0, car.parts._panes[0])
	for hour in [13.0, 21.0]:
		_hour = hour
		await get_tree().create_timer(0.5).timeout
		for l in [1, 2, 3]:
			GameState.g["dents"] = {"front": l}
			d._show()
			car.cockpit.cam.current = true
			(await _grab(false)).save_png(dir.path_join("glass_%d_%d_seat.png" % [hour, l]))
			cam.look_at_from_position(car.to_global(Vector3(1.1, 1.75, -2.1)), car.to_global(Vector3(0.3, 1.2, -0.5)))
			cam.current = true
			(await _grab(false)).save_png(dir.path_join("glass_%d_%d_out.png" % [hour, l]))


## QA_DENT_CRASH=time: drives her into a wall for real once the town and the static merge are in, and prints the frames after
## the knock; "coast" is the same drive with nothing in the way. QA_DENT_CRASH=shots: the same in pictures.
func _crash(car: VehicleBody3D, pl: Node3D, cam: Camera3D) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)
	await get_tree().create_timer(3.5).timeout
	var timed := OS.get_environment("QA_DENT_CRASH") == "time"
	var t0 := Time.get_ticks_msec()
	var calm := 0
	while calm < 240 and Time.get_ticks_msec() - t0 < 90000:   # 240 frames running with nothing long among them
		var f := Time.get_ticks_usec()
		await get_tree().process_frame
		calm = calm + 1 if Time.get_ticks_usec() - f < 22000 else 0
	print("DENT settled after %.1f s, calm %d" % [(Time.get_ticks_msec() - t0) / 1000.0, calm])
	var home := car.global_transform
	var wall := StaticBody3D.new()
	var sh := CollisionShape3D.new()
	sh.shape = BoxShape3D.new()
	sh.shape.size = Vector3(8, 5, 1)
	wall.add_child(sh)
	get_tree().current_scene.add_child(wall)
	for run in (["coast", "crash", "coast", "crash", "crash"] if timed else ["out", "lamp"]):
		var d: CarDents = car.dents
		GameState.g["dents"] = {"left": 1} if run == "lamp" else {}
		wall.global_transform = home * Transform3D(Basis.IDENTITY, Vector3(-4.6 if run == "lamp" else 0.0, 40.0 if run == "coast" else 1.0, -5.5))
		d._show()
		car.global_transform = home
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		await get_tree().create_timer(2.3).timeout
		GameState._thumb_at = -1e9
		GameState._scratch = false   # as in a real game: a save picture is due
		car.linear_velocity = -car.global_basis.z * 14.0
		d._past.clear()
		var from := d.levels().duplicate()
		t0 = Time.get_ticks_msec()
		var all := []
		var knock := -1
		while Time.get_ticks_msec() - t0 < (1400 if timed else 3000) and (timed or knock < 0):
			var f := Time.get_ticks_usec()
			await get_tree().process_frame
			all.append(snappedf((Time.get_ticks_usec() - f) / 1000.0, 0.1))
			if knock < 0 and d.levels() != from:
				knock = all.size() - 1
		GameState._scratch = true
		if timed:
			var near := all.slice(maxi(0, knock - 2), knock + 6)
			all.sort()
			print("DENT %s %s: round the knock %s, longest %s, median %.1f" % [run, d.levels(), near, all.slice(-4), all[all.size() / 2]])
			continue
		print("DENT %s %s" % [run, d.levels()])
		if run != "seat":
			var side := -1.0 if run == "lamp" else 1.0
			cam.look_at_from_position(car.to_global(Vector3(1.9 * side, 1.15, -3.5)), car.to_global(Vector3(0.25 * side, 0.75, -1.8)))
			cam.current = true
		for i in 3:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("crash_%s_%d.png" % [run, i]))
			await get_tree().create_timer(0.1).timeout
		car.cockpit.cam.current = true


func _zone(car: VehicleBody3D, cam: Camera3D, z: String) -> void:
	cam.current = true
	for hour in [13.0, 21.0]:
		_hour = hour
		car.driving = hour > 20.0   # the tail lamps light only with someone in her
		car._set_lights(hour > 20.0)
		car.driving = false
		await get_tree().create_timer(1.0).timeout
		for l in [0, 1, 2, 3]:
			GameState.g["dents"] = {z: l} if l else {}
			car.dents._show()
			for side in [1.0, -1.0]:
				var at: Vector3 = CarDents.SPOTS[z]
				var from: Vector3 = at + Vector3(at.x * 1.6 + side * (0.9 if absf(at.x) < 0.5 else 0.0), 0.55, signf(at.z) * 2.0 + (0.0 if absf(at.x) < 0.5 else side * 0.7))
				cam.look_at_from_position(car.to_global(from), car.to_global(at * Vector3(0.8, 1.05, 0.85)))
				(await _grab(false)).save_png(dir.path_join("%s_%d_%d_%s.png" % [z, hour, l, "a" if side > 0 else "b"]))
