extends Node
## `-- --inn --star-shots <dir> [--event fog]`: shooting stars held mid-fall, from the yard, over the roof, with a wish star, and out
## on the road where it climbs; then the keeper looks up in the yard with Linnea's chart until one falls. Then quits.

var dir := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var ev: String = args[args.find("--event") + 1] if "--event" in args else "clear"
	var stars := get_parent().get_node("ShootingStars") as ShootingStars
	var cam := Camera3D.new()
	cam.fov = 70
	add_child(cam)
	await get_tree().create_timer(8.0).timeout
	var world := get_parent().get_node("World")
	for i in 600:   # the road streams in
		if world.road == null:
			await get_tree().create_timer(0.1).timeout
	var road = world.road
	var views := [
		["star_yard.png", Vector3(9, 1.7, 17), Vector3(1, 7.0, 0), 1.0],
		["star_roof.png", Vector3(1, 1.7, 9.5), Vector3(-1, 9.0, -4), 1.0],
		["star_wish.png", Vector3(0, 1.7, 8.5), Vector3(-6, 9.0, 14), 2.6],
	]
	if road != null and road.path.size() > 200:
		for i in [160, 200]:
			var p: Vector3 = road.path[i] + Vector3.UP * 1.7
			views.append(["star_road%d.png" % i, p, p + (road.path[i + 8] - road.path[i]).normalized() * 10.0 + Vector3.UP * 4.0, 1.0])
	else:
		print("star shots: no road loaded")
	NightClock.hold = 24.0
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the sky alone
		c.visible = false
	for v in views:
		cam.make_current()
		cam.look_at_from_position(v[1], v[2])
		stars.falls.clear()
		stars.hold = 0.6
		GameState.n["event"] = ev
		if ShootingStars.clear():
			var b := cam.global_basis
			stars.fall(-b.z * 60.0 - b.x * 16.0 + b.y * 16.0, -b.z * 60.0 + b.x * 10.0 + b.y * 6.0, 1.0, v[3])
		for i in 90:   # the fog and the exposure settle
			GameState.n["event"] = ev
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(v[0]))
		print("saved ", v[0])
	await _live(ev)
	get_tree().quit()


## The keeper really stands in the yard with Linnea's chart and looks up: the wish star falls by itself (or, in fog, does not).
func _live(ev: String) -> void:
	var stars := get_parent().get_node("ShootingStars") as ShootingStars
	var player: Node3D = get_parent().player
	stars.falls.clear()
	stars.hold = -1.0
	GameState.g.gifts["chart"] = true
	player.cam.make_current()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000:
		GameState.n["event"] = ev
		player.global_position = get_parent().get_node("Inn").to_global(Vector3(0, 0.1, 8.5))
		player.cam.rotation.x = 0.8
		await RenderingServer.frame_post_draw
		if stars.falls.any(func(f): return f.k > 2.0 and f.t > 0.5):
			get_viewport().get_texture().get_image().save_png(dir.path_join("star_live.png"))
			break
	print("live wish: %d tonight after %.1f s" % [int(GameState.n.get("stars", 0)), (Time.get_ticks_msec() - t0) / 1000.0])
