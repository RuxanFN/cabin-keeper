extends Node3D
## The model of another driver's car (scenes/car.tscn's Model). Four kinds (blender/build_npc_cars.py, one .glb each) share
## one footprint and one node contract (WheelFL/FR/BL/BR, DoorL/R, DoorHoleL/R, DriverOut, CarPaint, Headlight, Taillight):
## each car instances one, picked at random (or `kind`, if set before it enters the tree), before guest_car.gd /
## road_traffic.gd / car.gd look for its parts. Only the one is instanced: loading all four for every car hitched the road.

const SCENES := {
	"wagon": preload("res://assets/models/npc_wagon.glb"),
	"sedan": preload("res://assets/models/npc_sedan.glb"),
	"pickup": preload("res://assets/models/npc_pickup.glb"),
	"hatch": preload("res://assets/models/npc_hatch.glb"),
}

static var next_kind := ""   ## shots (tools/npc_car_shots.gd): the next car made is this kind

var kind := ""


func _ready() -> void:
	if kind == "":
		kind = next_kind if next_kind != "" else SCENES.keys()[randi() % SCENES.size()]
	var m: Node = SCENES[kind].instantiate()
	add_child(m)
	m.owner = self   # find_child's owned search (guest_car.gd, car.gd, road_traffic.gd) skips unowned nodes and all below them
	assert(find_child("DoorR") and find_child("WheelBL") and find_child("DriverOut"), "npc car %s lacks its contract nodes" % kind)
