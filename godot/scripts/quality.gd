class_name Quality
## The Graphics tab's Quality setting (`GameState.settings.gfx`: 0 Low, 1 Medium, 2 High; `-- --gfx N` overrides it for one run).
## High is the full 2.0 look, less what cost much and nobody could tell in pictures side by side: screen-space bounce (SDFGI
## already carries the hearth's light) is off unless its own row is turned up. Medium renders the world at 85% with SMAA alone, drops
## reflections, and has coarser shadows, bounce light, shade, haze and far detail. Low also drops GI, haze and contact shade, renders at 60%,
## and cuts what a weak chip chokes on: geometry (one short sun shadow, no lamp shadows but the walls', far pines sooner) and the snow's and
## clay's fine noise. Medium and Low also have fewer townsfolk, for the processor. Every step must be clearly faster than the one above:
## measure with `--perf-spots --qa-presets` (PERF.md).
## NightSky.grade and Hands call env()/hands()/sun() when they build; changing the setting calls apply() to update what is on screen.

const NAMES := ["Low", "Med", "High"]
const LMH := ["Low", "Med", "High"]
const OLMH := ["Off", "Low", "Med", "High"]
## Each effect's own row: [label, choices, what the Low / Med / High preset picks]. `settings[key]` is an index into the choices, -1 follows the preset.
const ITEMS := {
	"q_shadow": ["Shadows", LMH, [0, 1, 2]], "q_gi": ["Bounce light", OLMH, [0, 1, 3]], "q_ssao": ["Shading", OLMH, [0, 1, 3]],
	"q_ssil": ["Soft light", OLMH, [0, 0, 0]], "q_ssr": ["Reflections", OLMH, [0, 0, 3]], "q_fog": ["Haze", OLMH, [0, 1, 3]],
	"q_up": ["Upscaling", ["Off", "FSR", "DLSS"], [0, 0, 0]],
	"q_aa": ["Smoothing", ["Off", "Med", "High"], [1, 1, 2]], "q_tex": ["Textures", LMH, [0, 1, 2]], "q_lod": ["Detail", LMH, [0, 1, 2]],
	"q_crowd": ["Crowds", LMH, [0, 1, 2]],
}
const UP_SCALE := 0.67   ## ...and with Upscaling on, at most this: FSR 2 builds the full picture from the last few frames
const SCALE := [0.6, 0.85, 1.0]   ## what each preset renders the world at (`settings.q_scale`, -1 follows the preset)


static func level() -> int:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--gfx")
	if i >= 0 and i + 1 < a.size():
		return clampi(a[i + 1].to_int(), 0, 2)
	return clampi(int(GameState.settings.get("gfx", 2)), 0, 2)


## A row's choices on this PC: DLSS only with an RTX card and NVIDIA's files (addons/latency_upscaling, README.md "Upscaling").
static func choices(key: String) -> Array:
	var all: Array = ITEMS[key][1]
	return all.slice(0, 2) if key == "q_up" and not (_nvidia() and _nvidia().is_dlss_supported()) else all


## The add-on, by name: it is there on Windows only.
static func _nvidia() -> Object:
	return Engine.get_singleton("LatencyUpscaling") if Engine.has_singleton("LatencyUpscaling") else null


static func pick(key: String) -> int:
	var preset: int = ITEMS[key][2][level()]
	var v := int(GameState.settings.get(key, -1))
	return preset if v < 0 or "--gfx" in OS.get_cmdline_user_args() else mini(v, choices(key).size() - 1)   # DLSS picked on another PC: FSR where there is none


## What the world is drawn at, against the screen: the Render scale, and a resolution under the screen's own in fullscreen. The UI stays sharp.
static func scale() -> float:
	return maxf(0.25, scale_picked() * full_scale(GameState.settings, screen()))


static func scale_picked() -> float:
	var v := float(GameState.settings.get("q_scale", -1.0))
	return (minf(SCALE[level()], UP_SCALE) if pick("q_up") > 0 else SCALE[level()]) if v < 0.0 or "--gfx" in OS.get_cmdline_user_args() else clampf(v, 0.5, 1.0)


## True once a row differs from what the preset would pick.
static func custom() -> bool:
	for key in ITEMS:
		if pick(key) != ITEMS[key][2][level()]:
			return true
	return float(GameState.settings.get("q_scale", -1.0)) >= 0.0 and not is_equal_approx(scale_picked(), SCALE[level()])


## Picking a preset drops every per-effect choice.
static func follow_preset() -> void:
	for key in ITEMS:
		GameState.settings[key] = -1
	GameState.settings["q_scale"] = -1.0


