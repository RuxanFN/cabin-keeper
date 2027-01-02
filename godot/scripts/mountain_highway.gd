class_name MountainHighway
extends Node3D
## The old highway along the south range, beyond the town: seen from Main Street and the road into town, never driven
## (docs/superpowers/specs/2026-12-25-mountain-highway-design.md). Its stone, arches and tunnel mouths are one model
## (cabin-keeper/blender/build_highway.py) laid on data/highway_line.json. Made like the valley train's bridge (valley_train.gd),
## but the fog never reaches it: Kevin wants it clear in every weather. Its cars: highway_traffic.gd.
## Pictures: `-- --road --highway-shots <dir>`, with --hour and --event fog.

const MODEL := preload("res://assets/models/mountain_highway.glb")
const ASPHALT := preload("res://assets/models/town_ground_AsphaltAlbedo.webp")
const LINE := "res://data/highway_line.json"
const CLAY := preload("res://shaders/clay_vista.gdshader")
const GLOW := preload("res://shaders/village_glow.gdshader")
const LIGHT := preload("res://shaders/far_light.gdshader")
const BULB := preload("res://shaders/glass_bulb.gdshader")
const PRIORITY := ValleyTrain.PRIORITY
const NEAR := 190.0                         ## m: closer than this a stretch shows its raised stones, farther its flat ones
const LAMPLIGHT := 1.5                      ## the lanterns' glow on the stone by night
const LANTERN := [0.4, 2.2]                 ## their glass, by day and by night

var line := PackedVector3Array()            ## a point every 2 m
var clay := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var bulbs := ShaderMaterial.new()           ## the string lights', the train bridge's
var lanterns: MultiMeshInstance3D           ## seen from far off
var traffic := HighwayTraffic.new()


func _init() -> void:
	name = "MountainHighway"


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINE))
	for p in data.pts:
		line.append(Vector3(p[0], p[1], p[2]))
	_build()
	traffic.setup(line, data.mouths)
	add_child(traffic)
	_process(0.0)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--highway-shots")
	if i >= 0:
		_shots.call_deferred(args[i + 1])


## HighwayN* close by, HighwayF* from afar, HighwayCol to walk into.
func _build() -> void:
	clay.shader = CLAY
	clay.render_priority = PRIORITY
	clay.set_shader_parameter("haze_k", 0.0)   # no fog on it
	clay.set_shader_parameter("stone", 1.0)   # as on the train's bridge
	clay.set_shader_parameter("stone_tex", ValleyTrain.STONE)
	clay.set_shader_parameter("stone_n", ValleyTrain.STONE_N)
	clay.set_shader_parameter("asphalt_tex", ASPHALT)
	clay.set_shader_parameter("palette", 24.0)
	glass.shader = GLOW
	glass.render_priority = PRIORITY
	bulbs.shader = BULB
	bulbs.render_priority = PRIORITY + 1
	var v := MODEL.instantiate()
	add_child(v)
	var at := PackedVector3Array()
	for mi: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		if mi.name == &"HighwayCol":
			mi.create_trimesh_collision()
			mi.mesh = null
			continue
		if mi.name == &"LampAt":   # a speck of a triangle at each light
			at = mi.mesh.get_faces()
			mi.mesh = null
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src.albedo_texture:
				clay.set_shader_parameter("albedo_tex", src.albedo_texture)
				clay.set_shader_parameter("rough", src.roughness)
			elif src.resource_name == "ViaductBulb":
				mi.set_surface_override_material(i, bulbs)
				continue
			else:
				glass.set_shader_parameter("tint", src.emission)
			mi.set_surface_override_material(i, clay if src.albedo_texture else glass)
		if String(mi.name).begins_with("HighwayN"):
			mi.visibility_range_end = NEAR
		else:
			mi.visibility_range_begin = NEAR
			mi.visibility_range_end = 2000.0   # set, so no size rule (mountain_road.gd _draw_distances) can hide it
			Shade.twin(mi).visibility_range_end = 2000.0   # as the train's bridge
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = at.size() / 3
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), (at[i * 3] + at[i * 3 + 1] + at[i * 3 + 2]) / 3.0))
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.render_priority = PRIORITY + 1   # or the stone behind a light is drawn over it
	m.set_shader_parameter("color", Color(1.0, 0.7, 0.32))
	m.set_shader_parameter("size_px", 4.0)
	m.set_shader_parameter("halo_m", 2.6)
	lanterns = MultiMeshInstance3D.new()
	lanterns.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
	lanterns.multimesh = mm
	lanterns.material_override = m
	lanterns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lanterns.visibility_range_end = 2000.0
	v.add_child(lanterns)


func _process(_dt: float) -> void:
	var dark := smoothstep(0.02, -0.12, NightSky.sun_direction(NightClock.sky_hour()).y)
	clay.set_shader_parameter("lamplight", dark * LAMPLIGHT)
	clay.set_shader_parameter("turned", dark * 0.42)   # light on its shady side by night only, or it is black; by day it is as dark and cold as the railway bridge's (Kevin, 2026-12-28)
	glass.set_shader_parameter("level", lerpf(LANTERN[0], LANTERN[1], dark))
	bulbs.set_shader_parameter("level", dark)
	lanterns.visible = dark > 0.01
	(lanterns.material_override as ShaderMaterial).set_shader_parameter("energy", dark * 1.3)


## A way down the mountain, cut where it would come over the road (an avalanche's snow is up to 55 m across, peak_life.gd).
func short_of(path: Array[Vector3]) -> Array[Vector3]:
	for i in path.size():
		for p in line:
			if p.distance_to(path[i]) < 70.0:
				return path.slice(0, i)
	return path


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	traffic.process_mode = Node.PROCESS_MODE_ALWAYS   # the shot runner pauses the tree
	get_tree().create_timer(2.0).timeout.connect(traffic.fill)   # as many as the asked hour has
	var side := func(i: int, out: float, up: float) -> Vector3:   # `out` m off the line's point i, toward the town
		return to_global(line[i] - (line[i + 1] - line[i - 1]).cross(Vector3.UP).normalized() * out + Vector3.UP * up)
	var shots: Node = load("res://tools/shots.gd").new()
	shots.dir = dir
	shots.shots = [
		["a_ridge.png", Vector3(76, 13, 372), Vector3(260, 50, 860), 6.0],
		["b_into_town.png", Vector3(99.5, 12.2, 490), Vector3(100, 50, 860), 9.0],
		["b_street.png", Vector3(97, 12.1, 590), Vector3(120, 45, 860), 9.5],
		["c_side.png", side.call(165, 170.0, -10.0), side.call(170, 0.0, -6.0), 10.0],
		["d_mouth.png", side.call(57, 26.0, 6.0), side.call(41, 0.0, 2.0), 12.0],
		["e_spur.png", side.call(299, 48.0, 8.0), side.call(320, 0.0, 0.0), 14.0],
		["e_traffic.png", side.call(120, 42.0, 9.0), side.call(150, 0.0, 0.0), 15.0],
		["f_edge.png", side.call(150, 9.0, 2.2), side.call(153, 5.0, 0.3), 16.0],
		["h_fence.png", side.call(150, 2.4, 1.7), side.call(152, 5.0, 0.8), 17.0],
		["g_deck.png", side.call(150, 0.0, 3.0), side.call(166, 0.0, 1.0), 18.0],
	]
	add_child(shots)
