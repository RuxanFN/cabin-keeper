class_name Station
extends Node3D
## Maplewood Falls Station, at the end of Main Street, where the railway comes out of the hill and stops (2.0, Christian 2026-12-25): the keeper gets off
## here in the opening (arrival.gd). The model is blender/build_station.py: its own space has the depot's front at z 0 looking over the platform (+Z) at
## the track, x along the line with the tunnel at +x. The numbers below are that file's.

const AT := Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(197.6, 0, -73))   ## in town space (town_map.py): the track runs along town z
const DECK := 0.80        ## the platform's top
const EDGE := 4.5         ## how far out the platform goes
const TRACK := Vector3(0, 0.5, 5.9)   ## the rails' top, in the track's middle
const MOUTH := 24.0       ## the tunnel's face
const MAPS := Transform3D(Basis(Vector3.UP, 0.75), Vector3(-13.6, 0.80, 0.80))   ## the stand the keeper takes their map from, on the way to the steps
const LAMP_SCRIPT := preload("res://scripts/lamp.gd")
const LAMPS := [Vector3(-17.6, 3.55, 0.55), Vector3(-9.2, 3.55, 0.55), Vector3(10.4, 3.55, 0.55), Vector3(-20.9, 2.9, 0.2)]
const PENDANTS := [Vector3(-5.1, 2.9, 1.7), Vector3(0, 2.9, 1.7), Vector3(5.1, 2.9, 1.7)]


## True where the station stands, in town space: town.gd plants no trees there.
static func covers(at: Vector3) -> bool:
	return at.x > 189.5 and at.z < -38.0 and at.y < 2.0


func _ready() -> void:
	add_to_group("station")
	var stand := preload("res://assets/models/clay_mapstand.glb").instantiate() as Node3D
	stand.name = "MapStand"
	stand.transform = MAPS
	add_child(stand)
	var use := Usable.new()
	use.radius = 2.0
	use.pick_radius = 0.6
	use.position = Vector3(0, 1.1, 0.2)
	use.label = func(): return "" if GameState.g.hasMap else "E: take a town map"
	use.used.connect(func(_p):
		GameState.g.hasMap = true
		get_tree().call_group("tourist_map", "open_map", true))   # it unfolds in your mittens, as M does from now on
	stand.add_child(use)
	for at: Vector3 in LAMPS + PENDANTS:
		var l := Node3D.new()
		var model := Node3D.new()
		model.name = "Model"
		l.add_child(model)
		var o := OmniLight3D.new()
		o.name = "Light"
		o.light_color = Color(1, 0.8, 0.55)
		o.light_energy = 1.3
		o.omni_range = 7.5
		o.omni_attenuation = 1.2
		o.distance_fade_enabled = true
		o.distance_fade_begin = PerfTune.FAR
		o.distance_fade_length = PerfTune.FAR
		l.add_child(o)
		l.set_script(LAMP_SCRIPT)
		l.position = at
		add_child(l)
