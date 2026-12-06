class_name NightSky
extends Node
## 1.0's "The sky by the hour" (`updateSky`) and the light the inn gives off at night. Add one to a scene that has a
## `WorldEnvironment` and a `DirectionalLight3D` called "Sun" (mountain_inn, mountain_road): it swaps the environment's sky for
## shaders/sky.gdshader and each frame sets the hour's sky colours, the moon or sun light, ambient and fog from
## `NightClock.sky_hour()`. If the scene has the inn (`Inn`), it also drives the wall clock's hands, the glow in the windows
## and the light they throw on the snow, from `GameState.n.fire`. The hearth's own light stays with the fire (port PR 5):
## it can use `fire_flicker(t)`.
## The weather is `Fire.storm()` (it reads the night's event); the door sign is night_flow.gd's.

## 1.0 SKY_KEYS: hour, zenith, horizon.
const SKY_KEYS := [
	[14.0, 0x6f9fd3, 0xd8e4ee], [16.5, 0x5a84ba, 0xe9c9a4], [17.6, 0x34508a, 0xe59a72], [18.6, 0x1c2c5c, 0x6a5878],
	[20.0, 0x0f1a3c, 0x26365c], [22.0, 0x0a1230, 0x17233f], [25.5, 0x05090f, 0x0c1427], [28.5, 0x0a1330, 0x1c2846],
	[29.4, 0x1c2e58, 0x5c5878], [30.0, 0x34528a, 0xd98f74], [30.6, 0x5784bc, 0xf0b68a], [31.5, 0x6f9fd3, 0xe8d4b8],
	[33.0, 0x7fb0e0, 0xdfe8ee]]
const MOON_LIGHT := Color(0x9db5e6ff)
const SUN_LOW := Color(0xffb784ff)
const SUN_HIGH := Color(0xfff1dcff)
const HEMI_NIGHT := Color(0x34446aff)
const HEMI_DAY := Color(0xa8c0deff)
const MOON_K := 0.36    ## Godot light energy per 1.0 intensity (tuned by eye)
const SUN_K := 0.8
const AMBIENT_K := 0.45
const SPILL_AT := Vector3(-0.1, 1.35, 3.75)   ## 1.0 windowSpill, in the inn's space
const FILL_AT := Vector3(0.0, 2.2, 0.5)       ## 1.0 roomFill

static var cloud_hold := -1.0   ## 1.0 SKY.cloud: >= 0 overrides the weather (tests, the title)

var env: Environment
var sun: DirectionalLight3D
var inn: Node3D
var top := Color.BLACK        ## the current zenith and horizon, linear, for tests
var hor := Color.BLACK
var sun_dir := Vector3.UP
var moon_dir := Vector3.UP
var _mat: ShaderMaterial
var _glow: StandardMaterial3D
var _spill: OmniLight3D
var _fill: OmniLight3D
var _hour_hand: Node3D
var _min_hand: Node3D
var _pendulum: Node3D
var _t := 0.0


func _ready() -> void:
	var host := get_parent()
	env = (host.get_node("WorldEnvironment") as WorldEnvironment).environment
	sun = host.get_node("Sun")
	inn = host.find_child("Inn", true, false)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	grade(env, sun)
	GameState.n["live"] = true
	add_child(Film.new())   # 1.0 film pass: grain, vignette, warm shadows (port PR 23)
	if inn:
		_build_inn_lights()
	update_sky(0.0)
	var args := OS.get_cmdline_user_args()
	if "--sky-shots" in args:
		_shots.call_deferred(args[args.find("--sky-shots") + 1])


