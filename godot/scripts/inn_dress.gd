class_name InnDress
extends RefCounted
## Everything 1.0's dressCabin() and its neighbours put inside (and just outside) the cabin, at the 1.0 positions:
## the Blender furniture and decor from the synced glTFs, the three windows (frame, glass, frost, double sash), curtains,
## string lights, the tree, the peg rail, the woodpile with its shelter, the chopping block with the axe, the shovel.
## Pieces tied to a shop upgrade (or a gift, or the inn's reputation) are placed too and shown when `refresh()` finds
## their gate open; run with `-- --all-up` to see them all. Mechanics (sleeping, cooking, the candle flame, wiping frost)
## come in later PRs: this only places things. Built by inn.gd in two passes: pieces with `col` first (so the
## trimesh colliders from static_collision.gd see them), the rest after.
## shortcut: reputation gates (tier1, tier3, cork, herbs) stay closed until the reputation PR; they show under --all-up.

const LIBS := ["cabin", "shell", "furniture", "decor", "extras", "items", "props", "kitchen", "treats", "snowman"]
const CLAY := {"cabin": "clay_furniture.glb", "shell": "clay_cabin.glb", "kitchen": "kitchen.glb", "treats": "treats.glb", "snowman": "clay_snowman.glb"}   ## 1.0's furniture and cabin in clay (blender/build_cabin_clay.py), same node and material names
const FERNS := preload("res://assets/frost_ferns.png")   ## 1.0's three frost-fern patterns (tools/frost_ferns.html)
const MARKERS := ["Flame", "Wax", "Brass", "MugA", "MugB"]   ## hidden table pieces the 1.0 game swaps for a real candle and mugs
const U := Vector3.ONE

