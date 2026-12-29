extends "res://scripts/shop.gd"
## Loose Strings, the instrument store (blender/build_music.py, build_music_inside.py): the guitar on the rug is there to be played
## (guitar.gd), whether or not you have bought one at the counter.

const DEMO := Vector3(-2.33, 0.75, -5.45)   ## the demo guitar on its stand (build_music_inside.py), in the shop's own space


func _ready() -> void:
	super()
	var u := Usable.new()
	u.name = "TryGuitar"
	u.radius = 1.9
	u.pick_radius = 0.5
	u.depth = 0.5
	u.position = DEMO
	u.label = func() -> String: return "E: try the guitar" if open_now() else ""
	u.used.connect(func(_p: Node3D) -> void: (get_tree().get_first_node_in_group("guitar") as Guitar).start(true))
	add_child(u)
