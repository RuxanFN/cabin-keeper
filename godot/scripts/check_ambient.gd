extends RefCounted
## `--inn --check --only ambient`: the small sounds of the world (AmbientLife). Every recording is there, each comes at its hour and weather, and
## the inn, the yard, a river's bank and a telephone pole are heard from where the keeper stands. "" or why it failed.

const LOOPS := ["lamps", "river", "fridge", "cave"]
const ONCE := ["clock_tick", "roof_slide", "above_steps", "above_bed", "above_cough", "stove_tick", "mouse_wall", "ice_sing", "raven", "woodpecker",
	"geese", "plow_far", "book_page", "library_cough", "puppy", "puppy_whine", "cutlery", "cup_saucer", "shovel_far", "cave_drip",
	"crystal_chime", "cellar_drip", "cask_creak"]


func run(player: Node3D, scene: Node) -> String:
	for k in LOOPS:
		if not ResourceLoader.exists(Sfx.PADS + "loop_%s.wav" % k):
			return "ambient: no loop_%s" % k
	for k in ONCE:
		if int(Sfx.index.get(k, 0)) < 1 or not load(Sfx.file(k, 0)) is AudioStream:
			return "ambient: no recording of " + k
	for t in [[12.0, "calm", false, ["raven", "woodpecker"]], [15.0, "calm", true, ["raven"]], [17.8, "calm", false, ["geese"]],
			[23.0, "clear", false, ["ice_sing"]], [23.0, "calm", false, []], [29.0, "calm", false, ["plow_far"]], [12.0, "blizzard", false, []]]:
		var got := AmbientLife.outdoors(t[0], t[1], 0.2, t[2]).keys()
		for k in t[3]:
			if not k in got:
				return "ambient: no %s at %s on a %s day" % [k, t[0], t[1]]
		for k in got:
			if not k in t[3] and k != "geese":
				return "ambient: %s at %s on a %s day" % [k, t[0], t[1]]
	var life := scene.get_node_or_null("AmbientLife") as AmbientLife
	if life == null:
		return "ambient: the inn has no AmbientLife"
	var was := {"at": player.global_transform, "live": GameState.n.get("live", false), "event": GameState.n.get("event", ""), "fire": GameState.n.fire,
		"ui": GameState.ui_open, "outage": GameState.n.get("outage"), "hold": NightClock.hold, "night": life._geese_day, "seated": player.seated}
	life.set_process(false)
	GameState.n["live"] = true
	GameState.ui_open = false
	var bad: String = await _walk(player, scene, life)
	GameState.n["live"] = was.live
	GameState.n["event"] = was.event
	GameState.n["fire"] = was.fire
	if was.outage == null:
		GameState.n.erase("outage")
	else:
		GameState.n["outage"] = was.outage
	GameState.ui_open = was.ui
	NightClock.hold = was.hold
	life._geese_day = was.night
	life.set_process(true)
	player.global_transform = was.at
	await player.get_tree().physics_frame
	return "" if bad == "" else "ambient: " + bad


func _walk(player: Node3D, scene: Node, life: AmbientLife) -> String:
	var inn := scene.get_node("Inn") as Node3D
	# by the hearth: the lamps, the hob after a log, a mouse, the clock
	GameState.n["event"] = "calm"
	GameState.n["outage"] = {"out": false, "done": true, "at": INF}
	await _go(player, inn.to_global(Vector3(0.4, 0.05, 0.3)))
	if life.place() != "inn":
		return "by the hearth is '%s', not the inn" % life.place()
	GameState.n["fire"] = 40.0
	life.tick(0.01)
	GameState.n["fire"] = 70.0
	var heard := _count(["stove_tick", "mouse_wall"])
	life.tick(0.01)
	life.tick(44.0)
	life.tick(500.0)
	if Sfx._holds.bed_lamps.want <= 0.0:
		return "the lamps do not hum"
	for k in heard:
		if Sfx.played.get(k, 0) <= heard[k]:
			return "no %s by the hearth" % k
	var ticks := int(Sfx.played.get("clock_tick", 0))
	await player.get_tree().create_timer(3.2, true, false, true).timeout
	if int(Sfx.played.get("clock_tick", 0)) < ticks + 2:
		return "the wall clock does not tick"
	await _quiet(["lamps"])
	GameState.n["outage"] = {"out": true, "done": false, "at": INF}
	life.tick(0.01)
	if Sfx._holds.bed_lamps.want > 0.0:
		return "the lamps hum with the power out"
	GameState.n["outage"] = {"out": false, "done": true, "at": INF}
	# out in the yard on a clear night, and at noon
	await _go(player, inn.to_global(Vector3(2.0, 0.3, 9.0)))
	if life.place() != "out":
		return "the yard is '%s', not outdoors" % life.place()
	for t in [[23.0, "clear", "ice_sing"], [12.0, "calm", "raven"], [12.0, "calm", "woodpecker"], [17.8, "calm", "geese"], [29.0, "calm", "plow_far"]]:
		NightClock.hold = t[0]
		GameState.n["event"] = t[1]
		life._geese_day = -1
		var before := int(Sfx.played.get(t[2], 0))
		life.tick(500.0)
		if Fire.storm() < 0.7 and int(Sfx.played.get(t[2], 0)) != before + 1:
			return "no %s in the yard at %s" % [t[2], t[0]]
	# a telephone pole, and a river
	var wire := AmbientLife.poles.filter(func(m): return is_instance_valid(m) and m.is_inside_tree())
	if wire.is_empty():
		return "no telephone poles on the road"
	for what in [["pole", wire, 6.0], ["river", Shallows._in.map(func(w): return w[0]).filter(func(m): return is_instance_valid(m) and m.is_inside_tree()), 3.0]]:
		if what[1].is_empty():
			print("ambient: no %s in yet, not checked" % what[0])
			continue
		var mi := what[1][0] as MeshInstance3D
		var v: Vector3 = mi.global_transform * mi.mesh.get_faces()[0]
		var t0 := Time.get_ticks_usec()
		var at = life._nearest(what[1], v + Vector3(3, 1, 0), 13.0, what[2])
		if at == null or at.distance_to(v) > 16.0:
			return "the %s is not found from 3 m" % what[0]
		var first := Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		life._nearest(what[1], v + Vector3(3, 1, 0), 13.0, what[2])
		print("ambient: %s, %d points, first look %.2f ms, then %.3f ms" % [what[0], life._spots[mi.get_instance_id()].size(), first / 1000.0, (Time.get_ticks_usec() - t0) / 1000.0])
	# the cellar's room, without the way down
	if Cellar.inst:
		Cellar.inst.down = true
		var had := _count(["cellar_drip", "cask_creak"])
		life._cellar(500.0)
		Cellar.inst.down = false
		for k in had:
			if Sfx.played.get(k, 0) <= had[k]:
				return "no %s in the cellar" % k
	return ""


