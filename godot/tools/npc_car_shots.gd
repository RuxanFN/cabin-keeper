extends Node
## Dev helper: `godot --path godot -- --inn --npc-car-shots <existing dir>` parks each of the four other-people's cars
## (npc_car_model.gd, blender/build_npc_cars.py) in turn at the inn by day and photographs it: front and rear three-quarters,
## side, a wheel in its arch and the passenger door open (clipping hunt). Then all three lay-by slots filled. Writes
## npc_sheet.png (half size) too, then quits.

var dir := ""
var _sheet: Image
var _n := 0
var _cam: Camera3D
const KINDS := ["wagon", "sedan", "pickup", "hatch"]
## name: [eye, look-at] in the car's own space (Godot axes: +X right, +Y up, -Z forward)
const VIEWS := {
	"front": [Vector3(3.6, 1.5, -4.6), Vector3(0, 0.75, 0)],
	"rear": [Vector3(-3.4, 1.7, 4.8), Vector3(0, 0.75, 0)],
	"side": [Vector3(6.2, 1.1, 0.2), Vector3(0, 0.75, 0)],
	"wheel": [Vector3(2.0, 0.55, -2.2), Vector3(0.8, 0.4, -1.3)],
	"driver": [Vector3(-1.5, 1.45, -2.3), Vector3(-0.1, 1.1, 0.2)],
	"beside": [Vector3(-2.4, 1.3, 0.0), Vector3(-0.2, 1.05, 0.2)],
	"door": [Vector3(2.9, 1.5, 0.6), Vector3(0.7, 0.8, -0.3)],
}


func _process(_dt: float) -> void:
	NightClock.hold = 13.0
	GameState.n["day"] = 13.0


func _snap(name: String) -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD and the keeper's hands (a layer under Hands) come up late
		c.visible = false
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360)
	_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % 7) * 640, (_n / 7) * 360))
	_n += 1
	print("saved ", name)


func _ready() -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	_sheet = Image.create(640 * 7, 360 * 5, false, Image.FORMAT_RGBA8)
	await get_tree().create_timer(3.0).timeout
	var dw: Node = get_tree().root.find_child("Driveway", true, false)
	if dw == null:
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			if n.has_method("park") and "guest_cars" in n:
				dw = n
				break
	var model := load("res://scripts/npc_car_model.gd")
	_cam = Camera3D.new()
	_cam.fov = 55
	get_tree().current_scene.add_child(_cam)
	_cam.make_current()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind in KINDS:
		model.next_kind = kind
		var c: Node3D = dw.park(0)
		c.set_process(false)
		c.set_physics_process(false)
		c.global_position -= -c.global_basis.z * 4.5   # backed out of its slot onto the open lane, room round it
		var t0 := Time.get_ticks_usec()
		CarRider.seat(CarRider.made_up(rng).instantiate(), c.get_node("Model"))
		CarRider.seat(CarRider.made_up(rng).instantiate(), c.get_node("Model"), 1)
		print("two riders: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		await get_tree().process_frame
		for v in VIEWS:
			if v == "door":
				c._doors[1].rotation.y = c.DOOR_OPEN
			_cam.look_at_from_position(c.to_global(VIEWS[v][0]), c.to_global(VIEWS[v][1]))
			await _snap("%s_%s" % [kind, v])
		dw.guest_cars.erase(c)
		c.queue_free()
		await get_tree().process_frame
	for k in 3:   # the lay-by full: three kinds side by side
		model.next_kind = KINDS[k + 1]
		dw.park(k)
	model.next_kind = ""
	var c0: Node3D = dw.guest_cars[1]
	_cam.look_at_from_position(c0.to_global(Vector3(-2.0, 2.4, 7.5)), c0.to_global(Vector3(0, 0.6, -0.5)))
	await _snap("layby")
	_sheet.save_png(dir.path_join("npc_sheet.png"))
	get_tree().quit()
