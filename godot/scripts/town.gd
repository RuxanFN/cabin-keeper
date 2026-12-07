extends Node3D
## Maplewood Falls, the town at the end of the mountain road (layout B, Christian's pick): the street the road comes in
## on is the south side of a square, with a road all round it. The grocery, hardware store and record shop face the
## square from the north behind angle parking; the town inn (for sale, buying comes later) faces it from the east, behind
## its own angle parking. world.gd streams this in as a zone (`zone`), placed by the road's TownAt empty.
## Models: build_town.py (Town_square, Town_grocery/hardware/records, Town_inn, Town_forsale, Town_welcome).

## node -> [text, colour, font size]: written on the model's SignText empty in the cream pixel font
const SIGNS := {
	"Grocery": ["GROCERY", Color("#F4E8D4"), 24],
	"Hardware": ["HARDWARE", Color("#F4E8D4"), 24],
	"Records": ["RECORDS", Color("#F4E8D4"), 24],
	"ForSale": ["FOR\nSALE", Color("#B8322E"), 20],
	"Welcome": ["MAPLEWOOD\nFALLS", Color("#F4E8D4"), 30],
}

const YOUNG := [Vector3(-13.9, 0.12, -36.2), Vector3(-6.9, 0.12, -37.8), Vector3(11.4, 0.12, -38.5), Vector3(22.6, 0.12, -22.0),
	Vector3(23.0, 0.12, -4.6), Vector3(-19.4, 0.12, 11.2), Vector3(-16.2, 0.12, 11.8)]

var zone := false   ## set by world.gd
var _dressed := false


## world.gd, on its worker thread before the town is split into pieces: the signs' writing and the square's pine.
func prepare_zone() -> void:
	_dress()


func _ready() -> void:
	if not _dressed:
		_dress()


func _dress() -> void:
	_dressed = true
	for k in SIGNS:
		var at := get_node(k).find_children("SignText*", "", true, false)[0] as Node3D   # Blender suffixes the copies
		var l := Label3D.new()
		l.text = SIGNS[k][0]
		l.font = UiStyle.font(UiStyle.PIXEL, SIGNS[k][2])
		l.font_size = SIGNS[k][2]
		l.pixel_size = 0.01
		l.modulate = SIGNS[k][1]
		l.outline_size = 0
		l.position.z = 0.012   # just proud of the board
		l.shaded = true
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		at.add_child(l)
	var src := (load("res://assets/models/trees.gltf") as PackedScene).instantiate()
	var tree := MeshInstance3D.new()   # the square's big pine
	tree.mesh = Pines.dress((src.find_child("Tree_pine1Mesh", true, false) as MeshInstance3D).mesh)
	tree.scale = Vector3.ONE * 1.6
	$SquareTree.add_child(tree)
	var young := Pines.dress((src.find_child("Tree_youngMesh", true, false) as MeshInstance3D).mesh)
	for i in YOUNG.size():   # young pines by the buildings and the town sign, looks only
		var t := MeshInstance3D.new()
		t.mesh = young
		t.position = YOUNG[i]
		t.rotation.y = i * 2.4
		t.scale = Vector3.ONE * (0.8 + 0.12 * (i % 3))
		add_child(t)
	src.free()
