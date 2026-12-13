class_name EngineSynth
extends Node3D
## The keeper's wagon engine: four ElevenLabs rev loops Kevin picked (2026-12-13; idle, low, mid, high), baked by
## tools/bake_eleven_car.py to car/eng_<rpm>.wav. Before them: a soft six synthesised by tools/bake_engine.py (six_soft).
## The two loops nearest the real revs play, pitched by real rpm / loop rpm, crossfaded by rpm; the throttle makes them
## louder (off it they sit at OFF_GAIN). Wind (car/wind.wav) rises with speed. drive_car sets `rpm` (0 idle .. 1 redline), `thr`, `on` (0..1 running) and `speed` (m/s) each frame.
## shortcut: the loops are baked as heard from the cab; the chase view hears the same. Bake an outside set if it matters.

const SND := "res://assets/sfx/car/"
const RPM := [800.0, 1800.0, 3000.0, 4600.0]   ## must match LOOP_RPM in bake_eleven_car.py
const OFF_GAIN := 0.6   ## loudness with the foot off the throttle
const IDLE_RPM := 800.0
const RED_RPM := 5200.0

var rpm := 0.12
var thr := 0.0
var on := 0.0
var speed := 0.0
var inside := true   ## kept for drive_car; see the shortcut above

var _eng: Array[AudioStreamPlayer3D] = []
var _wind: AudioStreamPlayer3D
var _t := 0.0


func _ready() -> void:
	for r in RPM:
		_eng.append(_loop("eng_%d" % int(r)))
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
	p.unit_size = 6.0
	add_child(p)
	return p


## How much of each loop plays at `real` rpm: the two around it, equal-power, summing to 1 in power.
static func weights(real: float) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(RPM.size())
	var i := 0
	while i < RPM.size() - 2 and real > RPM[i + 1]:
		i += 1
	var f := clampf((real - RPM[i]) / (RPM[i + 1] - RPM[i]), 0.0, 1.0)
	w[i] = sqrt(1.0 - f)
	w[i + 1] = sqrt(f)
	return w


func _process(dt: float) -> void:
	_t = lerpf(_t, thr, 1.0 - exp(-dt * 8.0))   # the throttle glides, so pressing it never clicks
	var real := IDLE_RPM + clampf((rpm - 0.12) / 0.88, 0.0, 1.0) * (RED_RPM - IDLE_RPM)
	var w := weights(real)
	for j in RPM.size():
		var pitch: float = real / RPM[j]
		_mix(_eng[j], on * w[j] * lerpf(OFF_GAIN, 1.0, _t), pitch)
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
