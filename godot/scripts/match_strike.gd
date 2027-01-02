class_name MatchStrike
extends Node3D
## Lighting the hearth by hand (wake.gd): the matchbox comes up in your left hand and a match in your right, a stroke along its side, it flares, and you
## reach it out to the log. The match is held between finger and thumb, the box with the fingers on top and the thumb under it. Lives in the hands' view space, like HandMove.

## The mittens for it (blender/keeper_arms.py, 'pinch' and 'clamp'), in their own space: where what they hold is, and which way the matchstick points.
const PINCH := Vector3(-0.015, -0.031, -0.0105)
const STICK := Vector3(-0.85, -0.35, -0.4)
const SWING := 0.45    ## s from the stroke to the lit match in front of you
const ARM := Vector3(0.22, -0.5, 0.84)        ## the way the right forearm runs, from below you, and ...
const BACK := Vector3(0.96, -0.26, 0.0)       ## ... the way the back of that hand faces, thumb up: the same from the box to the log (Christian, 2026-12-28). The match goes with the hand
const CLAMP := Vector3(-0.012, -0.0158, -0.009)

signal caught   ## the log has taken
signal done     ## both hands are away again

const AWAY := 0.3      ## s: what you were holding goes down first (three arms; Christian, 2027-01-01), and comes up again after
const UP := 0.5        ## s: both come up, ...
const DRAW := 0.75     ## ... the match is laid on, ...
const FLARE := 0.95    ## ... struck, ...
const LOOK := 1.45     ## ... burns in front of you, ...
const OUT := 2.15      ## ... is held to the wood, ...
const LIT := 2.85      ## ... which takes, ...
const END := 3.3       ## ... and away
const BOX_LOW := Vector3(-0.3, -0.62, -0.4)
const BOX_AT := Vector3(-0.085, -0.13, -0.42)
const M_LOW := Vector3(0.35, -0.62, -0.38)
const K := 0.85

var hands: Hands
var to: Callable      ## the log, as HandMove's places
var _t := 0.0
var _box: Node3D
var _match: Node3D
var _al: Node3D
var _ar: Node3D
var _fire: GPUParticles3D
var _glow: OmniLight3D
var _said := 0
var _holding := false


func _ready() -> void:
	HandMove.running += 1
	add_to_group("hand_move")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_box = Hands.clone_item("Wake_matchbox")
	_match = Hands.clone_item("Wake_match")
	add_child(_box)
	add_child(_match)
	_al = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "clamp"}, true)
	_ar = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "pinch"}, false)
	add_child(_al)
	add_child(_ar)
	_fire = Fx.flames(7, Vector2(0.004, 0.004), 0.075)
	_fire.emitting = false
	_fire.position = Vector3(0, 0.122, 0)
	_match.add_child(_fire)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.68, 0.34)
	_glow.omni_range = 1.2
	_glow.light_energy = 0.0
	_glow.position = Vector3(0, 0.2, 0.05)
	_match.add_child(_glow)
	_holding = hands.held_key_now() != "" or hands.held_key != ""
	_t = -AWAY if _holding else 0.0
	Sfx.play("matchbox", null, 0.6)
	_process(0.0)


func _exit_tree() -> void:
	HandMove.running -= 1


func _on(a: float, b: float) -> float:
	return smoothstep(a, b, _t)


func _process(dt: float) -> void:
	_t += dt
	if _holding:
		hands.stow = maxf(hands.stow, smoothstep(-AWAY, 0.0, _t) + dt * 5.0 if _t < 0.0 else 1.25)   # and what cooking.gd raises it again before the hands are drawn, a slow frame too
	var box := BOX_LOW.lerp(BOX_AT, _on(0.0, UP)).lerp(BOX_LOW, _on(LOOK - 0.25, LOOK + 0.25))
	_box.transform = Transform3D(Basis.from_euler(Vector3(0.55, 0.35, 0.0)).scaled(Vector3.ONE * K), box)
	# the match lies its head on the near side of the box, runs along it, and comes up burning
	var fore := ARM.normalized()
	var back := (BACK - fore * BACK.dot(fore)).normalized()
	var right := Basis(back.cross(fore), back, fore)
	var lean := Basis(Quaternion(Vector3.UP, (right * STICK).normalized()))
	var side := _box.transform * Vector3(-0.012, 0.015, 0.037)   # clear of the fingers on its other end
	var end := _box.transform * Vector3(0.066, 0.015, 0.037)
	var head := side.lerp(end, _on(DRAW, FLARE))
	var at := M_LOW.lerp(head - lean * Vector3(0, 0.122 * K, 0), _on(0.05, DRAW - 0.05))
	var show_ := Vector3(0.05, -0.12, -0.4)
	var tip := (to.call() as Transform3D).origin
	at = at.lerp(show_, _on(FLARE, FLARE + SWING))
	at = at.lerp(tip - lean * Vector3(0, 0.12 * K, 0), _on(LOOK, OUT))
	at = at.lerp(M_LOW, _on(LIT, END))
	_match.transform = Transform3D(lean.scaled(Vector3.ONE * K), at)
	if _said == 0 and _t >= DRAW:
		_said = 1
		Sfx.play("match_strike")
	if _said == 1 and _t >= FLARE - 0.06:
		_said = 2
		_fire.emitting = true
	if _said == 2 and _t >= LIT - 0.25:
		_said = 3
		caught.emit()
	if _said == 3 and _t >= LIT + 0.05:   # shaken out on the way back
		_said = 4
		_fire.emitting = false
	var burn := _on(FLARE - 0.06, FLARE + 0.05) * (1.0 - _on(LIT, LIT + 0.15))
	_glow.light_energy = burn * (0.5 + 0.2 * exp(-maxf(0.0, _t - FLARE) * 7.0) + 0.08 * sin(_t * 31.0))
	_fire.scale = Vector3.ONE * (1.0 + 0.9 * exp(-maxf(0.0, _t - FLARE) * 6.0))
	# the left hand has the box by its end, from below left: its fingers point along it, a little away from you
	var flat := _box.basis.orthonormalized() * Basis(Vector3.UP, -PI / 2.0 + 0.55)
	_put(_al, flat, _box.transform * Vector3(-0.058, 0.015, 0.0), CLAMP * Vector3(-1, 1, 1))
	# the right pinches the match near its foot
	var foot := _match.transform * Vector3(0, 0.02, 0)
	_put(_ar, right, foot, PINCH)
	hands.sleeve(_al)
	hands.sleeve(_ar)
	if _t >= END:
		done.emit()
		queue_free()


## The mitten turned `rot`, with `held` (its own space) at `at`.
static func _put(arm: Node3D, rot: Basis, at: Vector3, held: Vector3) -> void:
	var k := Hands.ARM_SCALE
	arm.basis = rot * Basis.from_scale(Vector3(-k if arm.basis.determinant() < 0.0 else k, k, k))
	arm.position = at - rot * held * k
