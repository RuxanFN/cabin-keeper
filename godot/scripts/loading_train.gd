class_name LoadingTrain
extends Control
## The loading screen's view (loading_screen.gd; docs/superpowers/specs/2026-12-24-loading-screen-train-design.md): the valley at
## night from the lookout as a picture, with the real train (valley_train.gd) crossing its bridge in a small world of its own, so it
## needs nothing of the valley loaded and rolls on through the swap to the game. The mask is where the train shows (black: the
## bridge's near edge is in front of it). Pictures and camera are taken in the game by tools/loading_art.gd.

const PICTURE := "res://assets/loading/valley.png"
const MASK := "res://assets/loading/valley_mask.png"
const DEPTH := "res://assets/loading/valley_depth.png"
const DATA := "res://assets/loading/valley.json"
const AMBIENT := Color(0.33, 0.37, 0.50)
const STEAM := Color(0.66, 0.66, 0.64, 0.8)   ## duller than in the valley: no haze lies over it here
const HEAD_START := 30.0      ## m the train's front is into the view as the screen comes up
const TAIL := 25.0            ## m past the view before it turns round: its steam leaves too
const ZOOM := 1.06            ## a very slow push in over ZOOM_SECS, then as slowly back, for ever: a long load never sees it stop
const ZOOM_SECS := 60.0
const BEAM := 60.0            ## m the headlight reaches
const WHISTLE_AT := 2.5       ## seconds in, once
const WHISTLE_DB := -20.0

var train: ValleyTrain
var _vp: SubViewport
var _cam: Camera3D
var _view: ColorRect
var _fov := 30.0
var _aspect := 1.0            ## the picture's
var _seen := Vector2.ZERO     ## the stretch of the track in view, m along it
var _whistle: AudioStreamPlayer
var _t := 0.0
var _last_us := Time.get_ticks_usec()


## Read what the view needs on worker threads while the title is up, so the screen comes up at once.
static func warm() -> void:
	for p in [PICTURE, MASK, DEPTH, "res://scripts/valley_train.gd"]:
		ResourceLoader.load_threaded_request(p)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var pic := load(PICTURE) as Texture2D
	_aspect = float(pic.get_width()) / pic.get_height()
	_fov = data.fov
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = get_viewport().msaa_3d
	_vp.scaling_3d_scale = Quality.scale()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var e := Environment.new()
	NightSky.three_look(e)
	e.glow_enabled = false   # it would light the see-through part
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = AMBIENT
	var we := WorldEnvironment.new()
	we.environment = e
	_vp.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(data.light)
	moon.light_energy = data.energy
	moon.light_specular = 1.0
	_vp.add_child(moon)
	moon.look_at_from_position(Vector3.ZERO, _v(data.light_to))
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_vp.add_child(_cam)
	_cam.look_at_from_position(_v(data.from), _v(data.to))
	train = ValleyTrain.new()
	train.show_only = true
	_vp.add_child(train)
	_steam()
	_view = ColorRect.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/loading_view.gdshader")
	m.set_shader_parameter("picture", pic)
	m.set_shader_parameter("train", _vp.get_texture())
	m.set_shader_parameter("mask", load(MASK))
	m.set_shader_parameter("depth", load(DEPTH))
	m.set_shader_parameter("noise", Fx.noise())
	m.set_shader_parameter("glow_taps", [0, 18, 36][Quality.level()])
	_view.material = m
	add_child(_view)
	for layer in SNOW:
		add_child(_snow(layer))
	_whistle = AudioStreamPlayer.new()
	_whistle.stream = load("res://assets/sfx/baked/train_whistle_0.wav")
	_whistle.volume_db = WHISTLE_DB
	_whistle.bus = "SFX"
	add_child(_whistle)
	_frame()
	_seen = _in_view()
	_cross(HEAD_START)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()   # the engine cuts dt short during the load
	var dt := minf((now - _last_us) / 1000000.0, 0.05)   # after a slow frame it goes on from where it was, no jump
	_last_us = now
	var was := _t
	_t += dt
	if was < WHISTLE_AT and _t >= WHISTLE_AT:
		_whistle.play()
	_frame()
	train.u += ValleyTrain.SPEED * dt
	if train.u > _way().y + train.length + TAIL:
		train.dir = -train.dir
		_cross(0.0)
	train.show_at()
	Fx.vapor_mat(train.steam).set_shader_parameter("tint", STEAM)
	var back: Vector3 = train.cars[0].node.basis.z   # the wind of its going carries the steam back along the train
	(train.steam.process_material as ParticleProcessMaterial).gravity = back * 0.28 + Vector3.UP * 0.05
	_light()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## The view's near and far end along the train's way.
func _way() -> Vector2:
	var total := train.track_s[-1]
	return _seen if train.dir > 0 else Vector2(total - _seen.y, total - _seen.x)


func _cross(into: float) -> void:
	train.start(false)
	train.u = _way().x + into
	train.show_at()
	train.steam.restart()


