extends "res://scripts/static_collision.gd"
## The 1.0 cabin standing in as the inn: its shell, porch and front door from clay_cabin.glb, furnished and decorated like the
## 1.0 game by inn_dress.gd (every piece dressCabin places, at the 1.0 positions).

const KEEP := ["Cabin_shell", "Cabin_porch", "Item_door"]
const FIREBOX := preload("res://assets/models/clay_firebox.glb")   ## the brick and the ash the fire burns in (fire.gd lights it)
const DOOR_HINGE := Vector3(1.45, 0, 3.08)   ## DOOR in cabin-keeper.html: centre x 2.0, width 1.1, front wall z 3.08
const INSIDE := Vector3(2, 0, 1.0)           ## where a guest heads once through the door, in the inn's own space

var dress: InnDress
var is_built := false
var outside_only := false   ## the title: seen from the yard, so nothing to cook with, and none of those scripts (boot.gd)
signal built   ## under a loading screen the build spreads over frames (LoadingScreen.step); the mountain inn waits for it


var _pieces: Array = []   ## [node, owner] under Model, taken out by prepare(true) to come back a few a frame


## The heavy half of the build: the furniture and the colliders. It touches only this branch, so the loading screen runs it
## on a worker thread before the inn is in the tree; a direct launch runs it from _ready. `split`: take the pieces out again,
## so entering the tree is not one long frame.
func prepare(split := false) -> void:
	var model := $Model
	for c in model.get_children():
		if String(c.name) not in KEEP:
			c.free()                           # the model's own loose furniture: InnDress places each piece again
	var hearth := FIREBOX.instantiate()
	var box := hearth.get_node("Cabin_firebox")
	hearth.remove_child(box)
	box.owner = null
	model.add_child(box)
	hearth.free()
	dress = InnDress.new(self, model)
	dress.build(true)                          # pieces that block the keeper, before static_collision builds colliders
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = DOOR_HINGE
	model.add_child(hinge)
	model.get_node("Item_door").reparent(hinge, false)
	var door := DoorSwing.new(hinge)
	door.kind = "door"
	add_child(door)
	if not prebuilt:
		build(self)
		prebuilt = true
	if not outside_only:
		Cellar.cut(model)                      # the hidden trapdoor; the floor's collider, made above, stays whole
	dress.build(false)
	dress.free_libs()
	if split:
		for c in model.get_children():
			_pieces.append([c, c.owner])
			c.owner = null
			model.remove_child(c)


func _ready() -> void:
	if dress == null:
		prepare()
	var t0 := Time.get_ticks_usec()
	for pc in _pieces:
		$Model.add_child(pc[0])
		pc[0].owner = pc[1]
		if Time.get_ticks_usec() - t0 > LoadingScreen.budget(6000):
			await LoadingScreen.step(0.25)
			t0 = Time.get_ticks_usec()
	_pieces.clear()
	for n in dress.settle:
		OutsideProps.settle(n)
	await LoadingScreen.step(0.4)
	var use := preload("res://scripts/inn_use.gd").new()
	use.name = "Use"
	add_child(use)
	if not outside_only:
		add_child(load("res://scripts/vinyl.gd").new())   # the record shelf and the gramophone
	Boot.pump()   # the splash moves on between the pieces (boot.gd)
	var fire := Fire.new()   # port PR 5: hearth, heat, door
	fire.name = "Fire"
	add_child(fire)
	Boot.pump()
	if not outside_only:
		add_child(load("res://scripts/cooking.gd").new())   # pantry, pot and soup (port PR 7)
		add_child(load("res://scripts/cocoa.gd").new())   # kettle, cookies, quilt (port PR 8)
		add_child(load("res://scripts/treats.gd").new())   # skillet, bread, toast, pie, coffee
		add_child(load("res://scripts/cellar.gd").new())   # the bookcase and the secret cellar
		add_child(LogRack.new())   # the firewood holder by the hearth
		add_child(load("res://scripts/tip_jar.gd").new())   # the tip jar on the counter
	await LoadingScreen.step(0.45)
	add_child(Cat.new())   # Biscuit and her kittens (port PR 11)
	Boot.pump()
	add_child(Frost.new())   # frost on the windows and wiping it clear (BUGS C7)
	Boot.pump()
	add_child(Decor.new(self))   # finishes, plants you can move, paintings, curtains (port PR 19)
	Boot.pump()
	is_built = true
	built.emit()


func inside() -> Vector3:
	return to_global(INSIDE)
