class_name NightSky
extends SkyLook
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
	[20.0, 0x0f1a3c, 0x26365c], [22.0, 0x0a1230, 0x17233f], [25.5, 0x05090f, 0x0c1427], [27.5, 0x0a1330, 0x1c2846],
	[28.4, 0x1c2e58, 0x5c5878], [29.0, 0x34528a, 0xd98f74], [29.6, 0x5784bc, 0xf0b68a], [30.5, 0x6f9fd3, 0xe8d4b8],   ## 2.0: dawn an hour earlier, at 5 AM, when the night ends
	[33.0, 0x7fb0e0, 0xdfe8ee], [38.0, 0x6f9fd3, 0xd8e4ee]]   ## 2.0: 38 is 2 PM again, so the morning blends into the afternoon
const MOON_LIGHT := Color(0x9db5e6ff)
const SUN_LOW := Color(0xffb784ff)
const SUN_HIGH := Color(0xfff1dcff)
## Out on the road (seamless world step 3): the inn keeps 1.0's look, and by ~110 m from it the fog thins and the light lifts so
## far views read. Golden hour (sun low in the east) turns the sky, fog and peaks warm pink over blue.
const ROAD_NEAR := 40.0       ## metres from the inn where the road look starts...
const ROAD_FAR := 110.0       ## ...and where it is full
const ROAD_FOG := 0.16        ## fog density factor out on the road
const GOLD_LIGHT := Color(0xff8f4cff)
const GOLD_TOP := Color(0x6a62b4ff)    ## pink-blue high up
const HEMI_NIGHT := Color(0x34446aff)
const HEMI_DAY := Color(0xa8c0deff)
const HEMI_GROUND := Color(0x1b120cff)
## Godot light energy per three.js intensity: a Godot light gives energy * albedo, a three.js r160 light intensity * albedo / PI
## (ambient the same). Omni falloff is three's exactly with range = distance and attenuation = decay. tools/render_calib.gd measures it.
const I2E := 1.0 / PI
const TWILIGHT := 0.5   ## how much more of the sky's light fills the shade outdoors round sunset and sunrise: streets and yards went black under a bright sky
## The day look: how much more sun, how much of the sky's fill is left, and its colour. All of it fades out with the sun (`day_k`).
const DAY_SUN := 2.4
const DAY_NOON := 1.7                   ## less of it with the sun overhead, or flat snow washes out
static var day_reach := 120.0            ## m the sun's shadows reach out of doors by day, on High: past the last one, trees and houses float on the snow
const DAY_FILL := 1.0
const DAY_SHADE := Color(0x94c0e8ff)   ## greener than HEMI_DAY: a warm sun and a violet-blue sky add up to pink snow
const DAY_LOW := Color(0xffdca6ff)      ## SUN_LOW by the day look
const DAY_GOLD := Color(0xffb866ff)     ## the low sun: honey, not the road's orange
const DAY_GOLD_SKY := Color(0xffc894ff) ## and its horizon, peach where GOLD_SKY is pink
const DAY_GOLD_TOP := Color(0x5f8fd0ff) ## and blue overhead where GOLD_TOP is violet
const DAY_TOP := Color(0x3f86d0ff)       ## a clear winter sky while the sun is high
const DAY_HOR := Color(0xbcdcf4ff)       ## and its horizon, which the far haze takes: tan there turned the mountains beige
const DAY_HIGH := Color(0xffe6bcff)      ## SUN_HIGH by the day look: warm against the blue shade
const RIDE_DUSK := Color(0xc8c4c8ff)     ## HEMI_NIGHT at the ride's dusk: in its deep blue the snowfields looked like a lake
const DAY_BOUNCE := Color(0.26, 0.295, 0.35)                 ## of the light that falls on the snow, how much comes back up: without it the train was black
const SPILL_AT := Vector3(-1.9, 1.35, 4.0)   ## the front window's light on the porch, in the inn's space (1.0 windowSpill)
const FILL_AT := Vector3(0.0, 2.2, 0.5)       ## 1.0 roomFill
const PORCH_AT := Vector3(2.85, 1.9, 4.4)     ## 1.0 porchLight (z 3.7), as inn.tscn's: half a metre off the logs it striped them hot
const CANDLE_AT := Vector3(-2.6, 1.05, 1.95)  ## 1.0 candleLight, over the table
const TABLE_AT := Vector3(-2.5, 2.3, 1.7)      ## the same, over the table and the window seat
const CORNER_AT := Vector3(2.8, 2.3, 1.5)    ## under the string lights by the bed: their glow on it, the plant and the door (1.0's tree lit that corner)
const ENTRY_AT := Vector3(0.17, 1.95, 2.5)   ## the lantern over the quilt chest (InnDress EntryLamp)
const PANTRY_AT := Vector3(-3.10, 1.55, -1.70) ## 1.0 pantryLight (pantryLamp + its offset)

