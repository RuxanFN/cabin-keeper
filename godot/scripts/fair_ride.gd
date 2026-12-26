class_name FairRide
extends Node3D
## One ride at the carnival (carnival.gd): the big wheel, the carousel or the chair swing. It runs by itself while the fair is open, with
## visitors in some of its seats (fair_people.gd); the keeper pays, sits down in the seat that always stops at the way in, and is
## put down there again. A ride is a fixed run (`legs`), so it always ends where it began.
## Every seat is a node on the cushion, facing +Z, that moves with the ride: whoever sits is its child.

const EYE := 0.74                 ## m, the keeper's eye over the cushion
const HUB := 11.75                ## the wheel's axle over the ground, its pins' circle...
const RIM := 9.0
const CARS := ["CarRed", "CarTeal", "CarGold", "CarTeal"]
const HORSES := ["HorseWhite", "HorseChestnut", "HorseDeer"]
const HOOKS := 3.3                ## the swing's chains hang this far out...
const CHAIN := 5.2                ## ...and this long
const CROWN := 5.9                ## its crown's height at rest, and how far it climbs
const CLIMB := 2.0
const SWING_W := 1.11             ## rad/s at full speed
## legs: [turns, seconds, a stop of this many seconds after]. `mine`: the seat at the way in. `out`: where you get off.
const KINDS := {
	"wheel": {"name": "Sky Wheel", "price": 2, "legs": [[0.5, 25.0, 7.0], [1.5, 60.0, 0.0]], "ramp": 4.0, "rest": 16.0, "mine": 5, "out": Vector3(-2.3, 0.64, 0.0), "face": PI / 2},
	"carousel": {"name": "carousel", "price": 1, "legs": [[5.0, 62.0, 0.0]], "ramp": 6.0, "rest": 18.0, "mine": 0, "out": Vector3(0, 0.12, 7.2), "face": 0.0},
	"swing": {"name": "chair swing", "price": 2, "legs": [[7.0, 52.0, 0.0]], "ramp": 11.0, "rest": 20.0, "mine": 6, "out": Vector3(0, 0.12, -9.4), "face": 0.0}}

var kind := ""
var spec: Dictionary
var hud: FairHud
var seats: Array[Node3D] = []
var t := 0.0                      ## s into the run; it rests until `rest` later
var rider: CharacterBody3D
var riders := 0                   ## times the keeper has ridden, for the check
var _turner: Node3D               ## the wheel, the carousel's deck, the swing's crown
var _cars: Array[Node3D] = []     ## and what hangs on it
var _run := 0.0                   ## the whole run's seconds
var _sitter: KeeperBody
var _yaw := 0.0                   ## the seat's heading at the last step
var _wait := 0.0
var _creak := 0.0


func _init(kind_: String, lib: Node) -> void:
	kind = kind_
	spec = KINDS[kind]
	name = kind.capitalize()
	for l in spec.legs:
		_run += l[1] + l[2]
	process_physics_priority = 10     # after the player has set the camera for this step
	match kind:
		"wheel":
			add_child(Fair.piece(lib, "WheelFrame"))
			_turner = _add(Fair.piece(lib, "Wheel"), Vector3(0, HUB, 0), self)
			for i in 12:
				var car := _add(Fair.piece(lib, CARS[i % CARS.size()]), Vector3.ZERO, self)
				_cars.append(car)
				_seat(car, Vector3(0.12, -1.58, 0), -PI / 2)   # out over the parking and the valley
		"carousel":
			add_child(Fair.piece(lib, "CarouselBase"))
			_turner = _add(Fair.piece(lib, "Carousel"), Vector3.ZERO, self)
			for i in 18:
				var a := i * TAU / 10.0 if i < 10 else PI / 10.0 + (i - 10) * TAU / 8.0
				var h := _add(Fair.piece(lib, HORSES[i % HORSES.size()]), Vector3(sin(a), 0, cos(a)) * (4.35 if i < 10 else 2.75), _turner)
				h.rotation.y = a + PI / 2
				_cars.append(h)
				_seat(h, Vector3(0, 0.30, -0.14), 0.0)
		"swing":
			add_child(Fair.piece(lib, "SwingBase"))
			_turner = _add(Fair.piece(lib, "SwingCrown"), Vector3(0, CROWN, 0), self)
			for i in 12:
				var c := _add(Fair.piece(lib, "SwingChair"), Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * HOOKS + Vector3(0, -0.03, 0), _turner)
				_cars.append(c)
				_seat(c, Vector3(0, -CHAIN + 0.04, 0), 0.0)
	t = _run + spec.rest * 0.5
	_pose()


func _add(n: Node3D, at: Vector3, to: Node3D) -> Node3D:
	n.position = at
	to.add_child(n)
	return n


func _seat(on: Node3D, at: Vector3, yaw: float) -> void:
	var s := Node3D.new()
	s.position = at
	s.rotation.y = yaw
	on.add_child(s)
	seats.append(s)


func mine() -> Node3D:
	return seats[spec.mine]


## [how far round it is after `at` seconds (rad), its speed there as a share of its fastest].
func turned(at: float) -> Array:
	var out := 0.0
	for l in spec.legs:
		var secs: float = l[1]
		var all: float = l[0] * TAU
		if at >= secs + l[2]:
			at -= secs + l[2]
			out += all
			continue
		if at >= secs:
			return [out + all, 0.0]
		var a: float = spec.ramp
		var w := all / (secs - a)
		if at < a:
			return [out + 0.5 * w / a * at * at, at / a]
		if at <= secs - a:
			return [out + w * (at - a / 2.0), 1.0]
		return [out + all - 0.5 * w / a * (secs - at) * (secs - at), (secs - at) / a]
	return [out, 0.0]


