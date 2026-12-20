class_name TownHome
extends Node3D
## People at home behind their front windows (docs/superpowers/specs/2026-12-19-town-homes-design.md; data/town_homes.gd).
## A child of TownLife, in town space. TownLife asks `runs` for each person: while they are home, or still on their way out
## of the room, they are ours, and go back to it with TownLife.adopt once outside. Bodies are only there while the keeper
## is near, and never appear in a room in view. The house's collider is still one box, so the keeper can't walk in.

const FLOOR := 0.35     ## the room's floor over the house's origin (town_map.py FND)
const HOUSE_Y := 0.12   ## town_map.py places every building here
const OPEN := 1.5       ## radians into the house, as DoorSwing's

var rooms := {}    ## house -> {xf, root, door, inner, lamp, mesh, lit, clear}
var inside := {}   ## key -> {body, house, todo, idle, door, spot, out_y, sit_k}
var _upstairs := {}

@onready var life := get_parent() as TownLife


func _ready() -> void:
	_build.call_deferred()


## The furniture, lamp and fire of every home, hung where its house stands (town_layout.json).
func _build() -> void:
	var town := life.get_parent()
	var libs := {}
	for l in ["cabin", "furniture", "decor"]:
		libs[l] = (load("res://assets/models/%s.gltf" % l) as PackedScene).instantiate()
	for b in town.layout.get("buildings", []):
		var house := String(b.key)
		if not TownHomes.HOUSES.has(house):
			continue
		var basis := Basis(Vector3.UP, float(b.yaw))
		var xf := Transform3D(basis, Vector3(float(b.x), HOUSE_Y, float(b.z)) + basis.z * float(b.d) / 2.0)
		var mesh := town.find_child("Bld_%sMesh" % house, true, false) as MeshInstance3D
		var door := mesh.get_parent().find_child("HomeDoor*", false, false) as Node3D if mesh else null
		var inner := mesh.get_parent().find_child("HomeInner", false, false) as Node3D if mesh else null
		if mesh == null or door == null or inner == null:
			push_error("town home: %s has no hollow model (rebuild the town)" % house)
			continue
		var L: Dictionary = TownHomes.LAYOUTS[TownHomes.HOUSES[house]]
		var root := Node3D.new()
		root.name = "Room_" + house
		root.transform = xf.translated_local(Vector3(0, FLOOR, 0))
		add_child(root)
		for t in L.things:
			_thing(libs, root, t[0], t[1], t[2], Vector3.ONE * float(t[3]))
		for x in L.curtains:   # the model is made for a 1.3 m window
			var c := _thing(libs, root, "decor:Decor_curtains", Vector3(x, 2.17, -0.2), PI, Vector3(1.5 / 1.3, 1.06, 1.0))
			for side in ["CurtL", "CurtR"]:   # drawn back while someone is up
				(c.find_child(side, true, false) as Node3D).scale.x = 0.27
		var lamp := Node3D.new()
		root.add_child(lamp)
		_light(lamp, L.lamp + Vector3(-0.15, 1.45, 0), Color(1.0, 0.82, 0.55), 1.3, 4.8)
		_light(lamp, Vector3(0, 0.6, -2.85), Color("ff8a3d"), 0.7, 3.0)
		_light(lamp, Vector3(-1.4, 2.3, -0.9), Color(1.0, 0.82, 0.55), 0.55, 4.0)   # a soft fill: the far chair from the lamp
		var clear: Material = null
		var lit: Material = null
		for mi in door.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(i)
				if m and m.resource_name == "ShopGlass":
					lit = m
		for i in mesh.mesh.get_surface_count():
			var m := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.resource_name == "ClearGlass":
				var g := m.duplicate() as BaseMaterial3D
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.albedo_color.a = 0.14
				g.roughness = 0.05
				g.metallic_specular = 0.9
				clear = g
		rooms[house] = {"xf": xf, "root": root, "door": door, "inner": inner, "lamp": lamp, "mesh": mesh, "lit": lit, "clear": clear}
		_glass(house, "ClearGlass", clear)
		root.visible = false
		lamp.visible = false
	for l in libs.values():
		l.free()


func _thing(libs: Dictionary, parent: Node3D, spec: String, at: Vector3, yaw: float, size: Vector3) -> Node3D:
	var p := spec.split(":")
	var n := (libs[p[0]] as Node).find_child(p[1], true, false).duplicate() as Node3D
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at)
	parent.add_child(n)
	_shadows(n, false)
	if p[1] == "Item_stove":   # the glow in its door
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
				if m and m.resource_name == "StoveGlow":
					var g := m.duplicate() as StandardMaterial3D
					g.emission_enabled = true
					g.emission = Color("FF7A20")
					g.emission_energy_multiplier = 2.4
					mi.set_surface_override_material(i, g)
	return n


## Nothing indoors needs to throw the sun's or moon's shadow (draw calls), and the room's lamps throw none.
func _shadows(root: Node, on: bool) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _light(parent: Node3D, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)


