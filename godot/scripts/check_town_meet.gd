class_name CheckTownMeet
## Regulars stopping to talk (town_meet.gd), part of `-- --inn --check`, on the real timetables: Elias and Hazel on their
## square benches at 10 PM, then Bram and Pip passing at the corner by the post office about 4:42 PM with the clock running:
## Pip comes off the crossing as Bram reaches it, so Bram has to wait for Pip to be clear of the road.


static func run(life: TownLife, player: Node3D) -> String:
	var at := player.global_position
	var was := player.get_viewport().get_camera_3d()
	var night := int(GameState.g.night)
	var met: Dictionary = GameState.g.townMet.duplicate()
	var met_day: Dictionary = GameState.g.townMetDay.duplicate()
	GameState.g.townMet = {}
	player.cam.make_current()
	life.crowd.enable(false)
	var why = await _run(life, player)   # untyped: a script error inside returns null
	GameState.g.night = night
	GameState.g.townMet = met
	GameState.g.townMetDay = met_day
	NightClock.hold = -1.0
	life.crowd.enable(true)
	player.global_position = at
	if is_instance_valid(was):
		was.make_current()
	return why if why is String else "town meet: the check stopped on a script error"


## Fresh regulars at `hour`, the keeper 10 m off `spot` looking away from it.
static func _set_up(life: TownLife, player: Node3D, hour: float, spot: Vector3, away: Vector3, settle := 60) -> void:
	CheckTownLife.clear(life)
	NightClock.hold = hour
	CheckTownLife._stand_off(player, spot, 10.0, away)
	for _k in settle:
		await player.get_tree().physics_frame
	life.meets.reset()   # whoever got talking while they settled: from the top
	for _k in 6:   # they look round every 0.2 s, which is three frames here
		await player.get_tree().physics_frame


static func _said(b: Guest, life: TownLife, key: String) -> String:
	var l = life._st[key].idle.label
	return l.text if l != null and is_instance_valid(l) else ""


