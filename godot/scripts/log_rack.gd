class_name LogRack
extends Usable
## The firewood holder by the hearth (Christian, 2027-01-01): it starts empty, you fill it from your hands and take from it, one piece after the
## other while you hold the button. Each is the very piece you hold (LogToss.piece), a birch one a birch. `n.rack` is what stands in it, the
## lowest first: 1 a birch piece, 0 any other.

const MOST := 20
const PER_ROW := 3
const ROW := 0.081          ## m, one row over the next
const FLOOR := 0.074        ## the tray, over the cabin's floor (build_clay_props.py logholder)
const AT := Vector3(1.86, 0, -2.78)         ## where the stove will stand, ...
const AT_STOVE := Vector3(2.62, 0, -2.78)   ## ... and beside it once it does (both in InnDress.PLACES)
const GRACE := 0.35         ## s you may look past it before the rest stays where it is

var _pieces: Array[Node3D] = []
var _shown := []
var _taking := false        ## which way the pieces go, until you turn from it
var _going := false         ## the button is still down
var _off := 0.0             ## s since you last looked at it
var _coming := 0            ## 1 while the top piece is still in your hand, on its way


func _ready() -> void:
	super()
	radius = 1.7
	pick_radius = 0.42
	pick_height = 0.45
	hold = true
	label = _say
	used.connect(func(_p):
		_move()
		_going = true)
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


static func rack() -> Array:
	if not GameState.n.get("rack") is Array:
		GameState.n["rack"] = []
	return GameState.n.rack


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func _can_add() -> bool:
	var h := _hands()
	return h != null and h.held_key_now() == "wood" and rack().size() < MOST


func _can_take() -> bool:
	return not rack().is_empty() and int(GameState.n.get("wood", 0)) < Chopping.wood_cap()


func _say() -> String:
	if WakeState.asleep():
		return ""
	var h := _hands()
	var full := h != null and h.held_key_now() == "wood"
	if _can_add() and not (_taking and _can_take()):
		return "Hold E: add logs (%d of %d)" % [rack().size(), MOST]
	if _can_take() and (_taking or not full):
		return "Hold E: take logs (%d)" % rack().size()
	if full:
		return "The holder is full"
	return "Your arms are full" if not rack().is_empty() else "Firewood goes here"


## One piece over, the way the prompt says.
func _move() -> void:
	var h := _hands()
	if h == null or HandMove.running > 0 or WakeState.asleep():
		return
	var add := _can_add() and not (_taking and _can_take())
	if not add and not _can_take() or _going and add == _taking:   # held on with nothing left to move: it stops, it does not turn round
		_going = false
		return
	_taking = not add
	if add:
		_add(h)
	else:
		_take(h)


## Out of your hand as it is, and into its place from there.
class Put extends LogToss:
	func _swing(t: float) -> Transform3D:   # straight ahead: neither the hand nor the log in it turns (Christian, 2027-01-02)
		return Transform3D(from.basis, from.origin + Vector3(-0.10, 0.03, -0.26) * smoothstep(0.0, BACK + THROW, t))


func _add(h: Hands) -> void:
	var slot := rack().size()
	var toss := Put.new()
	toss.hands = h
	toss.pace = 1.6
	toss.rigid = true
	toss.spin = 0.0
	toss.from = LogToss.held(h)
	toss._model = LogToss.piece()
	toss._log = LogToss.piece()
	toss.to = func(): return global_transform * lie(slot)
	rack().append(1 if Chopping.use_one() else 0)   # counted from now on, so a save on the way loses nothing; seen when it lies there
	_coming = 1
	toss.landed.connect(func():
		_coming = 0
		show_logs())
	toss.was = h.hand_off()
	h.view_root().add_child(toss)


## The left mitten closes on the top piece and draws it toward you, just as it lay, down out of the picture, and the right one goes on holding
## what it has.
func _take(h: Hands) -> void:
	var slot := rack().size() - 1
	var birch: bool = int(rack()[slot]) == 1
	var n := GameState.n
	var there := HandMove.world(func(): return global_transform * lie(slot))
	var at := {"x": there.call()}
	HandMove.go(h, LogToss.piece(birch), func(): return at.x if at.has("held") else there.call(),
		func(): return Transform3D((at.x as Transform3D).basis, Vector3(-0.26, -0.80, -0.42)),
		{"at": LogToss.PALM, "along": Vector3.RIGHT, "pose": "log", "left": true, "steady": ((HandMove.SHOULDER * Vector3(-1, 1, 1) - (at.x as Transform3D).origin) * Vector3(-1, 1, 1)).normalized(), "arc": 0.05,
		"out_t": 0.18, "move_t": 0.30, "back_t": 0.02,
		"taken": func():
			at.x = there.call()
			at.held = true
			if is_same(GameState.n, n):
				rack().pop_back()
				n["wood"] = int(n.wood) + 1
				n["birchWood"] = int(n.get("birchWood", 0)) + (1 if birch else 0)
				h._last_inv = h.inv_items()   # it comes to hand when it is out of the picture
				Sfx.play("pickup", global_position)
				show_logs(),
		"put": func():
			if is_same(GameState.n, n):
				h.select_slot("wood")})


func _process(dt: float) -> void:
	position = AT_STOVE if GameState.has_up("stove") else AT
	if HandMove.running == 0:
		_coming = 0   # a move broken off (HandMove.cancel)
	if _shown != _lying():
		show_logs()
	_off = 0.0 if _aimed() else _off + dt
	if HandMove.running > 0:
		return
	if _off > GRACE:
		_taking = false
		_going = false
	if _going and not Usable.held() or GameState.ui_open:
		_going = false
	if _going:
		_move()


## Are you still at it and looking there? (Your hands on their way show no prompt, so Player._target can't say.)
func _aimed() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or p.global_position.distance_to(global_position) > radius * REACH:
		return false
	var rel: Vector3 = pick_point() - p.cam.global_position
	var along := rel.dot(-p.cam.global_basis.z)
	return along > 0.0 and (rel + p.cam.global_basis.z * along).length() < pick_reach(along)


## How piece `i` lies: rows of three from front to back, its bark up, each a little askew.
static func lie(i: int) -> Transform3D:
	var row := i / PER_ROW
	var skew := sin(i * 2.4) * 0.05
	return Transform3D(Basis(Vector3.UP, PI / 2.0 + skew), Vector3((i % PER_ROW - 1) * 0.137 + sin(row * 1.9) * 0.006, FLOOR + row * ROW, 0.055 + sin(i * 4.1) * 0.008))


func _lying() -> Array:
	return rack().slice(0, maxi(0, rack().size() - _coming))


## The pieces as `n.rack` has them.
func show_logs() -> void:
	var want := _lying()
	while _pieces.size() > want.size():
		_pieces.pop_back().queue_free()
	for i in want.size():
		if i < _pieces.size():
			if int(_shown[i]) == int(want[i]):
				continue
			_pieces[i].queue_free()
		var m := LogToss.piece(int(want[i]) == 1)
		m.transform = lie(i)
		add_child(m)
		if i < _pieces.size():
			_pieces[i] = m
		else:
			_pieces.append(m)
	_shown = want.duplicate()
