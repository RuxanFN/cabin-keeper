extends Node
## Takes the picture the splash's dive comes out on (scripts/menu_wait.gd), from where the menu's camera starts:
##   python tools/quiet_run.py godot_console --path . --audio-driver Dummy -- --title --menu-picture --weather steady|clear|blizzard
## Again after the cabin or its yard changes. The snow and the smoke are left out: those move.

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
	cam.global_transform = title._cam.global_transform
	cam.fov = MenuWait.LENS
	cam.attributes = title._cam.attributes
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var path := MenuWait.name_of(title.weather)
	vp.get_texture().get_image().save_webp(path, true, 0.95)
	print("menu picture saved to ", path)
	get_tree().quit()
