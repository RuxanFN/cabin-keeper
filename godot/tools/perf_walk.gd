extends Node
## Dev helper: `godot --path godot -- --inn --perf-walk` walks the keeper in a few directions and prints, per run, how far
## the path strayed from straight ahead (degrees) and the slowest frames, so drift and hitches show up as numbers.
## Also counts the static colliders. Added by mountain_inn.gd.

const RUNS := [
	["yard north", Vector3(-4, 0.2, 11), PI, 5.0],      # open snow, facing -Z... back at the inn? faces +Z when rotation.y = PI
	["yard east", Vector3(-10, 0.2, 12), -PI / 2.0, 5.0],
	["porch into wall", Vector3(0.9, 0.2, 8.0), 0.0, 3.0],
	["path to door", Vector3(2.35, 0.2, 11.0), 0.0, 2.5],
	["inside", Vector3(1.5, 0.2, 2.2), PI, 1.5],
	["pines", Vector3(10, 0.2, 5), -PI / 2.0, 4.0],
]


## Fixed viewpoints for `--perf-spots`: [name, position, yaw, pitch, night hour override or -1, storm cloud or -1]
const SPOTS := [
	["indoors hearth", Vector3(1.5, 0.2, 2.2), PI, 0.0, -1.0, -1.0],
	["indoors table", Vector3(-1.0, 0.2, 1.0), PI * 0.5, 0.0, -1.0, -1.0],
	["porch", Vector3(0.9, 0.2, 5.0), 0.0, 0.0, -1.0, -1.0],
	["yard", Vector3(-4.0, 0.2, 11.0), 0.6, 0.0, -1.0, -1.0],
	["yard looking at woods", Vector3(0.0, 0.2, 12.0), 0.0, 0.0, -1.0, -1.0],
	["night snow indoors", Vector3(1.5, 0.2, 2.2), PI, 0.0, 24.0, 1.0],
	["night snow yard", Vector3(-4.0, 0.2, 11.0), 0.6, 0.0, 24.0, 1.0],
]


## Windowed only (headless draws nothing): vsync off, 240 frames per spot after a settle, prints mean/p95/worst frame ms,
## draw calls, objects and primitives, one `PERF spot` line each.
func _spots() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	for sp in SPOTS:
		NightClock.hold = sp[4]
		NightSky.cloud_hold = sp[5]
		p.global_position = sp[1]
		p.rotation.y = sp[2]
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(2.0).timeout
		var ts: Array = []
		var calls := 0
		var last := Time.get_ticks_usec()
		for i in 240:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			ts.append((now - last) / 1000.0)
			last = now
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		ts.sort()
		var sum := 0.0
		for t in ts:
			sum += t
		print("PERF spot %-24s mean %.2f ms p95 %.2f worst %.2f | draw calls %d objects %d primitives %d | physics %.2f ms process %.2f ms" % [
			sp[0], sum / ts.size(), ts[int(ts.size() * 0.95)], ts[-1], calls / ts.size(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	get_tree().quit(0)


func _ready() -> void:
	if "--perf-spots" in OS.get_cmdline_user_args():
		await get_tree().create_timer(3.0).timeout
		_spots()
		return
	await get_tree().create_timer(3.0).timeout
	var cols := get_tree().root.find_children("*", "CollisionShape3D", true, false)
	var tris := 0
	for c in cols:
		if c.shape is ConcavePolygonShape3D:
			tris += c.shape.get_faces().size() / 3
	print("PERF colliders ", cols.size(), " trimesh triangles ", tris)
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	for r in RUNS:
		p.global_position = r[1]
		p.rotation.y = r[2]
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(0.5).timeout
		var start := p.global_position
		var worst := 0.0
		var t_end := Time.get_ticks_msec() + int(r[3] * 1000)
		var last := Time.get_ticks_usec()
		var frames := 0
		Input.action_press("forward")
		while Time.get_ticks_msec() < t_end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			frames += 1
		Input.action_release("forward")
		print("PERF max us step_up/slide/pick ", p.get_script().PT)
		p.get_script().PT = [0, 0, 0]
		var d := p.global_position - start
		var fwd := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
		var ang := rad_to_deg(acos(clampf(Vector3(d.x, 0, d.z).normalized().dot(fwd), -1, 1)))
		print("PERF %s: moved %.2f m, off-straight %.1f deg, %d frames, worst frame %.1f ms, physics %.2f ms" % [r[0], Vector2(d.x, d.z).length(), ang, frames, worst, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	# drift scan: walk 1.2 s from a grid of spots at several headings; report the worst bend among runs that were not blocked
	var worst_bend := 0.0
	var worst_at := ""
	for gx in range(-12, 13, 6):
		for gz in range(2, 20, 4):
			for yaw in [1.0, 3.7, 5.0]:
				p.global_position = Vector3(gx, 0.4, gz)
				p.rotation.y = yaw
				p.velocity = Vector3.ZERO
				await get_tree().physics_frame
				await get_tree().physics_frame
				var s0 := p.global_position
				Input.action_press("forward")
				for i in 40:
					await get_tree().physics_frame
				Input.action_release("forward")
				var dd := p.global_position - s0
				dd.y = 0
				if dd.length() > 3.0:
					var f := Vector3(-sin(yaw), 0, -cos(yaw))
					var a2 := rad_to_deg(acos(clampf(dd.normalized().dot(f), -1, 1)))
					if a2 > worst_bend:
						worst_bend = a2
						worst_at = "%s yaw %.1f" % [s0, yaw]
	print("PERF drift scan: worst bend %.1f deg at %s" % [worst_bend, worst_at])
	# what the wall costs: time the casts the keeper makes when blocked, and name what they hit
	p.global_position = RUNS[2][1] + Vector3(0, 0, -0.9)
	p.rotation.y = 0.0
	await get_tree().physics_frame
	var res := KinematicCollision3D.new()
	var hit := false
	var t0 := Time.get_ticks_usec()
	for i in 20:
		hit = p.test_move(p.global_transform, Vector3(0, 0, -0.2), res)
	print("PERF test_move x20: %.1f ms, hit %s" % [(Time.get_ticks_usec() - t0) / 1000.0, res.get_collider() if hit else "nothing"])
	if hit:
		var c: Node = res.get_collider()
		print("PERF hit collider ", c.get_path(), " parent mesh ", c.get_parent().name)
		for sh in c.get_children():
			if sh is CollisionShape3D and sh.shape is ConcavePolygonShape3D:
				print("PERF   triangles ", sh.shape.get_faces().size() / 3)
	t0 = Time.get_ticks_usec()
	for i in 5:
		p.move_and_slide()
	print("PERF move_and_slide x5: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	get_tree().quit(0)
