class_name LakeBoat
extends CharacterBody3D
## The Biscuit, the launch in the fishing village's boathouse (Kevin, 2026-12-22): E on it sits you at the tiller. W and S are the throttle,
## A and D steer, the mouse looks round. Stop anywhere to fish (lake_pond.gd). By the pier or the boathouse's walkway E steps you ashore.
## A slow, forgiving boat: it glides, leans into its turns, rides the lake's waves (lake_hull.gd) and throws a real wake off her bow and propeller. It bumps to a stop on planks and hulls
## (their colliders) and is eased off the ice and the shore (Lake.open). The keeper is the ordinary player, sat (player.gd `sit`) and
## carried along. fishing_village.gd builds it; everything is in zone space.

const TOP := 5.4           ## m/s ahead, flat out
const ASTERN := 1.7
const TURN := 0.95         ## rad/s at speed
const SEAT := Vector3(0, 0.14, -1.42)   ## hull space: your boots (the model's bow is +Z)
const EYE := 1.16
const HALF := Vector2(0.86, 2.35)       ## half beam, half length
const KEEL := 0.7          ## m of open water the bow and stern keep to the ice
const AWAY := 150.0        ## left this far behind, it is back in the boathouse

var village: FishingVillage
var home := Transform3D()
var hull: Node3D           ## village_launch.glb
var aboard := false
var speed := 0.0           ## m/s along the bow
var auto := Vector2.INF    ## checks and shots: steer (x left -1 .. right 1, y throttle) in place of the keys
var _drift := Vector3.ZERO
var _yaw_v := 0.0
var _thr := 0.0
var _helm := 0.0
var _bump := 0.0
var float_ := LakeHull.new(Vector2(0.78, 2.3), 0.2)
var _keeper: Node3D
var _sitter: KeeperBody
var _motor: Node3D
var _prop: Node3D
var _engine: EngineSynth
var _spray: Array[CPUParticles3D] = []


func _init(v: FishingVillage, at: Transform3D) -> void:
	name = "LakeBoat"
	village = v
	home = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	transform = home
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(HALF.x * 2.0 - 0.1, 0.34, HALF.y * 2.0 - 0.2)   # above the lakebed's collider, 7 cm under the water
	cs.shape = b
	cs.position.y = 0.42
	add_child(cs)


func _ready() -> void:
	_motor = hull.find_child("NoColMotor", true, false)
	_prop = hull.find_child("NoColProp", true, false)
	if _motor and _prop:   # the propeller swings with the engine
		_prop.reparent(_motor)
	_engine = EngineSynth.new()
	_engine.position = Vector3(0, 0.6, -2.3)
	_engine.rpm = 0.12
	add_child(_engine)
	for g in [-1.0, 1.0]:
		var s := _make_spray(g)
		hull.add_child(s)
		_spray.append(s)
	var u := Usable.new()
	u.position = Vector3(0, 0.45, -0.6)
	u.radius = 3.0
	u.pick_radius = 1.4
	u.priority = 1   # over the water beside it
	u.label = func(): return "" if aboard else "E: take the boat out"
	u.used.connect(board)
	add_child(u)
	for at in village.steps:
		var s := Usable.new()
		s.position = at + Vector3.UP * 0.1
		s.radius = 3.6
		s.pick_radius = 1.5
		s.priority = 1
		s.label = func(): return "E: step ashore" if aboard and still() else ""
		s.used.connect(func(_p): leave(at))
		village.add_child.call_deferred(s)


func _exit_tree() -> void:
	if aboard and is_instance_valid(_keeper) and _keeper.is_inside_tree():
		leave(village.steps[0])


func still() -> bool:
	return absf(speed) < 0.8


## Is a zone-space point on the boat (or right against it)?
func covers(p: Vector3) -> bool:
	var q := transform.affine_inverse() * p
	return absf(q.x) < HALF.x + 0.35 and absf(q.z) < HALF.y + 0.5


func board(p: Node3D) -> void:
	if aboard or p.seated:
		return
	aboard = true
	_keeper = p
	p.sit(hull.global_transform * SEAT, global_rotation.y + PI, EYE)
	p.cam.rotation.x = -0.08
	seat_body(p)
	float_.vr += 0.55   # she dips as you step in
	float_.vy -= 0.25
	Sfx.play("creak_small", global_position, 0.7)
	Sfx.play("fish_plop", global_position, 0.5, 0.8)
	if not GameState.g.get("boatTold"):
		GameState.g["boatTold"] = true
		get_tree().call_group("hud", "note", "W and S for the throttle, A and D to steer. Stop, look over the side and press E to fish.")


## Your body on the thwart (the walking one hides while seated).
func seat_body(p: Node3D) -> void:
	_sitter = KeeperBody.new(p)
	hull.add_child(_sitter)
	_sitter.transform = Transform3D(Basis(Vector3.UP, PI), SEAT + Vector3(0, 0.28 - 0.64 + 0.02, 0))   # hips on the thwart, .28 over the boards
	LookoutBench.pose_seated(_sitter, 0.28, -0.42)


## Onto the planks at `at`.
func leave(at: Vector3) -> void:
	if not aboard:
		return
	var p := _keeper
	_off()
	float_.vr -= 0.45
	if p and p.seated:
		p.stand(village.global_transform * (at + Vector3.UP * 0.06))
	Sfx.play("creak_small", global_position, 0.6)


