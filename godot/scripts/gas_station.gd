extends "res://scripts/static_collision.gd"
## Hollis Oil and Gas, the gas station at Maplewood Falls' end of the street (blender/gas_station.py, town_map.py places
## it). The only place the wagon's tank fills: park beside the island with the filler (right rear) toward a pump, get
## out, look at the pump and hold E. The nozzle goes into the wagon, the dial counts litres and coins, the gauge rises;
## let go (or the tank fills, or the coins run out) and it hangs the nozzle back up. One coin per 2 L started.
## The model's markers: GasPumpA/B (each pump's foot), GasOutA/B (where its hose leaves it), GasDialA_F/_B and _B_B
## (its dial windows), NoColNozzleA/B (origin at the spout's tip, children GasSpout* up the spout and GasGrip* where the
## hose meets it), NoColHoseA/B (the hanging hose) and GasLight_* (the lamps, lit after dusk like lamp.gd).

const TANK_L := 50.0     ## litres in a full tank (g.carFuel 1.0)
const FLOW := 4.0        ## litres a second: empty to full in about 12 s
const FLOOR := 0.3         ## the shop floor (0.22), and a little over it: the drift at its door is as high
const PER_COIN := 2.0    ## litres a coin buys
const FILLER := Vector3(0.95, 0.815, 1.05)   ## the wagon's filler cap in car space (ahead of the right rear wheel; car +X is its outside)
const HOSE := 2.6        ## how far the hose reaches from the pump to the filler, in metres
const SIDE := {"A": 1.0, "B": -1.0}   ## which way each pump's hose hangs (model x)

var _usable := {}        ## key -> Usable
var _dials := {}         ## key -> [Label3D front, Label3D back]
var _home := {}          ## key -> the nozzle's own transform, in the holster
var _key := ""           ## the pump filling now, "" when none
var _car: Node3D
var _pumped := 0.0       ## litres this fill
var _paid := 0           ## coins this fill
var _start := Vector3.ZERO   ## where the filler was when the fill began (the wagon must not roll off)
var _hose_mi: MeshInstance3D
var _lights: Array[Light3D] = []
var _glow: Array[StandardMaterial3D] = []
var _on := -1
var qa_fills := 0        ## fills finished (the check reads it)
var garage: Garage
var food: FoodCounter    ## the shop's counter, with its menu
var _clerk: TownClerk
var clerk: Guest:        ## Ray behind the register (town life PR 2), null while the keeper is far
	get: return _clerk.body if _clerk else null


func _ready() -> void:
	garage = Garage.new($Model)   # the mechanic in the service bay
	add_child(garage)
	_clerk = TownClerk.new("gas")   # Ray, behind the register, seen through the window (town life PR 2); never closes
	add_child(_clerk)
	var model := $Model
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_name.begins_with("ClearGlass"):   # the shop window: you see the shelves through it (shop.gd)
				var g := m.duplicate() as StandardMaterial3D
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.albedo_color.a = 0.14
				g.roughness = 0.05
				g.metallic_specular = 0.9
				mi.set_surface_override_material(i, g)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif m.resource_name.begins_with("GasTube") or m.resource_name.begins_with("GasLampLit"):   # dark by day
				var g := m.duplicate() as StandardMaterial3D
				mi.set_surface_override_material(i, g)
				_glow.append(g)
	for key in SIDE:
		var at := model.find_child("GasPump" + key, true, false) as Node3D
		var u := Usable.new()
		u.radius = 2.2
		u.pick_radius = 0.45
		u.pick_height = 1.25
		u.depth = 0.7
		u.priority = 1   # over the wagon's "E: drive" when the crosshair is on the pump
		u.label = _prompt.bind(key)
		u.used.connect(_use.bind(key))
		at.add_child(u)
		_usable[key] = u
		var nz := model.find_child("NoColNozzle" + key, true, false) as Node3D
		_home[key] = nz.transform
		_dials[key] = []
		for face in ["F", "B"]:
			var d := model.find_child("GasDial%s_%s" % [key, face], true, false) as Node3D
			var l := Label3D.new()
			l.font = UiStyle.font(UiStyle.PIXEL, 32)
			l.font_size = 32
			l.pixel_size = 0.0016
			l.modulate = Color(1.0, 0.86, 0.55)
			l.outline_size = 0
			l.shaded = false
			l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			l.line_spacing = -6.0
			l.position.z = 0.004
			l.rotation.y = 0.0 if face == "F" else PI   # the back dial faces the house
			d.add_child(l)
			_dials[key].append(l)
		_show(key, 0.0, 0)
	for e in model.find_children("GasLight_*", "", true, false):
		var o := OmniLight3D.new()
		var canopy := String(e.name).begins_with("GasLight_Canopy")
		o.light_color = Color(0.9, 0.96, 1.0) if canopy else Color(1.0, 0.8, 0.55)
		o.light_energy = 1.1 if canopy else 0.8
		o.omni_range = 6.5 if canopy else 4.5
		o.shadow_enabled = false
		e.add_child(o)
		_lights.append(o)
	_shop_inside(model)
	_bare_floor()
	_hose_mi = MeshInstance3D.new()
	_hose_mi.visible = false
	add_child(_hose_mi)
	super()