var on_title := false   ## the title screen: no night clock, the fire held at 1.0's .7, the moon dimmed by passing cloud (titleCloud)
static var cloud_hold := -1.0   ## 1.0 SKY.cloud: >= 0 overrides the weather (tests, the title)
static var sun_now := Vector4(0, 1, 0, 0)   ## where the sun is, and how clear the sky is in front of it (church.gd)
static var snow_light := Color(1, 1, 1)   ## the sky's light on falling snow (snowfall.gdshader `tint`): white by day, moonlit blue-grey at night
static var cloud_light := Color(1, 1, 1)   ## the same light as it is, for clouds on the far summits (peak_life.gd): dark at night, not lifted for reading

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
var _porch: OmniLight3D
var _clear_warm := 0.0                   ## eases to 1 while the porch and path are all clear
var _porch_col := Color(0, 0, 0, -1.0)   ## the lamp's own colour, read on the first frame
var _candle: OmniLight3D
var _corner: OmniLight3D
var _table: OmniLight3D
var _pantry: OmniLight3D
var _entry: OmniLight3D
var _fog_density := 0.03
var _yard := 0.0    ## 1 with the camera out of doors (not in the cabin, nor under a town roof), eased
var _mist := 0.0    ## the weather's fog (mist.gdshaderinc), 0 to 1, eased
var road_k := 0.0   ## 0 at the inn, 1 well out on the road (by the camera's distance from the inn)
var ride_k := 0.0   ## 1 on the ride in: its dusk is blue and peach, not violet and pink
var day_k := 0.0    ## the day look (2026-12-28), 0 by night to 1 with the sun up: a stronger sun, bluer shade, a cleaner picture
var gold := 0.0     ## golden-hour amount (the sun low), 0 to 1
var _hour_hand: Node3D
var _min_hand: Node3D
var _pendulum: Node3D
var _ticked := 0.0
var _t := 0.0


## How far the lamps along the way are lit, 0..1: out while the sun is well up.
static func lamp_dark() -> float:
	return 1.0 - smoothstep(0.0, 0.3, sun_direction(NightClock.sky_hour()).y)


func _ready() -> void:
	if "--clear" in OS.get_cmdline_user_args():   # dev: clear weather, golden hour at full strength (any scene's shots)
		cloud_hold = 0.0
	var host := get_parent()
	env = (host.get_node("WorldEnvironment") as WorldEnvironment).environment
	sun = host.get_node("Sun")
	inn = host.find_child("Inn", true, false)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/sky.gdshader")
	_mat.set_shader_parameter("cloud_noise", preload("res://assets/cloud_noise.res"))
	var sky := Sky.new()
	sky.sky_material = _mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	three_look(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY   # 1.0's hemisphere light, from the sky's radiance pass
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 1.0
	env.fog_enabled = false   # 1.0's FogExp2 is the quad below
	add_child(fog_quad())
	sun.directional_shadow_max_distance = 40.0   # 1.0's moon shadow covers 32 m round the cabin
	grade(env, sun)   # 2.0's own on top of 1.0's calibrated light: contact shade, bounce, split shadows, light halos
	if not on_title:
		GameState.n["live"] = true
	add_child(Film.new())   # 1.0 film pass: grain, vignette, warm shadows (port PR 23)
	if inn:
		_build_inn_lights()
		_build_room_air()
	update_sky(0.0)
	var args := OS.get_cmdline_user_args()
	if "--sky-shots" in args:
		_shots.call_deferred(args[args.find("--sky-shots") + 1])


## 2.0 on top of 1.0's calibrated light (three_look): what Godot adds that three.js could not do. Contact shade (SSAO) and
## screen-space bounce (SSIL) ground every prop; SDFGI carries the hearth's light round the room and the moonlit snow's
## onto the porch's underside; the moon or sun shadow is soft-edged and sharp near you (2 slices, PERF.md); and a faint volumetric
## haze that only the lamps light (no extra fog: the fog quad is 1.0's), so lanterns and the porch lamp get a halo.
static func grade(e: Environment, key: DirectionalLight3D) -> void:
	e.ssao_enabled = true
	e.ssao_radius = 0.9
	e.ssao_intensity = 3.0
	e.ssao_power = 1.5
	e.ssao_detail = 0.8
	e.ssao_light_affect = 0.6   # in sun and lamplight too: at 0.15 it hardly showed by day
	e.ssil_enabled = true
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.7
	e.ssil_normal_rejection = 0.8
	e.sdfgi_enabled = true
	e.sdfgi_use_occlusion = true   # the log walls are thick, but keep the night sky out of the room
	e.sdfgi_cascades = 4
	e.sdfgi_min_cell_size = 0.15
	e.sdfgi_bounce_feedback = 0.5
	e.sdfgi_energy = 1.0
	e.sdfgi_normal_bias = 1.1
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.004
	e.volumetric_fog_albedo = Color(0.82, 0.86, 1.0)
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_detail_spread = 1.6
	e.volumetric_fog_ambient_inject = 0.0   # lit only by lights: halos, not a second fog
	e.volumetric_fog_sky_affect = 0.0
	e.volumetric_fog_temporal_reprojection_amount = 0.92
	e.ssr_enabled = true   # wet boot marks, the window glass and the varnished boards pick up the fire and lamps
	e.ssr_max_steps = 48
	e.ssr_fade_in = 0.15
	e.ssr_fade_out = 2.0
	e.ssr_depth_tolerance = 0.3
	if key:
		key.shadow_enabled = true
		key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # PERF.md: 2 cascades to 45 m (5,000 meshes)
		key.directional_shadow_max_distance = 45.0
		key.directional_shadow_split_1 = 0.18
		key.directional_shadow_blend_splits = true
		key.directional_shadow_fade_start = 0.85
		key.shadow_bias = 0.08
		key.shadow_normal_bias = 2.0
		key.shadow_blur = 1.5   # a fixed blur: the sun's and lamps' size (light_angular_distance, light_size) searched for the softness in every pixel, 3 ms at 1440p for the same look
		key.light_angular_distance = 0.0
		key.light_volumetric_fog_energy = 0.0   # the moon lights no haze: only the warm lamps do
	if key:
		key.add_to_group("quality_sun")
		Quality.sun(key)
	Quality.env(e)   # the Graphics tab's Quality setting switches the costly ones off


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
		["sky_aurora.png", 24.0, Vector3(9, 1.7, 14), Vector3(5, 7.0, -10)],
		["sky_inn_midnight.png", 24.0, Vector3(0.6, 1.6, 0.6), Vector3(-2.5, 1.9, -2.9)],
	]
	var args := OS.get_cmdline_user_args()
	for v in views:
		if "--event" in args:   # `--event fog`; every time, the night sets up its own
			GameState.n["event"] = args[args.find("--event") + 1]
		NightClock.hold = v[1]
		cam.look_at_from_position(v[2], v[3])
		for i in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(v[0]))
		print("saved ", v[0])
	NightClock.hold = -1.0
	get_tree().quit()


