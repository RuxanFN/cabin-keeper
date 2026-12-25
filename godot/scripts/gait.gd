class_name Gait
extends RefCounted
## How a person walks (2.0), the keeper too (KeeperBody.update). A foot that is down stays where it landed in the
## world while the body moves over it, so nothing slides whatever the speed, the turn or the sidestep; it rolls from the
## heel, over the flat sole, off the ball of the foot. The knee and ankle follow from the hip and the foot (two-bone IK),
## and the hips ride just low enough that both feet reach. `STYLES` gives everyone their own walk.
##
## Guest.gait -> `walk` (the cycle, the hips, arms, torso and head) as the body moves; `plant` (the feet, the legs) at the
## end of the frame, once whoever walks it has settled where the body is (TownLife.steer, the ground under it).

## What a style changes, as a factor of the plain walk (1) unless it says otherwise.
## step: stride length (a longer one is a slower one). lift: how high a foot swings. bob: the rise and fall. sway: side to
## side, weight over the standing foot. twist: shoulders against the hips. arm: arm swing. elbow: how bent the arms are
## carried, radians. lean: forward, radians (a hair: more reads as tipping over; Christian, 2026-12-24). nod: the head's own movement. out: toes turned out, radians. wide: feet apart, m.
## crouch: soft knees. roll: how far the foot rolls from heel to toe.
const PLAIN := {"step": 1.0, "lift": 1.0, "bob": 1.0, "sway": 1.0, "twist": 1.0, "arm": 1.0, "elbow": 0.22, "lean": 0.01,
	"nod": 1.0, "out": 0.1, "wide": 0.0, "crouch": 1.0, "roll": 1.0}
const STYLES := {
	"stroll": {},
	"amble": {"step": 1.08, "sway": 1.25, "twist": 0.85, "arm": 0.8, "lean": 0.0, "out": 0.16, "bob": 0.9},                 ## easy, in no hurry
	"bustle": {"step": 0.86, "lift": 0.9, "sway": 1.15, "arm": 0.75, "elbow": 0.6, "lean": 0.015, "nod": 1.2},                ## quick little steps, arms up
	"skip": {"step": 0.88, "lift": 1.45, "bob": 1.6, "arm": 1.3, "elbow": 0.35, "nod": 1.4, "lean": 0.01, "out": 0.05},      ## a child's bounce
	"stride": {"step": 1.14, "lift": 1.1, "arm": 1.2, "twist": 1.15, "lean": 0.015, "sway": 0.8},                             ## long and brisk
	"march": {"step": 1.0, "lift": 1.6, "bob": 0.8, "sway": 0.4, "twist": 0.5, "arm": 1.35, "elbow": 0.1, "lean": -0.01, "nod": 0.4, "out": 0.03, "roll": 0.7},   ## a toy soldier
	"trudge": {"step": 0.95, "lift": 0.85, "sway": 1.35, "twist": 0.8, "arm": 0.65, "lean": 0.035, "crouch": 1.5, "nod": 1.3, "wide": 0.012},   ## a load on the back
	"shuffle": {"step": 0.78, "lift": 0.62, "bob": 0.6, "sway": 1.2, "arm": 0.5, "elbow": 0.45, "lean": 0.035, "crouch": 1.5, "roll": 0.65, "out": 0.17},   ## old knees
	"glide": {"step": 0.9, "lift": 0.75, "bob": 0.45, "sway": 0.6, "twist": 0.6, "arm": 0.5, "elbow": 0.3, "lean": -0.02, "nod": 0.5, "out": 0.06},   ## upright and smooth
	"waddle": {"step": 0.84, "lift": 0.95, "bob": 0.9, "sway": 1.9, "twist": 1.25, "arm": 0.7, "elbow": 0.3, "lean": 0.0, "wide": 0.02, "out": 0.24},   ## round and jolly
	"lumber": {"step": 1.15, "lift": 1.1, "bob": 1.2, "sway": 1.6, "twist": 1.3, "arm": 1.15, "elbow": 0.3, "lean": 0.025, "crouch": 1.6, "wide": 0.02, "nod": 1.2},   ## big and heavy
	"prance": {"step": 0.9, "lift": 1.3, "bob": 1.3, "arm": 1.2, "nod": 1.3, "lean": 0.0, "roll": 0.45},                  ## on icicle toes, which can't roll far
	"spring": {"step": 0.96, "lift": 1.3, "bob": 1.35, "arm": 1.15, "nod": 1.2, "lean": 0.01},                               ## light on their feet
}
## Whose walk is whose: by the guest's key, else the Tripo model or costume (made-up guests), else one off `CROWD`.
const WHO := {
	"keeper": "stroll",
	"hollis": "trudge", "wren": "stride", "opal": "shuffle", "teodor": "amble", "pip": "skip", "barty": "waddle", "linnea": "glide", "mags": "bustle",
	"girl": "skip", "antlers": "spring", "elf": "spring", "jackfrost": "prance", "santa": "waddle", "chef": "waddle", "farmer": "stride",
	"toymaker": "amble", "wizard": "shuffle", "queen": "glide", "knight": "march", "nutcracker": "march", "hiker": "trudge",
	"fisherman": "trudge", "mailman": "bustle", "musician": "amble", "doctor": "stride", "detective": "stroll", "hockey": "lumber",
	"librarian": "glide", "countrygirl": "spring", "skier": "stride", "ranger": "stride", "gentleman": "shuffle", "lumberjack": "lumber",
	"traveler": "amble", "hardhat": "trudge", "yeti": "lumber",
	"mara": "bustle", "elias": "trudge", "hazel": "shuffle", "otto": "waddle", "bram": "lumber",
	"bakery_clerk": "bustle", "grocery_clerk": "amble", "cafe_clerk": "spring", "diner_clerk": "bustle", "records_clerk": "amble",
	"post_clerk": "glide", "hardware_clerk": "lumber", "clothing_clerk": "bustle", "music_clerk": "amble", "gas_clerk": "stroll", "garage_clerk": "stride",
}
const CROWD := ["stroll", "amble", "bustle", "stride", "spring", "glide", "trudge", "waddle"]

