class_name CoinScoop
extends Node3D
## Loose change taken off a shelf (wake.gd, Christian 2027-01-01: "like the loose change you throw out the cashier"): your mitten comes down over the far
## side, palm down, draws the coins together toward you, lifts them in the cup of the hand with the palm turned in, and sinks away with them.
## Lives in the hands' view space, like HandMove.

signal taken  ## the hand is on them, ...
signal got    ## ... they are in your hand, ...
signal done   ## ... and it is away

const REACH := 0.45    ## s: down over them, ...
const DRAW := 1.0      ## ... drawn together, ...
const LIFT := 1.55     ## ... up where you see them, ...
const LOOK := 2.15     ## ... looked at, ...
const END := 2.75      ## ... and away
const SHOW := Vector3(0.10, -0.13, -0.44)
const SHOW_BACK := Vector3(0.8, 0.0, -0.45)   ## the way the back of the hand faces there: the palm in toward you
const GLINT := Vector3(-0.13, -0.17, -0.50)   ## a little warm light, where the coins in the palm mirror it to your eyes
const CUP := Vector3(0.0, -0.027, -0.012)      ## the first coins in the palm, in the hand's own space

var hands: Hands
var lie: Callable      ## the change on its shelf, as HandMove's places
var _t := 0.0
var _arm: Node3D
var _coins: Array[Node3D] = []
var _home: Array[Transform3D] = []
var _said := 0
var _glint: OmniLight3D


## `k` coins as they lie when somebody has emptied a pocket: no two in the same spot, the last few on top of the others.
static func change(k: int) -> Node3D:
	var o := Node3D.new()
	for i in k:
		var c := Hands.clone_item("Grocery_coin")
		var top := i >= k - 3
		var out := 0.022 * sqrt((i - k + 4) * 4.0 if top else i + 0.4)
		var a := i * 2.4
		c.position = Vector3(cos(a) * out * 1.2 + 0.004 * sin(i * 5.1), 0.0054 if top else 0.0, sin(a) * out * 0.85 + 0.004 * cos(i * 3.7))
		c.rotation.y = i * 2.1
		o.add_child(c)
	return o


func _init(h: Hands, where: Callable, pile: Node3D) -> void:
	hands = h
	lie = where
	for c: Node3D in pile.get_children():
		var m := c.duplicate() as Node3D
		m.visible = false
		_coins.append(m)
		_home.append(c.transform)
		add_child(m)


func _ready() -> void:
	HandMove.running += 1
	add_to_group("hand_move")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arm = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "cradle"}, false)
	add_child(_arm)
	_glint = OmniLight3D.new()
	_glint.position = GLINT
	_glint.light_color = Color(1.0, 0.82, 0.5)
	_glint.omni_range = 0.6
	_glint.light_specular = 3.0
	add_child(_glint)
	_process(0.0)


func _exit_tree() -> void:
	HandMove.running -= 1


func _process(dt: float) -> void:
	_t += dt
	hands.stow = maxf(hands.stow, smoothstep(0.0, REACH, _t))
	var shelf: Transform3D = lie.call()
	var s := shelf.basis.get_scale().x   # a far shelf is drawn nearer and smaller
	var up := shelf.basis.y.normalized()
	var toward := shelf.basis.z.normalized()
	var land := shelf.origin + up * 0.055 * s
	land += shelf.basis.x * 0.03   # from the right a little, so you see them slide in
	var far := land - toward * 0.05 * s
	var near := land + toward * 0.07 * s
	var at := HandMove.REST.lerp(far, smoothstep(0.0, REACH, _t)) + up * 0.05 * sin(PI * clampf(_t / REACH, 0.0, 1.0))
	at = at.lerp(near, smoothstep(REACH, DRAW, _t)).lerp(SHOW, smoothstep(DRAW, LIFT, _t))
	at = at.lerp(HandMove.REST + Vector3(0, -0.12, 0), smoothstep(LOOK, END, _t))
	_glint.light_energy = 0.09 * smoothstep(DRAW, LIFT, _t) * (1.0 - smoothstep(LOOK, END, _t))
	var fore := (Hands.SHOULDER - at).normalized()   # dead straight to the shoulder, all the way
	var back := up.slerp(SHOW_BACK.normalized(), smoothstep(DRAW, LIFT, _t))
	back = (back - fore * back.dot(fore)).normalized()
	var turn := Basis(back.cross(fore), back, fore)
	MatchStrike._put(_arm, turn, at, Vector3.ZERO)
	hands.sleeve(_arm)
	for i in _coins.size():   # each slides in as the hand comes past it, the far ones first
		var c := _coins[i]
		c.visible = _t >= REACH
		var late := clampf(_home[i].origin.z / 0.18 + 0.5, 0.0, 1.0) * 0.28
		var e := smoothstep(0.0, 1.0, clampf((_t - REACH - late) / 0.27, 0.0, 1.0))
		var a := i * TAU / 5.0 + 0.6 * floorf(i / 6.0)   # a heap in the palm, six to a layer (ring_up.gd _handful)
		var r := 0.0 if i % 6 == 0 else 0.021
		var slot := Transform3D(Basis.from_euler(Vector3(0.18 * sin(i * 1.7), i * 2.1, 0.18 * cos(i * 2.3))), CUP + Vector3(cos(a) * r, -0.0055 * floorf(i / 6.0), sin(a) * r))
		var in_hand := Transform3D(turn, at) * slot
		var lying := shelf * _home[i]
		c.transform = Transform3D(Basis(lying.basis.get_rotation_quaternion().slerp(in_hand.basis.get_rotation_quaternion(), e)).scaled(Vector3.ONE * lerpf(s, 1.0, smoothstep(DRAW, LIFT, _t))), lying.origin.lerp(in_hand.origin, e))
	if _said == 0 and _t >= REACH:
		_said = 1
		taken.emit()
		Sfx.play("coins", null, 0.6)
	if _said == 1 and _t >= LIFT - 0.1:
		_said = 2
		got.emit()
	if _t >= END:
		done.emit()
		queue_free()
