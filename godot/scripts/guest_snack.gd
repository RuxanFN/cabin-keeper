class_name GuestSnack
extends RefCounted
## How a guest has a mug and how a guest has a cookie (Christian, 2027-01-01): two animations of their own, sharing no move with each other or with the soup (Guest._eating).
## The mug: one hand, the fist round its handle, the palm toward the mug. They blow on it, take small sips with the mug tipped a little further each time, and bring it down to
## enjoy it in between; the last of it gone, it is set down.
## The cookie: one hand, held at its edge. A look at it, then bites: it goes to the lips, the jaw shuts on it, and as it does the next of its models is shown
## (Item_cookie_<kind>_b1 ... b4, build_clay_props.py), the same cookie with a piece out of it. It is never scaled. A tug, crumbs, the hand down while the cheeks and the jaw chew, a
## swallow; they turn it in their fingers for the next one. The last piece goes in whole, and they brush the crumbs off.
## Guest._snacking calls `step` every frame. Everything is worked out in the world, in metres, so that it fits any body: the arm's roll and lift for each place are searched for
## (`_fit`), one place a frame while the hand is on its way, and the thing is drawn where the hand really got to.

const SIPS := 4
const BITES := 5              ## the last one is the piece that is left
const SIZE := Guest.IN_LAP
const GRIP := 0.024           ## m the mitten takes of a cookie's edge
const TABLE := 0.80           ## m up from their feet: the top of the table, at its seat
const MAX_TURN := 0.62        ## rad a round cookie turns in the fingers, ...
const MAX_TURN_LONG := 1.05   ## ... and a gingerbread man

var g: Guest
var it: Node3D                ## its model, and everything on it
var mug := false
var step_ := ""
var t := 0.0                  ## s into the step
var long := 0.0               ## s it takes
var n := 0                    ## sips or bites had
var _plan := []               ## the steps to come: [name, seconds, where the thing is at its end]
var _was := "lap"             ## where it was at the start of this step, ...
var _to := "lap"              ## ... and where it is going
var _arm := {}                ## place -> Vector2(roll, lift) of reach_held
var _now := Vector2.ZERO      ## the arm's roll and lift, as they are: they follow the thing from frame to frame
var _goal := Vector2.ZERO     ## ... and where they are easing to
var _last := []               ## that arm's two joints, last frame
var _belly := []              ## where the two hands rest on a belly too big to have them on the thighs (the torso's space)
var _todo := []               ## places whose arm is still to be worked out
var _from := []               ## the arms as this began
var _in := 0.0                ## 0 .. 1: they have come from there
var _clock := 0.0
var _off := Vector3.ZERO      ## how far short of its place the hand stops
# the mug
var _handle := Vector3.ZERO
var _rim := Vector2.ZERO      ## its radius and height
var _yaw := 0.0               ## the handle, from straight out to the side toward the front
var _tip := 0.0
var _counted := false
var _top: Node3D
var _top_y := 0.0
# the cookie
var _kind := ""
var _bite := Vector3.ZERO     ## how deep this bite goes, in the cookie's own space
var _out := 0.0               ## and which way it lies, from -Z toward +X
var _turn := 0.0              ## how far it is turned in the fingers
var _turn_from := 0.0
var _held := 0.03             ## m from its middle to where they hold it, ...
var _held_from := 0.03        ## ... and before this turn
var _edges := {}              ## the last answer of _edge
var _lean := 0.0              ## a little different each time
var _chew := 0.0              ## s of chewing left
var _chewed := 0.0
var _rate := 1.8
var _cheek := 0.0
var _gaze := Vector2.ZERO
var _crumbs := []             ## [node, velocity, lies still]
var _gone := false            ## the last piece is in their mouth