## `--only rooms`: noon in the library, the pet shop, the diner, the coffee shop and the grocery.
func rooms(player: Node3D, scene: Node, town: Node3D) -> String:
	var life := scene.get_node("AmbientLife") as AmbientLife
	var was := {"at": player.global_transform, "hold": NightClock.hold, "live": GameState.n.get("live", false), "ui": GameState.ui_open}
	life.set_process(false)
	GameState.n["live"] = true
	GameState.ui_open = false
	NightClock.hold = 12.0
	var bad := ""
	for shop in town.find_children("*", "", false, false):
		if bad != "" or not shop is AmbientLife.SHOP or not (AmbientLife.ROOMS.has(shop.kind) or shop.kind == "grocery"):
			continue
		await _go(player, shop.to_global(shop.counter + Vector3(0, 0.3, 0.4)))
		life._look_in = 0.0
		var sounds: Array = AmbientLife.ROOMS.get(shop.kind, []).map(func(r): return r[0])
		var had := _count(sounds)
		life.tick(0.01)
		life.tick(500.0)
		if life.place() != "shop" or life._shop != shop:
			bad = "rooms: in the %s you are in '%s', by %s" % [shop.kind, life.place(), life._shop]
		elif shop.kind == "grocery" and Sfx._holds.get("bed_fridge", {}).get("want", 0.0) <= 0.0:
			bad = "rooms: the grocery's cooler does not hum"
		for k in sounds:
			if bad == "" and Sfx.played.get(k, 0) <= had[k]:
				bad = "rooms: no %s in the %s" % [k, shop.kind]
		print("rooms: %s %s" % [shop.kind, sounds])
	GameState.n["live"] = was.live
	GameState.ui_open = was.ui
	NightClock.hold = was.hold
	life.set_process(true)
	player.global_transform = was.at
	return bad


## Down in Glimmer Hollow (check_mine.gd), the keeper out of the cage.
static func mine() -> String:
	var life := Sfx.get_tree().current_scene.get_node_or_null("AmbientLife") as AmbientLife
	if life == null:
		return "ambient: no AmbientLife at the mine"
	var drips := int(Sfx.played.get("cave_drip", 0))
	var live: bool = GameState.n.get("live", false)
	GameState.n["live"] = true
	var where := life.place()
	life.tick(500.0)
	GameState.n["live"] = live
	return "" if where == "mine" and int(Sfx.played.get("cave_drip", 0)) > drips else "ambient: the cavern is '%s' and does not drip" % where


func _count(names: Array) -> Dictionary:
	var out := {}
	for k in names:
		out[k] = int(Sfx.played.get(k, 0))
	return out


func _quiet(beds: Array) -> void:
	for _k in 3:
		await Sfx.get_tree().process_frame
	for b in beds:
		Sfx._holds["bed_" + b].want = 0.0


func _go(player: Node3D, at: Vector3) -> void:
	if player.seated:
		player.stand(at)
	player.global_position = at
	await player.get_tree().create_timer(0.5, true, false, true).timeout   # Sfx looks for a roof five times a second
	await player.get_tree().process_frame