const DOWN := 0.61          ## the share of a stride each foot is on the ground
const AHEAD := 0.3          ## and where it lands: this share of a stride ahead of its hip, half of DOWN, or the body rides ahead of its feet and looks to be falling
const LEAD := 0.56          ## where in the stride the arms, shoulders and hips stand against the feet
const UP := -0.3            ## the foot's tilt as it lands, toes up, and as it leaves, heel up
const OFF := 0.5
const CLOSE_S := 0.36       ## s, the step that brings a foot back under the hips, stopped or turning on the spot
const JUMP := 3.3             ## m/s, how fast a jump leaves the ground (Player)
const TUCK := 0.17           ## m the feet are drawn up at the top of one
const BALL := 0.9           ## where a boot rolls off the ground, as a share of the way from the ankle to its tip (it doesn't bend)

var body: Node3D            ## what moves over the ground, facing +Z
var g                       ## the rig: anything with torso, head, legs, knees, arms, elbows, hip_y, thigh, shin
var feet: Array             ## the ankles (Foot.fit)
var heel := -0.08           ## the sole's ends, m ahead of the ankle, and the ankle's height
var toe := 0.14
var ankle := 0.1
var sole: Dictionary        ## its outline on the ground, for the prints (TripoSkin)
var st := {}
var ph := 0.0               ## strides walked: the left foot lands on the whole ones, the right on the halves
var v := 0.0                ## m/s in the body's own size
var k := 0.0                ## 0 standing .. 1 walking
var bag := 0.0
var hips := Vector3.ZERO    ## how far the hips are from where they stand at rest
var twist := 0.0            ## the shoulders' turn, for whoever turns the head after us
var lean := 0.0             ## an extra lean into the wind (TownIdle)
var fresh := false          ## walked since the feet were last set
var in_physics := false
var down := DOWN            ## less for the keeper, who walks and runs faster than anyone in town
var ahead := AHEAD
var squat := 0.0            ## m the hips are lowered, crouching
var quiet := false          ## no prints or footsteps of its own: the keeper has KeeperPrints and the player's
var _hip0 := []             ## the hip joints at rest
var _at := []               ## each foot's flat spot under the ankle, world
var _yaw := []              ## and which way it points
var _from := []             ## where a foot in the air left the ground
var _yaw0 := []
var _sw := [-1.0, -1.0]     ## how far through its swing each foot is; below 0 it is down
var _w0 := [0.0, 0.0]       ## where in its swing it was lifted, and its tilt then
var _t0 := [0.0, 0.0]
var _go := false            ## going somewhere, not coming to rest
var _tilt := [0.0, 0.0]
var _lift := [0.0, 0.0]
var _dt := 0.0              ## time walked since the feet were last set
var _was = null             ## the body's place then
var _vel := Vector3.ZERO
var _amp := [0.0, 0.0]
var _to := []               ## where a foot in the air is heading
var ground := Callable()     ## (x, z) -> the ground's height, for uneven snow; without it the ground is a plane through the body
var air := -1.0              ## s since the feet left the ground in a jump or a fall; below 0 on it
var _fore := 0               ## the foot that goes first in a running jump
var _hang_at := []           ## where each foot is in the air, in the body's own space
var _slope := 0.0           ## the ground's rise along the way they go


