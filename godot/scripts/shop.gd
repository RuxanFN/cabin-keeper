extends "res://scripts/static_collision.gd"
## The general store: its door swings for anyone close, and E at the counter opens the shop panel.

const ITEMS := [
	{"id": "firewood", "name": "Firewood bundle", "price": 5},
	{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	{"id": "record", "name": "Record: Winter Lofi", "price": 15},
]
const COUNTER_FRONT := Vector3(1.4, 0, -2.6)   ## where you stand to buy, in the shop's own space


func _ready() -> void:
	add_to_group("interactables")
	add_child(DoorSwing.new($Model.find_child("ShopDoor")))
	super()


func prompt_for(player: Node3D) -> String:
	return "E: browse the shelves" if player.global_position.distance_to(to_global(COUNTER_FRONT)) < 1.4 else ""


func interact(_player: Node3D) -> void:
	get_tree().call_group("hud", "open_shop", "General Store", ITEMS)
