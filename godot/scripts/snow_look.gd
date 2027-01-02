class_name SnowLook
extends Node
## Gives every outdoor snow surface the shared 1.0 look (`snowShader`, shaders/snow.gdshader): the yard's terrain and drive
## snow from inn_yard.glb, the porch and path snow cells (PorchSnow), and the road's and the town's snow as world.gd streams
## them in (it watches every mesh entering the tree). Ground snow (SnowTrails.is_ground) gets mode 1 and goes to SnowTrails'
## ground map, with the bare surfaces round it (SnowTrails.BLOCKERS), so it dents everywhere like the yard's. It also feeds
## the shader the window light: how brightly the fire lights the windows (`n.fire`, with the same slow breathing as the
## glass) and the open door. Add under the Inn node's parent (it finds the yard model, the inn and PorchSnow itself).

## All snow is this one snow (Christian, 2026-12-23): the yard's and the hillside's colour, on the ground, on props and roofs, in the clay's maps
## (clay_snow.gdshaderinc has it too) and in every script that makes some.
const SNOW := Color("E6EBF3")
## Snow that something has been over, so it keeps its own colour: the drive's grime and slush, trodden paths and pads.
const WORN := ["DriveSlush", "DriveGrime", "YardPath", "TrailSnow", "PackedSnow"]
## Blender materials of snow lying on props, roofs, fences and stumps
const PROP_SNOW := ["OutSnow", "StumpSnow", "FenceSnow", "SignSnow", "Snow", "SnowLoad", "ShovelSnow", "SnowShade", "SnowLoadShade", "FindSnow", "PackedSnow", "TreeSnow"]
const CLAY_SNOW := preload("res://assets/models/clay_snow.glb")   ## the drifts painted into the clay models (tools/bake_clay_snow.py), by the model's file name
static var _clay := {}      ## file name -> Mesh
var mat_by_name := {}      ## original material name -> its ShaderMaterial
var inn: Node3D
var swapped := 0
var _t := 0.0

## The night's weather on the snow (snow_core.gdshaderinc `snow_state`): x fresh and soft, y scoured by the wind, z crusted by the cold, w the
## powder veils blowing over it. A night starts at MIDDLE and eases to its weather, EASE seconds for the whole way (a night is 360).
const MIDDLE := Vector4(0.4, 0.3, 0.0, 0.0)
const EASE := 90.0
var state := MIDDLE
var _night := -1
var _stack := 0.0   ## how warm the hearth has made the chimney: the roof snow draws back from it (snow.gdshader)
var _blow := Vector2.ZERO   ## how far the wind has carried the veils, summed up: a turn of the wind never makes them jump


static func weather(ev: String) -> Vector4:
	match ev:
		"blizzard": return Vector4(0.5, 0.9, 0.0, 1.0)
		"wind", "drift": return Vector4(0.1, 1.0, 0.2, 0.9)
		"clear", "coldsnap": return Vector4(0.1, 0.25, 1.0, 0.0)
		"calm", "fog": return Vector4(1.0, 0.0, 0.0, 0.0)
		"outage": return Vector4(0.1, 0.0, 1.0, 0.0)   # freezing rain
	return Vector4(0.9, 0.15, 0.0, 0.3)


