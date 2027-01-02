class_name InnDress
extends RefCounted
## Everything 1.0's dressCabin() and its neighbours put inside (and just outside) the cabin, at the 1.0 positions:
## the Blender furniture and decor from the synced glTFs, the three windows (frame, glass, frost, double sash), curtains,
## string lights, the tree, the peg rail, the woodpile with its shelter, the chopping block with the axe, the shovel.
## Pieces tied to a shop upgrade (or a gift, or the inn's reputation) are placed too and shown when `refresh()` finds
## their gate open; run with `-- --all-up` to see them all. Mechanics (sleeping, cooking, the candle flame, wiping frost)
## come in later PRs: this only places things. Built by inn.gd in two passes: pieces with `col` first (so the
## trimesh colliders from static_collision.gd see them), the rest after.
## shortcut: 1.0's reputation pieces (tier1, tier3, cork, herbs) stay closed: the yard is what a new name brings (rank.gd); they show under --all-up.

const LIBS := ["cabin", "shell", "furniture", "decor", "extras", "items", "props", "kitchen", "treats", "snowman", "inside", "beds", "lamps", "cat", "sauna", "hottub", "porch", "bits", "slope"]
const CLAY := {"cabin": "clay_furniture.glb", "shell": "clay_cabin.glb", "kitchen": "kitchen.glb", "treats": "treats.glb", "snowman": "clay_snowman.glb", "inside": "clay_inside.glb", "beds": "clay_beds.glb", "lamps": "clay_lamps.glb", "cat": "clay_cat.glb", "sauna": "clay_sauna.glb", "hottub": "clay_hottub.glb", "porch": "clay_porch.glb", "bits": "clay_cabinbits.glb", "slope": "clay_ski_slope.glb"}   ## the last two are the room of 2026-12-28 (blender/clay_inside.py); 1.0's furniture and cabin in clay (blender/build_cabin_clay.py), same node and material names
const FERNS := preload("res://assets/frost_ferns.png")   ## the panes' three frost patterns (tools/frost_ferns.py)
const PANTRY_AT := Vector3(-2.21, 0, -2.64)   ## the dresser: its back to the back wall, between the counter and the hearth
const PANTRY_YAW := -PI / 2   ## the model and its goods face +x
const BREAD_AT := Vector3(-3.13, 0.86, -2.47)   ## these four are the treats' and the cocoa's too
const PIE_AT := Vector3(-3.55, 0.86, -2.25)
const COFFEE_AT := Vector3(-3.70, 0.86, -2.70)
const KIT_AT := Vector3(-3.13, 0.86, -2.76)
const U := Vector3.ONE

