class_name SnowLook
extends Node
## Gives every outdoor snow surface the shared 1.0 look (`snowShader`, shaders/snow.gdshader): the yard's terrain and drive
## snow from inn_yard.glb and the porch and path snow cells (PorchSnow). It also feeds the shader the window light: how
## brightly the fire lights the windows (`n.fire`, with the same slow breathing as the glass) and the open door.
## Add under the Inn node's parent (it finds the yard model, the inn and PorchSnow itself).

## Blender snow materials that get the shared look: true = the pile snow colour, false = keeps its own (the shaded sides)
const PROP_SNOW := {"OutSnow": true, "StumpSnow": true, "FenceSnow": true, "SignSnow": true, "Snow": true, "SnowLoad": true,
	"ShovelSnow": true, "SnowShade": false, "SnowLoadShade": false}
var mat_by_name := {}      ## original material name -> its ShaderMaterial
var inn: Node3D
var swapped := 0
var _t := 0.0


func _ready() -> void:
	call_deferred("_swap_all")


func _make(base: Color, vertex_color: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/snow.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	return m


func _swap_all() -> void:
	inn = get_parent().get_node_or_null("Inn") as Node3D
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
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
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name in ["YardSnow", "DriveSnow", "DriveSlush"]:   # the tracks and bay are packed snow too
				if not mat_by_name.has(mat):
					mat_by_name[mat] = _make((mat as BaseMaterial3D).albedo_color, false)
					mat_by_name[mat].set_shader_parameter("mode", 1)   # sinks under the dented ring, shades trails past it (SnowTrails)
				mi.set_surface_override_material(i, mat_by_name[mat])
				mi.layers = Fire.SNOW_LAYER
				swapped += 1
			elif mat != null and mat.resource_name in PROP_SNOW:   # snow on props, roofs, fences and stumps: the yard's look (1.0 pileMat)
				var key = "pile" if PROP_SNOW[mat.resource_name] else mat
				if not mat_by_name.has(key):
					mat_by_name[key] = _make(Color("EFF3FA") if key is String else (mat as BaseMaterial3D).albedo_color, false)
				mi.set_surface_override_material(i, mat_by_name[key])
				swapped += 1
	_feed()




func all_materials() -> Array:
	var out: Array = mat_by_name.values()
	for d in get_parent().find_children("Drifts", "Node3D", true, false):
		if d.get_child_count() > 0:
			out.append((d.get_child(0) as MeshInstance3D).material_override)
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("snow.gdshader"):
			out.append(m)
	return out


func _process(dt: float) -> void:
	_t += dt
	_feed()


## all_materials() walks every mesh in the scene (thousands): it cost ~20 ms a frame when run each frame, so the list is
## rebuilt every few seconds (drifts and snow cells come and go) and reused in between.
var _mats: Array = []
var _mats_at := -100.0


func _cached_materials() -> Array:
	if _t - _mats_at > 3.0 or _mats.any(func(m): return not is_instance_valid(m)):
		_mats = all_materials()
		_mats_at = _t
	return _mats


func _feed() -> void:
	var fire := clampf(float(GameState.n.get("fire", 70.0)) / 100.0, 0.0, 1.0)
	var soft := 0.86 + sin(_t * 2.3) * 0.05 + sin(_t * 5.1 + 1.3) * 0.035 + sin(_t * 0.63) * 0.05
	var door := 1.0 if GameState.n.get("doorOpen", false) else 0.0
	var spill := Vector4((0.2 + fire * 0.9) * soft, door * (0.35 + fire * 0.65) * soft, 0, 0)   # 1.0 SNOWU.uSpill
	var inv := Transform3D.IDENTITY if inn == null else inn.global_transform.affine_inverse()
	for m in _cached_materials():
		m.set_shader_parameter("spill", spill)
		m.set_shader_parameter("inn_inv", inv)
