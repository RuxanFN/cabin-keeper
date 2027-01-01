class_name AmbientLife
extends Node
## The small sounds of the world around the keeper (Kevin, 2026-12-31): the inn's lamps, guests and mouse, the woods and the sky, the
## rivers, the wires along the road, what goes on in the town's shops, and the drip of the mine and the cellar. mountain_inn.gd adds one.
## Beds (`Sfx.bed`) go on for as long as they are asked for; the rest come by themselves, each on a clock of its own (`_due`).
## Elsewhere: the clock's tick (sky.gd), snow off the roof (roof_snow.gd), shovels round the corner (town_chores.gd).
## Every sound is a recording (tools/pad_sounds/sounds.py AMBIENT). Check: `--inn --check --only ambient` (check_ambient.gd).

const WATER_NEAR := 36.0    ## m the rivers are heard from
const WIRES_NEAR := 13.0
const SHOP := preload("res://scripts/shop.gd")
const COOLER := Vector3(3.5, 1.2, -2.8)     ## in the grocery (build_grocery_inside.py KX, KYS)
const PUPPIES := Vector3(-.55, .4, -4.0)    ## in the pet shop (build_pets_inside.py PENS)
const ROOMS := {                            ## shop.gd kind -> [sound, least and most seconds between]
	"library": [["book_page", 7.0, 18.0], ["library_cough", 40.0, 90.0]],
	"pets": [["puppy", 7.0, 20.0], ["puppy_whine", 18.0, 45.0]],
	"diner": [["cutlery", 5.0, 14.0], ["cup_saucer", 9.0, 24.0]],
	"cafe": [["cup_saucer", 6.0, 16.0], ["cutlery", 14.0, 30.0]],
}

static var poles: Array = []   ## the road's telephone poles, as the meshes they are drawn in (mountain_road.gd)

var _in := {}              ## sound -> s until it comes
var _spots := {}           ## a mesh's id -> points spread over it, world
var _look_in := 0.0
var _water = null          ## the nearest open water and pole; null with none near
var _pole = null
var _shop: Node3D
var _fire := -1.0
var _stove := 0.0          ## s the hob goes on ticking
var _geese_day := -1


func _init() -> void:
	name = "AmbientLife"


func _process(dt: float) -> void:
	tick(dt)


## Where the keeper is, as far as sounds go: "" when there is nothing to hear yet.
func place() -> String:
	if not GameState.n.get("live", false) or get_viewport().get_camera_3d() == null:
		return ""
	if CrystalMine.inst and is_instance_valid(CrystalMine.inst) and CrystalMine.inst.is_inside_tree() and CrystalMine.inst.is_down():
		return "mine"
	if Cellar.inst and is_instance_valid(Cellar.inst) and Cellar.inst.down:
		return "cellar"
	if not Sfx._outside():
		return "inn"
	if Sfx._roofed:
		return "shop"
	return "car" if SkyLook.sheltered else "out"


func tick(dt: float) -> void:
	var where := place()
	if where == "":
		return
	var cam := get_viewport().get_camera_3d().global_position
	match where:
		"inn": _inn(dt, cam)
		"cellar": _cellar(dt)
		"mine": _mine(dt, cam)
		"shop": _room(dt, cam)
		"out": _outdoors(dt, cam)


## True once every `least` to `most` seconds, counted only while it is asked. Nothing comes while a menu is up.
func _due(k: String, dt: float, least: float, most: float) -> bool:
	if GameState.ui_open:
		return false
	if not _in.has(k):
		_in[k] = randf_range(least * 0.3, most)
	_in[k] -= dt
	if _in[k] > 0.0:
		return false
	_in[k] = randf_range(least, most)
	return true


func _guests() -> Array:
	return get_tree().get_nodes_in_group("guests").filter(func(g): return g is Guest and g.state in ["sitting", "fed", "asleep"])


# ---------------------------------------------------------------- the inn

