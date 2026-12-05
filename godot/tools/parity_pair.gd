extends SceneTree
## `godot_console --headless --path godot -s res://tools/parity_pair.gd -- <ref dir> <new dir> <out dir>`: for each view, 1.0 (left) next to 2.0 (right), 960x540 each.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[2])
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".png") or not FileAccess.file_exists(a[1].path_join(f)):
			continue
		var l := Image.load_from_file(a[0].path_join(f))
		var r := Image.load_from_file(a[1].path_join(f))
		l.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		r.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		var o := Image.create(1920, 540, false, Image.FORMAT_RGBA8)
		l.convert(Image.FORMAT_RGBA8)
		r.convert(Image.FORMAT_RGBA8)
		o.blit_rect(l, Rect2i(0, 0, 960, 540), Vector2i(0, 0))
		o.blit_rect(r, Rect2i(0, 0, 960, 540), Vector2i(960, 0))
		o.save_png(a[2].path_join(f))
	quit()