## [lib:model, position, yaw, scale, gate ("" = always), solid]
const PLACES := [
	["cabin:Item_bed", Vector3(3.35, 0, 0.55), 0.0, U, "", true],
	["cabin:Item_table", Vector3(-2.75, 0, 1.7), 0.0, U, "", true],
	["cabin:Item_chair", Vector3(-2.75, 0, 0.95), 0.0, U, "", true],
	["cabin:Item_chair", Vector3(-2.75, 0, 2.45), PI, U, "", true],
	["cabin:Item_shelf", Vector3(-3.72, 0, -2.15), 0.0, U, "", true],
	["cabin:Item_rug", Vector3(0.05, 0, -1.15), 0.0, Vector3(1.3, 0.45, 0.78), "gift_rug", false],   # 1.0: only once a guest has given it (G.gifts.rug)
	["cabin:Item_rug", Vector3(-2.52, 0, -1.93), 0.0, Vector3(0.66, 0.35, 0.31), "counter", false],   # 2.0: a runner along the kitchen wall
	["cabin:Item_rug", Vector3(2.98, 0, -1.55), 0.0, Vector3(0.44, 0.35, 0.44), "gift_record", false],   # and a round one to stand on in the record corner
	["kitchen:Item_cauldron", Vector3(0.38, 0.55, -2.5), 0.0, U, "", false],
	["kitchen:Kitchen_block", Vector3(-1.80, 0, -2.60), 0.0, U, "", true],   # Cooking.BLOCK_AT, with its board and knife
	["cabin:Item_kettle", Vector3(-1.02, 0.14, -2.18), 0.5, U, "", false],
	["cabin:Item_woodrack", WOODPILE_AT, PI / 2, Vector3(0.72, 1, 1), "", true],   # across the porch's left end, clear of the front window
	["cabin:Item_cot", Vector3(-3.55, 0, -0.15), 0.0, U, "cot", true],
	["cabin:Item_bench", Vector3(-1.7, 0, 2.62), 0.0, U, "bench", true],
	["cabin:Item_stove", Vector3(1.86, 0, -2.55), 0.0, U, "stove", true],
	["cabin:Item_dutchoven", Vector3(1.02, 0.14, -2.18), -0.4, U, "cookies", false],
	# the treat mini-games (treats.gd has the same places): the baker's counter comes with whichever of its four is bought first.
	# Along it from the pantry: cookies, bread, pie, coffee. All cooking is on this wall and the hearth (docs/Notes/Inn layout.md)
	["treats:Treat_counter", Vector3(-2.68, 0, -2.69), 0.0, U, "counter", true],
	["treats:Treat_cookieset", Vector3(-3.035, 0.86, -2.65), 0.05, U, "cookies", false],
	["treats:Treat_breadset", Vector3(-2.72, 0.86, -2.67), 0.06, U, "bread", false],
	["treats:Treat_pieset", Vector3(-2.44, 0.86, -2.59), 0.0, U, "pie", false],
	["treats:Treat_mill", Vector3(-2.24, 0.86, -2.81), -0.15, U, "coffee", false],
	["treats:Treat_drip", Vector3(-2.255, 0.86, -2.60), 0.5, U, "coffee", false],
	["treats:Treat_skillet", Vector3(-0.25, 0.135, -2.17), -0.35, U, "skillet", false],
	["treats:Treat_fork", Vector3(1.30, 0.135, -2.17), 0.0, U, "toastfork", false],
	["cabin:Item_armchair", Vector3(1.45, 0, -0.85), -2.4203, U, "", true],   # chair() turned toward the fire: atan2(-x, -2.5 - z)
	["cabin:Item_rocker", Vector3(-1.8, 0, -0.7), 2.3562, U, "", true],
	["furniture:Item_xmastree", Vector3(3.3, 0, 2.35), 0.0, U, "", true],
	["snowman:Item_snowman", Vector3(3.85, -0.15, 7.5), -2.75, U, "", true],   # the yard snowman (blender/build_snowman.py); the yard is at -.06 here and his foot sits ~9 cm into it, packed, not perched
	["cabin:Item_coattree", Vector3(1.12, 0, 2.48), 0.3, U, "", true],
	["items:Item_chest", Vector3(0.38, 0, 2.68), PI, U, "", true],
	["items:Item_coat", Vector3(-0.08, 1.8, 2.875), 0.0, U, "", false],
	["items:Item_stump", Vector3(0.9, 0, 6.6), 0.0, U, "", true],
	["props:Prop_loft", Vector3.ZERO, 0.0, U, "loft", true],
	["cabin:Decor_clock", Vector3(-1.86, 2.1, -2.94), 0.0, U, "", false],
	["cabin:Decor_washstand", Vector3(3.74, 0, -1.02), -PI / 2, U * 0.9, "", true],   # between the bed post and the gramophone, under the curtain's hem
	["cabin:Decor_checkIn", Vector3(-2.4, 0.806, 1.98), 0.2, U, "", false],   # the free end of the dining table
	["decor:Decor_catbed", Cat.BASKET_AT, Cat.BASKET_YAW, U, "catbed", false],
	["decor:Decor_spices", Vector3(-2.68, 1.4, -2.94), 0.0, U, "spices", false],
	["decor:Decor_books", Vector3(-3.955, 0.885, -0.95), PI / 2, U, "nookquiet", false],
	["decor:Decor_plantTall", Vector3(-3.55, 0, 2.55), 0.6, U, "plants", false],
	["decor:Decor_plantSmall", Vector3(-3.89, 1.01, -0.15), 1.2, U, "plants", false],
	["decor:Decor_frame", Vector3(3.95, 1.75, -0.75), -PI / 2, U, "paintings", false],
	["decor:Decor_frame2", Vector3(-3.95, 1.6, -0.95), PI / 2, U, "paintings", false],
	["decor:Decor_gramophone", Vector3(3.55, 0, -2.35), -PI / 4, U, "", false],
	["extras:Item_slowpot", Vector3(-0.44, 0.3, -2.58), 0.0, U, "pot2", false],
	["extras:Up_window", Vector3(-2.05, 1.525, 2.97), PI, Vector3(2.0 / 1.3, 1, 1), "windows", false],
	["extras:Up_window", Vector3(-3.97, 1.525, 0.3), PI / 2, U, "windows", false],
	["extras:Up_window", Vector3(3.97, 1.525, -1.9), -PI / 2, Vector3(1 / 1.3, 0.85 / 1.05, 1), "windows", false],
	["extras:Up_firedogs", Vector3(0, 0.15, -2.52), 0.0, U, "hearth", false],
	["extras:Up_quiltstack", Vector3(-0.42, 0, 2.7), 0.0, U, "quilts", false],   # a hand clear of the supply chest
	["extras:Deco_sign", Vector3(2.0, 3.06, 5.13), 0.0, U, "tier1", false],   # in the porch's gable, over the door
	["extras:Deco_corkboard", Vector3(-0.5, 1.58, 2.97), PI, U, "cork", false],
	["extras:Deco_herbs", Vector3(-3.92, 2.3, -1.05), PI / 2, U, "herbs", false],
	["extras:Deco_plaque", Vector3(2.9, 1.45, 3.22), 0.0, U, "tier3", false],
	["props:Prop_feeder", Vector3(-1.6, 0, 6.8), 0.0, U, "feeder", true],
	["props:Prop_telescope", Vector3(-3.1, 0, 7.9), 0.0, U, "telescope", true],
	["props:Prop_innsign", Vector3(3.62, 0, 10.92), 0.0, U, "innsign", true],
	["extras:Prop_portapotty", Vector3(-5.12, 0, 2.7), -PI / 2, U, "", true],
	["extras:Prop_portapotty", Vector3(-5.12, 0, 1.72), -PI / 2, U, "potty2", true],
	["props:Prop_barrelsauna", Vector3(-6.5, 0, -6.0), PI / 2, U, "sauna", true],
	["decor:Decor_woodsled", Vector3(-0.35, 0, 6.55), 0.15, U, "sled", true],   # 2.0: right of the chopping stump (seen from the porch), off the path where 1.0 had it (1.9, 7.0)
	["extras:Deco_visitorShelf", Vector3(-3.98, 1.2, 2.05), PI / 2, U, "", true],
]
## the three windows: [axis, wall coordinate, o = {c, w, y0, y1}] as WIN_FRONT/LEFT/RIGHT; curtain rod position and yaw
const WINDOWS := [
	["x", 3.1, -2.05, 2.0, 1.0, 2.05, Vector3(-2.05, 2.15, 2.74), PI],
	["z", -4.1, 0.3, 1.3, 1.0, 2.05, Vector3(-3.74, 2.15, 0.3), PI / 2],
	["z", 4.1, -1.9, 1.0, 1.1, 1.95, Vector3(3.74, 2.05, -1.9), -PI / 2],
]
const HEAD_AT := {"w200": 0.19, "w130": 0.065, "w100": 0.065}   ## the lintel's top over the opening, for its snow (build_cabin_clay.py `hi`)
const WOODPILE_AT := Vector3(-3.78, 0, 4.0)   ## its open side faces +x, along the porch
const WOODPILE_LOGS := 25   ## 5 rows of 7 - row; N.pile * 4 of them show
const STRING_COLS := [0xFFB347, 0xFF7B5C, 0xF7E27C, 0x9FD9A0, 0x8EC5FF]
const CABIN_COLS := [0xFF5A4E, 0x6BD66B, 0xFFD15C, 0x5FA8FF, 0xFF8AD0]