func _init(guest: Guest, model: Node3D, is_mug: bool) -> void:
	g = guest
	it = model
	mug = is_mug
	g.snack = it
	g.eat = {"bite": 0, "curl": 0.15}
	g.hand_side = signf(g.person.to_local((g.arms[1] as Node3D).global_position).x)
	_rate = randf_range(1.6, 2.1)
	_find_belly()
	if mug:
		_measure_mug()
		_plan = [["take", 0.8, "lap"], ["lift", randf_range(0.8, 1.0), "low"], ["raise", 0.8, "blow"], ["blow", randf_range(1.2, 1.6), "blow"]]
		for i in SIPS:
			_plan.append_array([["raise", randf_range(0.65, 0.85) if i else 0.4, "lips"], ["sip", randf_range(1.1, 1.5), "lips"], ["lower", randf_range(0.8, 1.0), "low"],
				["enjoy", randf_range(1.5, 2.9) if i < SIPS - 1 else 1.1, "low"]])
		_plan.append_array([["lower", 0.9, "lap"], ["rest", 0.9, "lap"]])
		_todo = ["lips", "low"]
	else:
		_kind = String(it.get_child(0).name).get_slice("_", 2)
		_marks()
		_turn = _turn_for()
		_held = _edge(_turn)
		_plan = [["take", 0.8, "lap"], ["lift", 0.8, "look"], ["look", randf_range(0.8, 1.3), "look"]]
		for i in BITES:
			_plan.append_array([["raise", randf_range(0.55, 0.75), "near"], ["in", 0.22, "lips"], ["close", 0.1, "lips"], ["tug", 0.17, "near"], ["lower", randf_range(0.55, 0.7), "low"],
				["chew", randf_range(0.8, 1.5), "low"], ["swallow", 0.4, "low"]])
		_plan.append_array([["brush", 2.0, "low"], ["rest", 0.8, "low"]])
		_todo = ["look", "low", "lips"]
	_lean = randf_range(-0.1, 0.1)
	_fit("lap")
	_now = _arm["lap"]
	_goal = _now
	_from = g._arm_pose()
	_next()
	_draw(_at("lap"))


func _next() -> bool:
	if _plan.is_empty():
		return false
	var s: Array = _plan.pop_front()
	_was = _to
	step_ = s[0]
	long = s[1]
	_to = s[2]
	t = 0.0
	match step_:
		"blow":
			Sfx.play("cool_spoon", (g.head as Node3D).global_position, 0.88, 1.0, "Voice", 1.4)
		"sip":
			Sfx.play("eat_drink", (g.head as Node3D).global_position, 0.6)
		"tug":
			_bitten()
		"chew":   # the next bite's side comes round
			if not _gone:
				_marks()
				_turn_from = _turn
				_held_from = _held
				_lean = randf_range(-0.12, 0.12)
				_todo = ["lips"]
		"enjoy", "look":
			_gaze = Vector2(randf_range(-0.3, 0.3), 0.0)
	return true


## One frame. False when they are done.
func step(dt: float) -> bool:
	t += dt
	_clock += dt
	_in = minf(1.0, _in + dt / 0.8)
	while t >= long:
		var over := t - long
		if not _next():
			return false
		t = over
	g.eat = {"bite": n, "curl": _curl()}
	if mug:
		_mug_body(dt)
	else:
		_cookie_body(dt)
	if not _todo.is_empty():
		var key: String = _todo.pop_front()
		if key != _was and key != _to or not _arm.has(key):
			_fit(key)
		else:
			_todo.append(key)   # not while it is there
	_hold(dt)
	return true


## Put away all of it: done, or gone to sleep in the middle.
func drop() -> void:
	for c in _crumbs:
		if is_instance_valid(c[0]):
			c[0].queue_free()
	_crumbs.clear()
	g.cheek = 0.0
	(g.elbows[1] as Node3D).rotation = Vector3((g.elbows[1] as Node3D).rotation.x, 0, 0)   # no roll left in it
	if is_instance_valid(it):
		it.queue_free()
	if g.snack == it:
		g.snack = null


# ---------------------------------------------------------------- what the body does

func _e(k: float) -> float:
	return g._smoother01(k)