func _glass(house: String, material: String, over: Material) -> void:
	var mi: MeshInstance3D = rooms[house].mesh
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		if m and m.resource_name == material:
			mi.set_surface_override_material(i, over)


func lamp_on(house: String) -> bool:
	return rooms.has(house) and rooms[house].lamp.visible


func upstairs_lit(house: String) -> bool:
	return _upstairs.get(house, false)


## TownLife, each tick for each person on a timetable (`w` is TownFolk.where's): true while this person is ours.
func runs(key: String, f: Dictionary, w: Dictionary) -> bool:
	var house := String(f.home).trim_prefix("home_")
	if not rooms.has(house) or not TownHomes.DAYS.has(key):
		return false
	if inside.has(key):
		return true
	if w.walking or w.place != f.home:
		return false
	var b: Guest = life.bodies.get(key)
	if b != null and is_instance_valid(b):
		if life._st[key].to != f.home or not life._st[key].arrived:
			return false   # still walking up to the door
		_enter(key, house, b)
		return true
	var spot: String = TownHomes.now(key, NightClock.sky_hour())[0]
	if spot != "bed" and _may_appear(house) and (get_tree().get_nodes_in_group("townfolk").size() < TownLife.CAP or life.crowd.give_way()):
		life._spawn(key, w)
		b = life.bodies[key]
		var st := _take(key, house, b)
		_settle(key, st, spot)
		b.position = _seat(house, spot)
		b.rotation.y = _yaw(house, spot)
		b.pose_sit(true, _height(house, spot))
		st.sit_k = 1.0
		st.todo = [["sit"]]
	return true


## The keeper is near enough to see in, and isn't looking at the room right now (or is too far to tell).
func _may_appear(house: String) -> bool:
	var keeper := life._keeper()
	if keeper == null:
		return false
	var xf: Transform3D = rooms[house].xf
	if keeper.global_position.distance_to(life.to_global(xf.origin)) > TownLife.SPAWN:
		return false
	for p in [Vector3(-2.4, 0.4, 0), Vector3(0, 0.4, -2.0), Vector3(2.4, 0.4, 0)]:
		if not life._hidden(life.to_global(xf * p), keeper):
			return false
	return true


## Off the street and ours: no talking, no breath, TownLife forgets them until `adopt`.
func _take(key: String, house: String, b: Guest) -> Dictionary:
	var idle: Dictionary = life._st[key].idle
	life.bodies.erase(key)
	life._st.erase(key)
	b.remove_from_group("walkers")
	var u := b.get_node_or_null("Talk")
	if u:
		u.remove_from_group("interactables")
	b.stand_still()
	_shadows(b, false)
	inside[key] = {"body": b, "house": house, "todo": [], "idle": idle, "door": "", "spot": "", "sit_k": 0.0, "out_y": b.position.y}
	return inside[key]


## At the doorstep: the door, then their chair, or straight on up if it's past bedtime.
func _enter(key: String, house: String, b: Guest) -> void:
	var st := _take(key, house, b)
	var L := _layout(house)
	var spot: String = TownHomes.now(key, NightClock.sky_hour())[0]
	st.todo = [["walk", [Vector3(0, 0, 0.95)]], ["open", "door"]]
	if spot == "bed":
		var seat: String = TownHomes.DAYS[key][0][1]
		st.todo += [["walk", [Vector3(0, 0, -1.3)] + L.to_bed[seat].slice(1)], ["open", "inner"], ["walk", [L.hall]], ["gone"]]
	else:
		_settle(key, st, spot)
		st.todo += [["walk", L.in[spot]], ["sit"]]


func _settle(key: String, st: Dictionary, spot: String) -> void:
	st.spot = spot
	st.act = TownHomes.now(key, NightClock.sky_hour())[1]


func _layout(house: String) -> Dictionary:
	return TownHomes.LAYOUTS[TownHomes.HOUSES[house]]


## Where their hips go: the chair's middle, a little forward.
func _seat(house: String, spot: String) -> Vector3:
	var s: Array = _layout(house).seats[spot]
	return rooms[house].xf * (s[0] + Basis(Vector3.UP, s[1]) * Vector3(0, 0, 0.06) + Vector3(0, FLOOR, 0))


func _yaw(house: String, spot: String) -> float:
	return rooms[house].xf.basis.get_euler().y + _layout(house).seats[spot][1]


func _height(house: String, spot: String) -> float:
	return _layout(house).seats[spot][2]


func _physics_process(dt: float) -> void:
	if rooms.is_empty():
		return
	var keeper := life._keeper()
	var h := NightClock.sky_hour()
	for key in inside.keys():
		var st: Dictionary = inside[key]
		var b: Guest = st.body if is_instance_valid(st.body) else null
		if b == null or (keeper and keeper.global_position.distance_to(b.global_position) > TownLife.FREE):
			if b:
				b.queue_free()
			inside.erase(key)
			continue
		_step(key, st, b, dt, keeper, h)
	for house in rooms:
		_show(house, dt, keeper, h)


