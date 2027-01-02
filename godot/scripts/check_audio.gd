extends Node
## `--check` for port PR 22's audio: the five buses exist, a slider at 0 mutes its bus, every baked sound loads, the wall clock
## stays silent on `GameState.hour_struck` (its sine strike was removed), the record player cycles the music, and the hooks (a step by kind, the meow) reach `Sfx.play`. Returns "" or why it failed.

const D := preload("res://data/guests_data.gd")
const SD := preload("res://data/story_data.gd")


func run(host: Node, player: Node3D) -> String:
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
	GameState.settings.master_vol = 0.0
	Sfx.apply_volumes()
	if not AudioServer.is_bus_mute(0):
		return "audio: master at zero should mute all sounds"
	GameState.settings.master_vol = 0.5
	Sfx.apply_volumes()
	if AudioServer.is_bus_mute(0) != Sfx._silent_run() or not is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.45)):
		return "audio: master at half should halve the original gain and respect muted runs"
	for pair in [["music", "Music"], ["amb", "Ambience"], ["sfx", "SFX"], ["menu_vol", "UI"]]:
		GameState.settings[pair[0]] = 0.0
		Sfx.apply_volumes()
		if not AudioServer.is_bus_mute(AudioServer.get_bus_index(pair[1])):
			return "audio: %s at 0 does not mute its bus" % pair[0]
		GameState.settings[pair[0]] = 0.5
		Sfx.apply_volumes()
		if AudioServer.is_bus_mute(AudioServer.get_bus_index(pair[1])):
			return "audio: %s at .5 is muted" % pair[0]
	GameState.settings.sfx = 0.0
	Sfx.apply_volumes()
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")):
		return "audio: effects mute must also silence the menus"
	Sfx.play("ui_card", null, 0.0)
	var clicks := int(Sfx.played.get("ui_press", 0))
	Sfx.play("ui_press", null, 0.0)
	if Sfx.played.get("ui_press", 0) != clicks:
		return "audio: a tab and the pause menu clicked together"
	GameState.settings = keep
	Sfx.apply_volumes()
	for retired in ["combo0", "combop0", "quarter1", "arc_win", "five_stars"]:
		if Sfx.index.has(retired):
			return "audio: retired reward sound " + retired
	if Sfx.index.size() < 50:
		return "audio: baked index has %d sounds" % Sfx.index.size()
	for name in Sfx.index:
		for i in int(Sfx.index[name]):
			if not load(Sfx.file(name, i)) is AudioStream:
				return "audio: %s_%d does not load" % [name, i]
	for kind in ["sedan", "wagon", "pickup", "hatch", "taxi", "plow"]:
		var motor := TrafficMotor.new(kind)
		var clip := motor.stream as AudioStreamWAV
		motor.rev(0.0, 7.0)
		var idle := motor.pitch_scale
		motor.rev(7.0, 7.0)
		var faster := motor.pitch_scale > idle
		motor.free()
		if not clip or clip.loop_mode != AudioStreamWAV.LOOP_FORWARD or not faster:
			return "audio: %s motor is missing, unlooped or flat" % kind
	if Sfx.pads.size() < 130:
		return "audio: the generated sounds' index has %d" % Sfx.pads.size()
	for h in Sfx.HOLDS:
		var loop := Sfx._holds[h].p.stream as AudioStreamWAV
		if loop == null or loop.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			return "audio: the held loop %s is missing or does not loop" % h
	var door := DoorSwing.new(Node3D.new())   # a shop door with the keeper at it: it opens, and its bell rings
	door.add_child(door.hinge)
	add_child(door)
	door.hinge.global_position = player.global_position
	door.hinge.rotation.y = 0.0
	door.bell = true
	door._settled = true
	var others := get_tree().get_nodes_in_group("walkers").filter(func(w): return not w.is_in_group("player"))
	for w: Node in others:   # a passer-by at the door would open it
		w.remove_from_group("walkers")
	door._physics_process(0.1)
	for w: Node in others:
		w.add_to_group("walkers")
	if door.hinge.rotation.y != 0.0:
		return "audio: a shop door opened by itself for the keeper"
	door.swing()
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
	var boot_at := Vector3(0, 0, 1.0)
	var surface := Sfx.underfoot(boot_at)
	Sfx.step(boot_at, false, true)
	if not Sfx.played.has("run_" + surface):
		return "audio: running still uses the walking clip"
	Sfx.jump(boot_at)
	Sfx.land(boot_at, 4.0)
	if not Sfx.played.has("boot_push") or not Sfx.played.has("land_" + surface):
		return "audio: missing takeoff or landing"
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
	# the babble: every letter of every voice is there, nobody shares one, everybody who speaks has their own
	var from := Time.get_ticks_msec()
	for i in 30:
		TalkType.syllable("Good evening", i % 4, null, TalkType.voice("Hob"))
		OS.delay_msec(10)
	var heard := int(Sfx.played.get("say", 0))
	var took := Time.get_ticks_msec() - from   # 0.3 s, or more on a busy machine
	if heard < 3 or heard > took / TalkType.GAP + 1:
		return "audio: %d syllables in %d ms, one every %d ms at the most" % [heard, took, TalkType.GAP]
	TalkType.step("*nods*", 0.0, 1.0, 38.0, null, TalkType.voice("Opal"))
	if int(Sfx.played.say) != heard:
		return "audio: what somebody does was read out"
	var whose := {}
	for who: String in TalkType._people:
		var file: String = TalkType._people[who][0]
		if not whose.has(file):
			whose[file] = who
			var st := load(Sfx.VOICES + file + ".wav") as AudioStreamWAV
			if st == null or st.format != AudioStreamWAV.FORMAT_16_BITS or st.data.size() != roundi(Sfx.SYLLABLE * st.mix_rate) * 2 * 26:
				return "audio: the voice of %s is not 26 uncompressed syllables" % who
	var speakers: Array = ["You f", "You m", "Hob"] + D.GENERIC.names + RoadPeople.NAMES + RoadPeople.KIDS + Driveway.MAIL.map(func(l): return l[0])
	for book: Script in [D, SD, preload("res://data/quests_data.gd"), TownFolk]:
		for c in book.get_script_constant_map().values():
			_speakers(c, speakers)
	for o in TownFolk.OUTFITS:
		speakers.append(o.tripo)
	for place in Menus.PLACES.values():
		speakers.append("From " + place.off)
	if speakers.size() < 100:
		return "audio: found only %d people who speak" % speakers.size()
	for who in speakers:
		if not TalkType.voice(String(who)).known:
			return "audio: %s has no voice of their own (tools/pad_sounds/cast.py)" % who
	for sound in ["loop_bonfire", "loop_soup", "loop_tub", "loop_fryer", "loop_grill", "loop_bakery", "loop_heater", "loop_street", "loop_sleet", "loop_lift", "loop_carve", "ski_gate_0"]:
		if not ResourceLoader.exists(Sfx.PADS + sound + ".wav"):
			return "audio: no " + sound
	for sound in ["knock_shy", "knock_loud", "knock_tune", "crash_hard", "fry_basket", "laugh_f", "laugh_m", "ui_press",
			"crouch_down", "stand_up", "boot_push", "land_in", "land_out", "land_deep", "land_boards", "land_dock",
			"land_walk", "land_road", "land_water", "land_ice",
			"run_in", "run_out", "run_deep", "run_boards", "run_dock", "run_walk", "run_road", "run_water", "run_ice",
			"eat_crunch", "eat_soft", "eat_straw", "eat_drink", "eat_soup",
			"slot_cloth", "upgrade_fit", "chair_settle", "soup_finish", "veg_sweep", "soup_light", "soup_heavy", "perfect_hit", "perfect_run",
			"dash_relay", "seat_sink", "gear_catch", "dash_switch", "dash_bump", "door_frost",
			"ui_switch", "ui_dial", "ui_card", "ui_book", "ui_wood", "ui_stop", "cup_wave", "cup_set", "cup_lift", "cup_spill",
			"shovel_dig", "shovel_toss", "shovel_scrape", "snow_thump", "squeak", "mitten_wipe", "snow_brush",
			"warm_hands", "wool_move", "warm_sigh", "cool_spoon", "ledger_pay", "extra_tip", "friend_bell", "ledger_sign", "bear_huff", "yeti_hum",
			"ski_clunk", "ski_lever", "ski_cough", "ski_clip", "ski_land"]:
		if int(Sfx.index.get(sound, 0)) < 2:
			return "audio: %s has %d takes" % [sound, int(Sfx.index.get(sound, 0))]
	var pad := CozyPad.new()
	var singles := int(Sfx.played.get("perfect_hit", 0))
	var streaks := int(Sfx.played.get("perfect_run", 0))
	for grade in ["perfect", "good", "perfect", "perfect", "perfect", "miss"]:
		pad.burst(50, 50, grade)
	if Sfx.played.get("perfect_hit", 0) != singles + 3 or Sfx.played.get("perfect_run", 0) != streaks + 1:
		return "audio: perfect hits or streaks sounded out of order"
	singles = int(Sfx.played.get("perfect_hit", 0))
	pad.burst(50, 50, "perfect", false)
	if Sfx.played.get("perfect_hit", 0) != singles:
		return "audio: a perfect cut at the block chimed"
	for pay in [["coins_in", 3], ["coins_big", 12]]:
		var before := int(Sfx.played.get(pay[0], 0))
		GameState.g["coins"] = int(GameState.g.get("coins", 0)) + int(pay[1])
		await get_tree().process_frame
		await get_tree().process_frame
		if Sfx.played.get(pay[0], 0) != before + 1:
			return "audio: %d coins came in without %s" % [pay[1], pay[0]]
		GameState.g["coins"] = int(GameState.g.coins) - int(pay[1])
		await get_tree().process_frame
		await get_tree().process_frame
	Sfx.bed("fryer", Vector3.ZERO)
	if not Sfx._holds.has("bed_fryer"):
		return "audio: the fryer makes no sound"
	for want: String in Sfx.RECORDS:   # the shelf and the player themselves: check_vinyl.gd
		Sfx.play_record(want)
		var stream := Sfx._music.stream as AudioStreamMP3
		if Sfx.track_name() != want or not Sfx.record_on() or not stream or stream.loop or stream.resource_path != Sfx.record_path(want):
			return "audio: wrong or looping record (wanted %s, got %s)" % [want, Sfx.track_name()]
	var follows := _moments()
	if follows != "":
		return "audio: " + follows
	queue_free()
	return ""


