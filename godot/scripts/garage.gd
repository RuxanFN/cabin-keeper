class_name Garage
extends Node3D
## The mechanic's bay at Hollis Oil and Gas (a child of gas_station.gd; the room and the door's panels are
## blender/gas_station.py): the sectional door runs up for the wagon, or with E when you are on foot, you stop inside and his
## list comes up without getting out (or press E at him on foot). Dell Hollis puts the crash damage right for coins (car_dents.gd) and sells the car's paint, trim and dash
## trinkets (ui/decor_screen.gd, garage mode). Open all night, like the pumps.

const PANELS := 5
const CAR_OPENS := 9.0     ## m from the doorway a driven wagon opens it
const UNDER := 0.8         ## m either side of the door it won't come down on the keeper
const CLEAR := 2.8         ## m of the doorway's middle that a parked wagon holds it open, so it never comes down on her
const SPEED := 1.6         ## m/s the door runs
const INSIDE := Vector2(0.9, 1.3)   ## how far off the spot's middle still counts as parked (across, along)
const WORK := 2.2          ## s the screen is dim while Dell works

var lift := 0.0            ## m the door is up
var clerk: Guest:
	get: return _clerk.body if _clerk else null
var working := false
var keeper_open := false   ## you ran it up with E: it stays up until you run it down, or have been gone from it a while (DoorSwing.AFTER)
var _alone := 0.0
var qa_open := false       ## tools/qa_town.gd holds the door up for its pictures
var _served := false       ## his list has come up for the wagon since it drove in
var _clerk: TownClerk
var _panels: Array = []    ## [node, its height when shut]
var _ph := 0.6             ## a panel's height
var _top := 3.2            ## where the tracks bend in under the ceiling
var _full := 3.0
var _spot: Node3D
var _door := Vector3.ZERO  ## the doorway's middle, in this node's space


func _init(model: Node3D = null) -> void:
	name = "Garage"
	if model == null:
		return
	for i in PANELS:
		var p := model.find_child("NoColGarPanel%d" % i, true, false) as Node3D
		_panels.append([p, p.position])
	_ph = _panels[1][1].y - _panels[0][1].y
	_top = _panels[4][1].y + _ph * 0.7
	_full = _ph * PANELS
	_spot = model.find_child("GarageSpot", true, false)
	_door = _panels[0][1]
	for e in model.find_children("GarageLight_*", "", true, false):
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.85, 0.65)
		o.light_energy = 0.5
		o.omni_range = 5.5
		o.shadow_enabled = false
		e.add_child(o)
	var u := Usable.new()
	u.radius = 2.6
	u.pick_radius = 0.6
	u.pick_height = 1.2
	u.priority = 1   # over the wagon beside them
	u.label = func(): return "" if working or GameState.ui_open or clerk == null else "E: talk"
	u.used.connect(func(_p): talk())
	model.find_child("GarageMechanic", true, false).add_child(u)
	var d := Usable.new()   # the door: aim at any panel, overhead too once it is up
	d.position = _door * Vector3(1, 0, 1)
	d.radius = 2.4
	d.label = func(): return "" if working or _car_holds() else "E: close" if is_up() else "E: open"
	d.used.connect(func(_p): swing())
	for p in _panels:
		d.boxes.append([p[0], _box(p[0])])
	add_child(d)


static func _box(n: Node3D) -> AABB:
	var b := AABB()
	for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		var c := Hands._rel(m, n) * m.get_aabb()
		b = b.merge(c) if b.has_volume() else c
	return b


func is_up() -> bool:
	return lift > _full * 0.5


func swing() -> void:
	keeper_open = not is_up()


func _ready() -> void:
	_clerk = TownClerk.new("garage")
	get_parent().add_child.call_deferred(_clerk)   # it looks for the town two steps up


func _car() -> Node3D:
	return get_tree().get_first_node_in_group("player_car") as Node3D