func _inn(dt: float, cam: Vector3) -> void:
	var n: Dictionary = GameState.n
	var inn := Sfx._inn()
	if NightEvents.power_on():   # you notice it when the power goes and it stops
		Sfx.bed("lamps", cam, 0.5)
	var fire := float(n.get("fire", 0.0))
	if _fire >= 0.0 and fire > _fire + 5.0:
		_stove = 45.0   # just fed: the iron warms up
	_fire = fire
	_stove -= dt
	if (_stove > 0.0 or fire > 3.0 and fire < 30.0) and _due("stove_tick", dt, 6.0, 16.0):
		Sfx.play("stove_tick", inn.to_global(Vector3(-0.9, 1.0, -2.4)), 0.7)
	for g: Guest in _guests():
		if g.in_loft and g.state == "asleep":
			if _due("above_bed", dt, 35.0, 90.0):
				Sfx.play("above_bed", g.head.global_position, 0.8)
			if _due("above_cough", dt, 90.0, 220.0):
				Sfx.play("above_cough", g.head.global_position, 0.7)
	if Fire.storm() < 0.7 and _due("mouse_wall", dt, 200.0, 420.0):
		var at := inn.to_global(Vector3(-3.7 if randf() < 0.5 else 3.7, 0.15, randf_range(-2.0, 2.0)))
		Sfx.play("mouse_wall", at, 0.8)
		get_tree().call_group("cat", "hear", at)


func _cellar(dt: float) -> void:
	var c := Cellar.inst
	var ear := get_viewport().get_camera_3d()
	if ear and c.to_local(ear.global_position).x < -6.0:   # out along the tunnel
		Sfx.bed("cave", ear.global_position, 0.45)
		if _due("cave_drip", dt, 3.0, 9.0):
			Sfx.play("cave_drip", ear.global_position + _round(4.0, 10.0) + Vector3.DOWN, 0.8, 1.0, "SFX", 5.0)
		return
	if _due("cellar_drip", dt, 4.0, 13.0):
		Sfx.play("cellar_drip", c.to_global(Vector3(randf_range(-3.4, 0.2), Cellar.FLOOR, randf_range(-1.0, 1.8))), 0.8)
	if _due("cask", dt, 18.0, 45.0):
		Sfx.play("cask_creak", c.to_global(Vector3(Cellar.CASKS.pick_random(), Cellar.FLOOR + 0.6, Cellar.CASK_Z)), 0.8, 0.75)
	var over := _guests()   # their floor is your ceiling
	if over.any(func(g): return g.state != "asleep") and _due("above_steps", dt, 14.0, 34.0):
		Sfx.play("above_steps", c.to_global(Vector3(randf_range(-2.5, 1.5), 0.2, randf_range(-1.5, 1.5))), 0.9)
	if over.any(func(g): return g.state == "asleep") and _due("above_bed", dt, 35.0, 90.0):
		Sfx.play("above_bed", c.to_global(Vector3(1.5, 0.4, 0.5)), 0.7)


# ---------------------------------------------------------------- the mine

func _mine(dt: float, cam: Vector3) -> void:
	Sfx.bed("cave", cam, 0.6)
	if _due("cave_drip", dt, 3.0, 9.0):
		Sfx.play("cave_drip", cam + _round(6.0, 14.0) + Vector3.DOWN, 0.9, 1.0, "SFX", 6.0)
	if _due("crystal_chime", dt, 8.0, 20.0):
		var near := CrystalMine.inst.mining.veins.filter(func(v): return not v.left.is_empty() and v.node.global_position.distance_to(cam) < 16.0)
		if not near.is_empty():
			Sfx.play("crystal_chime", near.pick_random().node.global_position + Vector3.UP * 0.6, 0.7, [0.89, 1.0, 1.12, 1.335].pick_random())


# ---------------------------------------------------------------- the shops

func _room(dt: float, cam: Vector3) -> void:
	_look_in -= dt
	if _look_in <= 0.0 or not is_instance_valid(_shop):
		_look_in = 0.5
		_shop = null
		var best := 14.0
		for s in get_tree().get_nodes_in_group("interactables"):
			if s is SHOP and s.is_inside_tree() and s.to_global(s.counter).distance_to(cam) < best:
				best = s.to_global(s.counter).distance_to(cam)
				_shop = s
	if _shop == null:
		return
	if _shop.kind == "grocery":   # it hums after closing too
		Sfx.bed("fridge", _shop.to_global(COOLER), 0.7)
	if not _shop.open_now():
		return
	for r: Array in ROOMS.get(_shop.kind, []):
		if _due(r[0], dt, r[1], r[2]):
			var at: Vector3 = _shop.to_global(PUPPIES) if _shop.kind == "pets" else cam + _round(3.0, 5.5) + Vector3.DOWN * 0.6
			Sfx.play(r[0], at, 0.8)