func _off() -> void:
	aboard = false
	_keeper = null
	_thr = 0.0
	if village.pond and village.pond.fishing.on:
		village.pond.fishing.stop()
	if _sitter:
		_sitter.queue_free()
		_sitter = null


func _physics_process(dt: float) -> void:
	var lake := Lake.inst
	if lake == null:
		return
	if float_.slot < 0:
		lake.launch(float_)
	if aboard and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if aboard or absf(speed) > 0.02 or _drift.length() > 0.02:
		_steer(dt, lake)
	else:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and position.distance_to(home.origin) > 3.0 and p.global_position.distance_to(global_position) > AWAY:
			go_home()
	_float(dt, lake)
	if aboard:
		_keeper.global_position = hull.global_transform * SEAT


func go_home() -> void:
	transform = home
	speed = 0.0
	_drift = Vector3.ZERO
	reset_physics_interpolation()


func _steer(dt: float, lake: Lake) -> void:
	var fishing: bool = village.pond.fishing.on
	var want := Vector2.ZERO
	if aboard and not fishing and not GameState.ui_open:
		want = Input.get_vector("left", "right", "forward", "back") * Vector2(1, -1) if auto == Vector2.INF else auto
	_thr = lerpf(_thr, want.y, 1.0 - exp(-dt * 3.0))
	_helm = lerpf(_helm, -want.x, 1.0 - exp(-dt * 4.0))
	var bite := 0.55 if absf(want.y) > 0.05 else (1.6 if fishing else 0.42)   # off the throttle she glides a long way
	speed = lerpf(speed, _thr * (TOP if _thr > 0.0 else ASTERN), 1.0 - exp(-dt * bite))
	_yaw_v = lerpf(_yaw_v, _helm * TURN * clampf(speed / 2.2 + _thr * 0.6, -0.7, 1.0), 1.0 - exp(-dt * 2.2))
	rotation.y += _yaw_v * dt
	if aboard:
		_keeper.rotation.y += _yaw_v * dt
	var fwd := transform.basis.z
	# her way swings round after the bow: a turn slides a little
	_drift = _drift.lerp(fwd * speed, 1.0 - exp(-dt * 1.9))
	velocity = village.global_transform.basis * _drift
	var fast := _drift.length()
	move_and_slide()
	_bump -= dt
	if get_slide_collision_count() > 0:
		_drift = village.global_transform.basis.inverse() * velocity * 0.6
		speed = _drift.dot(fwd)
		_knock(fast - _drift.length())
	for z: float in [HALF.y, 0.0, -HALF.y]:   # off the ice and the shore, bow, middle and stern
		var at := position + fwd * z
		var room := lake.open(at) - KEEL
		if room < 0.0 and not _in_slip(at):
			var out := lake.out_from(at)
			position += out * minf(-room, 2.5 * dt)
			var into := _drift.dot(out)
			if into < 0.0:
				_drift -= out * into
				speed = _drift.dot(fwd)
				rotation.y += signf(fwd.cross(out).y) * signf(z) * minf(0.5, -into) * dt
				_knock(-into)
	var st := position - fwd * (HALF.y + 0.15)
	lake.churn(st.x, st.z, 0.42, clampf(absf(_thr) * 0.75 + (absf(speed) - 0.35) / 9.0, 0.0, 1.0))


## The boathouse's slip runs up over the shelf: no shore to be pushed off in there.
func _in_slip(at: Vector3) -> bool:
	var q := home.affine_inverse() * at
	return absf(q.x) < 1.7 and q.z < 3.4


func _knock(v: float) -> void:
	if v > 0.4 and _bump <= 0.0:
		float_.vp -= minf(v, 2.0) * 0.16
		_bump = 0.6
		Sfx.play("wood", global_position, clampf(v / 3.0, 0.2, 0.9), 0.7)


func _float(dt: float, lake: Lake) -> void:
	position.y = Lake.Y
	# the bow up under power, leaning into the turn
	hull.transform = transform.affine_inverse() * float_.ride(dt, transform, lake, 0.075 * clampf(speed / TOP, -0.3, 1.0) + 0.02 * _thr, -_yaw_v * 0.13)
	if _motor:
		_motor.rotation.y = -_helm * 0.55
	if _prop:
		_prop.rotate_object_local(Vector3.BACK, dt * (2.0 * float(aboard) + 26.0 * _thr))
	_engine.on = move_toward(_engine.on, 0.42 if aboard else 0.0, dt * 0.7)
	_engine.thr = absf(_thr)
	_engine.rpm = 0.13 + 0.42 * absf(_thr) * (0.6 + 0.4 * absf(speed) / TOP)
	for s in _spray:
		s.emitting = speed > 2.4
		s.speed_scale = 0.7 + speed / TOP * 0.6


func _make_spray(side: float) -> CPUParticles3D:   # a curl of drops off each side of the stem
	var p := CPUParticles3D.new()
	p.position = Vector3(0.34 * side, 0.03, 1.55)
	p.emitting = false
	p.amount = 26
	p.lifetime = 0.55
	p.local_coords = false
	p.direction = Vector3(side, 0.9, -0.15)
	p.spread = 22.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.7
	p.gravity = Vector3(0, -7.5, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.05, 0.02, 0.3)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = 0.016
	m.height = 0.034
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.92, 0.96)
	mat.roughness = 0.2
	m.material = mat
	p.mesh = m
	return p
