extends Node
## Dev helper: `-- --inn --tub-shots <existing dir> [--hour 22] [--aurora] [--event fog]` plays one go at the hot tub (scripts/hot_tub.gd) through the keeper's own eyes
## and saves stills of it (with `--tub-two [n]`: two guests in it instead, the n-th pair): look_* from beside it, go_* every tenth of a second of the log, the climb in and the climb out. mountain_inn.gd adds it.

var dir := ""
var _i := 0


func _snap(name: String, small := false) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if small:
		im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	im.save_jpg(dir.path_join(name + ".jpg"), 0.9)


func _film(name: String, secs: float) -> void:
	for k in int(secs * 10.0):
		await _snap("go_%s_%02d" % [name, k], true)
		await get_tree().create_timer(0.1).timeout


func _from(cam: Camera3D, inn: Node3D, name: String, at: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(inn.to_global(at), inn.to_global(to))
	cam.make_current()
	await get_tree().create_timer(0.5).timeout
	await _snap(name)


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var p: Node3D = get_parent().get_node("Player")
	var tub: HotTub = HotTub.inst
	var n: Dictionary = GameState.n
	GameState.g["tutDone"] = true
	GameState.g["night"] = 5
	GameState.g.up["hottub"] = 1
	GameState.g["rank"] = 6
	Rank.refresh(get_tree())
	inn.dress.refresh()
	n["wood"] = 3
	n["handsFree"] = true
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.fov = 70
	add_child(cam)
	await get_tree().create_timer(3.0).timeout
	await _from(cam, inn, "look_cold", Vector3(4.9, 1.65, -3.7), Vector3(2.0, 0.6, -5.3))
	if "--tub-two" in OS.get_cmdline_user_args():
		await _two(cam, inn, p, tub)
		return
	n["tubLogs"] = 2
	p.cam.make_current()
	p.global_position = inn.to_global(Vector3(-0.75, 0.1, -5.35))
	p.rotation.y = -PI / 2.0
	p.cam.rotation.x = -0.5
	await get_tree().create_timer(0.6).timeout
	tub._feed(p)
	await _film("log", 2.0)
	await get_tree().create_timer(0.5).timeout
	n["tubHeat"] = 45.0
	await get_tree().create_timer(3.5).timeout
	await _from(cam, inn, "look_hot", Vector3(4.9, 1.65, -3.7), Vector3(2.0, 0.6, -5.3))
	await _from(cam, inn, "look_stove", Vector3(-0.7, 1.3, -4.6), Vector3(0.7, 0.6, -5.3))
	await _from(cam, inn, "look_water", Vector3(3.1, 1.65, -4.4), Vector3(1.9, 0.8, -5.4))
	await _from(cam, inn, "look_pond", Vector3(2.9, 1.65, -8.6), Vector3(2.0, 0.8, -5.0))
	p.cam.make_current()
	p.global_position = inn.to_global(Vector3(4.05, 0.1, -5.3))
	p.rotation.y = PI / 2.0
	p.cam.rotation.x = -0.25
	await get_tree().create_timer(0.5).timeout
	await get_tree().process_frame   # as a key press: before the picture is put together
	tub.get_in(p)
	await _film("in", 0.9)
	await get_tree().create_timer(0.6).timeout
	await _snap("sit_ahead")
	p.rotate_y(1.1)
	await _snap("sit_left")
	p.rotate_y(-2.2)
	await _snap("sit_right")
	p.rotate_y(1.1)
	p.cam.rotation.x = -0.9
	await _snap("sit_down")
	p.cam.rotation.x = 0.8
	await _snap("sit_sky")
	p.cam.rotation.x = HotTub.TILT
	tub.soaked = 10.5
	await get_tree().process_frame
	tub.get_out()
	await _film("out", 0.9)
	p.rotation.y = -PI / 2.0
	p.cam.rotation.x = -0.1
	await get_tree().create_timer(1.6).timeout
	await _snap("glow_start")
	n["tubGlow"] = 9.0
	await get_tree().create_timer(1.6).timeout
	await _snap("glow_end")
	get_tree().quit()


## Two guests: the first one's whole climb in, both in the water from your seat and from beside it, and the climb out.
func _two(cam: Camera3D, inn: Node3D, p: Node3D, tub: HotTub) -> void:
	var n: Dictionary = GameState.n
	var args := OS.get_cmdline_user_args()
	n["tubLogs"] = 3
	n["tubHeat"] = 45.0
	n["body"] = 100.0
	n["event"] = ""
	p.global_position = inn.to_global(Vector3(-2.0, 0.1, -9.5))
	var gs: Guests = get_tree().get_first_node_in_group("guests_mgr")
	gs.clear_guests()
	var pair := int(args[args.find("--tub-two") + 1])
	seed(pair * 77 + 5)
	var two := []
	for seat in [0, 2]:
		var d := gs.generic_guest()
		print("guest: ", d.name, " ", d.look.get("tripo", ""))
		var g := gs.add_guest(d, seat)
		g.needs = {}
		g.visible = true
		g.state = "fed"
		g.tub_want = 1
		g.pose_sit(true, 0.5)
		two.append(g)
		g.go_to_sleep()
	get_tree().call_group("hud", "toggle_ui", true)
	for i in 2:
		var g: Guest = two[i]
		while g.loo.ph != "out":
			await get_tree().process_frame
		g.position = TubGuests.TO_TOWEL[0]   # not the whole walk
		g.stand_still()
		g.rise = false
		g.path = [g.position] + TubGuests.TO_TOWEL.slice(1)
		g.walk = null
		cam.look_at_from_position(inn.to_global(Vector3(5.1, 1.7, -7.0) if i == 0 else Vector3(0.3, 1.9, -7.6)), inn.to_global(Vector3(2.9, 0.75, -5.8)))
		cam.make_current()
		while g.loo.ph != "towel":
			await get_tree().process_frame
		var k := 0
		while g.loo.ph != "soak":
			await _snap("in%d_%02d" % [i, k], true)
			await get_tree().create_timer(0.33).timeout
			k += 1
			if g.loo and g.loo.ph == "perch" and g.loo.t > 1.1 and not g.has_meta("seen"):
				g.set_meta("seen", true)
				var was := cam.global_transform
				for w in [["front", Vector3(4.6, 1.75, -6.1)], ["back", Vector3(1.7, 1.9, -6.0)]]:
					cam.look_at_from_position(inn.to_global(w[1]), g.head.global_position - Vector3.UP * 0.1)
					await _snap("towel%d_%s" % [i, w[0]])
				cam.global_transform = was
	await get_tree().create_timer(1.0).timeout
	await _from(cam, inn, "two_side", Vector3(4.0, 1.9, -7.6), Vector3(2.0, 0.9, -5.5))
	await _from(cam, inn, "two_close", Vector3(2.1, 1.45, -4.5), Vector3(1.9, 0.95, -5.7))
	p.cam.make_current()
	p.global_position = inn.to_global(Vector3(4.05, 0.1, -5.3))
	tub.get_in(p)
	await get_tree().create_timer(1.5).timeout
	await _snap("two_sit")
	p.rotate_y(0.55)
	await get_tree().create_timer(3.0).timeout
	await _snap("two_sit_left")
	p.rotate_y(-1.1)
	await get_tree().create_timer(0.5).timeout
	await _snap("two_sit_right")
	cam.look_at_from_position(inn.to_global(Vector3(4.9, 1.7, -7.7)), inn.to_global(Vector3(2.9, 0.75, -5.8)))
	cam.make_current()
	var g0: Guest = two[0]
	g0.loo.dur = 0.0
	var k := 0
	while g0.loo.ph != "back" and k < 45:
		await _snap("out_%02d" % k, true)
		await get_tree().create_timer(0.33).timeout
		k += 1
	get_tree().quit()
