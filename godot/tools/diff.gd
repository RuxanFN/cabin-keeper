extends SceneTree
## Writes a difference image of two shots: red where the second is brighter, blue where darker (x4).
## godot_console --headless --path . -s res://tools/diff.gd -- a.png b.png out.png
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var x := Image.load_from_file(a[0])
	var y := Image.load_from_file(a[1])
	var o := Image.create(x.get_width(), x.get_height(), false, Image.FORMAT_RGB8)
	for j in x.get_height():
		for i in x.get_width():
			var d := (y.get_pixel(i, j).get_luminance() - x.get_pixel(i, j).get_luminance()) * 4.0
			o.set_pixel(i, j, Color(maxf(d, 0), 0, maxf(-d, 0)))
	o.save_png(a[2])
	quit()
