extends Node
## Dev helper: the first night's jobs in the inn, done one after another and filmed ten pictures a second.
## `godot --path godot -- --inn --wake-shots <out dir>`

var dir := ""
var _n := 0
var _rec := ""
var _a := 0.0
var player: CharacterBody3D
var inn: Node3D


func _process(dt: float) -> void:
	_a += dt
	if _rec != "" and _a > 0.095:
		_a = 0.0
		var name_ := "%s%03d.jpg" % [_rec, _n]
		_n += 1
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		im.save_jpg(dir.path_join(name_))


func stand(at: Vector3, look: Vector3, secs := 0.4) -> void:
	player.global_position = inn.to_global(at)
	var d := inn.to_global(look) - (player.global_position + Vector3.UP * 1.62)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(secs)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func idle() -> void:
	await get_tree().process_frame
	while Wake.inst.busy or HandMove.running > 0:
		await get_tree().process_frame
	await wait(0.3)


func press(down: bool) -> void:
	player.e_tool = down
	if down:
		Input.action_press("interact")
	else:
		Input.action_release("interact")


func _ready() -> void:
	inn = get_parent().get_node("Inn")
	player = get_parent().get_node("Player")
	await wait(3.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(false)
	var w := Wake.inst
	_rec = "a"
	await stand(Vector3(2.0, 0.0, 4.4), Vector3(1.8, 1.0, 0.0), 0.3)
	inn.get_node("Fire").set_door(true)
	await wait(2.6)
	get_tree().get_first_node_in_group("cat").pet()
	inn.get_node("Fire").set_door(false)
	_rec = "b"
	await stand(Vector3(0.75, 0.0, -0.75), Vector3(0.6, 0.35, -2.2), 0.5)
	w.use_hearth()
	await idle()
	w.use_hearth()
	await idle()
	await wait(1.2)
	_rec = "c"
	await stand(Vector3(0.2, 0.0, 2.2), Vector3(0.0, 0.7, -2.4), 1.5)
	_rec = "d"
	await stand(Vector3(2.0, 0.0, 1.9), Vector3(2.95, 0.7, 2.9), 0.5)
	w.take_broom()
	await idle()
	press(true)
	for q in Wake.PATCHES:
		for s in [[0.25, 1.0], [-0.25, 0.75]]:
			if not Wake.did("swept"):
				await stand(Vector3(q[0] + s[0], 0.0, minf(q[1] + s[1], 2.6)), Vector3(q[0] + s[0], 0.0, q[1]), 0.9)
	print("WAKE: dirt left %.2f, swept %s" % [w.dirt_left(), Wake.did("swept")])
	if not Wake.did("swept"):
		w._clean_up()
	press(false)
	await idle()
	_rec = "e"
	await stand(Vector3(-2.5, 0.0, -1.75), Vector3(-3.7, 1.15, -2.15), 0.5)
	w.open_envelope()
	await idle()
	ShopBasket.give_all()
	player.hands.select_slot("togo")
	_rec = "f"
	await wait(0.7)
	for i in 4:
		ShopBasket.unpack()
		await idle()
	await wait(0.3)
	_rec = ""
	print("WAKE: %s stock %d coins %d shelves %s togo %s frames %d" % [GameState.g.wake, GameState.g.stock, GameState.g.coins, GameState.g.shelves, GameState.g.togo, _n])
	get_tree().quit()