# ---------------------------------------------------------------- out of doors

## What may be heard outside at hour `h` (6 to 30) in this weather: sound -> [least, most seconds between].
static func outdoors(h: float, ev: String, storm: float, town: bool) -> Dictionary:
	var out := {}
	if storm > 0.7 or ev in ["blizzard", "wind"]:
		return out   # nobody is about, and nothing would carry
	var day := h >= 7.0 and h < 17.5
	if day:
		out["raven"] = [40.0, 100.0]
		if not town:
			out["woodpecker"] = [50.0, 120.0]
	if h >= 15.5 and h < 18.5:
		out["geese"] = [30.0, 150.0]
	if h >= 28.5 or h < 8.0:
		out["plow_far"] = [90.0, 200.0]
	if ev in ["clear", "coldsnap"] and h >= 20.0 and h < 29.5:
		out["ice_sing"] = [45.0, 110.0]
	return out


func _outdoors(dt: float, cam: Vector3) -> void:
	var ev := str(GameState.n.get("event", ""))
	var storm := Fire.storm()
	if SkyLook.aurora > 0.05 and _due("aurora", dt, 3.5, 9.0):   # each tone rings 8 s and more: they run into one another
		Sfx.play("crystal_chime", cam + _round(8.0, 12.0) + Vector3.UP * 10.0, SkyLook.aurora * 0.5, [0.5, 0.56, 0.67, 0.75].pick_random(), "Ambience", 12.0)
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = 0.4
		_water = _nearest(Shallows._in.map(func(w): return w[0]), cam, WATER_NEAR, 3.0)
		_pole = _nearest(poles, cam, WIRES_NEAR, 6.0)
	if _water != null:
		Sfx.bed("river", _water, 0.8, 4.0, "Ambience")
	if _pole != null:
		Sfx.bed("lamps", _pole, 0.9, 3.0, "Ambience")
	var can := outdoors(NightClock.sky_hour(), ev, storm, Sfx._in_town())
	for k: String in can:
		if k == "geese" and _geese_day == int(GameState.g.night):
			continue   # one flock an evening
		if _due(k, dt, can[k][0], can[k][1]):
			_sound(k, cam)


func _sound(k: String, cam: Vector3) -> void:
	match k:
		"geese":
			_geese_day = int(GameState.g.night)
			Sfx.play(k, null, 0.8, 1.0, "Ambience")
		"plow_far":
			Sfx.play(k, null, 0.6, 1.0, "Ambience")
		"ice_sing":   # the inn's pond, or whichever ice lies nearest out there
			var inn := Sfx._inn()
			var pond := inn.to_global(Vector3(Pond.C.x, 0, Pond.C.y)) if inn else cam
			Sfx.play(k, pond if pond.distance_to(cam) < 60.0 else cam + _round(30.0, 40.0), 0.9, 1.0, "Ambience", 30.0)
		_:
			Sfx.play(k, cam + _round(25.0, 40.0) + Vector3.UP * 9.0, 0.9, 1.0, "Ambience", 25.0)


static func _round(least: float, most: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(least, most)


## The nearest point of these meshes to `from`, null when none is within `reach`. A mesh is read once, when first come near.
func _nearest(meshes: Array, from: Vector3, reach: float, cell: float) -> Variant:
	var best := reach
	var found = null
	for mi in meshes:
		if not is_instance_valid(mi) or not mi.is_inside_tree():
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if not box.grow(reach).has_point(from):
			continue
		var id: int = mi.get_instance_id()
		if not _spots.has(id):
			var cells := {}
			for v: Vector3 in mi.mesh.get_faces():
				var p: Vector3 = mi.global_transform * v
				cells[Vector2i(floori(p.x / cell), floori(p.z / cell))] = p
			_spots[id] = cells.values()
		for p: Vector3 in _spots[id]:
			if p.distance_to(from) < best:
				best = p.distance_to(from)
				found = p
	return found