## A full-screen quad that draws 1.0's exp2 fog (shaders/fog.gdshader), first in the transparent pass.
static func fog_quad() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fog.gdshader")
	m.render_priority = Material.RENDER_PRIORITY_MIN
	var mi := MeshInstance3D.new()
	mi.name = "Fog"
	mi.mesh = q
	mi.material_override = m
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _full_specular(n: Node) -> void:
	if n is Light3D:
		(n as Light3D).light_specular = 1.0   # three.js lights give the full GGX specular; Godot defaults to half


func _enter_tree() -> void:
	add_to_group("night_sky")   # two at once while the loading screen swaps scenes: they share the one connection
	if not get_tree().node_added.is_connected(_full_specular):
		get_tree().node_added.connect(_full_specular)
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		_full_specular(l)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_frost_added):
		get_tree().node_added.disconnect(_frost_added)
	if get_tree().get_nodes_in_group("night_sky").size() <= 1:
		get_tree().node_added.disconnect(_full_specular)


## 1.0: fog thin indoors (.008), thick out in the storm (.025 + storm * .055), more on a foggy night; eased like 1.0.
var _white := 0.0   ## a blizzard's whiteout, eased in

func _fog_step(dt: float) -> void:
	var n: Dictionary = GameState.n
	var cam := get_viewport().get_camera_3d()
	var out: bool = on_title or n.is_empty() or n.get("doorOpen", false) or (cam != null and Fire.outside_at(cam.global_position.x, cam.global_position.z))
	_yard = lerpf(_yard, 1.0 if cam != null and not Sfx._roofed and Fire.outside_at(cam.global_position.x, cam.global_position.z) else 0.0, 1.0 - pow(0.05, dt))
	var foggy: bool = n.get("event", "") == "fog"
	var tgt := (0.025 * lerpf(1.0, ROAD_FOG, road_k) + Fire.storm() * 0.055 * lerpf(1.0, 0.5, road_k) + (0.1 if foggy else 0.0)) if out else (0.02 if foggy else 0.008)
	_fog_density = lerpf(_fog_density, tgt, 1.0 - pow(0.05, dt))
	RenderingServer.global_shader_parameter_set("ck_fog", Vector4(hor.r, hor.g, hor.b, _fog_density))
	var thick := 0.0 if on_title else maxf(1.0 if foggy else 0.0, smoothstep(0.6, 1.0, Fire.storm()) * 0.55)
	_mist = lerpf(_mist, thick, 1.0 - pow(0.05, dt))
	var grey := hor.r * 0.3 + hor.g * 0.55 + hor.b * 0.15   # the hour's own light with the colour washed out: never a glowing wall
	var night := 1.0 - smoothstep(-0.2, 0.1, sun_dir.y)   # by night it holds the moonlight: a dim blue, a little paler than the woods in it
	grey *= 1.0 + 0.6 * night * _white * SkyLook.squall   # a squall by night is paler than the dark behind it
	var m := Vector4(grey * 0.78 + 0.013 * night, grey * 0.85 + 0.024 * night, grey * 0.97 + 0.062 * night, _mist if _mist > 0.004 else 0.0)
	RenderingServer.global_shader_parameter_set("ck_mist", m)
	_mat.set_shader_parameter("uMist", m)
	# a blizzard's whiteout: about 32 m, 13 in a squall; more from the car, or nobody could drive at all. None in the time-lapses
	_white = move_toward(_white, 1.0 if n.get("event", "") == "blizzard" and not on_title and NightClock.hold < 0.0 else 0.0, dt / 1.5)
	_hard_edges(_white > 0.5)
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	var driving: bool = car != null and car.get("driving") == true
	var clear := 12.0 if Sfx._roofed else cam.global_position.distance_to(car.global_position) if driving and cam and not car.get("view_fp") else 0.0
	RenderingServer.global_shader_parameter_set("ck_white", Vector4(_white, lerpf(40.0, 20.0, SkyLook.squall) if driving else lerpf(32.0, 13.0, SkyLook.squall), clear, 0.0))