var inn: Node3D
var model: Node3D
var settle: Array[Node3D] = []   ## yard pieces to drop onto the terrain once in the tree (inn.gd): this may build off it
var frost: Array[ShaderMaterial] = []
var stir: CurtainStir
const WINSNOW := preload("res://assets/models/window_snow.glb")
var _libs := {}
var _gated: Array = []                 ## [{node, gate}]
var _pile: Array[Node3D] = []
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
	_chair_fabric()
	_windows()
	Boot.pump()
	_occluders()
	_curtains()
	Boot.pump()
	var cot := model.find_child("Item_cot", true, false)
	if cot:   # 1.0 dressCabin: the cot's blob pillow swapped for a puffed one
		BedQuilt.swap_pillows(cot, "Pillow", [[Vector3(0, 0.47, -0.75), 0.0, Vector3(0.5, 0.14, 0.3)]])
	var loft := model.find_child("Prop_loft", true, false)
	if loft:   # 2.0: the loft's pillow too, so every pillow in the cabin is the one shape
		BedQuilt.swap_pillows(loft, "LoftPillow", [])
	_tree_glow()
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
	_wall_lamp("PantryLamp", Vector3(-3.39, 1.52, -2.89), 0.0)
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
	return piece


## The little per-model fixes dressCabin makes.
func _dress(piece: Node3D, spec: String) -> void:
	if spec == "cabin:Item_stove":   # 1.0 prop('stove'): PointLight(0xff8a3d, 2.4, 5, 2) at the firebox door
		var l := OmniLight3D.new()
		l.light_color = Color("ff8a3d")
		l.light_energy = 2.4 * NightSky.I2E
		l.omni_range = 5.0
		l.omni_attenuation = 2.0
		l.position = Vector3(0, 0.6, 0.45)
		l.set_meta("flicker", l.light_energy)   # LightFlicker sways it like a flame
		l.add_to_group("flicker_light")
		piece.add_child(l)
		var up := MeshInstance3D.new()   # the model's pipe stops at 2.59 m: on up through the roof (3.1 m here)
		var tube := CylinderMesh.new()
		tube.top_radius = 0.07
		tube.bottom_radius = 0.07
		tube.height = 0.62
		tube.radial_segments = 10
		up.mesh = tube
		up.position = Vector3(0, 2.89, -0.05)
		for m in meshes(piece):
			for i in m.mesh.get_surface_count():
				if m.get_aabb().end.y > 2.5:
					up.material_override = m.mesh.surface_get_material(i)
		piece.add_child(up)
	if spec == "decor:Decor_catbed":   # the folded blanket on the rim read as a stray box (Christian): the bed goes without it
		for m in meshes(piece):
			if String(m.name).begins_with("CatBedBlanket"):
				m.visible = false
	for m in meshes(piece):
		for i in m.mesh.get_surface_count():
			var n := mat_name(m, i)
			if spec == "cabin:Item_woodrack" and n == "Ice":
				m.visible = false                       # no icicles at eye level
			elif spec == "cabin:Item_table" and n in MARKERS:
				m.visible = false
			elif spec == "cabin:Item_stove" and n == "StoveGlow":
				m.set_surface_override_material(i, _glow(m.mesh.surface_get_material(i), Color("FF7A20"), 2.4))
			elif spec == "extras:Up_window" and (n == "Pane" or n.begins_with("Curtain")):
				if n == "Pane":
					m.set_surface_override_material(i, _pane())
				else:
					m.visible = false                   # the curtains on every window replace its tied-back pair
	if spec == "extras:Up_window" and piece.scale.x > 1.2:   # the wide front window: three panes, its bars on the frame's own
		piece.find_child("CurtainRod*", true, false).visible = false   # it would run into the corkboard
		var bar := piece.find_child("SashBar_005", true, false) as Node3D
		var other := bar.duplicate() as Node3D
		bar.get_parent().add_child(other)
		bar.position.x = 1.3 / 6.0
		other.position.x = -1.3 / 6.0


