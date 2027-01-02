extends Node
## Dev helper: `python godot/tools/quiet_run.py godot_console --path godot --audio-driver Dummy -- --inn --yard-fix-shots <dir>` saves the
## snow by the outhouses, wading along the driveway, the back fence round night 7, the mailbox, the path on the first nights and the rowans, and times wading
## (`PERF wade` lines). QA_PARTS=patch,deep,fence,mail,path,trees,perf picks some of them. Positions are in the Inn node's space.

const PerfWalk := preload("res://tools/perf_walk.gd")

var dir := ""
var cam: Camera3D
var inn: Node3D
var player: CharacterBody3D
var pcam: Camera3D


func _ready() -> void:
	var only := OS.get_environment("QA_PARTS")
	GameState.g["tutDone"] = true
	while get_tree().current_scene.get_node_or_null("World") == null or get_tree().current_scene.get_node("World")._resident == null:
		await get_tree().create_timer(1.0).timeout
	await get_tree().create_timer(4.0).timeout
	inn = get_parent().get_node("Inn")
	$"../Inn/Fire".set_fire(70.0)
	if Wake.inst:
		Wake.inst._power = 1.0
	player = get_tree().get_first_node_in_group("player")
	pcam = player.cam
	cam = Camera3D.new()
	cam.fov = 62
	get_tree().root.add_child(cam)
	for part in ["find", "sweep", "patch", "deep", "fence", "mail", "path", "trees", "perf"]:
		if only == "" and part != "find" or part in only.split(","):
			_bare()
			await call("_" + part)
	get_tree().quit()


func _bare() -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	NightClock.hold = 13.0


func _save(name: String, wait := 12) -> void:
	for f in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func _shot(name: String, at: Vector3, look: Vector3) -> void:
	cam.make_current()
	cam.look_at_from_position(inn.to_global(at), inn.to_global(look))
	await _save(name)
	pcam.make_current()


func _eye(name: String, pitch: float, yaw = null) -> void:
	if yaw != null:
		player.rotation.y = yaw
	pcam.make_current()
	pcam.rotation.x = pitch
	await _save(name)