## What is fading in or out at its draw distance is drawn after the fog's quad and stood dark in the whiteout: no fades while it is
## white, where nobody can see the pop. `_hard` is how many it was last done for, so what streams in meanwhile is caught too.
var _hard := 0

func _hard_edges(on: bool) -> void:
	var count := get_tree().get_node_count_in_group("fades") if on else 0
	if count == _hard:
		return
	_hard = count
	for g: GeometryInstance3D in get_tree().get_nodes_in_group("fades"):
		if not g.has_meta("fade"):
			g.set_meta("fade", g.visibility_range_fade_mode)
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED if on else g.get_meta("fade")


## The bounce light (SDFGI) is the hearth's: past the inn's yard it is off. Out there it changed next to nothing in the picture, cost 0.8 ms standing
## still, and on the move it built a strip of its map again every few metres, up to 8 ms in one frame.
## The front door's occluder (InnDress) is the only one there is: past the yard, asking what is hidden behind it cost the processor 0.7 ms.
var _by_inn := true

func _bounce_step() -> void:
	_by_inn = on_title or _shade > 0.0 and road_k < (0.9 if _by_inn else 0.6)   # nor from the car (_shade_step): the same picture in the yard, 2026-12-31
	var root := get_viewport()
	if root.use_occlusion_culling != _by_inn:
		root.use_occlusion_culling = _by_inn
	var want: bool = Quality.pick("q_gi") > 0 and _by_inn
	if env.sdfgi_enabled != want:
		env.sdfgi_enabled = want


## Contact shade and reflections: 1.1 ms in town, more than half of it a pass over everything that only they need. In the dark, from the car, a picture
## with them and one without could not be told apart (2026-12-31), so they fade out there. Either one alone keeps that pass: both or neither.
var _shade := 1.0
static var _primed := 0   ## frames drawn without them under the loading screen: the first ones ever had no mountains until their shaders were ready

func _shade_step(dt: float) -> void:
	var car = get_tree().get_first_node_in_group("player_car")
	var off: bool = car != null and car.get("driving") == true and (car.view_fp or sun_dir.y < -0.06)   # from the seat the pictures were the same by day too (2026-12-31); from outside the car needs its shade on the snow
	_shade = move_toward(_shade, 0.0 if off else 1.0, dt)
	var on := _shade > 0.0
	if LoadingScreen.covering and _primed < 12:
		_primed += 1
		on = false
	env.ssao_intensity = 3.0 * _shade
	var ao: bool = on and Quality.pick("q_ssao") > 0
	if env.ssao_enabled != ao:
		env.ssao_enabled = ao
	var ssr: bool = on and Quality.pick("q_ssr") > 0
	if env.ssr_enabled != ssr:
		env.ssr_enabled = ssr


var _dt := 0.0


func _process(dt: float) -> void:
	_t += dt
	_dt = dt
	_fog_step(dt)
	_bounce_step()
	_shade_step(dt)
	if not on_title:
		GameState.n["live"] = true   # a fresh night (GameState.fresh_night) starts the clock again as long as a scene with sky is up
	update_sky(_t)
	if inn:
		_update_inn(_t)
		_frost_step(dt)


# ---------- the sky ----------

