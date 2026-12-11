class_name Quality
## The Graphics tab's Quality setting (`GameState.settings.gfx`: 0 Low, 1 Medium, 2 High; `-- --gfx N` overrides it for one run).
## High is the full 2.0 look. Medium drops what costs most and shows least: screen-space bounce (SDFGI already carries the
## hearth's light), reflections, the finest GI cascade, the mittens' own contact shade, and halves the shadow maps. Low also drops
## GI, haze and contact shade and renders the world at 75% with FSR (the UI stays sharp). Measured in PERF.md.
## NightSky.grade and Hands call env()/hands() when they build; changing the setting calls apply() to update what is on screen.

const NAMES := ["Low", "Med", "High"]


static func level() -> int:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--gfx")
	if i >= 0 and i + 1 < a.size():
		return clampi(a[i + 1].to_int(), 0, 2)
	return clampi(int(GameState.settings.get("gfx", 2)), 0, 2)


## The world environment's effects. NightSky.grade sets their looks; this only says which run, and how fine.
static func env(e: Environment) -> void:
	var q := level()
	e.ssao_enabled = q >= 1
	e.ssil_enabled = q >= 2
	e.ssr_enabled = q >= 2
	e.sdfgi_enabled = q >= 1
	e.sdfgi_cascades = 4 if q >= 2 else 3
	e.sdfgi_min_cell_size = 0.15 if q >= 2 else 0.2
	e.volumetric_fog_enabled = q >= 1


## The first-person hands' own viewport (Hands): a full-screen pass of its own, so its extras cost as much as the world's.
static func hands(vp: SubViewport, e: Environment) -> void:
	var q := level()
	vp.msaa_3d = Viewport.MSAA_4X if q >= 2 else (Viewport.MSAA_2X if q == 1 else Viewport.MSAA_DISABLED)
	e.ssao_enabled = q >= 2


## Renderer-wide: shadow map sizes and filtering, volumetric fog grid, resolution scale and MSAA of the main window.
static func renderer(root: Viewport) -> void:
	var q := level()
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	root.positional_shadow_atlas_size = [2048, 4096, 8192][q]
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 96][q], [64, 64, 96][q])
	root.msaa_3d = Viewport.MSAA_DISABLED if q == 0 else Viewport.MSAA_4X   # 4x as before this setting: at 2x the depth texture the fog quad reads came out as stripes
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q >= 1 else Viewport.SCREEN_SPACE_AA_DISABLED   # thin fence rails and branches MSAA misses; SMAA, not TAA: TAA smeared the falling snow
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 0.75 if q == 0 else 1.0


## After the setting changes: the renderer, every world environment in the tree, and the hands.
static func apply(tree: SceneTree) -> void:
	renderer(tree.root)
	for we in tree.root.find_children("*", "WorldEnvironment", true, false):
		if (we as WorldEnvironment).environment:
			env((we as WorldEnvironment).environment)
	for vp in tree.get_nodes_in_group("quality_hands"):
		hands(vp, vp.get_meta("env"))
