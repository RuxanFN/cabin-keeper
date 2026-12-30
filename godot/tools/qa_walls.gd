extends Node
## Dev helper: `godot_console --headless --path godot -- --inn --qa-walls` stands the keeper round every Usable near the inn (the door shut; `--town` adds the town's)
## and looks at it: `THROUGH` is one offered from the other side of the cabin's wall, `HIDDEN` one in the same room that
## its own shelf or cupboard keeps from most of the places you can stand. Prompts are ignored: every Usable counts.

const AROUND := 16

func _ready() -> void:
	run.call_deferred()


func run() -> void:
	await get_tree().create_timer(3.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var inn := get_tree().get_first_node_in_group("fire").get_parent() as Node3D
	inn.get_node("Fire").set_door(false)
	GameState.ui_open = true
	pl.set_physics_process(false)
	await get_tree().create_timer(1.5).timeout
	if "--town" in OS.get_cmdline_user_args():   # and every one in the town
		var w: World = get_parent().get_node("World")
		w.keep_town = true
		w._stream(World.TOWN)
		while w.town == null:
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
	var space := pl.get_world_3d().direct_space_state
	var through := 0
	var hidden := 0
	var count := 0
	for u in get_tree().get_nodes_in_group("interactables"):
		if not u is Usable or not u.is_inside_tree():
			continue
		count += 1
		var at: Vector3 = u.pick_point()
		var q := inn.to_local(at)
		var out := Fire.outside_at(q.x, q.z)
		var same := [0, 0]
		var other := [0, 0]
		var by := {}
		var seen := []
		for d: float in [0.7, 1.1, 1.5, 1.9, 2.3, 2.7, 3.2]:
			if d > u.radius * Usable.REACH:
				break
			for k in AROUND:
				var a := TAU * k / AROUND
				var x: float = u.global_position.x + cos(a) * d
				var z: float = u.global_position.z + sin(a) * d
				var y: float = u.global_position.y
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.6, z), Vector3(x, y - 2.6, z), 1, [pl.get_rid()]))
				if hit.is_empty() or hit.normal.y < 0.6:
					continue
				var feet: Vector3 = hit.position + Vector3.UP * 0.05
				if feet.distance_to(u.global_position) > u.radius * Usable.REACH or pl.test_move(Transform3D(Basis(), feet), Vector3.ZERO):
					continue
				var l := inn.to_local(feet)
				var eye := feet + Vector3.UP * 1.62
				var to: Vector3 = at
				if u.boxes:
					var along: float = u.box_hit(eye, (at - eye).normalized())
					if along == INF:
						continue
					to = eye + (at - eye).normalized() * along
				var wall := Usable.wall_before(pl, eye, to)
				var tally: Array = same if Fire.outside_at(l.x, l.z) == out else other
				tally[0] += 1
				if Usable.sees(pl, eye, to, u.depth):
					tally[1] += 1
					if tally == other and seen.size() < 3:
						seen.append(inn.to_local(eye).snappedf(0.01))
				if wall[1]:
					var b: Array = by.get_or_add(("same " if tally == same else "other ") + wall[1].name, [0, INF, 0.0])
					b[0] += 1
					b[1] = snappedf(minf(b[1], wall[0]), 0.01)
					b[2] = snappedf(maxf(b[2], wall[0]), 0.01)
		if other[1] > 0:
			through += 1
		var bad: bool = same[0] > 0 and same[1] < same[0] * (0.5 if q.length() < 45.0 else 0.25)   # a shop's walls cut off more of the ring
		if bad:
			hidden += 1
		print("QA WALLS %s%s %s at %s same %s other %s by %s from %s" % ["THROUGH " if other[1] else "", "HIDDEN " if bad else "", String(u.get_path()).right(80), q.snappedf(0.01), same, other, by, seen])
	print("QA WALLS DONE: %d usables, %d reached through the wall, %d hidden" % [count, through, hidden])
	get_tree().quit()
