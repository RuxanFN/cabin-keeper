class_name HandEase
extends Node
## A first-person arm, or the thing it brought, that changes hands without a jump: from where it was drawn last it eases into however it is held now, whoever poses it (or nobody:
## most stay as they were built). A child of the arm, last in the frame. `Hands.hand_over` and `hand_off` put it there.

const SECS := 0.3
const LOW := Vector3(0.0, -0.55, 0.12)   ## from the picture to below it, for a hand that comes or goes

var hands: Hands
var from: Transform3D      ## in the hands' view, as it was drawn last
var away := false          ## out of the picture, and gone
var _rest: Transform3D     ## as it is posed now, in its parent's space
var _put: Transform3D      ## and as this left it
var _t := 0.0


static func into(h: Hands, arm: Node3D, was: Transform3D) -> void:
	var o := HandEase.new()
	o.hands = h
	o.from = was
	arm.add_child(o)


## The arm lets go and sinks out of the picture.
static func off(h: Hands, arm: Node3D) -> void:
	for o in arm.find_children("*", "HandEase", false, false):   # still easing into its grip: let go of within SECS
		o.free()
	arm.reparent(h.view_root())
	var o := HandEase.new()
	o.hands = h
	o.from = arm.global_transform
	o.away = true
	arm.add_child(o)


func _ready() -> void:
	process_priority = 100
	_put = (get_parent() as Node3D).transform
	_rest = _put
	_process(0.0)


func _process(dt: float) -> void:
	var arm := get_parent() as Node3D
	if arm.transform != _put and arm.transform != arm.get_meta("pointed", _put):   # posed anew; Hands.point only straightens it, and taken for its grip that left the hand short of the handle
		_rest = arm.transform
	_t += dt
	var k := smoothstep(0.0, SECS, _t)
	if away:
		arm.global_transform = from.translated(LOW * k)
		if k >= 1.0:
			arm.queue_free()
		return
	arm.global_transform = from.interpolate_with(arm.get_parent_node_3d().global_transform * _rest, k)
	if arm.has_node(^"Joints"):
		hands.sleeve(arm)
	_put = arm.transform
	if k >= 1.0:
		arm.transform = _rest
		queue_free()
