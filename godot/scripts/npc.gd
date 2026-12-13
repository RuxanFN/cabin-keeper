extends Node3D
## A guest built from people.gltf: dressed like makePersonGLB in cabin-keeper.html, walks over the navmesh
## and swings arms and legs while walking.

signal arrived

const SPEED := 1.3
## Optional parts that start hidden (VARIANTS and PERSON_HATS in cabin-keeper.html).
const VARIANTS := ["Hair_short", "Hair_long", "Hair_bun", "Hair_pony", "Hair_curly", "Hair_braid", "Beard", "Beard_big",
	"Mustache", "Glasses", "Earmuffs", "Antlers", "Goggles", "Coat_parka", "Coat_sweater", "Coat_cape", "Backpack",
	"Pack_peddler", "Hat_beanie", "Hat_cap", "Hat_earflap", "Hat_brim", "Hat_hood", "Hat_kerchief", "Hat_santa",
	"Hat_wizard", "Hat_helmet", "Hat_crown", "Hat_ranger", "Hat_hardhat"]

var walking := false
var _phase := 0.0
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var person: Node3D = $Model.get_node("Person")
@onready var _legs := [person.get_node("LegL"), person.get_node("LegR")]
@onready var _arms := [person.get_node("Torso/ArmL"), person.get_node("Torso/ArmR")]


func _ready() -> void:
	add_to_group("walkers")
	_arms[0].rotation.z = 0.07
	_arms[1].rotation.z = -0.07


## o: coat, scarf, hat_color, skin, hair_color, pants (Colors); hat, hair (node names such as "Hat_beanie").
## `extra`: more parts to show (road_people.gd). `bare`: the hidden variants (about 1,100 of the 1,280 nodes) are freed
## before the colours go on; painting and keeping them all cost a 25-30 ms frame per person on the drive.
func dress(o: Dictionary, extra: Array = [], bare := false) -> void:
	for n in person.find_children("*", "Node3D", true, false):
		var s := String(n.name)
		if s in VARIANTS or s.begins_with("Costume_") or s.begins_with("Armor_"):
			n.visible = false
	for part in [o.get("hat", ""), o.get("hair", "")]:
		var n := person.find_child(part, true, false) as Node3D
		if n:
			n.visible = true
	for x in extra:
		var n := person.find_child(x, true, false) as Node3D
		if n:
			n.visible = true
	if bare:
		for n in person.find_children("*", "Node3D", true, false):
			if is_instance_valid(n) and not n.visible:
				n.free()
	var coat: Color = o.coat
	var col := {"Coat": coat, "CoatDark": coat.darkened(0.28), "Scarf": o.scarf, "Hat": o.hat_color, "Skin": o.skin,
		"Hair": o.hair_color, "Pants": o.pants}
	var made := {}
	for mi in person.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null or not col.has(m.resource_name):
				continue
			if not made.has(m.resource_name):
				var c := m.duplicate() as BaseMaterial3D
				c.albedo_color = col[m.resource_name]
				made[m.resource_name] = c
			mi.set_surface_override_material(i, made[m.resource_name])


func walk_to(p: Vector3) -> void:
	agent.target_position = p
	walking = true


func _physics_process(dt: float) -> void:
	if walking and agent.is_navigation_finished():
		walking = false
		arrived.emit()
	if walking:
		var next := agent.get_next_path_position()
		var flat := Vector3(next.x - global_position.x, 0, next.z - global_position.z)
		if flat.length() > 0.01:
			global_position += flat.normalized() * minf(SPEED * dt, flat.length())
			rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), minf(1.0, 8 * dt))   # the model faces +Z
		global_position.y = lerpf(global_position.y, next.y, minf(1.0, 10 * dt))
	_phase += dt * 7.0
	var sw := sin(_phase) * (0.45 if walking else 0.0)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, sw, minf(1.0, 12 * dt))
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, -sw, minf(1.0, 12 * dt))
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, -sw * 0.8, minf(1.0, 12 * dt))
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, sw * 0.8, minf(1.0, 12 * dt))
