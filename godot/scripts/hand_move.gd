class_name HandMove
extends Node3D
## One hand takes a thing from one place to another: it reaches out, closes on the thing, carries it over and lets go. The first night's and the
## shop's (shop_basket.gd, wake.gd): nothing pops into a hand or onto a shelf.
## It lives in the hands' own view space (hands.gd). A place is a Callable giving the thing's Transform3D there, asked every frame because you may be
## walking: `world()` for a spot in the world, drawn at arm's length and shrunk to match, so the swap from the real one is not seen; anything under
## the hands' camera gives its own global_transform.

const REACH := 0.8                          ## m from the eye the mitten gets to
const AWAY := Vector3(0.1, -0.66, -0.35)    ## where a spot you look away from is for the hand: below the picture, whichever way you turned
const EDGE := Vector2(1.2, 0.67)            ## how far to the side and up of straight ahead the picture goes, a metre off
const REST := Vector3(0.34, -0.62, -0.3)    ## the right hand, out of the picture
const SHOULDER := Vector3(0.55, -0.85, -0.12)   ## the arm comes up from below at the side, so it never hides what it holds

static var running := 0     ## moves on the way: nothing else is offered meanwhile

var hands: Hands
var model: Node3D
var arm: Node3D
var from: Callable
var to: Callable
var left := false
var out_t := 0.26       ## s to reach it, ...
var move_t := 0.5       ## ... to bring it over, ...
var back_t := 0.45      ## ... and to go away again
var arc := 0.06         ## m the way over bulges up
var round := Vector3.ZERO   ## m the way over swings out: right, up, toward you
var lift := 0.0         ## m it goes straight up before it goes over: out of a bag, not through its side
var over = null         ## where the arm comes from while it reaches in (null: SHOULDER): over the rim of a bag
var shoulder := SHOULDER   ## where its arm comes from, if that hides what it takes
var size := 0.0         ## how large the thing is drawn in your hand: farther off it is drawn smaller (`world`), and then so is the hand on it, or a small thing is lost behind a big fist (0: always full size)
var drop := 0.0         ## m it falls at the end, let go of
var in_hand := false    ## the hand is on it from the start: `out_t` is how long it is held first
var keep := false       ## the hand stays on it at the end: `put` gets how it was drawn last, for Hands.hand_over
var at := Vector3.ZERO  ## where on the thing the hand closes, in its own space, ...
var along := Vector3.RIGHT   ## ... and what runs across the palm there
var pose := "grip"
var r := 0.0155           ## m a fist's handle is thick there, to its middle
var tip = null           ## where in the hand's own space it holds: between finger and thumb (null: the palm)
var clear := false       ## what you hold already is lowered out of the way meanwhile
var steady = null        ## the way the forearm runs, all the way (null: to the shoulder): neither it nor the hand turns, whatever the thing does
var palm_up := false
var side := 0.0         ## m from `at` to its right as you see it: a flat palm there, always facing in toward you, whatever the thing does (Christian, 2027-01-01)
var back = null          ## the way the back of the hand faces, in the thing's space (null: up)
var was = null         ## how the arm was drawn while it still held the thing (Hands.hand_off): it eases on from there
var taken := Callable()    ## it is in the hand now
var put := Callable()      ## it is where it goes
var gone := Callable()     ## the hand is away again
var _across = null     ## `steady`: what ran across the palm at first
var _up = null         ## the way the back of the hand faced last: the hand never turns over on the way
var _t := 0.0
var _s := 0
var _had: Transform3D   ## where it was as the hand closed on it


static func go(h: Hands, m: Node3D, a: Callable, b: Callable, S := {}) -> HandMove:
	var o := HandMove.new()
	o.hands = h
	o.model = m
	o.from = a
	o.to = b
	for k in S:
		o.set(k, S[k])
	h._cam.get_parent().add_child(o)
	return o


## Every move on the way is broken off, its thing gone: nothing it would have done still happens. Whoever began it puts things right (Wake.let_go).
static func cancel() -> void:
	for o in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("hand_move"):
		o.set_process(false)
		o.visible = false
		o.queue_free()


## Where a spot in the world is in the hands' view. Look away from it, and the hand sinks out of the picture, and comes up again as you look back: it
## followed the spot over and behind your head, a whole arm across the picture, and came swinging round or cut off (Christian, 2027-01-02).
static func world(xf: Callable) -> Callable:
	return func() -> Transform3D:
		var cam := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
		var v: Transform3D = cam.get_global_transform_interpolated().affine_inverse() * (xf.call() as Transform3D)
		var k := minf(1.0, REACH / maxf(v.origin.length(), 0.01))
		var off := maxf(absf(v.origin.x) / EDGE.x, v.origin.y / EDGE.y) / maxf(-v.origin.z, 0.01)   # 1: at the picture's edge
		return Transform3D(v.basis.scaled(Vector3.ONE * k), (v.origin * k).lerp(AWAY, maxf(smoothstep(0.4, 0.95, off), smoothstep(-0.25, 0.0, v.origin.z))))


