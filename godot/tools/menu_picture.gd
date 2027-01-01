extends Node
## Takes the picture the splash's dive comes out on (scripts/menu_wait.gd), from where the menu's camera starts:
##   python tools/quiet_run.py godot_console --path . --audio-driver Dummy -- --title --menu-picture --weather steady|clear|blizzard
## Again after the cabin or its yard changes (all three; each run also writes the depths they share, and both from five places along the drift). Then import. The snow and the smoke are left out: those move.

const SIZE := Vector2i(4608, 1920)   ## wide enough for 21:9 before the dive


func _ready() -> void:
	var title := get_parent()
	while not title.fill():   # the mountains behind the cabin come with the road
		await get_tree().process_frame
	title.set_process(false)
	title._drone.set_process(false)
	await title._drone.warm()   # as the splash leaves it
	await get_tree().create_timer(3.0).timeout
	title._drift(0.0)
	title._cam.fov = MenuWait.LENS
	for n: Node3D in title.find_children("*", "Snowfall", true, false) + title.find_children("ChimneySmoke", "", true, false):
		n.visible = false
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.world_3d = title.get_world_3d()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.use_debanding = true
	vp.positional_shadow_atlas_size = get_viewport().positional_shadow_atlas_size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = MenuWait.LENS
	cam.attributes = title._cam.attributes
	title.process_mode = Node.PROCESS_MODE_DISABLED   # nothing may move between the pictures
	process_mode = Node.PROCESS_MODE_ALWAYS
	for side in MenuWait.SIDES:
		cam.global_transform = MenuWait.view(MenuWait.phase(side))
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_webp(MenuWait.name_of(title.weather, side), true, 0.95)
	await _depths(vp, cam)
	print("menu pictures saved as ", MenuWait.name_of(title.weather))
	get_tree().quit()


## How far everything in the picture is, as 1 / metres: the shader (menu_wait.gdshader) moves the near things more.
func _depths(vp: SubViewport, cam: Camera3D) -> void:
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_debanding = false
	vp.use_hdr_2d = true   # straight numbers, not colours
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	cam.environment = env
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = texture(depth, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	ALBEDO = vec3(d <= 0.0 ? 0.0 : -v.w / v.z);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = Material.RENDER_PRIORITY_MAX
	var sheet := MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	sheet.material_override = mat
	sheet.extra_cull_margin = 16384.0
	cam.add_child(sheet)
	sheet.position.z = -1.0
	for side in MenuWait.SIDES:
		cam.global_transform = MenuWait.view(MenuWait.phase(side))
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RH)
		img.save_exr(MenuWait.DEPTH % MenuWait.SIDES[side], true)