## The Godot render look shared by every outdoor scene (and the title): contact shade, firelight bounce, glow on the hot
## things only, a thin volumetric haze the lamps and windows glow through, and tight moon shadows near the keeper.
static func grade(e: Environment, key: DirectionalLight3D) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.9
	e.ssao_enabled = true            # grounds furniture, logs, boots and pines in the snow
	e.ssao_radius = 0.9
	e.ssao_intensity = 1.8
	e.ssao_power = 1.4
	e.ssao_detail = 0.6
	e.ssao_light_affect = 0.15
	e.ssil_enabled = true            # the fire's light bounces off the floor and log walls
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.9
	e.ssil_normal_rejection = 0.8
	e.sdfgi_enabled = true           # real bounce: the hearth warms the whole room, the lit snow lifts the porch's underside
	e.sdfgi_use_occlusion = true     # the log walls are thick, but keep the night sky out of the room
	e.sdfgi_cascades = 4
	e.sdfgi_min_cell_size = 0.15
	e.sdfgi_bounce_feedback = 0.6
	e.sdfgi_energy = 1.35
	e.sdfgi_normal_bias = 1.1
	e.glow_enabled = true            # only what is brighter than lit snow blooms: flames, bulbs, lit windows, lanterns
	e.glow_normalized = true
	e.glow_intensity = 0.9
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.85
	e.glow_hdr_scale = 1.6
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for i in 7:
		e.set_glow_level(i, [0.0, 0.6, 1.0, 0.8, 0.5, 0.0, 0.0][i])
	e.volumetric_fog_enabled = true  # a faint cold haze: light shafts round the porch lamp, depth between the tree rows
	e.volumetric_fog_density = 0.006
	e.volumetric_fog_albedo = Color(0.82, 0.86, 1.0)
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 48.0
	e.volumetric_fog_detail_spread = 1.6
	e.volumetric_fog_ambient_inject = 0.25
	e.volumetric_fog_sky_affect = 0.0
	e.volumetric_fog_temporal_reprojection_amount = 0.92
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 0.94   # the warm room ran hot and orange; a touch less keeps the reds as wood, not paint
	if key:
		key.shadow_enabled = true
		key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		key.directional_shadow_max_distance = 60.0
		key.directional_shadow_split_1 = 0.06
		key.directional_shadow_split_2 = 0.16
		key.directional_shadow_split_3 = 0.4
		key.directional_shadow_blend_splits = true
		key.directional_shadow_fade_start = 0.85
		key.shadow_bias = 0.04
		key.shadow_normal_bias = 1.2
		key.shadow_blur = 1.4
		key.light_angular_distance = 0.6   # soft penumbra under the eaves and the pines
		key.light_volumetric_fog_energy = 0.6


## `-- --inn --sky-shots <dir>`: the yard at dusk, midnight and dawn, and the hearth room at midnight, then quits.
func _shots(dir: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 70
	add_child(cam)
	cam.make_current()
	var views := [
		["sky_dusk.png", 18.9, Vector3(9, 2.2, 17), Vector3(1, 2.5, 4)],
		["sky_midnight.png", 24.0, Vector3(9, 2.2, 17), Vector3(1, 3.5, 4)],
		["sky_dawn.png", 29.6, Vector3(9, 2.2, 17), Vector3(1, 2.5, 4)],
		["sky_midnight_stars.png", 26.0, Vector3(3, 1.6, 12), Vector3(-6, 12, -10)],
		["sky_inn_midnight.png", 24.0, Vector3(0.6, 1.6, 0.6), Vector3(-2.5, 1.9, -2.9)],
	]
	for v in views:
		NightClock.hold = v[1]
		cam.look_at_from_position(v[2], v[3])
		for i in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(v[0]))
		print("saved ", v[0])
	NightClock.hold = -1.0
	get_tree().quit()


func _process(dt: float) -> void:
	_t += dt
	GameState.n["live"] = true   # a fresh night (GameState.fresh_night) starts the clock again as long as a scene with sky is up
	update_sky(_t)
	if inn:
		_update_inn(_t)
		_frost_step(dt)


# ---------- the sky ----------

static func sun_direction(h: float) -> Vector3:   # up at 6 on the left (east) of the yard, down at 6 on the right
	var a := (h - 12.0) / 24.0 * TAU
	return Vector3(sin(a), cos(a) * 0.9 + 0.02, 0.15).normalized()


static func moon_direction(h: float) -> Vector3:   # rises about 7 PM, highest about 1 AM, sets about 7 AM
	var k := clampf((h - 19.0) / 12.0, -0.1, 1.1)
	var a := (k - 0.5) * 3.2
	var e := sin(k * PI) * 1.0 - 0.06
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e) * 0.8 + 0.25).normalized()


