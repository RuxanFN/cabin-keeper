extends Node
## Dev helper: `godot --path godot -- --inn --chop-shots <dir>` sets a log on the block and splits it as the player does, a miss first and then
## the gold spot, in pictures all through the move; then the woodpile, two logs thrown on the fire (fire0_*, fire1_*), and the holder by the hearth empty, filled by hand (fill_*), taken from
## (take_*) and full, with and without the stove. Then it quits. mountain_inn.gd adds it.

var dir := ""
var player: Node3D
var inn: Node3D


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_png(dir.path_join(name + ".png"))


## Pictures `every` s for `secs`, in game time.
func _film(name: String, secs: float, every := 0.033) -> void:
	var t := 0.0
	var next := 0.0
	while t < secs:
		if t >= next:
			next += every
			await _snap("%s_%04d" % [name, roundi(t * 1000.0)])
			_edge(name, t)
		await get_tree().process_frame
		t += get_process_delta_time()


## Where the axe's edge is in the hands' view and the shift of the hands then: Chopping.EDGE is the one less the other in the "down" pose.
func _edge(name: String, t: float) -> void:
	var h: Hands = player.hands
	if h.axe_pose.is_empty() or h.held == null:
		return
	for mi: MeshInstance3D in h.held.find_children("AxeHead*", "MeshInstance3D", true, false):
		var box := mi.get_aabb()
		var far: Array = range(8).map(func(i): return h._cam.global_transform.affine_inverse() * mi.global_transform * box.get_endpoint(i))
		print("edge %s %.3f corners %s shift %s" % [name, t, far, Vector3(h.axe_pose.x, h.axe_pose.y, h.axe_pose.z)])


## Frames in which the snow is suddenly dark.
func _flicker(where: String, frames := 1500) -> void:
	var was := -1.0
	var dark := 0
	for i in frames:
		if where == "split":
			inn.get_node("Chopping")._raise.t = 0.5
		await RenderingServer.frame_post_draw
		var at := get_viewport().get_texture().get_image().get_pixel(30, 420).get_luminance()
		if was > 0.0 and at < was * 0.5:
			dark += 1
			print("dark at frame %d, %.1f s" % [i, Time.get_ticks_msec() / 1000.0])
		else:
			was = at
	print("flicker %s: %d dark frames of %d, snow at %.3f" % [where, dark, frames, was])


func _stand(at: Vector3, to: Vector3) -> void:
	player.global_position = inn.to_global(at)
	var d: Vector3 = inn.to_global(to) - (player.global_position + Vector3.UP * 1.6)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
	for i in 30:
		await get_tree().process_frame


func _ready() -> void:
	inn = get_parent().get_node("Inn")
	player = get_parent().get_node("Player")
	var ch: Chopping = inn.get_node("Chopping")
	var g := GameState.g
	var n := GameState.n
	g.hasAxe = true
	g.tutDone = true
	g.wake = {}
	n.wood = 0
	n.pile = 20
	n.log = true
	NightClock.hold = 21.0
	n.fire = 70.0
	n.cabin = 70.0
	await get_tree().create_timer(2.0).timeout
	Engine.max_fps = 60
	await _flicker("yard")
	ch.block_use()
	n.logKind = null
	ch._tint_log(null)
	await _stand(Chopping.BLOCK + Vector3(0.75, 0.05, 0.95), Chopping.BLOCK + Vector3(0, 0.95, 0))
	await _snap("look")
	for go in [["a", "miss"], ["b", "perfect"], ["c", "perfect"]]:   # a miss that cracks it, the split, and another log
		if go[0] == "c":
			n.log = true
			n.sel = "axe"
			await get_tree().create_timer(1.0).timeout
			ch.block_use()
			await get_tree().create_timer(0.5).timeout
		ch.raise_axe(false)
		await _film(go[0] + "1", 0.5)
		ch._raise.x = 0.7 if go[1] == "miss" else ch._target.x
		ch._raise.y = 0.0 if go[1] == "miss" else ch._target.y
		await _film(go[0] + "2", 0.2, 0.1)
		ch.chop_now(go[1])
		await _film(go[0] + "3", 0.5, 0.016)
		await _film(go[0] + "4", 1.2)
	n.blockLog = true
	n.sel = "axe"
	ch.raise_axe(false)
	await _flicker("split", 300)
	n.blockLog = false
	await get_tree().create_timer(1.0).timeout
	await _stand(InnDress.WOODPILE_AT + Vector3(2.0, 0.05, 0.9), InnDress.WOODPILE_AT + Vector3(0, 0.5, 0))
	await _snap("pile20")
	n.pile = 7
	await get_tree().create_timer(0.3).timeout
	await _snap("pile7")
	n.wood = 3   # two logs on the fire, one press each
	n.sel = "wood"
	n.handsFree = false
	await _stand(Vector3(0.4, 0.05, 0.9), Vector3(0.4, 0.3, -1.6))
	await get_tree().create_timer(0.6).timeout
	for k in 2:
		(inn.get_node("Fire") as Fire)._toss_log()
		await _film("fire%d" % k, 1.0)
	var rack: LogRack = inn.find_children("*", "LogRack", true, false)[0]
	n.handsFree = true
	await _stand(LogRack.AT + Vector3(-0.2, 0.05, 1.5), LogRack.AT + Vector3(0, 0.45, 0))
	await _snap("rack_empty")
	n.wood = 6
	n.birchWood = 0
	n.sel = "wood"
	n.handsFree = false
	await get_tree().create_timer(0.6).timeout
	rack._move()
	await _film("pine", 0.7)
	n.birchWood = 2
	await get_tree().create_timer(0.6).timeout
	await _snap("rack_wood")
	rack._move()
	await _film("fill", 0.7)
	rack._taking = true
	rack._move()
	await _film("take", 0.8)
	n.rack = range(20).map(func(i): return 1 if i % 5 == 2 else 0)
	await get_tree().create_timer(0.3).timeout
	await _snap("rack_full")
	g.up["stove"] = 1
	g.up["loft"] = 1
	inn.dress.refresh()
	await _stand(Vector3(1.6, 0.05, -0.6), LogRack.AT_STOVE + Vector3(0, 0.6, 0))
	await _snap("rack_stove")
	await _stand(Vector3(0.0, 0.05, 1.6), Vector3(1.6, 1.0, -2.8))
	await _snap("rack_room")
	get_tree().quit()