static func moon_direction(h: float) -> Vector3:   # rises about 7 PM, highest about 1 AM, sets about 7 AM
	var k := clampf((h - 19.0) / 12.0, -0.1, 1.1)
	var a := (k - 0.5) * 3.2
	var e := sin(k * PI) * 1.0 - 0.06
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e) * 0.8 + 0.25).normalized()


## 1.0 skyColors(): lerped in linear space, like three.js did.
static func sky_colors(h: float) -> Array:
	if h < SKY_KEYS[0][0]:
		h += 24.0   # a morning hour (the day going by after the ledger) reads the morning keys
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


## Northern lights over the ridges behind the cabin: every clear night, and one other night in four (the day's seed); every night over a Legend of the Pass (Rank).
## `--aurora` forces them for shots.
static var aurora_hold := -1.0   ## >= 0 overrides the day (the title)
static var _aurora_day := -1
static var _aurora := 0.0
static func aurora_tonight() -> float:
	if "--aurora" in OS.get_cmdline_user_args() or GameState.n.get("event", "") == "clear":
		return 1.0
	if aurora_hold >= 0.0:
		return aurora_hold
	if int(GameState.g.get("rank", 0)) >= 7:   # the last name's reward
		return 1.0
	if _aurora_day != DriveSeed.day():   # once a day, not a fresh RNG every frame
		_aurora_day = DriveSeed.day()
		_aurora = 1.0 if DriveSeed.rng("aurora").randf() < 0.25 else 0.0
	return _aurora


func host_node() -> Node3D:
	return get_parent() as Node3D