func _mug_body(dt: float) -> void:
	var k := t / long
	var tip := 0.0
	var o := 0.0
	var hx := 0.06
	var hz := 0.0
	var lean := 0.02
	match step_:
		"raise":
			hx = 0.04
			lean = 0.05
			o = 0.12 * _e(k) if _to == "lips" else 0.0
		"blow":
			hx = 0.10
			lean = 0.05
			o = 0.3 * _e(k / 0.2) * (1.0 - _e((k - 0.75) / 0.2))
		"sip":
			tip = (0.30 + 0.13 * n) * _e(k / 0.45) * (1.0 - _e((k - 0.62) / 0.38))
			hx = 0.02 - 0.35 * tip
			lean = 0.05 - 0.05 * tip
			o = 0.16
			if k > 0.5 and _top:   # it goes down in the mug as they swallow
				_top.position.y = move_toward(_top.position.y, _top_y - 0.036 * float(n + 1) / SIPS, dt * 0.05)
			if k > 0.92 and not _counted:
				_counted = true
				n += 1
				if _top and n == SIPS:
					_top.visible = false
		"lower":
			_counted = false
			hx = 0.05
		"enjoy":   # warm all through: the eyes shut a moment, the shoulders drop
			var w := _e(k / 0.25) * (1.0 - _e((k - 0.75) / 0.25))
			hx = -0.04 * w + 0.02
			hz = 0.07 * w * signf(_gaze.x)
			lean = -0.03 * w
			if k > 0.15 and k < 0.6:
				g.lid_want = 1.0
			if k < 0.3:   # the last of it goes down
				hx += 0.05 * sin(k / 0.3 * PI)
	_tip = tip
	_pose_head(dt, hx, _gaze.x * 0.6 if step_ == "enjoy" else 0.0, hz, lean)
	_mouth(o, 0.5 if step_ == "blow" else 0.85)


func _cookie_body(dt: float) -> void:
	var k := t / long
	var o := 0.0
	var hx := 0.03
	var hy := 0.0
	var hz := 0.0
	var lean := 0.02
	match step_:
		"take":
			hx = 0.16
		"lift", "look":
			hx = 0.20
			hy = 0.07 * g.hand_side * _e(t / 0.5)
			hz = 0.10 * sin(k * PI) if step_ == "look" else 0.0
		"raise":
			o = _e((k - 0.45) / 0.5)
			lean = 0.07 * _e(k)
			hx = 0.06 - 0.06 * _e(k)
		"in":
			o = 1.0
			lean = 0.09
			hx = 0.03
		"close":   # the jaw shuts on it
			o = 1.0 - _e(k * 1.2) * 0.96
			lean = 0.09
			hx = 0.05
		"tug":   # it breaks off: the head goes back a little as the hand pulls away
			hx = -0.07
			hz = 0.05 * signf(_lean)
		"chew", "swallow", "lower":
			hx = 0.05 if _gaze.y == 0.0 else 0.02
			hy = _gaze.x * (1.0 if step_ == "chew" else 0.0)
		"brush":
			hx = 0.24
			hy = 0.08 * g.hand_side
	_chew = maxf(0.0, _chew - dt)
	if _chew > 0.0:   # round and a little to the side, slower toward the end
		_chewed += dt * _rate * lerpf(0.75, 1.0, clampf(_chew / 0.8, 0.0, 1.0))
		var c := 0.5 - 0.5 * cos(_chewed * TAU)
		var fade := _e(_chew / 0.35) * _e(t / 0.1 if step_ == "tug" else 1.0)
		o = maxf(o, 0.20 * c * fade)
		_cheek = move_toward(_cheek, fade * (0.55 + 0.45 * (1.0 - c)), dt * 6.0)
		hx += 0.03 * c * fade
		hz += 0.025 * sin(_chewed * PI) * fade
	else:
		_cheek = move_toward(_cheek, 0.0, dt * 5.0)
	if step_ == "swallow":
		hx += 0.10 * sin(k * PI)
	g.cheek = _cheek
	if step_ == "chew":
		if not _gone:
			_turn = lerpf(_turn_from, _turn_for(), _e(t / minf(0.7, long)))
			_held = lerpf(_held_from, _edge(_turn_for()), _e(t / minf(0.7, long)))
	_pose_head(dt, hx, hy, hz, lean, 14.0 if step_ in ["in", "close", "tug"] else 7.0)
	_mouth(o)
	_fall(dt)


func _pose_head(dt: float, hx: float, hy: float, hz: float, lean: float, quick := 7.0) -> void:
	var k := 1.0 - exp(-dt * quick)
	if g.skin.bearded:   # a long beard tears from the coat as the head turns
		hy *= 0.4
		hz *= 0.4
	g.head.rotation = g.head.rotation.lerp(Vector3(hx, hy, hz), k)
	g.torso.rotation.x = lerpf(g.torso.rotation.x, lean, k)