## 1.0 skyColors(): lerped in linear space, like three.js did.
static func sky_colors(h: float) -> Array:
	var i := 0
	while i < SKY_KEYS.size() - 2 and SKY_KEYS[i + 1][0] < h:
		i += 1
	var a: Array = SKY_KEYS[i]
	var b: Array = SKY_KEYS[i + 1]
	var k := clampf((h - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var lin := func(hex: int) -> Color: return Color.hex((hex << 8) | 0xff).srgb_to_linear()
	return [lin.call(a[1]).lerp(lin.call(b[1]), e), lin.call(a[2]).lerp(lin.call(b[2]), e)]


## 1.0 skyCloud(): the storm's number, and freezing fog is all cloud.
static func cloud() -> float:
	if cloud_hold >= 0.0:
		return cloud_hold
	var fog: bool = GameState.n.get("event", "") == "fog"
	return clampf((Fire.storm() - 0.28) / 0.5, 0.0, 1.0) * (1.0 if fog else 0.92) + (0.3 if fog else 0.0)


func update_sky(t: float) -> void:
	var h := NightClock.sky_hour()
	var cl := clampf(cloud(), 0.0, 1.0)
	var c := sky_colors(h)
	top = c[0]
	hor = c[1]
	# overcast: the sky goes to a flat grey of the same brightness
	var gt := top.r * 0.3 + top.g * 0.55 + top.b * 0.15
	var gh := hor.r * 0.3 + hor.g * 0.55 + hor.b * 0.15
	top = top.lerp(Color(gt * 1.05, gt * 1.1, gt * 1.25), cl * 0.8)
	hor = hor.lerp(Color(gh * 1.15, gh * 1.18, gh * 1.3), cl * 0.85)
	sun_dir = sun_direction(h)
	moon_dir = moon_direction(h)
	var glow := clampf(1.0 - absf(sun_dir.y + 0.02) * 5.0, 0.0, 1.0) * 0.85 * (1.0 - cl * 0.7)   # dusk and dawn colour round the sun
	_mat.set_shader_parameter("uTop", Vector3(top.r, top.g, top.b))
	_mat.set_shader_parameter("uHor", Vector3(hor.r, hor.g, hor.b))
	_mat.set_shader_parameter("uSun", sun_dir)
	_mat.set_shader_parameter("uMoon", moon_dir)
	_mat.set_shader_parameter("uGlow", Vector3(1.0, 0.55, 0.32) * glow)
	_mat.set_shader_parameter("uPhase", NightClock.moon_phase())
	_mat.set_shader_parameter("uCloud", cl)
	_mat.set_shader_parameter("uTimeS", t)
	_mat.set_shader_parameter("uRot", h / 24.0 * TAU)
	env.fog_light_color = hor.linear_to_srgb()
	# the key light: the moon by night, the sun from first light
	var day := smoothstep(-0.12, 0.3, sun_dir.y)
	var m_up := smoothstep(-0.04, 0.12, moon_dir.y)
	var m_i := 0.55 * (0.6 + 0.4 * NightClock.moon_illum()) * (0.35 + 0.65 * m_up) * (1.0 - cl * 0.35)
	var s_i := 1.7 * day * (1.0 - cl * 0.55)
	var use_sun := s_i > m_i
	var dir := sun_dir if use_sun else moon_dir
	if dir.y < 0.08:
		dir = Vector3(dir.x, 0.08, dir.z).normalized()   # never quite along the ground: the shadows stay sane
	sun.look_at_from_position(dir * 30.0, Vector3.ZERO, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = SUN_LOW.lerp(SUN_HIGH, smoothstep(0.05, 0.5, sun_dir.y)) if use_sun else MOON_LIGHT
	sun.light_energy = m_i * MOON_K if not use_sun else s_i * SUN_K
	env.ambient_light_color = HEMI_NIGHT.lerp(HEMI_DAY, day)
	env.ambient_light_energy = (0.42 + day * 0.75) * AMBIENT_K


## 1.0's firelight flicker factor (~0.82 +/- 0.15), for the fire's own light.
static func fire_flicker(t: float) -> float:
	return 0.82 + sin(t * 11.3) * 0.06 + sin(t * 7.1 + 1.0) * 0.07 + sin(t * 23.7) * 0.03 + (randf() - 0.5) * 0.06


# ---------- the inn: clock hands, window light ----------

func _build_inn_lights() -> void:
	_hour_hand = inn.find_child("ClockHour", true, false)
	_min_hand = inn.find_child("ClockMin", true, false)
	_pendulum = inn.find_child("ClockPendulum", true, false)
	_glow = StandardMaterial3D.new()   # 1.0 windowGlowMat: additive orange over the glass, seen from outside
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for w in inn.find_children("Window_*", "Node3D", true, false):
		var glass := w.get_node_or_null("Glass") as MeshInstance3D
		if glass == null:
			continue
		var out := glass.global_basis.z.normalized()   # the quad faces +Z of its own frame: outwards for all three windows
		var wall_out := (glass.global_position - inn.global_position)
		if out.dot(Vector3(wall_out.x, 0, wall_out.z)) < 0.0:
			out = -out
		var gl := MeshInstance3D.new()
		gl.name = "Glow"
		gl.mesh = glass.mesh
		gl.material_override = _glow
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(gl)
		gl.global_position = glass.global_position + out * 0.15
		gl.global_basis = glass.global_basis if out.dot(glass.global_basis.z) > 0.0 else glass.global_basis.rotated(Vector3.UP, PI)
	_spill = OmniLight3D.new()
	_spill.name = "WindowSpill"
	_spill.light_color = Color(1.0, 0.6, 0.31)
	_spill.omni_range = 6.5
	_spill.shadow_enabled = false
	_spill.position = SPILL_AT
	inn.add_child(_spill)
	_fill = OmniLight3D.new()
	_fill.name = "RoomFill"
	_fill.light_color = Color(1.0, 0.76, 0.56)
	_fill.omni_range = 9.0
	_fill.position = FILL_AT
	inn.add_child(_fill)


func _update_inn(t: float) -> void:
	var fire := clampf(float(GameState.n.get("fire", 0.0)) / 100.0, 0.0, 1.0)
	var soft := 0.86 + sin(t * 2.3) * 0.05 + sin(t * 5.1 + 1.3) * 0.035 + sin(t * 0.63) * 0.05   # from outside the windows breathe slowly
	_glow.albedo_color = Color(1.0, 0.64, 0.34, (0.05 + fire * 0.26) * soft)
	_spill.light_energy = (0.25 + fire * 1.7) * soft * 0.6
	_fill.light_energy = (0.45 + fire * 1.5) * 0.28   # 2.0: SDFGI carries the rest of the bounce
	var hours := NightClock.sky_hour() - 12.0
	if _min_hand:
		_min_hand.rotation.z = -fmod(hours, 1.0) * TAU
	if _hour_hand:
		_hour_hand.rotation.z = -fmod(hours, 12.0) / 12.0 * TAU
	if _pendulum:
		_pendulum.rotation.z = sin(t * PI) * 0.12   # one tick a second


## 1.0 frostTarget() and updateFrost(): windows start clear at dusk; only a cold night frosts them over, slowly in, a bit quicker out.
var _frost := 0.0
var _frost_nodes: Array = []


func _frost_step(dt: float) -> void:
	var n: Dictionary = GameState.n
	if n.is_empty() or inn == null:
		return
	var tgt := 0.0
	if n.has("frostCheat") and float(n.get("time", 0.0)) < float(n["frostCheat"]):
		tgt = 0.95
	else:
		var cold: bool = n.get("event", "") in ["coldsnap", "clear"] or Fire.storm() > 0.75
		tgt = clampf((0.55 if cold else 0.12) + ((60.0 - float(n.get("cabin", 62.0))) / 70.0 if cold else 0.0), 0.0, 0.95 if cold else 0.15)
	_frost = _frost + clampf(tgt - _frost, -dt / 30.0, dt / 55.0)
	for f in inn.find_children("Frost", "MeshInstance3D", true, false):
		(f.material_override as ShaderMaterial).set_shader_parameter("level", _frost)
