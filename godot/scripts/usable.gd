class_name Usable
extends Node3D
## Something the keeper can press E on: shows `label.call()` as the prompt when the player is within `radius` (an empty
## string hides it), and emits `used` on E. Same `interactables` group pattern as the car and the shop counter.

signal used(player: Node3D)

var radius := 1.4
var label := Callable()


func _ready() -> void:
	add_to_group("interactables")


func prompt_for(p: Node3D) -> String:
	if not label.is_valid() or p.global_position.distance_to(global_position) > radius:
		return ""
	return label.call()


func interact(p: Node3D) -> void:
	used.emit(p)
