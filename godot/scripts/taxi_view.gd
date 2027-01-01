class_name TaxiView
extends Node3D
## The way to the inn as it is seen (taxi.gd; Christian, 2027-01-01): through the keeper's own eyes you take the taxi's back door by its handle, duck in, pull it shut
## and are driven off; then a short film of the town as the taxi goes through it (SHOTS: it is put down further on at each cut); then it is the inn's lay-by,
## and the taxi pulls in. Esc skips to that. The HUD is away meanwhile.
## The climb is car_climb.gd's the other way round: you stand on the right of the car, so the left hand has the handle and the right one pulls the door shut.

const STANCE := Vector3(1.55, 0.0, 1.5)        ## where you stand to work the door (car space): behind it, clear of its swing
const EYE := 1.62
const BAR := Vector3(0.05, 0.885, 0.655)       ## the outside handle, in the door's space (npc_car_kinds.py rear_doors)
const PULL := Vector3(-0.125, 0.735, 0.36)     ## and the armrest you pull it shut by (build_taxi_inside.py card)
const SEATED := Vector3(0.235, 1.26, 1.33)     ## your eyes on the back seat
const WALK := 2.6                              ## m/s up to the door
const REACH := 0.45                            ## s the last of that takes at least, the hand going out
const IN_END := 3.05                           ## s from there until you sit, looking ahead
const IN_AT := [[0.45, Vector3(1.55, 1.6, 1.5)], [0.72, Vector3(1.6, 1.6, 1.56)], [1.02, Vector3(1.42, 1.52, 1.32)], [1.32, Vector3(1.06, 1.36, 1.14)],
	[1.62, Vector3(0.64, 1.28, 1.06)], [1.9, Vector3(0.36, 1.24, 1.16)], [2.1, Vector3(0.27, 1.24, 1.3)], [2.5, SEATED], [3.05, SEATED]]
const IN_LOOK := [[0.45, Vector3(-44, 74, 0)], [0.74, Vector3(-30, 64, 0)], [1.05, Vector3(-34, 70, 0)], [1.35, Vector3(-28, 62, -3)], [1.65, Vector3(-20, 30, -4)],
	[1.9, Vector3(-22, -36, 0)], [2.14, Vector3(-27, -62, 2)], [2.34, Vector3(-25, -56, 0)], [2.6, Vector3(-12, -22, 0)], [3.05, Vector3(-2, 3, 0)]]
const OFF_S := 1.9             ## s of it driving off, from the seat
const DIP := 0.16              ## s into the dark at a cut, as long in it, and a little longer out
## [m along the way through town, s, the eye's two ends, what it looks at at both, fov]: in the town's space, or, `on` the taxi, in the taxi's, level.
const SHOTS := [
	{"s": 9.0, "secs": 3.0, "on": true, "eye": [Vector3(-3.1, 0.75, -3.6), Vector3(-3.4, 1.0, -4.6)], "look": [Vector3(0, 0.7, -0.6), Vector3(0, 0.7, -0.2)], "fov": 46.0},
	{"s": 96.0, "secs": 2.8, "on": true, "eye": [Vector3(-4.4, 1.3, 4.6), Vector3(-4.2, 1.1, -1.4)], "look": [Vector3(0, 0.8, -1.5), Vector3(0, 0.8, -0.4)], "fov": 50.0},
	{"s": 145.0, "secs": 3.5, "eye": [Vector3(83, 16, 23), Vector3(77, 18, 18)], "look": [Vector3(75, 2, -17), Vector3(68, 2, -13)], "fov": 36.0},
	{"s": 200.0, "secs": 2.3, "eye": [Vector3(36.6, 4.1, -13.5), Vector3(35.4, 3.9, -12.5)], "look": [Vector3(37, 1.0, -3.5), Vector3(24, 1.0, -3)], "fov": 42.0},
	{"s": 218.0, "secs": 3.0, "eye": [Vector3(-8, 1.0, 1.3), Vector3(-8.6, 1.2, 1.4)], "look": [Vector3(20, 1.5, -1.8), Vector3(6, 1.2, -1.6)], "fov": 38.0},
]
const OPEN := 0.5              ## s out of the dark at the inn
const INN_EYE := Vector3(-7.0, 2.2, 2.6)   ## in the lay-by's space: where it is filmed from, easing on to INN_EYE_TO in EASE s
const INN_EYE_TO := Vector3(-6.2, 1.8, 2.0)
const FILL := 1.1             ## the film's own light, by the camera: a dark street leaves the taxi black
const EASE := 9.0

