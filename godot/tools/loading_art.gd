extends Node
## Takes the loading screen's picture of the valley (loading_screen.gd), again whenever the valley or its bridge changes:
## `godot --path godot --audio-driver Dummy --resolution 1280x720 -- --road --loading-art` (writes assets/loading/valley.png,
## valley_depth.png, how far off everything is, and valley.json, the camera and light it was taken with; then import). `--loading-art-test <dir>` saves small trial framings there.
## valley_mask.png is where the train shows: black where the bridge's near edge or a tree stands in front of the track.
## Added by world.gd.

const OUT := "res://assets/loading/"
const SIZE := Vector2i(5120, 2160)
const HOUR := 23.5
const STEPS := 24
const VIEW := {"from": Vector3(0, 1.6, -1.2), "at": 230.0, "up": 4.4, "fov": 22.0}   ## from: in the lookout bench's space; at: m along the track, up: m over it

var _args := OS.get_cmdline_user_args()
var _train: ValleyTrain
var _vp: SubViewport
var _cam: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var i := _args.find("--loading-art-test")
	_run.call_deferred(_args[i + 1] if i >= 0 else "")


func _run(test: String) -> void:
	var road: Node3D = get_parent().road
	_train = road.get_node("ValleyTrain")
	_train.bridge_lights.material_override.set_shader_parameter("size_px", 11.0)   # sized for a screen: lost in a picture this large
	GameState.n.event = ""
	NightClock.hold = HOUR
	NightSky.cloud_hold = 0.0
	_vp = SubViewport.new()
	_vp.world_3d = get_viewport().world_3d
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.size = SIZE / 4 if test else SIZE
	add_child(_vp)
	get_viewport().disable_3d = true   # a second view of it all costs gigabytes at this size
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_vp.add_child(_cam)
	print("loading art: up at %d ms" % Time.get_ticks_msec())
	await get_tree().create_timer(5.0).timeout   # the road's pieces, the people, the sky's radiance
	for p in road.find_children("*", "GPUParticles3D", true, false) + get_tree().current_scene.find_children("*", "GPUParticles3D", true, false):
		if not _train.is_ancestor_of(p):
			p.visible = false   # smoke and snow would stand still in a picture
	for f in get_tree().root.find_children("*", "Snowfall", true, false):
		f.visible = false
	var views: Array = [VIEW]
	if test:
		views = []
		for at in [230.0, 330.0]:
			for fov in [22.0, 34.0]:
				views.append({"from": VIEW.from, "at": at, "up": fov * 0.2, "fov": fov})
	for k in views.size():
		await _take(road, views[k], test, k)
	get_tree().quit()


func _take(road: Node3D, v: Dictionary, test: String, k: int) -> void:
	var bench: Transform3D = road.props_at["bench"][0]
	_cam.fov = v.fov
	var from := road.to_global(bench.origin + Vector3.UP * v.from.y + bench.basis.z * v.from.z)
	_cam.look_at_from_position(from, _train.to_global(_train.point(v.at)) + Vector3.UP * v.up)
	var main := get_viewport().get_camera_3d()
	main.global_transform = _cam.global_transform   # what scripts show by distance goes by it
	_train._light()
	_train.set_process(false)   # no crossing starts
	var env := get_viewport().world_3d.environment   # all for things close by, and gigabytes at this size
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	_show(false)
	var bg := await _shot()
	if test:
		_train.u = v.at + 27.0
		_show(true)
		_train.steam.restart()
		for i in 40:   # a trail behind it
			_train.u += 0.5
			_train._place()
			await get_tree().process_frame
		(await _shot()).save_png(test.path_join("view_%d.png" % k))
		print("view %d: %s" % [k, v])
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	bg.convert(Image.FORMAT_RGB8)
	bg.save_png(OUT + "valley.png")
	var e := Environment.new()   # no tonemap, glow or fog over the two maps
	e.background_mode = Environment.BG_COLOR
	_cam.environment = e
	# white, less a wall on the track, plus as much of that wall as nothing stands in front of
	var white := _plane(100.0, 1.0, "depth_test_disabled", 100)
	_ribbon("blend_sub, depth_test_disabled", 101)
	_ribbon("blend_add", 102)
	await _save("valley_mask.png", SIZE)
	# distance as a grey: planes across the view, each adding its share where nothing stands in front of it, on black: 160 m is black,
	# the sky white (the depth texture has no use here: it is copied before the mountains are drawn)
	_train.find_children("Wall*", "MeshInstance3D", false, false).map(func(w): w.visible = false)
	white.visible = false
	_plane(100.0, 0.0, "depth_test_disabled", 100)
	for i in STEPS:
		_plane(3900.0 if i == STEPS - 1 else 160.0 * pow(10.0, float(i) / (STEPS - 2)), 1.0 / STEPS, "blend_add", 101)
	await _save("valley_depth.png", SIZE / 2)
	var sun := get_tree().current_scene.find_child("Sun", true, false) as DirectionalLight3D
	var data := {"from": _v(_train.to_local(_cam.global_position)), "to": _v(_train.to_local(_cam.global_position - _cam.global_basis.z * 100.0)), "fov": v.fov,
		"light_to": _v(_train.global_basis.inverse() * -sun.global_basis.z), "light": sun.light_color.to_html(false), "energy": sun.light_energy}
	var f := FileAccess.open(OUT + "valley.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t") + "\n")
	print("loading art: ", data)


func _save(file: String, size: Vector2i) -> void:
	var img := await _shot()
	img.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_L8)
	img.save_png(OUT + file)


## A sheet of one grey across the whole view, `at` m off.
func _plane(at: float, grey: float, mode: String, order: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(at, at) * 3.0
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _flat(grey, mode, order)
	mi.position.z = -at
	_cam.add_child(mi)
	return mi


func _flat(grey: float, mode: String, order: int) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, %s;\nvoid fragment() { ALBEDO = vec3(%f); ALPHA = 1.0; }" % [mode, grey]
	var m := ShaderMaterial.new()
	m.shader = s
	m.render_priority = order   # after the clay, which is drawn as see-through
	return m


func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _show(on: bool) -> void:
	for c in _train.cars:
		c.node.visible = on
	_train.steam.visible = on
	if on:
		_train._place()


func _shot() -> Image:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return _vp.get_texture().get_image()


## A wall along the middle of the track, from the rails up.
func _ribbon(mode: String, order: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _train.track:
		st.add_vertex(p)
		st.add_vertex(p + Vector3.UP * 30.0)
	var w := MeshInstance3D.new()
	w.name = "Wall%d" % order
	w.mesh = st.commit()
	w.material_override = _flat(1.0, mode, order)
	w.extra_cull_margin = 1000.0
	_train.add_child(w)