func _weather(dt: float) -> void:
	if int(GameState.g.get("night", 1)) != _night:
		_night = int(GameState.g.get("night", 1))
		state = MIDDLE
		_stack = 0.0
	_stack = move_toward(_stack, clampf(float(GameState.n.get("fire", 70.0)) / 60.0, 0.0, 1.0), dt / EASE)
	var to := weather(str(GameState.n.get("event", "")))
	to.w *= clampf(float(GameState.settings.get("snow", 1.0)), 0.0, 1.0)
	for i in 4:
		state[i] = move_toward(state[i], to[i], dt / EASE)
	_blow += Snowfall.wind * 1.3 * dt
	var gust := clampf(Snowfall.wind.length() / maxf(Snowfall.speed, 0.1) - 1.0, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("snow_state", Vector4(state.x, state.y, state.z, state.w * (0.55 + 0.45 * gust)))
	RenderingServer.global_shader_parameter_set("snow_blow", _blow)


## Straight to tonight's weather (pictures).
func settle() -> void:
	_weather(0.0)
	_weather(EASE)


## `--inn --check`: "" or why.
func check() -> String:
	var ev = GameState.n.get("event", "")
	var night = GameState.g.get("night", 1)
	var fall = GameState.settings.get("snow", 1.0)
	var why := ""
	GameState.settings["snow"] = 1.0
	for e: String in [""] + NightEvents.EVENTS.keys():
		GameState.n["event"] = e
		_night = -1
		_weather(1.0)
		if (state - MIDDLE).length() > 0.05:
			why = "'%s' changes the snow at once (%s)" % [e, state]
		_weather(EASE)
		if not state.is_equal_approx(weather(e)):
			why = "'%s' left the snow at %s" % [e, state]
		if e in ["clear", "coldsnap", "calm", "fog", "outage"] and state.w > 0.0:
			why = "powder blows on a '%s' night" % e
	GameState.n["event"] = "blizzard"
	GameState.settings["snow"] = 0.0
	settle()
	if state.w > 0.0:
		why = "powder blows with the Snowfall setting at 0"
	GameState.settings["snow"] = fall
	GameState.g["night"] = int(night) + 1
	_weather(0.0)
	if state != MIDDLE:
		why = "a new night did not start from the middle"
	GameState.g["night"] = night
	GameState.n["event"] = ev
	_night = -1
	_weather(0.0)
	return why
var _live := false   ## the first sweep is done: from now on each mesh is seen as it enters the tree


func _ready() -> void:
	get_tree().node_added.connect(_added)
	call_deferred("_swap_all")


func _added(n: Node) -> void:
	if _live and n is Node3D and _scene().is_ancestor_of(n):
		_take(n)


func _take(n: Node) -> void:
	if n is MeshInstance3D:
		_swap(n)
	elif n is MultiMeshInstance3D:
		_swap_many(n)
	elif n is StaticBody3D and String(n.name).ends_with("Drifts"):
		n.collision_layer = SnowTrails.DRIFT_BLOCK   # the clay drifts' boxes steer the townsfolk (the nav bake sees them); you wade in
	elif n.scene_file_path != "":
		_clay_drifts(n)


## A clay model's drifts are in its map, not a mesh of their own: its baked copy tells SnowTrails how high they lie, and
## clay.gdshader dents them.
func _clay_drifts(n: Node3D) -> void:
	if SnowTrails.inst == null:
		return
	if _clay.is_empty():
		var src := CLAY_SNOW.instantiate()
		for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
			_clay[String(mi.name)] = mi.mesh
		src.free()
	var mesh: Mesh = _clay.get(n.scene_file_path.get_file().get_basename())
	if mesh:
		SnowTrails.inst.add_ground(n, 0, SNOW, false, mesh, true)


## The scene this belongs to (its ancestor right under the root). The title screen's SnowLook is still alive while the
## loading screen adds the inn: it swapped the yard's snow first, with no SnowTrails to hand it to, and the inn's own
## SnowLook then skipped it as already dressed, so the yard had no ground map and no footprints (normal launches only).
func _scene() -> Node:
	var n: Node = self
	while n.get_parent() != null and n.get_parent() != get_tree().root:
		n = n.get_parent()
	return n


static func make(base := SNOW, vertex_color := false, mode := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/snow.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("mode", mode)
	return m


func _swap_all() -> void:
	inn = get_parent().get_node_or_null("Inn") as Node3D
	for n in _scene().find_children("*", "Node3D", true, false):
		Boot.pump()   # behind the splash (boot.gd)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			_take(n)
			continue
		var porch := inn != null and inn.has_node("PorchSnow") and inn.get_node("PorchSnow").is_ancestor_of(mi)
		if porch and mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).vertex_color_use_as_albedo:
			mi.material_override = make(Color.WHITE, true, 3)   # footprints dent it like the yard (SnowTrails)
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
		var albedo: Color = (mat as BaseMaterial3D).albedo_color if mn in WORN else SNOW
		if SnowTrails.is_ground(nm, mn):   # the yard's terrain, drive, tracks and bay, the road's and the town's ground snow
			var narrow := SnowTrails.is_narrow(nm)
			var dense := nm == "Look_lanesnow" or narrow
			var wear := nm == "Look_drivejoin"
			var bank := nm.begins_with("RiverBank")
			var key := [mat, dense, wear, narrow, bank]
			if not mat_by_name.has(key):
				mat_by_name[key] = make(albedo, false, 1)   # cut out under the dented ring, shades trails past it (SnowTrails)
				mat_by_name[key].set_shader_parameter("dense", dense)
				mat_by_name[key].set_shader_parameter("narrow", narrow)
				mat_by_name[key].set_shader_parameter("wear", wear)
				mat_by_name[key].set_shader_parameter("bank", bank)
			mi.set_surface_override_material(i, mat_by_name[key])
			Fire.put_on(mi, Fire.SNOW_LAYER)
			swapped += 1
			if trails and SnowTrails.rasterises(nm, mn):
				trails.add_ground(mi, i, albedo, false, null, narrow)
		elif mn in PROP_SNOW and mat is BaseMaterial3D:   # a pine's own snow sways with it (Pines.dress)
			mi.set_surface_override_material(i, _pile(albedo))
			swapped += 1
		elif trails and SnowTrails.BLOCKERS.has(mn):
			trails.add_ground(mi, i, Color.BLACK, true)


## Snow lying on things, `albedo` its colour
func _pile(albedo: Color) -> ShaderMaterial:
	if not mat_by_name.has(albedo):
		mat_by_name[albedo] = make(albedo)
	return mat_by_name[albedo]


## A MultiMesh has no surface overrides: its mesh's own snow material changes.
func _swap_many(mm: MultiMeshInstance3D) -> void:
	var mesh := mm.multimesh.mesh if mm.multimesh and mm.material_override == null else null
	for i in mesh.get_surface_count() if mesh else 0:
		var mat := mesh.surface_get_material(i)
		if mat is BaseMaterial3D and mat.resource_name in PROP_SNOW:
			mesh.surface_set_material(i, _pile(mat.albedo_color if mat.resource_name in WORN else SNOW))
			swapped += 1


func _process(dt: float) -> void:
	_t += dt
	_weather(dt)
	_feed()


func _feed() -> void:
	var fire := clampf(float(GameState.n.get("fire", 70.0)) / 100.0, 0.0, 1.0)
	var soft := 0.86 + sin(_t * 2.3) * 0.05 + sin(_t * 5.1 + 1.3) * 0.035 + sin(_t * 0.63) * 0.05
	var door := 1.0 if GameState.n.get("doorOpen", false) else 0.0
	var spill := Vector4((0.2 + fire * 0.9) * soft, door * (0.35 + fire * 0.65) * soft, _stack, 0)   # 1.0 SNOWU.uSpill
	var inv := Transform3D.IDENTITY if inn == null else inn.global_transform.affine_inverse()
	RenderingServer.global_shader_parameter_set("snow_lit", spill)   # global uniforms: no walk over every snow material
	RenderingServer.global_shader_parameter_set("snow_inn_inv", Projection(inv))


## The first open snow sheet under `n` that faces down (wound the wrong way, so lit from underneath: a big blue patch), or "".
static func upside_down(n: Node) -> String:
	var seen := 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var called := String(mi.name).trim_prefix("@")
		if mi.mesh == null or not ["Vista_ridge", "Drifts", "NoColHeaps", "NoColSkiBanks", "bank"].any(called.begins_with):
			continue
		seen += 1
		var up := 0.0
		var normals: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for v in normals:
			up += (mi.global_basis * v).normalized().y
		if up < 0.0:
			return "%s faces down (mean normal y %.2f)" % [mi.get_path(), up / normals.size()]
	return "" if seen > 4 else "found only %d snow sheets to look at" % seen


## A spot on `model`'s own snow (tools/bake_clay_snow.py) with snow `reach` m all round it.
static func clay_spot(town: Node, model: String, reach: float) -> Vector3:
	var at: Node3D
	for n in town.find_children("*", "Node3D", true, false):
		if n.scene_file_path.get_file().get_basename() == model:
			at = n
	if at == null:
		return Vector3.INF
	var st := SnowTrails.inst
	var src := CLAY_SNOW.instantiate()
	var mesh: Mesh = (src.find_child(model, true, false) as MeshInstance3D).mesh
	src.free()
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := at.global_transform * v
		var ok := absf(st.ground_at(p.x, p.z) - p.y) < 0.03
		for d in [Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
			ok = ok and absf(st.ground_at(p.x + d.x, p.z + d.y) - p.y) < 0.35
		if ok:
			return p
	return Vector3.INF