func _init(owner: Node3D, rig, foot: Dictionary, key: String, look: Dictionary) -> void:
	body = owner
	g = rig
	feet = foot.nodes
	heel = foot.heel
	toe = foot.toe
	ankle = foot.ankle
	sole = foot.get("sole", NpcPrints.SOLE)
	for l: Node3D in g.legs:
		_hip0.append(l.position)
	st = style(key, look)


## Someone's walk: their style, with a touch of their own on top, always the same for the same person.
static func style(key: String, look: Dictionary) -> Dictionary:
	var k: String = look.get("tripo", look.get("costume", ""))
	var h := RandomNumberGenerator.new()
	h.seed = hash(key + str(look.get("coat", 0)) + str(look.get("hair", 0)) + k)
	var name: String = WHO.get(key, WHO.get(k, CROWD[h.randi() % CROWD.size()]))
	var out := PLAIN.duplicate()
	out.merge(STYLES[name], true)
	for p in ["step", "lift", "bob", "sway", "twist", "arm", "nod"]:
		out[p] *= h.randf_range(0.93, 1.07)
	return out


## Forget where the feet were: the next walk starts from standing here.
func reset() -> void:
	air = -1.0
	_at.clear()
	_sw = [-1.0, -1.0]
	_was = null
	_vel = Vector3.ZERO
	v = 0.0
	k = 0.0
	hips = Vector3.ZERO
	fresh = false


func leg() -> float:
	return g.thigh + g.shin


## The step (heel to the other heel) at speed `s`: longer as they go faster, but never as much longer as faster.
func step_len(s: float) -> float:
	return 0.7 * leg() * st.step * pow(clampf(s, 0.02, 3.0) / 0.9, 0.5)


## One frame of walking at `vel` m/s. `upper` false: only the legs come to rest, whoever calls it poses the rest.
func walk(dt: float, vel: float, upper := true) -> void:
	var sc: float = maxf(0.01, body.scale.z)
	v = lerpf(v, vel / sc, 1.0 - exp(-dt * 10.0))
	var go := vel > 0.03
	_go = go
	if go and k < 0.02:   # setting off: straight into a step, the foot that has further to go first
		ph = down if _far(0) >= _far(1) else down + 0.5
	k = move_toward(k, 1.0 if go else 0.0, dt * (4.0 if go else 3.2))
	var s := step_len(v)
	if go:
		ph += dt * v / (2.0 * s)
	_dt += dt
	fresh = true
	in_physics = Engine.is_in_physics_frame()
	var big := k * clampf(s / (0.7 * leg()), 0.0, 1.15)   # small steps, small everything
	# the hips: lowest as a foot lands, highest over it, across toward the foot that stands
	var tilt := _ankle(Vector3.ZERO, Basis.IDENTITY, UP * st.roll * big)   # the ankle of a foot landing on its heel
	var full: float = leg() - ankle
	var reach: float = s * 2.0 * ahead * k + tilt.z
	var low: float = minf(tilt.y + sqrt(maxf(0.01, full * full - reach * reach)) - g.hip_y, 0.0) - 0.022 * st.bob * big
	hips.y = lerpf(low, minf(low + 0.026 * st.bob * big, -0.002 * k), 0.5 + 0.5 * cos(TAU * 2.0 * (ph - 0.28))) - 0.004 * st.crouch * big - squat
	var side := sin(TAU * (ph - 0.06))   # +1 over the left foot, -1 over the right
	var left := signf(_hip0[0].x) if _hip0[0].x != 0.0 else 1.0
	hips.x = left * side * 0.017 * st.sway * big
	hips.z = 0.006 * sin(TAU * 2.0 * (ph - 0.1)) * big
	if not upper:
		twist = lerpf(twist, 0.0, 1.0 - exp(-dt * 8.0))
		g.torso.rotation.y = twist
		_hang()
		return
	var fore := cos(TAU * (ph - LEAD + 0.5))   # +1 as the left foot reaches ahead
	twist = left * fore * 0.12 * st.twist * big
	var e := 1.0 - exp(-dt * 14.0)
	var tr: Vector3 = g.torso.rotation
	var want := Vector3((st.lean + 0.012 * cos(TAU * 2.0 * (ph - 0.12))) * k + lean, twist, -left * side * 0.03 * st.sway * big)
	g.torso.rotation = tr.lerp(want, e)
	_hang()
	# the head keeps looking where they are going: it gives back most of the shoulders' turn, a beat late, and nods a little
	var late := cos(TAU * (ph - LEAD + 0.5 - 0.05))
	var h: Vector3 = g.head.rotation
	g.head.rotation = Vector3(lerpf(h.x, (0.022 * sin(TAU * 2.0 * (ph - 0.13)) * st.nod * big) - st.lean * 0.6 * k, e),
		lerpf(h.y, -left * late * 0.1 * st.twist * big, e), lerpf(h.z, left * sin(TAU * (ph - 0.12)) * 0.026 * st.nod * big, e))
	_arms(dt, big)


