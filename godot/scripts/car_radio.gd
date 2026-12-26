class_name CarRadio
extends AudioStreamPlayer
## The car radio (car_trip.gd: R next station, Shift+R back). Each station is always on the air: its playlist loops on
## the real clock, so tuning in lands wherever the song is right now, often mid-song, as on a real radio, and coming
## back later finds it further on. Changing station crackles with static and shows the station's name at the top of
## the screen for a moment. The radio only sounds while you drive; getting out turns the night's music back on.
## Each station mixes three new 1990s instrumentals with Christian's tracks or the inn's winter music.
## The tape deck (Kevin's pick, 2026-12-13): once the keeper buys the winter mixtape at the record shop (`g.gifts.tapes`),
## the dial has one more stop after the stations: the cassette in the under-dash deck (car_cabin.py `Cassette`, its amber
## PLAY lamp `TapeLamp`). Unlike a station it plays from where you stopped it (`g.tapePos`), side to side, with a little
## wow and flutter.

const STATIONS := [
	{"name": "HEARTH FM", "dial": "104.9", "genre": "Cozy", "tracks": [
		"res://assets/music/radio/cozy_1.mp3", "res://assets/music/cozy-winter.mp3",
		"res://assets/music/radio/cozy_2.mp3", "res://assets/music/lofi-winter.mp3",
		"res://assets/music/radio/cozy_3.mp3", "res://assets/music/winter-morning.mp3"]},
	{"name": "POWDER 101", "dial": "101.3", "genre": "Pop", "tracks": [
		"res://assets/music/radio/pop_4.mp3", "res://assets/music/radio/pop_1.mp3",
		"res://assets/music/radio/pop_5.mp3", "res://assets/music/radio/pop_2.mp3",
		"res://assets/music/radio/pop_6.mp3", "res://assets/music/radio/pop_3.mp3"]},
	{"name": "BLACK ICE", "dial": "94.7", "genre": "Hip-Hop", "tracks": [
		"res://assets/music/radio/hiphop_4.mp3", "res://assets/music/radio/hiphop_1.mp3",
		"res://assets/music/radio/hiphop_5.mp3", "res://assets/music/radio/hiphop_2.mp3",
		"res://assets/music/radio/hiphop_6.mp3", "res://assets/music/radio/hiphop_3.mp3"]},
	{"name": "AVALANCHE", "dial": "88.1", "genre": "Rock", "tracks": [
		"res://assets/music/radio/rock_3.mp3", "res://assets/music/radio/rock_1.mp3",
		"res://assets/music/radio/rock_4.mp3", "res://assets/music/radio/rock_2.mp3",
		"res://assets/music/radio/rock_5.mp3"]},
	{"name": "PINE HOLLER", "dial": "97.5", "genre": "Country", "tracks": [
		"res://assets/music/radio/country_4.mp3", "res://assets/music/radio/country_1.mp3",
		"res://assets/music/radio/country_5.mp3", "res://assets/music/radio/country_2.mp3",
		"res://assets/music/radio/country_6.mp3", "res://assets/music/radio/country_3.mp3"]},
	{"name": "BLUE SPRUCE", "dial": "91.9", "genre": "Jazz", "tracks": [   # the taxi's (taxi.gd): the soundtrack's swung tunes
		"res://assets/music/ost/07-Cocoa-Rings.mp3", "res://assets/music/ost/20-Four-Oclock-Local.mp3",
		"res://assets/music/ost/10-Maple-Stack.mp3", "res://assets/music/ost/01-One-More-by-the-Fire.mp3",
		"res://assets/music/ost/13-Whiskers-in-the-Flour.mp3", "res://assets/music/ost/14-Second-Helpings.mp3"]},
]
const TAPE := {"name": "WINTER MIX", "dial": "SIDE A", "genre": "Cassette", "tracks": ["res://assets/music/lofi-winter.mp3",
	"res://assets/music/radio/country_2.mp3", "res://assets/music/radio/pop_1.mp3", "res://assets/music/winter-morning.mp3",
	"res://assets/music/radio/rock_1.mp3", "res://assets/music/cozy-winter.mp3"]}
const SHOW_T := 2.6        ## s the station's name stays up
const FADE_T := 0.6

var station := 0           ## 0 off, else STATIONS[station - 1]
static var _streams := {}  ## path -> AudioStreamMP3, shared by the car radio and the diner's jukebox
static var _requested := {}   ## paths warm() asked the loader for, on its threads
var _banner: PanelContainer   ## a slip of paper: genre, station, place on the dial
var _kick: Label
var _name: Label
var _dial: Label
var _show := 0.0
var _cassette: Node3D
var _lamp_mats: Array = []
var _wow := 0.0


