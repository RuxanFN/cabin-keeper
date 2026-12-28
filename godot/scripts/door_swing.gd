class_name DoorSwing
extends Node
## Swings a door's hinge open while anyone in the "walkers" group is close, and shut once they have gone.
## It starts open, so the navmesh is baked with the doorway clear.

const REACH := 2.0
const OPEN := 1.5   ## radians; positive swings the door into the building, for the inn and the shop alike

var hinge: Node3D
var manual := false        ## the inn's door: the keeper opens and shuts it with E (`keeper_open`); guests still open it by walking up
var keeper_open := false
var locked := false        ## a shop after hours (shop.gd): shut for everyone outside; it still opens for anyone inside (the keeper, the clerk leaving)
var kind := "shop"       ## its sounds: "shop", or "door" for the inn's
var bell := false          ## a little brass bell over it rings as it opens (shops and food places)
var inside_test := Callable()   ## (world point) -> bool, for `locked`

var _settled := false      ## shut once since it was built: that first closing, as the place loads, is silent


func _init(h: Node3D = null) -> void:
	hinge = h


func _ready() -> void:
	hinge.rotation.y = OPEN


## The sounds of a door that turned from `was` to `now` (radians, 0 shut): the latch as it leaves the frame, the thump as it is home.
static func sound(door: Node3D, was: float, now: float, sounds: String, vol := 1.0) -> void:
	var opens := is_zero_approx(was)
	if opens == is_zero_approx(now) or not door.is_inside_tree():
		return
	var cam := door.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(door.global_position) < 20.0:
		Sfx.play(sounds + ("_open" if opens else "_shut"), door.global_position, vol)
		Sfx.play("latch", door.global_position, vol * 0.27, 1.1 if opens else 0.84)
		if opens and sounds == "door" and Fire.storm() > 0.45:
			Sfx.play("door_rush", door.global_position, 0.42, 1.0, "Ambience")


## Is `p` (world) on the inside of the doorway? `inside_test` says (shop.gd sets it from its door places); without one, never.
func inside(p: Vector3) -> bool:
	return inside_test.is_valid() and inside_test.call(p)


func _physics_process(dt: float) -> void:
	var near := false
	for w in get_tree().get_nodes_in_group("walkers"):
		if manual and w.is_in_group("player"):
			continue
		if locked and not inside((w as Node3D).global_position):
			continue
		if (w as Node3D).global_position.distance_to(hinge.global_position) < REACH:
			near = true
			break
	var was := hinge.rotation.y
	hinge.rotation.y = move_toward(was, OPEN if near or (manual and keeper_open) else 0.0, dt * 2.5)
	if _settled and was != hinge.rotation.y:   # its draught, and the thud as it shuts, stir what hangs close by
		var thud := is_zero_approx(hinge.rotation.y)
		Swing.knock(get_tree(), hinge.global_position + Vector3.UP * 1.8, hinge.global_basis.z * (0.9 if thud else 0.02), 3.5)
	if _settled:
		sound(hinge, was, hinge.rotation.y, kind)
		if bell and is_zero_approx(was) and hinge.rotation.y > 0.0:
			Sfx.play("shop_bell", hinge.global_position + Vector3.UP * 2.0)
	_settled = _settled or hinge.rotation.y == 0.0
