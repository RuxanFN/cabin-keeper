class_name Quality
## The Graphics tab's Quality setting (`GameState.settings.gfx`: 0 Low, 1 Medium, 2 High; `-- --gfx N` overrides it for one run).
## High is the full 2.0 look, less what cost much and nobody could tell in pictures side by side: screen-space bounce (SDFGI
## already carries the hearth's light) and 4x MSAA are off unless their own row is turned up. Medium drops reflections
## and the finest GI cascade and coarsens shadows and haze. Low also drops GI, haze and contact shade and renders the world at 75% with FSR
## (the UI stays sharp). Measured in PERF.md.
## NightSky.grade and Hands call env()/hands() when they build; changing the setting calls apply() to update what is on screen.

const NAMES := ["Low", "Med", "High"]
const LMH := ["Low", "Med", "High"]
const OLMH := ["Off", "Low", "Med", "High"]
## Each effect's own row: [label, choices, what the Low / Med / High preset picks]. `settings[key]` is an index into the choices, -1 follows the preset.
const ITEMS := {
	"q_shadow": ["Shadows", LMH, [0, 1, 2]], "q_gi": ["Bounce light", OLMH, [0, 2, 3]], "q_ssao": ["Shading", OLMH, [0, 3, 3]],
	"q_ssil": ["Soft light", OLMH, [0, 0, 0]], "q_ssr": ["Reflections", OLMH, [0, 0, 3]], "q_fog": ["Haze", OLMH, [0, 2, 3]],
	"q_aa": ["Smoothing", ["Off", "Med", "High"], [0, 1, 1]], "q_tex": ["Textures", LMH, [2, 2, 2]], "q_lod": ["Detail", LMH, [2, 2, 2]],
}
const SCALE := [0.75, 1.0, 1.0]   ## what each preset renders the world at (`settings.q_scale`, -1 follows the preset)
const MAC_ROWS := [720.0, 1080.0, 1440.0]   ## on a Mac a preset draws the world at most this many pixels high: a Retina window has about 1,900


static func level() -> int:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--gfx")
	if i >= 0 and i + 1 < a.size():
		return clampi(a[i + 1].to_int(), 0, 2)
	return clampi(int(GameState.settings.get("gfx", 2)), 0, 2)


static func pick(key: String) -> int:
	var preset: int = ITEMS[key][2][level()]
	var v := int(GameState.settings.get(key, -1))
	return preset if v < 0 or "--gfx" in OS.get_cmdline_user_args() else mini(v, ITEMS[key][1].size() - 1)


static func scale() -> float:
	var v := float(GameState.settings.get("q_scale", -1.0))
	return preset_scale() if v < 0.0 or "--gfx" in OS.get_cmdline_user_args() else clampf(v, 0.5, 1.0)


static func preset_scale() -> float:
	if OS.get_name() != "macOS" or DisplayServer.get_name() == "headless":
		return SCALE[level()]
	return fit(level(), DisplayServer.window_get_size().y)


## The scale that keeps a window `rows` pixels high within the Mac's MAC_ROWS, in the Resolution slider's 5% steps.
static func fit(q: int, rows: int) -> float:
	return clampf(snappedf(MAC_ROWS[q] / maxf(rows, 1.0), 0.05), 0.5, SCALE[q])


## True once a row differs from what the preset would pick.
static func custom() -> bool:
	for key in ITEMS:
		if pick(key) != ITEMS[key][2][level()]:
			return true
	return not is_equal_approx(scale(), preset_scale())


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
	e.ssao_enabled = false   # a full-screen pass for shade nobody could see on the mittens
	var b := float(GameState.settings.get("bright", 1.0))   # the mittens brighten with the world
	e.adjustment_enabled = not is_equal_approx(b, 1.0)
	e.adjustment_brightness = b


## Renderer-wide: shadow map sizes and filtering, effect sample quality, resolution scale, MSAA, textures and mesh detail.
static func renderer(root: Viewport) -> void:
	var sh := pick("q_shadow")
	var size: int = [2048, 4096, 8192][sh]
	var soft: int = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][sh]
	RenderingServer.directional_shadow_atlas_set_size(mini(size, 4096), true)   # 8192 cost 10% of a fullscreen frame (the hands' own light fills one too) for the same blurred look
	RenderingServer.gi_set_use_half_resolution(true)   # bounce light is smooth: half the pixels look the same
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	root.positional_shadow_atlas_size = size
	var fog: int = [48, 48, 64, 96][pick("q_fog")]
	RenderingServer.environment_set_volumetric_fog_volume_size(fog, fog)
	# High matches project.godot: SSAO High, SSIL Medium (the arguments after the first are the engine defaults)
	RenderingServer.environment_set_ssao_quality(maxi(pick("q_ssao"), 1), true, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(maxi(pick("q_ssil") - 1, 0), true, 0.5, 4, 50.0, 300.0)
	var aa := pick("q_aa")
	root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa]   # with SMAA on top, 2x looks like 4x and costs half
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa > 0 else Viewport.SCREEN_SPACE_AA_DISABLED   # thin fence rails and branches MSAA misses; SMAA, not TAA: TAA smeared the falling snow
	root.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][pick("q_tex")]
	root.mesh_lod_threshold = [4.0, 2.0, 1.0][pick("q_lod")]
	resolution(root)


## Also run when the window changes size: a Mac's preset scale depends on it.
static func resolution(root: Viewport) -> void:
	var s := scale()
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = s


## Frame caps the Graphics tab offers (`settings.fps` is the index; 0 is no cap).
const FPS := [0, 30, 60, 120, 144]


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
	for vp in tree.get_nodes_in_group("quality_hands"):
		hands(vp, vp.get_meta("env"))