func _put(at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = inn.to_global(at)
	for f in 40:
		await get_tree().physics_frame


func _walk(path: Array) -> void:
	for p: Vector3 in path:
		var b := inn.to_global(p)
		for f in 600:
			var to := Vector3(b.x - player.global_position.x, 0, b.z - player.global_position.z)
			if to.length() < 0.15:
				break
			player.look_at(player.global_position + to)
			Input.action_press("forward")
			await get_tree().physics_frame
	Input.action_release("forward")
	for f in 20:
		await get_tree().physics_frame


## How much of the picture is black, by day.
func _black() -> int:
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var n := 0
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			var c := img.get_pixel(x, y)
			if maxf(c.r, maxf(c.g, c.b)) < 0.045:
				n += 1
	return n


## What draws a black patch: everything near is hidden in turn, and what takes the black with it is named.
func _find() -> void:
	await _put(Vector3(-6.7, 0.6, 2.2))
	cam.make_current()
	cam.look_at_from_position(inn.to_global(Vector3(-7.4, 0.8, 3.6)), inn.to_global(Vector3(-5.6, 0.0, 2.2)))
	var all: int = await _black()
	print("FIND black ", all)
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not is_instance_valid(g) or not g.is_visible_in_tree() or not (g.global_transform * g.get_aabb()).intersects(inn.global_transform * AABB(Vector3(-7.5, -3, 0), Vector3(1.5, 4, 1.5))):
			continue
		g.visible = false
		var n: int = await _black()
		g.visible = true
		print("FIND %s %s: %d" % ["<<<" if absi(n - all) > all / 4 else "", g.get_path(), n])


## All over the yard, from above, with the keeper there: black where there should be snow.
func _sweep() -> void:
	for x in range(-22, 14, 5):
		for z in range(-20, 17, 4):
			if absf(x) < 5 and z > -5 and z < 7:
				continue
			await _put(Vector3(x, 1.2, z))
			cam.make_current()
			cam.look_at_from_position(inn.to_global(Vector3(x, 8.5, z + 0.5)), inn.to_global(Vector3(x, 0, z)))
			var n: int = await _black()
			print("SWEEP (%d, %d): %d" % [x, z, n])
			if n > 30:
				await _save("sweep_%d_%d" % [x, z], 1)


## Round the outhouses: their left side, their fronts, the far side.
func _patch() -> void:
	for h in [13.0, 21.5]:
		NightClock.hold = h
		var t := "day" if h < 18.0 else "night"
		await _shot("patch_%s_empty" % t, Vector3(-8.2, 1.7, 4.6), Vector3(-5.6, 0.0, 2.2))
		await _put(Vector3(-5.1, 0.6, 5.6))
		await _walk([Vector3(-5.1, 0, 4.0)])
		await _eye("patch_%s_side_down" % t, -1.0, 0.0)
		await _eye("patch_%s_side_ahead" % t, -0.45, 0.0)
		await _walk([Vector3(-6.6, 0, 3.8), Vector3(-6.7, 0, 2.2)])
		await _eye("patch_%s_front_down" % t, -1.0, -PI / 2.0)
		await _eye("patch_%s_front_ahead" % t, -0.45, -PI / 2.0)
		await _walk([Vector3(-6.7, 0, 0.6), Vector3(-5.2, 0, 0.4)])
		await _eye("patch_%s_far_down" % t, -1.0, PI)
		await _eye("patch_%s_far_ahead" % t, -0.45, PI)
		await _shot("patch_%s_walked" % t, Vector3(-8.2, 1.7, 4.6), Vector3(-5.6, 0.0, 2.2))
		await _shot("patch_%s_low" % t, Vector3(-7.4, 0.8, 3.6), Vector3(-5.6, 0.0, 2.2))
		await _shot("patch_%s_back" % t, Vector3(-5.6, 1.4, -1.2), Vector3(-5.0, 0.0, 1.4))


const SPOTS := {   ## [from, to]: wading beside the truck, the lane's banks, the lay-by's far side
	"truck_right": [Vector3(9.6, 0.5, 16.0), Vector3(13.5, 0, 18.5)], "truck_front": [Vector3(8.8, 0.5, 22.0), Vector3(12.5, 0, 25.5)],
	"bank_west": [Vector3(-2.6, 0.9, 24.0), Vector3(-5.2, 0, 27.5)], "bend_out": [Vector3(-8.2, 0.9, 36.0), Vector3(-9.0, 0, 40.0)],
	"road_end": [Vector3(-2.6, 0.9, 47.0), Vector3(-5.0, 0, 50.5)], "gate_left": [Vector3(-1.5, 0.5, 13.0), Vector3(-5.5, 0, 14.5)]}

func _deep() -> void:
	for k in SPOTS:
		var a: Vector3 = SPOTS[k][0]
		var b: Vector3 = SPOTS[k][1]
		await _put(a)
		await _walk([b])
		print("deep %s at %s sink %.2f trail %.3f" % [k, inn.to_local(player.global_position), player.sink, SnowTrails.inst.depth_at(player.global_position.x, player.global_position.z)])
		await _eye("deep_%s_legs" % k, -1.0)
		var back := (a - b).normalized()
		await _shot("deep_" + k, Vector3(b.x, 1.9, b.z) - back * 0.8 + back.cross(Vector3.UP) * 1.2, Vector3(a.x, 0.1, a.z) - back * 1.2)
	await _put(Vector3(4.9, 0.6, 17.5))
	await _eye("deep_from_spawn", -0.35, PI)
	await _shot("deep_bay", Vector3(1.5, 3.4, 12.5), Vector3(9.5, 0, 20))


func _fence() -> void:
	await _put(Vector3(4.0, 0.5, -8.0))
	for n in [6, 7, 8]:
		GameState.g["night"] = n
		for f in 30:
			await get_tree().process_frame
		for h in [13.0, 21.5]:
			NightClock.hold = h
			await _shot("fence_%d_%s" % [n, "day" if h < 18.0 else "night"], Vector3(5.4, 1.6, -9.6), Vector3(4.0, 0.4, -13.0))
		NightClock.hold = 13.0
		await _shot("fence_%d_close" % n, Vector3(3.3, 1.0, -11.5), Vector3(4.2, 0.2, -13.1))
		await _shot("fence_%d_out" % n, Vector3(4.8, 1.5, -15.6), Vector3(4.1, 0.3, -13.0))


func _mail() -> void:
	var m := (get_tree().get_first_node_in_group("driveway") as Driveway).mailbox
	for n in [3, 4]:
		GameState.g["night"] = n
		GameState.g["mailRead"] = 0
		var t := "flag" if n == 4 else "empty"
		await get_tree().create_timer(1.5).timeout
		var at := inn.to_local(m.global_position)
		var f := inn.global_basis.inverse() * m.global_basis.z
		await _shot("mail_path_" + t, Vector3(2.3, 1.65, 8.4), at + Vector3(0, 0.7, 0))
		await _shot("mail_near_" + t, at + f * 1.5 + f.cross(Vector3.UP) * 0.7 + Vector3(0, 1.55, 0), at + Vector3(0, 0.95, 0))
	await _shot("mail_gate", Vector3(2.6, 1.65, 16.5), Vector3(2.8, 0.9, 11.0))
	await _shot("mail_back", inn.to_local(m.global_position) + Vector3(1.6, 1.2, -1.2), inn.to_local(m.global_position) + Vector3(0, 0.6, 0))
	await _shot("mail_above", Vector3(2.6, 7.5, 16.5), Vector3(2.6, 0, 11.5))


## The flagstones in the yard under the snow you shovel, as the first name and the last have it, and the way out past the gate.
func _path() -> void:
	var ps: PorchSnow = inn.get_node("PorchSnow")
	for r in [0, 7]:
		Rank.hold = r
		Rank.refresh(get_tree())
		for h in [13.0, 20.5]:
			NightClock.hold = h
			var t := "%d_%s" % [r, "day" if h < 18.0 else "night"]
			for k in 2:
				for c in ps.cells:
					ps.set_cell_level(c, PorchSnow.SNOW_BARE if k else 1.0)
				await _shot("path_%s_%s" % [t, "bare" if k else "snow"], Vector3(2.0, 1.75, 4.9), Vector3(2.4, 0.0, 9.0))
			await _shot("path_%s_gate" % t, Vector3(2.45, 1.7, 9.6), Vector3(2.45, 0.2, 15.0))


func _trees() -> void:
	for c in get_tree().get_first_node_in_group("driveway").get_children():
		if not String(c.name).begins_with("Drive_rowan"):
			continue
		var p := inn.to_local(c.global_position)
		var s := String(c.name).validate_filename()
		var to_lane := signf(DriveLane.cx(p.z) - p.x)
		await _shot("tree_%s_far" % s, Vector3(DriveLane.cx(p.z + 8.0), 1.7, p.z + 8.0), p + Vector3(0, 1.9, 0))
		await _shot("tree_%s_near" % s, p + Vector3(to_lane * 3.6, 1.7, 1.6), p + Vector3(0, 2.3, 0))
		await _shot("tree_%s_close" % s, p + Vector3(to_lane * 1.6, 2.5, 0.8), p + Vector3(0, 2.9, 0))
		await _shot("tree_%s_foot" % s, p + Vector3(to_lane * 1.5, 0.9, 1.0), p + Vector3(0, 0.25, 0))
		NightClock.hold = 21.5
		await _shot("tree_%s_night" % s, p + Vector3(to_lane * 3.6, 1.7, 1.6), p + Vector3(0, 2.3, 0))
		NightClock.hold = 13.0


## Frame times standing still and walking to and fro, on open snow in the fence and through the biggest dune near the drive.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var dune: MeshInstance3D = null
	for d in (inn.get_node("SnowDress") as SnowDress).dunes:
		if d.position.z > 5.0 and (dune == null or d.scale.x > dune.scale.x):
			dune = d
	print("PERF wade dune at %s, %s" % [dune.position, dune.scale])
	for s in [["open", Vector3(-6.4, 0.5, 9.0), Vector3(-6.4, 0.5, 4.5)], ["deep", dune.position + Vector3(-2.0, 3.0, 0.5), dune.position + Vector3(2.0, 3.0, 0.5)]]:
		for walking in [false, true]:
			await _put(s[1])
			player.look_at(Vector3(inn.to_global(s[2]).x, player.global_position.y, inn.to_global(s[2]).z))
			pcam.rotation.x = -0.5
			await get_tree().create_timer(1.5).timeout
			var ts := []
			var last := Time.get_ticks_usec()
			var end := last + 10000000
			var to := 2
			while last < end:
				if walking:
					var b := inn.to_global(s[to])
					if Vector2(b.x - player.global_position.x, b.z - player.global_position.z).length() < 0.3:
						to = 3 - to
						b = inn.to_global(s[to])
					player.look_at(Vector3(b.x, player.global_position.y, b.z))
					Input.action_press("forward")
				await RenderingServer.frame_pre_draw
				var now := Time.get_ticks_usec()
				ts.append((now - last) / 1000.0)
				last = now
			Input.action_release("forward")
			print("PERF wade %s %s sink %.2f: %s" % [s[0], "walking" if walking else "standing", player.sink, PerfWalk.spread(ts)])
	var tr := SnowTrails.inst
	var p := Vector2(player.global_position.x, player.global_position.z) + Vector2(6, 0)
	var t0 := Time.get_ticks_usec()
	for i in 20:
		tr.plough(p + Vector2(i * 0.08, 0), p + Vector2(i * 0.08 + 0.18, 0))
	print("PERF wade plough %.2f ms a call on the main thread" % ((Time.get_ticks_usec() - t0) / 20000.0))
