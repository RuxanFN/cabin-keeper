class_name CheckTownHold
## Town people with the right thing in their hands (town_hold.gd), part of `-- --inn --check`: each activity's prop, held by
## the mitten, a sip that reaches the mouth, the knitting put away before she walks, a cup that comes along, and a bag only
## for a crowd walker who was in a shop.

const WANT := [   # who, sky hour, prop
	["elias", 17.0, "rod"], ["hazel", 17.0, "knit"], ["mara", 20.4, "mug"], ["pip", 22.8, "mug"], ["bram", 25.3, "mug"],
	["otto", 16.5, ""], ["hazel", 21.8, "knit"]]


static func run(life: TownLife, player: Node3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	life.crowd.enable(false)
	CheckTownLife.clear(life)
	var why = await _run(life, player)   # untyped: a script error inside returns null
	for w in life.crowd.live.duplicate():
		life.crowd._free(w, "checked")
	NightClock.hold = -1.0
	life.crowd.enable(true)
	player.global_position = at
	player.rotation.y = yaw
	return why if why is String else "town hold: the check stopped on a script error"


## `key`'s body at sky hour `hour`, the keeper 5 m off looking at them, given `secs` game seconds to settle.
static func body(life: TownLife, player: Node3D, key: String, hour: float, secs := 2.0) -> Guest:
	var tree := player.get_tree()
	if life.bodies.has(key):
		life._free(key, "checked")
	NightClock.hold = hour
	var at := life.spot(key)
	player.global_position = at + Vector3(0, 0.3, 5)
	player.rotation.y = PI   # away while they spawn
	for _k in 60:
		await tree.physics_frame
		if life.bodies.has(key):
			break
	player.rotation.y = 0.0
	for _k in int(secs * Engine.physics_ticks_per_second / Engine.time_scale):
		await tree.physics_frame
	return life.bodies.get(key)


## The props under a body that aren't on their way out.
static func held(b: Guest, s: Dictionary) -> Array:
	return b.get_children().filter(func(n): return String(n.name).begins_with("Holding") and (n == s.prop or not n.is_queued_for_deletion()))


static func _run(life: TownLife, player: Node3D):
	var tree := player.get_tree()
	var hz := Engine.physics_ticks_per_second / Engine.time_scale
	for w in WANT:
		var b: Guest = await body(life, player, w[0], w[1])
		if b == null:
			return "town hold: no body for %s at %.1f" % [w[0], w[1]]
		var s: Dictionary = life._st[w[0]].idle
		var n := held(b, s)
		if s.hold != w[2] or n.size() != (0 if w[2] == "" else 1):
			return "town hold: %s at %.1f holds '%s' (%d props), want '%s'" % [w[0], w[1], s.hold, n.size(), w[2]]
		if w[2] == "":
			continue
		var p: Node3D = s.prop
		for i in {"rod": [1], "knit": [0, 1], "mug": [0]}[w[2]]:
			var hand: Vector3 = b.elbows[i].to_global(b.hand_offs[i])
			var grip := p.global_position
			match w[2]:
				"knit": grip = p.to_global(Vector3(-0.11 if i else 0.11, 0, -0.02))
				"mug": grip = p.to_global(TownHold.MUG_AT)
			if hand.distance_to(grip) > 0.04:
				return "town hold: %s's %s is %.2f m from the hand" % [w[0], w[2], hand.distance_to(grip)]
		if w[2] == "rod":
			var fl: Node3D = p.get_node("Item/Float")
			if absf(fl.global_position.y - s.water) > 0.05 or life.to_local(fl.global_position).x > 56.6:
				return "town hold: the float isn't in the open water (%s)" % life.to_local(fl.global_position)
			if not fl.visible:
				return "town hold: Elias fishes without a line"
			s.out += PI   # as if turned round to talk
			for _k in int(hz):
				await tree.physics_frame
			if fl.visible or (p.get_node("Item/Tip") as Node3D).global_position.y < p.global_position.y + 0.5:
				return "town hold: turned from the water, Elias keeps his line out"
		if w[2] == "mug":
			s.beat = 0.0
			s.eye_t = 0.0
			s.say = 0.0
			var near := 9.0
			for _k in int(hz * 3.0):
				await tree.physics_frame
				near = minf(near, p.to_global(TownHold.MUG_RIM).distance_to(b.head.to_global(b.mouth_off)))
			if near > 0.04:
				return "town hold: %s's sip stops %.2f m from the mouth" % [w[0], near]
	# Hazel leaves her bench: the knitting is away before she steps off
	var h: Guest = await body(life, player, "hazel", 18.9)
	var hs: Dictionary = life._st.hazel.idle
	if hs.hold != "knit":
		return "town hold: Hazel isn't knitting at 6:54 PM"
	NightClock.hold = 19.0
	var gone := false
	for _k in int(hz * 6.0):
		await tree.physics_frame
		if not is_instance_valid(h) or life.bodies.get("hazel") != h:
			return "town hold: Hazel's body went as she got up"
		if h.walk and h.walk.s > 0.05:
			gone = held(h, hs).is_empty() and hs.hold == ""
			break
	if not gone:
		return "town hold: Hazel walks off with her knitting"
	# a cup goes along: seen leaving, and met halfway
	var m: Guest = await body(life, player, "mara", 20.4)
	NightClock.hold = 20.52
	for _k in int(hz * 2.0):
		await tree.physics_frame
	if life._st.mara.arrived or life._st.mara.idle.hold != "mug":
		return "town hold: Mara left her coffee behind"
	m = await body(life, player, "mara", 20.55, 0.5)
	if m == null or life._st.mara.arrived or life._st.mara.idle.hold != "mug":
		return "town hold: Mara met on the way to supper has no cup"
	# the crowd: a bag out of a shop, none off a bench
	NightClock.hold = 16.0
	var c := life.crowd
	for v in [["grocery_door_in", "bag"], ["bench_square_3", ""]]:
		player.global_position = life.to_world(v[0]) + Vector3(0, 0.3, 4)
		var w := CheckTownReact._walker(life, life.to_world(v[0]), "linger")
		c._st[w].spot.name = v[0]
		c._st[w].t = 0.2
		for _k in int(hz * 2.5):
			await tree.physics_frame
		var s: Dictionary = c._st[w].idle
		if c._st[w].phase != "home" or s.hold != v[1] or held(w, s).size() != (1 if v[1] != "" else 0):
			return "town hold: a walker leaving %s has '%s', want '%s'" % [v[0], s.hold, v[1]]
		c._free(w, "checked")
	return ""
