class_name CarCat
extends Cat
## Biscuit rides along (Kevin's pick, 2026-12-13). Carry her out to the keeper's car and press E beside it: she hops in and
## curls up on the passenger seat (car_cabin.py `CatSeat`), or on the folded blanket on the back seat while a hitchhiker
## rides up front. She stays in the car from scene to scene (`GameState.g.carCat`), asleep while it moves, sitting up to look
## out when it stops; P pets her from the driver's seat (purr, a nuzzle). Getting out at the mountain inn she hops down and
## trots back inside: the inn's own Biscuit (cat.gd) comes back to her spot, and is hidden while she is out riding.
## Her body is Biscuit's own rig (cat_rig.gd): this is a Cat with only the parts the rig reads, none of her inn brain.

const SEAT := Vector3(0.36, 0.82, 0.34)      ## car-local fallback for CatSeat
const BACK := Vector3(0.0, 0.94, 0.5)       ## car-local: the padded lid of the armrest between the seats, while a rider has hers
const SCALE := 0.85                          ## the passenger seat is a little smaller than the inn's rug
const BOARD_R := 3.2                         ## m from the car the keeper can be to put her in

var car: VehicleBody3D
var _seat := SEAT
var _sit_t := 0.0
var _nap := 0.0


## cat.gd `_input`, while she is in your arms: E beside the keeper's car (parked) puts her in it. True if she went in.
static func try_board(c: Cat) -> bool:
	if not can_board(c):
		return false
	c.carried = false
	c.n.handsFree = c._hands_were_free
	board(c, c.get_tree().get_first_node_in_group("player_car") as VehicleBody3D)
	return true


static func board(c: Cat, car: VehicleBody3D) -> void:
	if c.perched:   # off your shoulder as you get in
		c._off_shoulder()
	GameState.g["carCat"] = true
	_hide_inn_cat(c)
	Sfx.play("mrrp", car.global_position)
	c.toast(c.cat_name() + " hops into the car and curls up on the passenger seat. She's coming along.")
	GameState.save_game()


static func can_board(c: Cat) -> bool:
	var car := c.get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	var pl := c.get_tree().get_first_node_in_group("player") as Node3D
	return car != null and pl != null and not car.driving and not c.inside() and pl.global_position.distance_to(car.global_position) <= BOARD_R   # not through the cabin wall


static func _hide_inn_cat(c: Node3D) -> void:
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED
	if c.usable:
		c.usable.process_mode = Node.PROCESS_MODE_DISABLED


static func riding() -> bool:
	return bool(GameState.g.get("carCat", false))


func _ready() -> void:
	car = get_parent()
	rig = CatRig.new()
	add_child(rig.root)
	rig.root.scale = Vector3.ONE * SCALE
	var m: Node3D = car.get_node("Model").find_child("CatSeat")
	if m:
		_seat = car.global_transform.affine_inverse() * m.global_position
	pose = "sleep"
	face = PI / 2.0   # nose toward the windscreen
	rotation.y = face
	visible = riding()
	_hide_inn_cat_later.call_deferred()


func _hide_inn_cat_later() -> void:
	if riding():
		for c in get_tree().get_nodes_in_group("cat"):
			if c != self:
				_hide_inn_cat(c)


## The keeper got out: at the inn she goes home.
func on_get_out() -> void:
	if not riding():
		return
	var inn_cat: Cat = null
	for c in get_tree().get_nodes_in_group("cat"):
		if c != self:
			inn_cat = c
	if inn_cat == null:
		toast(cat_name() + " stays curled up in the car.")
		return
	GameState.g["carCat"] = false
	inn_cat.process_mode = Node.PROCESS_MODE_INHERIT
	inn_cat.usable.process_mode = Node.PROCESS_MODE_INHERIT
	inn_cat.visible = true
	inn_cat.place_cat()
	Sfx.play("mrrp", global_position)
	toast(cat_name() + " hops down and trots back inside, tail up.")
	GameState.save_game()


func pet() -> String:
	if not riding() or not car.driving:
		return ""
	pet_t = 2.4
	pose = "loaf"
	_sit_t = 4.0
	Sfx.play("purr", global_position, 0.8)
	return cat_name() + PET_LINES[randi() % PET_LINES.size()]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_P and car.driving and riding() and not GameState.ui_open:
		get_viewport().set_input_as_handled()
		toast(pet())


func _input(_e: InputEvent) -> void:
	pass   # none of the inn cat's E handling


func toast(text: String) -> void:
	if text != "":
		get_tree().call_group("hud", "note", text)


func inside() -> bool:
	return true


func dist_player() -> float:
	return 0.7


func busy() -> bool:
	return false


func look_point() -> Variant:
	return null if pose == "sleep" else global_position + car.global_basis * Vector3(-0.2, 0.35, -2.0)   # out of the windscreen


func _process(dt: float) -> void:
	visible = riding()
	if not visible:
		return
	var rider := get_tree().get_first_node_in_group("road_lift")
	var up_front: bool = rider == null or not (rider.get("state") in ["board", "ride"])
	position = (_seat if up_front else BACK)
	var moving := absf(car.forward_speed()) > 1.0
	_sit_t -= dt
	pet_t = maxf(pet_t - dt, 0.0)
	if moving and _sit_t <= 0.0:
		pose = "sleep"
	elif not moving and pose == "sleep":
		_nap += dt
		if _nap > 3.0:   # the car stopped a while: she sits up to see where you are
			_nap = 0.0
			pose = "loaf"
			_sit_t = 6.0
	rotation.y = face
	rig.animate(self, dt, Time.get_ticks_msec() / 1000.0, false, -1.0, 0.0, true)
