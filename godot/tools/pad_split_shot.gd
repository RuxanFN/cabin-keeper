extends SceneTree
## The split log through PadSplitGpu (needs a real renderer, so run it windowed, not --headless), composited the way PadArt.present
## layers it, saved as gd_gpu_<scene>.png and diffed against pad_ref.mjs's ref_<scene>.png.
## godot_console --path godot --script tools/pad_split_shot.gd

const OUT := "res://screenshots/pads/"
var art := PadArt.new()
var gpu := PadSplitGpu.new()
var _f := 0
var _scenes := [["split_25", 0.25], ["split_60", 0.6]]
var _i := 0


func _init() -> void:
	root.add_child(gpu)
	art.gpu = gpu


func _draw_scene() -> void:
	var T0 := {"a": -0.13, "x": 56 + cos(-0.13) * 5, "y": 40 + sin(-0.13) * 5 * 0.85, "knot": null}
	var S := {"split": {"t": _scenes[_i][1], "T": T0, "birch": false, "model": null, "fall": null, "chips": []}, "hold": 1.0, "sw": null, "draw": null}
	art.draw_axe(0, S, {}, T0, Vector2.ZERO, {}, null, 2, [4.8, 10.5], 3.0)


func _process(_dt: float) -> bool:
	_f += 1
	if _f == 2:
		_draw_scene()
	if _f == 6:
		var out := art.img.duplicate() as Image
		for layer in [gpu.tex(false).get_image(), art.mid, gpu.tex(true).get_image(), art.top]:
			layer.convert(Image.FORMAT_RGBA8)
			out.blend_rect(layer, Rect2i(0, 0, 112, 80), Vector2i.ZERO)
		var name: String = _scenes[_i][0]
		out.save_png(OUT + "gd_gpu_" + name + ".png")
		var ref := Image.load_from_file(ProjectSettings.globalize_path(OUT + "ref_" + name + ".png"))
		ref.convert(Image.FORMAT_RGBA8)
		var n := 0
		for y in 80:
			for x in 112:
				var a := ref.get_pixel(x, y)
				var b := out.get_pixel(x, y)
				if maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a))) > 6.0 / 255.0:
					n += 1
		print("%s gpu: %d px differ" % [name, n])
		_i += 1
		_f = 0
		if _i >= _scenes.size():
			return true
	return false
