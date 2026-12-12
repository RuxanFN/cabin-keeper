class_name EngineSynth
extends AudioStreamPlayer3D
## The keeper's wagon engine, made live from the revs instead of a pitched recording (Kevin, 2026-12-12: the 3.6 s
## cruise loop sped up and down sounded like a tape, and the idle was another recording). A small four-cylinder:
## each firing is a thump with its own cylinder's weight and a little timing wobble, rung through a low body and an
## exhaust note; throttle opens the tone and adds combustion rasp, lifting off darkens it with the odd soft burble.
## Wind rises with speed. Inside the cab (`inside`) the whole bed is muffled, as if heard through the firewall.
## drive_car sets `rpm` (0 idle .. 1 redline, its own scale), `thr`, `on` (0..1 running) and `speed` (m/s) each frame.

const RATE := 22050.0
const IDLE_RPM := 800.0
const RED_RPM := 5200.0
const CYL := [1.0, 0.84, 0.95, 0.78]   ## each cylinder fires a little differently: that lumpiness is the engine's voice

var rpm := 0.12
var thr := 0.0
var on := 0.0
var speed := 0.0
var inside := true

var _pb: AudioStreamGeneratorPlayback
var _ph := 0.0          ## 0..1 through the current firing
var _next := 1.0        ## this firing's length, as a fraction of the nominal one (the wobble)
var _cyl := 0
var _kick := 0.0        ## the current firing's pulse, decaying
var _rasp := 0.0        ## its combustion noise envelope
var _pop := 0.0         ## an off-throttle burble, decaying
# smoothed controls, so the per-frame steps from drive_car never click
var _r := 0.12
var _t := 0.0
var _o := 0.0
var _s := 0.0
# filter states
var _body := 0.0
var _ex_lp := 0.0
var _ex_bp := 0.0
var _rs_lp := 0.0
var _rs_bp := 0.0
var _tone := 0.0
var _dc_x := 0.0
var _dc_y := 0.0
var _mute := 0.0
var _wind := 0.0
var _wind2 := 0.0
var _gust := 0.0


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


## `n` samples of the engine and wind at the current controls. Pure, so --check can render it without an audio device.
func render(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var k := 1.0 - exp(-1.0 / (RATE * 0.06))   # controls glide over ~60 ms
	for i in n:
		_r += (rpm - _r) * k
		_t += (thr - _t) * k
		_o += (on - _o) * k
		_s += (speed - _s) * k
		var real := IDLE_RPM + clampf((_r - 0.12) / 0.88, 0.0, 1.0) * (RED_RPM - IDLE_RPM)
		var fire := real / 60.0 * 2.0   # four-stroke four: two firings a revolution
		_ph += fire / RATE / _next
		if _ph >= 1.0:
			_ph -= 1.0
			_cyl = (_cyl + 1) % 4
			var wob := lerpf(0.05, 0.012, clampf(_r, 0.0, 1.0))   # an idle lopes, revs even out
			_next = 1.0 + randf_range(-wob, wob)
			_kick = CYL[_cyl] * randf_range(0.92, 1.08)
			_rasp = 1.0
			if _t < 0.08 and _r > 0.3 and randf() < 0.012:
				_pop = randf_range(0.6, 1.0)   # lifting off at revs: a soft burble now and then
		var ld := clampf(_t * 0.8 + _r * 0.35, 0.0, 1.0)
		var noise := randf() * 2.0 - 1.0
		var x := _kick + _pop * noise * 0.8
		_kick *= exp(-1.0 / (RATE * 0.0035))
		_rasp *= exp(-1.0 / (RATE * 0.004))
		_pop *= exp(-1.0 / (RATE * 0.03))
		# the body: the thump of each firing, low
		_body += (x - _body) * _a(150.0 + real * 0.03)
		# the exhaust note: a resonant ring (state-variable band-pass) that rises a little with the revs
		var f1 := 2.0 * sin(PI * minf(260.0 + real * 0.05, 3000.0) / RATE)
		_ex_lp += f1 * _ex_bp
		_ex_bp += f1 * (x - _ex_lp - 0.45 * _ex_bp)
		# combustion rasp: noise gated by each firing, brighter and louder on the throttle
		var f2 := 2.0 * sin(PI * (900.0 + 900.0 * ld) / RATE)
		var rn := noise * _rasp
		_rs_lp += f2 * _rs_bp
		_rs_bp += f2 * (rn - _rs_lp - 0.9 * _rs_bp)
		var eng := _body * 1.6 + _ex_bp * (0.35 + 0.45 * ld) + _rs_bp * (0.08 + 0.5 * ld * ld)
		# the tone: lift off and it goes dark, open the throttle and it brightens
		_tone += (eng - _tone) * _a(lerpf(500.0, 2600.0, ld))
		_dc_y = _tone - _dc_x + 0.997 * _dc_y   # the pulses only push one way: take out the offset they leave
		_dc_x = _tone
		var e := _dc_y * (0.75 + 0.35 * ld)
		e = e / (1.0 + absf(e))   # soft saturation: warm, never harsh peaks
		# wind past the glass: low rumbling noise, swelling with speed and with slow gusts
		var sp := clampf(_s / 15.0, 0.0, 1.0)
		_gust += (randf() - 0.5) * 0.0004
		_gust = clampf(_gust * 0.9999, -0.3, 0.3)
		_wind += (noise - _wind) * _a(180.0 + 600.0 * sp)
		_wind2 += (_wind - _wind2) * _a(140.0 + 500.0 * sp)
		var w := _wind2 * 2.2 * sp * sp * (1.0 + _gust)
		var s := e * _o + w
		# heard from the cab the firewall takes the top off; from outside the car it is open
		_mute += (s - _mute) * _a(900.0 if inside else 7000.0)
		out[i] = clampf(_mute * 0.9, -1.0, 1.0)
	return out


## One-pole low-pass coefficient for a cutoff in Hz.
static func _a(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)
