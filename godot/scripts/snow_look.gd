class_name SnowLook
extends Node
## Gives every outdoor snow surface the shared 1.0 look (`snowShader`, shaders/snow.gdshader): the yard's terrain and drive
## snow from inn_yard.glb, the porch and path snow cells (PorchSnow), and the road's and the town's snow as world.gd streams
## them in (it watches every mesh entering the tree). Ground snow (SnowTrails.is_ground) gets mode 1 and goes to SnowTrails'
## ground map, with the bare surfaces round it (SnowTrails.BLOCKERS), so it dents everywhere like the yard's. It also feeds
## the shader the window light: how brightly the fire lights the windows (`n.fire`, with the same slow breathing as the
## glass) and the open door. Add under the Inn node's parent (it finds the yard model, the inn and PorchSnow itself).

## Blender snow materials that get the shared look: true = the pile snow colour, false = keeps its own (the shaded sides)
const PROP_SNOW := {"OutSnow": true, "StumpSnow": true, "FenceSnow": true, "SignSnow": true, "Snow": true, "SnowLoad": true,
	"ShovelSnow": true, "SnowShade": false, "SnowLoadShade": false}
var mat_by_name := {}      ## original material name -> its ShaderMaterial
var inn: Node3D
var swapped := 0
var _t := 0.0
var _live := false   ## the first sweep is done: from now on each mesh is seen as it enters the tree


func _ready() -> void:
	get_tree().node_added.connect(_added)
	call_deferred("_swap_all")


func _added(n: Node) -> void:
	if _live and n is MeshInstance3D and _scene().is_ancestor_of(n):
		_swap(n as MeshInstance3D)


## The scene this belongs to (its ancestor right under the root). The title screen's SnowLook is still alive while the
## loading screen adds the inn: it swapped the yard's snow first, with no SnowTrails to hand it to, and the inn's own
## SnowLook then skipped it as already dressed, so the yard had no ground map and no footprints (normal launches only).
func _scene() -> Node:
	var n: Node = self
	while n.get_parent() != null and n.get_parent() != get_tree().root:
		n = n.get_parent()
	return n


func _make(base: Color, vertex_color: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/snow.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	return m


func _swap_all() -> void:
	inn = get_parent().get_node_or_null("Inn") as Node3D
	for n in _scene().find_children("*", "MeshInstance3D", true, false):
		Boot.pump()   # behind the splash (boot.gd)
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var porch := inn != null and inn.has_node("PorchSnow") and inn.get_node("PorchSnow").is_ancestor_of(mi)
		if porch and mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).vertex_color_use_as_albedo:
			mi.material_override = _make(Color.WHITE, true)
			mi.material_override.set_shader_parameter("powder", true)
			mi.material_override.set_shader_parameter("mode", 3)   # footprints dent it like the yard (SnowTrails)
			swapped += 1
			continue
		_swap(mi)
	_live = true
	_feed()


## One mesh: its ground snow surfaces to the ground look (and the ground map), snow on props to the pile look, and in the
## road and town its bare surfaces to the ground map as blockers. A surface that already has its own material is left alone
## (the far village's vista look, anything a script dressed).
func _swap(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var trails := SnowTrails.inst
	var nm := String(mi.name)
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i)
		if mat == null:
			continue
		var mn := mat.resource_name
		if mi.material_override != null or mi.get_surface_override_material(i) != null:
			if trails and SnowTrails.BLOCKERS.has(mn):   # dressed (the road's textured asphalt), but bare all the same
				trails.add_ground(mi, i, Color.BLACK, true)
			continue
		var albedo: Color = (mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else Color("EEF2F8")
		if SnowTrails.is_ground(nm, mn):   # the yard's terrain, drive, tracks and bay, the road's and the town's ground snow
			var dense := nm == "Look_lanesnow"
			var wear := nm == "Look_drivejoin"
			var key := [mat, dense, wear]
			if not mat_by_name.has(key):
				mat_by_name[key] = _make(albedo, false)
				mat_by_name[key].set_shader_parameter("mode", 1)   # sinks under the dented ring, shades trails past it (SnowTrails)
				mat_by_name[key].set_shader_parameter("dense", dense)
				mat_by_name[key].set_shader_parameter("wear", wear)
			mi.set_surface_override_material(i, mat_by_name[key])
			mi.layers = Fire.SNOW_LAYER
			swapped += 1
			if trails and SnowTrails.rasterises(nm, mn):
				trails.add_ground(mi, i, albedo, false)
		elif mn in PROP_SNOW:   # snow on props, roofs, fences and stumps: the yard's look (1.0 pileMat)
			var key = "pile" if PROP_SNOW[mn] else mat
			if not mat_by_name.has(key):
				mat_by_name[key] = _make(Color("EFF3FA") if key is String else albedo, false)
			mi.set_surface_override_material(i, mat_by_name[key])
			swapped += 1
		elif trails and SnowTrails.BLOCKERS.has(mn):
			trails.add_ground(mi, i, Color.BLACK, true)




func _process(dt: float) -> void:
	_t += dt
	_feed()


func _feed() -> void:
	var fire := clampf(float(GameState.n.get("fire", 70.0)) / 100.0, 0.0, 1.0)
	var soft := 0.86 + sin(_t * 2.3) * 0.05 + sin(_t * 5.1 + 1.3) * 0.035 + sin(_t * 0.63) * 0.05
	var door := 1.0 if GameState.n.get("doorOpen", false) else 0.0
	var spill := Vector4((0.2 + fire * 0.9) * soft, door * (0.35 + fire * 0.65) * soft, 0, 0)   # 1.0 SNOWU.uSpill
	var inv := Transform3D.IDENTITY if inn == null else inn.global_transform.affine_inverse()
	RenderingServer.global_shader_parameter_set("snow_lit", spill)   # global uniforms: no walk over every snow material
	RenderingServer.global_shader_parameter_set("snow_inn_inv", Projection(inv))
