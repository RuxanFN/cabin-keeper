extends SceneTree
## Prints the colour of a few pixels in each image: godot_console --headless --path . -s res://tools/px.gd -- <png> <png2> ... -- x,y x,y ...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sep := a.find("--")
	var pngs := a.slice(0, sep)
	for p in pngs:
		var img := Image.load_from_file(p)
		var s := p.get_file() + ":"
		for xy in a.slice(sep + 1):
			var v := (xy as String).split(",")
			var c := Color(0, 0, 0)
			for dx in range(-3, 4):   # 7x7 mean, so the grain averages out
				for dy in range(-3, 4):
					c += img.get_pixel(int(v[0]) + dx, int(v[1]) + dy) / 49.0
			s += "  %s=(%d,%d,%d)" % [xy, c.r8, c.g8, c.b8]
		var m := Color(0, 0, 0)   # the mean over the middle of the frame (clear of the HUD), sampled every 8 px
		var k := 0
		for y in range(100, 620, 8):
			for x in range(240, 1040, 8):
				m += img.get_pixel(x, y)
				k += 1
		m /= k
		s += "  mean=(%d,%d,%d)" % [m.r8, m.g8, m.b8]
		print(s)
	quit()
