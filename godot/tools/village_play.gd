extends Node
## Dev helper: the fishing village through the keeper's own eyes, HUD and all: the bait hatch and its panel, a cast off the pier, the launch
## under way, a cast from her, with the frame rate at each. world.gd `_village_walk` adds it once the car is down there:
## `godot --path godot -- --road --village --check --village-play <existing dir> [--hour 13]`.

var dir := ""
var _p: CharacterBody3D
var _v: FishingVillage


func run(p: CharacterBody3D, v: FishingVillage) -> void:
	_p = p
	_v = v
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var g := GameState.g
	var hud := get_tree().get_first_node_in_group("hud")
	g.coins = 60
	g["hasRod"] = false
	p.cam.make_current()
	_put(v.hatch.origin, v.hatch.origin - v.hatch.basis.z, -0.08)
	await _snap("p_hatch", 3.0)
	v.open_shop()
	await _snap("p_shop", 0.5)
	hud._buy("Bait & Tackle", hud._items[1])
	await _snap("p_bought", 0.5)
	hud.close_shop()
	v.lend_rod()
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the water, unobstructed
		l.visible = false
	_put(v.stand, v.stand + v.harbour.basis.z * 6.0, -0.5)
	await _snap("p_pier", 6.0)
	var fs: Node = load("res://tools/fight_shots.gd").new()
	fs.dir = dir
	v.pond.add_child(fs)
	await fs.strips(v.pond.fishing, "lake")
	p.hands.line.take()
	_put(v.steps[0], v.boat.position, -0.45)
	await _snap("p_board", 1.5)
	v.boat.board(p)
	await _snap("p_helm", 1.5)
	v.boat.auto = Vector2(0, 1)
	await _wait(4.5)
	v.boat.auto = Vector2(0.45, 1)
	await _snap("p_under_way", 2.0)
	# the same from a camera off her quarter, twice: the wake is simulated, so it has to be driven
	var c := Camera3D.new()
	_v.add_child(c)
	for q in [["p_wake_low", Vector3(5.5, 1.9, -3.5)], ["p_wake_high", Vector3(4.0, 8.0, -13.0)]]:
		c.position = _v.boat.position + _v.boat.basis * q[1]
		c.look_at(_v.global_transform * (_v.boat.position + _v.boat.basis.z * -1.5))
		c.make_current()
		await _snap(q[0], 0.0)
	c.queue_free()
	p.cam.make_current()
	p.rotation.y += 2.6
	await _snap("p_wake", 0.4)
	p.rotation.y -= 2.6
	v.boat.auto = Vector2.ZERO
	await _wait(6.0)
	p.rotation.y -= 1.2
	p.cam.rotation.x = -0.55
	await _snap("p_boat_water", 0.6)
	v.pond.fishing.press_or_cast()
	v.pond.fishing.autopilot = true
	await _snap("p_boat_cast", 1.6)
	p.cam.rotation.x = -1.1
	p.rotation.y += 1.2
	await _snap("p_boat_down", 0.4)


func _put(at: Vector3, to: Vector3, pitch: float) -> void:
	_p.global_position = _v.global_transform * (at + Vector3.UP * 0.1)
	_p.velocity = Vector3.ZERO
	var d := _v.global_transform.basis * (to - at)
	_p.rotation.y = atan2(-d.x, -d.z)
	_p.cam.rotation.x = pitch


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _snap(n: String, after: float) -> void:
	await _wait(after)
	var f := Engine.get_frames_drawn()
	var t := Time.get_ticks_usec()
	await _wait(0.6)
	print("%s: boat y %.3f pitch %.3f roll %.3f" % [n, _v.boat.float_.y - Lake.Y, _v.boat.float_.pitch, _v.boat.float_.roll])
	print("%s: %.0f fps, %d draw calls" % [n, (Engine.get_frames_drawn() - f) * 1e6 / (Time.get_ticks_usec() - t), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
