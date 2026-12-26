extends Node3D
## Dev helper: one scene or model alone in plain light, from eyes given on the command line (much quicker than the whole world).
## `godot --path godot res://tools/look_scene.tscn -- --qa-look <out dir> <res path> "name:ex,ey,ez:tx,ty,tz" ...`

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	a = a.slice(a.find("--qa-look") + 1)
	var o: Node3D = (load(a[1]) as PackedScene).instantiate()
	add_child(o)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.35, 0.4, 0.5)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color.WHITE
	e.environment.ambient_light_energy = 0.5
	add_child(e)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.8, 0.5, 0)
	add_child(l)
	var c := Camera3D.new()
	c.near = 0.02
	add_child(c)
	c.make_current()
	for v in a.slice(2):
		var p: PackedStringArray = v.split(":")
		var f := func(s: String) -> Vector3: var q := s.split_floats(","); return Vector3(q[0], q[1], q[2])
		c.look_at_from_position(f.call(p[1]), f.call(p[2]))
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0].path_join(p[0] + ".png"))
	get_tree().quit()