## [lib:model, position, yaw, scale, gate ("" = always), solid]
const PLACES := [
	# the kitchen corner: the counter runs along the back and the left wall to the dresser, which stands a step from the pot (docs/Notes/Inn layout.md)
	["inside:In_counter", Vector3.ZERO, 0.0, U, "", true],
	["inside:Item_shelf", PANTRY_AT, PANTRY_YAW, U, "", true],
	["inside:In_shelfplant", Vector3(-2.90, 2.072, -2.40), 0.0, U, "", false],
	["inside:In_mugshelf", Vector3(-3.46, 1.36, -2.95), 0.0, Vector3(0.88, 1, 1), "", false],
	["inside:In_panrail", Vector3(-3.95, 1.68, -2.32), PI / 2, U, "", false],
	["inside:In_rugrunner", Vector3(-2.72, 0, -1.45), PI / 2, U, "", false],
	["treats:Treat_breadset", BREAD_AT, 0.0, U, "bread", false],
	["treats:Treat_pieset", PIE_AT, PI / 2, U, "pie", false],
	["treats:Treat_cookieset", KIT_AT, 0.0, U, "cookies", false],
	["treats:Treat_mill", COFFEE_AT + Vector3(-0.06, 0, -0.08), 0.6, U, "coffee", false],
	["treats:Treat_drip", COFFEE_AT + Vector3(0.12, 0, 0.06), 0.8, U, "coffee", false],
	# the hearth: the fire, the rug and the two chairs share one middle line, x 0
	["bits:Item_cauldron", Vector3(0.38, 0.55, -2.5), 0.0, U, "", false],
	["cabin:Item_kettle", Vector3(-1.02, 0.14, -2.18), 2.64, U, "", false],   # its spout to the left, as you pour it (cocoa_mug.gd)
	["cabin:Item_dutchoven", Vector3(1.02, 0.14, -2.18), -0.4, U, "cookies", false],
	["treats:Treat_skillet", Vector3(-0.25, 0.135, -2.17), -0.35, U, "skillet", false],
	["treats:Treat_fork", Vector3(1.30, 0.135, -2.17), 0.0, U, "toastfork", false],
	["inside:Item_slowpot", Vector3(-0.44, 0.3, -2.58), 0.0, U, "pot2", false],
	["inside:Up_firedogs", Vector3(0, 0.15, -2.52), 0.0, U, "hearth", false],
	["inside:In_rugplain", Vector3(0, 0, -0.80), 0.0, U, "!gift_rug", false],   # until a guest gives you the big one (G.gifts.rug)
	["inside:In_rugbig", Vector3(0, 0, -0.75), 0.0, U, "gift_rug", false],
	["inside:Item_armchair", Vector3(1.25, 0, -0.60), -2.56, U, "", true],   # both turned to the fire
	["inside:Item_rocker", Vector3(-1.25, 0, -0.60), 2.56, U, "", true],
	["inside:In_sidetable", Vector3(-1.88, 0, -0.98), 0.5, U, "", true],
	["items:Item_logholder", LogRack.AT, 0.0, U, "!stove", true],   # where the stove will stand; what is in it: log_rack.gd
	["items:Item_logholder", LogRack.AT_STOVE, 0.0, U, "stove", true],
	["inside:Item_stove", Vector3(1.86, 0, -2.55), 0.0, U, "stove", true],
	["cat:Decor_catbasket", Cat.BASKET_AT, Cat.BASKET_YAW, U, "catbed", false],
	["cabin:Decor_clock", Vector3(1.50, 2.02, -2.94), 0.0, U, "", false],
	# the table, and the seats under the two windows: a pouf and a basket of wool until the cot and the window seat are bought
	["inside:Item_table", Vector3(-2.5, 0, 1.62), 0.0, U, "", true],
	["inside:In_tabledress", Vector3(-2.5, 0.801, 1.62), 0.0, U, "", false],
	["inside:In_stool", Vector3(-2.5, 0, 0.93), 0.0, U, "", true],
	["inside:In_stool", Vector3(-1.80, 0, 1.62), 0.9, U, "", true],
	["cabin:Decor_checkIn", Vector3(-2.27, 0.802, 1.90), 0.7, U, "", false],
	["inside:In_pouf", Vector3(-3.52, 0, -0.16), 0.3, U, "!cot", true],
	["beds:Item_cot", Vector3(-3.55, 0, 0.34), 0.0, U, "cot", true],
	["inside:In_yarn", Vector3(-2.75, 0, 2.66), 0.0, U, "!bench", true],
	["beds:Item_bench", Vector3(-2.05, 0, 2.66), 0.0, U, "bench", true],
	# the keeper's bed under the loft, and the record corner behind it
	["beds:Item_bed", Vector3(3.35, 0, 0.55), 0.0, U, "", true],
	["beds:Prop_loft", Vector3.ZERO, 0.0, U, "loft", true],
	["cabin:Decor_washstand", Vector3(3.74, 0, -1.10), -PI / 2, U * 0.9, "", true],   # between the bed's head and the gramophone, under the curtain's hem
	["decor:Decor_gramophone", Vector3(3.55, 0, -2.35), -PI / 4, U, "", false],
	["inside:In_ruground", Vector3(2.98, 0, -1.55), 0.0, U * 0.85, "gift_record", false],   # to stand on in the record corner
	# by the door
	["inside:In_doormat", Vector3(2.0, 0, 2.52), 0.0, U, "", false],
	["inside:In_boots", Vector3(1.10, 0, 2.74), PI, U, "", true],   # under the pegs
	["items:Item_chest", Vector3(0.38, 0, 2.68), PI, U, "", true],
	["items:Item_coat", Vector3(0.72, 1.8, 2.875), 0.0, U, "", false],   # on the peg rail, clear of the bookcase (cellar.gd)
	["plant:Item_bigplant", Vector3(3.36, 0, 2.38), 0.0, U, "", true],   # a tall fig, not a Christmas tree (Christian, 2026-12-27)
	["inside:In_ruground", Vector3(3.36, 0, 2.38), 0.0, U * 0.95, "", false],
	# small upgrades, each in a place kept free for it
	["decor:Decor_spices", Vector3(-3.94, 1.30, -1.36), PI / 2, U, "spices", false],   # over the tap
	["decor:Decor_books", Vector3(3.60, 1.75, -2.945), 0.0, U, "nookquiet", false],   # over the gramophone, beside the record shelf
	["decor:Decor_plantTall", Vector3(-3.58, 0, 2.58), 0.6, U * 0.9, "plants", false],
	["decor:Decor_plantSmall", Vector3(-3.89, 1.01, -0.15), 1.2, U, "plants", false],
	["slope:Poster", Vector3(2.27, 1.62, -2.95), 0.0, U, "ski_poster", false],   # won skiing (ski_run.gd)
	["slope:Trophy", Vector3(0.45, 1.60, -2.36), 0.0, U, "ski_trophy", false],   # on the mantel, for three stars under the lamps
	["decor:Decor_frame", Vector3(3.95, 1.75, -0.88), -PI / 2, U * 0.8, "paintings", false],
	["decor:Decor_frame2", Vector3(-3.95, 1.6, -0.82), PI / 2, U * 0.72, "paintings", false],
	["extras:Up_quiltstack", Vector3(0.38, 0.505, 2.68), 0.0, U, "quilts", false],   # on the lid of the supply chest
	["lamps:Lamp_globe", Vector3(-3.30, 0, 1.90), 0.0, U, "lamps", false],
	["lamps:Lamp_cottage", Vector3(3.88, 1.11, -1.9), -PI / 2, U * 0.72, "lamps", false],
	["lamps:Lamp_acorn", Vector3(-1.70, 1.01, 2.88), PI, U, "lamps", false],
	["inside:Deco_corkboard", Vector3(0.86, 2.15, 2.925), PI, U * 0.8, "cork", false],   # over the pegs
	["inside:Deco_herbs", Vector3(-3.92, 2.3, -1.05), PI / 2, U, "herbs", false],
	["inside:Deco_visitorShelf", Vector3(-3.98, 1.2, 2.35), PI / 2, U, "", true],
	# outside
	["cabin:Item_woodrack", WOODPILE_AT, PI / 2, Vector3(0.72, 1, 1), "", true],   # across the porch's left end, clear of the front window
	["snowman:Item_snowman", Vector3(3.85, -0.15, 7.5), -2.75, U, "rank3", true],   # the yard snowman (blender/build_snowman.py); the yard is at -.06 here and his foot sits ~9 cm into it, packed, not perched
	["items:Item_stump", Vector3(0.9, 0, 6.6), 0.0, U, "", true],
	["extras:Deco_sign", Vector3(2.0, 3.06, 5.13), 0.0, U, "tier1", false],   # in the porch's gable, over the door
	["bits:Deco_plaque", Vector3(2.9, 1.45, 3.25), 0.0, U, "tier3", false],
	["props:Prop_feeder", Vector3(-1.6, 0, 6.8), 0.0, U, "feeder", true],
	["props:Prop_telescope", Vector3(-3.1, 0, 7.9), 0.0, U, "telescope", true],
	["props:Prop_innsign", Vector3(0.75, 0, 10.85), PI, U, "innsign", true],
	["extras:Prop_portapotty", Vector3(-5.12, 0, 2.7), -PI / 2, U, "", true],
	["extras:Prop_portapotty", Vector3(-5.12, 0, 1.72), -PI / 2, U, "potty2", true],
	["sauna:Prop_barrelsauna", Vector3(-6.5, 0, -6.0), PI / 2, U, "sauna", true],
	["hottub:Prop_hottub", Vector3(2.0, 0, -5.3), PI / 2, U, "hottub", true],   # its steps towards the fire circle, its stove to the dock: you look over the pond
	["porch:Decor_woodsled", Vector3(-0.35, 0, 6.55), 0.15, U, "sled", true],   # 2.0: right of the chopping stump (seen from the porch), off the path where 1.0 had it (1.9, 7.0)
]
## the three windows: [axis, wall coordinate, o = {c, w, y0, y1}] as WIN_FRONT/LEFT/RIGHT; curtain rod position and yaw
const WINDOWS := [
	["x", 3.1, -2.05, 2.0, 1.0, 2.05, Vector3(-2.05, 2.15, 2.74), PI],
	["z", -4.1, 0.3, 1.3, 1.0, 2.05, Vector3(-3.74, 2.15, 0.3), PI / 2],
	["z", 4.1, -1.9, 1.0, 1.1, 1.95, Vector3(3.74, 2.05, -1.9), -PI / 2],
]
const HEAD_AT := {"w200": 0.19, "w130": 0.065, "w100": 0.065}   ## the lintel's top over the opening, for its snow (build_cabin_clay.py `hi`)
const WOODPILE_AT := Vector3(-3.78, 0, 4.0)   ## its open side faces +x, along the porch
const WOODPILE_LOGS := 20   ## 5 rows of 6 - row, the most it holds (Christian, 2027-01-01); N.pile of them show
const STRING_COLS := [0xFFB347, 0xFFC66E, 0xFFA840]   ## all warm in the room (Kevin, 2026-12-28: "coziness first")

var inn: Node3D
var model: Node3D
var settle: Array[Node3D] = []   ## yard pieces to drop onto the terrain once in the tree (inn.gd): this may build off it
var frost: Array[ShaderMaterial] = []
var stir: CurtainStir
const WINSNOW := preload("res://assets/models/window_snow.glb")
var _libs := {}
var _gated: Array = []                 ## [{node, gate}]
var _pile: Array[Node3D] = []
var pile_shown := -1   ## the `n.pile` the logs were last shown for (chopping.gd)
var _args := OS.get_cmdline_user_args()
var _rng := RandomNumberGenerator.new()


func _init(p_inn: Node3D, p_model: Node3D) -> void:
	inn = p_inn
	model = p_model
	_rng.seed = 31
	for l in LIBS:
		_libs[l] = (load(lib_path(l)) as PackedScene).instantiate()
		Boot.pump()   # the splash moves on (boot.gd)
	painted(_libs.kitchen)
	painted(_libs.treats)


