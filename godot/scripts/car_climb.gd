class_name CarClimb
extends Node3D
## Getting into the keeper's car and out of it, through the keeper's own eyes, a child of drive_car. In: up to the door, the right mitten on its handle,
## it swings out, you duck in under the roof, the left mitten pulls the door shut by its inside handle, and the right one turns
## the key. Out: the key back, the left mitten opens the door, you step out, take the door by its edge and swing it shut.
## Everything is car space (metres; yaw and pitch in degrees, yaw + is left) on one clock `t`, so the hands are on what they move in every frame.
## Outside the keeper's arms are two of its own (`_outer`); in the seat they are the cockpit's (`CarCockpit._grip` asks `hold`).
## From the far side of the car, or where something stands in the way, the picture dips to black for a moment instead of going through things.

const BAR := Vector3(-0.045, 0.312, 0.95)      ## the outside handle's bar, in the door's space (car_fittings.py HandleBar)
const EDGE := Vector3(0.0, 0.29, 1.118)       ## the door's rear edge, where you take it to swing it shut
const LEVER := Vector3(0.212, 0.212, 0.36)      ## the inside handle's lever (car_cabin.py HandleLever)
const KEY := Vector3(-0.2, 1.0, -0.213)         ## the key's head in the dash (car_cabin.py KeyHead)
const OPEN := -1.05                             ## rad the door swings out
const STANCE := Vector3(-1.62, 0.0, 0.98)       ## where you stand to work the door: behind it, clear of its swing
const EYE := 1.62
const REACH := 0.45                             ## s the walk up to the handle takes, at least
const WALK := 2.6                               ## m/s from further off
const FAR := 2.6                                ## m: further than this it is a dip, not a walk
const DIP := 0.22                               ## s to black, and as long back
const IN_END := 3.95
const OUT_END := 3.05
const SEATED := 2.5                             ## s into getting in that you sit with the door shut

## Getting in, seconds from the hand on the handle less REACH. [s, eye]; the first and last are filled in.
const IN_AT := [[0.42, Vector3(-1.33, 1.44, 0.74)], [0.56, Vector3(-1.37, 1.45, 0.78)], [0.8, Vector3(-1.58, 1.53, 0.94)], [1.02, Vector3(-1.4, 1.54, 0.8)], [1.32, Vector3(-1.02, 1.42, 0.56)],
	[1.62, Vector3(-0.6, 1.385, 0.42)], [1.84, Vector3(-0.52, 1.4, 0.34)], [2.03, Vector3(-0.73, 1.35, 0.13)], [2.18, Vector3(-0.72, 1.35, 0.13)], [2.5, Vector3(-0.45, 1.42, 0.27)], [2.8, Vector3(-0.36, 1.48, 0.36)]]
const IN_LOOK := [[0.45, Vector3(-17, -44, 0)], [0.74, Vector3(-16, -34, 0)], [1.05, Vector3(-18, -40, 0)], [1.35, Vector3(-18, -30, 3)],
	[1.65, Vector3(-12, -10, 4)], [1.88, Vector3(-13, 36, 0)], [2.1, Vector3(-15, 48, -2)], [2.3, Vector3(-15, 44, 0)], [2.56, Vector3(-12, 22, 0)], [2.86, Vector3(-12, -13, 0)], [3.1, Vector3(-12, -13, 0)], [3.45, Vector3(0, 0, 0)]]
const OUT_AT := [[0.0, Vector3(-0.36, 1.48, 0.36)], [0.5, Vector3(-0.47, 1.42, 0.27)], [0.72, Vector3(-0.55, 1.4, 0.26)], [0.9, Vector3(-0.64, 1.385, 0.36)], [1.15, Vector3(-0.8, 1.385, 0.48)], [1.5, Vector3(-1.2, 1.44, 0.74)],
	[1.97, Vector3(-1.78, 1.43, 0.53)], [2.16, Vector3(-1.78, 1.44, 0.57)], [2.5, Vector3(-1.62, 1.6, 0.98)]]
const OUT_LOOK := [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(-11, -10, 0)], [0.34, Vector3(-11, 0, 0)], [0.66, Vector3(-15, 30, 0)], [0.9, Vector3(-16, 56, 0)], [1.25, Vector3(-17, 72, -4)], [1.6, Vector3(-18, 50, 0)],
	[1.95, Vector3(-16, 24, 0)], [2.2, Vector3(-16, 14, 0)], [2.55, Vector3(-18, -30, 0)], [2.72, Vector3(-15, -34, 0)], [3.05, Vector3(0, 0, 0)]]