## The torso stands on the hips however it leans: turned about them, not about the feet.
func _hang() -> void:
	var c := Vector3(0, g.hip_y, 0)
	g.torso.position = c + hips - (g.torso as Node3D).basis.orthonormalized() * c


## Each arm swings against its own leg, further forward than back, the elbow giving a beat after the shoulder.
func _arms(dt: float, big: float) -> void:
	bag = move_toward(bag, 1.0 if g.carrying else 0.0, dt * 3.0)
	var rest: float = g.arm_hang
	var e := 1.0 - exp(-dt * 16.0)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var held := bag if i == 0 else 0.0
		var a := cos(TAU * (ph - LEAD + 0.5 * i))         # +1 forward
		var b := cos(TAU * (ph - LEAD + 0.5 * i - 0.07))  # the forearm drags behind
		var amp: float = 0.4 * st.arm * big * lerpf(1.0, 0.25, held)
		var arm: Node3D = g.arms[i]
		var el: Node3D = g.elbows[i]
		var to := Vector3(-amp * (a + 0.16) + 0.1 * st.elbow * k * (1.0 - held), -sd * maxf(0.0, a) * amp * 0.25, sd * (rest + 0.025 * big + 0.1 * held))
		arm.rotation = arm.rotation.lerp(to, e)
		var bend: float = lerpf(0.15, st.elbow, k) + (0.26 * maxf(0.0, b) + 0.06) * st.arm * big
		el.rotation = el.rotation.lerp(Vector3(-lerpf(bend, 0.1, held), 0, 0), e)


# ---------------------------------------------------------------- jumping

