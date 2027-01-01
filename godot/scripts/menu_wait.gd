class_name MenuWait
extends Control
## Where the splash's dive comes out: the menu's own view, with its logo, while the real one loads behind it (curtain_show.gd draws it).
## A picture of the title for its weather (`-- --title --menu-picture`, tools/menu_picture.gd) with live snow over it, and "Loading" where
## the menu's first word will be. The live title then comes through from the same spot. It must not name a heavy script.
## The picture is not still (Kevin, 2026-12-31: "right now it's still"): with its depths (menu_depth*.exr) the shader shows it from where the
## menu's camera would be, which drifts to and fro; the chimney smokes, the lamps flicker, the stars twinkle and the northern lights move.

const PICTURE := "res://assets/splash/menu_%s%s.webp"
const HALF := 2              ## pictures to each side of the middle one, along the drift: what a roof or a post hides in one, the next has
const SIDES := {0: "", -2: "_l2", -1: "_l1", 1: "_r1", 2: "_r2"}
const DEPTH := "res://assets/splash/menu_depth%s.exr"   ## 1 / metres, the sky 0; the same for every weather
const LENS := 62.0           ## the picture's height, degrees: wider than the menu's, for the dive to come in from
const MENU_LENS := 52.0      ## title.gd _drift
const LOOK := Vector3(-4.5, 4.2, 0.0)        ## what the menu's camera looks at
const LEAN := {"clear": Vector3(0.065, 0.0, 0.009), "steady": Vector3(0.174, 0.0, 0.029), "blizzard": Vector3(0.86, 0.0, 0.144)}   ## how the title's wind pushes the smoke (ChimneySmoke._process)
const MOON := Vector3(-0.633, 0.482, 0.606)   ## where the title's moon stands
const MOON_COLOR := Color(0.616, 0.710, 0.902)
const MOON_ENERGY := 0.175
const AMBIENT := Color(0.10, 0.13, 0.22)
const SWAY := 0.25           ## how far along `eye` the picture drifts, both ways: the last pictures are taken there
const SWAY_RATE := 0.28      ## at its fastest as quick as the menu's own drift (title.gd _process)
const DIVE := 2.5            ## s the dive takes to come to rest
const SNOW := {"clear": Vector2(0.0, 0.0), "steady": Vector2(1.0, 12.0), "blizzard": Vector2(2.2, 260.0)}   ## how much, and the wind, px a second

var dive := -1.0             ## s since the splash let go of the picture; under 0 before
var _pic := TextureRect.new()
var _mat := ShaderMaterial.new()
var _logo := BiscuitLogo.new()
var _word := Control.new()
var _col := VBoxContainer.new()
var _tex: Texture2D
var _weather := ""
var _vp: SubViewport         ## the chimney's smoke, in a small world of its own
var _cam: Camera3D
var _smoking := 0.0
var _files := {}             ## side -> [picture, depths], until they are read
var _side := -99             ## the shader has this one's picture and the next one's
var _deep := false           ## they are in: the picture can move
var _t := 0.0


static func name_of(weather: String, side := 0) -> String:
	return PICTURE % [weather if weather else "steady", SIDES[side]]


## Where the menu's camera is, `t` along its slow drift in front of the cabin, between the pines beside the gate.
static func eye(t: float) -> Vector3:
	return Vector3(3.8 + sin(t) * 1.6, 3.3 + sin(t * 0.7) * 0.25, 16.6 - sin(t * 1.3) * 0.9)


## Where along `eye` picture `side` is taken.
static func phase(side: int) -> float:
	return SWAY * side / HALF


static func view(t: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, eye(t)).looking_at(LOOK, Vector3.UP)


## How far along `eye` the picture is now, and which way it is going: the live menu goes on from there.
func drift() -> float:
	return SWAY * sin(maxf(0.0, dive) * SWAY_RATE) if _deep else 0.0


func way() -> float:
	return 1.0 if cos(maxf(0.0, dive) * SWAY_RATE) >= 0.0 else -1.0


## `saved`: there is a game to go on with, which makes the menu longer (title.gd _refresh_main).
func _init(weather: String, saved: bool) -> void:
	_weather = weather if weather else "steady"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture = load(name_of(weather)) if ResourceLoader.exists(name_of(weather)) else _plain()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mat.shader = load("res://shaders/menu_wait.gdshader")
	var snow: Vector2 = SNOW[weather if weather else "steady"]
	_mat.set_shader_parameter("snow", snow.x)
	_mat.set_shader_parameter("wind", snow.y)
	_mat.set_shader_parameter("aurora", 1.0 if weather == "clear" else 0.0)
	for side in SIDES:
		_files[side] = [name_of(weather, side), DEPTH % SIDES[side]]
	if _files.values().all(func(f): return ResourceLoader.exists(f[0]) and ResourceLoader.exists(f[1])):   # else the picture stands still
		for f in _files.values():
			for path in f:
				ResourceLoader.load_threaded_request(path)
		_mat.set_shader_parameter("lens", tan(deg_to_rad(LENS / 2.0)))
	_pic.material = _mat
	add_child(_pic)
	add_child(UiStyle.title_shade())
	_col.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_col.add_theme_constant_override("separation", 0)
	add_child(_col)
	_col.add_child(_logo)
	_col.add_child(Control.new())
	var words := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer   # the menu's, unseen: they only keep its height
	words.self_modulate.a = 0.0
	_col.add_child(words)
	for i in 6 if saved else 5:
		var b := MenuWord.new("")
		b.note = "-" if saved and i == 0 else ""
		b.self_modulate.a = 0.0
		words.add_child(b)
	_word.draw.connect(_loading)
	_word.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	words.get_child(0).add_child(_word)
	_word.modulate.a = 0.0
	_logo.modulate.a = 0.0


