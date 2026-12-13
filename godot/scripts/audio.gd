extends Node
## Autoload `Sfx`: the audio pass (port PR 22), 1.0's "Audio" section.
## Buses Master, Music, Ambience, SFX, Voice (volumes from `GameState.settings`, 0 is silent), the night's music tracks,
## the fireplace and wind beds, the ambient gusts, beams and owls, the wall clock's strike, and every 1.0 `SFX.*` sound,
## baked by tools/bake_sfx.mjs to assets/sfx/baked/ (index.json lists the variants of each name).
## Other scripts call `Sfx.play("chop")` or `Sfx.play("step_out", pos)` (a Vector3 plays it from that spot) and nothing else.
## Gains are 1.0's numbers: music bus = slider * .55, tracks +1.1x, fire loop clamp(fireVol * 1.6, 0, 1.2), wind as in the
## frame loop. Silent under the dummy audio driver; nothing here fails when a file is missing.
## shortcuts: 1.0's generated songs are not ported (the three mp3 tracks play in turn and loop); the draft whistle bed,
## the hiss and the room tone are left out; no master compressor.
## 2.0 room sound: the SFX and Voice buses carry a small-room reverb that is wet only indoors; the Ambience bus (wind, gusts,
## owls) is low-passed while the keeper is inside with the door shut; a positioned sound on the other side of the cabin wall
## plays on the Muffled bus (low-passed, then into SFX). The fire bed plays from the hearth so it pans as you turn.

const BAKED := "res://assets/sfx/baked/"
const TRACKS := ["cozy-winter", "lofi-winter", "winter-morning"]
const BUSES := ["Music", "Ambience", "SFX", "Voice"]
const HEARTH := Vector3(0, 0.6, -2.6)   ## inn-local, where 1.0's fire distance is measured from
const POOL := 12