func _mouth(o: float, wide := 0.85) -> void:
	if g.mouth:
		g.mouth.visible = o > 0.03
		g.mouth.scale = Vector3(wide + o * 0.3, 0.2 + o * 1.3, 0.4)


func _curl() -> float:
	if step_ == "take":
		return _e((t / long - 0.55) / 0.4) * (1.0 if mug else 0.85)
	if step_ in ["rest", "brush"] or _gone and step_ in ["lower", "chew", "swallow"]:
		return 0.15
	return 1.0 if mug else 0.85


# ---------------------------------------------------------------- the hand and what is in it

## Both arms and the thing, at this moment of this step.
func _hold(dt: float) -> void:
	var k := _e(t / long)
	match step_:
		"in", "close":
			k = smoothstep(0.0, 1.0, t / long)
		"tug":
			k = 1.0 - pow(1.0 - minf(1.0, t / long), 2.0)
	var x := _at(_was)
	if _was != _to:
		var b := _at(_to)
		x = Transform3D(Basis(x.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), x.origin.lerp(b.origin, k))
		if step_ in ["raise", "lower"] and _to != "lips" and _was != "lips" or mug and step_ in ["raise", "lower"]:   # not straight up the coat: a little out and round
			x.origin += _fwd() * 0.035 * sin(k * PI)
	elif step_ == "blow" or step_ in ["enjoy", "look", "chew"]:   # never quite still
		x.origin += _up() * 0.004 * sin(_clock * 1.7) + _side() * 0.003 * sin(_clock * 1.1)
	if step_ == "brush":   # strokes down the front of the coat, out over the knees
		var s := t / long * 2.0
		var u := fmod(s, 1.0)
		var w := smoothstep(0.0, 1.0, u / 0.6) if u < 0.6 else smoothstep(1.0, 0.0, (u - 0.6) / 0.4)   # down, and back up for the next
		var on := _e(t / 0.45) * (1.0 - _e((t - long + 0.45) / 0.45))
		var away := 1.0 - 0.5 * absf(cos(u * PI))
		var from := x * _grip()
		x.origin += from.lerp(_front(_up() * -0.02 * w + _side() * lerpf(-0.04, 0.10, w), 0.05 + 0.03 * away) + _up() * lerpf(0.06, -0.10, w), on) - from
	var sh := (g.arms[1] as Node3D).global_position   # short arms do not get down to the lap: it is held out to them
	var far := x * _grip() - sh
	x.origin += far.limit_length(_reach()) - far
	var a := _follow(x, dt)
	var grip := x * _grip()
	var out := 0.0   # 1: the hand is not on it
	if step_ == "take":
		out = 1.0 - _e(t / long)
	elif step_ == "rest":
		out = _e(t / long)
	g.reach_held(1, grip, _palm(), a.x, a.y)
	_off = (g.elbows[1] as Node3D).to_global(_palm()) - grip
	_last = [(g.arms[1] as Node3D).quaternion, (g.elbows[1] as Node3D).quaternion]
	if out > 0.0:
		var held := g._arm_pose()
		g.elbow_side = 0.45
		if step_ == "rest":
			(g.elbows[1] as Node3D).rotation = Vector3.ZERO
			g.reach_arm(1, _rest(1))
			g.elbow_side = 0.75
			g._ease_arms(held, out)
		else:
			g.elbow_side = 0.75
			g._ease_arms(_from, 1.0 - out)
	# the other hand rests on its thigh, or on the basket there
	var was := g._arm_pose()
	g.elbow_side = 0.45
	g.reach_arm(0, g.torso.to_global(g.face._want("basket", _clock)) if g.carry_at == "lap" else _rest(0))
	g.elbow_side = 0.75
	if _in < 1.0:
		var rest := [(g.arms[0] as Node3D).quaternion, (g.elbows[0] as Node3D).quaternion]
		(g.arms[0] as Node3D).quaternion = (_from[0] as Quaternion).slerp(rest[0], _e(_in))
		(g.elbows[0] as Node3D).quaternion = (_from[2] as Quaternion).slerp(rest[1], _e(_in))
	(g.arms[1] as Node3D).quaternion = was[1]
	(g.elbows[1] as Node3D).quaternion = was[3]
	if _gone:
		return
	# and the thing is where the hand got to, not where it was asked to
	x.origin += _off
	if g.seat == 3 and step_ == "take":   # it lies on the table until the fingers are round it
		x.origin -= _up() * maxf(0.0, (x.origin - g.global_position).dot(_up()) - TABLE) * (1.0 - _e((t / long - 0.55) / 0.45))
	_draw(x)
	if mug and step_ == "rest" and t > long * 0.55:   # cleared away
		for m in it.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).transparency = smoothstep(0.55, 0.95, t / long)


