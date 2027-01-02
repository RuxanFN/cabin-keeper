extends Node
## Autoload `Sfx`: the audio pass (port PR 22), 1.0's "Audio" section.
## Buses Master, Music, Ambience, SFX, Voice, UI (volumes from `GameState.settings`, 0 is silent), the night's music tracks,
## the fireplace and wind beds, the ambient gusts, beams and owls, the wall clock's strike, and every one-shot,
## recordings in assets/sfx/pads/ and assets/sfx/baked/ (each index.json lists the variants of each name).
## Other scripts call `Sfx.play("chop")` or `Sfx.play("step_out", pos)` (a Vector3 plays it from that spot) and nothing else.
## Gains are 1.0's numbers: music bus = slider * .55, tracks +1.1x, fire loop clamp(fireVol * 1.6, 0, 1.2), wind as in the
## frame loop. Silent under the dummy audio driver; nothing here fails when a file is missing.
## shortcuts: the draft whistle bed,
## the hiss and the room tone are left out; no master compressor.
## 2.0 room sound: the SFX and Voice buses carry a small-room reverb that is wet only indoors; the Ambience bus (wind, gusts,
## owls) is low-passed while the keeper is inside with the door shut; a positioned sound on the other side of the cabin wall
## plays on the Muffled bus (low-passed, then into SFX). The fire bed plays from the hearth so it pans as you turn.

