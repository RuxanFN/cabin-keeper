class_name EngineSynth
extends Node3D
## The engines of the keeper's wagon and the lake boat. The wagon (`wagon`): a 1980s V8, seven loops Kevin made in Codex
## (car/wagon_<rpm>.wav) plus a throttle-sensitive exhaust layer. The outboard blends idle, cruise and high-speed
## recordings into six loop pairs, each on the throttle and off it
## (car/eng_<rpm>_<on|off>.wav). The two loops nearest the real revs play, pitched by real rpm
## / loop rpm (so never past ~1.5x, no tape sound), crossfaded by rpm and by throttle. Wind (car/wind.wav) rises with
## speed. drive_car sets `rpm` (0 idle .. 1 redline), `thr`, `on` (0..1 running) and `speed` (m/s) each frame.
## shortcut: the loops are baked as heard from the cab; the chase view hears the same. Bake an outside set if it matters.

const SND := "res://assets/sfx/car/"
const RPM := [800.0, 1300.0, 2000.0, 2900.0, 4000.0, 5200.0]   ## outboard loop speeds
const WAGON := [700.0, 1050.0, 1500.0, 2000.0, 2600.0, 3400.0, 4500.0]
const WAGON_DB := [[-7.5, -2.9], [-1.0, 1.3]]   ## idle, redline: [off, on] the throttle; as loud as the six was there
const FAR := 6.0          ## unit size: how loud it carries to the chase camera, 7 m off
const CAB_ENGINE := 2.4   ## the same at the driver's ears, 1.4 m off: with FAR all of it hit the volume cap there, and the tyres and
const CAB_NOISE := 0.7    ## the wind hissed as loud as the engine (Kevin, 2026-12-24)

var wagon := false   ## the wagon's loops, not the boat's; set before it enters the tree
var rpm := 0.12
var thr := 0.0
var on := 0.0
var speed := 0.0
var inside := false:   ## heard from the driver's seat
	set(v):
		if v == inside:
			return
		inside = v
		for p in _on + _off:
			p.unit_size = CAB_ENGINE if v else FAR
		_wind.unit_size = CAB_NOISE if v else FAR
		if _exhaust:
			_exhaust.unit_size = CAB_NOISE if v else FAR

var _on: Array[AudioStreamPlayer3D] = []
var _off: Array[AudioStreamPlayer3D] = []
var _wind: AudioStreamPlayer3D
var _exhaust: AudioStreamPlayer3D
var _t := 0.0


func _ready() -> void:
	if wagon:
		_exhaust = _loop("motor_keeper")
		for r in WAGON:
			_on.append(_loop("wagon_%d" % int(r)))
	else:
		for r in RPM:
			_on.append(_loop("eng_%d_on" % int(r)))
			_off.append(_loop("eng_%d_off" % int(r)))
	_wind = _loop("wind")


func _loop(n: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var st := load(SND + n + ".wav") as AudioStreamWAV
	if st:
		st = st.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = roundi(st.get_length() * st.mix_rate)
	p.stream = st
	p.bus = "SFX"
	p.unit_size = FAR
	add_child(p)
	return p


## How much of each loop plays at `real` rpm: the two around it, equal-power, summing to 1 in power.
static func weights(real: float, revs := RPM) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(revs.size())
	var i := 0
	while i < revs.size() - 2 and real > revs[i + 1]:
		i += 1
	var f := clampf((real - revs[i]) / (revs[i + 1] - revs[i]), 0.0, 1.0)
	w[i] = sqrt(1.0 - f)
	w[i + 1] = sqrt(f)
	return w


func _process(dt: float) -> void:
	_t = lerpf(_t, thr, 1.0 - exp(-dt * 8.0))   # the throttle glides, so pressing it never clicks
	var revs := WAGON if wagon else RPM
	var up := clampf((rpm - 0.12) / 0.88, 0.0, 1.0)
	var real := lerpf(revs[0], revs[-1], up)
	var w := weights(real, revs)
	var level := db_to_linear(lerpf(lerpf(WAGON_DB[0][0], WAGON_DB[0][1], _t), lerpf(WAGON_DB[1][0], WAGON_DB[1][1], _t), up))
	for j in revs.size():
		var pitch: float = real / revs[j]
		if wagon:
			_mix(_on[j], on * w[j] * level, pitch)
			continue
		_mix(_on[j], on * w[j] * sqrt(_t), pitch)
		_mix(_off[j], on * w[j] * sqrt(1.0 - _t), pitch)
	if wagon:
		_mix(_exhaust, on * (0.14 + 0.25 * _t), lerpf(0.7, 1.62, up))
	var sp := clampf(speed / 15.0, 0.0, 1.0)
	_mix(_wind, sp * sp * 1.4, 1.0)


func _mix(p: AudioStreamPlayer3D, g: float, pitch: float) -> void:
	if g < 0.002:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(g)
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	if not p.playing and p.stream:
		p.play(randf() * p.stream.get_length())   # a different stretch each time a loop comes in