## Turns on the wood and iron painted in the corners: the import leaves that off.
static func painted(lib: Node) -> void:
	for m in meshes(lib):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name.begins_with("Prep"):
				mat.vertex_color_use_as_albedo = true


static func lib_path(l: String) -> String:
	return "res://assets/models/" + CLAY.get(l, l + ".gltf")


## One of the last cabin pieces in clay (blender/build_clay_cabinbits.py), for whoever wants its own.
static func bit(piece: String) -> Node3D:
	var lib := (load(lib_path("bits")) as PackedScene).instantiate()
	var n := lib.get_node(piece) as Node3D
	n.owner = null
	lib.remove_child(n)
	lib.free()
	n.transform = Transform3D.IDENTITY
	return n


## Pass 1 places the pieces that get colliders, pass 2 everything else.
func build(solid: bool) -> void:
	for p in PLACES:
		if p[5] == solid:
			_place(p)
			Boot.pump()
	if solid:
		_pile_logs()
		return
	_table_things()
	Boot.pump()
	_windows()
	Boot.pump()
	_occluders()
	_curtains()
	Boot.pump()
	Boot.pump()
	_string_lights()
	Boot.pump()
	_peg_rail()
	_woodpile_shelter()
	Boot.pump()
	_porch_skirt()
	_small_lamps()
	Boot.pump()
	_sled_logs()
	_sign_lantern()
	_wall_lamp("PantryLamp", Vector3(-3.89, 1.52, -1.76), PI / 2)
	_wall_lamp("EntryLamp", Vector3(0.29, 2.17, 2.89), PI)   # 2.0: over the quilt chest, between the coat and the pegs
	_wood_grain()
	Boot.pump()
	refresh()


## 2.0: the flat 1.0 wood colours get a grain. One stretched noise, projected in world space (triplanar) so models need
## no UVs: long along x and z, so the log walls, beams and planks all run with it, plus a faint bumped relief and a
## little roughness play. The colours stay the models' (the texture only darkens by a few percent), and Decor copies
## these materials, so a bought paint keeps the grain under it.
const WOOD_RX := "^(Log[ABC]|Floor[123]|Plank2?|Beam|Wood|WoodLight|WoodDark|DoorWood2?|Roof[AB]|Deck[AB]|Timber|TrimGreen|DoorGreen2?)$"
static var _grain_tex: NoiseTexture2D
static var _grain_nrm: NoiseTexture2D
static var _wear_tex: NoiseTexture2D   ## big soft patches: hands, smoke and years darken some boards and logs more than others


## The splash calls this early (splash.gd): Godot draws a new noise texture's first picture on the main thread, 0.3 s for these.
static func make_grain() -> void:
	if _grain_tex:
		return
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	nz.fractal_octaves = 4
	nz.fractal_gain = 0.6
	nz.domain_warp_enabled = true      # the grain wanders round knots instead of running dead straight
	nz.domain_warp_amplitude = 14.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.88, 0.86, 0.84))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	_grain_tex = NoiseTexture2D.new()
	_grain_tex.width = 512
	_grain_tex.height = 512
	_grain_tex.seamless = true
	_grain_tex.noise = nz
	_grain_tex.color_ramp = ramp
	_grain_nrm = NoiseTexture2D.new()
	_grain_nrm.width = 512
	_grain_nrm.height = 512
	_grain_nrm.seamless = true
	_grain_nrm.noise = nz
	_grain_nrm.as_normal_map = true
	_grain_nrm.bump_strength = 3.0
	var wz := FastNoiseLite.new()
	wz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wz.frequency = 0.006
	wz.fractal_octaves = 3
	var wr := Gradient.new()
	wr.set_color(0, Color(0.8, 0.77, 0.74))
	wr.set_color(1, Color(1.0, 1.0, 1.0))
	_wear_tex = NoiseTexture2D.new()
	_wear_tex.width = 256
	_wear_tex.height = 256
	_wear_tex.seamless = true
	_wear_tex.noise = wz
	_wear_tex.color_ramp = wr


func _wood_grain() -> void:
	make_grain()
	var rx := RegEx.create_from_string(WOOD_RX)
	var done := {}
	for m in meshes(inn):
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as StandardMaterial3D
			if mat == null or done.has(mat) or mat.albedo_texture != null or not rx.search(mat.resource_name):
				continue
			done[mat] = true
			mat.albedo_texture = _grain_tex
			mat.normal_enabled = true
			mat.normal_texture = _grain_nrm
			mat.normal_scale = 0.35
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.35, 4.0, 0.35)   # metres: long grain along x and z, fine across it
			mat.uv1_triplanar_sharpness = 4.0
			mat.roughness = clampf(mat.roughness, 0.65, 0.85)
			mat.metallic_specular = 0.35
			mat.detail_enabled = true   # the wear patches, multiplied over the grain on the same world projection
			mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
			mat.detail_albedo = _wear_tex


func free_libs() -> void:
	for l in _libs.values():
		l.free()
	_libs.clear()


static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		out.append(m)
	return out


static func mat_name(m: MeshInstance3D, surf: int) -> String:
	var mat := m.mesh.surface_get_material(surf) if m.mesh else null
	return mat.resource_name if mat else ""


func clone(spec: String) -> Node3D:
	var p := spec.split(":")
	if p[1] in Hands.OWN or Hands.clay_file(p[1]) != "":
		return Hands.clone_item(p[1])
	var src: Node = _libs[p[0]].get_node_or_null(p[1])
	if src == null:
		push_error("InnDress: no model " + spec)
		return null
	return src.duplicate()


func _place(p: Array) -> Node3D:
	var piece := clone(p[0])
	if piece == null:
		return null
	piece.name = String(p[0]).split(":")[1]
	piece.transform = Transform3D(Basis(Vector3.UP, p[2]) * Basis.from_scale(p[3]), p[1])
	model.add_child(piece, true)
	_dress(piece, p[0])
	if p[1].y == 0.0 and Fire.outside_at(p[1].x, p[1].z):
		settle.append(piece)   # the yard terrain is under y 0: down onto it, not hovering
	if p[4] != "":
		_gated.append({"node": piece, "gate": p[4]})
	if p[4] in ["ski_poster", "ski_trophy"]:
		piece.add_to_group(p[4])
	return piece