## How far the chairs swing out at `k` of full speed (rad).
static func lean(k: float) -> float:
	var w2 := SWING_W * SWING_W * k * k
	var a := 0.0
	for i in 12:
		a = lerpf(a, atan(w2 * (HOOKS + CHAIN * sin(a)) / 9.8), 0.7)
	return a


func _pose() -> void:
	var at: Array = turned(clampf(t, 0.0, _run))
	match kind:
		"wheel":
			_turner.rotation.x = TAU / 24.0 + at[0]
			for i in _cars.size():
				var a := TAU / 24.0 + i * TAU / 12.0 + _turner.rotation.x
				_cars[i].position = Vector3(0, HUB + RIM * cos(a), RIM * sin(a))
				_cars[i].rotation.x = 0.03 * sin(t * 1.3 + i * 2.1) * (0.3 + at[1])
		"carousel":
			_turner.rotation.y = at[0]
			for i in _cars.size():
				_cars[i].position.y = 0.40 + 0.95 + 0.17 * sin(at[0] * 3.0 + i * 1.9 - PI / 2)
		"swing":
			var k := smoothstep(0.0, 1.0, at[1])
			_turner.rotation.y = at[0]
			_turner.position.y = CROWN + CLIMB * k
			var out := lean(at[1])
			for i in _cars.size():
				_cars[i].basis = Basis(Vector3.UP, i * TAU / 12.0 + PI / 2) * Basis(Vector3.BACK, -out) * Basis(Vector3.RIGHT, 0.03 * sin(t * 1.7 + i) * at[1])


func _physics_process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	if rider and (not is_instance_valid(rider) or not rider.seated):   # something else stood you up
		_off()
	if rider:
		if _wait > 0.0:
			_wait -= dt
		else:
			t += dt
		if t >= _run + 0.8:
			get_off()
		elif _wait <= 0.0 and not GameState.ui_open and Input.is_action_just_pressed("interact"):
			hud.blink(get_off)
	else:
		t += dt
		if t >= _run + spec.rest and Fair.hours():
			t = 0.0
	_pose()
	if rider:
		_carry(dt)


## The keeper goes where the seat goes and turns with it; the eye tips a little with a chair flung out.
func _carry(dt: float) -> void:
	var s := mine().global_transform
	var eye := s * Vector3(0, EYE, 0)
	rider.global_position = eye - Vector3.UP * EYE
	var yaw := atan2(-s.basis.z.x, -s.basis.z.z)
	rider.rotation.y += wrapf(yaw - _yaw, -PI, PI)
	_yaw = yaw
	var k: float = turned(clampf(t, 0.0, _run))[1]
	if kind == "carousel":
		rider.cam.position.x = 0.17   # past the brass pole, not into it
	if not rider.blending():
		var bob := float(GameState.settings.get("bob", 1.0))
		var right := rider.global_basis.x
		rider.cam.rotation.z = -asin(clampf(s.basis.y.dot(right), -1.0, 1.0)) * 0.6 * bob
		if kind == "swing":
			rider.cam.fov = float(GameState.settings.get("fov", 68.0)) + 7.0 * k * bob
	_creak -= dt * k
	if _creak <= 0.0:
		_creak = randf_range(3.0, 6.0)
		if k > 0.1:
			Sfx.play("creak_small", s.origin, 0.35, 0.8)


## Pays and sits down. False if it can't be: broke, or already sitting somewhere.
func board(p: CharacterBody3D) -> bool:
	if rider or p.seated or hud.blinking():
		return false
	if int(GameState.g.coins) < int(spec.price):
		get_tree().call_group("hud", "note", "A turn on the %s is %d coin%s." % [spec.name, spec.price, "" if spec.price == 1 else "s"])
		Sfx.play("thud")
		return false
	GameState.g.coins = int(GameState.g.coins) - int(spec.price)
	Sfx.play("coins")
	hud.blink(sit.bind(p))
	return true


func sit(p: CharacterBody3D) -> void:
	riders += 1
	GameState.g["carnRides"] = int(GameState.g.get("carnRides", 0)) + 1
	GameState.save_game()
	t = 0.0
	_wait = 1.6
	_pose()
	rider = p
	var s := mine().global_transform
	_yaw = atan2(-s.basis.z.x, -s.basis.z.z)
	p.sit(s.origin, _yaw, EYE)
	p.cam.rotation.x = -0.06
	p.hands.set_shown(false)
	_sitter = KeeperBody.new(p)
	mine().add_child(_sitter)
	_sitter.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.02 - 0.64, -0.04))
	LookoutBench.pose_seated(_sitter, 0.46, -0.42)
	if kind == "carousel":   # astride
		for i in 2:
			_sitter.legs[i].rotation = Vector3(-0.75, 0, 0.5 * (-1 if i == 0 else 1))
			_sitter.knees[i].rotation = Vector3(1.05, 0, 0)
	Sfx.play("creak_small", s.origin, 0.6)
	hud.open([["E", "get off"]])
	if kind == "wheel":
		Fair.see_town(self, true)


func get_off() -> void:
	if rider == null:
		return
	var p := rider
	_off()
	if p.seated:
		p.stand(global_transform * (spec.out as Vector3))
		p.rotation.y = global_rotation.y + spec.face
	t = _run
	Sfx.play("creak_small", p.global_position, 0.5)


func _off() -> void:
	if is_instance_valid(rider):
		rider.cam.rotation.z = 0.0
		rider.cam.position.x = 0.0
		rider.hands.set_shown(true)
	rider = null
	if kind == "wheel":
		Fair.see_town(self, false)
	if _sitter:
		_sitter.queue_free()
		_sitter = null
	hud.close()


func run_time() -> float:
	return _run


func moving() -> bool:
	return t < _run
