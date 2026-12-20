extends Node
## Dev helper: `godot --path godot -- --inn --dent-shots <existing dir>` saves the wagon's crash damage (car_dents.gd) at the
## inn: every zone at levels 1 to 3 as dent_<zone>.png (three across), the fallen bumper, an open dented door, and the
## driver's view with the nose wrecked. Then it quits. It runs on your save's scratch copy of g.dents only.

var dir := ""
const VIEWS := {
	"front": [Vector3(1.9, 1.3, -4.4), Vector3(0, 0.6, -1.5)], "rear": [Vector3(-1.9, 1.3, 4.4), Vector3(0, 0.6, 1.5)],
	"left": [Vector3(-2.7, 1.2, -3.7), Vector3(-0.6, 0.6, -1.5)], "right": [Vector3(2.7, 1.2, -3.7), Vector3(0.6, 0.6, -1.5)],
	"side_left": [Vector3(-3.3, 1.2, -0.9), Vector3(-0.8, 0.65, 0)], "side_right": [Vector3(3.3, 1.2, -0.9), Vector3(0.8, 0.65, 0)],
	"rear_left": [Vector3(-2.8, 1.2, 3.6), Vector3(-0.6, 0.6, 1.5)], "rear_right": [Vector3(2.8, 1.2, 3.6), Vector3(0.6, 0.6, 1.5)]}


func _process(_dt: float) -> void:
	NightClock.hold = 13.0
	GameState.n["day"] = 13.0


func _grab() -> Image:
	for _i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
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
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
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
	door.rotation.y = car.DOOR_OPEN
	cam.look_at_from_position(car.to_global(Vector3(-3.0, 1.4, -1.2)), car.to_global(Vector3(-0.7, 0.8, 0.2)))
	(await _grab()).save_png(dir.path_join("dent_door.png"))
	door.rotation.y = shut
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)
	await get_tree().create_timer(4.0).timeout
	(await _grab()).save_png(dir.path_join("dent_driver.png"))
	GameState.g["dents"] = had
	get_tree().quit()