const BAKED := "res://assets/sfx/baked/"
const PADS := "res://assets/sfx/pads/"   ## the sounds Codex's Sound generator made (tools/pad_sounds); one here plays instead of a baked one of the same name
const VOICES := "res://assets/sfx/voices/"   ## one recording per person (tools/pad_sounds/voices.py)
const SYLLABLE := 0.12
## In vinyl order. The first two records also score the menu and the opening.
const RECORDS := {
	"One More by the Fire": "ost/01-One-More-by-the-Fire.mp3",
	"Biscuit on Tiptoe": "ost/03-Biscuit-on-Tiptoe.mp3",
	"Soup for Six": "ost/04-Soup-for-Six.mp3",
	"Mittens on Main Street": "ost/05-Mittens-on-Main-Street.mp3",
	"Tucked In Upstairs": "ost/06-Tucked-In-Upstairs.mp3",
	"Cocoa Rings": "ost/07-Cocoa-Rings.mp3",
	"Paws in the Snow": "ost/08-Paws-in-the-Snow.mp3",
	"Last Ember": "ost/09-Last-Ember.mp3",
	"Maple Stack": "ost/10-Maple-Stack.mp3",
	"Red Sled": "ost/11-Red-Sled.mp3",
	"Save Me a Seat": "ost/12-Save-Me-a-Seat.mp3",
	"Whiskers in the Flour": "ost/13-Whiskers-in-the-Flour.mp3",
	"Second Helpings": "ost/14-Second-Helpings.mp3",
	"The Missing Mitten": "ost/15-The-Missing-Mitten.mp3",
	"Table by the Window": "ost/16-Table-by-the-Window.mp3",
	"Pocketful of Stamps": "ost/17-Pocketful-of-Stamps.mp3",
	"The Butter Dish": "ost/18-The-Butter-Dish.mp3",
	"Borrowed Skates": "ost/19-Borrowed-Skates.mp3",
	"Four O’Clock Local": "ost/20-Four-Oclock-Local.mp3",
	"Lamp in the Loft": "ost/21-Lamp-in-the-Loft.mp3",
	"Until the Kettle Sings": "ost/22-Until-the-Kettle-Sings.mp3"
}
## How the night's own music sounds in each moment (moment()): its loudness, and the tone in dB at 32, 100, 320, 1000, 3200 and 10000 Hz.
const TONES := {
	"": [1.0, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
	"asleep": [0.6, [0.0, 0.0, -1.0, -5.0, -12.0, -22.0]],   # soft, as if from the next room
	"busy": [1.15, [2.0, 3.0, 1.0, 0.0, 1.5, 2.5]],
	"storm": [0.9, [3.0, 4.0, 1.0, -3.0, -6.0, -9.0]],   # low and dark under the wind
}
## The songs that suit it: the calmest three, the liveliest four, and the darkest three.
const MOMENT_SONGS := {
	"asleep": ["Tucked In Upstairs", "Lamp in the Loft", "Until the Kettle Sings"],
	"busy": ["Soup for Six", "Table by the Window", "Second Helpings", "Whiskers in the Flour"],
	"storm": ["The Missing Mitten", "Cocoa Rings", "Maple Stack"],
}
const MOMENT_WAIT := 8.0   ## s a new moment lasts before the song changes for it ...
const SONG_LEAST := 40.0   ## ... and s the song before it gets
var _titles := RECORDS.keys()
var _menu_songs := []
var menu_track := -1   ## which of menu_songs() the menu is at
const BUSES := ["Music", "Ambience", "SFX", "Voice", "UI"]
const HEARTH := Vector3(0, 0.6, -2.6)   ## inn-local, where 1.0's fire distance is measured from
const POOL := 12
const REST := 6.0      ## s of quiet after a record
## The mini-games' held-action loops. The piping bag has its own gain below.
const HOLDS := {"ice": PADS + "loop_icing.wav", "pour": PADS + "loop_pour.wav", "roll": PADS + "loop_roll.wav", "reel": PADS + "loop_reel.wav",
	"heater": PADS + "loop_heater.wav", "street": PADS + "loop_street.wav", "sleet": PADS + "loop_sleet.wav",
	"sizzle": PADS + "loop_sizzle.wav", "grind": PADS + "loop_grind.wav", "stir": PADS + "loop_stir.wav", "butter": PADS + "loop_butter.wav",
	"sled": PADS + "loop_sled.wav", "toast": PADS + "loop_toast.wav", "cocoa": PADS + "loop_cocoa.wav", "coffee": PADS + "loop_coffee.wav",
	"claw": PADS + "loop_claw.wav", "carve": PADS + "loop_carve.wav"}
const HOLD_GAIN := 1.8   ## the pads' loops are levelled to sound right at a middling hold (about .55), not a full one

## Rewards recorded softly, turned up (Kevin, 2026-12-28: louder).
const REWARD_DB := {"perfect_hit": 12.0, "perfect_run": 12.0, "upgrade_fit": 12.0, "friend_bell": 20.0, "ledger_sign": 8.0, "sweep_clear": 5.0, "sparkle": 9.0,
	"till_ding": 4.0}
const STREAK := 5000   ## ms in which more money chimes a little higher each time

signal record_finished

const FOLEY := {
	"cold_breath": 4,
	"coat_swish": 3,
	"quilt": 3,
	"snow_pack": 3,
	"step_ice": 3,
	"ice_echo": 1,
	"key_ring": 1,
	"latch": 1,
	"hanger": 1,
	"belt": 1,
	"sleeve": 1,
	"needle": 1,
	"lp_flip": 3,
	"lp_take": 1,
	"lp_return": 1,
	"lp_cover": 2,
	"lp_insert": 1,
	"lp_spindle": 1,
	"lp_seat": 1,
	"lp_takeoff": 1,
	"lp_unlock": 1,
	"lp_park": 1,
	"lp_lever": 1,
	"lp_power": 1,
	"lp_brake": 1,
	"lp_lift": 1,
	"lp_end": 1,
	"strut": 1,
	"powder_slide": 1,
	"door_rush": 1,
	"pine_groan": 1,
	"window_air": 1,
	"snow_taps": 1,
	"window_rattle": 1,
	"bed_turn": 1,
	"throat": 1,
	"murmur": 1,
	"far_dog": 1,
	"church_bell": 1,
	"mattress": 1,
	"chair_drag": 1,
	"ember_hiss": 1,
	"cabin_settle": 1,
	"glass_hit": 1,
}
var _detail_in := 12.0
var _ice_in := 0.0
var index := {}                       ## name -> variants
var pads := {}                        ## the ones of them in PADS
var _cache := {}                      ## "name_i" -> AudioStream
var _last_pick := {}                  ## name -> the variant played last
var _foot := 1.0                      ## the keeper's left and right boots land a little differently
var _pool: Array[AudioStreamPlayer] = []
var _pool3: Array[AudioStreamPlayer3D] = []
var _music: AudioStreamPlayer
var _track := -1
var _record := false   ## the song is a record on the gramophone, not the night's own music
var _tuned := false    ## the song was picked on the car radio
var _tone: AudioEffectEQ6
var _loud := 1.0       ## TONES, eased
var _now := ""         ## the moment, and for how long it has been
var _now_t := 0.0
var _song_for := ""    ## the moment the song was picked in
var _swap := 1.0       ## the old song fades out to 0, the next comes in from there
var _quiet := 0.0      ## s until the night's music may start again
var _fire: AudioStreamPlayer3D
var _verb: Array[AudioEffectReverb] = []
var _amb_lp: AudioEffectLowPassFilter
var _shut := 0.0                      ## 0 outdoors or door open, 1 inside with the door shut (eased)
var _wind: AudioStreamPlayer
var _gust_t := 20.0
var _squall_was := 0.0
var _roofed := false   ## under a town building's ceiling (NpcPrints.under_ceiling), checked every _roof_t
var _roof_t := 0.0
var _beam_t := 30.0
var _owl_t := 40.0
var _call_t := 50.0
var _fire_vol := 0.0
var calm := 0.0        ## 0 to 1: the wind dies down while the night goes by (night_flow.gd)
var _wind_vol := 0.0
var _holds := {}                      ## name -> {p, vol, want, pitch}
var played := {}                      ## name -> count, for the checks
var last := ""
var hush := false                     ## guitar.gd: the record waits while you play
var _hush := 0.0
var busking := ""                     ## the song the old man in the bandstand plays near you (town_busker.gd)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	_room_buses()
	if Boot.is_curtain():   # only the buses: the splash's sound and the train's whistle play on them
		apply_volumes()
		set_process(false)
		return
	var f := FileAccess.open(BAKED + "index.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			index = d
	f = FileAccess.open(PADS + "index.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			pads = d
			index.merge(pads, true)
	index.merge(FOLEY)
	# Load every baked variant on worker threads now, so the first chop or knock does not hitch on a disk read.
	for name in index:
		for i in int(index[name]):
			var path := file(name, i)
			if ResourceLoader.exists(path):
				ResourceLoader.load_threaded_request(path)
	for k in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 4.0
		p3.max_distance = 40.0
		add_child(p3)
		_pool3.append(p3)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(_song_over)
	add_child(_music)
	_fire = AudioStreamPlayer3D.new()   # 1.0's distance gain stays in _process; the 3D player only pans it
	_fire.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_fire.panning_strength = 0.6
	var fp := _loop_player("res://assets/sfx/fireplace.mp3", "Ambience")
	_fire.stream = fp.stream
	_fire.bus = "Ambience"
	_fire.volume_db = -80.0
	fp.queue_free()
	add_child(_fire)
	_wind = _loop_player(PADS + "loop_wind.wav", "Ambience")
	for h in HOLDS:
		_holds[h] = {"p": _loop_player(HOLDS[h], "SFX"), "vol": 0.0, "want": 0.0, "pitch": 1.0}
	apply_volumes()


## Where variant `i` of a sound is.
func file(sound: String, i: int) -> String:
	if FOLEY.has(sound):
		return "res://assets/sfx/foley/%s_%d.wav" % [sound, i]
	return "%s%s_%d.wav" % [PADS if pads.has(sound) else BAKED, sound, i]


func _loop_player(path: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	p.stream = looped(path)
	add_child(p)
	return p


## The sound at `path`, set to go round; null if there is none.
static func looped(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var s = load(path)
	if s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(roundf(s.get_length() * s.mix_rate))   # in samples; the import is compressed, so not from data.size()
	return s


## Reverb on SFX and Voice, a low-pass on Ambience, and the Muffled bus (low-pass into SFX). Effects are added once.
func _room_buses() -> void:
	for b in ["SFX", "Voice"]:
		var i := AudioServer.get_bus_index(b)
		if AudioServer.get_bus_effect_count(i) == 0:
			var r := AudioEffectReverb.new()
			r.room_size = 0.22   # a small log room: short, warm, no echo
			r.damping = 0.75
			r.spread = 0.6
			r.hipass = 0.25
			r.dry = 1.0
			r.wet = 0.0
			AudioServer.add_bus_effect(i, r)
		_verb.append(AudioServer.get_bus_effect(i, 0) as AudioEffectReverb)
	var mu := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mu) == 0:
		AudioServer.add_bus_effect(mu, AudioEffectEQ6.new())
	_tone = AudioServer.get_bus_effect(mu, 0) as AudioEffectEQ6
	var a := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_effect_count(a) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(a, lp)
	_amb_lp = AudioServer.get_bus_effect(a, 0) as AudioEffectLowPassFilter
	if AudioServer.get_bus_index("Muffled") < 0:   # after SFX: a bus only sends to buses before it
		AudioServer.add_bus()
		var m := AudioServer.bus_count - 1
		AudioServer.set_bus_name(m, "Muffled")
		AudioServer.set_bus_send(m, "SFX")
		var lp2 := AudioEffectLowPassFilter.new()
		lp2.cutoff_hz = 700.0
		AudioServer.add_bus_effect(m, lp2)
		AudioServer.set_bus_volume_db(m, -4.0)


static func _db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


## 1.0 applyVolumes: a bus at slider 0 is muted outright. The music bus carries .55 as 1.0's music gain does.
func apply_volumes() -> void:
	var s: Dictionary = GameState.settings
	var vols := {"Music": float(s.get("music", 0.55)) * 0.55 * (1.0 - _hush) * _loud * _swap, "Ambience": float(s.get("amb", 0.8)),
		"UI": float(s.get("menu_vol", 0.85)) * float(s.get("sfx", 0.8)),
		"SFX": float(s.get("sfx", 0.8)), "Voice": float(s.get("sfx", 0.8))}
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_mute(i, vols[b] <= 0.001)
		AudioServer.set_bus_volume_db(i, _db(vols[b]))
	var master := float(s.get("master_vol", 1.0))
	AudioServer.set_bus_volume_db(0, _db(master * 0.9))   # Keep the original mix at 100%.
	AudioServer.set_bus_mute(0, master <= 0.001 or _silent_run())   # dev runs (-- --mute, --qa-*, --shots, --perf-*) make no noise


static func _silent_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a in ["--qa-voices", "--qa-cook"]:   # made to be heard
			continue
		if a == "--mute" or a.begins_with("--qa") or a.contains("shot") or a.begins_with("--perf"):
			return true
	return false


var _log := OS.get_environment("SFX_LOG") != ""   ## dev: print every sound as it plays


var _next_tick := 0
var _menu_frame := -1
var _next_breath := 0
var _streak := 0
var _streak_until := 0


## `play`, a moment from now.
func later(s: float, sound: String, vol := 1.0) -> void:
	get_tree().create_timer(s).timeout.connect(play.bind(sound, null, vol))


## `Sfx.play("chop")`, `Sfx.play("step_out", pos, 0.6)`. vol is a linear gain on top of the baked 1.0 level, pitch the
## +/- random pitch (1.0 varied a few sounds this way; the bake already has several variants each).
## `size` is the 3D player's unit size (how far the sound carries before it fades).
func play(sound: String, pos = null, vol := 1.0, pitch := 1.0, bus := "SFX", size := 4.0) -> void:
	if sound.begins_with("ui_"):
		bus = "UI"
		var now := Time.get_ticks_msec()
		if sound in ["ui_hover", "ui_dial"]:
			if now < _next_tick:
				return
			_next_tick = now + 90
			vol *= 3.2 if sound == "ui_hover" else 5.0   # recorded very soft; louder (Kevin, 2026-12-28)
		else:
			# A specific action (Back, tab, Resume) owns the click even in the pause menu.
			if sound == "ui_press" and _menu_frame == Engine.get_process_frames():
				return
			_menu_frame = Engine.get_process_frames()
			_next_tick = now + 145
			vol *= 1.8 if sound in ["ui_press", "ui_no", "ui_back"] else 3.2
	elif REWARD_DB.has(sound):
		vol *= db_to_linear(REWARD_DB[sound])
	elif sound in ["cool_spoon", "warm_sigh", "warm_hands"]:
		if Time.get_ticks_msec() < _next_breath:
			return
		_next_breath = Time.get_ticks_msec() + 2400
	played[sound] = int(played.get(sound, 0)) + 1
	last = sound
	Keys.feel(sound, pos)
	if _log:
		print("SFX %.1f %s vol %.2f bus %s" % [Time.get_ticks_msec() / 1000.0, sound, vol, bus])
	var n: int = int(index.get(sound, 0))
	if n == 0:
		return
	var pick := randi() % n
	if n > 1 and pick == int(_last_pick.get(sound, -1)):   # never the same variant twice running: a loop of one step stood out
		pick = (pick + 1 + randi() % (n - 1)) % n
	_last_pick[sound] = pick
	var key := "%s_%d" % [sound, pick]
	if not _cache.has(key):
		_cache[key] = load(file(sound, pick)) if ResourceLoader.exists(file(sound, pick)) else null
	if _cache[key] != null:
		_sound(_cache[key], pos, vol, pitch * (1.0 if sound == "shop_bell" else randf_range(0.97, 1.03)), bus, size)


## `sound` if it has been recorded, else the nearest one there is.
func either(sound: String, other: String) -> String:
	return sound if index.has(sound) else other


## Money came in: a handful of coins, or a shower of them, a step higher each time it keeps coming.
func earn(amount: int) -> void:
	var now := Time.get_ticks_msec()
	_streak = mini(_streak + 1, 3) if now < _streak_until else 0
	_streak_until = now + STREAK
	play("coins_big" if amount >= 10 else "coins_in", null, 1.0, pow(2.0, _streak / 6.0))


## One syllable of a person's voice (TalkType): `voice` is their file in VOICES, 26 syllables of SYLLABLE seconds, a to z.
func say(voice: String, letter: int, pos, vol: float, pitch: float) -> void:
	played["say"] = int(played.get("say", 0)) + 1
	var key := "%s %d" % [voice, letter]
	if not _cache.has(key):
		var all := load(VOICES + voice + ".wav") as AudioStreamWAV if ResourceLoader.exists(VOICES + voice + ".wav") else null
		if all:
			var st := AudioStreamWAV.new()
			st.format = AudioStreamWAV.FORMAT_16_BITS   # imported uncompressed, so that it can be cut here
			st.mix_rate = all.mix_rate
			var bytes := roundi(SYLLABLE * all.mix_rate) * 2
			st.data = all.data.slice(letter * bytes, (letter + 1) * bytes)
			_cache[key] = st
		else:
			_cache[key] = null
	if _cache[key] != null:
		_sound(_cache[key], pos, vol, pitch * randf_range(0.98, 1.02), "Voice", 2.5)


func _sound(st: AudioStream, pos, vol: float, pitch: float, bus: String, size: float) -> void:
	var p = null
	if pos is Vector3:
		for q in _pool3:
			if not q.playing:
				p = q
				break
		if p:
			p.global_position = pos
			p.unit_size = size
			if bus == "SFX" and _through_wall(pos):
				bus = "Muffled"
	else:
		for q in _pool:
			if not q.playing:
				p = q
				break
	if p == null:
		return
	p.stream = st
	p.bus = bus
	p.volume_db = _db(vol)
	p.pitch_scale = pitch
	p.play()


## 1.0 SFX.step: boots on the swept porch, the dock, snow or floorboards. `at` is a world position; `vol` carries
## the crouch and NPC volume scales. Someone else's foot plays from where it lands.
## Walking uses bake_walk_steps.py. Running has shorter impacts to fit the faster stride.
## Every step varies in pitch (±8%) and level (±15%), and the two boots differ a little, so a walk never loops.
## shortcut: no stereo pan.
func step(at: Vector3, soft := false, run := false, vol := 1.0, npc := false) -> void:
	for c in get_tree().get_nodes_in_group("player_car"):   # the keeper's own boots stay quiet while the wagon drives
		if c.driving and not npc and vol == 1.0:
			return
	var surface := underfoot(at)
	var kind := ("run_" if run else "step_") + surface
	if surface == "ice" and not npc and _ice_in <= 0.0:
		_ice_in = randf_range(24.0, 55.0)
		play("ice_echo", at + Vector3(4, 0, -5), 0.28, 1.0, "Ambience")
	_foot = -_foot
	var v := vol * (0.45 if soft else 1.0) * randf_range(0.85, 1.15) * (1.0 if _foot > 0 else 0.9)
	play(kind, at if npc or vol != 1.0 else null, v, randf_range(0.92, 1.08) * (1.0 if _foot > 0 else 0.97))
	if (surface == "dock" and randf() < 0.2) or (surface == "in" and not npc and vol == 1.0 and randf() < 0.08):
		play("creak_small")   # 1.0: the dock complains now and then, and so do the cabin's own boards under the keeper


## What a boot at `at` (world) is on: in, out (snow), deep, boards, dock, road, walk, ice or water. Steps, jumps and landings all ask this.
func underfoot(at: Vector3) -> String:
	if _late("crystal_mine").deep(at) or _late("tunnel_way").deep(at):
		return "walk"
	var inn := _inn()
	var q := inn.to_local(at) if inn else at
	if not _late("fire").outside_at(q.x, q.z):
		return "in"
	if _late("shallows").depth(at) > 0.03:
		return "water"
	var porch: Node3D = inn.get_node_or_null("PorchSnow") if inn else null
	if absf(q.x - _late("pond").DOCK_X) < 0.7 and q.z < _late("pond").DOCK0 + 0.3 and q.z > _late("pond").DOCK1 - 0.3:
		return "dock"
	var pond := _late("pond")
	if inn and absf(q.y) < 0.65 and ((Vector2(q.x, q.z) - pond.C) / Vector2(pond.RX, pond.RZ)).length_squared() < 1.0:
		return "ice"
	if q.x > -4.6 and q.x < 4.6 and q.z > 3.1 and q.z < 5.35:
		return _porch_kind(porch, at).trim_prefix("step_")
	var kind := _paved(at, "step_out")
	if kind == "step_out":
		var lake = _late("lake").inst
		if lake:
			var local: Vector3 = lake.get_parent().to_local(at)
			if absf(local.y - lake.Y) < 0.28:
				var shore: float = lake.shore(local)
				if shore > 0.0 and shore <= lake.SHELF:
					return "ice"
	if kind == "step_out" and porch and _porch_deep(porch, at):   # the same depth that slows the walk (Player._wade)
		return "deep"
	return kind.trim_prefix("step_")


## Mesh names (build_town.py, build_road.py) that are hard ground: a boot on them sounds like asphalt or stone, not snow.
const ROAD_MESH := ["Road", "Park", "Dash", "StallLine", "EdgeLine", "Manhole", "Drain"]
const WALK_MESH := ["Sidewalk", "Curb", "Square", "Round", "Bridge", "RiverRock", "Planter"]
const BOARD_MESH := ["Dock", "CB", "Gazebo", "PorchDeck", "BoatDock"]   ## wood underfoot: the docks, the covered bridge, the gazebo


## What the boot at `at` stands on outside the cabin: a short ray down finds the collider, and its mesh's name says
## whether that is the road, the sidewalk, or (anything else) snow.
func _paved(at: Vector3, kind: String) -> String:
	var w := get_viewport().world_3d if get_viewport() else null
	if w == null:
		return kind
	var hit := w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.4, ~_late("snow_trails").DRIFT_BLOCK))
	if hit.is_empty() or not hit.collider is Node:
		return kind
	if String((hit.collider as Node).get_parent().name).begins_with("VillageStones"):
		return "step_walk"
	if kind == "step_out" and (_late("snow_trails").is_deep(String((hit.collider as Node).name)) or _late("snow_trails").inst and (_late("snow_trails").inst.wade(String((hit.collider as Node).name), hit.position) > 0.5 or _late("snow_trails").inst.over(hit.position) > _late("snow_trails").SUNK)):   # the drifts the keeper wades through (Player._deep)
		return "step_deep"
	if _late("snow_trails").inst and _late("snow_trails").inst.is_snow(hit.position):   # whatever it lies on (a bank by the road, the drive's snow on the asphalt)
		return kind
	var n := String((hit.collider as Node).get_parent().name)
	if n.contains("terrain") or n.contains("berm") or n.contains("apron") or n == "Road_lane":   # snow too, just not in the ground map yet
		return kind
	if n.begins_with("LakeIce") or n.begins_with("RiverIce") or n.begins_with("Road_creekice"):
		return "step_ice"
	for k in ROAD_MESH:
		if n.begins_with(k):
			return "step_road"
	for k in WALK_MESH:
		if n.begins_with(k):
			return "step_walk"
	for k in BOARD_MESH:
		if n.begins_with(k):
			return "step_boards"
	if _late("npc_prints").under_ceiling(w, at + Vector3.UP * 0.3, [] as Array[RID], false):   # a shop, the diner, the sauna
		return "step_in"
	return kind


## The porch: boards where they are swept, snow (or deep snow) where it still lies.
static func _porch_kind(porch: Node3D, at: Vector3) -> String:
	if porch == null:
		return "step_boards"
	var p := porch.to_local(at)
	var lv: float = porch.lvl_at(p.x, p.z)
	return "step_deep" if lv > 0.25 else "step_out" if lv >= _late("npc_prints").MIN_SNOW else "step_boards"


static func _porch_deep(porch: Node3D, at: Vector3) -> bool:
	var p := porch.to_local(at)
	return porch.lvl_at(p.x, p.z) > 0.25


## Off the ground: the push of the boots on whatever they stood on.
func jump(at: Vector3) -> void:
	play("step_" + underfoot(at), null, 0.34)
	play("boot_push")


## Down again, both boots, on whatever they land on (Christian, 2026-12-24: it was snow everywhere outdoors).
func land(at: Vector3, speed := 3.3) -> void:
	# Give small drops less weight than a jump, and cap hard falls.
	var weight := smoothstep(2.0, 5.0, speed)
	play("land_" + underfoot(at), null, lerpf(0.58, 1.15, weight), lerpf(1.04, 0.92, weight))


func _inn() -> Node3D:
	return get_tree().current_scene.get_node_or_null("Inn") if get_tree().current_scene else null


## A sound on the other side of the cabin wall from the listener while the door is shut.
func _through_wall(at: Vector3) -> bool:
	var inn := _inn()
	var cam := get_viewport().get_camera_3d()
	if inn == null or cam == null or GameState.n.get("doorOpen", false):
		return false
	var a := inn.to_local(at)
	var b := inn.to_local(cam.global_position)
	return _late("fire").outside_at(a.x, a.z) != _late("fire").outside_at(b.x, b.z)


func outdoors() -> bool:
	return not _roofed and _outside()



func _outside() -> bool:
	var cam := get_viewport().get_camera_3d()
	var inn := _inn()
	if cam == null or inn == null:
		return false
	var q := inn.to_local(cam.global_position)
	return _late("fire").outside_at(q.x, q.z)


func record_path(title: String) -> String:
	return "res://assets/music/" + RECORDS[title]


## The menu's music: the whole soundtrack, shuffled once each launch, and never opening with the same song as the launch before.
func menu_songs() -> Array:
	if _menu_songs.is_empty():
		_menu_songs = RECORDS.keys()
		_menu_songs.shuffle()
		if _menu_songs[0] == GameState.settings.menu_song:
			_menu_songs.push_back(_menu_songs.pop_front())
		GameState.settings.menu_song = _menu_songs[0]
		GameState.save_settings()
	return _menu_songs


## Plays the menu's next song on `m`; after the last, the first again.
func next_menu_song(m: AudioStreamPlayer) -> void:
	menu_track = (menu_track + 1) % menu_songs().size()
	m.stream = load(record_path(menu_songs()[menu_track]))
	m.play()


## The gramophone (vinyl.gd) plays this one, once; then the night's own music comes back.
func play_record(title: String) -> void:
	_quiet = 0.0
	_play_track(_titles.find(title))
	_record = true


## Quiet for a moment: a record is being changed or came off.
func stop_music() -> void:
	_music.stop()
	_record = false
	_quiet = REST


## The night's own music waits its rest from now: called while a record is in your hands at the player.
func rest_music() -> void:
	_quiet = REST


func record_on() -> bool:
	return _record and _music.playing


## How far through its song the record is, 0..1.
func record_part() -> float:
	return clampf(_music.get_playback_position() / maxf(_music.stream.get_length(), 1.0), 0.0, 1.0) if record_on() else 0.0


func _song_over() -> void:
	if _record:
		record_finished.emit()
		stop_music()   # the needle lifts before the night goes on
	else:
		start_music()


func track_name() -> String:
	return _titles[_track] if _track >= 0 else ""


## The song you can hear now, or "": nothing plays, or the music is turned down to 0.
func now_playing() -> String:
	if busking != "":
		return busking
	return track_name() if _music.playing and float(GameState.settings.get("music", 0.55)) > 0.0 else ""


## The car radio switched off (car_trip.gd): the night's music stays quiet until a station is picked again.
var radio_off := false


## The car radio: -1 is off, otherwise play track i.
func radio(i: int) -> void:
	radio_off = i < 0
	if radio_off:
		_music.stop()
	else:
		_play_track(i)
		_tuned = true


## What the inn is like just now, for its own music: "storm" (a blizzard or a windy night), "asleep" (every guest is), "busy" (two or
## more up and about), or "". A record, the radio and the town have none.
func moment() -> String:
	var n: Dictionary = GameState.n
	if not n.get("live", false) or _record or _tuned or radio_off or _in_town():
		return ""
	if n.get("event", "") in ["blizzard", "wind"]:
		return "storm"
	if _outside():
		return ""
	var here := get_tree().get_nodes_in_group("guests").filter(func(x): return x.get("state") in ["sitting", "fed", "asleep"])
	var up := here.filter(func(x): return x.state != "asleep")
	if n.get("over", false) or (not here.is_empty() and up.is_empty()):
		return "asleep"
	return "busy" if up.size() >= 2 else ""


func _in_town() -> bool:
	var town := get_tree().get_first_node_in_group("music_town") as Node3D
	var cam := get_viewport().get_camera_3d()
	return town != null and town.is_visible_in_tree() and cam != null and cam.global_position.distance_to(town.global_position) < 180.0


## Eases the music's tone to the moment, and changes the song for one that lasts.
func _follow(dt: float) -> void:
	var m := moment()
	_now_t = _now_t + dt if m == _now else 0.0
	_now = m
	var k := 1.0 - exp(-dt / 2.0)
	_loud = lerpf(_loud, TONES[m][0], k)
	for i in 6:
		_tone.set_band_gain_db(i, lerpf(_tone.get_band_gain_db(i), TONES[m][1][i], k))
	var change: bool = _music.playing and not _record and not _tuned and m != "" and m != _song_for and _now_t > MOMENT_WAIT \
		and _music.get_playback_position() > SONG_LEAST and not (m in MOMENT_SONGS and track_name() in MOMENT_SONGS[m])
	_swap = move_toward(_swap, 0.0 if change else 1.0, dt / 4.0)
	if change and _swap <= 0.0:
		_music.stop()
		start_music()


## Choose only between songs. Crossing the threshold or stirring a pot never cuts off a song, and nothing cuts off a record.
func _score_pool() -> Array:
	var n: Dictionary = GameState.n
	var hour := NightClock.sky_hour()
	var cam := get_viewport().get_camera_3d()
	if _in_town():
		return ["Mittens on Main Street", "Red Sled", "Save Me a Seat"]
	var m := moment()
	if m != "":
		return MOMENT_SONGS[m].duplicate()   # start_music takes the last song out
	if n.get("over", false) or hour >= 26.0:
		return ["Tucked In Upstairs", "Last Ember"]
	if _outside():
		return ["Paws in the Snow", "Red Sled"] if hour < 17.0 else ["Paws in the Snow", "Last Ember"]
	if n.get("pot", "") == "cooking" or n.get("pot2", {}).get("state", "") == "cooking":
		return ["Soup for Six", "Maple Stack"]
	if cam:
		for cat in get_tree().get_nodes_in_group("cat"):
			if cat is Node3D and cat.is_visible_in_tree() and cam.global_position.distance_to(cat.global_position) < 3.0:
				return ["Biscuit on Tiptoe", "Paws in the Snow", "Cocoa Rings"]
	if hour < 10.0:
		return ["Maple Stack", "Cocoa Rings"]
	if hour < 17.0:
		return ["Biscuit on Tiptoe", "Cocoa Rings", "One More by the Fire"]
	return ["Soup for Six", "Save Me a Seat", "One More by the Fire", "Last Ember"]


func start_music() -> void:
	if _music.playing or radio_off or _quiet > 0.0 or not GameState.n.get("live", false):
		return
	_tuned = false
	_song_for = moment()
	var choices := _score_pool()
	choices.erase(track_name())
	_play_track(_titles.find(choices.pick_random()))


func _play_track(i: int) -> void:
	_record = false
	_tuned = false
	_track = posmod(i, _titles.size())
	var path := record_path(track_name())
	if not ResourceLoader.exists(path):
		return
	_music.stream = load(path)
	_music.volume_db = linear_to_db(1.1)   # 1.0's fileGain
	_music.play()


## A sound that lasts as long as you do something (stirring, pouring, reeling): call it every frame with how hard (`vol`,
## 0..1) and how high; it eases in and out and bends smoothly, and fades by itself once the calls stop.
func hold(sound: String, vol: float, pitch := 1.0) -> void:
	var h: Dictionary = _holds[sound]
	if vol > 0.01 and h.want <= 0.01 and h.vol <= 0.01:
		played["hold_" + sound] = int(played.get("hold_" + sound, 0)) + 1
		h.p.pitch_scale = pitch   # starts where your hand is, not where it last left off
	h.want = clampf(vol, 0.0, 1.0)
	h.pitch = pitch


## The same for something that goes on at a place (a fire, a fryer, a pot): call it every frame while it does. `loop_<sound>` in PADS;
## one of each kind sounds at a time. `size` as in `play`; `bus` for one that is weather, not a thing in the room.
func bed(sound: String, at: Vector3, vol := 1.0, size := 2.0, bus := "") -> void:
	var k := "bed_" + sound
	if not _holds.has(k):
		var p := AudioStreamPlayer3D.new()
		p.stream = looped(PADS + "loop_%s.wav" % sound)
		p.max_distance = 40.0
		add_child(p)
		_holds[k] = {"p": p, "vol": 0.0, "want": 0.0, "pitch": 1.0}
	var q: AudioStreamPlayer3D = _holds[k].p
	q.global_position = at
	q.unit_size = size
	q.bus = bus if bus != "" else "Muffled" if _through_wall(at) else "SFX"
	hold(k, vol)


## `play` by one of several people: `sound` with their voice's _f or _m.
func person(sound: String, who: Dictionary, at: Vector3, vol := 1.0) -> void:
	play(sound + ("_m" if _late("talk_type").voice(String(who.get("name", "")), who).sex == "m" else "_f"), at, vol, 1.0, "Voice", 2.5)


func _update_holds(dt: float) -> void:
	for k in _holds:
		var h: Dictionary = _holds[k]
		h.vol = lerpf(h.vol, h.want, 1.0 - exp(-dt / (0.05 if h.want > h.vol else 0.09)))
		if h.vol < 0.002:
			h.vol = 0.0
		h.p.pitch_scale = lerpf(h.p.pitch_scale, h.pitch, 1.0 - exp(-dt / 0.08))
		_set_loop(h.p, h.vol * (HOLD_GAIN if k != "ice" else 1.0))
		h.want = 0.0   # until the next call


## Another script, by name at run time. Naming its class here would load it, and with it every script and model in the game, before
## the splash's first sound (boot.gd): this file and game_state.gd are autoloads.
static func _late(script: String) -> GDScript:
	return load("res://scripts/%s.gd" % script)


## Space out incidental sounds. Choose only from sources near the listener.
func _details(dt: float, out: bool, storm: float, fire: float, eye: Vector3, inn: Node3D) -> void:
	_ice_in -= dt
	_detail_in -= dt
	if _detail_in > 0.0 or GameState.ui_open or _roofed:
		return
	_detail_in = randf_range(15.0, 36.0)
	var choices := []
	var hour := NightClock.sky_hour()
	if out:
		choices.append("pine_groan")
		if hour >= 20.0 and hour < 29.0:
			choices.append("far_dog")
		if storm < 0.55:
			choices.append("church_bell")
		var nearby := 0
		for person in get_tree().get_nodes_in_group("townfolk"):
			if person.is_visible_in_tree() and eye.distance_squared_to(person.global_position) < 625.0:
				nearby += 1
				if nearby >= 2:
					choices.append("murmur")
					break
	else:
		choices.append("cabin_settle")
		if fire > 0.06:
			choices.append("ember_hiss")
		if storm > 0.45:
			choices.append_array(["window_air", "snow_taps", "window_rattle"])
	if storm > 0.55 and eye.distance_to(inn.global_position) < 14.0:
		choices.append("powder_slide")
	var cue: String = choices.pick_random()
	var pos = null
	if cue == "ember_hiss":
		pos = inn.to_global(HEARTH)
	elif cue == "powder_slide":
		pos = inn.to_global(Vector3(2, 4, 2))
	elif not out:
		pos = inn.to_global(Vector3(3.6 if randf() < 0.5 else -3.6, 1.7, 0))
	play(cue, pos, 0.16 if out else 0.22, randf_range(0.94, 1.05), "Ambience", 5.0)


func _process(dt: float) -> void:
	_hush = move_toward(_hush, 1.0 if hush else 0.0, dt * 0.8)
	_follow(dt)
	apply_volumes()
	_update_holds(dt)
	var n: Dictionary = GameState.n
	if not n.get("live", false):
		return
	_quiet = maxf(0.0, _quiet - dt)
	start_music()
	var out := _outside()
	_roof_t -= dt
	if _roof_t <= 0.0:   # in a town shop, the post office or the diner: the wind is outside the walls
		_roof_t = 0.2
		var cam := get_viewport().get_camera_3d()
		_roofed = out and cam != null and _late("npc_prints").under_ceiling(cam.get_world_3d(), cam.global_position, [] as Array[RID], false)   # the cabin keeps its own door test
	if _roofed:
		out = false
	var open: bool = out or (n.get("doorOpen", false) and not _roofed)
	_shut = lerpf(_shut, 0.0 if open else 1.0, 1.0 - exp(-dt / 0.25))
	_amb_lp.cutoff_hz = lerpf(20000.0, 900.0, pow(_shut, 0.5))   # the door swinging open sweeps the wind in
	for r in _verb:
		r.wet = lerpf(0.02, 0.14, _shut if not out else 0.0)
	var s: float = _late("fire").storm()
	var ev: String = n.get("event", "")
	# the wind bed: 1.0's windGain target
	var wt := (0.08 + s * 0.2) * (1.5 if open else 0.5) * (1.35 + 0.9 * SkyLook.squall if ev == "blizzard" else 1.35 if ev == "wind" else (0.55 if ev == "fog" else (0.7 if ev == "clear" else 1.0))) * (1.0 - calm)
	_wind_vol = lerpf(_wind_vol, wt, 1.0 - exp(-dt / 0.4))
	# the fire bed: fire * 1/(1 + distance * .45), muffled to .3 outdoors
	var fv := 0.0
	var inn := _inn()
	var cam := get_viewport().get_camera_3d()
	if inn and cam:
		_fire.global_position = inn.to_global(HEARTH)
		var q := inn.to_local(cam.global_position)
		fv = float(n.get("fire", 0)) / 100.0 * (1.0 / (1.0 + Vector2(q.x, q.z + 2.6).length() * 0.45)) * (0.3 if out else 1.0)
		_details(dt, out, s, fv, cam.global_position, inn)
	_fire_vol = lerpf(_fire_vol, clampf(fv * 1.6, 0.0, 1.2), 1.0 - exp(-dt / 0.3))
	_set_loop(_wind, _wind_vol)
	_set_loop(_fire, _fire_vol)
	if ev == "outage" and not out and not _roofed and s < 0.9:   # freezing rain on the windows, the night the power goes
		hold("sleet", 0.55)
	if GameState.ui_open:
		return
	# now and then: a gust, a beam settling, an owl (1.0 ambientEvents)
	_gust_t -= dt * (0.6 + s * 1.4 + (1.0 if ev == "wind" else 0.0))
	if ev == "blizzard":   # with each squall, not by the clock
		_gust_t = 0.0 if SkyLook.squall > 0.25 and _squall_was <= 0.25 else 1.0
		_squall_was = SkyLook.squall
	if _gust_t <= 0.0:
		_gust_t = 25.0 + randf() * 35.0
		play("gust_out" if open else "gust_in", null, 1.3 if ev == "blizzard" else 0.7 + s * 0.6, 1.0, "Ambience")
		get_tree().call_group("cat", "gust")   # Biscuit hears it
	_beam_t -= dt * (0.0 if out else 1.0 + (0.8 if float(n.get("cabin", 100)) < 40.0 else 0.0) + s * 0.5)
	if _beam_t <= 0.0:
		_beam_t = 35.0 + randf() * 50.0
		play("beam")
	var h := NightClock.sky_hour()
	_owl_t -= dt * (0.0 if (s > 0.7 or h < 19.5) else (1.0 if h < 26.0 else (0.4 if h < 28.5 else 0.0)))
	if _owl_t <= 0.0:
		_owl_t = 50.0 + randf() * 60.0
		play("owl_near" if open else "owl_far", null, 1.0, 1.0, "Ambience")
	_call_t -= dt   # far off: an owl, now and then a wolf, only in the small hours
	if _call_t <= 0.0:
		_call_t = 50.0 + randf() * 110.0
		if s < 0.85 and h > 19.5 and h < 29.5:
			var wolves := h > 25.0 and h < 29.0
			play("wolf" if (wolves and randf() < 0.6) else "owl_hoot", null, 1.6 if out else 0.6, 1.0, "Ambience")
	if n.get("kettle", "") == "ready":
		n["whistleT"] = float(n.get("whistleT", 0.0)) - dt
		if n.whistleT <= 0.0:
			n["whistleT"] = 6.0
			play("whistle", inn.to_global(Vector3(-1.02, 0.4, -2.18)) if inn else null, 1.0, 1.0, "SFX", 8.0)   # from the kettle on the hob


## Leaving the game for the title: stop the game's music, wind, fire and any sound still ringing, and stop the night's
## ambience (sky.gd sets live again when a scene with sky comes up). Without this the title's music played over them.
func silence() -> void:
	_detail_in = 12.0
	_ice_in = 0.0
	GameState.n["live"] = false
	_music.stop()
	_fire_vol = 0.0
	_wind_vol = 0.0
	for p in [_wind, _fire] + _pool + _pool3:
		p.stop()
	for h in _holds.values():
		h.vol = 0.0
		h.want = 0.0
		h.p.stop()


func _set_loop(p, v: float) -> void:
	p.volume_db = _db(v)
	if v > 0.001 and not p.playing and p.stream:
		p.play(randf() * 3.0)
	elif v <= 0.001 and p.playing and p.volume_db <= -79.0:
		p.stop()