class Sitter extends Node:
	var state := "sitting"


## The night's music by what goes on in the inn: its tone, and a song that suits it once the moment has lasted. A record is left alone.
func _moments() -> String:
	var n: Dictionary = GameState.n
	var was := {"live": n.get("live", false), "event": n.get("event", ""), "over": n.get("over", false)}
	var inn := Node3D.new()   # this scene keeps its inn deeper than Sfx looks: one in its place, and a camera to walk out with
	inn.name = "Inn"
	get_tree().current_scene.add_child(inn)
	var eye := Camera3D.new()
	inn.add_child(eye)
	eye.position = Vector3(0, 1.6, .5)
	var before := get_viewport().get_camera_3d()
	eye.make_current()
	var others := get_tree().get_nodes_in_group("guests")
	for x in others:
		x.remove_from_group("guests")
	n.live = true
	n.over = false
	n.event = "blizzard"
	var why := "a storm changed a record" if Sfx.moment() != "" else ""
	Sfx._song_over()   # off comes the record
	Sfx._quiet = 0.0
	n.event = ""
	Sfx.start_music()
	var folk: Array = []
	for i in 2:
		var s := Sitter.new()
		add_child(s)
		s.add_to_group("guests")
		folk.append(s)
	eye.position.z = 40.0
	if why == "" and (not Sfx._outside() or Sfx.moment() != ""):
		why = "the busy room is heard far outside"
	eye.position.z = .5
	for want in ["busy", "asleep", "storm"]:
		if want == "asleep":
			for s in folk:
				s.state = "asleep"
		elif want == "storm":
			n.event = "wind"
		if why == "" and Sfx.moment() != want:
			why = "the moment is '%s', not '%s'" % [Sfx.moment(), want]
		Sfx._music.seek(Sfx.SONG_LEAST + 5.0)
		for i in 200:
			Sfx._follow(.1)
		if why == "" and Sfx.track_name() not in Sfx.MOMENT_SONGS[want]:
			why = "%s: still playing %s at %.0f s" % [want, Sfx.track_name(), Sfx._music.get_playback_position()]
		if why == "" and not absf(Sfx._tone.get_band_gain_db(5) - float(Sfx.TONES[want][1][5])) < 1.0:
			why = "%s: the tone is %.1f dB" % [want, Sfx._tone.get_band_gain_db(5)]
	Sfx.radio(0)
	if why == "" and Sfx.moment() != "":
		why = "a storm reaches the car radio"
	Sfx.radio_off = false
	Sfx.stop_music()
	for s in folk:
		s.free()
	for x in others:
		x.add_to_group("guests")
	n.merge(was, true)
	if before:
		before.make_current()
	inn.free()
	for i in 300:
		Sfx._follow(.1)
	if why == "" and absf(Sfx._loud - 1.0) > .02:
		why = "the music did not come back to itself"
	return why


## Adds the name of everybody with a role in a data table, however deep.
static func _speakers(v, into: Array) -> void:
	if v is Dictionary:
		if v.has("name") and v.has("role"):
			into.append(v.name)
		for k in v:
			_speakers(v[k], into)
	elif v is Array:
		for x in v:
			_speakers(x, into)
