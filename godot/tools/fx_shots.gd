extends Node
## Dev helper: `godot --path godot --screen 1 --audio-driver Dummy -- --inn --fx-shots <dir> [--hour 21] [--event fog]` saves the
## smoke, fire, sparks, steam and snow-puff effects close up and from across the yard, then quits. Added by mountain_inn.gd;
## positions are in the Inn node's space.

var dir := ""
var cam: Camera3D
var inn: Node3D


func _look(at: Vector3, look: Vector3) -> void:
	cam.global_position = inn.to_global(at)
	cam.look_at(inn.to_global(look))


## `n` frames a third of a second apart, so the motion can be judged too.
func _shot(name: String, at: Vector3, look: Vector3, wait := 0.6, n := 1) -> void:
	_look(at, look)
	await get_tree().create_timer(wait).timeout
	for i in n:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(name + ("_%d" % i if n > 1 else "") + ".png"))
		await get_tree().create_timer(0.33).timeout


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().create_timer(6.0).timeout
	inn = get_parent().get_node("Inn")
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	GameState.n["fire"] = 85.0
	GameState.n["pit"] = true
	GameState.n["brazier"] = true
	GameState.n["sauna"] = true
	GameState.g["tutDone"] = true
	GameState.g.up["sauna"] = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	cam = Camera3D.new()
	cam.fov = 60
	get_tree().root.add_child(cam)
	cam.make_current()
	await get_tree().create_timer(9.0).timeout   # the smoke column needs its whole life to fill
	var b := Bonfire.AT
	var fire: Fire = inn.get_node("Fire")
	await _shot("hearth", Vector3(0.3, 1.0, -0.9), Vector3(0.1, 0.5, -2.7), 0.6, 3)
	await _shot("hearth_room", Vector3(0.9, 1.6, 1.6), Vector3(0.1, 0.8, -2.7))
	if OS.get_environment("FX_HEARTH") != "":   # `FX_HEARTH=1`: the fireplace alone, lit, burning low and cold with nothing in it
		await _shot("hearth_near", Vector3(-0.35, 0.75, -1.75), Vector3(0.15, 0.5, -2.9))
		GameState.n["fire"] = 6.0
		await _shot("hearth_low", Vector3(0.3, 1.0, -0.9), Vector3(0.1, 0.5, -2.7), 1.5)
		fire.process_mode = Node.PROCESS_MODE_DISABLED
		for n in fire._hearth_wood + [fire._flames, fire._sparks, fire._light, fire._bed, fire._bounce]:
			n.visible = false
		await _shot("hearth_cold", Vector3(0.3, 1.0, -0.9), Vector3(0.1, 0.5, -2.7), 1.5)
		await _shot("hearth_cold_near", Vector3(-0.35, 0.75, -1.75), Vector3(0.15, 0.5, -2.9))
		get_tree().quit()
		return
	GameState.n["wood"] = 1
	fire.feed()
	await _shot("hearth_feed", Vector3(0.3, 1.0, -0.9), Vector3(0.1, 0.5, -2.7), 0.2, 2)
	await _shot("bonfire", b + Vector3(1.6, 1.5, 1.8), b + Vector3(0, 0.6, 0), 0.6, 3)
	await _shot("bonfire_far", b + Vector3(5.5, 1.6, 1.0), b + Vector3(0, 1.6, 0))
	await _shot("chimney", Vector3(5, 3.2, -9.5), ChimneySmoke.CHIMNEY + Vector3(0, 1.2, 0), 0.6, 2)
	await _shot("chimney_yard", Vector3(2.3, 1.6, 10.2), Vector3(0.4, 6.5, -3))
	var sauna := inn.get_node("Model/Prop_barrelsauna").find_child("SaunaSmoke*", true, false) as Node3D
	if sauna:
		var s := inn.to_local(sauna.global_position)
		await _shot("sauna", Vector3(-1.5, 1.7, -9.5), s + Vector3(0, 0.0, 0))
		var sauna_node: Sauna = Sauna.inst
		sauna_node.booth.want = 1.0
		await _shot("sauna_door", s + Vector3(4.6, -2.0, 0.5), s + Vector3(0, -1.6, 0), 2.5)
		sauna_node.booth.want = 0.0
	var pond := inn.get_node_or_null("Pond")
	if pond and pond.get("flames"):
		var p := inn.to_local((pond.flames as Node3D).global_position)
		await _shot("brazier", p + Vector3(0.9, 0.7, 1.1), p + Vector3(0, 0.1, 0))
	var ps := inn.get_node("PorchSnow") as PorchSnow
	_look(Vector3(2.35, 1.6, 9.6), Vector3(2.35, 0.2, 7.6))
	ps._snow_puff(Vector3(2.35, 0.2, 7.6), 16)
	await _shot("shovel", Vector3(2.35, 1.6, 9.6), Vector3(2.35, 0.2, 7.6), 0.22, 2)
	var pp := inn.find_child("PinePuffs", true, false) as PinePuffs
	var from := Vector3(0, 1.6, 9)
	var best := 0
	for i in pp.trees.size():
		if absf(pp.trees[i][0].distance_to(from) - 10.0) < absf(pp.trees[best][0].distance_to(from) - 10.0):
			best = i
	for k in 3:
		pp.shake(best)
	await _shot("pine", from, pp.trees[best][0], 0.6, 2)
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	if car:   # held running where it is parked: idle, throttle, braking after dusk
		car.set_physics_process(false)
		car.set_process(false)
		var ex := inn.to_local((car._puffs as Node3D).global_position)
		var back := (inn.global_basis.inverse() * car.global_basis.z).normalized()
		var side := (inn.global_basis.inverse() * car.global_basis.x).normalized()
		for k: Array in [["exhaust_idle", 0.0, false], ["exhaust_gas", 1.0, false], ["exhaust_brake", 0.0, true]]:
			car._engine_on = 1.0
			car._engine.thr = k[1]
			car._engine.speed = 0.0
			car.braking = k[2]
			for f in 180:
				car._exhaust(get_process_delta_time())
				await get_tree().process_frame
			await _shot(k[0], ex + back * 2.6 + side * 1.0 + Vector3.UP * 0.9, ex + back * 0.5 + Vector3.UP * 0.3, 0.05)
	get_tree().quit()