var index := {}                       ## name -> variants
var _cache := {}                      ## "name_i" -> AudioStream
var _last_pick := {}                  ## name -> the variant played last
var _foot := 1.0                      ## the keeper's left and right boots land a little differently
var _pool: Array[AudioStreamPlayer] = []
var _pool3: Array[AudioStreamPlayer3D] = []
var _music: AudioStreamPlayer
var _track := -1
var _fire: AudioStreamPlayer3D
var _verb: Array[AudioEffectReverb] = []
var _amb_lp: AudioEffectLowPassFilter
var _shut := 0.0                      ## 0 outdoors or door open, 1 inside with the door shut (eased)
var _wind: AudioStreamPlayer
var _gust_t := 20.0
var _roofed := false   ## under a town building's ceiling (NpcPrints.under_ceiling), checked every _roof_t
var _roof_t := 0.0
var _beam_t := 30.0
var _owl_t := 40.0
var _call_t := 50.0
var _fire_vol := 0.0
var _wind_vol := 0.0
var played := {}                      ## name -> count, for the checks
var last := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(0, linear_to_db(0.9))   # 1.0's master gain
	_room_buses()
	var f := FileAccess.open(BAKED + "index.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			index = d
	# Load every baked variant on worker threads now, so the first chop or knock does not hitch on a disk read.
	for name in index:
		for i in int(index[name]):
			var path := "%s%s_%d.wav" % [BAKED, name, i]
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
	_music.finished.connect(func(): _play_track(_track + 1))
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
	_wind = _loop_player(BAKED + "wind_loop.wav", "Ambience")
	apply_volumes()


func _loop_player(path: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamMP3:
			s.loop = true
		elif s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = s.data.size() / 2
		p.stream = s
	add_child(p)
	return p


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
	var vols := {"Music": float(s.get("music", 0.55)) * 0.55, "Ambience": float(s.get("amb", 0.8)),
		"SFX": float(s.get("sfx", 0.8)), "Voice": float(s.get("sfx", 0.8))}
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_mute(i, vols[b] <= 0.001)
		AudioServer.set_bus_volume_db(i, _db(vols[b]))
	AudioServer.set_bus_mute(0, _silent_run())   # dev runs (-- --mute, --qa-*, --shots, --perf-*) make no noise


static func _silent_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--mute" or a.begins_with("--qa") or a.contains("shot") or a.begins_with("--perf"):
			return true
	return false


var _log := OS.get_environment("SFX_LOG") != ""   ## dev: print every sound as it plays


## 1.0 comboNote(n, perfect) and jackpotSound, baked by tools/bake_sfx.mjs; every minigame rings them.
func combo(n: int, perfect := false) -> void:
	play(("combop" if perfect else "combo") + str(clampi(n, 0, 14)))


func jackpot() -> void:
	play("jackpot")


## `Sfx.play("chop")`, `Sfx.play("step_out", pos, 0.6)`. vol is a linear gain on top of the baked 1.0 level, pitch the
## +/- random pitch (1.0 varied a few sounds this way; the bake already has several variants each).
## `size` is the 3D player's unit size (how far the sound carries before it fades).
func play(sound: String, pos = null, vol := 1.0, pitch := 1.0, bus := "SFX", size := 4.0) -> void:
	played[sound] = int(played.get(sound, 0)) + 1
	last = sound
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
		_cache[key] = load(BAKED + key + ".wav") if ResourceLoader.exists(BAKED + key + ".wav") else null
	var st = _cache[key]
	if st == null:
		return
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
	p.pitch_scale = pitch * (1.0 if _tuned(sound) else randf_range(0.97, 1.03))
	p.play()


## The music-box notes stay in tune: a random detune on each made a run of them sound sour.
static func _tuned(sound: String) -> bool:
	return sound.begins_with("combo") or sound.begins_with("quarter") or sound == "jackpot" or sound == "ding"


## 1.0 SFX.step: boots on the swept porch, the dock, snow or floorboards. `at` is a world position; `vol` carries
## 1.0's crouch (.45), run (1.2) and NPC scale. Someone else's foot plays from where it lands.
## Every surface is Christian's recordings (tools/bake_surface_steps.py), picked by `_paved`; deep porch/path snow and the
## deep drifts wade (`step_deep`).
## Every step varies in pitch (±8%) and level (±15%), and the two boots differ a little, so a walk never loops.
## shortcut: no stereo pan.
func step(at: Vector3, soft := false, run := false, vol := 1.0, npc := false) -> void:
	for c in get_tree().get_nodes_in_group("player_car"):   # the keeper's own boots stay quiet while the wagon drives
		if c.driving and not npc and vol == 1.0:
			return
	var inn := _inn()
	var q := inn.to_local(at) if inn else at
	var out := Fire.outside_at(q.x, q.z)
	var kind := "step_in"
	if out:
		kind = "step_out"
		if absf(q.x - Pond.DOCK_X) < 0.7 and q.z < Pond.DOCK0 + 0.3 and q.z > Pond.DOCK1 - 0.3:
			kind = "step_dock"
		elif q.x > -4.6 and q.x < 4.6 and q.z > 3.1 and q.z < 5.35:
			kind = "step_boards"
		else:
			kind = _paved(at, kind)
			var porch: Node3D = inn.get_node_or_null("PorchSnow") if inn else null
			if kind == "step_out" and porch and _porch_deep(porch, at):   # the same depth that slows the walk (Player._wade)
				kind = "step_deep"
	else:
		kind = _paved(at, kind)   # the cabin's rug, else its boards
	_foot = -_foot
	var v := vol * (0.45 if soft else 1.0) * (1.2 if run else 1.0) * randf_range(0.85, 1.15) * (1.0 if _foot > 0 else 0.9)
	play(kind, at if npc or vol != 1.0 else null, v, randf_range(0.92, 1.08) * (1.0 if _foot > 0 else 0.97))
	if (kind == "step_dock" and randf() < 0.2) or (kind == "step_in" and not npc and vol == 1.0 and randf() < 0.08):
		play("creak_small")   # 1.0: the dock complains now and then, and so do the cabin's own boards under the keeper


## Mesh names (build_town.py, build_road.py) that are hard ground: a boot on them sounds like asphalt or stone, not snow.
const ROAD_MESH := ["Road", "Park", "Dash", "StallLine", "EdgeLine", "Manhole", "Drain"]
const WALK_MESH := ["Sidewalk", "Curb", "Square", "Round", "Bridge", "LakeIce", "RiverIce", "Planter"]
const BOARD_MESH := ["Dock", "CB", "Gazebo", "PorchDeck", "BoatDock"]   ## wood underfoot: the docks, the covered bridge, the gazebo
## Material names (first match wins) for floors the mesh name does not tell apart: the shops are a few meshes with many
## materials, so the ray's face picks the surface (face_index, project setting jolt_physics_3d/queries/enable_ray_cast_face_index).
const FLOOR_MAT := [["Rug", "step_carpet"], ["Carpet", "step_carpet"], ["Tile", "step_tile"], ["Lino", "step_tile"],
	["DinerFloor", "step_tile"], ["Mat", "step_carpet"], ["Asphalt", "step_road"], ["Sidewalk", "step_walk"], ["Curb", "step_walk"],
	["Flagstone", "step_walk"], ["Stone", "step_walk"], ["Ice", "step_walk"], ["Floor", "step_in"], ["Wood", "step_in"],
	["Plank", "step_in"], ["Board", "step_in"], ["Deck", "step_in"], ["Oak", "step_in"], ["Timber", "step_in"]]


## What the boot at `at` stands on: a short ray down finds the collider. Snow is snow (the mountain road's berms and
## hillside are "Road_" meshes too); else the mesh's name says road, sidewalk or boards, else the hit face's material
## or mesh name (FLOOR_MAT) says rug, tile, stone or wood; anything else keeps `kind` (snow outside, the cabin's boards inside).
func _paved(at: Vector3, kind: String) -> String:
	var w := get_viewport().world_3d if get_viewport() else null
	if w == null:
		return kind
	var hit := w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.4))
	if hit.is_empty() or not hit.collider is Node:
		return kind
	var mesh := (hit.collider as Node).get_parent() as MeshInstance3D
	var mat := _face_material(hit, mesh)
	if not mat.contains("Snow"):
		var n := String(mesh.name) if mesh else ""
		for k in ROAD_MESH:
			if n.begins_with(k):
				return "step_road"
		for k in WALK_MESH:
			if n.begins_with(k):
				return "step_walk"
		for k in BOARD_MESH:
			if n.begins_with(k):
				return "step_boards"
		var what := mat + " " + n   # the cabin's pieces (glTF JSON) have the rug's name on the mesh
		for pair in FLOOR_MAT:
			if what.contains(pair[0]):
				return pair[1]
	if kind == "step_out" and SnowTrails.is_deep(String((hit.collider as Node).name)):   # the drifts the keeper wades through (Player._deep)
		return "step_deep"
	return kind


