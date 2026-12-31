class_name Jukebox
extends Node3D
## The diner's jukebox (shop_diner.tscn, model in town_map.py diner_inside): E changes the station, through the car
## radio's stations (car_radio.gd) and off. Each station is live on the clock as on the car radio, so the jukebox and the
## car play the same song. The sound comes from the jukebox: clear inside the diner, muffled and quieter through the walls
## once you step outside. While you are inside, the night's music makes way for it.

const REACH := 1.6
const INSIDE_HZ := 20500.0
const OUTSIDE_HZ := 650.0     ## through the walls and the glass: the bass and not much else
const OUTSIDE_DB := -9.0
const INSIDE_DB := -13.0      ## background music, under the talk, as in a real diner (Christian)

var station := 2              ## 0 off, else CarRadio.STATIONS[station - 1]; it starts on pop
var _dial := CarRadio.new()   ## off the tree: only its on_air() clock and stream cache
var _player := AudioStreamPlayer3D.new()
var _join := SongJoin.new()   ## tunes in mid-song without a hitch
var _started := false
var _ducked := false
var _inside := 1.0            ## 1 inside the diner, 0 outside, eased
var _lp: AudioEffectLowPassFilter   ## on the "Jukebox" bus, which sends to Music


func _ready() -> void:
	add_to_group("interactables")
	_player.bus = _bus()
	_player.unit_size = 3.0   # loudest right by the box, softer across the room
	_player.max_distance = 45.0
	_player.attenuation_filter_cutoff_hz = 20500.0   # off: the bus's filter does the walls' muffling
	_player.position = Vector3(0, 0.5, 0)
	_player.finished.connect(_play_live)
	add_child(_player)
	_player.add_child(_join)


## The "Jukebox" bus (made once, under Music, so the music volume setting still applies) and its low-pass filter.
func _bus() -> String:
	var i := AudioServer.get_bus_index("Jukebox")
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, "Jukebox")
		AudioServer.set_bus_send(i, "Music")
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	_lp = AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
	return "Jukebox"


func _exit_tree() -> void:
	if _ducked:
		_unduck()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_dial):
		_dial.free()


func prompt_for(player: Node3D) -> String:
	if player.global_position.distance_to(global_position) >= REACH:
		return ""
	var now: String = "off" if station == 0 else CarRadio.STATIONS[station - 1].name
	return "E: change the jukebox's station (%s)" % now


func interact(_player_node: Node3D) -> void:
	station = posmod(station + 1, CarRadio.STATIONS.size() + 1)
	Sfx.play("pickup")
	_play_live()
	get_tree().call_group("hud", "show_prompt", prompt_for(_player_node))


func _play_live() -> void:
	if station == 0:
		_join.stop()
		return
	var at := _dial.on_air(CarRadio.STATIONS[station - 1], Time.get_unix_time_from_system())
	if at.is_empty():
		_join.stop()
		return
	_join.play(_dial._stream(at[0]), at[0], at[1])


## Inside the diner's walls (the shop's own space: the body runs x -6..6, z 0..-7; the vestibule out to z 1.25).
func is_inside(p: Vector3) -> bool:
	var q: Vector3 = get_parent().to_local(p) if get_parent() is Node3D else p
	if q.y > 3.4:
		return false
	return (absf(q.x) < 5.95 and q.z < -0.05 and q.z > -6.95) or (absf(q.x + 2.4) < 1.0 and q.z >= -0.05 and q.z < 1.2)


func _process(dt: float) -> void:
	if not _started:   # once the town is awake: the song on the air then
		_started = true
		_play_live()
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var inside := is_inside(pl.global_position)
	_inside = move_toward(_inside, 1.0 if inside else 0.0, dt * 3.0)
	_lp.cutoff_hz = lerpf(OUTSIDE_HZ, INSIDE_HZ, _inside * _inside)
	_player.volume_db = INSIDE_DB + lerpf(OUTSIDE_DB, 0.0, _inside)
	var want := inside and station > 0
	if want and not _ducked:
		_ducked = true
		Sfx.radio(-1)    # the night's music stops while you are in with the jukebox
	elif not want and _ducked:
		_unduck()


func _unduck() -> void:
	_ducked = false
	Sfx.radio_off = false
	Sfx.start_music()