func _glow(src: Material, col: Color, k: float) -> Material:
	var m := src.duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = k
	return m


func _pane() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.72, 0.84, 0.14)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
func _chair_fabric() -> void:
	for pair in [["Item_armchair", Color("8E3B35")], ["Item_rocker", Color("3F6B55")]]:
		var c: Node3D = model.get_node(pair[0])
		for m in meshes(c):
			for i in m.mesh.get_surface_count():
				if mat_name(m, i) == "Fabric":
					var mat := m.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
					mat.albedo_color = pair[1]
					m.set_surface_override_material(i, mat)


## The candle and two mugs stand where the table model's hidden markers are, on the tabletop.
func _table_things() -> void:
	var table: Node3D = model.get_node("Item_table")
	var top_y := 0.8
	var spots := []
	var candle_at = null
	for m in meshes(table):
		for i in m.mesh.get_surface_count():
			var n := mat_name(m, i)
			var bb := _aabb_in(m, model)
			if n == "Top" or (n == "Wood" and "Top" in String(m.name)):
				top_y = bb.end.y
			if n == "Wax":
				candle_at = bb.get_center()
			if n in ["MugA", "MugB"] and "Handle" not in String(m.name):
				var col := (m.mesh.surface_get_material(i) as StandardMaterial3D).albedo_color
				spots.append([bb.get_center(), col])
	if candle_at != null:
		var c := clone("items:Item_candle")
		c.name = "TableCandle"
		c.position = Vector3(candle_at.x, top_y, candle_at.z)
		c.scale = Vector3.ONE * 1.15
		model.add_child(c)
		var wick := Node3D.new()   # Item_candle's wick tip (build_items.py), where 1.0 sets its flame
		wick.position = Vector3(0.006, 0.168, 0)
		c.add_child(wick)
		_flame_on(wick)
	for i in spots.size():
		var mg := clone("items:Item_mug")
		mg.name = "TableMug%d" % i
		mg.position = Vector3(spots[i][0].x, top_y, spots[i][0].z)
		mg.rotation.y = i * 2.1 + 0.5
		mg.scale = Vector3.ONE * 1.25
		model.add_child(mg)
		for m in meshes(mg):
			for s in m.mesh.get_surface_count():
				if mat_name(m, s) == "MugRedClay":
					ClayLook.tint(m, s, spots[i][1])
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
		var m := clone("cabin:Decor_curtains")
		m.scale = Vector3(minf(w[3] / 1.3, 1.25), drop / 1.22, 1)   # the wide one's end short of the corkboard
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


