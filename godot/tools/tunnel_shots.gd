extends Node
## Dev helper: `python godot/tools/quiet_run.py godot_console --path godot -- --inn --mute --tunnel-shots <existing dir>`: the cellar's tunnel
## (cellar_tunnel.gd). QA_TUNNEL="arch,ride@12,ride@30,home@20,falls,..." (all without it): VIEWS, or your own eyes on the cart so far along, a lever
## position after a colon (ride@12:-1).

const ALL := "arch,cart,tunnel,dip,ride@5:0.9,ride@5:-0.9,ride@14:0.3,ride@31:-0.6,ride@47:0.5,ride@52:0,home@30:0.4,cave,trunk,open,falls,falls_far,falls_near,down,behind,burst,photo,porch"
const VIEWS := {"arch": [Vector3(-1.9, -1.15, 1.75), Vector3(-5.5, -1.75, 1.15), 68.0], "room": [Vector3(0.1, -1.15, 0.9), Vector3(-3.6, -1.9, -0.2), 78.0], "larder": [Vector3(-1.5, -1.25, 0.4), Vector3(-0.3, -1.9, -1.5), 62.0],
	"photo": [Vector3(1.5, 1.62, 1.5), Vector3(3.95, 1.9, 1.95), 60.0], "case": [Vector3(-0.3, 1.6, 0.4), Vector3(-0.5, 1.3, 2.9), 62.0], "porch": [Vector3(0.9, 1.7, 9.6), Vector3(1.0, 0.7, 5.0), 60.0],
	"falls": [Vector3(-51.2, 3.3, 16.0), Vector3(-51.2, 5.2, 4.0), 68.0], "falls_near": [Vector3(-50.0, 3.6, 9.6), Vector3(-51.6, 4.6, 5.9), 68.0], "ice": [Vector3(-51.2, 3.5, 8.0), Vector3(-52.2, 4.1, 6.0), 55.0], "river": [Vector3(-47.5, 5.2, 25.5), Vector3(-52.2, 3.0, 8.0), 68.0], "down": [Vector3(-50.6, 3.7, 8.6), Vector3(-53.5, 1.4, 20.0), 68.0], "top": [Vector3(-46.5, 13.5, 11.0), Vector3(-52.0, 8.8, 1.5), 60.0], "door": [Vector3(-48.3, 3.6, 8.6), Vector3(-49.3, 3.7, 5.5), 62.0], "falls_far": [Vector3(-54.6, 3.1, 25.0), Vector3(-52.0, 3.8, 4.0), 68.0], "behind": [Vector3(-38.5, 9.5, -14.0), Vector3(-50.5, 4.0, -1.0), 68.0], "side": [Vector3(-58.0, 4.2, 10.0), Vector3(-51.5, 4.6, 3.0), 68.0],
	"lamp": [Vector3(-2.1, -0.95, 0.75), Vector3(-1.42, -0.75, 0.10), 45.0], "lamp2": [Vector3(-2.5, -0.95, 0.5), Vector3(-3.30, -0.75, -0.15), 45.0], "west": [Vector3(0.5, 1.6, 0.8), Vector3(-4.0, 1.5, 0.9), 80.0], "east": [Vector3(-0.3, 1.6, 0.8), Vector3(4.0, 1.5, 0.9), 80.0]}

var dir := ""


