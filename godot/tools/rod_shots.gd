extends Node
## Dev helper: `godot --path godot -- --inn --rod-shots <existing dir>` saves Ada's clay rod at every step off the dock: carried, the
## cast frame by frame, waiting, the bite, the strike, the reel (slack, tight, a bolt), the catch hauled up,
## every fish and find on the line, a walk with one, the line wound in, and the rod put back on its rack and taken again.
## Added by mountain_inn.gd.

var dir := ""
var f: Fishing


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var pond: Pond = get_parent().get_node("Inn/Pond")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	f = pond.fishing
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0 and not h is FishFight.Hint:
			h.visible = false
	GameState.g["hasRod"] = true
	GameState.g["ice"] = PondIce.HITS   # the pond starts frozen: no cast without this
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false
	f.find_chance = 0.0
	player.global_position = pond.to_global(Vector3(Pond.DOCK_X, 0.3, Pond.DOCK1 + 0.4))
	player.rotation.y = pond.global_rotation.y
	player.cam.rotation.x = -0.12
	await get_tree().create_timer(1.2).timeout
	await _snap("01_carried")
	f.press_or_cast()
	for s in [0.2, 0.42, 0.56, 0.62, 0.68, 0.76, 0.95, 1.15]:
		while f.phase == "cast" and f.t < s:
			await get_tree().process_frame
		await _snap("02_cast_%03d" % int(s * 100))
	f.bite_at = 99.0
	await get_tree().create_timer(1.2).timeout
	await _snap("03_wait")
	f.phase = "wait"
	f.t = 0.0
	f.bite_at = 0.0
	while f.phase != "bite":
		await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	await _snap("04_bite")
	f.press()
	await get_tree().create_timer(0.17).timeout
	await _snap("05_strike")
	f.autopilot = true
	await get_tree().create_timer(0.8).timeout
	for i in 4:
		await _snap("06_reel_%d" % i)
		await get_tree().create_timer(0.13).timeout
	f.tension = 1.0
	f.run = 0.9
	await get_tree().create_timer(0.15).timeout
	await _snap("07_bolt")
	while f.on:
		f.tension = minf(f.tension, 0.6)
		await get_tree().process_frame
	f.autopilot = false
	for i in 7:
		await get_tree().create_timer(0.09 if i < 4 else 0.6).timeout
		await _snap("08_catch_%d" % i)
	await _look_at_it(player)
	for k in FishData.ORDER + ["find:boot", "find:bottle", "find:watch"]:   # each of them on the line, looked at
		GameState.g["lineCatch"] = k
		await get_tree().create_timer(0.9).timeout
		await _snap("16_%s%s" % [String(k).replace(":", "_"), "" if player.hands.line.looked_at() else "_unseen"])
	GameState.g["lineCatch"] = "perch"
	player.rotation.y = pond.global_rotation.y + PI
	player.cam.rotation.x = -0.12
	Input.action_press("forward")
	for i in 4:
		await get_tree().create_timer(0.35).timeout
		await _snap("17_walk_%d" % i)
	Input.action_release("forward")
	player.global_position = pond.to_global(Vector3(Pond.DOCK_X, 0.3, Pond.DOCK1 + 0.4))
	player.rotation.y = pond.global_rotation.y
	await get_tree().create_timer(0.6).timeout
	player.hands.line.take()
	f.press_or_cast()
	while f.phase != "wait":
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	f.press()
	await get_tree().create_timer(0.35).timeout
	await _snap("09_wind_in")
	await get_tree().create_timer(1.0).timeout
	await _snap("10_after")
	player.cam.rotation.x = -0.9
	await get_tree().create_timer(0.8).timeout
	await _snap("11_look_down")
	# back on its rack and off it again, through your own eyes
	player.global_position = pond.rack_rod[0].global_position + pond.global_basis * Vector3(-0.3, 0.0, 1.15)
	player.global_position.y = pond.to_global(Vector3(0, 0.3, 0)).y
	await get_tree().create_timer(0.3).timeout
	var to := pond.rack_rod[0].global_position + Vector3.UP * 0.7 - (player.global_position + Vector3.UP * 1.6)
	player.rotation.y = atan2(-to.x, -to.z)
	player.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await get_tree().create_timer(1.0).timeout
	for way in ["18_back", "19_taken"]:
		print("ROD prompt: ", player._target.label.call() if player._target else "none")
		await _snap(way + "_00")
		if player._target:
			player._target.interact(player)
		for i in 16:
			await get_tree().create_timer(0.05).timeout
			await _snap("%s_%02d" % [way, i + 1])
		await get_tree().create_timer(0.8).timeout
	GameState.g["hasRod"] = false
	pond.sync_pail()
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	player.hands.set_shown(false)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.7
	cam.add_child(lamp)
	var r := pond.rack_rod[0]
	for v in [["12_rack", 0.6, 1.9, 0.5], ["13_rack_reel", 0.25, 0.6, -0.35], ["14_rack_bar", 0.72, 0.5, 0.35], ["15_rack_foot", 0.02, 0.6, 0.35]]:
		var on := r.global_position + r.global_basis.y * float(v[1])
		cam.global_position = on - r.global_basis.z * float(v[2]) + r.global_basis.x * float(v[3]) + Vector3.UP * 0.25
		cam.look_at(on)
		await get_tree().create_timer(0.5).timeout
		await _snap(v[0])
	get_tree().quit()


func _snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))


## Turn to what hangs on the line, as you would with the mouse.
func _look_at_it(player: Node3D) -> void:
	for i in 40:
		var q: Vector3 = player.hands.line.model.global_position if player.hands.line.model else Vector3.FORWARD
		player.rotation.y -= atan2(q.x, -q.z) * 0.15
		player.cam.rotation.x += atan2(q.y, -q.z) * 0.15
		await get_tree().process_frame