func _string_lights() -> void:
	var root := Node3D.new()
	root.name = "StringLights"
	model.add_child(root)
	var wire := _std(Color("1E2A1E"))
	var sock := _std(Color("1E2A1E"))
	var bulb_in := _bulb_mesh(0.75)
	var bulb_out := _bulb_mesh(1.0)
	var mats_in := STRING_COLS.map(func(c): return _emissive(c))
	var mats_out := CABIN_COLS.map(func(c): return _emissive(c))
	# across the room under the ceiling, front and back
	for z in [-2.85, 2.85]:
		var pts: Array[Vector3] = []
		for i in 27:
			var t := i / 26.0
			pts.append(Vector3(-3.85 + t * 7.7, 2.65 - sin(t * PI) * 0.32, z))
		_strand(root, pts, bulb_in, mats_in, 0.75, wire, sock, false)
	# along the porch's beams: scallops between hooks
	var porch: Array[Vector3] = []
	for i in 49:
		var t := i / 48.0
		porch.append(Vector3(-4.4 + t * 8.8, 2.36 - sin(fmod(t * 12.0, 1.0) * PI) * 0.13, 5.15))
	for k in 12:   # each scallop swings from its own two hooks
		var hooks := Node3D.new()
		hooks.name = "Scallop%d" % k
		hooks.position = Vector3(-4.4 + (k + 0.5) * 8.8 / 12.0, 2.36, 5.15)
		root.add_child(hooks)
		var arc: Array[Vector3] = []
		for i in 5:
			arc.append(porch[k * 4 + i] - hooks.position)
		_strand(hooks, arc, bulb_out, mats_out, 1.0, wire, sock, true, k * 4)
		_one_mesh(hooks)
		Swing.hang(hooks, {"length": 0.12, "damp": 1.2, "air": 0.35, "most": 0.7, "axis": Vector3.RIGHT})
	# gable rakes up to the ridge and back down
	var rise := 1.55 * 3.75 / 3.3
	for sx in [-1, 1]:
		var rake: Array[Vector3] = []
		for i in 29:
			var z := -3.75 + i / 28.0 * 3.75 * 2.0
			rake.append(Vector3(sx * 4.62, 4.35 + 0.02 - absf(z) * rise / 3.75 - 0.06, z))
		_strand(root, rake, bulb_out, mats_out, 1.0, wire, sock, true)


func _strand(root: Node3D, pts: Array[Vector3], bulb: Mesh, mats: Array, sc: float, wire: Material, sock: Material, with_wire: bool, first := 0) -> void:
	for i in pts.size():
		if first > 0 and i == 0:
			continue   # the last scallop's bulb hangs on this hook
		var p := pts[i] + Vector3(0, 0.03 - (0.05 if with_wire else 0.0), 0)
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
		b.material_override = mats[(first + i) % mats.size()]
		b.position = p - Vector3(0, 0.016 * sc, 0)
		b.rotation.z = (_rng.randf() - 0.5) * 0.25
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
		if i > 0:
			var a := pts[i - 1] + Vector3(0, 0.03 - (0.05 if with_wire else 0.0), 0)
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