func _draw(x: Transform3D) -> void:
	it.global_transform = Transform3D(x.basis.scaled(Vector3.ONE * SIZE), x.origin)


func _up() -> Vector3:
	return g.global_basis.y.normalized()


func _fwd() -> Vector3:
	return g.global_basis.z.normalized()


## Toward the hand that holds it.
func _side() -> Vector3:
	return g.global_basis.x.normalized() * g.hand_side


func _lips() -> Vector3:
	return (g.head as Node3D).to_global(g.mouth_off) + _fwd() * g.mouth_guard


## Which way the mitten's fingers and its palm point, in its elbow's space; its thumb is at +Z.
func _fingers() -> Vector3:
	return Vector3(g.hand_offs[1].x, g.hand_offs[1].y, 0).normalized()


func _palm_dir() -> Vector3:
	var f := _fingers()
	return Vector3(f.y, -f.x, 0) * signf(g.hand_offs[1].x)


## What holds it, in its elbow's space: the middle of the closed fist for a mug's handle; for a cookie the crease between the thumb and the curled fingers.
func _palm() -> Vector3:
	var hr: float = g.skin.body.get("hand_r", 0.05)
	if mug:
		return g.hand_offs[1] + _palm_dir() * hr * 0.42 + _fingers() * hr * 0.15
	return g.hand_offs[1] + _palm_dir() * hr * 0.25 + _fingers() * hr * 0.2 + Vector3(0, 0, hr * 0.12)


## The chest at `at` (from the shoulders' middle), `gap` in front of whatever the coat, scarf or beard is there.
func _front(at: Vector3, gap: float) -> Vector3:
	var p := (g.torso as Node3D).to_global(Vector3(0, (g.arms[1] as Node3D).position.y - 0.22, 0)) + at
	var l := (g.torso as Node3D).to_local(p)
	var hr: float = g.skin.body.get("hand_r", 0.05)
	var z := -INF
	for dx in [-0.06, 0.0, 0.06]:
		for dy in [-0.06, 0.0, 0.06]:
			var q := Vector3(l.x + dx, l.y + dy, 0.0)
			z = maxf(z, g.skin.clear(q).z - hr * 0.75)
	return (g.torso as Node3D).to_global(Vector3(l.x, l.y, maxf(z, 0.06))) + _fwd() * gap


## The thing's place by name: its own origin and turn, in the world.
func _at(place: String) -> Transform3D:
	return _mug_at(place) if mug else _cookie_at(place)


func _grip() -> Vector3:
	return _handle * SIZE if mug else Vector3(-sin(_turn), 0.0, cos(_turn)) * _held * SIZE + Vector3(0, 0.0065 * SIZE, 0)


## How far from the shoulder the hand gets with the arm not quite straight.
func _reach() -> float:
	return g._hand_at(0.0, _palm(), (g.elbows[1] as Node3D).position).length() * g.scale.y * 0.93


## Where hand `i` is when it has nothing to do.
func _rest(i: int) -> Vector3:
	return g._on_thigh(i) if _belly.is_empty() else (g.torso as Node3D).to_global(_belly[i])


## A belly so big that the thighs are inside it: the hands stay where they lay on it as this began.
func _find_belly() -> void:
	var t_ := g.torso as Node3D
	var p := t_.to_local(g._on_thigh(1))
	if g.skin.clear(p).z - p.z > 0.1:
		for i in 2:
			_belly.append(t_.to_local((g.elbows[i] as Node3D).to_global(g.hand_offs[i])))


## At the table: as high as a hand under it needs.
func _over(p: Vector3) -> Vector3:
	if g.seat != 3:
		return p
	return p + _up() * maxf(0.0, TABLE + (0.0 if mug else float(g.skin.body.get("hand_r", 0.05)) * 1.1) - (p - g.global_position).dot(_up()))


