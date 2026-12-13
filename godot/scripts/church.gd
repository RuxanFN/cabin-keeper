extends "res://scripts/shop.gd"
## Maplewood Falls Community Church (church.py, shop_church.tscn): walk-in like the shops, its rack of votive candles the
## counter (STOCK "church"), and its bell rings the hours. Each `GameState.hour_struck(count)` (night_clock.gd) swings the bell
## on its headstock (the model's BellPivot) and it strikes `count` times, once at each end of a swing, heard across town.

const SWING := 0.45     ## how far the bell swings each way (radians)
const PERIOD := 2.4     ## one swing there and back (s): a strike every 1.2 s
const BELL := preload("res://assets/sfx/church_bell.wav")

var _pivot: Node3D
var _rest: Basis
var _left := 0          ## strikes still to ring
var _t := 0.0
var _amp := 0.0
var _vel_sign := 0
var _voice: AudioStreamPlayer3D
var struck := 0         ## strikes rung so far (the check reads it)


func _ready() -> void:
	super()
	_pivot = $Model.find_child("BellPivot", true, false) as Node3D
	_rest = _pivot.transform.basis
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = BELL
	_voice.bus = "SFX"
	_voice.unit_size = 45.0       # carries over the whole town, soft at its far edge
	_voice.max_distance = 420.0
	_voice.volume_db = -4.0
	_voice.max_polyphony = 3      # the strikes overlap their long tails
	_pivot.add_child(_voice)
	GameState.hour_struck.connect(ring)


## The clock struck: ring that many times (only while the town is here; world.gd stops it when it is hidden).
func ring(count: int) -> void:
	if can_process():
		_left = clampi(_left + count, 0, 12)


func _process(dt: float) -> void:
	if _left <= 0 and _amp <= 0.001:
		_t = 0.0
		return
	_amp = move_toward(_amp, SWING if _left > 0 else 0.0, dt * SWING / 1.2)   # it takes a swing or so to get going, and to settle
	_t += dt
	var ph := _t * TAU / PERIOD
	_pivot.transform.basis = _rest * Basis(Vector3.RIGHT, sin(ph) * _amp)
	var vs := signi(int(sign(cos(ph))))
	if vs != _vel_sign:   # the top of a swing: the clapper hits the lip
		_vel_sign = vs
		if _left > 0 and _amp > SWING * 0.6:
			_left -= 1
			struck += 1
			_voice.pitch_scale = randf_range(0.99, 1.01)
			_voice.play()


## --inn --check: walk in through the tower's door to the candles (shop.gd), then strike three and wait for the bell.
func check(player: Node3D) -> String:
	var why := await walk_in_check(player)
	if why != "":
		return why
	var n0 := struck
	GameState.hour_struck.emit(3)
	var swung := 0.0
	for _k in 900:   # 15 s at 60 fps
		await get_tree().process_frame
		swung = maxf(swung, absf(_pivot.rotation.x))
		if struck - n0 >= 3:
			break
	if struck - n0 != 3:
		return "church: three o'clock rang the bell %d times" % (struck - n0)
	if swung < SWING * 0.5:
		return "church: the bell rang but hardly swung (%.2f rad)" % swung
	print("church ok: walked in to the candles, the bell swung %.2f rad and struck three" % swung)
	return ""
