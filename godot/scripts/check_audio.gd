extends Node
## `--check` for port PR 22's audio: the five buses exist, a slider at 0 mutes its bus, every baked sound loads, the wall clock
## stays silent on `GameState.hour_struck` (its sine strike was removed), the record player cycles the music, and the hooks (a step by kind, the meow) reach `Sfx.play`. Returns "" or why it failed.


func run(host: Node, _player: Node3D) -> String:
	host.add_child(self)
	for b in ["Master", "Music", "Ambience", "SFX", "Voice"]:
		if AudioServer.get_bus_index(b) < 0:
			return "audio: bus %s is missing" % b
	# 2.0 room sound: reverb on SFX, a low-pass on Ambience, and the Muffled bus feeding SFX
	if not AudioServer.get_bus_effect(AudioServer.get_bus_index("SFX"), 0) is AudioEffectReverb:
		return "audio: SFX has no room reverb"
	if not AudioServer.get_bus_effect(AudioServer.get_bus_index("Ambience"), 0) is AudioEffectLowPassFilter:
		return "audio: Ambience has no low-pass"
	var mb := AudioServer.get_bus_index("Muffled")
	if mb < 0 or AudioServer.get_bus_send(mb) != "SFX":
		return "audio: the Muffled bus is missing or does not feed SFX"
	var keep: Dictionary = GameState.settings.duplicate()
	for pair in [["music", "Music"], ["amb", "Ambience"], ["sfx", "SFX"]]:
		GameState.settings[pair[0]] = 0.0
		Sfx.apply_volumes()
		if not AudioServer.is_bus_mute(AudioServer.get_bus_index(pair[1])):
			return "audio: %s at 0 does not mute its bus" % pair[0]
		GameState.settings[pair[0]] = 0.5
		Sfx.apply_volumes()
		if AudioServer.is_bus_mute(AudioServer.get_bus_index(pair[1])):
			return "audio: %s at .5 is muted" % pair[0]
	GameState.settings = keep
	Sfx.apply_volumes()
	if Sfx.index.size() < 50:
		return "audio: baked index has %d sounds" % Sfx.index.size()
	for name in Sfx.index:
		for i in int(Sfx.index[name]):
			if not load(Sfx.file(name, i) if not String(name).ends_with("_loop") else Sfx.BAKED + name + ".wav") is AudioStream:
				return "audio: %s_%d does not load" % [name, i]
	if Sfx.pads.size() < 130:
		return "audio: the generated sounds' index has %d" % Sfx.pads.size()
	for h in Sfx.HOLDS:
		var loop := Sfx._holds[h].p.stream as AudioStreamWAV
		if loop == null or loop.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			return "audio: the held loop %s is missing or does not loop" % h
	var door := DoorSwing.new(Node3D.new())   # a shop door with the keeper at it: it opens, and its bell rings
	door.add_child(door.hinge)
	add_child(door)
	door.hinge.global_position = _player.global_position
	door.hinge.rotation.y = 0.0
	door.bell = true
	door._settled = true
	Sfx.played.clear()
	door._physics_process(0.1)
	var rang := int(Sfx.played.get("shop_bell", 0))
	door._physics_process(0.1)
	if rang != 1 or int(Sfx.played.get("shop_bell", 0)) != 1:
		return "audio: a shop door opened and its bell rang %d times" % int(Sfx.played.get("shop_bell", 0))
	door.free()
	Sfx.played.clear()
	GameState.hour_struck.emit(2)
	await get_tree().create_timer(1.6).timeout
	if int(Sfx.played.get("strike", 0)) != 0:   # the lone sine strike is gone (it sounded creepy); the hour still passes
		return "audio: the clock still strikes, %d played" % int(Sfx.played.get("strike", 0))
	Sfx.step(Vector3(0, 0, 1.0))
	if not Sfx.played.has("step_in") and not Sfx.played.has("step_out") and not Sfx.played.has("step_boards"):
		return "audio: a step made no sound call"
	if int(Sfx.index.get("step_out", 0)) < 5 or int(Sfx.index.get("step_deep", 0)) < 5:   # the recorded snow (bake_walk_steps.py)
		return "audio: snow steps not baked: %s / %s" % [Sfx.index.get("step_out"), Sfx.index.get("step_deep")]
	for kind in ["step_out", "step_deep", "step_in", "step_boards", "step_dock", "step_road", "step_walk", "step_water"]:   # in sync: each clip hits as the boot lands
		for i in int(Sfx.index.get(kind, 0)):
			var pcm: PackedByteArray = FileAccess.get_file_as_bytes(Sfx.BAKED + "%s_%d.wav" % [kind, i]).slice(44)   # the bake itself: the import is compressed
			var top := 0
			var early := 0
			for k in range(0, pcm.size() - 1, 2):
				var a := absi(pcm.decode_s16(k))
				top = maxi(top, a)
				if k < 32 * 2 * 60:   # the first 60 ms at 32 kHz
					early = maxi(early, a)
			if early < top * 0.5:
				return "audio: %s_%d starts late, so it lags the boot" % [kind, i]
	var ps := Sfx._inn().get_node_or_null("PorchSnow") as PorchSnow if Sfx._inn() else null
	if ps:   # the porch: boards where it is swept, snow where it lies
		var at := ps.to_global(Vector3(0, 0, 4.2))
		var c = ps.cell_at(0.0, 4.2)
		if c == null:
			return "audio: no porch snow cell at the door"
		var lv: PackedFloat32Array = c.lv.duplicate()
		for want in [[0.0, "step_boards"], [0.2, "step_out"], [0.8, "step_deep"]]:
			c.lv.fill(want[0])
			var got := Sfx._porch_kind(ps, at)
			if got != want[1]:
				return "audio: a step on the porch under %.1f of snow sounded %s, not %s" % [want[0], got, want[1]]
		c.lv = lv
	for i in 20:
		var was = Sfx._last_pick.get("step_out", -1)
		Sfx.play("step_out", null, 0.0)
		if Sfx._last_pick["step_out"] == was:
			return "audio: the same snow step played twice running"
	# talk (TalkType): it taps, it rests at a full stop, less at a comma, not at all in "Mr. Flurry", and long frames lose no time
	Sfx.played.clear()
	var said := "Mr. Flurry, good evening. Come in!"
	var shown := 0.0
	var t := 0.0
	var at_comma := 0.0
	var at_stop := 0.0
	while shown < said.length() and t < 10.0:
		var i := int(shown)
		shown = TalkType.step(said, shown, 0.01, 38.0)
		t += 0.01
		if i == 11:
			at_comma += 0.01
		elif i == 25:
			at_stop += 0.01
	if absf(t - TalkType.secs(said, 38.0)) > 0.03 or TalkType.step(said, 0.0, 10.0, 38.0) != said.length():
		return "audio: a line took %.2f s to type, not %.2f" % [t, TalkType.secs(said, 38.0)]
	if at_comma < 0.15 or at_stop < at_comma + 0.15 or TalkType.rest(said, 3) != 0.0:
		return "audio: talk rests %.2f s at a comma, %.2f at a full stop, %.2f after Mr." % [at_comma, at_stop, TalkType.rest(said, 3)]
	if int(Sfx.played.get("talk", 0)) < 8:
		return "audio: %d typewriter taps in a line" % int(Sfx.played.get("talk", 0))
	for want: String in Sfx.RECORDS:   # the shelf and the player themselves: check_vinyl.gd
		Sfx.play_record(want)
		var stream := Sfx._music.stream as AudioStreamMP3
		if Sfx.track_name() != want or not Sfx.record_on() or not stream or stream.loop or stream.resource_path != Sfx.record_path(want):
			return "audio: wrong or looping record (wanted %s, got %s)" % [want, Sfx.track_name()]
	queue_free()
	return ""
