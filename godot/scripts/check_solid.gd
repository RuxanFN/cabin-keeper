extends Node
## `--inn --check --only solid`: no invisible walls. At every name of the cabin (Rank), with nothing bought and with everything, rays go through the cabin and the
## yard at the keeper's height, and whatever stops one must have something to see at it. The fence stops the keeper all the way round, but at its gate
## and where it lies broken. The bodies are kept in the physics first, as the loading screen does it.

const AREAS := [Rect2(-4.0, -3.0, 8.0, 6.0), Rect2(-8.1, -12.9, 16.2, 24.0)]   ## the cabin, the yard with it
const HEIGHTS := [0.45, 0.95, 1.5]
const STEP := 0.2
const NEAR := 0.3            ## m: what is seen this close to where you are stopped is what stopped you

var _inn: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _seen := []              ## [mesh, its box in the world] of all that shows now
var _tris := {}              ## mesh -> TriangleMesh
var _bad := {}               ## "stage: collider" -> [how often, where]


func run(player: CharacterBody3D, inn: Node3D) -> String:
	_inn = inn
	_player = player
	_space = inn.get_world_3d().direct_space_state
	inn.add_child(self)
	var g := GameState.g
	var was := {"up": g.get("up", {}).duplicate(), "hold": Rank.hold, "night": g.night, "pile": GameState.n.get("pile", 3)}
	for b: StaticBody3D in inn.find_children("*", "StaticBody3D", true, false):
		b.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	var all_up := {}
	for q in inn.dress._gated:
		all_up[String(q.gate).trim_prefix("!")] = 1
	g.night = 1
	var why := ""
	for s in Rank.LIST.size() + 1:
		var last: bool = s == Rank.LIST.size()
		Rank.hold = mini(s, Rank.LIST.size() - 1)
		g["up"] = all_up.duplicate() if last else {}
		GameState.n["pile"] = InnDress.WOODPILE_LOGS if last else 0
		await _settle()
		_look("with everything" if last else "as %s" % Rank.LIST[s].name)
		if why == "":
			why = _fence(false)
	g.night = LostTrail.NIGHT
	await _settle()
	if why == "":
		why = _fence(true)
	g["up"] = was.up
	g.night = was.night
	GameState.n["pile"] = was.pile
	Rank.hold = was.hold
	await _settle()
	for b: StaticBody3D in inn.find_children("*", "StaticBody3D", true, false):
		b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
	queue_free()
	for k in _bad:
		print("SOLID nothing to see: %s, %d times, first at %s" % [k, _bad[k][0], _bad[k][1]])
	if why == "" and not _bad.is_empty():
		why = "%d invisible walls: %s" % [_bad.size(), ", ".join(_bad.keys().slice(0, 6))]
	return "" if why == "" else "solid: " + why


func _settle() -> void:
	_inn.dress.refresh()
	Rank.refresh(get_tree())
	for f in 3:
		await get_tree().process_frame
		await get_tree().physics_frame


func _look(stage: String) -> void:
	_seen.clear()
	var box: AABB = _inn.global_transform * AABB(Vector3(-8.5, -0.5, -13.4), Vector3(17, 4, 25))
	for m: MeshInstance3D in _inn.get_parent().find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.is_visible_in_tree():
			var b: AABB = m.global_transform * m.get_aabb()
			if b.intersects(box) and not String(m.name).begins_with("Yard_"):
				_seen.append([m, b.grow(0.02)])
	for a: Rect2 in AREAS:
		for y: float in HEIGHTS:
			var z := a.position.y + STEP / 2.0
			while z < a.end.y:
				_ray(Vector3(a.position.x, y, z), Vector3(a.end.x, y, z), stage)
				z += STEP
			var x := a.position.x + STEP / 2.0
			while x < a.end.x:
				_ray(Vector3(x, y, a.position.y), Vector3(x, y, a.end.y), stage)
				x += STEP