## On the lap, beside the thigh the free hand is on; at the table, over its edge.
func _lap(half: float) -> Vector3:
	if g.seat == 3:
		return _over(_front(_side() * 0.05 - _up() * 0.3, 0.10 + (_rim.x * SIZE if mug else 0.0)))
	var hr: float = g.skin.body.get("hand_r", 0.05)
	if not _belly.is_empty():   # beside the hand there
		var b: Vector3 = _belly[1]
		b.x -= signf(b.x) * half
		return (g.torso as Node3D).to_global(Vector3(b.x, b.y, maxf(b.z, g.skin.clear(b).z - hr * 0.75 + half)))
	var th := g._on_thigh(1) - _up() * hr * 0.75
	var l := (g.torso as Node3D).to_local(th + _up() * 0.05)
	var belly := (g.torso as Node3D).to_global(Vector3(0, l.y, g.skin.clear(Vector3(0, l.y, 0)).z - hr * 0.75))
	var out := (belly - g.global_position).dot(_fwd()) + half + 0.01
	var mid := g.global_position + _up() * (th - g.global_position).dot(_up()) + _side() * 0.03
	return mid + _fwd() * maxf((th - g.global_position).dot(_fwd()), out)


# ---------------------------------------------------------------- the mug

func _measure_mug() -> void:
	var box := g._aabb(it)
	var body := it.find_child("MugBody", true, false) as MeshInstance3D
	_rim = Vector2(box.size.z * 0.5, box.end.y)
	if body:
		_rim = Vector2(body.get_aabb().size.z * 0.5, CocoaMug.TOP_Y + 0.014)   # the mallows stand over it
	_handle = Vector3((box.end.x if box.end.x > -box.position.x else box.position.x) * 0.92, _rim.y * 0.56, 0)
	_top = it.find_child("C*Top*", true, false)
	if _top:
		_top_y = _top.position.y


func _mug_at(place: String) -> Transform3D:
	var h := (_side() * cos(_yaw) + _fwd() * sin(_yaw)) * signf(_handle.x)   # its handle to the side of the hand
	var b := Basis(h, _up(), h.cross(_up()))
	match place:
		"lap":
			return Transform3D(b, _lap(_rim.x * SIZE))
		"low":
			return Transform3D(b, _front(_side() * 0.05 + _up() * -0.05, _rim.x * SIZE + 0.03) - _up() * _rim.y * SIZE * 0.5)
	var tip := Basis(g.global_basis.x.normalized(), -(_tip if place == "lips" else 0.0))   # toward the face
	b = tip * b
	var near := tip * (-_fwd()) * _rim.x * SIZE + b.y * _rim.y * SIZE
	return Transform3D(b, _lips() - _up() * 0.014 + _fwd() * (0.008 if place == "lips" else 0.075) - _up() * (0.0 if place == "lips" else 0.03) - near)


# ---------------------------------------------------------------- the cookie

## Where the next bite goes, from the model they hold.
func _marks() -> void:
	_edges = {}
	var bite := it.find_child("Bite*", true, false) as Node3D
	var out := it.find_child("Out*", true, false) as Node3D
	_bite = Hands._rel(bite, it).origin
	var d := Hands._rel(out, it).origin - _bite
	_out = atan2(d.x, -d.z)


## How far it is turned in the fingers for the next bite, so that the hand stays to its own side of the face.
func _turn_for() -> float:
	var most := MAX_TURN_LONG if _kind == "ginger" else MAX_TURN
	return clampf(_out - g.hand_side * 0.5, -most, most)


## How far out they hold it, with it turned like that: a little in from its edge there, which on a gingerbread man is an arm, a leg or the notch between.
func _edge(turn: float) -> float:
	var d := Vector2(-sin(turn), cos(turn))
	if not _edges.has(turn):
		var far := 0.0
		for m: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
			var x := Hands._rel(m, it)
			for i in m.mesh.get_surface_count():
				for v: Vector3 in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var q := x * v
					var p := Vector2(q.x, q.z)
					if p.dot(d) > far and absf(p.cross(d)) < 0.006:
						far = p.dot(d)
		_edges = {turn: maxf(0.006, far - GRIP)}
	return _edges[turn]


