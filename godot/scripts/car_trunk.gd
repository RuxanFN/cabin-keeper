class_name CarTrunk
extends Node3D
## The keeper's car's tail door and cargo bay (a child of drive_car, made in its `_ready`). E at the back opens or shuts
## the door (the model's `Gate` pivot swings out on its hinges). With it open, E in the bay puts what you hold in (the axe,
## the shovel, the fishing rod, a log, your firewood) and, with empty hands, takes the last thing out again. They lie on
## the bay floor at the model's TrunkSlot0..3 empties, long things across the car and shrunk to fit. Saved in
## `g.carTrunk` (a list of keys, firewood as "wood:<n>"). A tool in the trunk is neither in your hands nor at its home
## spot (tool_spots.gd and pond.gd ask `away`). The snow brush clipped inside the door is car_brush.gd's.

const OPEN := 1.75               ## rad the door swings out (Godot +Y: away from the hinge side)
const SWING := 0.7               ## s to open or shut
const SLOTS := 4
const FIT := 1.08                ## m, the longest thing laid across the bay
const TOOLS := {"axe": "hasAxe", "shovel": "hasShovel", "rod": "hasRod"}
const MODELS := {"axe": "Item_axe", "shovel": "Item_shovel", "rod": "Item_rod", "log": "Item_log", "wood": "Item_firewood"}

var car: VehicleBody3D
var open := false
var gate: Node3D
var _gate_rest: Basis
var _k := 0.0                    ## 0 shut, 1 open
var _slots: Array[Node3D] = []
var _shown: Array[Node3D] = []


static func items() -> Array:
	return GameState.g.get_or_add("carTrunk", [])


## A tool that is in the trunk: neither in your hands nor at its home spot.
static func away(tool: String) -> bool:
	return tool in items()


func _ready() -> void:
	car = get_parent()
	var model: Node3D = car.get_node("Model")
	gate = model.find_child("Gate")
	if gate:
		_gate_rest = gate.basis
	for i in SLOTS:
		var s: Node3D = model.find_child("TrunkSlot%d" % i)
		if s:
			_slots.append(s)
	var door := Usable.new()
	door.position = Vector3(-0.3, 0.85, 2.02)
	door.radius = 1.6
	door.pick_radius = 0.4
	door.label = func(): return "" if car.driving or GameState.ui_open else ("E: shut the trunk" if open else "E: open the trunk")
	door.used.connect(func(_p): toggle())
	car.add_child.call_deferred(door)
	var bay := Usable.new()
	bay.position = Vector3(0.05, 0.72, 1.62)
	bay.radius = 1.9
	bay.pick_radius = 0.35
	bay.priority = 1   # in front of the door's own point
	bay.label = _bay_label
	bay.used.connect(func(_p): bay_use())
	car.add_child.call_deferred(bay)
	_show.call_deferred()


func toggle() -> void:
	open = not open
	var snd := AudioStreamPlayer3D.new()   # ElevenLabs takes (tools/bake_eleven_car.py); the shut lands as the gate does
	snd.stream = load("res://assets/sfx/car/" + ("trunk_open.wav" if open else "trunk_close.wav"))
	snd.bus = "SFX"
	snd.unit_size = 6.0
	snd.volume_db = -3.0 if open else -1.0
	snd.position = Vector3(0, 0.9, 2.0)
	snd.finished.connect(snd.queue_free)
	car.add_child(snd)
	if open:
		snd.play()
	else:
		get_tree().create_timer(SWING * 0.85).timeout.connect(func(): if is_instance_valid(snd): snd.play())


func _held() -> String:
	var n := GameState.n
	if n.get("handsFree", false):
		return ""
	var k = n.get("sel")
	return k if k is String and (k in TOOLS or k == "log" or k == "wood") else ""


func _bay_label() -> String:
	if not open or car.driving or GameState.ui_open or _k < 0.8:
		return ""
	var h := _held()
	if h != "" and items().size() < SLOTS:
		return "E: put the %s in the trunk" % Hands.NAMES[h].to_lower()
	if h == "" and not items().is_empty():
		return "E: take the %s" % Hands.NAMES[_key(items()[-1])].to_lower()
	if h != "":
		return "The trunk is full"
	return ""


static func _key(e: String) -> String:
	return e.get_slice(":", 0)


func bay_use() -> void:
	var g := GameState.g
	var n := GameState.n
	var h := _held()
	var a := items()
	if h != "" and a.size() < SLOTS:
		if h in TOOLS:
			g[TOOLS[h]] = false
			a.append(h)
		elif h == "log":
			n["log"] = false
			a.append("log")
		else:
			a.append("wood:%d" % int(n.get("wood", 0)))
			n["wood"] = 0
		n["sel"] = null
		n["handsFree"] = true
		Sfx.play("wood", car.global_position + car.global_basis * Vector3(0, 0.6, 1.6), 0.5)
	elif h == "" and not a.is_empty():
		var e: String = a.pop_back()
		var k := _key(e)
		if k in TOOLS:
			g[TOOLS[k]] = true
		elif k == "log":
			n["log"] = true
		else:
			n["wood"] = int(n.get("wood", 0)) + int(e.get_slice(":", 1))
		Sfx.play("pickup", car.global_position + car.global_basis * Vector3(0, 0.6, 1.6), 0.5)
	else:
		return
	GameState.save_game()
	_show()


## Lay what is in the trunk on its slots: each laid flat, its long side across the car, shrunk to fit the bay.
func _show() -> void:
	for o in _shown:
		o.queue_free()
	_shown.clear()
	var a := items()
	for i in mini(a.size(), _slots.size()):
		var m := Hands.clone_item(MODELS[_key(a[i])], _key(a[i]) == "rod")   # the rod is in extras, the rest in items
		if m == null:
			continue
		var box := _box(m)
		var holder := Node3D.new()
		_slots[i].add_child(holder)
		holder.add_child(m)
		var sz := box.size
		# the longest side along +X, then the shortest up
		var b := Basis.IDENTITY
		if sz.z > sz.x and sz.z >= sz.y:
			b = Basis(Vector3.UP, PI / 2.0)
		elif sz.y > sz.x and sz.y >= sz.z:
			b = Basis(Vector3.BACK, PI / 2.0)
		var rb: AABB = Transform3D(b, Vector3.ZERO) * box
		if rb.size.y > rb.size.z:
			b = Basis(Vector3.RIGHT, PI / 2.0) * b
			rb = Transform3D(b, Vector3.ZERO) * box
		var k := minf(1.0, FIT / maxf(rb.size.x, 0.01))
		m.transform = Transform3D(b.scaled(Vector3.ONE * k), Vector3.ZERO)
		var c := rb.get_center() * k
		m.position = -Vector3(c.x, rb.position.y * k, c.z)   # centred on the slot, resting on it
		_shown.append(holder)


static func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = n.global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else _rel(n, mi)
		var b: AABB = xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != root and c is Node3D:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


func _process(dt: float) -> void:
	_k = move_toward(_k, 1.0 if open else 0.0, dt / SWING)
	if gate:
		var e := _k * _k * (3.0 - 2.0 * _k)
		if not open:
			e = 1.0 - pow(1.0 - _k, 2.2)   # shut, it falls to with a little speed
		gate.basis = _gate_rest * Basis(Vector3.UP, OPEN * e)
	if open and car.driving:   # you drove off with it open: it bangs shut on the first bump
		toggle()