## The little per-model fixes dressCabin makes.
func _dress(piece: Node3D, spec: String) -> void:
	for glow in {"inside:In_sidetable": [Vector3(-0.05, 0.62, -0.06)], "beds:Item_bed": [Vector3(0.30, 1.42, -0.90)],
			"lamps:Lamp_globe": [Vector3(0, 1.22, 0)], "lamps:Lamp_cottage": [Vector3(0, 0.13, 0)], "lamps:Lamp_acorn": [Vector3(0, 0.12, 0)]}.get(spec, []):   # the toadstool lamp, the one over the bed, and three you buy
		var g := OmniLight3D.new()
		g.light_color = Color("FFB45E")
		g.light_energy = 0.9 * NightSky.I2E
		g.omni_range = 1.9
		g.omni_attenuation = 1.6
		g.position = glow
		if spec in ["lamps:Lamp_cottage", "lamps:Lamp_acorn"]:   # small ones
			g.set_meta("k", 0.5)
		g.add_to_group("mains_lamp")   # NightSky._update_inn: dark while the inn sleeps, and in a power cut
		piece.add_child(g)
		for m in meshes(piece):
			for s in m.mesh.get_surface_count():
				if mat_name(m, s) == "ShadeGlow":
					var shade := m.get_active_material(s).duplicate() as StandardMaterial3D
					if spec == "lamps:Lamp_globe":
						shade.emission_energy_multiplier = 0.4   # so big a shade glares at full
					m.set_surface_override_material(s, shade)
					g.set_meta("shade", shade)
					g.set_meta("glow", shade.emission_energy_multiplier)
	if spec == "inside:Item_stove":   # 1.0 prop('stove'): PointLight(0xff8a3d, 2.4, 5, 2) at the firebox door
		var l := OmniLight3D.new()
		l.light_color = Color("ff8a3d")
		l.light_energy = 2.4 * NightSky.I2E
		l.omni_range = 5.0
		l.omni_attenuation = 2.0
		l.position = Vector3(0, 0.6, 0.45)
		l.set_meta("flicker", l.light_energy)   # LightFlicker sways it like a flame
		l.add_to_group("flicker_light")
		piece.add_child(l)
	for m in meshes(piece):
		for i in m.mesh.get_surface_count():
			var n := mat_name(m, i)
			if spec == "cabin:Item_woodrack" and n == "Ice":
				m.visible = false                       # no icicles at eye level
			elif spec == "inside:Item_stove" and n == "StoveGlow":
				m.set_surface_override_material(i, _glow(m.mesh.surface_get_material(i), Color("FF7A20"), 2.4))

func _glow(src: Material, col: Color, k: float) -> Material:
	var m := src.duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = k
	return m


func _std(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## The armchair and the rocker: 1.0 recolours their Fabric (red, green); (the model has its own throw; the spike's extra slab stuck out of the seat).
## The candle and two mugs, round the vase on the table.
func _table_things() -> void:
	var table: Vector3 = (model.get_node("Item_table") as Node3D).position + Vector3(0, 0.801, 0)
	var c := clone("bits:Item_candle")
	c.name = "TableCandle"
	c.position = table + Vector3(-0.10, 0, 0.36)
	c.scale = Vector3.ONE * 1.15
	model.add_child(c)
	var wick := Node3D.new()   # Item_candle's wick tip (build_clay_cabinbits.py), where 1.0 sets its flame
	wick.position = Vector3(0.006, 0.168, 0)
	c.add_child(wick)
	_flame_on(wick)
	for i in 2:
		var mg := clone("items:Item_mug")
		mg.name = "TableMug%d" % i
		mg.position = table + [Vector3(0.10, 0, -0.38), Vector3(0.38, 0, -0.08)][i]
		mg.rotation.y = i * 2.1 + 0.5
		mg.scale = Vector3.ONE * 1.25
		model.add_child(mg)
		for m in meshes(mg):
			for s in m.mesh.get_surface_count():
				if mat_name(m, s) == "MugRedClay":
					ClayLook.tint(m, s, [Color("557A8C"), Color("E2C28A")][i])
			if m.name == "CocoaTop" and i > 0:
				m.visible = false


func _aabb_in(m: MeshInstance3D, space: Node3D) -> AABB:
	return Hands._rel(m, space) * m.get_aabb()   # not global transforms: this runs before the inn is in the tree


## Occlusion culling (project setting): the log walls, the gables and the roof are occluders, the windows and the door left
## open. Without them, from inside the road's ridges and trees were drawn behind the walls (2,600 of 5,000 draw calls at the
## hearth), and from the yard the whole room was. Sizes from build_cabin.py: walls H 2.8 at x +-4.1 and z +-3.1, ridge PEAK
## 4.35 over z 0, eaves at z +-3.75.
const WALL_H := 2.8
const PEAK := 4.35
const EAVE := Vector2(3.75, 2.59)   ## the roof's eave: z, y
const DOOR_GAP := [2.0, 1.1, 0.0, 2.15]   ## build_cabin.py DOOR: centre x, width, y0, y1

func _occluders() -> void:
	var occ := Node3D.new()
	occ.name = "Occluders"
	model.add_child(occ)
	var holes := {"front": [DOOR_GAP], "back": [], "left": [], "right": []}
	for w in WINDOWS:
		holes["front" if w[0] == "x" else ("left" if w[1] < 0 else "right")].append([w[2], w[3], w[4], w[5]])
	for side in [["front", 3.1], ["back", -3.1], ["left", -4.1], ["right", 4.1]]:
		var x_axis: bool = side[0] in ["front", "back"]
		var half := 4.1 if x_axis else 3.1
		var rects: Array = []   # [a0, a1, y0, y1] along the wall, the openings 5 cm bigger all round
		var cur := -half
		var hs: Array = holes[side[0]]
		hs.sort_custom(func(a, b): return a[0] < b[0])
		for h in hs:
			var a0: float = h[0] - h[1] / 2 - 0.05
			var a1: float = h[0] + h[1] / 2 + 0.05
			rects.append([cur, a0, 0.0, WALL_H])
			rects.append([a0, a1, 0.0, maxf(h[2] - 0.05, 0.0)])
			rects.append([a0, a1, h[3] + 0.05, WALL_H])
			cur = a1
		rects.append([cur, half, 0.0, WALL_H])
		var turn := Basis.IDENTITY if x_axis else Basis(Vector3.UP, PI / 2)
		for r in rects:
			if r[1] - r[0] < 0.02 or r[3] - r[2] < 0.02:
				continue
			var q := QuadOccluder3D.new()
			q.size = Vector2(r[1] - r[0], r[3] - r[2])
			var a: float = (r[0] + r[1]) / 2
			var y: float = (r[2] + r[3]) / 2
			_occluder(occ, q, Transform3D(turn, Vector3(a, y, side[1]) if x_axis else Vector3(side[1], y, a)))
		if not x_axis:   # the gable over the side wall, up to the ridge
			var g := PolygonOccluder3D.new()
			g.polygon = PackedVector2Array([Vector2(-3.1, WALL_H), Vector2(3.1, WALL_H), Vector2(0, PEAK)])
			_occluder(occ, g, Transform3D(turn, Vector3(side[1], 0, 0)))
	for sz in [1.0, -1.0]:   # the two roof slopes, ridge to eave, the cabin's width and the overhang
		var up := Vector3(0, PEAK - EAVE.y, -sz * EAVE.x)
		var q := QuadOccluder3D.new()
		q.size = Vector2(9.0, up.length())
		var bx := Vector3.RIGHT
		var by := up.normalized()
		_occluder(occ, q, Transform3D(Basis(bx, by, bx.cross(by)), Vector3(0, (PEAK + EAVE.y) / 2, sz * EAVE.x / 2)))


## The wall's occluders leave the doorway open: with the door shut, the whole valley was drawn behind it (1,400 draws from the hearth).
## These are on the door and swing with it, round its small pane, which must stay a hole.
func _door_occluder(door: Node3D, pane: AABB) -> void:
	var all := Rect2(-0.05, -0.025, 1.2, 2.2)   # the doorway's opening, 5 cm over the leaf
	var hole := Rect2(pane.position.x, pane.position.y, pane.size.x, pane.size.y)
	for r: Rect2 in [Rect2(all.position.x, all.position.y, all.size.x, hole.position.y - all.position.y), Rect2(all.position.x, hole.end.y, all.size.x, all.end.y - hole.end.y),
			Rect2(all.position.x, hole.position.y, hole.position.x - all.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, all.end.x - hole.end.x, hole.size.y)]:
		var q := QuadOccluder3D.new()
		q.size = r.size
		_occluder(door, q, Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, r.get_center().y, 0.0)))