var taxi: Taxi
var cam: Camera3D
var black: ColorRect
var shown := ""               ## in, off, shot, inn
var shot := 0
var _t := 0.0
var _shift := 0.0             ## s the walk up to the door takes more than REACH
var _blink := 0.0             ## s still to go of the dark you come round the car in
var _at := []
var _look := []
var _arms: Array[Node3D] = []   ## left, right
var _fill := OmniLight3D.new()
var _skip: Label
var _skip_t := 0.0


func _init(taxi_: Taxi) -> void:
	name = "View"
	taxi = taxi_
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	cam = Camera3D.new()
	cam.far = taxi.keeper.cam.far
	cam.near = 0.04
	add_child(cam)
	_fill.light_color = Color(1.0, 0.86, 0.68)
	_fill.light_energy = FILL
	_fill.light_specular = 0.2
	_fill.omni_range = 15.0
	_fill.position = Vector3(-1.2, 1.6, 0.5)
	_fill.visible = false
	cam.add_child(_fill)
	set_process(false)
	set_process_input(false)
	var layer := CanvasLayer.new()
	layer.layer = 44   # under the driver's words (taxi.gd)
	add_child(layer)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	_skip = PixelUi.label("ESC TO SKIP", "PxSubName")
	_skip.modulate.a = 0.0
	_skip.position = Vector2(10, 8) * PixelUi.px()
	_skip.theme = PixelUi.theme()
	layer.add_child(_skip)


# ---------------------------------------------------------------- getting in

## The arms outside the seat. taxi.gd has them made while the screen is still black: they take a frame of their own.
func make_arms() -> void:
	if not _arms.is_empty() or taxi.keeper.hands == null:
		return
	for left in [true, false]:
		var a: Node3D = taxi.keeper.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": CarCockpit.ARM_K, "r": CarCockpit.RIM_T}, left)
		if a == null:
			return
		add_child(a)
		FpArm.make(a)
		a.visible = false
		_arms.append(a)


func start() -> void:
	var own: Camera3D = taxi.keeper.cam
	var n: Node3D = taxi.car.node
	var eye := own.global_transform
	var feet := n.to_local(taxi.keeper.global_position)
	_blink = 0.0
	if feet.x < 1.1:   # the far side, or before the nose: in the dark you come round
		_blink = DIP
		eye = n.global_transform * Keyed.pose(STANCE + Vector3(0.15, EYE, 0.15), Vector3(-20, 60, 0))
	var from := n.global_transform.affine_inverse() * eye.origin
	_shift = clampf(Vector2(from.x - STANCE.x, from.z - STANCE.z).length() / WALK - REACH, 0.0, 1.0)
	_at = [[0.0, from]]
	_look = [[0.0, Keyed.angles(n.global_basis.orthonormalized().inverse() * eye.basis.orthonormalized(), 60.0)]]
	for k in IN_AT:
		_at.append([float(k[0]) + _shift, k[1]])
	for k in IN_LOOK:
		_look.append([float(k[0]) + _shift, k[1]])
	make_arms()
	taxi.keeper.hands.set_shown(false, true)
	taxi.keeper.body.own_eyes(true)
	cam.fov = own.fov
	cam.global_transform = own.global_transform if _blink > 0.0 else eye
	_show("in")
	cam.make_current()
	set_process(true)
	set_process_input(true)
	_hud(true)
	get_tree().call_group("hud", "show_prompt", "")   # the keeper stands still, and would leave it up


## How long getting in takes.
func climb_s() -> float:
	return _blink + _shift + IN_END


## Whether the taxi's clock `t`, which started with the climb, went past `at` in this step: s from the hand on its way to the handle.
func passed(at: float, t: float, dt: float) -> bool:
	var s := t - _blink - _shift
	return s >= at and s - dt < at


func _climb() -> void:
	black.color.a = 0.0
	if _blink > 0.0:
		black.color.a = 1.0 - absf(_t - _blink) / _blink if _t < _blink * 2.0 else 0.0
		if _t < _blink:
			return
	var t := _t - _blink
	var s := t - _shift
	taxi._door.rotation.y = -CarClimb.door_at(s, false)   # with the hands, every frame
	var xf := _car()
	cam.global_transform = (xf * Keyed.pose(Keyed.at(_at, t), Keyed.at(_look, t))).orthonormalized()
	if _arms.size() < 2:
		return
	var hinge: Vector3 = taxi._door.position
	var door_then := func(at: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, -CarClimb.door_at(at, false)), hinge)
	_take(0, xf, door_then.call(minf(s, 0.76)) * BAR, Vector3.FORWARD, smoothstep(0.12, 0.44, s) * (1.0 - smoothstep(0.7, 0.9, s)))
	var d: Transform3D = door_then.call(s)
	_take(1, xf, d * PULL, d.basis * Vector3.FORWARD, smoothstep(1.78, 2.08, s) * (1.0 - smoothstep(2.54, 2.85, s)))