## The world environment's effects. NightSky.grade sets their looks; this only says which run, and how fine.
static func env(e: Environment) -> void:
	var b := float(GameState.settings.get("bright", 1.0))   # the Brightness slider, on top of the sky's own exposure
	e.adjustment_enabled = not is_equal_approx(b, 1.0)
	e.adjustment_brightness = b
	e.ssao_enabled = pick("q_ssao") > 0
	e.ssil_enabled = pick("q_ssil") > 0
	var ssr := pick("q_ssr")
	e.ssr_enabled = ssr > 0
	if ssr > 0:
		e.ssr_max_steps = [16, 32, 48][ssr - 1]
	var gi := pick("q_gi")
	e.sdfgi_enabled = gi > 0
	if gi > 0:
		e.sdfgi_cascades = gi + 1
		e.sdfgi_min_cell_size = [0.25, 0.2, 0.15][gi - 1]
	e.volumetric_fog_enabled = pick("q_fog") > 0


## The first-person hands' own viewport (Hands): a full-screen pass of its own, so its extras cost as much as the world's.
static func hands(vp: SubViewport, e: Environment) -> void:
	var q := level()
	vp.msaa_3d = Viewport.MSAA_DISABLED if pick("q_aa") == 0 else (Viewport.MSAA_4X if q >= 2 else Viewport.MSAA_2X)
	vp.scaling_3d_scale = 1.0 if pick("q_up") > 0 else scale()   # upscaled one by one they would be a second FSR pass; whole, they stay sharp
	e.ssao_enabled = false   # a full-screen pass for shade nobody could see on the mittens
	var b := float(GameState.settings.get("bright", 1.0))   # the mittens brighten with the world
	e.adjustment_enabled = not is_equal_approx(b, 1.0)
	e.adjustment_brightness = b


## Renderer-wide: shadow map sizes and filtering, effect sample quality, resolution scale, MSAA, textures and mesh detail.
static func renderer(root: Viewport) -> void:
	var sh := pick("q_shadow")
	var size: int = [2048, 4096, 8192][sh]
	var soft: int = [RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][sh]
	RenderingServer.directional_shadow_atlas_set_size(mini(size, 4096), true)   # 8192 cost 10% of a fullscreen frame (the hands' own light fills one too) for the same blurred look
	RenderingServer.gi_set_use_half_resolution(true)   # bounce light is smooth: half the pixels look the same
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	root.positional_shadow_atlas_size = size
	var fog: int = [48, 48, 64, 96][pick("q_fog")]
	RenderingServer.environment_set_volumetric_fog_volume_size(fog, fog)
	# High matches project.godot: SSAO Ultra at full resolution (at half it was a smudge), SSIL Medium (the last arguments are the engine defaults)
	var ao := pick("q_ssao")
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA if ao == 3 else maxi(ao, 1), ao < 3, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(maxi(pick("q_ssil") - 1, 0), true, 0.5, 4, 50.0, 300.0)
	var up := pick("q_up") > 0
	var aa := 0 if up else pick("q_aa")   # FSR 2 smooths edges itself: MSAA under it costs 2-3 ms for nothing
	root.msaa_3d = Viewport.MSAA_4X if aa == 2 else Viewport.MSAA_DISABLED   # never 2x: the depth texture the fog quad reads comes out as stripes in some views (the town's river by day, RX 6800 XT, 2026-12-23)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa > 0 else Viewport.SCREEN_SPACE_AA_DISABLED   # thin fence rails and branches MSAA misses; SMAA, not TAA: TAA smeared the falling snow
	root.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][pick("q_tex")]
	SmallTextures.use(2 - pick("q_tex"))
	root.mesh_lod_threshold = [4.0, 2.0, 1.0][pick("q_lod")]
	var cheap := 1.0 if pick("q_lod") == 0 else 0.0
	RenderingServer.global_shader_parameter_set("ck_cheap", cheap)
	RenderingServer.global_shader_parameter_set("snow_cheap", cheap)
	var s := scale()
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if up else Viewport.SCALING_3D_MODE_BILINEAR   # no FSR of any kind unless it is picked (Kevin, 2026-12-30)
	root.scaling_3d_scale = s
	var nv := _nvidia()
	if nv and root is Window:   # it takes over from FSR 2 in the game's own picture, at the size its mode asks for: the one nearest our scale
		nv.set("dlss_quality", 1 if s > 0.83 else 2 if s > 0.62 else 3 if s > 0.54 else 4)   # DLAA (whole), Quality (67%), Balanced (58%), Performance (50%)
		nv.set("dlss_enabled", pick("q_up") == 2)


## The sun or moon: every metre and split of its shadow is geometry drawn again. NightSky.grade calls it for High's own look.
static func sun(l: DirectionalLight3D) -> void:
	var sh := pick("q_shadow")
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if sh == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_max_distance = [25.0, 35.0, 45.0][sh]
	l.directional_shadow_blend_splits = sh == 2


## Shadows on Low: a lamp that draws the whole inn into its six shadow faces (the porch light, 3 million triangles) sees only the box inside
## the log walls (Fire.LAMP_LAYER), which keeps its light out of the room.
static func lamp(l: Light3D) -> void:
	var fire: GDScript = load("res://scripts/fire.gd")   # not by their class names: GameState needs this script first of all, and they pull in the whole game (5 s, see boot.gd)
	var tune: GDScript = load("res://scripts/perf_tune.gd")
	if not l is OmniLight3D or not l.shadow_enabled:
		return
	if l.shadow_caster_mask & fire.WALL_LAYER and l.name == "Hearth":   # the walls always; the furniture's shadows not on Low
		l.shadow_caster_mask = fire.WALL_LAYER | (0 if pick("q_shadow") == 0 else fire.FURNITURE_LAYER)
		return
	if not l.has_meta("casters"):
		l.set_meta("casters", l.shadow_caster_mask)
	l.shadow_caster_mask = fire.LAMP_LAYER if pick("q_shadow") == 0 else l.get_meta("casters") & ~tune.FAR_LAYER