func update_sky(t: float) -> void:
	var h := NightClock.sky_hour()
	var cl := clampf(cloud(), 0.0, 1.0)
	var c := sky_colors(h)
	top = c[0]
	hor = c[1]
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		road_k = smoothstep(ROAD_NEAR, ROAD_FAR, cam.global_position.distance_to((inn if inn else host_node()).global_position))
	var sy := sun_direction(h).y
	ride_k = 1.0 if GameState.arriving else 0.0
	day_k = smoothstep(0.0, 0.18, sy) * maxf(ride_k, _yard * (1.0 - cl * 0.7))   # out of doors only: the snow's light must not flood the rooms
	var high := smoothstep(0.15, 0.45, sy)
	top = top.lerp(DAY_TOP.srgb_to_linear(), high)
	hor = hor.lerp(DAY_HOR.srgb_to_linear(), high)
	gold = clampf(1.0 - absf(sy - 0.06) / 0.4, 0.0, 1.0) * (1.0 - cl * 0.8) * road_k
	if gold > 0.0:   # warm horizon, pink-blue overhead (fog and far peaks take the horizon colour)
		hor = hor.lerp(DAY_GOLD_SKY.srgb_to_linear() * 1.05, gold * 0.5)
		top = top.lerp(DAY_GOLD_TOP.srgb_to_linear(), gold * 0.45)
	if road_k > 0.0:   # night: the horizon lifts a little so ridges read against it
		hor = hor.lerp(hor * 1.9 + Color(0.02, 0.03, 0.06, 0.0), road_k * (1.0 - gold) * (1.0 - smoothstep(0.0, 0.3, sy)))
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
	_mat.set_shader_parameter("uDay", high * (1.0 - cl))
	_mat.set_shader_parameter("uCover", 0.45 + cl * 0.75)   # volumetric clouds (sky.gdshader `clouds`): a few when fair, a lid in a storm
	_mat.set_shader_parameter("uTimeS", t)
	_mat.set_shader_parameter("uRot", h / 24.0 * TAU)
	# alpenglow (vista.gdshader): from just before the sun sets until it is well down, the high snow glows rose
	var alpen := smoothstep(0.1, -0.02, sun_dir.y) * smoothstep(-0.22, -0.08, sun_dir.y) * (1.0 - cl)
	sun_now = Vector4(sun_dir.x, sun_dir.y, sun_dir.z, 1.0 - cl)
	RenderingServer.global_shader_parameter_set("ck_alpen", Vector4(sun_dir.x, sun_dir.y, sun_dir.z, alpen))
	SkyLook.aurora = aurora_tonight() * smoothstep(-0.15, -0.3, sun_dir.y) * (1.0 - cl)
	_mat.set_shader_parameter("uAurora", SkyLook.aurora)
	env.fog_light_color = hor.linear_to_srgb()   # still read by the pond water (uSky)
	# the key light: the moon by night, the sun from first light
	var day := smoothstep(-0.12, 0.3, sun_dir.y)
	var m_up := smoothstep(-0.04, 0.12, moon_dir.y)
	var m_i := 0.55 * (0.6 + 0.4 * NightClock.moon_illum()) * (0.35 + 0.65 * m_up) * (1.0 - cl * 0.35)
	var s_i := 1.7 * day * (1.0 - cl * 0.55) * (1.0 + gold * 0.7) * lerpf(1.0, lerpf(DAY_SUN, DAY_NOON, smoothstep(0.6, 0.9, sy)), day_k)   # a stronger low sun: long, crisp shadows across the snow
	var use_sun := s_i > m_i
	var dir := sun_dir if use_sun else moon_dir
	if dir.y < 0.08:
		dir = Vector3(dir.x, 0.08, dir.z).normalized()   # never quite along the ground: the shadows stay sane
	sun.look_at_from_position(dir * 30.0, Vector3.ZERO, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	# three.js lerps its colours in linear light
	sun.light_color = SUN_LOW.srgb_to_linear().lerp(DAY_LOW.srgb_to_linear(), day_k).lerp(SUN_HIGH.srgb_to_linear().lerp(DAY_HIGH.srgb_to_linear(), day_k), smoothstep(0.05, 0.5, sun_dir.y)).lerp(GOLD_LIGHT.srgb_to_linear().lerp(DAY_GOLD.srgb_to_linear(), day_k), gold).linear_to_srgb() if use_sun else MOON_LIGHT
	var title_cloud := 1.0 + sin(t * 0.083) * 0.09 + sin(t * 0.21 + 2.0) * 0.04 if on_title else 1.0
	sun.light_energy = maxf(m_i, s_i) * title_cloud * I2E * (1.0 if use_sun else 1.0 + road_k * 0.7)   # the moon is brighter out on the road
	if not on_title and not GameState.arriving and Quality.pick("q_shadow") == 2:   # those two set their own
		var far := lerpf(45.0, day_reach, day_k if use_sun else 0.0)
		sun.directional_shadow_max_distance = far
		sun.directional_shadow_split_1 = lerpf(8.1, 16.0, inverse_lerp(45.0, 120.0, far)) / far   # the sharp part near you stays near you
		sun.directional_shadow_blend_splits = use_sun   # by moonlight the seam cannot be seen: 0.27 ms on Main Street
	# a low sun through the windows draws shafts in the room's dust; high sun draws none. By night a bright moon draws faint
	# cold beams, only while the keeper is inside (lit, the yard's thin haze would turn milky)
	var low := (1.0 - smoothstep(0.1, 0.45, sun_dir.y)) * smoothstep(-0.05, 0.08, sun_dir.y) * (1.0 - cl) if use_sun else 0.0
	var indoors := inn != null and cam != null and not Fire.outside_at(inn.to_local(cam.global_position).x, inn.to_local(cam.global_position).z)
	var beam_to := 0.0 if use_sun or not indoors else m_up * (1.0 - cl) * (0.4 + 0.6 * NightClock.moon_illum())
	_moon_beam = move_toward(_moon_beam, beam_to, _dt * 0.5)
	sun.light_volumetric_fog_energy = low * lerpf(4.0, 1.0, _yard) + _moon_beam * 3.0   # shafts for the room; outdoors that much turned the near pines tan
	if _room_air:
		_room_air.density = 0.05 * low + 0.035 * _moon_beam
		_room_fv.visible = low + _moon_beam > 0.01   # no fog volume to render on a dark night
		_motes.emitting = _room_fv.visible
	var hemi := (0.42 + day * 0.75) * (1.0 - gold * 0.18) * (1.0 + (title_cloud - 1.0) * 0.6) * I2E * (1.0 + road_k * (1.0 - day) * 0.9) * lerpf(1.0, DAY_FILL, day_k)
	hemi *= 1.0 + TWILIGHT * _yard * smoothstep(-0.16, -0.02, sun_dir.y) * (1.0 - smoothstep(0.1, 0.3, sun_dir.y))
	var ht := HEMI_NIGHT.srgb_to_linear().lerp(RIDE_DUSK.srgb_to_linear(), ride_k * smoothstep(-0.2, 0.0, sun_dir.y)).lerp(HEMI_DAY.srgb_to_linear().lerp(DAY_SHADE.srgb_to_linear(), day_k), day).lerp(GOLD_TOP.srgb_to_linear(), gold * 0.5 * (1.0 - ride_k)) * hemi
	var hg := HEMI_GROUND.srgb_to_linear() * hemi
	var fall := sun.light_color.srgb_to_linear() * (sun.light_energy * maxf(sun_dir.y, 0.0)) + ht   # what falls on flat snow
	hg = hg.lerp(fall * DAY_BOUNCE, day_k)
	_mat.set_shader_parameter("uHemiTop", Vector3(ht.r, ht.g, ht.b))
	_mat.set_shader_parameter("uHemiGround", Vector3(hg.r, hg.g, hg.b))
	env.glow_hdr_threshold = lerpf(0.9, 2.5, day_k)   # sunlit snow is not a lamp
	# falling snow is unshaded: give it the hour's light, squeezed (snow still reads at night), never darker than a moonless grey-blue
	var key := sun.light_color.srgb_to_linear() * sun.light_energy * 0.55
	var lit := Color(ht.r + key.r, ht.g + key.g, ht.b + key.b) * (1.0 / 0.8)
	cloud_light = Color(minf(1.0, pow(lit.r, 0.45)), minf(1.0, pow(lit.g, 0.45)), minf(1.0, pow(lit.b, 0.45)))
	snow_light = Color(maxf(0.4, minf(1.0, pow(lit.r, 0.45))), maxf(0.46, minf(1.0, pow(lit.g, 0.45))), maxf(0.6, minf(1.0, pow(lit.b, 0.45))))


## 1.0's firelight flicker factor (~0.82 +/- 0.15), for the fire's own light.
static func fire_flicker(t: float) -> float:
	return 0.82 + sin(t * 11.3) * 0.06 + sin(t * 7.1 + 1.0) * 0.07 + sin(t * 23.7) * 0.03 + (randf() - 0.5) * 0.06


# ---------- the inn: clock hands, window light ----------

var _room_air: FogMaterial
var _room_fv: FogVolume
var _moon_beam := 0.0   ## 0..1: how strongly the moon draws beams through the windows tonight (eased)
var _motes: GPUParticles3D   ## dust drifting in the room, emitting only while there are beams to catch it


## Dust in the cabin's air (only dense when the low sun shines in, see update_sky), and one reflection probe for the room,
## captured once: it is static, so it costs nothing per frame.
func _build_room_air() -> void:
	var fv := FogVolume.new()
	fv.name = "RoomAir"
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3(8.2, 3.6, 6.4)
	fv.position = Vector3(0, 1.8, -0.08)
	_room_air = FogMaterial.new()
	_room_air.density = 0.0
	_room_air.albedo = Color(1.0, 0.92, 0.8)
	_room_air.height_falloff = 0.2
	fv.material = _room_air
	fv.visible = false
	inn.add_child(fv)
	_room_fv = fv
	_motes = _make_motes()
	inn.add_child(_motes)
	var rp := ReflectionProbe.new()
	rp.name = "RoomProbe"
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.interior = true
	rp.box_projection = true
	rp.size = Vector3(8.3, 4.0, 6.5)
	rp.position = Vector3(0, 1.4, -0.08)
	rp.origin_offset = Vector3(0, 0.2, 0)
	rp.intensity = 0.6
	rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED   # SDFGI does the room's ambient
	rp.cull_mask = 1 | CarCockpit.SUN_LAYER | PerfTune.FAR_LAYER | Fire.FURNITURE_LAYER
	inn.add_child(rp)


## Dust motes: a few hundred lit specks drifting slowly through the room. Shaded, so they only show where the sun or moon
## beam (or the hearth) lights them; matte and soft, no twinkle.
func _make_motes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "RoomMotes"
	p.amount = 220 if Quality.level() >= 2 else 90
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.position = Vector3(0, 1.6, -0.08)
	p.visibility_aabb = AABB(Vector3(-4.2, -1.7, -3.3), Vector3(8.4, 3.4, 6.6))
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.9, 1.4, 3.0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.005
	pm.initial_velocity_max = 0.03
	pm.gravity = Vector3(0, -0.002, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.15
	pm.turbulence_noise_speed_random = 0.2
	pm.turbulence_noise_scale = 3.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.006)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.95, 0.9, 0.82)
	m.albedo_texture = Fx.dot()
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.backlight_enabled = true   # lit from behind too: a beam seen against the light shows its dust
	m.backlight = Color(0.6, 0.55, 0.5)
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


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
		gl.global_position = glass.global_position + out * 0.03   # behind the window bars, so they stand dark against it
		gl.global_basis = glass.global_basis if out.dot(glass.global_basis.z) > 0.0 else glass.global_basis.rotated(Vector3.UP, PI)
	_spill = _omni("WindowSpill", 0xff9a50, 6.5, 2.0, SPILL_AT)
	_fill = _omni("RoomFill", 0xffb37a, 9.0, 2.0, FILL_AT)
	_fill.light_volumetric_fog_energy = 0.0   # no lamp hangs there: the haze drew a glowing ball in the middle of the room
	_candle = _omni("CandleLight", 0xffc27a, 4.0, 2.0, CANDLE_AT)
	_corner = _omni("CornerLight", 0xffb469, 5.0, 1.8, CORNER_AT)
	_table = _omni("TableLight", 0xffb469, 4.6, 1.8, TABLE_AT)
	_pantry = _omni("PantryLight", 0xffb86a, 3.2, 1.8, PANTRY_AT)
	Hands.lamp_light(_pantry)
	_entry = _omni("EntryLight", 0xffb86a, 3.6, 1.8, ENTRY_AT)
	Hands.lamp_light(_entry)
	_porch = inn.get_node_or_null("PorchLight")
	if _porch == null:
		_porch = _omni("PorchLight", 0xffa860, 11.0, 2.0, PORCH_AT)