## Only the night, where the picture is not there (the files were updated and Godot has not imported them yet).
static func _plain() -> Texture2D:
	var img := Image.create_empty(24, 10, false, Image.FORMAT_RGB8)
	img.fill(Boot.NIGHT)
	return ImageTexture.create_from_image(img)


func _process(dt: float) -> void:
	_t += dt
	_mat.set_shader_parameter("t", _t)
	if dive >= 0.0:
		dive += dt
		_logo.modulate.a = smoothstep(1.0, 1.6, dive)
		_word.modulate.a = smoothstep(1.3, 1.9, dive)
		if _deep:
			_look()
	elif not _deep:
		_read()
	var u := minf(1.0, maxf(0.0, dive) / DIVE)
	var near := tan(deg_to_rad(LENS / 2.0)) / tan(deg_to_rad(MENU_LENS / 2.0))
	var k := lerpf(1.0, near, 1.0 - pow(1.0 - u, 2.6))
	var art := _pic.texture.get_size()
	var s := art * maxf(size.y * k / art.y, size.x / art.x)   # a screen wider than the picture shows less of its height
	_pic.size = s
	_pic.position = (size - s) * 0.5
	BiscuitLogo.place(_col, _logo, _col.get_child(1), _col.get_child(2).get_children(), size)
	_word.queue_redraw()
	if _vp:
		_smoking = minf(1.0, _smoking + dt)
		_mat.set_shader_parameter("smoking", _smoking)
		var px := Vector2i(size / 2.0)   # soft, so half the size will do
		if _vp.size != px and px.x > 1 and px.y > 1:
			_vp.size = px
		_cam.global_transform = view(drift())
		_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(LENS / 2.0)) * size.y / s.y))


## The cabin's own smoke. Its script names others, so the curtain asks for it once no other thread is compiling any.
func light_fire() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var e := Environment.new()
	SkyLook.three_look(e)
	e.tonemap_exposure = 1.35   # title.gd
	e.glow_enabled = false   # it would light the see-through part
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = AMBIENT
	var we := WorldEnvironment.new()
	we.environment = e
	_vp.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = MOON_COLOR
	moon.light_energy = MOON_ENERGY
	_vp.add_child(moon)
	moon.look_at_from_position(MOON, Vector3.ZERO)
	_cam = Camera3D.new()
	_vp.add_child(_cam)
	var fire := Node3D.new()
	_vp.add_child(fire)
	var puffs: GPUParticles3D = load("res://scripts/chimney_smoke.gd").chimney(fire)
	puffs.windy = false
	puffs.remove_from_group("chimney_smoke")   # no hearth to ask here
	puffs.process_material.gravity = LEAN[_weather]
	puffs.preprocess = puffs.lifetime
	puffs.restart()
	_mat.set_shader_parameter("smoke", _vp.get_texture())


## The pictures are read while the film plays; the dive begins without them if they are late.
func _read() -> void:
	for f in _files.values():
		for path in f:
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
				return
	_deep = true
	for side in SIDES:
		_files[side] = _files[side].map(func(path): return ResourceLoader.load_threaded_get(path))
	_mat.set_shader_parameter("deep", true)
	_look()


## The view from where the drift is now, out of the two pictures it is between.
func _look() -> void:
	var at := drift() / SWAY * HALF
	var side := clampi(floori(at), -HALF, HALF - 1)
	if side != _side:
		_side = side
		for i in 2:
			_mat.set_shader_parameter(["picture1", "picture2"][i], _files[side + i][0])
			_mat.set_shader_parameter(["depths1", "depths2"][i], _files[side + i][1])
	for i in 2:
		var move := view(phase(side + i)).affine_inverse() * view(drift())
		_mat.set_shader_parameter(["turn1", "turn2"][i], move.basis)
		_mat.set_shader_parameter(["move1", "move2"][i], move.origin)
	var mid := view(0.0).affine_inverse() * view(drift())
	_mat.set_shader_parameter("turn", mid.basis)
	_mat.set_shader_parameter("move", mid.origin)
	_mat.set_shader_parameter("share", at - side)


## "Loading" and its dots, one after another.
func _loading() -> void:
	var p := PixelUi.px()
	if _tex == null:
		_tex = PixelUi.big_letters("Loading", PixelUi.CREAM, PixelUi.CREAM_HI, PixelUi.OUTLINE)
	var row := MenuWord.step(MenuWord.screen().y)
	var at := Vector2(floorf(BiscuitLogo.SIZE.x / 2.0), floorf(row / 2.0)) - Vector2(floorf((_tex.get_width() / p + 20) / 2.0), MenuWord.LETTERS / 2)
	_word.draw_texture(_tex, at * p)
	for i in 3:
		if fmod(_t, 2.0) > (i + 1) * 0.5:
			var d := at + Vector2(_tex.get_width() / p + 3 + i * 6, MenuWord.LETTERS - 5)
			_word.draw_rect(Rect2(d * p, Vector2(4, 4) * p), PixelUi.OUTLINE)
			_word.draw_rect(Rect2((d + Vector2.ONE) * p, Vector2(2, 2) * p), PixelUi.CREAM)