## One frame in the air, rising at `vy` m/s; `fast` 0 a jump on the spot .. 1 a running one. The toes leave the ground last,
## the knees come up over the top, one foot ahead of the other at a run, and the legs reach down again to land. Called in place
## of `walk` and `plant`; `land` hands the feet back to them.
func fly(dt: float, vy: float, fast: float) -> void:
	var X := body.global_transform
	if _at.is_empty():
		plant()
	if air < 0.0:
		air = 0.0
		_fore = 0 if _sw[0] > _sw[1] else 1   # the foot already swinging forward goes first
		var inv := X.affine_inverse()
		_hang_at = [0, 1].map(func(i): return inv * (_at[i] as Vector3) + Vector3(0, _lift[i], 0))
	air += dt
	var p := clampf(vy / JUMP, -1.0, 1.0)   # 1 leaving the ground, 0 at the top, -1 coming down on it
	var high := smoothstep(1.0, 0.3, p) * smoothstep(-1.0, -0.15, p)
	var e := 1.0 - exp(-dt * 13.0)
	k = move_toward(k, 0.0, dt * 2.0)
	hips = hips.lerp(Vector3(0, 0, 0.02 * fast), e)
	twist = lerpf(twist, 0.0, e)
	g.torso.rotation = (g.torso.rotation as Vector3).lerp(Vector3(0.05 + 0.1 * high + 0.06 * fast, twist, 0), e)
	_hang()
	g.head.rotation = (g.head.rotation as Vector3).lerp(Vector3(-0.08 * high, 0, 0), e)
	var face := atan2(X.basis.z.x, X.basis.z.z)
	for i in 2:
		var first := i == _fore
		var h: Vector3 = _hip0[i]
		var to := Vector3(h.x, TUCK * high * (1.0 if first else 0.82), h.z - 0.05 * high + fast * lerpf(0.55, 1.0, high) * (0.17 if first else -0.22))
		_hang_at[i] = (_hang_at[i] as Vector3).lerp(to, e)
		if air < 0.07:
			_hang_at[i].y -= vy * dt   # still pushing off: the body rises away from the foot
		var tip := 0.75 * smoothstep(0.35, 1.0, p) + (0.12 if first else 0.2 + 0.4 * fast) * high - 0.1 * smoothstep(-0.5, -1.0, p)
		_tilt[i] = lerpf(_tilt[i], tip, e)
		_at[i] = X * (_hang_at[i] as Vector3)
		_yaw[i] = lerp_angle(_yaw[i], face + signf(h.x) * 0.08, e)
		_sw[i] = -1.0
		_lift[i] = 0.0
		_bend(i, _tilt[i], X)
		var sd := 1.0 if i == 0 else -1.0
		var swing := (0.35 if first else -0.45) * fast   # each arm against its own leg
		(g.arms[i] as Node3D).rotation = (g.arms[i].rotation as Vector3).lerp(Vector3(swing - 0.3 * high, 0, sd * (g.arm_hang + 0.12 + 0.42 * high)), e)
		(g.elbows[i] as Node3D).rotation = (g.elbows[i].rotation as Vector3).lerp(Vector3(-0.3 - 0.35 * high, 0, 0), e)
	_was = X.origin
	_dt = 0.0
	fresh = false


## Down again: the feet stand where they are, and what they were still off the ground eases away.
func land() -> void:
	air = -1.0
	for i in 2:
		_lift[i] = maxf(0.0, _hang_at[i].y)
	_from = _at.duplicate()
	_to = _at.duplicate()
	_yaw0 = _yaw.duplicate()


# ---------------------------------------------------------------- the feet

func _far(i: int) -> float:
	return 0.0 if _at.is_empty() else _home(i).distance_to(_at[i])


## Where foot `i` stands at rest, on the ground under its hip, world.
func _home(i: int) -> Vector3:
	var h: Vector3 = _hip0[i]
	return body.global_transform * Vector3(h.x + signf(h.x) * st.wide * k, 0, h.z)


## Nothing left of a walk in the legs.
func idle() -> bool:
	return _at.is_empty()


func settled() -> bool:
	return k < 0.01 and _sw[0] < 0.0 and _sw[1] < 0.0 and _far(0) < 0.004 and _far(1) < 0.004


## Lift a foot and put it down again on the spot (stamping the cold off).
func stamp(i: int) -> void:
	if settled() and not idle():
		_lift_off(i, 1.5)