## Every body on the way from `a` to `b`, and back.
func _ray(a: Vector3, b: Vector3, stage: String) -> void:
	for ends in [[a, b], [b, a]]:
		var q := PhysicsRayQueryParameters3D.create(_inn.to_global(ends[0]), _inn.to_global(ends[1]), _player.collision_mask)
		var skip: Array[RID] = [_player.get_rid()]
		for i in 60:
			q.exclude = skip
			var hit := _space.intersect_ray(q)
			if hit.is_empty():
				break
			skip.append(hit.rid)
			if hit.collider is StaticBody3D and not hit.collider.has_meta("pane") and not _seen_at(hit, (q.to - q.from).normalized()):
				var k := "%s: %s" % [stage, _inn.get_path_to(hit.collider)]
				if not _bad.has(k):
					_bad[k] = [0, _inn.to_local(hit.position).snappedf(0.01)]
				_bad[k][0] += 1


## Does anything show near where the ray was stopped, at any height up to your eyes?
func _seen_at(hit: Dictionary, dir: Vector3) -> bool:
	var own := (hit.collider as Node).get_parent() as MeshInstance3D
	if own and own.is_visible_in_tree():
		return true
	var side := dir.cross(Vector3.UP)
	var at: Vector3 = hit.position
	var foot := _inn.global_position.y
	var near := AABB(Vector3(at.x, foot, at.z), Vector3(0, 1.8, 0)).grow(NEAR)
	for s in _seen:
		if not (s[1] as AABB).intersects(near):
			continue
		var m: MeshInstance3D = s[0]
		if not _tris.has(m.mesh):
			_tris[m.mesh] = m.mesh.generate_triangle_mesh()
		var tri: TriangleMesh = _tris[m.mesh]
		if tri == null:
			continue
		var to := m.global_transform.affine_inverse()
		for h in 25:   # close enough not to miss a thin seat
			var p := Vector3(at.x, foot + 0.05 + h * 0.07, at.z)
			for o: float in [0.0, 0.15, -0.15, NEAR, -NEAR]:
				if tri.intersect_segment(to * (p + side * o - dir * NEAR), to * (p + side * o + dir * NEAR)) \
						or tri.intersect_segment(to * (p + dir * o - side * NEAR), to * (p + dir * o + side * NEAR)):
					return true
	return false


## The keeper cannot leave the yard but by the gate, and on night 7 (`broken`) where the back fence lies down. "" or where they can.
func _fence(broken: bool) -> String:
	var f := YardFence
	var ways := 0
	var p := Vector2(-f.FX, f.FZ0)
	for side in [[Vector2(-f.FX, f.FZ0), Vector2(f.FX, f.FZ0), Vector2(0, -1)], [Vector2(f.FX, f.FZ0), Vector2(f.FX, f.FZ1), Vector2(1, 0)],
			[Vector2(f.FX, f.FZ1), Vector2(-f.FX, f.FZ1), Vector2(0, 1)], [Vector2(-f.FX, f.FZ1), Vector2(-f.FX, f.FZ0), Vector2(-1, 0)]]:
		var n := int((side[0] as Vector2).distance_to(side[1]) / 0.1)
		for i in n:
			p = (side[0] as Vector2).lerp(side[1], (i + 0.5) / n)
			for y: float in [0.3, 1.0, 1.9]:
				var a := Vector3(p.x - side[2].x * 0.5, y, p.y - side[2].y * 0.5)
				var b := Vector3(p.x + side[2].x * 0.5, y, p.y + side[2].y * 0.5)
				var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(_inn.to_global(a), _inn.to_global(b), f.BLOCK))
				var way: bool = side[2] == Vector2(0, 1) and p.x > f.GATE.x and p.x < f.GATE.y or broken and side[2] == Vector2(0, -1) and absf(p.x - LostTrail.FENCE_GAP.x) < 0.8
				if way:
					ways += 1
				if hit.is_empty() != way and not (way and absf(p.x - (f.GATE.x if p.x < 2.46 else f.GATE.y)) < 0.1):
					return "the fence is %s at (%.1f, %.1f), %.1f m up" % ["open" if hit.is_empty() else "shut", p.x, p.y, y]
	if not _player.collision_mask & f.BLOCK:
		return "the keeper walks through the fence"
	return "" if ways > 0 else "the fence has no gate"
