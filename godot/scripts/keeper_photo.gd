class_name KeeperPhoto
## The keeper's photo, as if they sat for it: head and shoulders (KeeperBody, so it is the body you play), a warm studio
## light against a dark backdrop, in a cream print border.
## The title's pick of keeper, and the wardrobe's mirror (`wear`: what to show it in; the `body` meta is the KeeperBody).
static func make(keeper: String, size := Vector2(78, 96), eye := Vector3(0, 1.53, 2.0), look := Vector3(0, 1.46, 0), wear = null) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PxPhoto"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := SubViewportContainer.new()
	box.stretch = true
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.resized.connect(func(): box.stretch_shrink = PixelUi.px())   # drawn at one pixel per art pixel
	PixelUi.fit(box, size)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.look_at_from_position(eye, look, Vector3.UP)
	var key := DirectionalLight3D.new()   # warm key from the front left
	key.light_color = Color(1, 0.84, 0.66)
	key.light_energy = 1.25
	key.rotation = Vector3(-0.35, -0.55, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()   # a cool edge from behind, so the hair stands off the backdrop
	rim.light_color = Color(0.6, 0.7, 1.0)
	rim.light_energy = 1.1
	rim.rotation = Vector3(-0.25, 2.5, 0)
	vp.add_child(rim)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#3B2A24")   # the studio's brown backdrop
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.45, 0.38, 0.36)
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(we)
	var body := KeeperBody.new(null)
	body.keeper = keeper
	body.wear = wear
	vp.add_child(body)
	body.rotation.y = PI + (0.28 if keeper == "f" else -0.28)   # three-quarter view, each turned toward the other
	box.ready.connect(func(): body.head.rotation.x = -0.06)   # chin up a touch for the camera
	frame.set_meta("body", body)
	return frame