func _ready() -> void:
	running += 1
	add_to_group("hand_move")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	model.visible = false
	arm = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": pose, "r": r}, left)
	add_child(arm)
	_hand(from.call(), 1.0)   # which way up the hand comes is settled where it takes hold: settled down at its rest, it came up underhand (the paper bag)
	_process(0.0)
	if was != null:
		HandEase.into(hands, arm, was)


func _exit_tree() -> void:
	running -= 1


func _process(dt: float) -> void:
	_t += dt
	if clear and _s < 2:
		hands.stow = maxf(hands.stow, 1.0 if in_hand or _s == 1 else smoothstep(0.0, 1.0, _t / out_t))   # cooking.gd raises them again
	var x: Transform3D
	var k := 1.0   ## 0 the hand at rest .. 1 on the thing
	if _s == 0:
		x = from.call()
		k = 1.0 if in_hand else smoothstep(0.0, 1.0, _t / out_t)
		model.visible = in_hand
		if _t >= out_t:
			_s = 1
			_t = 0.0
			_had = x   # it is yours: from here it turns with you, not with the spot it lay on
			model.visible = true
			if taken.is_valid():
				taken.call()
	if _s == 1:
		var q := clampf(_t / move_t, 0.0, 1.0)
		var e := q * q * (3.0 - 2.0 * q)
		var a := _had
		var b: Transform3D = to.call()
		b.origin.y += drop
		var bulge := (Vector3.UP * arc + round) * sin(q * PI)
		if lift > 0.0:
			e = smoothstep(0.35, 1.0, q)
			bulge = Vector3.UP * lift * smoothstep(0.0, 0.4, q) * (1.0 - e)
		x = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), e)) * Basis.from_scale(a.basis.get_scale().lerp(b.basis.get_scale(), e)), a.origin.lerp(b.origin, e) + bulge)
		if q >= 1.0:
			_s = 3 if keep else 2
			_t = 0.0
			if keep:
				_hand(x, 1.0)
				model.global_transform = x
				hands.brought = model.global_transform
				put.call(arm.global_transform)
				queue_free()
				return
	if _s == 2:   # let go: it falls the last bit, and the hand is off
		x = to.call()
		k = 1.0 - smoothstep(0.0, 1.0, _t / back_t)
		var fall := minf(1.0, _t / sqrt(drop * 0.2)) if drop > 0.0 else 1.0
		var held := x.translated(Vector3.UP * drop)
		model.global_transform = x.translated(Vector3.UP * drop * (1.0 - fall * fall))
		if fall >= 1.0 and put.is_valid():
			model.visible = false
			var c := put
			put = Callable()
			c.call()
		x = held
	else:
		model.global_transform = x
	_hand(x, k)
	if _s == 2 and _t >= back_t:
		if gone.is_valid():
			gone.call()
		queue_free()


func _hand(x: Transform3D, k: float) -> void:
	var mirror := Vector3(-1, 1, 1) if left else Vector3.ONE
	var grip: Vector3 = x * at + Vector3.RIGHT * mirror * side * x.basis.get_scale().x
	var p := (REST * mirror).lerp(grip, k)
	var from_at := shoulder
	if over != null and _s < 2:
		p += Vector3(0.2, 0.16, 0.0) * sin(k * PI)   # round the bag's edge, not through its front
		from_at = (over as Vector3).lerp(shoulder, smoothstep(0.3, 0.9, _t / move_t) if _s == 1 else 1.0 - k)
	if _across == null or steady == null:
		_across = x.basis.orthonormalized() * along
	var d: Vector3 = from_at * mirror - p if steady == null else (steady as Vector3) * mirror
	if side > 0.0:
		_across = d.cross(Vector3.RIGHT)
		_up = Vector3.RIGHT * mirror
	hands._aim_arm(arm, p, d, _across, palm_up, Hands.ARM_SCALE * (x.basis.get_scale().x / size if size > 0.0 else 1.0), x.basis.orthonormalized() * (back as Vector3) if back != null else _up)
	_up = arm.basis.y
	if tip != null:
		arm.position = p - arm.basis * (tip as Vector3)
	hands.sleeve(arm)
