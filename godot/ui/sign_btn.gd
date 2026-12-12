class_name SignBtn
extends Button
## The title's Continue: the Blender sign (`blender/build_title_sign.py` → `assets/models/title_sign.glb`), two pine planks
## hung on iron chains under the logo, with snow on top. It is drawn live in its own little 3D world behind the button, the
## word painted on the top plank and the run it continues on the lower one (Label3D), lit warm from the front.
## Animation: it sways on its chains at rest. Selected (focus or hover) it swings out with a creak, warms up and shakes a
## little snow off. Pressed, it gets a tug down on its chains and bounces back, and more snow falls.

const MODEL := preload("res://assets/models/title_sign.glb")
const WORD_Y := -0.465   ## the middle of the top plank (the chains' top ends are 0)
const SUB_Y := -0.66     ## the middle of the lower plank
const FRONT := 0.028     ## just proud of the planks' face

var sub := "":   ## the line on the lower plank; empty leaves it bare
	set(v):
		sub = v
		if _sub3:
			_sub3.text = v
var _word3: Label3D
var _sub3: Label3D
var _pivot: Node3D       ## the sign, swinging about its chains' top ends
var _lamp: OmniLight3D
var _snow: CPUParticles3D
var _sel := false
var _t := randf() * 10.0
var _swing := 0.0        ## sideways swing (radians) and its speed: a damped spring, kicked by select and press
var _swing_v := 0.0
var _drop := 0.0         ## how far the tug has pulled it down (m), with its spring
var _drop_v := 0.0
var _lit := 0.0


## `w`: the width on screen; the title passes the logo's, so the sign hangs centred under it.
func _init(word: String, w: float) -> void:
	text = word   # kept for focus, accessibility and the checks; the sign paints it in 3D
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(roundf(w), roundf(w * 0.62))   # the camera below frames 1.72 x 1.07 m: the board is 72% of the width
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var view := SubViewportContainer.new()
	view.stretch = true
	view.show_behind_parent = true
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 2.0   # drawn at twice the size and scaled down: the grain, chains and letters stay sharp
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.add_child(vp)
	_build_world(vp)
	focus_entered.connect(_set_sel.bind(true))
	focus_exited.connect(_set_sel.bind(false))
	mouse_entered.connect(grab_focus)
	pressed.connect(tug)


func _build_world(vp: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#3A4A6E")   # the night sky's blue in the shadows
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true   # soft contact shadow where straps, nails and snow meet the wood
	env.ssao_radius = 0.08
	env.ssao_intensity = 1.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var key := DirectionalLight3D.new()   # the porch light, warm, from the front right
	key.light_color = Color("#FFE4C8")
	key.light_energy = 0.7
	key.rotation_degrees = Vector3(-28, 24, 0)
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.directional_shadow_max_distance = 6.0   # the whole scene is a metre across: all the shadow map's detail on it
	vp.add_child(key)
	var rim := DirectionalLight3D.new()   # moonlight from behind, for the edges and the snow
	rim.light_color = Color("#9DB4E8")
	rim.light_energy = 0.5
	rim.rotation_degrees = Vector3(-20, 160, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 22.0
	cam.position = Vector3(0, -0.535, 2.75)   # the chains' top ends (y 0) on the top edge
	vp.add_child(cam)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_pivot.add_child(MODEL.instantiate())
	_word3 = _label(UiStyle.PIXEL, 160, 0.00078, Color("#F6EAD2"), WORD_Y)   # big glyphs at a small pixel size: crisp
	_word3.text = text
	_sub3 = _label(UiStyle.UI_800, 120, 0.00068, Color("#F2CF8A"), SUB_Y)
	_sub3.text = sub
	_lamp = OmniLight3D.new()   # warms the board when selected
	_lamp.light_color = Color("#FFB45A")
	_lamp.light_energy = 0.0
	_lamp.omni_range = 3.0
	_lamp.position = Vector3(0, -0.4, 1.4)
	_pivot.add_child(_lamp)
	_snow = CPUParticles3D.new()   # snow shaken off the top edge
	_snow.emitting = false
	_snow.one_shot = true
	_snow.amount = 40
	_snow.lifetime = 1.4
	_snow.explosiveness = 0.85
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(0.55, 0.01, 0.02)
	_snow.position = Vector3(0, -0.35, 0)
	_snow.direction = Vector3(0, 1, 0.4)
	_snow.spread = 40.0
	_snow.initial_velocity_min = 0.1
	_snow.initial_velocity_max = 0.35
	_snow.gravity = Vector3(0, -1.6, 0)
	_snow.damping_min = 0.6
	_snow.damping_max = 1.2
	_snow.scale_amount_min = 0.5
	_snow.scale_amount_max = 1.3
	var flake := SphereMesh.new()
	flake.radius = 0.006
	flake.height = 0.012
	flake.radial_segments = 6
	flake.rings = 3
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#F2F5FA")
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = fm
	_snow.mesh = flake
	_pivot.add_child(_snow)


func _label(font_path: String, size: int, px: float, col: Color, y: float) -> Label3D:
	var l := Label3D.new()
	l.font = UiStyle.font(font_path, size, 0.1 if font_path == UiStyle.PIXEL else 0.02)
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = Color("#3A2418")   # dark paint edge, like letters brushed on the board
	l.outline_size = roundi(size * 0.16)
	l.shaded = true   # lit with the board, so it reads as paint on the wood, not a sticker over it
	l.position = Vector3(0, y, FRONT)
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_pivot.add_child(l)
	return l


func _set_sel(on: bool) -> void:
	if on and not _sel and is_visible_in_tree():
		Sfx.play("creak_small", null, 0.25, 1.15, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX")
		_swing_v += 0.22 * (1.0 if randf() < 0.5 else -1.0)
		_puff(12)
	_sel = on


## Pressed: pulled down on its chains, then it springs back up and swings, and snow falls off.
func tug() -> void:
	_drop_v -= 0.45
	_swing_v += 0.12
	_puff(40)


func _puff(n: int) -> void:
	if _snow:
		_snow.amount = n
		_snow.restart()


func _process(dt: float) -> void:
	_t += dt
	dt = minf(dt, 0.05)
	_swing_v += (-_swing * 15.0 - _swing_v * 1.4) * dt   # a pendulum about 1.6 s long, a heavy board: it settles in a few swings
	_swing += _swing_v * dt
	_drop_v += (-_drop * 140.0 - _drop_v * 9.0) * dt
	_drop += _drop_v * dt
	_lit = move_toward(_lit, 1.0 if _sel else 0.0, dt * 4.0)
	if _pivot:
		if _word3.text != text:   # the title sets text (Continue or New game); the board paints it
			_word3.text = text
		_pivot.rotation = Vector3(sin(_t * 0.5) * 0.008, sin(_t * 0.37) * 0.012, sin(_t * 0.63) * 0.01 + _swing)   # a breath of wind at rest
		_pivot.position.y = _drop
		_lamp.light_energy = _lit * 0.18