## The material name of the face the ray hit: its trimesh's face_index counts the mesh's surfaces' triangles in order
## (Mesh.create_trimesh_shape). A box or hull collider has no faces to count: its mesh's first material.
static func _face_material(hit: Dictionary, mi: MeshInstance3D) -> String:
	if mi == null or mi.mesh == null:
		return ""
	var s := 0
	var f := int(hit.get("face_index", -1))
	var am := mi.mesh as ArrayMesh
	var co := hit.collider as CollisionObject3D
	if f >= 0 and am and co.shape_owner_get_shape(co.shape_find_owner(int(hit.shape)), 0) is ConcavePolygonShape3D:
		for i in am.get_surface_count():
			var ix := am.surface_get_array_index_len(i)
			f -= (ix if ix > 0 else am.surface_get_array_len(i)) / 3
			if f < 0:
				s = i
				break
	var m := mi.get_active_material(s)
	return String(m.resource_name) if m else ""


static func _porch_deep(porch: Node3D, at: Vector3) -> bool:
	var p := porch.to_local(at)
	return porch.lvl_at(p.x, p.z) > 0.25


func land(at: Vector3) -> void:
	var inn := _inn()
	var q := inn.to_local(at) if inn else at
	play("land_out" if Fire.outside_at(q.x, q.z) else "land_in")


func voice(base := 440.0) -> void:   ## 1.0 SFX.voice(base): a talking blip on the Voice bus at the speaker's pitch
	play("blip", null, 1.0, clampf(base / 440.0 * randf_range(0.82, 1.18), 0.4, 2.5), "Voice")


## The wall clock: 1.0 clockStrike, a G note and its octave, once a second and a bit, `count` times.
## Not heard in 2.0 (Christian, 2026-12-05): the bare sine G, repeated every hour and every ~40 s through the fast
## afternoon, read as a lone creepy note. `GameState.hour_struck` still fires for everything else that listens.
func clock_strike(count: int) -> void:
	var v := (0.25 if _outside() else 1.0)
	for i in count:
		get_tree().create_timer(i * 1.1).timeout.connect(func(): play("strike", null, v))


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
	return Fire.outside_at(a.x, a.z) != Fire.outside_at(b.x, b.z)


func _outside() -> bool:
	var cam := get_viewport().get_camera_3d()
	var inn := _inn()
	if cam == null or inn == null:
		return false
	var q := inn.to_local(cam.global_position)
	return Fire.outside_at(q.x, q.z)