func _cookie_at(place: String) -> Transform3D:
	var to := 0.16 + g.hand_side * (_out - _turn)   # from straight in front of the lips toward the hand's side, where the hand is
	var down := 0.30 + _lean   # how far the hand is lower than the lips
	var face := 0.0            # its top toward their eyes
	match place:
		"lap":
			to = 1.1
			down = 0.0
		"look":
			to = 1.35
			down = 0.1
			face = 0.75
		"low":
			to = 1.0
			down = 0.2
			face = 0.15 + _lean
	var h := (_fwd() * cos(to) + _side() * sin(to)) * cos(down) - _up() * sin(down)
	var y := (_up() - h * _up().dot(h)).normalized().rotated(h, face * g.hand_side)
	var b := Basis(y.cross(h).normalized(), y, h) * Basis(Vector3.UP, _turn)
	match place:
		"lap":
			return Transform3D(b, _lap(0.06) + _up() * 0.15 * float(g.skin.body.get("hand_r", 0.05)))   # the fingers go in under it
		"look":
			return Transform3D(b, _over(_front(_side() * 0.03 + _up() * 0.08, 0.13)))
		"low":
			return Transform3D(b, _over(_front(_side() * 0.05 + _up() * -0.01, 0.10)))
	var o := (b * Vector3(sin(_out), 0, -cos(_out))).normalized()   # into the mouth
	return Transform3D(b, _lips() + o * (0.004 if place == "lips" else -0.065) - b * (_bite * SIZE))


## The jaw has shut: what is between the teeth is gone, and the cookie in the hand is the next one.
func _bitten() -> void:
	n += 1
	var at := _lips()
	Sfx.play("eat_soft", at, 0.7)
	_chew = randf_range(1.9, 2.6)
	_chewed = 0.0
	_gaze = Vector2(randf_range(-0.35, 0.35) if randf() < 0.6 else 0.0, 0.0)
	_crumb(at, randi_range(3, 5) if n < BITES else 2)
	if n >= BITES:
		_gone = true
		it.visible = false
		return
	var next := Hands.clone_item("Item_cookie_%s_b%d" % [_kind, n])
	var old := it.get_child(0)
	it.remove_child(old)
	old.queue_free()
	it.add_child(next)


func _crumb(at: Vector3, many: int) -> void:
	for i in many:
		var c := Hands.clone_item("Item_crumb_" + _kind)
		c.top_level = true
		g.add_child(c)
		var s := randf_range(0.7, 1.5)
		c.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * s), at + _fwd() * randf_range(0.01, 0.035) + _side() * randf_range(-0.025, 0.025) - _up() * 0.01)
		_crumbs.append([c, _fwd() * randf_range(0.05, 0.3) + _side() * randf_range(-0.15, 0.15) + _up() * randf_range(-0.1, 0.25), false])


## The crumbs fall, some lie on the lap, and the hand sweeps those off.
func _fall(dt: float) -> void:
	var lap := (_lap(0.0) - g.global_position).dot(_up())
	for c in _crumbs.duplicate():
		var o: Node3D = c[0]
		if c[2]:
			if step_ == "brush" and t > 0.3 + 0.9 * fposmod(o.global_position.x * 37.0, 1.0):
				c[2] = false
				c[1] = _fwd() * randf_range(0.7, 1.1) + _side() * randf_range(-0.1, 0.5) + _up() * 0.5
				c.append(true)   # not to lie there again
			continue
		c[1] += Vector3.DOWN * 7.0 * dt
		o.global_position += c[1] * dt
		o.rotate_object_local(Vector3.RIGHT, dt * 9.0)
		var h := (o.global_position - g.global_position).dot(_up())
		var z := (o.global_position - _lap(0.0)).dot(_fwd())
		if c.size() == 3 and h < lap + 0.004 and h > lap - 0.06 and z < 0.05:
			c[2] = true
			o.global_position += _up() * (lap + 0.002 - h)
		elif h < 0.0:
			o.queue_free()
			_crumbs.erase(c)


# ---------------------------------------------------------------- the arm

