extends Node3D
## The model of another driver's car (scenes/car.tscn's Model). Four kinds (blender/build_npc_cars.py, one .glb each) share
## one footprint and one node contract (WheelFL/FR/BL/BR, DoorL/R, SeatL/R, DriverOut, CarPaint, Headlight, Taillight):
## each car instances one, picked at random (or `kind`, if set before it enters the tree), before guest_car.gd /
## road_traffic.gd / car.gd look for its parts. Only the one is instanced: loading all four for every car hitched the road.

const SCENES := {
	"wagon": preload("res://assets/models/npc_wagon.glb"),
	"sedan": preload("res://assets/models/npc_sedan.glb"),
	"pickup": preload("res://assets/models/npc_pickup.glb"),
	"hatch": preload("res://assets/models/npc_hatch.glb"),
}
const TAXI := "res://assets/models/npc_taxi.glb"   ## the station's (taxi.gd): kind "taxi", never picked at random

static var next_kind := ""   ## shots (tools/npc_car_shots.gd): the next car made is this kind

var kind := ""


func _ready() -> void:
	if get_child_count() == 0:
		build()


## town_traffic.gd builds its cars ahead, off the tree.
func build() -> void:
	if kind == "":
		kind = next_kind if next_kind != "" else SCENES.keys()[randi() % SCENES.size()]
	var m: Node = (load(TAXI) if kind == "taxi" else SCENES[kind]).instantiate()
	add_child(m)
	CarShine.dress(self, m)
	CarShine.shade(self, Vector2(1.8, 4.3), 0.0)
	m.owner = self   # find_child's owned search (guest_car.gd, car.gd, road_traffic.gd) skips unowned nodes and all below them
	assert(find_child("DoorR") and find_child("WheelBL") and find_child("DriverOut"), "npc car %s lacks its contract nodes" % kind)


## Car `n` in its own colour, with lamp lenses of its own that can light. Returns {meshes, head, tail}.
static func paint(n: Node3D, colour: Color) -> Dictionary:
	var out := {"meshes": []}
	var mats := {}
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # a moving car baked into SDFGI leaves a dark blot trailing it at night
		out.meshes.append(mi)
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null or not src.resource_name in ["CarPaint", "Taillight", "Headlight"]:
				continue
			if not mats.has(src.resource_name):
				var m := src.duplicate() as StandardMaterial3D
				if src.resource_name == "CarPaint":
					m.albedo_color = colour
				else:
					m.emission_enabled = true
					m.emission = Color(1.0, 0.12, 0.08) if src.resource_name == "Taillight" else Color(1.0, 0.93, 0.75)
					m.emission_energy_multiplier = 0.0
				mats[src.resource_name] = m
			mi.set_surface_override_material(i, mats[src.resource_name])
	out.head = mats.get("Headlight")
	out.tail = mats.get("Taillight")
	return out
