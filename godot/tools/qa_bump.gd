extends Node
## Dev helper: `-- --inn --qa-bump` walks the keeper into things from a grid of spots and 8 headings with the player's own physics
## off, and times the two calls that matter (test_move and move_and_slide) by wall clock. Prints every spot over 2 ms
## with what it touched (`QA BUMP`) and a summary.

func _ready() -> void:
	if Engine.has_meta("qa_bump"):
		queue_free()
		return
	Engine.set_meta("qa_bump", true)
	run.call_deferred()


func run() -> void:
	await get_tree().create_timer(5.0).timeout
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	GameState.ui_open = true
	p.set_physics_process(false)
	var space := p.get_world_3d().direct_space_state
	var runs := 0
	var slow := 0
	var worst := 0.0
	for x in range(-7, -2, 1):
		for z in range(-9, 8, 1):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -2, z), 1)
			var hit := space.intersect_ray(q)
			if not hit:
				continue
			for k in 8:
				p.global_position = Vector3(x, hit.position.y + 0.05, z)
				p.rotation = Vector3(0, k * TAU / 8.0, 0)
				p.velocity = Vector3.ZERO
				await get_tree().physics_frame
				if p.test_move(p.global_transform, Vector3.ZERO):
					continue
				var dirv := -p.global_basis.z
				var mx := 0.0
				var what := ""
				for f in 12:
					p.velocity = dirv * 2.4 + Vector3(0, p.velocity.y - 9.8 / 60.0, 0)
					var t0 := Time.get_ticks_usec()
					p.test_move(p.global_transform, dirv * 0.04)
					p.move_and_slide()
					var dt := (Time.get_ticks_usec() - t0) / 1000.0
					if dt > mx:
						mx = dt
						what = ""
						for i in p.get_slide_collision_count():
							var c := p.get_slide_collision(i)
							what += " %s" % (c.get_collider() as Node).get_path().get_concatenated_names().right(40)
					await get_tree().physics_frame
				runs += 1
				worst = maxf(worst, mx)
				if mx > 2.0:
					slow += 1
					print("QA BUMP %.1f ms at (%d,%d) heading %d:%s" % [mx, x, z, k, what])
	print("QA BUMP DONE: %d runs, %d over 2 ms, worst %.1f ms" % [runs, slow, worst])
	get_tree().quit()
