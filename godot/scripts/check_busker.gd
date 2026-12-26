class_name CheckBusker
## Amos in the square's bandstand (town_busker.gd), part of `-- --inn --check`: his tunes add up and can be fingered; he walks over from home
## with the guitar on his back, sits on his stool, plays, rests and starts another; people come to listen; the game's music makes way near him
## and comes back; talking stops the song; he goes home; and he stays in on his days off and in a storm.


static func run(life: TownLife, player: Node3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var night := int(GameState.g.night)
	var event = GameState.n.get("event", "")
	GameState.n["event"] = "calm"
	GameState.g.night = 1
	player.cam.make_current()
	life.crowd.enable(false)
	var why = await _run(life, player)   # untyped: a script error inside returns null
	life.talking = ""
	GameState.g.night = night
	GameState.n["event"] = event
	NightClock.hold = -1.0
	CheckTownLife.clear(life)
	life.crowd.enable(true)
	player.global_position = at
	player.rotation.y = yaw
	return why if why is String else "busker: the check stopped on a script error"


static func songs() -> String:
	for s: Dictionary in BuskerSongs.ALL:
		var sum := 0.0
		for n in String(s.tune).split(" "):
			sum += float(n.get_slice(":", 1))
		var want: float = s.chords.size() * s.bar + s.pickup
		if sum > want or sum < want - s.pickup:   # the last bar gives the pickup its beat back
			return "busker: %s lasts %.1f beats, its chords %.1f" % [s.name, sum, want]
		for c in "/".join(PackedStringArray(s.chords)).split("/"):
			if not Guitar.CHORDS.has(c):
				return "busker: %s wants the chord %s, which the guitar doesn't know" % [s.name, c]
		var was := -1.0
		for n in BuskerSongs.notes(s):
			if n[1] < 0 or n[1] > 5 or n[2] < 0 or n[2] > 12 or n[0] < was:
				return "busker: %s has a note nobody could play: %s" % [s.name, n]
			was = n[0]
	return ""


static func _run(life: TownLife, player: Node3D):
	var tree := player.get_tree()
	var hz := Engine.physics_ticks_per_second / Engine.time_scale
	var bad := songs()
	if bad != "":
		return bad
	var k := life.busker
	var f: Dictionary = life._folk["amos"]
	if not TalkType.voice(f.name).known:
		return "busker: he has no voice"
	# his days
	for v in [[1, 16.0, "bandstand"], [3, 16.0, f.home], [1, 13.5, f.home], [1, 22.0, f.home]]:
		GameState.g.night = v[0]
		if TownFolk.where(f, v[1], life.walk_hours).place != v[2]:
			return "busker: night %d at %.1f he is at %s, not %s" % [v[0], v[1], TownFolk.where(f, v[1], life.walk_hours).place, v[2]]
	GameState.g.night = 1
	GameState.n["event"] = "blizzard"
	if TownBusker.out():
		return "busker: he plays in a blizzard"
	GameState.n["event"] = "calm"
	# on his way over, seen: the guitar is on his back
	CheckTownLife.clear(life)
	var stand := life.to_world("bandstand")
	NightClock.hold = 14.0
	CheckTownLife._stand_off(player, stand, 6.0, Vector3(0, 0, 1))   # on the flagstones: any farther is the street, and a car takes the keeper along
	var b: Guest
	for h in 40:   # the clock a little on at a time, until he comes into the square
		NightClock.hold = 14.25 + h * 0.02
		for _k in 6:
			await tree.physics_frame
		b = life.bodies.get("amos")
		if b != null and not life._st.amos.arrived:
			break
	if b == null or life._st.amos.arrived:
		return "busker: nobody saw him walk to the bandstand"
	for _k in 3:   # the guitar is on him the frame after he comes
		await tree.physics_frame
	if k._guitar == null or k._lap or k._guitar.position.z > 0.0:
		return "busker: he walks without the guitar on his back"
	NightClock.hold = 16.0
	for _k in int(hz * 60.0):
		await tree.physics_frame
		if k.playing():
			break
	b = life.bodies.get("amos")
	if not k.playing() or b == null:
		return "busker: he never started to play (%s)" % [life._st.get("amos", {}).get("arrived")]
	if absf(b.global_position.y - (stand.y)) > 0.25 or life._st.amos.sit_k < 1.0:
		return "busker: he isn't sitting on the boards (%s, the place %s)" % [b.global_position, stand]
	var stool := life.to_global(TownBusker.STOOL)
	if Vector2(b.torso.global_position.x - stool.x, b.torso.global_position.z - stool.z).length() > 0.3:
		return "busker: he sits %.2f m off his stool" % Vector2(b.torso.global_position.x - stool.x, b.torso.global_position.z - stool.z).length()
	for _k in int(hz * 4.0):
		await tree.physics_frame
	if k.played < 4:
		return "busker: %d notes in four seconds" % k.played
	for i in 2:
		var hand: Vector3 = k._guitar.to_local(b.elbows[i].to_global(b.hand_offs[i]))
		var want := Vector3(0, Guitar.PICK_AT if i else Guitar.fret_y(3), 0.03)
		if absf(hand.x) > 0.10 or absf(hand.y - want.y) > 0.17 or hand.z < -0.03 or hand.z > 0.14:
			return "busker: his %s hand is off the guitar, at %s" % [["left", "right"][i], hand]
	if not Sfx.hush or Sfx.now_playing() != BuskerSongs.ALL[k.song].name:
		var cam := player.get_viewport().get_camera_3d()
		return "busker: the game's music plays over his (hush %s, sign '%s', song %d, the camera %s is %.1f m off, the keeper %.1f m, seen %s, he sits %s, %s)" % [Sfx.hush, Sfx.now_playing(), k.song, cam.get_path(), cam.global_position.distance_to(stand), player.global_position.distance_to(stand), player.is_visible_in_tree(), k.body != null, life._st.amos.sit_k]
	CheckTownLife._stand_off(player, stand, 34.0, Vector3(-1, 0, 0))
	for _k in 6:
		await tree.physics_frame
	if Sfx.hush or Sfx.busking != "":
		return "busker: the music stays away 34 m off"
	CheckTownLife._stand_off(player, stand, 6.0, Vector3(0, 0, 1))
	# somebody stops to listen, only while he plays
	var c := life.crowd
	c.enable(true)
	if not c.spots(16.0).any(func(s): return String(s.name).begins_with("listen_")):
		return "busker: nobody can stop to listen"
	c.enable(false)
	# talking stops him, and then he goes on
	life.talking = "amos"
	for _k in 6:
		await tree.physics_frame
	if k.playing() or Sfx.hush:
		return "busker: he plays on while you talk"
	life.talking = ""
	for _k in int(hz * 8.0):
		await tree.physics_frame
	if not k.playing():
		return "busker: he didn't take it up again"
	var first := k.song
	k.t = k._notes[-1][0] + 1.0
	k._next = k._notes.size()
	for _k in int(hz * 18.0):
		await tree.physics_frame
		if k.playing() and k.song != first:
			break
	if not k.playing() or k.song == first:
		return "busker: no second song"
	# home again
	NightClock.hold = 20.8
	for _k in int(hz * 4.0):
		await tree.physics_frame
	if k.playing() or Sfx.hush or life._st.amos.to != f.home:
		return "busker: he stays past his time"
	return ""