## Picture and camera to the window's shape and the zoom, the same for both, or the train would leave its bridge.
func _frame() -> void:
	var s := Vector2(get_viewport_rect().size)
	var px := Vector2i(get_viewport().get_visible_rect().size * get_viewport().get_screen_transform().get_scale())
	if _vp.size != px and px.x > 1 and px.y > 1:
		_vp.size = px
	var win := s.x / s.y
	var part := minf(1.0, _aspect / win) / lerpf(1.0, ZOOM, 0.5 - 0.5 * cos(_t * PI / ZOOM_SECS))   # of the picture's height
	var m := _view.material as ShaderMaterial
	m.set_shader_parameter("span", Vector2(win / _aspect, 1.0) * part)
	m.set_shader_parameter("wide", win)
	m.set_shader_parameter("time", _t)
	_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_fov) * 0.5) * part))


## Steam that spreads as it hangs back over the carriages and thins out to nothing, slower to go than the valley's.
func _steam() -> void:
	var p := train.steam
	p.windy = false
	p.lifetime = 9.0
	p.amount = 90 if Quality.level() == 0 else 130
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_curve = Fx.curve([Vector2(0, 0.25), Vector2(0.15, 0.8), Vector2(0.5, 1.7), Vector2(1, 3.0)])
	pm.color_ramp = Fx.ramp([0.0, 0.05, 0.35, 0.7, 1.0], [Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	Fx.vapor_mat(p).set_shader_parameter("erode", 0.35)


## Where the headlight and the carriages are on the screen, for the light they throw (loading_view.gdshader).
func _light() -> void:
	var total := train.track_s[-1]
	var at := train.u if train.dir > 0 else total - train.u   # the train's front and its end, m along the track
	var end := at - train.length * train.dir
	var out := minf(at - train.mouths.x, train.mouths.y - at)
	var eye := train.lamp.global_position
	var deck := func(s: float) -> Vector2: return _on_screen(train.point(clampf(s, train.mouths.x, train.mouths.y)))
	var m := _view.material as ShaderMaterial
	m.set_shader_parameter("lamp", _on_screen(eye))
	m.set_shader_parameter("lamp_to", _on_screen(train.point(clampf(at + BEAM * train.dir, 0.0, total)) + Vector3.UP * 0.6))
	m.set_shader_parameter("beam", smoothstep(0.0, 8.0, out))
	m.set_shader_parameter("tail", deck.call(end))
	m.set_shader_parameter("head", deck.call(at))
	m.set_shader_parameter("metre", 0.5 / tan(deg_to_rad(_cam.fov) * 0.5) / maxf(1.0, (_cam.global_transform.affine_inverse() * eye).z * -1.0))


## In window heights.
func _on_screen(p: Vector3) -> Vector2:
	return _cam.unproject_position(p) / float(_vp.size.y)


func _in_view() -> Vector2:
	var out := Vector2(INF, -INF)
	var wide := tan(deg_to_rad(_cam.fov) * 0.5) * size.x / size.y
	for s in range(int(train.mouths.x), int(train.mouths.y), 2):
		var p := _cam.global_transform.affine_inverse() * train.point(s)
		if p.z < 0.0 and absf(p.x) < -p.z * wide:
			out = Vector2(minf(out.x, s), maxf(out.y, s))
	return out


## Snow in three depths: fine and slow far off, large, soft and quick close by. [flakes, size, speed, alpha, softness]
const SNOW := [[220, 0.13, 17.0, 0.45, 0.3], [90, 0.27, 40.0, 0.6, 0.5], [16, 1.1, 88.0, 0.20, 1.0]]


func _snow(layer: Array) -> GPUParticles2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0 - layer[4] * 0.8, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 1.0 - layer[4] * 0.5), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 16
	tex.height = 16
	var s := get_viewport_rect().size
	var k := s.y / 720.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(s.x * 0.68, 1, 1)
	pm.direction = Vector3(0.28, 1, 0)
	pm.spread = 9.0
	pm.initial_velocity_min = layer[2] * 0.8 * k
	pm.initial_velocity_max = layer[2] * 1.25 * k
	pm.gravity = Vector3.ZERO
	pm.scale_min = layer[1] * 0.75 * k
	pm.scale_max = layer[1] * 1.3 * k
	pm.color = Color(0.84, 0.89, 1.0, layer[3])
	var p := GPUParticles2D.new()
	p.process_material = pm
	p.texture = tex
	p.lifetime = 760.0 / (layer[2] * 0.75)
	p.preprocess = p.lifetime
	p.amount = maxi(4, int(layer[0] * (0.5 if Quality.level() == 0 else 1.0) * maxf(1.0, s.x / s.y / 1.78)))
	p.position = Vector2(s.x * 0.4, -14.0 * k)
	p.visibility_rect = Rect2(-s * 2.0, s * 4.0)
	return p