static func _run(life: TownLife, player: Node3D):
	var tree := player.get_tree()
	var hz := Engine.physics_ticks_per_second / Engine.time_scale   # physics frames in a game second: --check runs at time_scale 4
	if TownMeet.ok_spot(life, life.to_world("grocery_door_out")):
		return "town meet: a chat in a shop doorway is allowed"
	if TownMeet.ok_spot(life, life.to_global(Vector3(10, 0.1, 1.6))):
		return "town meet: a chat in the middle of the road is allowed"

	# neighbouring benches, without getting up
	await _set_up(life, player, 22.0, life.to_world("bench_square_1"), Vector3(1, 0, 0))
	var hazel: Guest = life.bodies.get("hazel")
	var elias: Guest = life.bodies.get("elias")
	if hazel == null or elias == null or life._st.hazel.sit_k < 1.0 or life._st.elias.sit_k < 1.0:
		return "town meet: the check wants Hazel and Elias sitting at 10 PM (%s)" % [life.bodies.keys()]
	var lines := {}
	var turned := 0.0
	var frames := 0
	while life.meets.with("hazel") == "elias" and frames < hz * 14.0:
		for k in ["hazel", "elias"]:
			var t := _said(life.bodies[k], life, k)
			if t != "":
				lines[t] = k
		turned = maxf(turned, absf(hazel.head.rotation.y))
		frames += 1
		await tree.physics_frame
	if frames == 0:
		return "town meet: Hazel and Elias, a bench apart, never talked (%.1f m, ok %s %s)" % [hazel.global_position.distance_to(elias.global_position), TownMeet.ok_spot(life, hazel.global_position), TownMeet.ok_spot(life, elias.global_position)]
	if frames < hz * 6.0 or frames >= hz * 14.0:
		return "town meet: the chat ran %.1f s, want 8 to 12" % (frames / hz)
	if lines.size() < 2 or lines.size() > 4 or not ("hazel" in lines.values() and "elias" in lines.values()):
		return "town meet: want two to four lines between them, heard %s" % [lines]
	if life._st.hazel.sit_k < 1.0 or life._st.elias.sit_k < 1.0:
		return "town meet: a bench chat got someone up"
	if life._st.hazel.idle.hold != "knit":
		return "town meet: Hazel put her knitting down to chat (%s)" % life._st.hazel.idle.hold
	if turned < 0.3:
		return "town meet: seated Hazel never looked round at Elias (%.2f)" % turned
	for _k in int(hz * 4.0):
		await tree.physics_frame
	if life.meets.with("hazel") != "":
		return "town meet: the same pair again the same night"

	# the next night, and the keeper speaking up
	GameState.g.night = int(GameState.g.night) + 1
	for _k in int(hz * 1.0):
		await tree.physics_frame
	if life.meets.with("hazel") != "elias":
		return "town meet: no chat again the next night"
	life.talk("hazel")
	if life.talking != "hazel":
		return "town meet: the keeper couldn't talk to Hazel mid-chat"
	if life.meets.with("hazel") != "" or life.meets.with("elias") != "":
		return "town meet: the chat went on while the keeper talked"
	for _k in 5:
		await tree.physics_frame
	if _said(elias, life, "elias") != "":
		return "town meet: Elias's line stayed up after the keeper spoke"
	(tree.get_first_node_in_group("guests_mgr") as Guests).convo.end()

	# two passing in the street, the clock running: they stop, then make it up
	var hour := 16.68   # Pip has just set off
	# hardly any settling: they walk on while the clock is held, and TownLife then puts one back for a second pass
	await _set_up(life, player, hour, life.to_global(Vector3(9.4, 0.2, -14.0)), Vector3(0.7, 0, 0.7), 6)   # off Pip's crossing: people wait for a keeper in their way
	var bram: Guest = life.bodies.get("bram")
	var pip: Guest = life.bodies.get("pip")
	if bram == null or pip == null:
		return "town meet: the check wants Bram and Pip out at 4:41 PM (%s)" % [life.bodies.keys()]
	var stopped := 0
	var moved := 0.0
	var from := Vector3.ZERO
	var late := func(k: String) -> bool: return life.bodies.has(k) and life._st[k].get("late", false)
	# A 12 s chat leaves them 10.8 m behind, made up at 0.27 m/s: about 53 s from here, 5:14 PM. 5:24 PM is the limit.
	while hour < 17.2 or (hour < 17.4 and (late.call("bram") or late.call("pip"))):
		hour += 1.0 / hz / NightClock.DAY_HOUR   # the afternoon's pace, as TownLife.walk_hours counts it
		NightClock.hold = hour
		await tree.physics_frame
		if life.bodies.get("bram") != bram:   # TownLife freed and rebuilt him out of sight: follow the new body
			bram = life.bodies.get("bram")
			from = bram.global_position if bram else Vector3.ZERO
		pip = life.bodies.get("pip")
		if bram and pip and life.meets.live.any(func(m): return m.a == "bram" and m.b == "pip" and m.coming == ""):
			if stopped == 0:
				for m in life.meets.live:
					if m.a == "bram" and m.b == "pip":
						m.secs = 12.0   # the longest chat every time, not a random one: the hardest to make up
				from = bram.global_position
				for g in [bram, pip]:   # off the asphalt and its crossings, by the road test the meetings use (walks stand at different heights)
					if not TownMeet.ok_spot(life, g.global_position):
						return "town meet: %s stopped in the road to talk (%s)" % [g.data.key, life.to_local(g.global_position)]
				if bram.global_position.distance_to(pip.global_position) > 3.1:
					return "town meet: stopped %.1f m apart" % bram.global_position.distance_to(pip.global_position)
			stopped += 1
			moved = maxf(moved, bram.global_position.distance_to(from))
	if stopped == 0:
		return "town meet: Bram and Pip passed without a word"
	if moved > 0.1:
		return "town meet: Bram walked on %.1f m mid-chat" % moved
	for k in ["bram", "pip"]:
		if not life.bodies.has(k):
			continue   # gone in at the end of the walk (TownLife frees a regular who arrived out of sight)
		var off: float = life.bodies[k].global_position.distance_to(life.spot(k))
		if off > 1.5 or life._st[k].get("late", false):
			return "town meet: %s is %.1f m off the timetable after the chat (late %s)" % [k, off, life._st[k].get("late", false)]
	print("town meet ok: Bram and Pip talked 12 s and had made it up by %.2f h" % hour)
	return ""