var car: VehicleBody3D
var out := false
var t := 0.0
var p: Node3D                    ## who is getting in or out
var _shift := 0.0                ## s the walk up to the door takes more than REACH
var _wait := 0.0                 ## s of the dip still to go, before the clock starts
var _at := []
var _look := []
var _from: Transform3D           ## the eye at the start, in the world
var _view: Transform3D           ## and what is seen until a dip is dark
var _to := Vector3.ZERO          ## getting out: where the feet end, car space
var _skip := false               ## getting out where the door side is shut in: dip, and you stand somewhere free
var _outer: Array[Node3D] = []
var _dark: ColorRect
var _steps := 0


func _ready() -> void:
	car = get_parent()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed every frame
	var l := CanvasLayer.new()
	l.layer = 49
	_dark = Veil.new(Color(0.03, 0.03, 0.06, 0.0))
	l.add_child(_dark)
	add_child(l)


# ---------------------------------------------------------------- the start

func start_in(who: Node3D) -> void:
	_begin(who, false)
	var feet := car.to_local(who.global_position)
	var stand := _ground(STANCE)
	var away := Vector2(feet.x - STANCE.x, feet.z - STANCE.z).length()
	_shift = clampf(away / WALK - REACH, 0.0, 1.0)
	_skip = false
	if not _free(stand):   # a wall or a bank where you would stand: straight into the seat
		_dip()
		_shift = 0.0
		t = SEATED
	elif feet.x > -1.1 or away > FAR:   # the other side of the car
		_dip()
		_shift = 0.0
		_from = car.global_transform * Keyed.pose(Vector3(STANCE.x - 0.1, stand.y + EYE, STANCE.z + 0.15), Vector3(-15, -40, 0))
	var up := stand.y + EYE - 1.62   # the snow the feet stand on is not always level with the wheels
	_at = [[0.0, car.global_transform.affine_inverse() * _from.origin]]
	for k in IN_AT:
		var out_there := clampf((-(k[1] as Vector3).x - 0.6) / 0.6, 0.0, 1.0)
		_at.append([float(k[0]) + _shift, k[1] + Vector3(0, up * out_there, 0)])
	_look = [[0.0, _angles(_from.basis, -48.0)]]
	for k in IN_LOOK:
		_look.append([float(k[0]) + _shift, k[1]])


func start_out(who: Node3D) -> void:
	_begin(who, true)
	_shift = 0.0
	_skip = true
	for spot: Vector3 in [STANCE, Vector3(-1.62, 0, 0.75), Vector3(1.62, 0, 0.98), Vector3(-1.3, 0, 2.9), Vector3(1.3, 0, 2.9), Vector3(0, 0, 3.4)]:
		_to = _ground(spot)
		if _free(_to):
			_skip = spot != STANCE
			break
		_to = _ground(STANCE)   # nowhere is free: beside the door all the same, and Player._unstick sees to it
	_at = OUT_AT.duplicate()
	for i in [-1, -2, -3, -4]:
		_at[i] = [_at[i][0], _at[i][1] + Vector3(0, _to.y * (0.4 if i == -4 else 1.0), 0)]
	_at.append([OUT_END, _to + Vector3(0, EYE, 0)])
	_look = OUT_LOOK.duplicate()
	if _skip:
		_dip()
		t = OUT_END - 0.05
	_put_feet()


func _begin(who: Node3D, going_out: bool) -> void:
	p = who
	out = going_out
	t = 0.0
	_wait = 0.0
	_steps = 0
	_from = who.cam.global_transform
	_view = _from
	if _outer.is_empty() and "hands" in p and p.hands:
		for i in 2:
			for q in 2:   # the right one twice: round the handle's bar, and wider round the door's edge
				if i == 1 or q == 0:
					_outer.append(_arm(i == 0, CarCockpit.RIM_T if q == 0 else 0.022))
	for a in _outer:
		if a:
			a.visible = false
	car.cockpit.cam.make_current()


func _arm(left: bool, r: float) -> Node3D:
	var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": CarCockpit.ARM_K, "r": r}, left)
	if a:
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(a)
		FpArm.make(a)
	return a