## The check: no wall's occluder covers a window's middle (they once stood mirrored on the side walls, and the outhouse and the trees went missing).
func window_blocked() -> String:
	for w in WINDOWS:
		var mid := Vector3(w[2], (w[4] + w[5]) / 2.0, signf(w[1]) * 3.1) if w[0] == "x" else Vector3(signf(w[1]) * 4.1, (w[4] + w[5]) / 2.0, w[2])
		for o: OccluderInstance3D in model.get_node("Occluders").get_children():
			var q := o.occluder as QuadOccluder3D
			var at := o.transform.affine_inverse() * mid
			if q and absf(at.x) < q.size.x / 2.0 and absf(at.y) < q.size.y / 2.0 and absf(at.z) < 0.3:
				return "an occluder stands in the window at %s: what is outside it disappears" % mid
	return ""


func _occluder(parent: Node3D, shape: Occluder3D, xf: Transform3D) -> void:
	var o := OccluderInstance3D.new()
	o.occluder = shape
	o.transform = xf
	parent.add_child(o)


func _windows() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.72, 0.84, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.1
	glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED   # the hearth light showed as a glowing orb on every pane from inside
	var door := model.find_child("Item_door", true, false) as Node3D
	var door_pane := AABB()
	for m in meshes(door):   # the front door's small pane
		for i in m.mesh.get_surface_count():
			if mat_name(m, i) == "DoorGlass":
				m.set_surface_override_material(i, glass)
				for v: Vector3 in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var at: Vector3 = Hands._rel(m, door) * v
					door_pane = AABB(at, Vector3.ZERO) if door_pane == AABB() else door_pane.expand(at)
	_door_occluder(door, door_pane.grow(0.02))
	var shader := load("res://shaders/frost.gdshader") as Shader
	for w in WINDOWS:
		var x_axis: bool = w[0] == "x"
		var wall: float = w[1]
		var c: float = w[2]
		var ww: float = w[3]
		var y0: float = w[4]
		var y1: float = w[5]
		var h := y1 - y0
		var cy := (y0 + y1) / 2
		var s := signf(wall)
		var root := Node3D.new()
		root.name = "Window_" + ("front" if x_axis else ("left" if wall < 0 else "right"))
		model.add_child(root)
		# pos(a, y, off): a runs along the wall, off goes out through it
		var at := func(a: float, y: float, off: float) -> Vector3:
			return Vector3(a, y, wall + off) if x_axis else Vector3(wall + off, y, a)
		var tag := "w200" if ww > 1.65 else ("w130" if ww > 1.15 else "w100")   # the sill's and lintel's snow (build_window_snow.py), banked in the frame's corners
		var turn := 0.0 if x_axis else (-PI / 2 if wall < 0 else PI / 2)
		var frame := clone("shell:Cabin_window_" + tag)   # the clay frame, its bars and the deep sill board inside
		frame.position = at.call(c, y0, 0.0)
		frame.rotation.y = turn
		root.add_child(frame)
		var sash := clone("shell:Cabin_sash_" + tag)   # the upgrade `windows`: a second wooden sash on the room side
		sash.name = "Sash"   # frost.gd slides it up while you wipe
		sash.position = frame.position
		sash.rotation.y = turn
		sash.visible = gate_open("windows")
		_gated.append({"node": sash, "gate": "windows"})
		root.add_child(sash)
		var lib := WINSNOW.instantiate()
		for part in ["Sill", "Head"]:
			var sn := lib.find_child("%s_%s" % [part, tag], true, false) as Node3D
			sn.get_parent().remove_child(sn)
			sn.owner = null
			sn.name = "WinSnow" + part
			sn.position = at.call(c, y0 + 0.03 if part == "Sill" else y1 + HEAD_AT[tag], 0.0)
			sn.rotation.y = turn
			root.add_child(sn)
		lib.free()
		var quad := QuadMesh.new()
		quad.size = Vector2(ww, h)
		var g := MeshInstance3D.new()
		g.name = "Glass"
		g.mesh = quad
		g.material_override = glass
		g.position = at.call(c, cy, 0.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var f := MeshInstance3D.new()
		f.name = "Frost"
		f.mesh = quad
		var fm := ShaderMaterial.new()
		fm.shader = shader
		fm.set_shader_parameter("level", 0.5)
		fm.set_shader_parameter("ferns", FERNS)
		fm.set_shader_parameter("pat", frost.size())   # each pane its own pattern, as 1.0 seeds them
		frost.append(fm)
		f.material_override = fm
		f.position = at.call(c, cy, -s * 0.02)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not x_axis:
			g.rotation.y = PI / 2
			f.rotation.y = PI / 2
		root.add_child(g)
		root.add_child(f)
		var pane := StaticBody3D.new()   # nothing is used through the glass (Usable.sees)
		pane.collision_layer = Fire.DOOR_BLOCK
		pane.collision_mask = 0
		pane.set_meta("pane", true)
		pane.position = g.position
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(ww + 0.2, h + 0.2, 0.04) if x_axis else Vector3(0.04, h + 0.2, ww + 0.2)   # into the frame, or a look slips past its edge
		pane.add_child(cs)
		root.add_child(pane)


func set_frost(level: float) -> void:
	for m in frost:
		m.set_shader_parameter("level", level)


## Curtains (Decor_curtains) fitted to each window like curtainAt: the model is for a 1.3 m window, panels 1.22 m long.
func _curtains() -> void:
	for i in WINDOWS.size():
		var w: Array = WINDOWS[i]
		var drop: float = (w[5] + 0.1) - (w[4] - 0.06)
		var g := Node3D.new()
		g.name = "Curtains%d" % i
		g.position = w[6]
		g.rotation.y = w[7]
		model.add_child(g)
		var m := clone("beds:Decor_curtains")
		m.scale = Vector3(minf(w[3] / 1.3, 1.25), drop / 1.22, 1)   # the wide one's end short of the bookcase
		g.add_child(m)
	var door: DoorSwing
	for c in inn.get_children():
		if c is DoorSwing:
			door = c
	stir = CurtainStir.new(model, door)   # the draught when the front door opens
	stir.name = "CurtainStir"
	model.add_child(stir)


## 1.0's lathe-turned bulb (bulbGeo), the little socket, and a thin wire between bulbs.
func _bulb_mesh(sc: float) -> ArrayMesh:
	var pts := [[0, 0], [0.0115, -0.002], [0.0125, -0.016], [0.019, -0.024], [0.025, -0.036], [0.026, -0.05], [0.022, -0.064], [0.014, -0.077], [0.005, -0.085], [0, -0.087]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10
	for i in pts.size() - 1:
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var p00 := Vector3(cos(a0) * pts[i][0], pts[i][1], sin(a0) * pts[i][0]) * sc
			var p01 := Vector3(cos(a1) * pts[i][0], pts[i][1], sin(a1) * pts[i][0]) * sc
			var p10 := Vector3(cos(a0) * pts[i + 1][0], pts[i + 1][1], sin(a0) * pts[i + 1][0]) * sc
			var p11 := Vector3(cos(a1) * pts[i + 1][0], pts[i + 1][1], sin(a1) * pts[i + 1][0]) * sc
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _emissive(c: int) -> StandardMaterial3D:
	var m := _std(Color.hex((c << 8) | 0xFF), 0.35)
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 2.2
	return m


const PORCH_LIGHTS := [[-4.2, -1.42], [-1.42, 1.42], [1.42, 4.2]]   ## x, post to post
const ROOF_LIGHTS := [[Vector3(-4.5, 2.44, 5.5), Vector3(-0.75, 2.44, 5.5)], [Vector3(-0.6, 2.52, 5.61), Vector3(2.0, 3.55, 5.61)], [Vector3(2.0, 3.55, 5.61), Vector3(4.55, 2.5, 5.61)],   ## along the porch roof and its gable
	[Vector3(4.65, 2.66, 3.82), Vector3(4.65, 4.38, 0.0)], [Vector3(4.65, 4.38, 0.0), Vector3(4.65, 2.66, -3.82)], [Vector3(-4.65, 2.66, 3.82), Vector3(-4.65, 4.38, 0.0)], [Vector3(-4.65, 4.38, 0.0), Vector3(-4.65, 2.66, -3.82)]]   ## and up both ends of the big one


## In the room and out in the yard, all warm. The coloured ones on the porch and the roof's edges came down (Kevin, 2026-12-29).
func _string_lights() -> void:
	var root := Node3D.new()
	root.name = "StringLights"
	model.add_child(root)
	var wire := _std(Color("1E2A1E"))
	var sock := _std(Color("1E2A1E"))
	var bulb_in := _bulb_mesh(0.75)
	var mats_in := STRING_COLS.map(func(c): return _emissive(c))
	# across the room under the ceiling, front and back
	for z in [-2.85, 2.85]:
		var pts: Array[Vector3] = []
		for i in 27:
			var t := i / 26.0
			pts.append(Vector3(-3.85 + t * 7.7, 2.65 - sin(t * PI) * 0.32, z))
		_strand(root, pts, bulb_in, mats_in, 0.75, wire, sock)
	# out in the yard, all of it warm: one mesh for each name of the cabin that brings some (Rank)
	var bulb_out := _bulb_mesh(1.0)
	var hang_up := func(rank: int, strands: Array, sc := 1.0) -> void:
		var yard := Node3D.new()
		yard.position.y = -0.05   # the bulbs hang under their wire
		root.add_child(yard)
		for pts: Array[Vector3] in strands:
			_strand(yard, pts, bulb_out, mats_in, sc, wire, sock)
		_one_mesh(yard)
		Rank.own(yard, rank)
	# along the porch's beam, from post to post
	hang_up.call(3, PORCH_LIGHTS.map(func(x): return _sag(Vector3(x[0], 2.34, 5.18), Vector3(x[1], 2.34, 5.18), 0.14)))
	# under the swing's eaves
	hang_up.call(4, [-0.80, 0.80].map(func(dz): return _sag(OutsideProps.SWING + Vector3(-1.25, 2.03, dz), OutsideProps.SWING + Vector3(1.25, 2.03, dz), 0.10)))
	# over the path: from the porch beam to the arch, one along each side
	hang_up.call(5, [[1.35, 1.62], [3.57, 3.30]].map(func(x): return _sag(Vector3(x[0], 2.42, 5.2), Vector3(x[1], 2.28, 10.85), 0.3)))
	# wound round the garland on the front fence, clear of the gate
	hang_up.call(5, [[-8.1, 1.5], [3.4, 8.1]].map(func(r):
		var pts: Array[Vector3] = []
		for i in roundi((r[1] - r[0]) / 0.2) + 1:
			var a := i * 1.35
			pts.append(Vector3(r[0] + i * 0.2, 0.72 + sin(a) * 0.10, YardFence.FZ1 + cos(a) * 0.15))
		return pts), 0.9)
	# round the fire out back: from the cabin's corner over the three poles and home again
	var hang := [Vector3(4.3, 2.42, -3.45)]
	for p: Vector3 in OutsideProps.POLES:
		hang.append(p + Vector3(0, 2.14, 0))   # the hook on a pole, which stands on the yard at -.06
	hang.append(hang[0])
	hang_up.call(6, range(4).map(func(k): return _sag(hang[k], hang[k + 1], 0.26, 0.34)))
	# along the roof's edges
	hang_up.call(7, ROOF_LIGHTS.map(func(e): return _sag(e[0], e[1], 0.0)))


func _sag(a: Vector3, b: Vector3, deep: float, step := 0.3) -> Array[Vector3]:
	var n := roundi(a.distance_to(b) / step)
	var pts: Array[Vector3] = []
	for i in n + 1:
		pts.append(a.lerp(b, float(i) / n) - Vector3(0, sin(float(i) / n * PI) * deep, 0))
	return pts


func _strand(root: Node3D, pts: Array[Vector3], bulb: Mesh, mats: Array, sc: float, wire: Material, sock: Material) -> void:
	for i in pts.size():
		var p := pts[i] + Vector3(0, 0.03, 0)
		var s := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.009 * sc
		cyl.bottom_radius = 0.011 * sc
		cyl.height = 0.018 * sc
		cyl.radial_segments = 8
		s.mesh = cyl
		s.material_override = sock
		s.position = p - Vector3(0, 0.009 * sc, 0)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)
		var b := MeshInstance3D.new()
		b.mesh = bulb
		b.material_override = mats[i % mats.size()]
		b.position = p - Vector3(0, 0.016 * sc, 0)
		b.rotation.z = (_rng.randf() - 0.5) * 0.25
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
		if i > 0:
			var a := pts[i - 1] + Vector3(0, 0.03, 0)
			var d := p - a
			var w := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.0055
			wc.bottom_radius = 0.0055
			wc.height = d.length()
			wc.radial_segments = 6
			w.mesh = wc
			w.material_override = wire
			w.position = (a + p) / 2
			w.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(w)


## A strand's bulbs, sockets and wires as one mesh, a surface per material.
func _one_mesh(n: Node3D) -> void:
	var by := {}
	for m: MeshInstance3D in n.get_children():
		var st: SurfaceTool = by.get_or_add(m.material_override, SurfaceTool.new())
		st.append_from(m.mesh, 0, m.transform)
		m.free()
	var out := ArrayMesh.new()
	for mat in by:
		by[mat].set_material(mat)
		by[mat].commit(out)
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


## Peg rail by the door with a striped scarf and a wool hat.
func _peg_rail() -> void:
	var rail := clone("shell:Cabin_pegrail")
	rail.name = "PegRail"
	rail.position = Vector3(0.7, 1.75, 2.95)
	rail.rotation.y = PI   # modelled facing out of the front door
	model.add_child(rail)
	var u := Usable.new()   # the wardrobe (2.0)
	u.name = "Wardrobe"
	u.position = rail.position + Vector3(0, -0.15, -0.1)
	u.radius = 1.9
	u.pick_radius = 0.35
	u.label = func(): return "" if GameState.ui_open or _outside() else "E: change clothes"   # not through the wall
	u.used.connect(func(_p): model.add_child(WardrobeScreen.new()))
	model.add_child(u)


func _outside() -> bool:
	var p := model.to_local((model.get_tree().get_first_node_in_group("player") as Node3D).global_position)
	return Fire.outside_at(p.x, p.z)


## Real bark logs in the pile: 5 rows of 6 - row, as many showing as you have, N.pile (the rest are hidden by refresh()).
func _pile_logs() -> void:
	var i := 0
	for row in 5:
		for k in 6 - row:
			var l := clone("items:Item_log")
			l.name = "PileLog%d" % i
			var yaw := (i % 3 - 1) * 0.05
			l.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.7, 0.75, 0.75)),
				WOODPILE_AT + Vector3(0, 0.16 + row * 0.147, 0.425 - k * 0.17 - row * 0.085))
			model.add_child(l)
			_pile.append(l)
			i += 1


