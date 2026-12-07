class_name Usable
extends Node3D
## Something the keeper can press E on: shows `label.call()` as the prompt when the player is within `radius` (an empty
## string hides it), and emits `used` on E. Same `interactables` group pattern as the car and the shop counter.
## The player picks by look ray first (1.0 "Interaction"): the Usable whose point (this node, `pick_height` above it) the
## crosshair passes within `pick_radius` of wins, so a hearth, a mug and a head can sit close together; nothing aimed
## at falls back to the nearest one in range.

signal used(player: Node3D)

## E works from further than `radius` and a wider cone than `pick_radius`, like 1.0's 2.7 m ray against whole meshes.
const REACH := 1.5
const PICK_MIN := 0.3
const PICK_GROW := 0.07 ## the cone widens by this much per metre of distance
var radius := 1.4
var label := Callable()
var pick_radius := 0.5
var pick_height := 0.0
var priority := 0   ## aimed at, a higher one wins over a lower one: what sits in front of another's point (the sign on the door)


func _ready() -> void:
	add_to_group("interactables")


func prompt_for(p: Node3D, reach := 1.0) -> String:
	if not label.is_valid() or p.global_position.distance_to(global_position) > radius * reach:
		return ""
	return label.call()


## The point the look ray is tested against.
func pick_point() -> Vector3:
	return global_position + Vector3.UP * pick_height


func interact(p: Node3D) -> void:
	used.emit(p)


## How far off the look ray the point may be and still count, at `along` metres from the eye.
func pick_reach(along: float) -> float:
	return maxf(pick_radius, PICK_MIN) * 1.3 + along * PICK_GROW