## Arm `i` with its fist round what is at `at` (car space), the thumb toward `thumb`; `k`: 0 out of the picture, 1 on it.
func _take(i: int, xf: Transform3D, at: Vector3, thumb: Vector3, k: float) -> void:
	var a := _arms[i]
	a.visible = k > 0.001
	if not a.visible:
		return
	var eye := xf.affine_inverse() * cam.global_transform
	var side := -1.0 if i == 0 else 1.0
	var sh := eye.origin + Basis(Vector3.UP, eye.basis.get_euler().y) * Vector3(0.4 * side, -0.42, 0.02)   # well out to the side, or the sleeve hides the mitten
	var rest := eye.origin + eye.basis * Vector3(0.36 * side, -0.62, -0.28)
	FpArm.hold(a, xf * rest.lerp(at, k), xf.basis * thumb, xf * sh, CarCockpit.ARM_K)


# ---------------------------------------------------------------- the film

func _show(what: String) -> void:
	shown = what
	_fill.visible = what in ["shot", "inn"]
	_t = 0.0


## From the back seat, as it drives off.
func drive_off() -> void:
	for a in _arms:
		a.visible = false
	_show("off")


## Shot `i`: taxi.gd has just put the taxi where it starts.
func film(i: int) -> void:
	shot = i
	_show("shot")
	black.color.a = 1.0
	cam.fov = SHOTS[i].fov
	_aim()


## In the dark: the lay-by from now on, dark until open().
func arrive() -> void:
	for a in _arms:
		a.visible = false
	set_process_input(false)
	_show("inn")
	_skip.modulate.a = 0.0
	cam.fov = 46.0
	black.color.a = 1.0
	_aim()


func open() -> void:
	create_tween().tween_property(black, "color:a", 0.0, OPEN)


## Back to the keeper's own eyes.
func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	_fill.visible = false
	_hud(false)
	taxi.keeper.cam.make_current()


func rolling() -> bool:
	return is_processing()


func _exit_tree() -> void:
	if is_processing():
		_hud(false)


func _hud(away: bool) -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		h.drive_fp = away


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or GameState.ui_open:
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE:
		taxi.skip()
	else:
		_skip_t = 3.0


func _process(dt: float) -> void:
	_t += dt
	_skip_t = maxf(0.0, _skip_t - dt)
	_skip.modulate.a = clampf(_skip_t * 2.0, 0.0, 1.0)
	_aim()


## Where the taxi is drawn this frame; the check's own steps are not drawn.
func _car() -> Transform3D:
	var n: Node3D = taxi.car.node
	return n.global_transform if taxi.manual else n.get_global_transform_interpolated()


func _aim() -> void:
	match shown:
		"in":
			_climb()
		"off":
			cam.global_transform = (_car() * Keyed.pose(SEATED, Vector3(-2, 3.0 + 9.0 * smoothstep(0.0, OFF_S, _t), 0))).orthonormalized()
			black.color.a = smoothstep(OFF_S - DIP, OFF_S, _t)
		"shot":
			var q: Dictionary = SHOTS[shot]
			var u := clampf(_t / float(q.secs), 0.0, 1.0)
			var xf := taxi.global_transform
			if q.get("on", false):
				var n := _car()
				xf = Transform3D(Basis(Vector3.UP, n.basis.get_euler().y), n.origin)
			cam.look_at_from_position(xf * (q.eye[0] as Vector3).lerp(q.eye[1], u), xf * (q.look[0] as Vector3).lerp(q.look[1], u))
			black.color.a = maxf(1.0 - smoothstep(DIP, DIP * 2.5, _t), smoothstep(float(q.secs) - DIP, float(q.secs), _t))
		"inn":
			var eye := INN_EYE.lerp(INN_EYE_TO, smoothstep(0.0, EASE, _t))
			cam.look_at_from_position(taxi.slot_at() * eye, _car() * Vector3(0, 0.8, 0))