func _woodpile_shelter() -> void:
	var slats := clone("shell:Cabin_shelter")
	slats.position = WOODPILE_AT
	slats.rotation.y = PI / 2
	model.add_child(slats)


func _porch_skirt() -> void:
	model.add_child(clone("shell:Cabin_skirt"))


## prop('candles'), prop('garland'), the reading lamp of prop('nookfire'): small and procedural in 1.0.
func _small_lamps() -> void:
	var candles := Node3D.new()
	candles.name = "Candles"
	model.add_child(candles)
	for c in [[-1.15, 1.6, -2.35, 0.18], [-0.97, 1.6, -2.3, 0.12], [1.1, 1.6, -2.35, 0.15], [-2.1, 1.01, 2.89, 0.12], [-1.3, 1.01, 2.89, 0.16]]:
		var cn := clone("inside:Decor_candle" + ("L" if c[3] > 0.165 else ("S" if c[3] < 0.135 else "M")))   # build_decor.py church candles
		if cn == null:
			continue
		cn.position = Vector3(c[0], c[1], c[2])
		cn.rotation.y = c[0] * 3.0
		candles.add_child(cn)
		_flame_on(cn.find_child("Wick*", true, false))   # Blender numbers the later ones Wick.001...
	_gated.append({"node": candles, "gate": "candles"})
	var garland := clone("bits:Decor_garland")   # build_clay_cabinbits.py: pine rope, bows, berries and pinecones along the mantel front
	if garland:
		garland.name = "Garland"
		garland.position = Vector3(0, 1.47, -2.13)
		model.add_child(garland)
		_gated.append({"node": garland, "gate": "garland"})
	var lamp := clone("cabin:Decor_lamp")              # the reading lamp at the armchair's elbow (build_decor.py)
	if lamp == null:
		return
	lamp.name = "ReadingLamp"
	lamp.position = Vector3(1.86, 0, -0.98)
	model.add_child(lamp)
	for m in lamp.find_children("*", "MeshInstance3D", true, false):   # the shade and bulb glow warm, as 1.0's shade did
		var mi := m as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var n := mat_name(mi, k)
			if n == "LampShade" or n == "LampBulb":
				var gm := (mi.mesh.surface_get_material(k) as StandardMaterial3D).duplicate() as StandardMaterial3D
				gm.emission_enabled = true
				gm.emission = Color("F2B45C") if n == "LampShade" else Color("FFD89A")
				gm.emission_energy_multiplier = 0.8 if n == "LampShade" else 2.0
				gm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(k, gm)
	_gated.append({"node": lamp, "gate": "nookfire"})