## No snow through the shop's checkered floor. Its model is one mesh with one material, so the ground map (SnowTrails) cannot
## tell the floor by name as it does in the other shops: this sheet, never drawn, tells it.
func _bare_floor() -> void:
	if SnowTrails.inst == null:
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-4.1, FLOOR, -5.2), Vector3(4.1, FLOOR, -5.2), Vector3(4.1, FLOOR, 0.0), Vector3(-4.1, FLOOR, 0.0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	SnowTrails.inst.add_ground($Model, 0, Color.BLACK, true, m)


## The walk-in shop (gas_station.py gas_shop): the door swings for anyone close, the fluorescent tubes light the room, and
## E at the counter orders off the menu (food_counter.gd): Ray asks, or a voice from the storeroom while he is out.
func _shop_inside(model: Node) -> void:
	var door := model.find_children("ShopDoor*", "", true, false)
	if not door.is_empty():
		var swing := DoorSwing.new(door[0])
		swing.bell = true
		add_child(swing)
	for e in model.find_children("GasShopLight_*", "", true, false):
		var o := OmniLight3D.new()
		o.light_color = Color(0.95, 0.98, 1.0)
		o.light_energy = 0.9
		o.omni_range = 4.2
		o.shadow_enabled = false
		e.add_child(o)
	var spot := model.find_child("GasCounterSpot", true, false) as Node3D
	if spot:
		var u := Usable.new()
		u.radius = 1.4
		u.pick_radius = 0.6
		u.pick_height = 1.1
		food = FoodCounter.new("gas")
		add_child(food)
		u.label = food.prompt
		u.used.connect(func(_p): _serve())
		spot.add_child(u)


func _serve() -> void:
	if clerk == null or food.asked:
		food.use("", "Hollis Oil & Gas", [])
		return
	var C: Dictionary = TownFolk.CLERKS.gas
	var first: bool = int(GameState.g.townMetDay.get(C.key, -1)) != int(GameState.g.night)
	(get_parent().get_node("Life") as TownLife).meet(C.key)
	food.use(C.name, C.role, C.hello if first else C.again)


## The walk-in shop: a door on a hinge that swings, a counter that sells, and the doorway clear to walk through once open
## (a ray at chest height from the forecourt to the aisles hits nothing but the door itself).
func _check_shop() -> String:
	var swing: Array = find_children("*", "DoorSwing", false, false)
	if swing.is_empty():
		return "the gas station's shop door has no DoorSwing"
	var spot := $Model.find_child("GasCounterSpot", true, false) as Node3D
	if spot == null or spot.get_child_count() == 0:
		return "the gas station's counter has no Usable"
	var hinge: Node3D = (swing[0] as DoorSwing).hinge
	hinge.rotation.y = DoorSwing.OPEN
	var q := PhysicsRayQueryParameters3D.create(to_global(Vector3(0.1, 1.2, 1.5)), to_global(Vector3(0.1, 1.2, -1.2)))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and not hinge.is_ancestor_of(hit.collider):
		return "something blocks the gas station's shop door at %s (%s)" % [to_local(hit.position), hit.collider.name]
	print("gas shop ok: the door swings, the counter sells %d things" % food.place.items.size())
	return ""


func _prompt(key: String) -> String:
	if _key != "":
		return ""
	var why := _why(key)
	return why if why != "" else "Hold E: fill up the truck (1 coin per %d L)" % int(PER_COIN)


## Why this pump can't fill the wagon now, or "" if it can.
func _why(key: String) -> String:
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	if car == null or car.driving:
		return ""
	var out := _out(key)
	var f := car.to_global(FILLER)
	if Vector2(f.x - out.x, f.z - out.z).length() > HOSE:
		return "Pull the truck up beside the pump"
	if car.global_basis.x.dot(out - f) < 0.0:
		return "The filler is on the truck's right side: turn it round"
	if absf(car.forward_speed()) > 0.3:
		return ""
	if _fuel() >= 0.995:
		return "The tank is full"
	if int(GameState.g.get("coins", 0)) < 1:
		return "Not enough coins for gas"
	return ""


func _out(key: String) -> Vector3:
	return ($Model.find_child("GasOut" + key, true, false) as Node3D).global_position


func _use(_p: Node3D, key: String) -> void:
	if _key != "" or _why(key) != "":
		return
	if not Usable.held():
		get_tree().call_group("hud", "note", "Hold E or left click to pump")
		return
	_key = key
	_car = get_tree().get_first_node_in_group("player_car") as Node3D
	_pumped = 0.0
	_paid = 0
	_start = _car.to_global(FILLER)
	_nozzle_in()
	Sfx.play("crank", _out(key), 0.7)


func _process(dt: float) -> void:
	var on := int(NightSky.sun_direction(NightClock.sky_hour()).y < 0.12)   # lamp.gd ON_BELOW
	if on != _on:
		_on = on
		for l in _lights:
			l.visible = on == 1
		for m in _glow:
			m.emission_enabled = on == 1
	if _key == "":
		return
	var u: Node3D = _usable[_key]
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var room := (1.0 - _fuel()) * TANK_L
	var stop := ""
	if not Usable.held() or not is_instance_valid(_car) or _car.driving:
		stop = "done"
	elif _car.to_global(FILLER).distance_to(_start) > 0.3 or (player and player.global_position.distance_to(u.global_position) > 3.5):
		stop = "done"
	elif room <= 0.001:
		stop = "full"
	if stop == "":
		var l := minf(FLOW * dt, room)
		var due := ceili((_pumped + l) / PER_COIN - 0.0001) - _paid   # coins for each 2 L started: a slow frame can start several
		var have := int(GameState.g.get("coins", 0))
		if due > have:   # only what the last coins buy
			stop = "broke"
			due = have
			l = (_paid + due) * PER_COIN - _pumped
		if due > 0:
			GameState.g["coins"] = have - due
			_paid += due
		var before := _pumped
		_pumped += l
		GameState.g["carFuel"] = minf(1.0, _fuel() + l / TANK_L)
		if int(_pumped) > int(before):
			Sfx.play("lp_lever", _out(_key), 0.5)
		_show(_key, _pumped, _paid)
	if stop != "":
		_finish(stop)


func _finish(why: String) -> void:
	var key := _key
	_key = ""
	_nozzle_home(key)
	Sfx.play("thock", _out(key), 0.8)
	var tail: String = {"full": " The tank is full.", "broke": " Out of coins."}.get(why, "")
	get_tree().call_group("hud", "note", "Filled up: %.1f L for %d coin%s.%s" % [_pumped, _paid, "" if _paid == 1 else "s", tail])
	qa_fills += 1
	GameState.save_game()


func _show(key: String, litres: float, coins: int) -> void:
	for l in _dials[key]:
		(l as Label3D).text = "%5.1f L\n%3d COIN%s" % [litres, coins, " " if coins == 1 else "S"]


## The nozzle into the wagon's filler, spout down into it and the grip up; the hose drawn from the pump to the grip.
func _nozzle_in() -> void:
	var nz := $Model.find_child("NoColNozzle" + _key, true, false) as Node3D
	var out_dir: Vector3 = _car.global_basis.x
	var w := (out_dir + Vector3.UP * 0.6).normalized()   # up the spout, out of the filler pipe
	var spout := nz.find_child("GasSpout*", false, false) as Node3D
	var grip := nz.find_child("GasGrip*", false, false) as Node3D
	var b := nz.global_basis.orthonormalized()
	var g := (b * spout.position).normalized()
	b = Basis(Quaternion(g, w)) * b
	var gv := b * grip.position
	var gp := gv - w * gv.dot(w)
	var up := Vector3.UP - w * w.y
	if gp.length() > 0.001 and up.length() > 0.001:
		b = Basis(w, gp.signed_angle_to(up, w)) * b
	nz.global_transform = Transform3D(b.scaled(nz.global_basis.get_scale()), _car.to_global(FILLER) - out_dir * 0.05)
	_hose(_key, grip.global_position)


func _nozzle_home(key: String) -> void:
	($Model.find_child("NoColNozzle" + key, true, false) as Node3D).transform = _home[key]
	($Model.find_child("NoColHose" + key, true, false) as Node3D).visible = true
	_hose_mi.visible = false


## A hose from the pump to `to` (global), sagging toward the island like the model's: a Bezier tube, 8 sides.
func _hose(key: String, to: Vector3) -> void:
	var still := $Model.find_child("NoColHose" + key, true, false) as MeshInstance3D
	still.visible = false
	var o0 := to_local(_out(key))
	var o3 := to_local(to)
	var c1 := o0 + Vector3(SIDE[key] * 0.3, -0.95, 0)   # the model sits unturned in this node
	var c2 := o3 + Vector3.DOWN * 0.7
	var pts := PackedVector3Array()
	for i in 31:
		var t := i / 30.0
		pts.append(o0.bezier_interpolate(c1, c2, o3, t))
	_hose_mi.mesh = _tube(pts, 0.022, still.get_active_material(0))
	_hose_mi.visible = true


static func _tube(pts: PackedVector3Array, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 8
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := t.cross(Vector3.UP)
		n = (n if n.length() > 0.01 else t.cross(Vector3.RIGHT)).normalized()
		var bn := t.cross(n)
		for k in SEG:
			var a := TAU * k / SEG
			var d := n * cos(a) + bn * sin(a)
			st.set_normal(d)
			st.add_vertex(pts[i] + d * r)
	for i in pts.size() - 1:
		for k in SEG:
			var a := i * SEG + k
			var b := i * SEG + (k + 1) % SEG
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + SEG)
			st.add_index(b)
			st.add_index(b + SEG)
			st.add_index(a + SEG)
	var m := st.commit()
	if mat:
		m.surface_set_material(0, mat)
	return m


## --road --check / --check, parked in town: the station is there with both pumps; the wagon set beside pump A (heading
## east, filler toward the island) settles on the forecourt; holding E there fills it and takes the coins, and letting go
## hangs the nozzle back up. Returns "" or what went wrong; puts the fuel and coins back as they were.
func check(car: Node3D, player: Node3D) -> String:
	var shop := _check_shop()
	if shop != "":
		return shop
	for key in SIDE:
		for n in ["GasPump" + key, "GasOut" + key, "NoColNozzle" + key, "NoColHose" + key, "GasDial%s_F" % key, "GasDial%s_B" % key]:
			if $Model.find_child(n, true, false) == null:
				return "the gas station has no %s" % n
	var fuel0 := _fuel()
	var coins0 := int(GameState.g.get("coins", 0))
	var o := to_local(_out("A"))
	var lane := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))   # car -Z (its nose) to the station's -X: town east
	var at := Vector3(o.x - FILLER.z, 1.0, 5.2)
	car.global_transform = Transform3D(global_basis * lane, to_global(at))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	for _k in 90:
		await get_tree().physics_frame
	var sat := to_local(car.global_position)
	if sat.y < -0.3 or sat.y > 1.2 or car.global_basis.y.y < 0.97 or Vector2(sat.x - at.x, sat.z - at.z).length() > 0.4:
		return "the wagon beside pump A did not sit on the forecourt (at %s, up %.2f)" % [sat, car.global_basis.y.y]
	player.global_position = to_global(Vector3(o.x + 0.6, 0.6, 4.0))
	GameState.g["carFuel"] = 0.3
	GameState.g["coins"] = 100
	if _why("A") != "":
		return "pump A would not fill the wagon parked beside it: \"%s\"" % _why("A")
	Input.action_press("interact")
	(_usable["A"] as Usable).interact(player)
	if _key != "A":
		Input.action_release("interact")
		return "holding E on pump A did not start filling"
	var nz := $Model.find_child("NoColNozzleA", true, false) as Node3D
	var gap := nz.global_position.distance_to(car.to_global(FILLER))
	_process(0.6)   # one slow frame: 2.4 L at once is two coins
	await get_tree().create_timer(1.5).timeout   # real seconds: headless frames run fast
	Input.action_release("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	var got := (_fuel() - 0.3) * TANK_L
	var paid := 100 - int(GameState.g.coins)
	var home := nz.transform.is_equal_approx(_home["A"])
	GameState.g["carFuel"] = fuel0
	GameState.g["coins"] = coins0
	if gap > 0.12:
		return "the nozzle went %.2f m from the wagon's filler" % gap
	if got < 2.0 or paid != ceili(got / PER_COIN - 0.0001):
		return "the pump gave %.1f L for %d coins (one coin per %d L started)" % [got, paid, int(PER_COIN)]
	if _key != "" or not home or _hose_mi.visible:
		return "letting go of E did not hang the nozzle back up"
	var bay: String = await garage.check(car, player)
	if bay != "":
		return bay
	print("gas ok: %.1f L for %d coins at pump A, the nozzle %.2f m from the filler" % [got, paid, gap])
	return ""


static func _fuel() -> float:   # drive_car.gd fuel()
	return float(GameState.g.get("carFuel", 1.0))
