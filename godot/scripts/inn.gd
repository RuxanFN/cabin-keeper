extends "res://scripts/static_collision.gd"
## The 1.0 cabin standing in as the inn: its shell, porch and front door from cabin.gltf, furnished like the 1.0 game
## (positions from cabin-keeper.html: bed, dining table and chairs, pantry hutch, rug, hearth pot and kettle, the porch woodrack).

const KEEP := ["Cabin_shell", "Cabin_porch", "Item_door"]
## [model, position, yaw, scale]: where the 1.0 game stands each piece
const FURNITURE := [
	["Item_bed", Vector3(3.35, 0, 0.55), 0.0, Vector3.ONE],
	["Item_table", Vector3(-2.75, 0, 1.7), 0.0, Vector3.ONE],
	["Item_chair", Vector3(-2.75, 0, 0.95), 0.0, Vector3.ONE],
	["Item_chair", Vector3(-2.75, 0, 2.45), PI, Vector3.ONE],
	["Item_shelf", Vector3(-3.72, 0, -2.15), 0.0, Vector3.ONE],
	["Item_rug", Vector3(0.05, 0, -1.15), 0.0, Vector3(1.3, 0.45, 0.78)],
	["Item_cauldron", Vector3(0.38, 0.55, -2.5), 0.0, Vector3.ONE],
	["Item_kettle", Vector3(-1.02, 0.14, -2.18), 0.5, Vector3.ONE],
	["Item_woodrack", Vector3(-3.1, 0, 4.55), 0.0, Vector3(1.06, 1, 1.18)],
]
const MARKERS := ["Flame", "Wax", "Brass", "MugA", "MugB"]   ## hidden table pieces the 1.0 game swaps for real candles and mugs
const DOOR_HINGE := Vector3(1.45, 0, 3.08)   ## DOOR in cabin-keeper.html: centre x 2.0, width 1.1, front wall z 3.08
const INSIDE := Vector3(2, 0, 1.0)           ## where a guest heads once through the door, in the inn's own space


func _ready() -> void:
	var model := $Model
	var pieces := {}
	for c in model.get_children():
		if String(c.name) in FURNITURE.map(func(f): return f[0]):
			pieces[String(c.name)] = c
		elif String(c.name) not in KEEP:
			c.free()
	for f in FURNITURE:
		var src: Node3D = pieces[f[0]]
		var piece: Node3D = src.duplicate()   # a chair is used twice
		piece.transform = Transform3D(Basis(Vector3.UP, f[2]).scaled(f[3]), f[1])
		model.add_child(piece)
		for m in piece.find_children("*", "MeshInstance3D", true, false):
			var mat := (m as MeshInstance3D).mesh.surface_get_material(0) if (m as MeshInstance3D).mesh else null
			if mat and mat.resource_name in MARKERS:
				m.visible = false
	for src in pieces.values():
		src.free()
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = DOOR_HINGE
	model.add_child(hinge)
	model.get_node("Item_door").reparent(hinge, false)
	add_child(DoorSwing.new(hinge))
	super()
	var use := preload("res://scripts/inn_use.gd").new()
	use.name = "Use"
	add_child(use)


func inside() -> Vector3:
	return to_global(INSIDE)