## The wagon stands in the bay, you in it or not.
func parked() -> bool:
	var car := _car()
	return car != null and absf(car.forward_speed()) <= 0.3 and _in_bay(car)


func _in_bay(car: Node3D, room := 1.0) -> bool:
	var d := _spot.global_transform.affine_inverse() * car.global_position
	return absf(d.x) < INSIDE.x * room and absf(d.z) < INSIDE.y * room and absf(d.y) < 1.5


## At the wheel and stopped in the bay: his list comes up by itself, once each time you drive in.
func _serve() -> void:
	var car := _car()
	if car == null or not car.driving or not _in_bay(car, 1.5):   # well out of it before it may come up again
		_served = false
	elif not _served and parked() and not car._blend and not working and not GameState.ui_open:
		_served = true
		_offer()
	if car:
		var up: bool = car.driving and GameState.ui_open and _in_bay(car)
		if up != car.held:
			car.held = up
			car.step_back(up)


func _car_holds() -> bool:
	var car := _car()
	return car != null and car.global_position.distance_to(to_global(Vector3(_door.x, 0.0, _door.z))) < (CAR_OPENS if car.driving else CLEAR)


func _wanted() -> bool:
	if keeper_open or _car_holds():
		return true
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	if keeper == null or lift == 0.0:
		return false
	var d := to_local(keeper.global_position) - _door
	return absf(d.z) < UNDER and absf(d.x) < 2.5


func _physics_process(dt: float) -> void:
	_serve()
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	_alone = _alone + dt if keeper_open and not _car_holds() and (keeper == null or keeper.global_position.distance_to(to_global(_door)) > 6.0) else 0.0
	keeper_open = keeper_open and _alone < DoorSwing.AFTER
	var to := _full if qa_open or _wanted() else 0.0
	if lift == to:
		return
	if lift == 0.0 or lift == _full:
		Sfx.play("rattle", to_global(_door), 0.6, 0.7)
	lift = move_toward(lift, to, SPEED * dt)
	if lift == to:
		Sfx.play("thud", to_global(_door), 0.4, 0.8)
	for p in _panels:   # up the wall, round the bend, back under the ceiling
		var s: float = p[1].y + lift
		var back := maxf(0.0, s - _top)
		p[0].position = Vector3(p[1].x, minf(s, _top), p[1].z - back)
		p[0].rotation.x = -PI / 2.0 * clampf((s - _top) / _ph + 0.5, 0.0, 1.0)


# --- the mechanic ---------------------------------------------------------------------------------------------------

static func _dents(car: Node3D) -> CarDents:
	for c in car.get_children():
		if c is CarDents:
			return c
	return null


func talk() -> void:
	if working:
		return
	var C: Dictionary = TownFolk.CLERKS.garage
	var life := get_parent().get_parent().get_node_or_null("Life") as TownLife
	var first: bool = int(GameState.g.get("townMetDay", {}).get(C.key, -1)) != int(GameState.g.night)
	if life:
		life.meet(C.key)
	var lines: Array = (C.hello if first else []).duplicate()
	var then := Callable()
	if not parked():
		lines.append("Pull her in, nose first, and hop out. Then we'll have a look.")
		if not SkiHill.has("belt"):
			lines.append("Oh, and there's an old ski lift belt in the back, if you've a use for it.")
			then = _offer
	elif _dents(_car()).cost() == 0:
		lines.append("Not a mark on her. Fancy a new coat, or something for the dash?")
		then = _offer
	else:
		lines.append("Oh, she's had a knock. I can put all of that right.")
		then = _offer
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr and mgr.convo and mgr.convo.start_voice(C.name, C.role, lines, then):
		return
	if then.is_valid():
		then.call()
	else:
		get_tree().call_group("hud", "note", lines[-1])