## A 1.0 PointLight(color, intensity, distance, decay) in the inn; its energy is set each frame (times I2E).
func _omni(nm: String, hex: int, dist: float, decay: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.light_color = Color.hex((hex << 8) | 0xff)
	l.omni_range = dist
	l.omni_attenuation = decay
	l.position = at
	inn.add_child(l)
	return l


func _update_inn(t: float) -> void:
	var fire := 0.7 if on_title else clampf(float(GameState.n.get("fire", 0.0)) / 100.0, 0.0, 1.0)
	var soft := 0.86 + sin(t * 2.3) * 0.05 + sin(t * 5.1 + 1.3) * 0.035 + sin(t * 0.63) * 0.05   # from outside the windows breathe slowly
	_glow.albedo_color = Color(1.0, 0.64, 0.34, (0.05 + fire * 0.26) * soft)
	var pw := WakeState.power() if NightEvents.power_on() else 0.0   # a power cut puts out the mains lights; the fire and candles stay
	_spill.light_energy = (0.25 + fire * 1.7) * soft * I2E
	_fill.light_energy = (0.45 + fire * 2.7) * I2E
	_candle.light_energy = (1.1 + sin(t * 13.0) * 0.12) * I2E * (0.0 if WakeState.asleep() or GameState.n.get("candleOut", false) else 1.0)
	_corner.light_energy = 3.2 * pw * I2E
	_table.light_energy = 2.8 * pw * I2E
	_pantry.light_energy = 1.9 * pw * I2E
	_entry.light_energy = 1.3 * pw * I2E
	for l: OmniLight3D in get_tree().get_nodes_in_group("mains_lamp"):   # the toadstool lamp and the one over the bed (InnDress._dress)
		l.light_energy = 0.9 * pw * I2E * float(l.get_meta("k", 1.0))
		if l.has_meta("shade"):
			l.get_meta("shade").emission_energy_multiplier = l.get_meta("glow") * pw
	# 2.0: with the porch and path all clear the porch lamp burns a little warmer and brighter (porch_snow.gd's ALL CLEAR)
	if _porch_col.a < 0.0:
		_porch_col = _porch.light_color
	_clear_warm = lerpf(_clear_warm, 1.0 if GameState.n.get("snowClear", false) else 0.0, 0.02)
	var by_day := smoothstep(0.05, 0.3, sun_now.y)   # a lamp hardly shows in daylight: at full it dyed the porch's snow pink
	_porch.light_energy = 7.0 * (1.0 + 0.22 * _clear_warm) * (1.0 - 0.8 * by_day) * pw * I2E
	_porch.visible = _porch.light_energy > 0.001   # at 0 it still drew its shadow maps and shaded every pixel it reaches
	_porch.light_color = _porch_col.lerp(Color(1.0, 0.58, 0.28), _clear_warm * 0.35)
	var hours := NightClock.sky_hour() - 12.0
	if _min_hand:
		_min_hand.rotation.z = -fmod(hours, 1.0) * TAU
	if _hour_hand:
		_hour_hand.rotation.z = -fmod(hours, 12.0) / 12.0 * TAU
	if _pendulum:
		_pendulum.rotation.z = sin(t * PI) * 0.12   # one tick a second
		if floorf(t + 0.5) != _ticked:   # at each end of its swing
			_ticked = floorf(t + 0.5)
			if GameState.n.get("live", false) and not Sfx._outside() and get_viewport().get_camera_3d().global_position.y > _pendulum.global_position.y - 2.4:   # not down in the cellar
				Sfx.play("clock_tick", _pendulum.global_position, 0.8, 1.0 if fmod(_ticked, 2.0) == 0.0 else 0.93, "SFX", 2.0)


## 1.0 frostTarget() and updateFrost(): windows start clear at dusk; only a cold night frosts them over, slowly in, a bit quicker out.
var _frost := 0.0
var _frost_nodes: Array = []
var _frost_scan := 0.0


func _frost_added(f: Node) -> void:
	if f is MeshInstance3D and f.name == "Frost" and is_instance_valid(inn) and inn.is_ancestor_of(f):
		_frost_nodes.append(f)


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
	if _frost_scan <= 0.0:   # walking the inn's ~10,000 nodes cost ~4 ms: once, then windows bought later arrive by node_added
		_frost_scan = 1.0
		_frost_nodes = inn.find_children("Frost", "MeshInstance3D", true, false)
		get_tree().node_added.connect(_frost_added)
	for f in _frost_nodes:
		if is_instance_valid(f) and f.material_override is ShaderMaterial:
			(f.material_override as ShaderMaterial).set_shader_parameter("level", _frost)
