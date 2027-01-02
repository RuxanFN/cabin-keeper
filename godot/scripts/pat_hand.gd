class_name PatHand
extends Node3D
## Your free hand patting Biscuit or a kitten (cat.gd, kittens.gd): it comes over from the side, pats a few times just above the fur, and goes. Lives in
## the hands' view space, like HandMove. What the other hand holds stays there; only a thing in both is lowered out of the way meanwhile. car_cockpit.gd pats her on the passenger seat by the same beat.

const IN := 0.3        ## s to reach over, ...
const BEAT := 0.38     ## ... for each pat, ...
const OUT := 0.32      ## ... and away
const PATS := 3
const LIFT := 0.075    ## m the hand comes up between two pats
const TIP := 0.34      ## and the fingers with it, as from the wrist

static var one: PatHand

var hands: Hands
var on: Callable       ## the spot patted, as HandMove's places
var _arm: Node3D
var _t := 0.0
var _end := IN + BEAT * PATS
var _p: Vector3
var _side := Vector3.ONE   ## mirrored for the left hand
var _lower := false        ## both hands are full


## Pats at `where` (world space), or goes on patting for longer if it is at it already.
static func pat(who: Node3D, where: Callable) -> void:
	if who == null or who.get("hands") == null or HandMove.running > 0:
		return
	if is_instance_valid(one):
		one.on = where
		one._t = minf(one._t, one._end)   # already on its way out: back again
		one._end = one._t + BEAT * PATS - fposmod(one._t - IN, BEAT)
		return
	one = PatHand.new()
	one.hands = who.hands
	one.on = where
	who.hands._cam.get_parent().add_child(one)


## How far up the hand is `t` s into the patting, 0 on the fur to 1: up slowly, down quickly, and a moment's rest there.
static func up(t: float) -> float:
	var u := fposmod(t, BEAT) / BEAT
	return smoothstep(0.12, 0.62, u) * (1.0 - smoothstep(0.66, 0.97, u))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var right := _holds("armR")
	_lower = right and _holds("armL")
	var left := right and not _lower
	if left:
		_side.x = -1.0
	_p = HandMove.REST * _side
	_arm = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "flat"}, left)
	add_child(_arm)
	_process(0.0)


## Is that hand on what you hold?
func _holds(arm: String) -> bool:
	return hands.held != null and hands.held.find_children(arm + "*", "Node3D", true, false).any(func(a): return a.is_visible_in_tree())


func _exit_tree() -> void:
	hands.stow = 0.0


func _process(dt: float) -> void:
	_t += dt
	if _t >= _end + OUT or HandMove.running > 0 or GameState.ui_open:   # the hand is wanted elsewhere
		queue_free()
		return
	var at_her: Vector3 = (on.call() as Transform3D).origin
	if _t > IN and (at_her.y < -0.55 or at_her.z > -0.3 or absf(at_her.x) > 0.6):   # you look away or walk on: the hand does not trail after her
		_end = minf(_end, _t)
	var k := smoothstep(0.0, IN, _t) * (1.0 - smoothstep(_end, _end + OUT, _t))
	hands.stow = k if _lower else 0.0
	var h := up(_t - IN) if _t > IN and _t < _end else 0.0
	var spot := at_her + Vector3(0.06, 0.0, 0.0) * _side   # from her side of it, so her face shows
	_p = _p.lerp(spot, 1.0 - exp(-dt * 14.0)) if _t > IN else spot   # she moves under it, a little behind
	var at := (HandMove.REST * _side).lerp(_p + Vector3.UP * (h * LIFT + (1.0 - k) * 0.1), k)
	hands._aim_arm(_arm, at, HandMove.SHOULDER * _side - at + Vector3.DOWN * (h * TIP), Vector3.RIGHT, false, Hands.ARM_SCALE * 0.88, Vector3.UP)
	hands.sleeve(_arm)
