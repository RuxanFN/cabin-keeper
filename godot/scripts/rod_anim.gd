class_name RodAnim
extends RefCounted
## Moves the clay rod in the keeper's hands (Hands, `clay_rod.glb`, blender/build_clay_rod.py): turned about the grip, its shaft
## bending under a load and whipping after a quick move, its reel turning. Fishing says what it is doing in `Hands.rod_pose`:
##   rx, ry, rz (rad) and at (m): how the rod is turned about the grip, and where the hand has gone
##   rate: how quickly it gets there; load (0..1) and side (-1..1): the pull on its tip; wind (rad/s): the reel, winding in above 0
##   crank: the left hand is on the reel
## Empty, it is carried.

const STIFF := 260.0     ## the shaft's spring and its damping: about 2.5 swings a second, gone in one
const DAMP := 9.0
const WHIP := 0.9        ## how much of what the tip lags behind shows as a bend

var pivot: Node3D
var grip: Vector3        ## where the right fist is, in the pivot's space
var spin: Node3D
var knob: Node3D
var tip: Node3D
var hand: Node3D         ## the left arm, for the crank (Hands._crank_arm)
var joints: FpArm
var crank := 0.0         ## 0..1, how far the left hand has come up to it
var bend := 0.0
var side := 0.0
var _flex: Array[MeshInstance3D] = []
var _tip0: Vector3
var _to_bend: Vector3    ## how far the tip moves with either shape at 1
var _to_side: Vector3
var _rot := Vector3.ZERO
var _at := Vector3.ZERO
var _load := Vector2.ZERO
var _lag := Vector2.ZERO  ## the tip's own pitch and yaw, a sprung step behind the grip's
var _lag_v := Vector2.ZERO
var _wind := 0.0


func _init(rod: Node3D, on: Node3D, at: Vector3) -> void:
	pivot = on
	grip = at
	spin = rod.get_node("ReelSpin")
	knob = spin.get_node("ReelKnob")
	tip = rod.get_node("RodTip")
	_tip0 = tip.position
	_to_bend = (rod.get_node("RodTipBend") as Node3D).position - _tip0
	_to_side = (rod.get_node("RodTipSide") as Node3D).position - _tip0
	for n in ["RodBlank", "RodLine"]:
		_flex.append(rod.get_node(n))


## `turn`: how fast the keeper is turning (Hands._sway), so the tip trails behind.
func step(dt: float, t: float, pose: Dictionary, turn: float) -> void:
	var k := 1.0 - exp(-dt * float(pose.get("rate", 6.0)))
	_rot = _rot.lerp(Vector3(pose.get("rx", sin(t * 2.0) * 0.015), pose.get("ry", 0.0), pose.get("rz", 0.0)), k)
	_at = _at.lerp(pose.get("at", Vector3.ZERO), k)
	pivot.quaternion = Quaternion(Basis.from_euler(_rot))
	pivot.position = grip - pivot.quaternion * grip + _at
	var to := Vector2(_rot.x, _rot.y + turn * 3.0)
	var left := minf(dt, 0.1)
	while left > 0.0:   # small steps, or a slow frame would shake the spring apart
		var h := minf(left, 0.01)
		_lag_v += ((to - _lag) * STIFF - _lag_v * DAMP) * h
		_lag += _lag_v * h
		left -= h
	_load = _load.lerp(Vector2(pose.get("load", 0.0), pose.get("side", 0.0)), 1.0 - exp(-dt * 12.0))
	bend = clampf(_load.x + (to.x - _lag.x) * WHIP, -0.6, 1.0)
	side = clampf(_load.y + (to.y - _lag.y) * WHIP, -0.6, 0.6)
	for mi in _flex:
		mi.set_blend_shape_value(mi.find_blend_shape_by_name("Bend"), bend)
		mi.set_blend_shape_value(mi.find_blend_shape_by_name("Side"), side)
	tip.position = _tip0 + _to_bend * bend + _to_side * side
	_wind = lerpf(_wind, pose.get("wind", 0.0), 1.0 - exp(-dt * 10.0))
	spin.rotation.x = wrapf(spin.rotation.x + _wind * dt, -PI, PI)
	crank = move_toward(crank, 1.0 if pose.get("crank", false) else 0.0, dt * 4.5)
