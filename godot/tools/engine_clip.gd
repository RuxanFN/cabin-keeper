extends SceneTree
## Renders EngineSynth (the recorded beds as random grains) offline to a WAV for listening without driving: idle, pulling away through the gears, lifting off,
## and coasting down, heard from the cab. `godot_console --headless --path godot -s tools/engine_clip.gd -- <out.wav>`
## Prints the level of each stretch.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "user://engine_clip.wav"
	var e := EngineSynth.new()
	e.on = 1.0
	var R := int(EngineSynth.RATE)
	var all := PackedFloat32Array()
	# [seconds, rpm from, rpm to, throttle, speed from, speed to, label]
	var plan := [[2.0, 0.12, 0.12, 0.0, 0.0, 0.0, "idle"], [2.5, 0.15, 0.93, 1.0, 0.0, 5.0, "first gear"],
		[0.4, 0.93, 0.55, 0.3, 5.0, 5.3, "shift"], [3.0, 0.55, 0.93, 1.0, 5.3, 9.5, "second gear"],
		[2.5, 0.65, 0.65, 0.35, 9.5, 9.5, "cruise"], [2.5, 0.65, 0.3, 0.0, 9.5, 5.0, "lift off"], [1.5, 0.3, 0.12, 0.0, 5.0, 0.0, "stop"]]
	for st in plan:
		var n := int(st[0] * R)
		var seg := PackedFloat32Array()
		var blk := 256
		var i := 0
		while i < n:
			var f := float(i) / n
			e.rpm = lerpf(st[1], st[2], f)
			e.thr = st[3]
			e.speed = lerpf(st[4], st[5], f)
			seg.append_array(e.render(mini(blk, n - i)))
			i += blk
		var sq := 0.0
		var pk := 0.0
		for v in seg:
			sq += v * v
			pk = maxf(pk, absf(v))
		print("%-12s rms %.3f peak %.3f" % [st[6], sqrt(sq / seg.size()), pk])
		all.append_array(seg)
	var data := PackedByteArray()
	data.resize(all.size() * 2)
	for i in all.size():
		data.encode_s16(i * 2, int(clampf(all[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = R
	w.data = data
	print("saved ", path, " ", w.save_to_wav(path))
	quit()
