class_name TrafficMotor
extends AudioStreamPlayer3D
## Each model has its own recording. Keep the same tuning for this car's horn and doors.
const TONE := {"sedan": 1.0, "hatch": 1.15, "wagon": 0.94, "pickup": 0.85, "taxi": 1.06, "plow": 0.78}
var tone: float


func _init(kind: String) -> void:
	var clip := load("res://assets/sfx/car/motor_%s.wav" % kind) as AudioStreamWAV
	clip = clip.duplicate()
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	stream = clip
	bus = "SFX"
	unit_size = 4.0
	max_distance = 55.0
	volume_db = -80.0
	tone = TONE[kind] * (0.97 + float(get_instance_id() % 61) * 0.001)
	rev(0.0, 1.0)


func rev(speed: float, cruise: float) -> void:
	pitch_scale = tone * lerpf(0.74, 1.18, clampf(speed / cruise, 0.0, 1.25))
