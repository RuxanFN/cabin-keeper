extends Node
## Takes the loading screen's picture of the valley (loading_screen.gd), again whenever the valley or its bridge changes:
## `godot --path godot --audio-driver Dummy --resolution 1280x720 -- --road --loading-art` (writes assets/loading/valley.png and
## valley.json, the camera and light it was taken with; then import). `--loading-art-test <dir>` saves small trial framings there.
## The picture's alpha is where the train shows: 0 where the bridge's near edge or a tree stands in front of the track.
## Added by world.gd.

const OUT := "res://assets/loading/"
const SIZE := Vector2i(5120, 2160)
const HOUR := 23.5
const WALL := 7.0   ## m over the rails that the mask looks: the train's height and the start of its steam
const VIEW := {"from": Vector3(0, 1.6, -1.2), "at": 230.0, "up": 4.4, "fov": 22.0}   ## from: in the lookout bench's space; at: m along the track, up: m over it

var _args := OS.get_cmdline_user_args()
var _train: ValleyTrain
var _vp: SubViewport
var _cam: Camera3D
var _ribbon: MeshInstance3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var i := _args.find("--loading-art-test")
	_run.call_deferred(_args[i + 1] if i >= 0 else "")


func _run(test: String) -> void:
	var road: Node3D = get_parent().road
	_train = road.get_node("ValleyTrain")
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
	_make_ribbon()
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
	_train._hold_at = 0.0   # no crossing starts
	_show(false)
	_ribbon.visible = false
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
	# the mask: a green wall on the track, seen behind what is in front of it, then through it
	_ribbon.visible = true
	var mat := _ribbon.material_override as ShaderMaterial
	var hid := await _shot()
	mat.shader = _wall(true)
	var all := await _shot()
	_ribbon.visible = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	bg.convert(Image.FORMAT_RGBA8)
	var box := _ribbon_box()
	print("loading art: shots taken, masking %s" % box)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var b := bg.get_pixel(x, y)
			var full := all.get_pixel(x, y).g - b.g
			var a := 1.0
			if full > 0.15:
				a = clampf((hid.get_pixel(x, y).g - b.g) / full, 0.0, 1.0)
			b.a = a
			bg.set_pixel(x, y, b)
	bg.save_png(OUT + "valley.png")
	var sun := get_tree().current_scene.find_child("Sun", true, false) as DirectionalLight3D
	var data := {"from": _v(_train.to_local(_cam.global_position)), "to": _v(_train.to_local(_cam.global_position - _cam.global_basis.z * 100.0)), "fov": v.fov,
		"light_to": _v(_train.global_basis.inverse() * -sun.global_basis.z), "light": sun.light_color.to_html(false), "energy": sun.light_energy}
	var f := FileAccess.open(OUT + "valley.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t") + "\n")
	print("loading art: ", data)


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


## Where the wall is in the picture: the only pixels to look at.
func _ribbon_box() -> Rect2i:
	var box := Rect2()
	for p in _train.track:
		for h in [0.0, WALL]:
			var at := _train.to_global(p + Vector3.UP * h)
			if _cam.is_position_behind(at):
				continue
			var q := _cam.unproject_position(at)
			box = Rect2(q, Vector2.ZERO) if box == Rect2() else box.expand(q)
	return Rect2i(box.grow(4.0)).intersection(Rect2i(Vector2i.ZERO, SIZE))


## A wall along the middle of the track, from the rails up.
func _make_ribbon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _train.track:
		st.add_vertex(p)
		st.add_vertex(p + Vector3.UP * WALL)
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = _wall(false)
	m.render_priority = 100   # after the clay, which is drawn as see-through
	_ribbon.material_override = m
	_ribbon.visible = false
	_ribbon.extra_cull_margin = 1000.0
	_train.add_child(_ribbon)


func _wall(through: bool) -> Shader:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never%s;\nvoid fragment() { ALBEDO = vec3(0.0, 0.8, 0.0); ALPHA = 1.0; }" % (", depth_test_disabled" if through else "")
	return s
