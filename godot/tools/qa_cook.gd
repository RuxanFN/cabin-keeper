extends Node
## Play the cooking by hand: `godot --path godot -- --inn --qa-cook` (with sound, scratch save). You stand at the board with a
## full basket and the fire lit; F2 empties the pot and gives you the basket for the next dish.

const DISHES := ["soup", "stew", "fishstew", "chowder", "porridge"]

var cooking: Node3D
var _next := 0


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	GameState.g.wake["fire"] = true   # as if you had lit it: until then the first night keeps it out
	_fill()


func _process(_d: float) -> void:
	GameState.n["fire"] = 80.0   # it never burns down while you try things


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_F2 and cooking.prep.chop.is_empty():
		_fill()


func _fill() -> void:
	var n: Dictionary = GameState.n
	var parts: Dictionary = Recipes.RECIPE_PARTS[DISHES[_next]]
	n.merge({"basket": parts.core + [parts.extra], "veg": DISHES[_next], "sel": "veg", "cutUp": false, "bowl": false, "bowls": 0}, true)
	n.merge({"pot": "empty", "potIngs": [], "potCount": 0, "cook": 0.0}, true)
	_next = (_next + 1) % DISHES.size()
	var p := get_tree().get_first_node_in_group("player") as Node3D
	p.global_position = cooking.to_global(cooking.BLOCK_AT + Vector3(0.95, -0.76, 0))
	var to: Vector3 = cooking.to_global(cooking.BLOCK_AT) - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.cam.rotation.x = -0.6
