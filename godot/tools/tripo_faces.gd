extends Node3D
## Front renders of every Tripo head, flat lit (the painted colour only), for tools/tripo/find_faces.py to find the painted
## eyes and smile in. Run: godot_console --path . --audio-driver Dummy res://tools/tripo_faces.tscn -- --people-shots <dir>
## Writes <dir>/<key>.png (PX square, orthographic, SIZE m tall, centred at the head joint + UP) and <dir>/heads.txt.
const PX := 600
const SIZE := 0.75
const UP := 0.2


func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args().slice(1)[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var stage := Node3D.new()
	vp.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(1, 0, 1)
	stage.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SIZE
	cam.near = 0.05
	cam.far = 10.0
	vp.add_child(cam)
	await get_tree().process_frame
	var lines := []
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if not f.ends_with(".glb"):
			continue
		var key := f.get_basename()
		var g := Guest.new()
		g.data = {"look": {"coat": 0x3F5E4A, "tripo": key}, "key": key, "name": key}
		stage.add_child(g)
		g.build()
		g.visible = true
		for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
			var m := mi.get_active_material(0) as StandardMaterial3D
			if m and m.albedo_texture and mi.skin:
				var u := StandardMaterial3D.new()
				u.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				u.albedo_texture = m.albedo_texture
				mi.material_override = u
			else:
				mi.visible = false   # the lids and mouth this tool is placing
		g.head.rotation = Vector3.ZERO   # the head at rest: the lids are placed on the head's rest pose
		g.torso.rotation = Vector3.ZERO
		var hy: float = g.skin._rel(g.head).origin.y
		cam.position = Vector3(0, hy + UP, 3.0)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png(dir.path_join(key + ".png"))
		lines.append("%s\t%f" % [key, hy])
		g.free()
	var fa := FileAccess.open(dir.path_join("heads.txt"), FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n")
	fa.close()
	get_tree().quit()
