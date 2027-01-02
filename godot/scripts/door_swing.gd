class_name DoorSwing
extends Node
## A door on its hinge. The keeper opens and shuts it with E, looking anywhere at it (Christian, 2026-12-27: no automatic doors);
## anyone else in the "walkers" group opens it by walking up, and it shuts once they have gone. One you leave open shuts by itself
## AFTER seconds with nobody at it, the cabin's too (Christian, 2027-01-01).
## It starts open, so the navmesh is baked with the doorway clear.

const REACH := 2.0
const AFTER := 20.0
const OPEN := 1.5   ## radians; positive swings the door into the building, for the inn and the shop alike

var hinge: Node3D
var wide := OPEN           ## how far this one opens
var manual := false        ## the inn's door: fire.gd offers the E, and the night knows if it stands open
var keeper_open := false
var use: Usable            ## the E on any other door
var _pushed := false       ## you are shutting it: it goes, though you stand by it
var locked := false        ## a shop after hours (shop.gd): shut for everyone outside; it still opens for anyone inside (the keeper, the clerk leaving)
var kind := "shop"       ## its sounds: "shop", or "door" for the inn's
var bell := false          ## a little brass bell over it rings as it opens (shops and food places)
var inside_test := Callable()   ## (world point) -> bool, for `locked`

var _rest := 0.0
var _alone := 0.0          ## s it has stood open with nobody at it
var _settled := false      ## shut once since it was built: that first closing, as the place loads, is silent


func _init(h: Node3D = null) -> void:
	hinge = h


func _ready() -> void:
	hinge.rotation.y = wide
	if kind == "door":
		return
	var box := AABB()
	for m: MeshInstance3D in hinge.find_children("*", "MeshInstance3D", true, false) + ([hinge] if hinge is MeshInstance3D else []):
		var b := Hands._rel(m, hinge) * m.get_aabb()
		box = b if not box.has_volume() else box.merge(b)
	use = Usable.new()
	use.label = func():
		var p := get_tree().get_first_node_in_group("player") as Node3D
		return "" if locked and not (p and inside(p.global_position)) else "E: close" if is_open() else "E: open"
	use.used.connect(func(_p): swing())
	use.boxes = [[hinge, box]]
	use.radius = 1.8
	hinge.add_child(use)


func is_open() -> bool:
	return hinge.rotation.y > wide * 0.5


## Your hand on it: open if it is shut, shut if it is open. It stays as you leave it.
func swing() -> void:
	keeper_open = not is_open()
	_pushed = not keeper_open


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


func _keeper_near() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and p.global_position.distance_to(hinge.global_position) < REACH + 0.5


## Is `p` (world) on the inside of the doorway? `inside_test` says (shop.gd sets it from its door places); without one, never.
func inside(p: Vector3) -> bool:
	return inside_test.is_valid() and inside_test.call(p)


func _physics_process(dt: float) -> void:
	if _settled and not keeper_open and not _pushed and hinge.rotation.y == 0.0:   # shut: a look at who is coming twenty times a second will do
		_rest -= dt
		if _rest > 0.0:
			return
		_rest = 0.05
	var near := false
	for w in get_tree().get_nodes_in_group("walkers"):
		if w.is_in_group("player") and (manual or _pushed or not is_open()):   # yours to open; standing open, it never shuts on you
			continue
		if locked and not inside((w as Node3D).global_position):
			continue
		if (w as Node3D).global_position.distance_to(hinge.global_position) < REACH:
			near = true
			break
	_alone = 0.0 if near or not keeper_open or _keeper_near() else _alone + dt
	if _alone > AFTER:
		keeper_open = false
		if manual and GameState.n.get("doorOpen", false):
			get_tree().call_group("fire", "set_door", false)
	var was := hinge.rotation.y
	if locked and not manual:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		keeper_open = keeper_open and p != null and inside(p.global_position)
	hinge.rotation.y = move_toward(was, wide if near or keeper_open else 0.0, dt * 2.5)
	_pushed = _pushed and hinge.rotation.y > 0.0
	if _settled and was != hinge.rotation.y:   # its draught, and the thud as it shuts, stir what hangs close by
		var thud := is_zero_approx(hinge.rotation.y)
		Swing.knock(get_tree(), hinge.global_position + Vector3.UP * 1.8, hinge.global_basis.z * (0.9 if thud else 0.02), 3.5)
	if _settled:
		sound(hinge, was, hinge.rotation.y, kind)
		if bell and is_zero_approx(was) and hinge.rotation.y > 0.0:
			Sfx.play("shop_bell", hinge.global_position + Vector3.UP * 2.0)
	_settled = _settled or hinge.rotation.y == 0.0