func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var inn := get_parent().get_node("Inn") as Node3D
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	GameState.g["tutDone"] = true
	GameState.g["night"] = 9
	GameState.g["cellarFound"] = true
	GameState.g["cartTold"] = true
	GameState.n["fire"] = 95.0
	var args := OS.get_cmdline_user_args()
	if "--hour" in args:
		NightClock.hold = float(args[args.find("--hour") + 1])
	if "--fog" in args:
		GameState.n["event"] = "fog"
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		h.visible = false
	var t := Cellar.inst.tunnel
	var cam := Camera3D.new()
	cam.near = 0.03
	add_child(cam)
	await get_tree().create_timer(2.0).timeout
	for what in (OS.get_environment("QA_TUNNEL") if OS.has_environment("QA_TUNNEL") else ALL).split(","):
		if what.begins_with("ada"):   # her photograph, taken here: assets/models/ada_photo.png is this one, toned (tools/tone_photo.py)
			t.s = 8.2
			t._place()
			var her := (load("res://assets/models/riders/%s.scn" % (what.get_slice(":", 1) if ":" in what else "countrygirl")) as PackedScene).instantiate() as Node3D
			t.cart.add_child(her)
			her.transform = Transform3D(Basis(Vector3.UP, float(OS.get_environment("QA_YAW")) if OS.has_environment("QA_YAW") else PI), CellarTunnel.SEAT + Vector3(0, 0.0, 0.0))
			player.global_position = inn.to_global(TunnelWay.at(12.5) + Vector3.UP * 0.1)
			var key := OmniLight3D.new()
			key.light_color = Color(1.0, 0.92, 0.80)
			key.light_energy = 1.6
			key.omni_range = 6.0
			key.shadow_enabled = true
			t.add_child(key)
			key.position = TunnelWay.at(10.9) + TunnelWay.right(10.9) * 0.9 + Vector3.UP * 1.9
			await _frames(10)
			cam.environment = player.cam.environment
			cam.fov = 44.0
			cam.look_at_from_position(inn.to_global(TunnelWay.at(10.75) + TunnelWay.right(10.75) * -0.62 + Vector3.UP * 1.45), inn.to_global(TunnelWay.at(7.9) + Vector3.UP * 1.02))
			cam.make_current()
			await _frames(20)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("ada_raw%s.png" % what.substr(3).replace(":", "_")))
			her.queue_free()
			key.queue_free()
			continue
		if "@" in what:
			var home := what.begins_with("home")
			var nums := what.get_slice("@", 1).split(":")
			t.s = CellarTunnel.END if home else CellarTunnel.START
			player.global_position = inn.to_global(TunnelWay.at(t.s) + Vector3.UP * 0.1)
			await _frames(6)
			t.board(player)
			t.set_physics_process(false)
			t.s = float(nums[0])
			t._place()
			t.lever = float(nums[1]) if nums.size() > 1 else 0.0
			t._pump.rotation.x = CellarTunnel.SWING * t.lever * t.way
			player.rotation.y = t._yaw()
			player.cam.rotation.x = CellarTunnel.LOOK + TunnelWay.dir(t.s).y * t.way
			player.global_position = t._seat()
			player.reset_physics_interpolation()
			t.cart.reset_physics_interpolation()
			while player.blending():
				await get_tree().process_frame
			player.cam.make_current()
			await _snap(what.replace("@", "_").replace(":", "_"))
			for a in t._arms:
				if FpArm.palm_up(a):
					print("TUNNEL SHOT %s: a hand is palm up" % what)
			t.set_physics_process(true)
			t.leave()
			continue
		var at := {"cart": [5.9, -0.6, 1.5, 3.4, 0.0, 0.7], "tunnel": [9.0, 0.3, 1.62, 16.0, 0.0, 1.2], "hang": [8.1, 0.2, 1.55, 9.25, 0.8, 1.85], "hang2": [16.1, -0.2, 1.55, 17.25, -0.8, 1.85], "cartlamp": [2.0, 0.75, 1.35, 2.5, 0.37, 1.02], "floorlamp": [53.6, 1.0, 1.3, 54.9, 1.72, 0.1], "dip": [14.5, -0.4, 1.62, 22.0, 0.0, 0.8], "cave": [49.0, -0.5, 1.62, 57.0, 0.0, 1.5],
			"trunk": [53.9, 0.1, 1.55, 55.6, 1.25, 0.4], "open": [53.9, 0.1, 1.55, 55.6, 1.25, 0.4], "burst": [52.6, -0.7, 1.62, 58.0, -1.6, 1.3]}
		if at.has(what):
			var a: Array = at[what]
			var eye: Vector3 = TunnelWay.at(a[0]) + TunnelWay.right(a[0]) * a[1] + Vector3.UP * a[2]
			player.global_position = inn.to_global(TunnelWay.at(a[0]) + TunnelWay.right(a[0]) * a[1] + Vector3.UP * 0.1)
			player.look_at(inn.to_global(Vector3(TunnelWay.at(a[3]).x, 0, TunnelWay.at(a[3]).z)) * Vector3(1, 0, 1) + Vector3.UP * player.global_position.y)
			await _frames(8)
			player.cam.environment = player.cam.environment
			cam.environment = player.cam.environment
			cam.fov = 68.0
			cam.look_at_from_position(inn.to_global(eye), inn.to_global(TunnelWay.at(a[3]) + TunnelWay.right(a[3]) * a[4] + Vector3.UP * a[5]))
			if what == "open":
				t.open_trunk()
				await get_tree().create_timer(1.5).timeout
			if what == "burst":
				t.burst()
				await get_tree().create_timer(0.35).timeout
				cam.make_current()
				await _grab(what)
				continue
			cam.make_current()
			await _snap(what)
			continue
		var v: Array = VIEWS[what]
		player.global_position = inn.to_global(v[0] - Vector3.UP * 1.6)
		cam.environment = null
		await get_tree().create_timer(0.5).timeout
		cam.fov = v[2]
		cam.look_at_from_position(inn.to_global(v[0]), inn.to_global(v[1]))
		cam.make_current()
		await _snap(what)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(called: String) -> void:
	await _frames(16)
	await _grab(called)


func _grab(called: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	im.save_jpg(dir.path_join(called + ".jpg"), 0.88)