## A candle flame (Decor_flame) on a wick marker: unlit by the scene, glowing, no shadow.
func _flame_on(wick: Node3D) -> void:
	var fl := clone("decor:Decor_flame")
	if wick == null or fl == null:
		return
	wick.add_child(fl)
	fl.position.y = -0.006   # its foot round the wick, not above it
	for m in meshes(fl):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in m.mesh.get_surface_count():
			var f := (m.mesh.surface_get_material(k) as StandardMaterial3D).duplicate() as StandardMaterial3D
			f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.set_surface_override_material(k, f)


## Is this gate open? An upgrade's id, a gift, or `rank3`: the cabin's third name (Rank).
func gate_open(gate: String) -> bool:
	if gate.begins_with("!"):   # stands there until that is bought
		return not gate_open(gate.substr(1))
	if gate == "" or "--all-up" in _args:
		return true
	if gate.begins_with("rank"):
		return Rank.at() >= int(gate.substr(4))
	match gate:
		"gift_record", "gift_rug":
			return bool(GameState.g.get("gifts", {}).get(gate.trim_prefix("gift_"), false))
		"ski_poster", "ski_trophy":
			return gate.trim_prefix("ski_") in GameState.g.get("ski", {}).get("won", [])
		"tier1", "tier3", "cork", "herbs":
			return false
	return GameState.has_up(gate)


## 1.0 prop('sled'): the freight sled carries three bark logs, two on the deck and one nested on top.
func _sled_logs() -> void:
	var sled := _gate_node("sled")
	for i in 3:
		var l := clone("items:Item_log")
		var d: Array = [[-0.11, 0.25, 0.4], [0.11, 0.25, 1.9], [0.0, 0.44, 3.1]][i]
		l.basis = Basis.from_euler(Vector3(d[2], PI / 2 + (i - 1) * 0.04, 0.0), EULER_ORDER_YXZ) * Basis.from_scale(Vector3(1.5, 0.95, 0.95))
		l.position = Vector3(d[0], d[1], 0.12 + (i - 1) * 0.03)
		sled.add_child(l)


## 1.0 prop('innsign'): one lantern at the tip of the sign's arm, lit.
func _sign_lantern() -> void:
	var hook := _gate_node("innsign").find_child("LanternR", true, false)
	if hook == null:
		return
	var l := clone("items:Item_lantern")
	l.scale = Vector3.ONE * 1.15
	l.position.y = -0.29 * 1.15
	hook.add_child(l)
	_glow_lantern(l, 1.1)
	var light := OmniLight3D.new()
	light.light_color = Color("FFB15A")
	light.omni_range = 7.0
	light.omni_attenuation = 2.0
	light.light_energy = 2.2 * NightSky.I2E
	light.position.y = -0.18
	Hands.lamp_light(light)
	light.set_meta("flicker", light.light_energy)
	light.add_to_group("flicker_light")
	hook.add_child(light)
	Swing.hang(hook, {"length": 0.24, "damp": 0.5, "air": 0.22, "free": 0.3})
	var board := _gate_node("innsign").find_child("Board", true, false) as Node3D
	Swing.hook(board, Vector3(0.545, 1.85, 0), {"length": 0.24, "damp": 0.7, "air": 0.2, "most": 0.5, "axis": Vector3.RIGHT, "free": 0.3})


