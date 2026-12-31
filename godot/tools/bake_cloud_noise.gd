extends SceneTree
## `python godot/tools/quiet_run.py godot_console --path godot -s res://tools/bake_cloud_noise.gd` (not --headless: that keeps no pictures): the clouds' noise (shaders/sky.gdshader `vnoise3`) as a 64 x 64 x 64
## block of numbers, one for every corner of its grid, so the shader looks a corner up instead of working eight of them out: writes
## assets/cloud_noise.res. It is the shader's own `hash` at 0..63 (x, z) and -32..31 (y), where the clouds' cover reads it: the same sky as before.

const N := 64


func _f(x: float) -> float:   # as the shader has it, 32 bits
	return PackedFloat32Array([x])[0]


func _hash(x: int, y: int, z: int) -> float:
	var p: Array[float] = []
	for c in [x, y, z]:
		var v := _f(_f(c * _f(0.3183099)) + _f(0.1))
		p.append(_f(_f(v - floorf(v)) * 17.0))
	var h := _f(_f(_f(p[0] * p[1]) * p[2]) * _f(_f(p[0] + p[1]) + p[2]))
	return h - floorf(h)


func _init() -> void:
	var slices: Array[Image] = []
	for z in N:
		var im := Image.create(N, N, false, Image.FORMAT_RH)
		for y in N:
			for x in N:
				im.set_pixel(x, y, Color(_hash(x, y if y < N / 2 else y - N, z), 0, 0))
		slices.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RH, N, N, N, false, slices)
	print("cloud_noise.res: ", ResourceSaver.save(t, "res://assets/cloud_noise.res", ResourceSaver.FLAG_COMPRESS))
	quit()