## The roll and lift of the arm that put the hand on it best there: the palm toward the thing, the thumb up a mug's handle or over a cookie's edge, the elbow out of the
## body and the mitten out of the face.
func _fit(place: String) -> void:
	var keep := g._arm_pose()
	var tip := _tip
	var turn := _turn
	var held := _held
	if not mug and place == "lips":
		_turn = _turn_for()
		_held = _edge(_turn)
	var best := INF
	var at := Vector2.ZERO
	if mug and place == "lips":   # the handle's own turn is settled here, where there is least room
		_tip = 0.45
		var yaw := 0.0
		for y: float in [0.0, 0.35, 0.7]:
			_yaw = y
			var r := _search(place)
			r[0] += y * 0.25
			if r[0] < best:
				best = r[0]
				at = r[1]
				yaw = y
		_yaw = yaw
	else:
		at = _search(place)[1]
	_tip = tip
	_turn = turn
	_held = held
	_arm[place] = at
	if not mug and place == "lips":
		_arm["near"] = at
	elif mug and place == "lips":
		_arm["blow"] = at
	for i in 4:
		(g.arms + g.elbows)[i].quaternion = keep[i]


## The arm with the thing on its way, from where it was a frame ago: blending the two ends' arms tipped the hand over in the middle.
func _follow(x: Transform3D, dt: float) -> Vector2:
	var to: Variant = _arm.get(_to)
	var s := Vector2(4.5, 3.0) * minf(dt, 0.033)
	for r in 2 if _was != _to or step_ == "brush" else 0:
		var mid := _goal
		var best := _cost(x, mid, to) + _snap(dt)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var p := mid + d * s
			p.y = clampf(p.y, -0.1, 1.3)
			var c := _cost(x, p, to) + _snap(dt)
			if c < best:
				best = c
				_goal = p
		s *= 0.4
	_now = _now.lerp(_goal, 1.0 - exp(-dt * 14.0))
	return _now


## How much faster than 6 rad/s the arm got here since the last frame: some ways there spin the shoulder round.
func _snap(dt: float) -> float:
	if _last.is_empty():
		return 0.0
	var most := maxf(_last[0].angle_to((g.arms[1] as Node3D).quaternion), _last[1].angle_to((g.elbows[1] as Node3D).quaternion))
	return maxf(0.0, most - 6.0 * dt) * 12.0


func _search(place: String) -> Array:
	var x := _at(place)
	var near: Variant = _arm.get(place, _arm.get("lips"))
	var best := INF
	var at := Vector2.ZERO
	for i in 9:
		for j in 4:
			var p := Vector2(-2.6 + 0.65 * i, 0.4 * j)
			var c := _cost(x, p, near)
			if c < best:
				best = c
				at = p
	var s := Vector2(0.33, 0.2)
	for r in 4:
		var mid := at
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var p := mid + d * s
			p.y = clampf(p.y, -0.1, 1.3)
			var c := _cost(x, p, near)
			if c < best:
				best = c
				at = p
		s *= 0.55
	return [best, at]


func _cost(x: Transform3D, p: Vector2, near: Variant) -> float:
	var grip := x * _grip()
	g.reach_held(1, grip, _palm(), p.x, p.y)
	var e: Node3D = g.elbows[1]
	var b := e.global_basis.orthonormalized()
	var c := e.to_global(_palm()).distance_to(grip) * 30.0
	if mug:
		c += 1.0 - (b * _palm_dir()).dot(x.basis.x * -signf(_handle.x)) + 1.0 - b.z.dot(x.basis.y)
	else:
		c += 1.0 - (b * _palm_dir()).dot((x.origin - grip).normalized()) + 0.9 * (1.0 - b.z.dot(x.basis.y))
	var hand := e.to_global(g.hand_offs[1])
	var h := (g.head as Node3D).to_local(hand)
	var hr: float = g.skin.body.get("hand_r", 0.05)
	if h.y > -0.06 and absf(h.x) < 0.17:   # in the cheek
		c += maxf(0.0, (g.mouth_off.z - h.x * h.x * 3.0) + hr * 0.5 - h.z) * 14.0
	var t_ := g.torso as Node3D
	c += g.skin.sink(t_.to_local(e.global_position), 0.05) * 8.0 + g.skin.sink(t_.to_local(e.global_position.lerp(hand, 0.5)), 0.05) * 24.0 + g.skin.sink(t_.to_local(hand), hr * 0.6) * 24.0
	c += maxf(0.0, (e.global_position - (g.arms[1] as Node3D).global_position).dot(_up()) + 0.04) * 6.0
	if near != null:
		c += absf(p.x - (near as Vector2).x) * 0.06
	return c
