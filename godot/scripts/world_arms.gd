class_name WorldArms
extends Node3D
## The keeper's arms at work on something in the world, not under the hands' own camera: over the pot (prep_game.gd, cooking.gd's ladle). A soft
## light of their own stands in for the hearth's, which burns wool white a hand's breadth from the flames.

var size := Hands.ARM_SCALE   ## how large they are drawn
var shoulder := Hands.SHOULDER   ## your right one, from the eyes of the view they are seen in
var leans := false   ## you lean in: your shoulder comes after a hand that goes farther than your arm is long
var glow := OmniLight3D.new()
var _hands: Hands


func _init(hands: Hands, light_at: Vector3) -> void:
	_hands = hands
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	glow.light_cull_mask = Fire.SNOW_LAYER
	glow.light_color = Color(1.0, 0.72, 0.45)
	glow.light_energy = 0.55
	glow.omni_range = 2.2
	glow.position = light_at
	add_child(glow)


## An arm with its joints, waiting out of sight.
func arm(pose: String, left_side: bool, r := 0.0) -> Node3D:
	var a: Node3D = _hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": pose, "r": r, "scale": size}, left_side) if _hands else null
	if a:
		a.set_meta("joints", FpArm.make(a))
		a.visible = false
		add_child(a)
		soft(a)
	return a


## Lit by the glow, not by the hearth.
static func soft(host: Node3D) -> void:
	for m: MeshInstance3D in host.find_children("*", "MeshInstance3D", true, false):
		Fire.put_on(m, Fire.SNOW_LAYER)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The mitten at `at`, `across` running across its palm, the arm dead straight back to your shoulder.
## `side`: which way the wrist is bent, only at the cutting board; `back`: where the back of the hand faces (null: up). All in world space.
func reach(a: Node3D, at: Vector3, across: Vector3, side := Vector3.ZERO, back = null) -> void:
	var cam := get_viewport().get_camera_3d()
	if a == null or cam == null:
		return
	var sh := _shoulder(a)
	_hands._aim_arm(a, at, (sh - at).normalized() + side, across, false, size, back)
	if side == Vector3.ZERO:
		Hands.point(a, sh)
	straight(a)


## From the wrist on, one straight line to the shoulder (or to `to`), however the hand is held.
func straight(a: Node3D, to = null) -> void:
	var sh: Vector3 = to if to != null else _shoulder(a)
	var w := a.global_transform * Vector3(0, 0, FpArm.WRIST)
	if leans:
		sh = w + (sh - w).limit_length((FpArm.LONG - FpArm.WRIST) * size)
	(a.get_meta("joints") as FpArm).reach((w + sh) * 0.5, sh)
	a.visible = true


func _shoulder(a: Node3D) -> Vector3:
	return get_viewport().get_camera_3d().global_transform * (shoulder * Vector3(-1.0 if a.name.begins_with("armL") else 1.0, 1, 1))
