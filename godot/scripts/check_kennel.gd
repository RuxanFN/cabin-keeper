class_name CheckKennel
## The husky kennel (kennel.gd), part of `-- --inn --check` (alone: `--only kennel`): the trails are clear, a parcel goes out behind the dogs and is paid
## for once a day, longer trails open in turn, and Aila visits a friend.

const DT := 1.0 / 60.0


static func run(road: Node3D, player: CharacterBody3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var keep := GameState.g.duplicate(true)
	GameState.g["husky"] = {"parcels": 0, "bond": 0, "pet": -1, "day": -1, "done": []}
	var why = await _run(road, player)   # untyped: a script error inside returns null
	GameState.g = keep
	player.global_position = at
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	return "the kennel's check stopped on a script error" if why == null else why


static func _run(road: Node3D, player: CharacterBody3D):
	var ken: Kennel = road.kennel
	var tree := road.get_tree()
	# the trails: ground all along, no wall of a slope, nothing standing in the way
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 0.9, 1.8)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	for k in 3:
		var l := 0.0
		while l < SledTrails.length(k):
			var p := SledTrails.at(k, l)
			if is_nan(ken.ground.height(p.x, p.y)):
				return "trail %d has no ground at %s" % [k, p]
			if absf(ken.top(SledTrails.at(k, l + 2.0)) - ken.top(p)) > 0.9:
				return "trail %d is too steep at %s" % [k, p]
			q.transform = Transform3D(Basis(), Vector3(p.x, ken.top(p) + 1.5, p.y))
			for hit in road.get_world_3d().direct_space_state.intersect_shape(q, 4):
				if hit.collider != player and not String(hit.collider.name).begins_with("Road_"):
					return "%s stands on trail %d at %s" % [hit.collider.get_path(), k, p]
			l += 1.5
	# locked trails keep their parcels
	ken.take(1)
	if ken.loaded >= 0:
		return "the second trail was open from the start"
	player.global_position = ken.on(Vector2(187.5, 428.0), 0.2)
	for k in 3:
		for i in 3:   # enough parcels for the next trail
			if Kennel.is_open(k):
				break
			GameState.g.husky.parcels += 1
		if not Kennel.is_open(k):
			return "trail %d does not open after %d parcels" % [k, GameState.g.husky.parcels]
		ken.take(k)
		if ken.loaded != k:
			return "the parcel for trail %d cannot be taken" % k
		for i in 1200:
			ken._process(DT)
			if ken.hitched():
				break
		if not ken.hitched():
			return "the dogs never got to the sled for trail %d: %s" % [k, ken.minds.map(func(m): return m.do)]
		await tree.create_timer(1.0).timeout   # the parcel is in the basket
		var s := ken.sled
		s.sit(player)
		s.auto = Vector2(0, -1)
		var coins := int(GameState.g.coins)
		var given := false
		var t := 0.0
		var top_speed := 0.0
		while s.riding and t < 240.0:
			player._physics_process(DT)   # sets the camera afresh
			s._physics_process(DT)
			t += DT
			top_speed = maxf(top_speed, s.v)
			if s.riding and absf(s.x) > SledTrails.wide(k, s.l) + 0.3:
				return "the sled left trail %d at %.0f m" % [k, s.l]
			if s._keys == "give" and not given:
				given = true
				s.give()
				await tree.create_timer(2.2).timeout
				if int(GameState.g.coins) - coins != SledTrails.PAY[k] + SledTrails.PAY[k] / 4:
					return "trail %d paid %d coins for a smooth run" % [k, int(GameState.g.coins) - coins]
			if s.hud.blinking():
				await tree.create_timer(0.9).timeout
		s.auto = Vector2.INF
		if s.riding or not given or player.seated:
			return "the run on trail %d did not end: %.0f of %.0f m, parcel %s" % [k, s.l, SledTrails.length(k), given]
		print("    kennel: trail %d, %.0f m in %.0f s, %.1f m/s at most" % [k, SledTrails.length(k), t, top_speed])
		ken.take(k)
		if ken.loaded >= 0:
			return "trail %d's parcel went out twice in a day" % k
		await tree.create_timer(0.6).timeout
	# Aila
	if int(GameState.g.husky.bond) < Kennel.FRIEND:
		return "three parcels do not make Aila a friend"
	var bond := int(GameState.g.husky.bond)
	ken.stroke(0)
	ken.stroke(0)
	if int(GameState.g.husky.bond) != bond + 1:
		return "stroking Aila counts more than once a day"
	if HuskyVisit.comes(4, 0) or not HuskyVisit.comes(4, Kennel.FRIEND) or HuskyVisit.comes(5, 99):
		return "Aila visits on the wrong nights"
	GameState.g.husky.day = -1
	if Kennel.sent(0):
		return "a new day brings no new parcels"
	return ""
