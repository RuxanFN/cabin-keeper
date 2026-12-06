extends Node
## Dev helper: `godot --path godot -- --inn --qa-walk` walks the keeper (real input actions, the player's own physics) into every
## outdoor collider from four sides for 1.5 s, then backs away for 0.8 s. Prints `QA WALK SLOW` for a frame over 60 ms (second time round)
## and `QA WALK STUCK` when backing away moved the keeper under 0.5 m, then a summary.

var player: CharacterBody3D
var indoor := "--qa-walk-in" in OS.get_cmdline_user_args()   ## the furniture inside the cabin instead of the yard


func _floor(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3.0, z), Vector3(x, -2.0, z))
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else INF


func _ready() -> void:
	run.call_deferred()


var trace := false

func _hold(action: String, secs: float) -> float:
	Input.action_press(action)
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		if trace:
			var c := player.get_last_slide_collision()
			print("QA TRACE %s y %.3f pos (%.2f, %.2f) floor %s hit %s" % [action, player.global_position.y, player.global_position.x, player.global_position.z, player.is_on_floor(), (c.get_collider() as Node).name if c else "-"])
		last = now
	Input.action_release(action)
	return worst


func run() -> void:
	GameState.g.up = {"potty2": 1, "sauna": 1, "telescope": 1, "icehut": 1, "feeder": 1, "innsign": 1, "sled": 1}   # every outbuilding up
	get_parent().get_node("Inn").dress.refresh()
	await get_tree().create_timer(5.0).timeout
	player = get_tree().get_first_node_in_group("player")
	GameState.ui_open = false
	var targets: Array[Vector3] = []
	for b in get_tree().root.find_children("*", "StaticBody3D", true, false):
		var p: Vector3 = (b as Node3D).global_position
		var inside := absf(p.x) < 4.1 and p.z > -3.25 and p.z < 3.1
		if absf(p.x) > 13.0 or p.z < -14.0 or p.z > 13.0 or p.y > 2.0 or inside != indoor:
			continue   # out past the fence, high up, or on the other side of the cabin wall
		if String(b.name).contains("Yard_terrain") or String(b.get_path()).contains("Fence"):
			continue
		var dup := false
		for t in targets:
			if Vector2(t.x - p.x, t.z - p.z).length() < 1.0:
				dup = true
				break
		if not dup:
			targets.append(p)
	print("QA WALK %d targets" % targets.size())
	var base := Vector3(0.5, 0.0, 0.5) if indoor else Vector3(8.5, 0.0, -1.0)   # open floor: the same walk with nothing to bump, for the baseline
	for k in 3:
		player.global_position = Vector3(base.x, _floor(base.x, base.z) + 0.05, base.z)
		player.rotation = Vector3(0, k * 2.0, 0)
		await get_tree().physics_frame
		print("QA WALK BASE worst %.0f ms" % maxf(await _hold("forward", 0.6), await _hold("back", 0.6)))
	var slow := 0
	var stuck := 0
	var runs := 0
	var worst_all := 0.0
	if OS.get_environment("QA_WALK_ONE") != "":   # one walk, traced: "x,z,side"
		var f := OS.get_environment("QA_WALK_ONE").split(",")
		targets = [Vector3(float(f[0]), 0, float(f[1]))]
		trace = true
	var sides := []
	for t in targets:
		for k in 4:
			sides.append([t, k])
	sides = sides + sides   # twice round: the first pass also pays for first-sight shader compiles; only the second is reported
	for si in sides.size():
		var t: Vector3 = sides[si][0]
		var k: int = sides[si][1]
		var report := si >= sides.size() / 2 or trace
		if trace and (si > 0 or k != int(OS.get_environment("QA_WALK_ONE").split(",")[2])):
			continue
		if true:
			var a := k * TAU / 4.0 + 0.4
			var x := t.x + cos(a) * 2.2
			var z := t.z + sin(a) * 2.2
			var fy := _floor(x, z)
			if fy == INF or fy > 0.3 or (absf(x) < 4.0 and z > -3.15 and z < 3.0) != indoor:
				continue   # a start on the other side of the wall
			player.global_position = Vector3(x, fy + 0.05, z)
			player.velocity = Vector3.ZERO
			if player.test_move(player.global_transform, Vector3.ZERO):
				continue
			player.rotation = Vector3(0, atan2(-(t.x - x), -(t.z - z)), 0)
			await get_tree().physics_frame
			runs += 1
			var w1 := await _hold("forward", 1.5)
			var at := player.global_position
			var w2 := await _hold("back", 0.8)
			var moved := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
			var w := maxf(w1, w2)
			if not report:
				continue
			worst_all = maxf(worst_all, w)
			if w > 60.0:
				slow += 1
				print("QA WALK SLOW %.0f ms into (%.1f, %.1f) from side %d" % [w, t.x, t.z, k])
			if moved < 0.5:
				stuck += 1
				print("QA WALK STUCK backed %.2f m at (%.2f, %.2f, %.2f) near (%.1f, %.1f) side %d" % [moved, at.x, at.y, at.z, t.x, t.z, k])
				var under := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 0.5, 1, [player.get_rid()]))
				print("QA WALK   standing on %s" % [(under.collider as Node).get_path() if under else "nothing"])
				for dv in [Vector3(0.1, 0, 0), Vector3(-0.1, 0, 0), Vector3(0, 0, 0.1), Vector3(0, 0, -0.1), Vector3(0, -0.05, 0)]:
					var col := KinematicCollision3D.new()
					if player.test_move(player.global_transform, dv, col):
						print("QA WALK   touching %s at %s (normal %s, depth %.3f)" % [(col.get_collider() as Node).get_path(), col.get_position(), col.get_normal(), col.get_depth()])
	print("QA WALK DONE: %d walks, %d slow, %d stuck, worst frame %.0f ms" % [runs, slow, stuck, worst_all])
	get_tree().quit()
