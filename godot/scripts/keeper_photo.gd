class_name KeeperPhoto
## The keeper's photo, as if they sat for it: head and shoulders (KeeperBody, so it is the body you play), a warm studio
## light against a dark backdrop, in a cream print border.
## The title's pick of keeper, and the wardrobe's mirror (`wear`: what to show it in; the `body` meta is the KeeperBody).
static func make(keeper: String, size := Vector2(78, 96), eye := Vector3(0, 1.53, 2.0), look := Vector3(0, 1.46, 0), wear = null) -> Control:
	var frame := _studio(size, eye, look)
	var body := _sit(frame, keeper, wear)
	body.rotation.y = PI + (0.28 if keeper == "f" else -0.28)   # three-quarter view, each turned toward the other
	frame.set_meta("body", body)
	return frame


## The credits' picture: two men for Kevin and Christian (the grandson twice, dressed apart), and Biscuit up in front of them, blinking
## at the camera.
static func family(size: Vector2) -> Control:
	var eye := Vector3(0, 1.5, 3.1)
	var frame := _studio(size, eye, Vector3(0, 1.31, 0))
	for side: float in [-1.0, 1.0]:
		var body := _sit(frame, "m", {"hat": "bobble", "coat": "green"} if side < 0.0 else {})
		body.position.x = side * 0.3
		body.rotation.y = PI - side * 0.2
	var cat := Sitter.new()
	cat.position = Vector3(0, 0.9, 0.5)
	cat.rotation.y = -PI / 2.0   # she faces +X; the camera is at +Z
	cat.camera = eye
	frame.get_meta("vp").add_child(cat)
	var items: Node = load("res://assets/models/items.gltf").instantiate()
	var stump := items.find_child("Item_stump", true, false) as Node3D   # the chopping stump under her, its top at her paws
	stump.owner = null
	stump.get_parent().remove_child(stump)
	items.free()
	stump.scale = Vector3.ONE * 0.8
	stump.position = cat.position - Vector3(0, 0.56 * 0.8, 0)
	frame.get_meta("vp").add_child(stump)
	return frame


static func _sit(frame: Control, keeper: String, wear) -> KeeperBody:
	var body := KeeperBody.new(null)
	body.keeper = keeper
	body.wear = wear
	frame.get_meta("vp").add_child(body)
	body.ready.connect(func(): body.head.rotation.x = -0.06)   # chin up a touch for the camera
	return body


## The frame and the lit, empty studio in it (the `vp` meta).
static func _studio(size: Vector2, eye: Vector3, look: Vector3) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PxPhoto"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := SubViewportContainer.new()
	box.stretch = true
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
	frame.set_meta("vp", vp)
	return frame


## Biscuit sitting still for a photo: her rig (cat_rig.gd), with none of her inn brain, like CarCat.
class Sitter extends Cat:
	var camera := Vector3.ZERO

	func _ready() -> void:
		rig = CatRig.new()
		add_child(rig.root)
		pose = "sit"

	func _process(dt: float) -> void:
		rig.animate(self, dt, Time.get_ticks_msec() / 1000.0, false, -1.0, 0.0, false)

	func _input(_e: InputEvent) -> void:
		pass

	func toast(_text: String) -> void:
		pass

	func inside() -> bool:
		return true

	func dist_player() -> float:
		return 9.0

	func busy() -> bool:
		return false

	func look_point() -> Variant:
		return camera