func _step(key: String, st: Dictionary, b: Guest, dt: float, keeper: Node3D, h: float) -> void:
	var house: String = st.house
	var room: Dictionary = rooms[house]
	var xf: Transform3D = room.xf
	var todo: Array = st.todo
	var mode := "stand"
	match todo[0][0]:
		"open":
			st.door = todo[0][1]
			b.stand_still()
			if (room[st.door] as Node3D).rotation.y > OPEN - 0.15:
				todo.pop_front()
		"walk":
			mode = "walk"
			if not st.has("walking"):
				b.path = [b.position] + todo[0][1].map(func(p): return xf * (p + Vector3(0, FLOOR, 0)))
				b.walk = null
				st.walking = true
			var done := b.path_walk(dt, TownLife.SPEED * 0.8)
			var z: float = (xf.affine_inverse() * Vector3(b.position.x, xf.origin.y, b.position.z)).z
			b.position.y = lerpf(xf.origin.y + FLOOR, st.out_y, smoothstep(0.0, 0.8, z))   # the step up to the door
			if done:
				b.rise = false
				st.erase("walking")
				todo.pop_front()
				if todo[0][0] != "open":
					st.door = ""
		"sit":
			var seat := _seat(house, st.spot)
			if st.sit_k < 1.0:   # back onto the chair as the knees bend
				if not st.has("from"):
					st.from = b.position
				st.sit_k = minf(1.0, st.sit_k + dt / 0.8)
				var k: float = st.sit_k * st.sit_k * (3.0 - 2.0 * st.sit_k)
				b.position = (st.from as Vector3).lerp(seat, k)
				b.rotation.y = lerp_angle(b.rotation.y, _yaw(house, st.spot), minf(1.0, dt * 6.0))
				b.pose_sit_blend(k, _height(house, st.spot))
				return
			mode = "sit"
			TownHold.give(b, st.idle, TownFolk.PROPS.get(st.act, ""))
			st.idle.cocoa = st.act == "cocoa"
			var f: Dictionary = life._folk[key]
			var w := TownFolk.where(f, h, life.walk_hours)
			var up: bool = TownHomes.now(key, h)[0] == "bed"
			if w.walking or w.place != f.home:
				_rise(st, b, [["walk", [_layout(house).in[st.spot][1], Vector3(0, 0, -1.3), Vector3(0, 0, -0.7)]], ["open", "door"],
					["walk", [Vector3(0, 0, 1.05)]], ["street"]])
			elif up:
				TownHold.give(b, st.idle, "")
				_rise(st, b, [["walk", _layout(house).to_bed[st.spot]], ["open", "inner"], ["walk", [_layout(house).hall]], ["gone"]])
		"street":
			b.stand_still()
			inside.erase(key)
			var u := b.get_node_or_null("Talk")
			if u:
				u.add_to_group("interactables")
			_shadows(b, true)
			life.adopt(key, b)
			life._st[key].idle = st.idle
			return
		"gone":
			b.queue_free()
			inside.erase(key)
			return
	TownIdle.tick(b, st.idle, dt, mode, keeper)


func _rise(st: Dictionary, b: Guest, todo: Array) -> void:
	b.rise = true
	b.rise_h = _height(st.house, st.spot)
	b.walk = null
	st.sit_k = 0.0
	st.erase("from")
	st.todo = todo


## Doors, lamp, panes: by who is in, and how far off the keeper is.
func _show(house: String, dt: float, keeper: Node3D, h: float) -> void:
	var room: Dictionary = rooms[house]
	var open := {}
	var someone := false
	for st in inside.values():
		if st.house == house:
			someone = true
			open[st.door] = true
	for d in ["door", "inner"]:
		var hinge: Node3D = room[d]
		hinge.rotation.y = move_toward(hinge.rotation.y, OPEN if open.has(d) else 0.0, dt * 2.5)
	var near: bool = keeper != null and keeper.global_position.distance_to(life.to_global(room.xf.origin)) < TownLife.SPAWN
	room.root.visible = near
	room.lamp.visible = near and someone
	var awake := false
	var upstairs := false
	for key in TownHomes.DAYS:
		var f: Dictionary = life._folk.get(key, {})
		if f.is_empty() or f.home != "home_" + house:
			continue
		var w := TownFolk.where(f, h, life.walk_hours)
		if not w.walking and w.place == f.home and TownHomes.now(key, h)[0] != "bed":
			awake = true
		var bed := TownHomes.bedtime(key)
		upstairs = upstairs or (h >= bed and h < bed + TownHomes.GLOW)
	# too far off for bodies: the windows glow as every other house's do
	_glass(house, "ClearGlass", room.lit if awake and not near else room.clear)
	_glass(house, "BedDark", room.lit if upstairs else null)
	_upstairs[house] = upstairs