## 1.0 nextRecordName/nextRecord: E on the record player puts on the next track, saying which.
## shortcut: cycles the three mp3 tracks only; 1.0 also has three generated songs between them, not ported to 2.0.
const TRACK_NAMES := ["Cozy winter", "Lofi winter", "Winter morning"]


func next_record_name() -> String:
	return TRACK_NAMES[posmod(_track + 1, TRACKS.size())]


func next_record() -> String:
	_play_track(_track + 1)
	return TRACK_NAMES[_track]


func track_name() -> String:
	return TRACK_NAMES[_track] if _track >= 0 else ""


## The car radio switched off (car_trip.gd): the night's music stays quiet until a station is picked again.
var radio_off := false


## The car radio: -1 is off, otherwise play track i.
func radio(i: int) -> void:
	radio_off = i < 0
	if radio_off:
		_music.stop()
	else:
		_play_track(i)


func start_music() -> void:
	if not _music.playing and not radio_off:
		_play_track(randi() % TRACKS.size())


func _play_track(i: int) -> void:
	_track = posmod(i, TRACKS.size())
	var path := "res://assets/music/%s.mp3" % TRACKS[_track]
	if not ResourceLoader.exists(path):
		return
	_music.stream = load(path)
	_music.volume_db = linear_to_db(1.1)   # 1.0's fileGain
	_music.play()


func _process(dt: float) -> void:
	apply_volumes()
	var n: Dictionary = GameState.n
	if not n.get("live", false):
		return
	start_music()
	var out := _outside()
	_roof_t -= dt
	if _roof_t <= 0.0:   # in a town shop, the post office or the diner: the wind is outside the walls
		_roof_t = 0.2
		var cam := get_viewport().get_camera_3d()
		_roofed = out and cam != null and NpcPrints.under_ceiling(cam.get_world_3d(), cam.global_position, [], false)   # the cabin keeps its own door test
	if _roofed:
		out = false
	var open: bool = out or (n.get("doorOpen", false) and not _roofed)
	_shut = lerpf(_shut, 0.0 if open else 1.0, 1.0 - exp(-dt / 0.25))
	_amb_lp.cutoff_hz = lerpf(20000.0, 900.0, pow(_shut, 0.5))   # the door swinging open sweeps the wind in
	for r in _verb:
		r.wet = lerpf(0.02, 0.14, _shut if not out else 0.0)
	var s := Fire.storm()
	var ev: String = n.get("event", "")
	# the wind bed: 1.0's windGain target
	var wt := (0.08 + s * 0.2) * (1.5 if open else 0.5) * (1.35 if ev == "wind" else (0.55 if ev == "fog" else (0.7 if ev == "clear" else 1.0)))
	_wind_vol = lerpf(_wind_vol, wt, 1.0 - exp(-dt / 0.4))
	# the fire bed: fire * 1/(1 + distance * .45), muffled to .3 outdoors
	var fv := 0.0
	var inn := _inn()
	var cam := get_viewport().get_camera_3d()
	if inn and cam:
		_fire.global_position = inn.to_global(HEARTH)
		var q := inn.to_local(cam.global_position)
		fv = float(n.get("fire", 0)) / 100.0 * (1.0 / (1.0 + Vector2(q.x, q.z + 2.6).length() * 0.45)) * (0.3 if out else 1.0)
	_fire_vol = lerpf(_fire_vol, clampf(fv * 1.6, 0.0, 1.2), 1.0 - exp(-dt / 0.3))
	_set_loop(_wind, _wind_vol)
	_set_loop(_fire, _fire_vol)
	if GameState.ui_open:
		return
	# now and then: a gust, a beam settling, an owl (1.0 ambientEvents)
	_gust_t -= dt * (0.6 + s * 1.4 + (1.0 if ev == "wind" else 0.0))
	if _gust_t <= 0.0:
		_gust_t = 25.0 + randf() * 35.0
		play("gust_out" if open else "gust_in", null, 0.7 + s * 0.6, 1.0, "Ambience")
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
	GameState.n["live"] = false
	_music.stop()
	_fire_vol = 0.0
	_wind_vol = 0.0
	for p in [_wind, _fire] + _pool + _pool3:
		p.stop()


func _set_loop(p, v: float) -> void:
	p.volume_db = _db(v)
	if v > 0.001 and not p.playing and p.stream:
		p.play(randf() * 3.0)
	elif v <= 0.001 and p.playing and p.volume_db <= -79.0:
		p.stop()