## How much of the town's background crowd is out, 0..1.
static func crowd() -> float:
	return [0.35, 0.7, 1.0][pick("q_crowd")]


## Frame caps the Graphics tab offers (`settings.fps` is the index; 0 is no cap).
const FPS := [0, 30, 60, 120, 144]


const SIZES := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3840, 2160)]


## The size of the screen the game is on.
static func screen() -> Vector2i:
	return DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)


## The resolutions to pick from on a screen: the usual ones of its shape, and its own last. A very wide screen gets parts of its own in
## fullscreen, and 16:9 windows.
static func sizes(on: Vector2i, full: bool) -> Array:
	var shape := float(on.x) / on.y
	var wide := shape > 1.8
	var out := SIZES.filter(func(s): return s.x < on.x and s.y < on.y and absf(float(s.x) / s.y - (16.0 / 9.0 if wide else shape)) < 0.02)
	if wide and full:
		out = [on / 2, on * 3 / 4]
	if out.is_empty():
		out = [on * 3 / 4]
	out.append(on)
	return out


## The one of `list` nearest to `want`, by height first: 1080p stays 1080p on a very wide screen.
static func nearest(list: Array, want: Vector2i) -> Vector2i:
	var best: Vector2i = list[0]
	for s: Vector2i in list:
		if absi(s.y - want.y) * 100 + absi(s.x - want.x) < absi(best.y - want.y) * 100 + absi(best.x - want.x):
			best = s
	return best


static func full_scale(s: Dictionary, on: Vector2i) -> float:
	if not s.get("full", false) or s.get("res", Vector2i.ZERO) == Vector2i.ZERO:
		return 1.0
	return float(nearest(sizes(on, true), s.res).y) / on.y


## Fullscreen and the resolution (`settings.full`, `settings.res`). Run at load and when either changes (then `apply` too). Fullscreen always covers the screen at
## its own resolution, as Windows wants it; a lower one is what the world is drawn at (`scale`).
static func window() -> void:
	if DisplayServer.get_name() != "headless":
		var is_full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		var picked: Vector2i = GameState.settings.get("res", Vector2i.ZERO)
		if GameState.settings.get("full", false):
			if not is_full:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif is_full or picked != Vector2i.ZERO:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			if picked != Vector2i.ZERO:
				var at := DisplayServer.window_get_current_screen()
				var size := nearest(sizes(screen(), false).slice(0, -1), picked)   # the screen's own would hide the title bar
				var room := DisplayServer.screen_get_usable_rect(at)
				DisplayServer.window_set_size(size)
				DisplayServer.window_set_position(room.position + Vector2i((room.size.x - size.x) / 2, maxi(32, (room.size.y - size.y) / 2)))   # 32: the title bar stays on the screen


## Vsync and the frame cap (`settings.vsync`, `settings.fps`). Run at load and when either changes.
static func display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if GameState.settings.get("vsync", true) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS[clampi(int(GameState.settings.get("fps", 0)), 0, FPS.size() - 1)]
	_fps_counter.call_deferred()


## The FPS counter toggle (`settings.fps_show`): a small number in the top right corner.
static func _fps_counter() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var have := root.get_node_or_null("FpsCounter")
	if not GameState.settings.get("fps_show", false):
		if have:
			have.free()
		return
	if have:
		return
	var layer := CanvasLayer.new()
	layer.name = "FpsCounter"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var l := UiStyle.label(UiStyle.PIXEL, 12, UiStyle.CREAM_DIM, 0.1, HORIZONTAL_ALIGNMENT_RIGHT)
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_left = -130.0
	l.offset_right = -12.0
	l.offset_top = 8.0
	layer.add_child(l)
	var t := Timer.new()
	t.wait_time = 0.25
	t.autostart = true
	t.timeout.connect(func(): l.text = "%d FPS" % Engine.get_frames_per_second())
	layer.add_child(t)
	root.add_child(layer)


## After the setting changes: the renderer, every world environment in the tree, and the hands.
static func apply(tree: SceneTree) -> void:
	renderer(tree.root)
	for we in tree.root.find_children("*", "WorldEnvironment", true, false):
		if (we as WorldEnvironment).environment:
			env((we as WorldEnvironment).environment)
	for l in tree.get_nodes_in_group("quality_sun"):
		sun(l)
	for l in tree.root.find_children("*", "OmniLight3D", true, false):
		lamp(l)
	for vp in tree.get_nodes_in_group("quality_hands"):
		hands(vp, vp.get_meta("env"))
