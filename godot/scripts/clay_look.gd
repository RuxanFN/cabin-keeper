extends Node
## Autoload ClayLook: every baked clay model that enters the tree (a material named ...Clay, blender/clay_kit.py) draws with shaders/clay.gdshader:
## its own maps, and the clay's close surface over them (shaders/clay_detail.gdshaderinc). A surface a script has dressed already is left alone
## (the fishing village and the far scenery have the same surface in their own shaders). The plain-coloured hard things (HARD: the road's cabins,
## fences, bridges and signs, the town's pavement) get the close surface too; ice, glass, lamps and people do not.

const SHADER := preload("res://shaders/clay.gdshader")
const HARD := ["CabinLog", "CabinLogDark", "LogEnd", "LogHoney", "LogHoneyDark", "LogStain", "LogStainDark", "FaluRed", "FaluRedDark", "Stone", "StoneDark",
	"RoofShingle", "RoofTin", "WindowTrim", "CabinDoor", "ShutterGreen", "ShutterMustard", "ShutterBlue", "Hickory", "Twig",
	"RailLog", "RailLogDark", "FenceLog", "FenceLogDark", "BridgePlank", "BridgePlankDark", "BridgeStone", "SignBoard", "SignBack",
	"GalleryLog", "GalleryPlank", "GalleryStone", "PoleRed", "CBTimber", "CBBoards", "GazeboWhite", "Rock", "Sidewalk", "SidewalkBed", "Curb", "Flagstone"]
const STONE := ["Stone", "StoneDark", "BridgeStone", "GalleryStone", "Rock", "Sidewalk", "SidewalkBed", "Curb", "Flagstone"]   ## of those, the stone; metal is left plain, the rest is wood
const PLAIN := ["RoofTin"]
const INN := "res://assets/models/clay_cabin.glb"   ## never dressed: decor.gd recolours its StandardMaterials, and its LogEnd shares a name with the road cabins'
const TINTED := ["MugRedClay", "CarryTintClay", "CatClay"]   ## a mug's colour, a bag's, your coat round Biscuit (lost_cat.gd): `tint` gives each copy its own
const NOT_SNOW := ["RodClay", "FishClay", "BirdsClay", "SnowmanClay", "PantryClay", "RoomClay", "BagsClay", "KeepsClay", "ParlourClay", "GramLabelClay", "ToolsClay", "BroomStrawClay", "MugRedClay", "CarryTintClay", "CatClay", "CabinbitsClay", "TunnelClay", "CartClay", "WoodClay", "LogholderClay"]   ## cork, cream lines, pale bellies, china and paper, split wood and birch bark; the snowman's cheeks fade into his
var dressed := 0


## This copy of a TINTED surface in its own colour. Call it before the model enters the tree.
func tint(mi: MeshInstance3D, surf: int, col: Color) -> void:
	var m := mi.mesh.surface_get_material(surf).duplicate() as StandardMaterial3D
	m.remove_meta("clay")
	m.albedo_color = col
	mi.set_surface_override_material(surf, m)


func _ready() -> void:
	get_tree().node_added.connect(_added)


func _added(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null or mi.material_override != null:
		return
	for i in mi.mesh.get_surface_count():
		var over := mi.get_surface_override_material(i)
		var src := (over if over and over.resource_name in TINTED else mi.mesh.surface_get_material(i)) as StandardMaterial3D
		if src == null or not (src.resource_name.ends_with("Clay") and src.albedo_texture or src.resource_name in HARD and not src.resource_path.begins_with(INN)) or over != null and over != src:
			continue
		if not src.has_meta("clay"):
			var m := ShaderMaterial.new()
			m.resource_name = src.resource_name
			m.shader = SHADER
			m.set_shader_parameter("albedo_tex", src.albedo_texture)
			if src.resource_name in HARD and src.resource_name not in PLAIN:
				m.set_shader_parameter("stuff", 2 if src.resource_name in STONE else 1)
			m.set_shader_parameter("normal_tex", src.normal_texture)
			m.set_shader_parameter("tint", src.albedo_color)
			m.set_shader_parameter("rough", src.roughness)
			m.set_shader_parameter("metal", src.metallic)
			m.set_shader_parameter("vertex_tint", src.vertex_color_use_as_albedo or src.resource_name == "Flagstone")   # the import leaves it off
			m.set_shader_parameter("snowy", src.resource_name.ends_with("Clay") and src.resource_name not in NOT_SNOW and not _indoors(mi))
			src.set_meta("clay", m)
		mi.set_surface_override_material(i, src.get_meta("clay"))
		dressed += 1


## A room's model (clay_*_in.glb, the furniture): its cold white things are linen and china, not snow.
func _indoors(mi: MeshInstance3D) -> bool:
	var n: Node = mi
	while n and n.scene_file_path == "":
		n = n.get_parent()
	return n == null or n.scene_file_path.get_basename().ends_with("_in") or n.scene_file_path.get_file() == "clay_furniture.glb"
