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
			if not load(Sfx.BAKED + "%s_%d.wav" % [name, i] if not String(name).ends_with("_loop") else Sfx.BAKED + name + ".wav") is AudioStream:
				return "audio: %s_%d does not load" % [name, i]
	Sfx.played.clear()
	GameState.hour_struck.emit(2)
	await get_tree().create_timer(1.6).timeout
	if int(Sfx.played.get("strike", 0)) != 0:   # the lone sine strike is gone (it sounded creepy); the hour still passes
		return "audio: the clock still strikes, %d played" % int(Sfx.played.get("strike", 0))
	Sfx.step(Vector3(0, 0, 1.0))
	if not Sfx.played.keys().any(func(k): return String(k).begins_with("step_")):
		return "audio: a step made no sound call (%s)" % [Sfx.played]
	if int(Sfx.index.get("step_out", 0)) < 5 or int(Sfx.index.get("step_deep", 0)) < 5:   # the recorded snow (bake_surface_steps.py)
		return "audio: snow steps not baked: %s / %s" % [Sfx.index.get("step_out"), Sfx.index.get("step_deep")]
	for i in 20:
		var was = Sfx._last_pick.get("step_out", -1)
		Sfx.play("step_out", null, 0.0)
		if Sfx._last_pick["step_out"] == was:
			return "audio: the same snow step played twice running"
	var bad := await _surfaces()
	if bad != "":
		return bad
	Sfx.voice(300.0)
	if not Sfx.played.has("blip"):
		return "audio: voice blip missing"
	# the record player: each press puts on the next track (1.0 nextRecord), round all three and back
	var seen := []
	for i in 4:
		var want: String = Sfx.next_record_name()
		var got: String = Sfx.next_record()
		var path: String = Sfx._music.stream.resource_path if Sfx._music.stream else ""
		if got != want or not Sfx._music.playing or not path.ends_with(Sfx.TRACKS[Sfx.TRACK_NAMES.find(got)] + ".mp3"):
			return "audio: next record said '%s', played '%s' (%s, playing %s)" % [want, got, path, Sfx._music.playing]
		seen.append(got)
	if seen[0] == seen[1] or seen[0] != seen[3]:
		return "audio: records did not cycle: %s" % [seen]
	queue_free()
	return ""


## Footsteps by surface (Sfx._paved, tools/bake_surface_steps.py): the cabin's boards are wood, the gift rug by the hearth
## carpet, the yard snow; every surface's recording is baked.
func _surfaces() -> String:
	for k in ["step_in", "step_boards", "step_dock", "step_out", "step_deep", "step_walk", "step_road", "step_carpet", "step_tile"]:
		if int(Sfx.index.get(k, 0)) < 4:
			return "audio: %s has %d baked steps" % [k, int(Sfx.index.get(k, 0))]
	var inn = Sfx._inn()
	if inn == null:
		return ""
	var gifts = GameState.g.get("gifts", {})
	GameState.g["gifts"] = {"rug": true}
	inn.dress.refresh()
	await get_tree().physics_frame
	var got := [Sfx._paved(inn.to_global(Vector3(2.4, 0.05, 2.2)), "step_in"), Sfx._paved(inn.to_global(Vector3(0.05, 0.05, -1.15)), "step_in"),
		Sfx._paved(inn.to_global(Vector3(7.0, 0.1, 10.0)), "step_out")]
	GameState.g["gifts"] = gifts
	inn.dress.refresh()
	if got != ["step_in", "step_carpet", "step_out"]:
		return "audio: the inn's floor, rug and yard sounded %s, not wood, carpet, snow" % [got]
	return ""
