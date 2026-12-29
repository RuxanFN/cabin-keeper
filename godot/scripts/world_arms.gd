class_name WorldArms
extends Node3D
## The keeper's arms at work on something in the world, not under the hands' own camera: over the pot (prep_game.gd, cooking.gd's ladle). A soft
## light of their own stands in for the hearth's, which burns wool white a hand's breadth from the flames.

var _hands: Hands


func _init(hands: Hands, light_at: Vector3) -> void:
	_hands = hands
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var glow := OmniLight3D.new()
	glow.light_cull_mask = Fire.SNOW_LAYER
	glow.light_color = Color(1.0, 0.72, 0.45)
	glow.light_energy = 0.55
	glow.omni_range = 2.2
	glow.position = light_at
	add_child(glow)


## An arm with its joints, waiting out of sight.
func arm(pose: String, left_side: bool, r := 0.0) -> Node3D:
	var a: Node3D = _hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": pose, "r": r}, left_side) if _hands else null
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


## The mitten at `at`, `across` running across its palm, the arm bending at the elbow back to a shoulder just out of view.
## `side`: which way the hand itself is turned from its forearm; `back`: where the back of the hand faces (null: up). All in world space.
func reach(a: Node3D, at: Vector3, across: Vector3, side := Vector3.ZERO, back = null) -> void:
	var cam := get_viewport().get_camera_3d()
	if a == null or cam == null:
		return
	var out := -1.0 if a.name.begins_with("armL") else 1.0
	var v := cam.global_transform
	var sh := v * Vector3(0.40 * out, -0.44, -0.42)
	var pole := v.basis * Vector3(0.7 * out, -0.7, 0.0)
	_hands._aim_arm(a, at, (FpArm.elbow_at(at, sh, pole, Hands.ARM_SCALE) - at).normalized() + side, across, false, Hands.ARM_SCALE, back)
	(a.get_meta("joints") as FpArm).reach(FpArm.elbow_at(a.global_transform * Vector3(0, 0, FpArm.WRIST), sh, pole, Hands.ARM_SCALE), sh, true)
	a.visible = true