func _dip() -> void:
	_wait = DIP * 2.0


# ---------------------------------------------------------------- the ground and what stands on it

## `spot` (car space) with its feet on the ground there.
func _ground(spot: Vector3) -> Vector3:
	var a := car.to_global(Vector3(spot.x, 1.3, spot.z))
	var q := PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 2.6)
	q.exclude = _not_these()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return car.to_local(hit.position) if hit else spot


func _free(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.2
	c.height = 1.2
	q.shape = c
	q.exclude = _not_these()
	q.transform = Transform3D(Basis(), car.to_global(feet) + Vector3.UP * 1.05)   # from the knees up: snow and steps don't count
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _not_these() -> Array[RID]:
	var r: Array[RID] = [car.get_rid()]
	if p is CollisionObject3D:
		r.append(p.get_rid())
	return r


## The keeper stands where the eye comes out, from the moment the car lets go of them.
func _put_feet() -> void:
	p.global_position = car.to_global(_to) + Vector3.UP * 0.02
	p.rotation = Vector3(0, car.global_rotation.y, 0)
	p.cam.rotation = Vector3.ZERO
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	PhysicsServer3D.body_set_state(p.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, p.global_transform)   # not where it rode, at the car's centre


# ---------------------------------------------------------------- every frame

## Moves everything on by `dt`; true once it is over. `head`: the driver's own view this frame.
func step(dt: float, head: Transform3D) -> bool:
	var was := t
	if _wait > 0.0:
		_wait = maxf(0.0, _wait - dt)
		_dark.color.a = 1.0 - absf(_wait - DIP) / DIP
		if _wait > DIP:   # still to black: the picture as it was
			car.cockpit.cam.global_transform = _view
			return false
	else:
		_dark.color.a = 0.0
	t += dt
	var xf := car.get_global_transform_interpolated()
	var eye := xf * Keyed.pose(Keyed.at(_at, t), Keyed.at(_look, t))
	if out:
		var home: Transform3D = p.cam.global_transform
		eye = head.interpolate_with(eye, smoothstep(0.0, 0.3, t)).interpolate_with(home, smoothstep(OUT_END - 0.35, OUT_END, t))
	else:
		eye = eye.interpolate_with(head, smoothstep(3.1, 3.5, t - _shift))
	car.cockpit.cam.global_transform = eye.orthonormalized()
	var fov := float(GameState.settings.get("fov", 68.0))
	car.cockpit.cam.fov = lerpf(CarCockpit.FOV, fov, smoothstep(0.9, 1.7, t)) if out else lerpf(fov, CarCockpit.FOV, smoothstep(1.0, 1.8, t - _shift))
	_door()
	if out:
		_out_beats(was)
	else:
		_in_beats(was - _shift, t - _shift)
	_outer_arms()
	return _wait <= 0.0 and t >= (OUT_END if out else IN_END + _shift)


## (pitch, yaw, roll) in car space of a world basis, the yaw the short way round to `near`.
func _angles(b: Basis, near: float) -> Vector3:
	return Keyed.angles(car.global_basis.orthonormalized().inverse() * b.orthonormalized(), near)


func _door() -> void:
	if car._door:
		car._door.rotation.y = door_at(t if out else t - _shift, out)


## How far the door is open: pulled or pushed off its latch, flung wide with a little give at its stop, and swung to, faster and faster until it slams.
static func door_at(s: float, going_out: bool) -> float:
	var a := 0.56 if going_out else 0.5
	var b := 1.2 if going_out else 1.1
	var c := 2.02 if going_out else 2.08
	var d := 2.62 if going_out else 2.5
	if s <= a or s >= d:
		return 0.0
	if s < c:
		var k := minf(1.0, (s - a) / (b - a))
		var give := 0.045 * exp(-(s - b) * 9.0) * sin((s - b) * 22.0) if s > b else 0.0
		return OPEN * (smoothstep(0.0, 1.0, k * 0.5 + 0.5 * k * k * (2.0 - k)) + give)
	return OPEN * (1.0 - pow((s - c) / (d - c), 2.0))


static func _passed(at: float, was: float, now: float) -> bool:
	return was < at and now >= at


func _in_beats(was: float, now: float) -> void:
	if _shift > 0.12 and was < 0.1:   # boots on the way to the door
		var n := int((t / (_shift + REACH)) * ceilf((_shift + REACH) / 0.4))
		if n > _steps:
			_steps = n
			Sfx.step(car.cockpit.cam.global_position + Vector3.DOWN * EYE, false, false, 0.99)
	if _passed(0.5, was, now):
		car._sound("door_open", -9.0)
	if _passed(1.25, was, now) and p.get("body"):
		p.body.visible = false
	if _passed(1.7, was, now):
		Sfx.play("seat_sink")
	if _passed(2.48, was, now):
		car._sound("door_close", -12.0)
		_thud = 1.0
	if _passed(2.6, was, now):
		car.seated()
	if _passed(2.95, was, now):
		if not car.trip.stalled:   # that recording starts her; a stall has its own (car_trip.gd)
			car._sound("ignition", -10.0, car._key)
		Sfx.play("key_ring", null, 0.31)
	if now >= IN_END and not car.trip.stalled:   # it catches (a stall waits for the crank)
		car._engine_on = maxf(car._engine_on, 0.01)


func _out_beats(was: float) -> void:
	if _passed(0.26, was, t):
		Sfx.play("key_ring", null, 0.25)
		car.engine_off()
	if _passed(0.56, was, t):
		car._sound("door_open", -9.0)
	if _passed(1.3, was, t) or _passed(OUT_END - 0.05, was, t):   # she sits beside you until you are out
		car.cat.on_get_out()
	for s in [1.5, 1.8]:
		if _passed(s, was, t):
			Sfx.step(car.to_global(_to))
	if _passed(2.6, was, t):
		car._sound("door_close", -12.0)
		_thud = 1.0


var _thud := 0.0


## A last small nudge to the seated view as the door slams, in metres.
func thud(dt: float) -> Vector3:
	_thud = move_toward(_thud, 0.0, dt * 5.0)
	return Vector3(0.008, -0.004, 0.0) * _thud * sin(_thud * 14.0)


# ---------------------------------------------------------------- the arms outside

func _outer_arms() -> void:
	if _outer.is_empty() or _outer.has(null):
		return
	for a in _outer:
		a.visible = false
	if _skip or (_wait > 0.0 and t <= 0.0):
		return
	var s := t if out else t - _shift
	var door: Transform3D = car.global_transform.affine_inverse() * car._door.global_transform
	if out:   # the door by its edge, the fingers round it, and let go of as it swings
		var k := smoothstep(1.72, 2.02, s) * (1.0 - smoothstep(2.28, 2.52, s))   # a shove
		var held := door_at(minf(s, 2.34), true)
		_take(_outer[2], Transform3D(Basis(Vector3.UP, held), door.origin) * EDGE, Vector3.UP, k)
	else:   # the outside handle's bar across the palm
		var k := smoothstep(0.12, 0.44, s) * (1.0 - smoothstep(0.62, 0.8, s))   # a pull, and the door swings on by itself
		var held := door_at(minf(s, 0.68), false)
		var d := Transform3D(Basis(Vector3.UP, held), door.origin)
		_take(_outer[1], d * BAR, Vector3.FORWARD, k)   # the back of the hand up, however the bar turns


## Outer arm `a` with its fist round what is at `at` (car space), the thumb toward `thumb`; `k`: 0 out of the picture, 1 on it.
func _take(a: Node3D, at: Vector3, thumb: Vector3, k: float) -> void:
	if k <= 0.001:
		return
	a.visible = true
	var eye: Transform3D = car.global_transform.affine_inverse() * car.cockpit.cam.global_transform
	var turn := Basis(Vector3.UP, eye.basis.get_euler().y)
	var side := -1.0 if a == _outer[0] else 1.0
	var sh := eye.origin + turn * Vector3(0.21 * side, -0.3, 0.06)
	var rest := eye.origin + eye.basis * Vector3(0.36 * side, -0.62, -0.28)
	var xf := car.global_transform
	FpArm.hold(a, xf * rest.lerp(at, k), xf.basis * thumb, xf * sh, CarCockpit.ARM_K, true)


# ---------------------------------------------------------------- the arms in the seat (CarCockpit._grip)

## Whether the seated body is to be seen yet: not while you are still outside its door.
func body_in() -> bool:
	return t < 0.8 if out else t - _shift > 1.45


## Getting in, and the door is not open yet.
func shut_out() -> bool:
	return not out and t - _shift < 0.95


## Whether arm `i` of the seated body is to be seen: not before it comes in under your eyes, nor once it is left behind.
func seen(i: int) -> bool:
	if out:
		return t < (1.2 if i == 0 else 1.0)
	return t - _shift > (1.72 if i == 0 else 1.95)


## How far back the seated body leans as you look round at the door: her long hair hangs on it and swung into view.
func lean_away() -> float:
	return 0.3 * smoothstep(12.0, 40.0, (Keyed.at(_look, t) as Vector3).y)


## The left arm is off to the open door, farther than the seated body's own sleeve goes: `left_arm` stands in for it.
func far_left() -> bool:
	return not _outer.is_empty() and _outer[0] != null and (t > 0.24 if out else t - _shift < 2.56)


## It is there to be used (the window's crank is as far, car_window.gd).
func ready_left() -> bool:
	return not _outer.is_empty() and _outer[0] != null


## ... with its mitten just where the cockpit's own is (global).
func left_arm(hand: Transform3D) -> void:
	var a := _outer[0]
	a.visible = not car._blend or hold(0).k > 0.0 and not _skip and seen(0)
	a.global_transform = hand
	var eye: Transform3D = car.global_transform.affine_inverse() * car.cockpit.cam.global_transform
	var sh := car.global_transform * (eye.origin + Basis(Vector3.UP, eye.basis.get_euler().y * 0.4) * Vector3(-0.2, -0.34, 0.04))
	(a.get_node(^"Joints") as FpArm).reach((a.global_transform * Vector3(0, 0, FpArm.WRIST) + sh) * 0.5, sh)   # straight back: the cockpit turned this hand for it, a hanging elbow folded its wrist


## How far the seated body is from its seat: it comes in and goes out under your eyes.
func slide() -> Vector3:
	var d: Vector3 = car.global_transform.affine_inverse() * car.cockpit.cam.global_position - car.cockpit.eye
	return Vector3(minf(d.x, 0.0), minf(d.y, 0.0) * 0.4, maxf(d.z, 0.0) * 0.5) if absf(d.x) > 0.1 else Vector3.ZERO


## Where arm `i` (0 left) is instead of on the wheel: {at, thumb, k: 0 at the wheel .. 1 there}, car space, or {} for the wheel.
func hold(i: int) -> Dictionary:
	var s := t if out else t - _shift
	var door: Transform3D = car.global_transform.affine_inverse() * car._door.global_transform
	var lap: Vector3 = car.cockpit.eye + slide() + Vector3(-0.2 if i == 0 else 0.2, -0.62, -0.12)
	if i == 0:
		var lever := {"at": door * LEVER, "thumb": door.basis * Vector3.FORWARD}
		if out:
			var let := smoothstep(0.78, 1.0, s)
			lever.at = (Transform3D(Basis(Vector3.UP, door_at(minf(s, 0.82), true)), door.origin) * LEVER).lerp(lap, let)
			lever.k = smoothstep(0.24, 0.52, s)
		else:
			lever.at = lap.lerp(lever.at, smoothstep(1.72, 2.06, s))
			lever.k = 1.0 - smoothstep(2.56, 2.92, s)
		return lever
	var twist := 0.0
	var key := 0.0
	if out:
		key = smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.38, 0.62, s))
		twist = 0.6 * (1.0 - smoothstep(0.2, 0.32, s))
	else:
		key = smoothstep(2.58, 2.88, s) * (1.0 - smoothstep(3.6, 3.92, s))
		twist = 0.6 * smoothstep(2.9, 3.02, s) - 0.2 * smoothstep(3.5, 3.6, s)
		if s < 2.45:   # it comes up to the wheel while you look at the door
			return {"at": lap, "thumb": Vector3.UP, "k": 1.0 - smoothstep(1.95, 2.4, s)}
	if out and s > 0.62:
		return {"at": lap, "thumb": Vector3.UP, "k": smoothstep(0.75, 1.1, s)}
	return {"at": KEY + Vector3(0.0, 0.0, 0.012), "thumb": Vector3(-0.35, 0.94, 0).rotated(Vector3.BACK, -twist), "k": key}


# ---------------------------------------------------------------- the end

func stop() -> void:
	for a in _outer:
		if a:
			a.visible = false
	_dark.color.a = 0.0
	_wait = 0.0
	if car._door:
		car._door.rotation.y = 0.0
	if out and is_instance_valid(p):
		_put_feet()