func _ready() -> void:
	bus = "Music"
	volume_db = linear_to_db(1.1)   # as the night's music (audio.gd _play_track)
	finished.connect(_on_finished)  # a song ended: the station's next one, still in step with the clock (or the tape's next)
	var model := get_parent().get_parent().get_node_or_null("Model") as Node3D
	if model:
		_cassette = model.find_child("Cassette", true, false)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m and m.resource_name == "TapeLamp":
					m = m.duplicate()
					m.emission_enabled = true
					m.emission = Color(1.0, 0.62, 0.28)
					m.emission_energy_multiplier = 0.0
					mi.set_surface_override_material(s, m)
					_lamp_mats.append(m)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_banner = PanelContainer.new()
	_banner.theme = PixelUi.theme()
	_banner.theme_type_variation = "PxNoteCard"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	layer.add_child(_banner)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(120, 0), 1)
	_banner.add_child(col)
	_kick = PixelUi.label("", "PxHead", HORIZONTAL_ALIGNMENT_CENTER)
	_name = PixelUi.label("", "PxBig", HORIZONTAL_ALIGNMENT_CENTER)
	_dial = PixelUi.label("", "PxText", HORIZONTAL_ALIGNMENT_CENTER)
	for l in [_kick, _name, _dial]:
		col.add_child(l)


static func has_tapes() -> bool:
	return bool(GameState.g.get("gifts", {}).get("tapes", false))


## Stops on the dial: off, the stations, then the tape once you own one.
static func dials() -> int:
	return STATIONS.size() + (1 if has_tapes() else 0)


func is_tape() -> bool:
	return station == STATIONS.size() + 1


## Turns the dial to station i (wraps; 0 is off) and plays it from where it is on the air now (the tape: where it stopped).
func tune(i: int) -> void:
	_keep_tape()
	station = posmod(i, dials() + 1)
	if is_tape():
		Sfx.play("thock", null, 0.7, 0.9)   # the cassette door clunks shut and the capstan bites
	_play_live()
	var st: Dictionary = TAPE if is_tape() else (STATIONS[station - 1] if station > 0 else {})
	_kick.text = st.genre.to_upper() if station > 0 else ""
	_name.text = st.name if station > 0 else "RADIO OFF"
	_dial.text = (st.dial if is_tape() else st.dial + " FM") if station > 0 else ""
	_kick.visible = station > 0
	_dial.visible = station > 0
	_show = SHOW_T + FADE_T


## Out of the car or off the tape: remember where the tape was.
func off() -> void:
	_keep_tape()
	stop()


func _keep_tape() -> void:
	if is_tape() and playing:
		var p: Dictionary = GameState.g.get("tapePos", {"i": 0, "t": 0.0})
		GameState.g["tapePos"] = {"i": int(p.get("i", 0)), "t": get_playback_position()}


func _on_finished() -> void:
	if is_tape():
		var p: Dictionary = GameState.g.get("tapePos", {"i": 0, "t": 0.0})
		GameState.g["tapePos"] = {"i": (int(p.get("i", 0)) + 1) % TAPE.tracks.size(), "t": 0.0}
	_play_live()


## The song and the second into it that `st` is playing at unix time `now`: [path, seconds], or [] with no music.
func on_air(st: Dictionary, now: float) -> Array:
	var lens := []
	var total := 0.0
	for p in st.tracks:
		var s := _stream(p)
		lens.append(s.get_length() if s else 0.0)
		total += lens[-1]
	if total <= 0.0:
		return []
	var t := fmod(now + STATIONS.find(st) * 1234.5, total)   # each station starts its loop at a different point
	for k in lens.size():
		if t < lens[k]:
			return [st.tracks[k], t]
		t -= lens[k]
	return []


func _play_live() -> void:
	if station == 0:
		stop()
		return
	if is_tape():
		var p: Dictionary = GameState.g.get("tapePos", {"i": 0, "t": 0.0})
		var tr := _stream(TAPE.tracks[int(p.get("i", 0)) % TAPE.tracks.size()])
		if tr == null:
			stop()
			return
		stream = tr
		play(float(p.get("t", 0.0)))
		return
	var at := on_air(STATIONS[station - 1], Time.get_unix_time_from_system())
	if at.is_empty():
		stop()
		return
	stream = _stream(at[0])
	play(at[1])


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		if _requested.has(path):   # waits only if warm()'s load is still running
			_streams[path] = ResourceLoader.load_threaded_get(path)
		else:
			_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]


## Start loading every station's songs on the loader's threads (World._ready). on_air() reads all of a station's lengths, so
## the first tune, or the diner's jukebox going in on the road, loaded the whole station on the main thread: about 70 ms.
static func warm() -> void:
	for st in STATIONS:
		for p in st.tracks:
			if not _streams.has(p) and not _requested.has(p) and ResourceLoader.exists(p):
				ResourceLoader.load_threaded_request(p)
				_requested[p] = true


func _process(dt: float) -> void:
	if _cassette:
		_cassette.visible = has_tapes()
	var tape_on := is_tape() and playing
	for m in _lamp_mats:
		m.emission_energy_multiplier = 1.6 if tape_on else 0.0
	_wow += dt
	pitch_scale = 1.0 + (sin(_wow * 0.9) * 0.004 + sin(_wow * 7.3) * 0.0015 if tape_on else 0.0)   # the tape's wow and flutter
	var p := PixelUi.px()
	_banner.reset_size()
	_banner.position = Vector2(roundf((_banner.get_viewport_rect().size.x - _banner.size.x) / 2.0 / p), 30) * p   # under the key caps
	_show = maxf(_show - dt, 0.0)
	_banner.modulate.a = clampf(_show / FADE_T, 0.0, 1.0)