## What he offers now: his work on the wagon only while it is in the bay.
func wares() -> Array:
	var items: Array = []
	var belt := {"id": "skibelt", "name": "An old ski lift belt", "price": 15, "does": SkiHill.give.bind("belt")}
	if not parked():
		return [] if SkiHill.has("belt") else [belt]
	var cost := _dents(_car()).cost()
	if cost > 0:
		items.append({"id": "repair", "name": "Put her right", "price": cost, "does": repair})
	if get_tree().get_first_node_in_group("decor"):   # the finishes live with the inn's (decor.gd)
		items.append({"id": "looks", "name": "Paint, trim and dash", "price": 0, "does": open_looks})
	if not SkiHill.has("belt"):
		items.append(belt)
	return items


func _offer() -> void:
	get_tree().call_group("hud", "open_shop", "Hollis Garage", wares())


func open_looks() -> DecorScreen:
	var d := get_tree().get_first_node_in_group("decor") as Decor
	var s := DecorScreen.new(d.inn)
	s.garage = true
	add_child(s)
	var car := _car()
	var seated: bool = car != null and car.driving
	if seated:   # the dash is looked at from where you sit
		car.cockpit.set_shown(false)
	s.open(func():
		if seated:
			car.cockpit.set_shown(true)
		GameState.ui_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_served = false)   # at the wheel, back to his list
	return s


## Paid for (hud._buy): the screen dims, tools sound, and she's whole.
func repair() -> void:
	working = true
	GameState.ui_open = true
	_dents(_car()).mend_all()   # paid: mended and saved at once, whatever happens while the screen is dim
	GameState.save_game()
	var layer := CanvasLayer.new()
	layer.layer = 15
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 1.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	add_child(layer)
	var tw := create_tween()
	for i in 4:
		tw.tween_callback(func(): Sfx.play("wrench" if i % 2 == 0 else "thock", _spot.global_position, 0.8, randf_range(0.85, 1.1)))
		tw.tween_interval(WORK / 4.0)
	tw.tween_property(dim, "color:a", 0.0, 0.7)
	tw.tween_callback(func():
		layer.queue_free()
		working = false
		GameState.ui_open = false
		_served = false
		get_tree().call_group("hud", "note", "Good as new. Mind the trees."))


