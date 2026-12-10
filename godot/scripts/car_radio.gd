class_name CarRadio
extends AudioStreamPlayer
## The car radio (car_trip.gd: R next station, Shift+R back). Each station is always on the air: its playlist loops on
## the real clock, so tuning in lands wherever the song is right now, often mid-song, as on a real radio, and coming
## back later finds it further on. Changing station crackles with static and shows the station's name at the top of
## the screen for a moment. The radio only sounds while you drive; getting out turns the night's music back on.
## Music: Christian's mp3s in assets/music/radio (<genre>_<n>.mp3); Hearth FM plays the night's own three tracks.

const STATIONS := [
	{"name": "HEARTH FM", "dial": "104.9", "genre": "Cozy", "tracks": ["res://assets/music/cozy-winter.mp3", "res://assets/music/lofi-winter.mp3", "res://assets/music/winter-morning.mp3"]},
	{"name": "POWDER 101", "dial": "101.3", "genre": "Pop", "tracks": ["res://assets/music/radio/pop_1.mp3", "res://assets/music/radio/pop_2.mp3", "res://assets/music/radio/pop_3.mp3"]},
	{"name": "BLACK ICE", "dial": "94.7", "genre": "Hip-Hop", "tracks": ["res://assets/music/radio/hiphop_1.mp3", "res://assets/music/radio/hiphop_2.mp3", "res://assets/music/radio/hiphop_3.mp3"]},
	{"name": "AVALANCHE", "dial": "88.1", "genre": "Rock", "tracks": ["res://assets/music/radio/rock_1.mp3", "res://assets/music/radio/rock_2.mp3"]},
	{"name": "PINE HOLLER", "dial": "97.5", "genre": "Country", "tracks": ["res://assets/music/radio/country_1.mp3", "res://assets/music/radio/country_2.mp3", "res://assets/music/radio/country_3.mp3"]},
]
const SHOW_T := 2.6        ## s the station's name stays up
const FADE_T := 0.6

var station := 0           ## 0 off, else STATIONS[station - 1]
static var _streams := {}  ## path -> AudioStreamMP3, shared by the car radio and the diner's jukebox
static var _requested := {}   ## paths warm() asked the loader for, on its threads
var _banner: Control
var _kick: Label
var _name: Label
var _dial: Label
var _show := 0.0


func _ready() -> void:
	bus = "Music"
	volume_db = linear_to_db(1.1)   # as the night's music (audio.gd _play_track)
	finished.connect(_play_live)    # a song ended: the station's next one, still in step with the clock
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_banner = VBoxContainer.new()
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_constant_override("separation", 0)
	_banner.modulate.a = 0.0
	layer.add_child(_banner)
	_kick = UiStyle.label(UiStyle.PIXEL, 14, UiStyle.GOLD, 0.12)
	_name = UiStyle.label(UiStyle.PIXEL, 34, UiStyle.CREAM, 0.06)
	_dial = UiStyle.label(UiStyle.UI_800, 16, UiStyle.CREAM_2)
	for l in [_kick, _name, _dial]:
		_banner.add_child(l)


## Turns the dial to station i (wraps; 0 is off) and plays it from where it is on the air now.
func tune(i: int) -> void:
	station = posmod(i, STATIONS.size() + 1)
	_play_live()
	var st: Dictionary = STATIONS[station - 1] if station > 0 else {}
	_kick.text = st.genre.to_upper() if station > 0 else ""
	_name.text = st.name if station > 0 else "RADIO OFF"
	_dial.text = st.dial + " FM" if station > 0 else ""
	_show = SHOW_T + FADE_T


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
	_banner.offset_top = UiStyle.u() * 5.0
	_show = maxf(_show - dt, 0.0)
	_banner.modulate.a = clampf(_show / FADE_T, 0.0, 1.0)