## Put the feet and legs where the walk has them, now that the body is where it will be drawn.
func plant() -> void:
	fresh = false
	var dt := _dt
	_dt = 0.0
	var X := body.global_transform
	var face := atan2(X.basis.z.x, X.basis.z.z)
	if _at.is_empty() or _was == null or (X.origin - _was as Vector3).length() > maxf(0.4, dt * 6.0):   # first steps, or they were put somewhere else
		_at = [_home(0), _home(1)]
		_yaw = [face, face]
		_from = _at.duplicate()
		_to = _at.duplicate()
		_yaw0 = _yaw.duplicate()
		_sw = [-1.0, -1.0]
	elif dt > 0.0:
		_vel = _vel.lerp((X.origin - _was) / dt, 1.0 - exp(-dt * 12.0))
	_was = X.origin
	var flat := Vector2(_vel.x, _vel.z).length()
	_slope = lerpf(_slope, clampf(_vel.y / flat, -0.25, 0.25) if flat > 0.2 else 0.0, 1.0 - exp(-dt * 10.0))
	var sc: float = maxf(0.01, body.scale.z)
	var s := step_len(v)
	var stride_t := 2.0 * s / maxf(v, 0.02)
	var walking: bool = _go and v > 0.05 and stride_t < 4.0
	for i in 2:
		var u := fposmod(ph + 0.5 * i, 1.0)
		var home := _home(i)
		var toes: float = face + signf(_hip0[i].x) * st.out * k
		if walking and u >= down:
			var w := (u - down) / (1.0 - down)
			if _sw[i] < 0.0:
				_lift_off(i, 1.0)
				_w0[i] = minf(w, 0.9)
			_sw[i] = maxf(_sw[i], (w - _w0[i]) / (1.0 - _w0[i]))   # from wherever in the swing it was lifted
			_swing(i, home + _vel * ((1.0 - _sw[i]) * (1.0 - down) + ahead) * stride_t, toes, dt)   # ahead of where the hip will be by then
		elif walking and _sw[i] >= 0.0:
			_land(i)
		elif not walking:
			if _sw[i] >= 0.0:   # stopping, or turning on the spot: finish the step under the hips
				_sw[i] += dt / CLOSE_S
				_swing(i, home, toes, dt)
				if _sw[i] >= 1.0:
					_land(i)
			elif _sw[1 - i] < 0.0 and (_far(i) > 0.035 * sc or absf(angle_difference(_yaw[i], toes)) > 0.3) and _far(i) >= _far(1 - i) - 0.001:
				_lift_off(i, clampf(_far(i) / (0.25 * sc), 0.25, 0.7))
			elif _far(i) <= 0.035 * sc:   # near enough: ease the rest of the way
				_at[i] = (_at[i] as Vector3).move_toward(home, dt * 0.12)
				_yaw[i] = rotate_toward(_yaw[i], toes, dt * 2.0)
		if _sw[i] < 0.0:
			_lift[i] = move_toward(_lift[i], 0.0, dt * 1.8)   # just landed
		var off: Vector3 = _at[i] - X.origin
		_at[i].y = X.origin.y + _slope * (Vector2(off.x, off.z).dot(Vector2(_vel.x, _vel.z)) / maxf(flat, 0.2))
		if ground.is_valid():
			var y: float = ground.call(_at[i].x, _at[i].z)
			if not is_nan(y):
				_at[i].y = y
		_leg(i, u, walking, X, dt)


func _lift_off(i: int, amp: float) -> void:
	_sw[i] = 0.0
	_from[i] = _at[i]
	_yaw0[i] = _yaw[i]
	_to[i] = Vector3.INF
	_amp[i] = amp
	_t0[i] = _tilt[i]


func _swing(i: int, to: Vector3, toes: float, dt: float) -> void:
	_to[i] = to if _to[i] == Vector3.INF else (_to[i] as Vector3).lerp(to, 1.0 - exp(-dt * 20.0))
	var w: float = clampf(_sw[i], 0.0, 1.0)
	var e := w * (0.15 + w * (2.7 - 1.85 * w))   # off briskly, set down gently
	_at[i] = (_from[i] as Vector3).lerp(_to[i], e)
	_yaw[i] = lerp_angle(_yaw0[i], toes, e)
	_lift[i] = pow(sin(PI * pow(w, 0.75)), 2.1) * 0.055 * st.lift * _amp[i] * (leg() / 0.6)


func _land(i: int) -> void:
	_sw[i] = -1.0
	_lift[i] = 0.0
	if k > 0.3 and not quiet:   # a print and a footstep as the foot lands (port PR 14)
		NpcPrints.sole_down(body, _at[i], _yaw[i], sole, i, k * clampf(v, 0.4, 1.0))


## Hip, knee and ankle for foot `i`, `u` into its own stride.
func _leg(i: int, u: float, walking: bool, X: Transform3D, dt: float) -> void:
	# the foot's own tilt: toes up as it lands, flat, then the heel comes up over the ball
	var r: float = st.roll * k * clampf(step_len(v) / (0.7 * leg()), 0.0, 1.1)
	var t := 0.0
	if walking and _sw[i] < 0.0:
		var a := u / down
		t = UP * r * (1.0 - smoothstep(0.0, 0.2, a)) + OFF * r * pow(smoothstep(0.52, 1.0, a), 1.4)
	elif _sw[i] >= 0.0:
		var w: float = _sw[i]
		t = lerpf(_t0[i] * (1.0 - smoothstep(0.0, 0.55, w)), UP * r if walking else 0.0, smoothstep(0.55, 1.0, w))
	t = move_toward(_tilt[i], t, dt * (9.0 if _go else 4.0))
	_tilt[i] = t
	_bend(i, t, X)


