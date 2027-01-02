extends Node
## `--check` for port PR 15 (snow and the yard): snowfall density follows the storm and the event, the outside props and the
## bonfire are placed, the chimney smokes with the fire going, birds perch and flush when the keeper walks up, the bonfire
## lights with firewood. Returns "" or why it failed.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	await get_tree().process_frame
	# the keeper's footprints: walk a few strides over the open yard (the real inn: the NpcPrints node already stands)
	var kp := KeeperPrints.new()
	var np: NpcPrints = host.find_child("NpcPrints", true, false)
	if np == null:
		np = NpcPrints.new()
		host.add_child(np)
	kp.prints = np
	var rs := RoofSnow.new()   # 2.0: a clump finds an eave, falls under physics and lands
	inn.add_child(rs)
	for i in 16:   # three clumps off random eaves: one can lodge on a ledge of the roof (which one depends on what used randf before)
		if rs._live.size() < 3:
			rs.drop()
	if rs._live.is_empty():
		rs.queue_free()
		return "roof snow: no eave found on the roof colliders"
	var clumps: Array = rs._live.map(func(c): return c.body)
	var y0: Array = clumps.map(func(b): return b.global_position.y)
	var fell := func() -> bool:
		for k in clumps.size():
			if not is_instance_valid(clumps[k]) or clumps[k].global_position.y < y0[k] - 1.5:   # gone: it landed and broke up
				return true
		return false
	for i in 400:   # a clump off a gable end slides a while before it drops (150 frames was sometimes too few: flaky)
		await get_tree().physics_frame
		if fell.call():
			break
	var ok: bool = fell.call()
	var ys: Array = clumps.map(func(b): return "%.2f" % b.global_position.y if is_instance_valid(b) else "gone")
	rs.queue_free()
	if not ok:
		return "roof snow: no clump fell (%s to %s)" % [str(y0), str(ys)]
	if np.wet:   # 2.0: wet boot marks indoors, near the door only
		var wbad := np.wet.check()
		if wbad != "":
			return wbad
	kp.player = player
	host.add_child(kp)
	var start := player.global_position
	var before_prints := np.count_of("keeper")
	player.global_position = Vector3(-2.0, 0.3, 11.4)
	for i in 60:   # let them land: nobody leaves prints in the air
		await get_tree().physics_frame
		if player.is_on_floor():
			break
	player.set_physics_process(false)   # and stay landed while they are carried along
	for i in 14:
		player.global_position += Vector3(0.9, 0, 0)
		await get_tree().physics_frame
	player.set_physics_process(true)
	player.global_position = start
	var placed_n := kp.placed
	kp.queue_free()
	var far := Node3D.new()   # the yard parts in a spot of their own, like check_snow
	far.position = Vector3(500, 0, 500)
	host.add_child(far)
	var snow := Snowfall.new()
	var props := OutsideProps.new()
	var fire := Bonfire.new()
	var birds := Birds.new()
	for n in [snow, props, fire, birds]:
		far.add_child(n)
	ChimneySmoke.chimney(far)
	await get_tree().process_frame
	await get_tree().process_frame
	if props.placed.size() < 20 or props.rocker == null or props.chimes == null:
		return "outside props: %d placed" % props.placed.size()
	for k in props.placed:   # no filler inside the fence
		var at: Vector3 = props.placed[k].position
		if (k.begins_with("Prop_grass") or k.begins_with("Prop_branch") or k.begins_with("Prop_boulder")) and absf(at.x) < YardFence.FX and at.z > YardFence.FZ0 and at.z < YardFence.FZ1:
			return "%s lies about inside the fence" % k
	for p: Vector3 in OutsideProps.POLES:   # the string lights hang from hooks at these spots
		if not props.placed.has("Prop_lightpole@%.2f,%.2f" % [p.x, p.z]):
			return "no light pole at %s" % p
	# the yard is earned: nothing of a later name shows, blocks or can be used
	var full := Rank.hold
	for r in Rank.LIST.size():
		Rank.hold = r
		Rank.refresh(get_tree())
		for c in props.get_children():
			if c.has_meta("rank") and ((c as Node3D).visible != (r >= c.get_meta("rank")) or (c.process_mode == Node.PROCESS_MODE_DISABLED) == (c as Node3D).visible):
				return "%s, earned at %d, is wrong at %d" % [c.name, c.get_meta("rank"), r]
		if fire.visible != (r >= 6) or (fire._label() != "") != (r >= 6) or props.rocker.visible != (r >= 2):
			return "the fire circle or the rocker is wrong at rank %d" % r
	Rank.hold = full
	Rank.refresh(get_tree())
	var g := {"guestsServed": 11, "critics": 1, "rank": 1, "coins": 5, "earned": 5}
	if Rank.settle(g) != [2, 3] or g.coins != 100 or g.rank != 3 or Rank.settle(g) != [] or Rank.of(0) != 0 or Rank.of(999) != 7:
		return "new names are not paid once each: %s" % g
	var old := {"guestsServed": 20, "critics": 0}
	GameState.MIGRATIONS[-1].call(old)
	if old.rank != 4:
		return "an old save with 20 guests starts as rank %s" % old.rank
	var stood := player.global_position
	for s in OutsideProps.SEATS:   # sit down and get up again, back where you stood
		props._sit(player, s)
		if not player.seated or player.global_position.distance_to(props.to_global(s[0])) > 0.05:
			return "the seat at %s does not take the keeper" % s[0]
		props._sit(player, s)
		if player.seated or player.global_position.distance_to(stood) > 0.05:
			return "getting up from the seat at %s left the keeper at %s" % [s[0], player.global_position]
	props._sit(player, OutsideProps.SEATS[0])   # on the swing your own legs hang from the seat, and your eyes ride on it
	for i in 3:
		await get_tree().physics_frame
	var you := props._sitter
	var off: float = player.global_position.distance_to(props.to_global(OutsideProps.SEATS[0][0]))
	if you == null or not you._legs.is_visible_in_tree() or not props._swing.is_ancestor_of(you) or off > 0.3:
		return "sitting on the swing you have no legs (%s), or you are %.2f m off it" % [you, off]
	props._sit(player, OutsideProps.SEATS[0])
	for i in 2:
		await get_tree().physics_frame
	if is_instance_valid(you) and not you.is_queued_for_deletion() or props._rider != null or player.global_position.distance_to(stood) > 0.3:
		return "getting up from the swing left your legs on it, or you (%s)" % player.global_position
	while player.blending():   # the next check aims with this camera
		await get_tree().process_frame
	if placed_n < 3 and np.count_of("keeper") <= before_prints:
		return "no footprints after walking the yard (placed %d)" % placed_n
	# the woods: 1.0's seed and rules give the same counts every time, and nothing stands in the yard
	var woods := Forest.new()
	far.add_child(woods)
	if woods.decor.size() < 250 or woods.decor.any(func(t): return absf(t.x) < 8.0 and t.z > -13.0 and t.z < 11.0):
		return "forest: %d trees (want ~313), some inside the yard" % woods.decor.size()
	if woods.get_children().any(func(n): return n is MultiMeshInstance3D and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
		return "forest: some trees throw no shadow and float on the snow by day"
	var drifts := Drifts.new()
	far.add_child(drifts)
	if drifts.heaps.size() < 8:
		return "drift heaps: only %d placed" % drifts.heaps.size()
	# snow follows the weather
	var was_event = GameState.n.get("event", "")
	GameState.n["event"] = "blizzard"
	for i in 150:
		snow._process(0.1)
	var storm_amt := Snowfall.amt
	var storm_wind := Snowfall.speed
	GameState.n["event"] = "clear"
	for i in 150:
		snow._process(0.1)
	var clear_amt := Snowfall.amt
	var clear_wind := Snowfall.speed
	GameState.n["event"] = was_event
	if storm_amt < clear_amt * 2.0 or storm_wind < clear_wind * 2.0 or snow.dens.y > 0.5:
		return "snowfall: blizzard %.2f/%.2f vs clear %.2f/%.2f, mid layer %.2f" % [storm_amt, storm_wind, clear_amt, clear_wind, snow.dens.y]
	var smoke := far.get_node_or_null("ChimneySmoke") as GPUParticles3D
	GameState.n["fire"] = 60.0
	if smoke == null:
		return "no chimney smoke"
	smoke._process(0.1)
	if not smoke.emitting:
		return "the chimney does not smoke with the fire going"
	# the bonfire lights with a log
	GameState.n["pit"] = false
	GameState.n["wood"] = 0
	if fire.light_it():
		return "the bonfire lit without firewood"
	GameState.n["wood"] = 2
	if not fire.light_it() or GameState.n.wood != 1 or not GameState.n.pit or not fire.near(fire.global_position + Vector3(2, 0, 0)):
		return "the bonfire did not light with a log"
	fire._process(0.1)
	if not (fire.flames.emitting and fire.embers.emitting and fire.smoke.emitting and fire.embers.trail_enabled):
		return "the lit bonfire is missing its flames, sparks or smoke"
	GameState.n["pit"] = false
	# a bird flushes when the keeper walks up, and calms down when far
	var saved := player.global_position
	var b: Birds.Bird = null
	for c in birds.birds:
		if c.st == "perch" or c.st == "ground":
			b = c
	if b == null:
		return "no bird sat anywhere"
	var before := birds.flushes
	player.global_position = far.to_global(b.g.position + Vector3(0.6, -0.5, 0.0))
	birds._process(0.05)
	if birds.flushes <= before or b.st != "fly":
		player.global_position = saved
		return "a bird did not flush when the keeper came to 0.6 m (flushes %d, state %s)" % [birds.flushes, b.st]
	for i in 200:   # let it land
		birds._process(0.1)
	player.global_position = saved
	far.queue_free()
	return ""
