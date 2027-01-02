extends Node
## `-- --check --only cellar`: the secret cellar (cellar.gd). The trapdoor is cut out of the floor with nothing lost and the floor stays solid; the
## book opens it, not with a guest on it; down the stairs and up again on your own feet; a cask is paid for, ages, pours, and runs dry; the
## cider goes to a guest; Ada's tin pays once. Called by main.gd; run() returns "" or why it failed.

var _p: Node3D
var _inn: Node3D
var _c: Cellar


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_p = player
	_inn = inn
	_c = Cellar.inst
	if _c == null:
		return "no cellar under the inn"
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	GameState.g.night = 9
	GameState.g.coins = 20
	GameState.g.erase("wake")
	var why := await _run()
	if why == "":
		why = InnRooms.check(inn, host.nav.get_navigation_map())   # the bookcase blocks nobody, and all there is to use can be reached
	GameState.g = g
	GameState.n = n
	GameState.ui_open = false
	queue_free()
	return why


func _area(m: Mesh) -> float:
	var sum := 0.0
	for i in m.get_surface_count():
		if not String(m.surface_get_material(i).resource_name).begins_with("Floor") or m.surface_get_material(i).resource_name == "FloorDark":
			continue
		var a := m.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in range(0, ix.size(), 3):
			sum += (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length() / 2.0
	return sum


func _prompt(part: String) -> String:   # what the cellar's own Usables offer from here
	for c in _c.get_children():
		if c is Usable and c.prompt_for(_p).contains(part):
			return c.prompt_for(_p)
	return ""


func _stand(at: Vector3) -> void:
	_p.global_position = _inn.to_global(at)


func _through() -> String:
	var until := Time.get_ticks_msec() + 25000
	while _c.state != "" and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if _c.state != "":
		return "the way %s never ended" % _c.state
	for i in 20:
		await get_tree().physics_frame
	return ""


func _run() -> String:
	var shell := _inn.get_node("Model/Cabin_shell")
	var whole := (load("res://assets/models/clay_cabin.glb") as PackedScene).instantiate()
	var before := _area((whole.find_child("Cabin_shell", true, false) as MeshInstance3D).mesh)
	whole.free()
	var after := _area(shell.get_node("Cabin_floor").mesh)
	var boards := _area(shell.get_node("HatchHinge/HatchBoards").mesh)
	if boards < Cellar.HOLE.get_area() or absf(before - after - boards) > 0.01:
		return "the floor was %.2f m2, now %.2f and a trapdoor of %.2f" % [before, after, boards]
	var mid := _inn.to_global(Vector3(-0.6, 0.5, 1.7))
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid, mid + Vector3.DOWN))
	if hit.is_empty() or absf(_inn.to_local(hit.position).y) > 0.03:
		return "the floor over the cellar is not solid: %s" % hit
	# ---- the book
	_stand(Vector3(-0.55, 0.02, 1.3))
	_c.go_down(_p)
	if _c.state != "" or _prompt("E:") != "" or _prompt("stuck") == "":
		return "the bookcase opens before night 10: '%s'" % _prompt("")
	GameState.g.night = 10
	_c.go_down(_p)
	if _c.state != "":
		return "the bookcase opens before Biscuit has found it"
	GameState.g["caseShown"] = true
	if _prompt("E: A book with no title") == "":
		return "no prompt at the book"
	var who := Node3D.new()
	add_child(who)
	who.add_to_group("guests")
	who.global_position = mid
	if _prompt("in the way") == "":
		return "it opens under a guest"
	_c.go_down(_p)
	if _c.state != "":
		return "it opened under a guest"
	who.free()
	_c.go_down(_p)
	if _c.state != "down" or not GameState.ui_open:
		return "the book does nothing"
	var bad := await _through()
	if bad != "":
		return bad
	var at := _inn.to_local(_p.global_position)
	if not _c.down or at.distance_to(Cellar.FOOT) > 0.15 or GameState.ui_open or not GameState.g.get("cellarFound", false) or _c.hinge.rotation.x != 0.0:
		return "down the stairs left you at %s" % at
	if _prompt("book") != "" or _prompt("Climb") == "":
		return "at the foot of the stairs: '%s'" % _prompt("")
	# ---- the cider
	_stand(Vector3(Cellar.CASKS[0], Cellar.FLOOR + 0.02, -0.2))
	if _prompt("Fill") == "":
		return "an empty cask offers nothing"
	_c.use_cask(0)
	if int(GameState.g.coins) != 20 - Cellar.JUICE or Cellar.age(0) != 0:
		return "filling left %d coins, age %d" % [GameState.g.coins, Cellar.age(0)]
	_c.use_cask(0)
	if not Treats.held().is_empty():
		return "it pours on the night it was filled"
	for q in [[Cellar.YOUNG, "plain"], [Cellar.RIPE, "good"], [Cellar.BEST, "perfect"]]:
		GameState.g.night = 10 + q[0]
		_c._tap = -1
		GameState.n["treat"] = null
		_c.use_cask(0)
		var h := Treats.held()
		if h.get("k") != "cider" or h.get("q") != q[1] or int(h.left) != 2:
			return "after %d nights it pours %s" % [q[0], h]
	if Cellar.casks_of()[0] != null:
		return "six mugs do not empty it"
	var o := Treats.plate("cider", 2)
	if o == null or o.find_children("CoffeeTop*", "", true, false).size() != 2:
		return "no two mugs of cider"
	o.free()
	var t: Treats = _inn.get_node("Treats")
	var kid := {"data": {"name": "Pip", "kid": true}, "avoid": null, "treats": [], "state": "fed"}
	if not t.gift_prompt(kid)[2]:
		return "a child is offered cider"
	kid.data = {"name": "Ann"}
	if t.gift_prompt(kid)[2]:
		return "a grown guest is refused cider: %s" % t.gift_prompt(kid)[0]
	_stand(Cellar.FOOT)
	if _prompt("Climb") != "E: Climb up":
		return "with cider in hand the stairs say '%s'" % _prompt("")
	GameState.n["treat"] = null
	# ---- Ada's tin
	var had := int(GameState.g.coins)
	_c.open_tin()
	_c.open_tin()
	if int(GameState.g.coins) != had + Cellar.SAVINGS:
		return "the tin gave %d coins" % (int(GameState.g.coins) - had)
	# ---- dawn takes you out of it, and it knows
	_stand(Vector3(1.0, 0.02, 0.5))
	await get_tree().process_frame
	await get_tree().process_frame
	if _c.down or _c.room.visible:
		return "taken away from the cellar, it still thinks you are in it"
	_stand(Cellar.FOOT)
	_c.down = true
	# ---- and up
	_c.go_up(_p)
	bad = await _through()
	if bad != "":
		return bad
	at = _inn.to_local(_p.global_position)
	if _c.down or at.distance_to(Cellar.TOP) > 0.15 or _c.room.visible:
		return "up the stairs left you at %s" % at
	return ""