## The leg bent so that foot `i`, tipped `t`, is where it should be.
func _bend(i: int, t: float, X: Transform3D) -> void:
	var inv := X.affine_inverse()
	var p: Vector3 = inv * (_at[i] as Vector3)
	var yaw := clampf(angle_difference(atan2(X.basis.z.x, X.basis.z.z), _yaw[i]), -0.9, 0.9)
	var turn := Basis(Vector3.UP, yaw)
	var H: Vector3 = _hip0[i] + hips + Vector3(0, 0, -twist * 0.5 * _hip0[i].x)   # each hip goes with its own leg, against the shoulders
	var full: float = leg() - ankle
	var lift := p + Vector3(0, _lift[i], 0)
	var lim := full * (0.999 - 0.01 * k)   # walking, the knee is let go a little before the leg is straight
	var hi := 1.2   # a foot left too far behind comes up on its toes until the leg reaches
	if _sw[i] < 0.0 and _ankle(lift, turn, t).distance_to(H) > lim and _ankle(lift, turn, hi).distance_to(H) < lim:
		for _n in 10:
			var m := (t + hi) / 2.0
			if _ankle(lift, turn, m).distance_to(H) > lim:
				t = m
			else:
				hi = m
		t = hi
		_tilt[i] = t
	var A := _ankle(lift, turn, t)
	var F := turn * Basis(Vector3.RIGHT, t)
	var L: Node3D = g.legs[i]
	L.position = H
	var d := A - H
	var a: float = g.thigh
	var b := full - a
	var l := maxf(d.length(), absf(a - b) + 0.02)
	var soft := maxf(0.0005, 0.014 * k) * full   # and it straightens gently, never with a click
	if l > full - soft:
		l = full - soft * exp(-(l - full + soft) / soft)
	l = minf(l, full * 0.9999)
	var dn := d.normalized()
	var pole := Basis(Vector3.UP, yaw * 0.6) * Vector3.BACK
	var n := (pole - dn * pole.dot(dn)).normalized()
	var al := acos(clampf((a * a + l * l - b * b) / (2.0 * a * l), -1.0, 1.0))
	var th := dn * cos(al) + n * sin(al)
	var z := n * cos(al) - dn * sin(al)
	L.basis = Basis((-th).cross(z), -th, z)
	var K: Node3D = g.knees[i]
	K.rotation = Vector3(PI - acos(clampf((a * a + b * b - l * l) / (2.0 * a * b), -1.0, 1.0)), 0, 0)
	(feet[i] as Node3D).basis = (L.basis * K.basis).inverse() * F


## Where the ankle is with the flat spot under it at `p`, the foot tipped `t` about its heel (toes up) or its toe.
func _ankle(p: Vector3, turn: Basis, t: float) -> Vector3:
	var piv := Vector3(0, -ankle, heel if t < 0.0 else toe * BALL)
	return p + turn * (Vector3(0, 0, piv.z) - Basis(Vector3.RIGHT, t) * piv)


# ---------------------------------------------------------------- ankles

const ANKLE := 0.2          ## the ankle's height, as a share of the leg's length


## The ankles of a body built from separate parts (people.gltf): a joint under each knee that the boot moves onto; the
## shin and the boot's cuff stay with the knee. Only the parts that show, so call it once the costume is on. A Tripo body
## gets its ankles from TripoSkin.
static func rigid_feet(knees: Array, shin: float, leg_len: float) -> Dictionary:
	var up := ANKLE * leg_len
	var out := {"nodes": [], "ankle": up, "heel": INF, "toe": -INF}
	for kn: Node3D in knees:
		var f := Node3D.new()
		f.name = "Foot" + String(kn.name).right(1)
		var parts := []
		for mi: MeshInstance3D in kn.find_children("*", "MeshInstance3D", true, false):
			var x := Transform3D.IDENTITY
			var n: Node3D = mi
			var seen := true
			while n != kn:
				x = n.transform * x
				seen = seen and n.visible
				n = n.get_parent()
			var box := x * mi.get_aabb()
			if seen and box.get_center().y < up + 0.015 - shin:
				parts.append([mi, x])
				if box.position.y < 0.03 - shin:
					out.heel = minf(out.heel, box.position.z)
					out.toe = maxf(out.toe, box.end.z)
		kn.add_child(f)
		f.position = Vector3(0, up - shin, 0)
		for p in parts:
			(p[0] as Node3D).get_parent().remove_child(p[0])
			f.add_child(p[0])
			(p[0] as Node3D).transform = f.transform.affine_inverse() * p[1]
		out.nodes.append(f)
	assert(out.toe > out.heel, "no boots found under the knees")
	return out
