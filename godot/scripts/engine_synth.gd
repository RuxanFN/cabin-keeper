class_name EngineSynth
extends AudioStreamPlayer3D
## The keeper's wagon engine, from Christian's own recordings (car/idle.wav, car/engine.wav) but never a loop you can hear
## (Kevin, 2026-12-12: the 3.6 s cruise loop pitched 0.8-1.25 sounded like a tape; a fully synthesised engine sounded
## buzzy, harsh and revved wrong). Each recording is played as two overlapping grains read from random spots, so the
## same stretch never comes round twice. The idle carries the low revs and the cruise the rest, crossfaded by rpm
## and road speed, each pitched over a narrow range only. The throttle opens the tone; lifting off dulls it. Wind
## rises softly with speed. From the driver's seat (`inside`) the top is taken off, as if heard through the firewall.
## drive_car sets `rpm` (0 idle .. 1 redline), `thr`, `on` (0..1 running) and `speed` (m/s) each frame.

const RATE := 44100.0
const GRAIN := 0.9      ## s each grain lasts; two overlap by half, Hann windows, so they sum to a steady level
const SND := "res://assets/sfx/car/"

var rpm := 0.12
var thr := 0.0
var on := 0.0
var speed := 0.0
var inside := true

var _pb: AudioStreamGeneratorPlayback
var _idle := _Layer.new(SND + "idle.wav")
var _cruise := _Layer.new(SND + "engine.wav")
# smoothed controls, so the per-frame steps from drive_car never click
var _r := 0.12
var _t := 0.0
var _o := 0.0
var _s := 0.0
var _tone := 0.0
var _mute := 0.0
var _wind := 0.0
var _wind2 := 0.0


## One recording read as two half-overlapping grains from random spots, at a playback rate (the pitch).
class _Layer:
	var buf := PackedFloat32Array()
	var pos := [0.0, 0.0]
	var age := [0.0, 0.0]
	var glen := GRAIN * RATE
	static var _decoded := {}   ## path -> samples, decoded once for every car
	static var _win := PackedFloat32Array()   ## the Hann window, sin^2, one value per sample of a grain

	func _init(path: String) -> void:
		if _decoded.has(path):
			buf = _decoded[path]
			_start()
			return
		var w := load(path) as AudioStreamWAV
		if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS:
			return
		var d := w.data
		var step := 2 if w.stereo else 1
		buf.resize(d.size() / 2 / step)
		for i in buf.size():
			buf[i] = d.decode_s16(i * 2 * step) / 32768.0
		_decoded[path] = buf
		_start()

	func _start() -> void:
		if _win.is_empty():
			_win.resize(int(glen) + 1)
			for j in _win.size():
				_win[j] = pow(sin(PI * j / glen), 2.0)
		age[1] = glen * 0.5
		pos[0] = _spot(1.0)
		pos[1] = _spot(1.0)

	func _spot(rate: float) -> float:
		return randf() * maxf(0.0, buf.size() - glen * rate - 2.0)

	func tick(rate: float) -> float:
		if buf.size() < 4:
			return 0.0
		var s := 0.0
		for g in 2:
			if age[g] >= glen:
				age[g] = 0.0
				pos[g] = _spot(rate)
			var p: float = pos[g]
			var i := int(p)
			if i + 1 >= buf.size():
				pos[g] = _spot(rate)
				continue
			s += _win[int(age[g])] * lerpf(buf[i], buf[i + 1], p - i)
			pos[g] = p + rate
			age[g] += 1.0
		return s


func _ready() -> void:
	var g := AudioStreamGenerator.new()
	g.mix_rate = RATE
	g.buffer_length = 0.12
	stream = g


func _process(_dt: float) -> void:
	if on <= 0.001 and _o <= 0.001:
		if playing:
			stop()
			_pb = null
		return
	if not playing:
		play()
		_pb = get_stream_playback() as AudioStreamGeneratorPlayback
	if _pb == null:
		return
	var n := _pb.get_frames_available()
	if n <= 0:
		return
	var buf := render(n)
	var fr := PackedVector2Array()
	fr.resize(n)
	for i in n:
		fr[i] = Vector2(buf[i], buf[i])
	_pb.push_buffer(fr)


## `n` samples at the current controls. Pure, so --check can render it without an audio device.
func render(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var k := 1.0 - exp(-1.0 / (RATE * 0.08))   # controls glide over ~80 ms
	# filter coefficients once per block (a frame's worth): the controls move far slower than that
	var sp := clampf(_s / 15.0, 0.0, 1.0)
	var a_tone := _a(lerpf(1800.0, 7000.0, _t) * (0.6 if inside else 1.0))   # throttle opens the tone, the cab dulls it
	var a_w1 := _a(150.0 + 250.0 * sp)
	var a_w2 := _a(120.0 + 200.0 * sp)
	var a_mute := _a(2500.0 if inside else 12000.0)
	for i in n:
		_r += (rpm - _r) * k
		_t += (thr - _t) * k
		_o += (on - _o) * k
		_s += (speed - _s) * k
		# the same crossfade the recorded beds always had: idle at a standstill, cruise once she pulls
		var run := maxf(smoothstep(0.14, 0.45, _r), clampf(_s / 6.0, 0.0, 1.0))
		var gi := 0.42 * sqrt(1.0 - run)
		var gc := (0.3 + 0.22 * _r + 0.1 * _t) * sqrt(run)
		var x := 0.0
		if gi > 0.001:
			x += gi * _idle.tick(1.0 + 0.3 * clampf((_r - 0.12) / 0.4, 0.0, 1.0))   # 1.0 .. 1.3, no further
		if gc > 0.001:
			x += gc * _cruise.tick(0.85 + 0.3 * clampf((_r - 0.3) / 0.7, 0.0, 1.0))   # 0.85 .. 1.15, no further
		_tone += (x - _tone) * a_tone
		# wind past the glass: a soft low rush, only at speed
		_wind += (randf() * 2.0 - 1.0 - _wind) * a_w1
		_wind2 += (_wind - _wind2) * a_w2
		var s := _tone * _o + _wind2 * 0.35 * sp * sp
		_mute += (s - _mute) * a_mute   # from the cab the firewall takes the top off
		out[i] = clampf(_mute, -1.0, 1.0)
	return out


## One-pole low-pass coefficient for a cutoff in Hz.
static func _a(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)