## --road --check (from gas_station.gd check): the door opens for the wagon, it drives in under its own power to the spot
## without a scratch, the door shuts behind it, stays shut for the keeper and opens on E; the repair costs what it should, mends
## everything, and too few coins or a wagon outside change nothing.
func check(car: VehicleBody3D, player: Node3D) -> String:
	var tree := get_tree()
	var d := _dents(car)
	var had: Dictionary = d.levels().duplicate()
	var coins := int(GameState.g.get("coins", 0))
	var was := player.global_position
	var held := NightClock.hold
	NightClock.hold = 16.0   # Dell is at work (at night he's home unless the wagon is damaged)
	var pace := Engine.time_scale
	Engine.time_scale = 1.0   # world.gd checks at 4x; the waits below count ticks
	d.mend_all()
	var spot := _spot.global_position
	var b := _spot.global_basis.orthonormalized()
	player.global_position = spot + b * Vector3(0, 0.3, 30)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(b, spot + b * Vector3(0, 0.5, 30))
	for _k in 130:
		await tree.physics_frame
	var why := "" if lift <= 0.01 else "the garage door stands open (%.2f m) with nobody near" % lift
	var from := spot + b * Vector3(0, 0.45, 7.6)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(b, from)
	d._past.clear()   # put there by hand: not a knock
	var rider := Node3D.new()   # stands in for the keeper, whose body would push the wagon from inside
	add_child(rider)
	var driver = car.player
	car.player = rider
	car.driving = true
	car._engine_on = 1.0   # already started
	for _k in 150:
		await tree.physics_frame
	if why == "" and lift < _full - 0.01:
		why = "the garage door did not open for the wagon (%.2f m up)" % lift
	if why == "":
		Input.action_press("forward")
		for _k in 900:
			await tree.physics_frame
			var z: float = (_spot.global_transform.affine_inverse() * car.global_position).z
			if car.forward_speed() > 2.0 or z < 0.9:
				Input.action_release("forward")
			else:
				Input.action_press("forward")
			if z < 0.5:
				break
		Input.action_release("forward")
		Input.action_press("back")
		for _k in 60:
			await tree.physics_frame
			if car.forward_speed() < 0.2:
				break
		Input.action_release("back")
		for _k in 60:   # stopped, still at the wheel: his list is up
			await tree.physics_frame
		var hud := tree.get_first_node_in_group("hud")
		if why == "" and not (hud._shop.visible and GameState.ui_open and hud._items.any(func(i): return i.id == "looks")):
			why = "stopped in the bay at the wheel (%s from its spot, %.2f m/s) and no list came up" % [_spot.global_transform.affine_inverse() * car.global_position, car.forward_speed()]
		var stood: Vector3 = car.global_position
		Input.action_press("forward")
		for _k in 40:
			await tree.physics_frame
		Input.action_release("forward")
		if why == "" and car.global_position.distance_to(stood) > 0.1:
			why = "the wagon drives off with the garage's list up"
		if why == "" and car.view_fp:
			why = "the garage's list is up over the driver's own view"
		hud.close_shop()
		for _k in 40:
			await tree.physics_frame
		if why == "" and hud._shop.visible:
			why = "the garage's list came up again after Leave"
	car.driving = false
	car.player = driver
	rider.queue_free()
	car.linear_velocity = Vector3.ZERO
	for _k in 60:
		await tree.physics_frame
	if why == "" and not parked():
		why = "the wagon did not get into the garage (%s from its spot)" % (_spot.global_transform.affine_inverse() * car.global_position)
	if why == "" and not d.levels().is_empty():
		why = "driving into the garage marked %s" % d.levels()
	for _k in 130:
		await tree.physics_frame
	if why == "" and lift > 0.01:
		why = "the garage door did not shut behind the parked wagon (%.2f m up)" % lift
	player.global_position = to_global(Vector3(_door.x, 0.6, _door.z + 1.5))
	for _k in 150:
		await tree.physics_frame
	if why == "" and lift > 0.01:
		why = "the garage door opened by itself for the keeper"
	swing()
	for _k in 150:
		await tree.physics_frame
	if why == "" and lift < _full - 0.01:
		why = "the garage door did not open when the keeper pressed E"
	keeper_open = false
	if why == "" and not NpcPrints.under_ceiling(get_world_3d(), clerk.global_position + Vector3.UP * 1.6, [], false):
		why = "it snows in the garage (no ceiling over the mechanic)"
	if why == "":
		why = await _check_repair(car, d)
	GameState.g["dents"] = had
	d._show()
	GameState.g["coins"] = coins
	player.global_position = was
	Engine.time_scale = pace
	NightClock.hold = held
	if why == "":
		print("garage ok: drove in, the door opened and shut, the repair charged and mended")
	return why


func _check_repair(car: Node3D, d: CarDents) -> String:
	var hud := get_tree().get_first_node_in_group("hud")
	for z in ["front", "side_left"]:
		d.levels()[z] = 3 if z == "front" else 1
	d._show()
	GameState.g["coins"] = 15
	_offer()
	hud._buy("Hollis Garage", hud._items[0])
	if d.cost() != 16 or int(GameState.g.coins) != 15:
		return "a 16 coin repair with 15 coins left cost %d, coins %s" % [d.cost(), GameState.g.coins]
	GameState.g["coins"] = 20
	hud._buy("Hollis Garage", hud._items[0])
	if d.cost() != 0 or int(GameState.g.coins) != 4 or not working:
		return "a 16 coin repair from 20 left cost %d, coins %s" % [d.cost(), GameState.g.coins]
	for _k in 1200:
		await get_tree().process_frame
		if not working:
			break
	if working or GameState.ui_open:
		return "the garage never handed the wagon back"
	var at := car.global_position
	car.global_position += Vector3(0, 0, 8)
	var out := parked()
	car.global_position = at
	return "a wagon outside counts as parked in the garage" if out else ""