## A strand that moves can't go in StaticBatch: its bulbs, sockets and wires as one mesh, a surface per material.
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


## Real bark logs in the pile: 5 rows of 7 - row, N.pile * 4 of them show (the rest are hidden by refresh()).
func _pile_logs() -> void:
	var i := 0
	for row in 5:
		for k in 7 - row:
			var l := clone("items:Item_log")
			l.name = "PileLog%d" % i
			var yaw := (i % 3 - 1) * 0.05
			l.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.7, 0.75, 0.75)),
				WOODPILE_AT + Vector3(0, 0.16 + row * 0.147, 0.51 - k * 0.17 - row * 0.085))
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
		var cn := clone("decor:Decor_candle" + ("L" if c[3] > 0.165 else ("S" if c[3] < 0.135 else "M")))   # build_decor.py church candles
		if cn == null:
			continue
		cn.position = Vector3(c[0], c[1], c[2])
		cn.rotation.y = c[0] * 3.0
		candles.add_child(cn)
		_flame_on(cn.find_child("Wick*", true, false))   # Blender numbers the later ones Wick.001...
	_gated.append({"node": candles, "gate": "candles"})
	var garland := clone("decor:Decor_garland")   # build_decor.py: pine rope, bows, berries and pinecones along the mantel front
	if garland:
		garland.name = "Garland"
		garland.position = Vector3(0, 1.47, -2.2)
		model.add_child(garland)
		_gated.append({"node": garland, "gate": "garland"})
	var lamp := clone("cabin:Decor_lamp")              # the reading lamp at the armchair's elbow (build_decor.py)
	if lamp == null:
		return
	lamp.name = "ReadingLamp"
	lamp.position = Vector3(1.42 + 0.63, 0, -0.58 - 0.37)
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


## Is this gate open? Upgrade ids come from GameState; gifts and reputation tiers are later PRs.
func gate_open(gate: String) -> bool:
	if gate == "" or "--all-up" in _args:
		return true
	match gate:
		"counter":   # the baker's counter
			return ["cookies", "bread", "pie", "coffee"].any(GameState.has_up)
		"gift_record", "gift_rug":
			return bool(GameState.g.get("gifts", {}).get(gate.trim_prefix("gift_"), false))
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
		g.node.visible = on
		for b in g.node.find_children("*", "StaticBody3D", true, false):
			(b as StaticBody3D).collision_layer = 1 if on else 0
	var show := mini(_pile.size(), int(GameState.n.get("pile", 3)) * 4)
	for i in _pile.size():
		_pile[i].visible = i < show


## 1.0 lights the tree: Bulb* and Star materials emit their own colour, ornaments and garland a faint .18 of it.
func _tree_glow() -> void:
	var tree := model.find_child("Item_xmastree", true, false)
	if tree == null:
		return
	for m in meshes(tree):
		for i in m.mesh.get_surface_count():
			var n := mat_name(m, i)
			var src := m.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var k := 0.0
			if n.begins_with("Bulb"):
				k = 1.8
			elif n == "Star":
				k = 2.0
			elif n.begins_with("Orn") or n == "Garland":
				k = 0.18
			if k > 0.0:
				var mat := src.duplicate() as StandardMaterial3D
				mat.emission_enabled = true
				mat.emission = Color("FFB830") if n == "Star" else mat.albedo_color
				mat.emission_energy_multiplier = k
				m.set_surface_override_material(i, mat)
	tree.add_child(XmasTree.new())


## The check of the cabin's outside (build_cabin_clay.py): its own colours are there, the wide window fills its hole, and
## the woodpile stands clear of the glass. "" or what is wrong.
static func check_outside(cabin: Node) -> String:
	var need := {"Cabin_porch": ["Timber", "TrimGreen", "DeckA", "RoofA"], "Cabin_shell": ["Snow", "TrimGreen"], "Item_door": ["DoorGreen", "DoorGlow"]}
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