## 1.0 stockPantry: a lantern on a small iron bracket on the wall (their lights are NightSky's PantryLight and EntryLight).
func _wall_lamp(nm: String, at: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.name = nm
	g.position = at
	g.rotation.y = yaw
	model.add_child(g)
	var l := clone("items:Item_lantern")
	if l == null:
		return
	_glow_lantern(l, 0.9)
	l.scale = Vector3.ONE * 0.85
	var ring_at := Node3D.new()
	g.add_child(ring_at)
	l.position.y = -0.2445   # its bail through the ring
	ring_at.add_child(l)
	Swing.hang(ring_at, {"length": 0.15, "damp": 0.8, "most": 0.35, "free": 0.3})
	var iron := _std(Color("2B2826"), 0.5)
	iron.metallic = 0.4
	_box(g, Vector3(0.1, 0.014, 0.014), Vector3(-0.045, 0.04, 0.012), iron)
	_box(g, Vector3(0.014, 0.06, 0.02), Vector3(-0.088, 0.03, 0.012), iron)
	var ring := MeshInstance3D.new()   # the hook the lantern hangs from
	var tor := TorusMesh.new()
	tor.inner_radius = 0.016
	tor.outer_radius = 0.024
	tor.rings = 10
	tor.ring_segments = 4
	ring.mesh = tor
	ring.material_override = iron
	ring.position = Vector3(0, 0.02, 0)
	ring.rotation = Vector3(PI / 2, PI / 2, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(ring)


func _glow_lantern(l: Node3D, k: float) -> void:
	Hands.glow_lantern(l, k)


func _gate_node(gate: String) -> Node3D:
	for g in _gated:
		if g.gate == gate:
			return g.node
	return null


## 1.0 applyLived/applyUpgrades: the big stockpot is 20% bigger, a copper kettle really is copper.
func _lived() -> void:
	var pot := model.get_node_or_null("Item_cauldron") as Node3D
	if pot:
		pot.scale = Vector3.ONE * (1.2 if GameState.has_up("bigpot") else 1.0)
	var kettle := model.get_node_or_null("Item_kettle") as Node3D
	if kettle == null:
		return
	for m in meshes(kettle):
		for i in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			if not m.has_meta("kettle_base"):
				m.set_meta("kettle_base", base)
			base = m.get_meta("kettle_base")
			var c := base.albedo_color
			if GameState.has_up("kettle2") and c.r > c.g * 1.4 and c.r > 0.25:
				var cu := base.duplicate() as StandardMaterial3D
				cu.albedo_color = Color.hex(0xC27A4AFF)
				cu.metallic = 0.6
				cu.roughness = 0.35
				m.set_surface_override_material(i, cu)
			else:
				m.set_surface_override_material(i, null)


## Show what the save has bought and the pile its night count; solid pieces that are hidden stop blocking the keeper.
func refresh() -> void:
	_lived()
	for g in _gated:
		var on := gate_open(g.gate)
		_put_out(g.node, on)
	var show := mini(_pile.size(), int(GameState.n.get("pile", 3)))
	pile_shown = int(GameState.n.get("pile", 3))
	for i in _pile.size():
		_put_out(_pile[i], i < show)


func _put_out(n: Node3D, on: bool) -> void:
	n.visible = on
	for b in n.find_children("*", "StaticBody3D", true, false):
		(b as StaticBody3D).collision_layer = 1 if on else 0


## The check of the room's layout: the chairs mirror each other across the hearth's middle line and face the fire, the ladder faces the hearth,
## and no two solid pieces stand in each other, with no upgrades and with all of them. "" or what is wrong.
func check_inside() -> String:
	var arm := model.get_node("Item_armchair") as Node3D
	var rock := model.get_node("Item_rocker") as Node3D
	if absf(arm.position.x + rock.position.x) > 0.05 or absf(arm.position.z - rock.position.z) > 0.05:
		return "the chairs at %s and %s do not mirror each other in front of the fire" % [arm.position, rock.position]
	for c: Node3D in [arm, rock]:
		if (c.basis * Vector3.BACK).dot((Vector3(0, 0, -2.5) - c.position).normalized()) < 0.95:
			return "%s does not face the fire" % c.name
	for n in ["Item_bed", "In_sidetable"]:
		var lamp: Array = model.get_node(n).get_children().filter(func(c): return c.is_in_group("mains_lamp"))
		if lamp.size() != 1 or not lamp[0].has_meta("shade"):
			return "%s's lamp does not go out with the power" % n
	var ladder := model.get_node("Prop_loft/LoftLadder") as MeshInstance3D
	if _aabb_in(ladder, model).position.x > 2.1:   # its foot is out in the room, its top on the deck's edge at x 2.47
		return "the loft's ladder does not lean from the room"
	for all_up in [false, true]:
		var parts := []   # [piece, footprint, lowest y, highest y]
		for p: Array in PLACES:
			var gate: String = p[4]
			if not p[5] or Fire.outside_at(p[1].x, p[1].z) or (gate != "" and gate.begins_with("!") == all_up):
				continue
			var piece: Node3D = null
			for c in model.get_children():
				if c is Node3D and String(c.name).begins_with(String(p[0]).split(":")[1]) and (c as Node3D).position.is_equal_approx(p[1]):
					piece = c
			for m in meshes(piece):
				if String(m.name).begins_with("NoCol"):
					continue
				if m.name == "In_counter":   # an L: its two runs, not the box round them (it ends just short of the dresser's crown, which is higher up)
					for run: Rect2 in [Rect2(-3.95, -2.95, 0.95, 0.6), Rect2(-3.95, -2.95, 0.65, 2.0)]:
						parts.append([piece, PackedVector2Array([run.position, Vector2(run.end.x, run.position.y), run.end, Vector2(run.position.x, run.end.y)]), 0.0, 0.9])
					continue
				var bb := m.get_aabb().grow(-0.02)
				var xf := Hands._rel(m, model)
				var foot := PackedVector2Array()
				for q in [bb.position, bb.position + Vector3(bb.size.x, 0, 0), bb.position + Vector3(bb.size.x, 0, bb.size.z), bb.position + Vector3(0, 0, bb.size.z)]:
					foot.append(Vector2((xf * q).x, (xf * q).z))
				var h := xf * bb
				parts.append([piece, foot, h.position.y, h.end.y])
		for i in parts.size():
			for j in range(i + 1, parts.size()):
				var pair := "%s %s" % [parts[i][0].name, parts[j][0].name]
				if pair.begins_with("Item_table In_stool"):   # the stools tuck in under the table's edge
					continue
				if parts[i][0] != parts[j][0] and parts[i][2] < parts[j][3] and parts[j][2] < parts[i][3] and not Geometry2D.intersect_polygons(parts[i][1], parts[j][1]).is_empty():
					return "%s stands in %s (%s upgrades)" % [parts[i][0].name, parts[j][0].name, "all" if all_up else "no"]
	return ""


## The check of the cabin's outside (build_cabin_clay.py): its own colours are there, the wide window fills its hole, and
## the woodpile stands clear of the glass. "" or what is wrong.
static func check_outside(cabin: Node) -> String:
	var need := {"Cabin_porch": ["Timber", "TrimGreen", "DeckA", "RoofA"], "Cabin_shell": ["Snow", "TrimGreen"], "Item_door": ["DoorGreen", "DoorGlass"]}
	for piece in need:
		var node := cabin.find_child(piece, true, false)
		if node == null:
			return "no %s" % piece
		var has := {}
		for m in meshes(node):
			for i in m.mesh.get_surface_count():
				has[m.mesh.surface_get_material(i).resource_name] = true
		for mat in need[piece]:
			if not has.has(mat):
				return "%s has no %s" % [piece, mat]
	for w in WINDOWS:
		if w[0] == "x" and WOODPILE_AT.x + 0.6 > w[2] - w[3] / 2.0:
			return "the woodpile stands in front of the window"
	return ""
