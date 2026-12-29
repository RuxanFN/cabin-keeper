class_name CatGifts
extends Node3D
## What Biscuit brings you (Cat.brings_find): she carries it over in her mouth and lays it at your feet, and E picks it up. A coin goes in the purse, a mitten on your hand, thyme by the pot; the little
## treasures go in a dish on her window sill, one of each kind on show (`g.catGifts` counts them). Whatever you left lying is in its place by the next night. A child of Cat, in the inn's space.

const FILE := "res://assets/models/clay_cat.glb"   ## build_clay_props.py, set 'cat'
const DISH_AT := Vector3(-3.86, 1.01, 0.80)        ## the left window's sill, a paw's reach from where she sits
const KEPT := {   ## what goes in the dish: [where in it, turned, leaned]
	"pinecone": [Vector3(-0.020, 0.026, -0.022), 0.5, 0.0], "feather": [Vector3(0.012, 0.030, 0.034), 0.25, 0.32], "bell": [Vector3(0.040, 0.010, -0.018), 1.9, 0.0],
	"button": [Vector3(-0.036, 0.011, 0.026), 2.6, 0.0], "acorn": [Vector3(0.012, 0.012, 0.012), -0.6, 0.0], "flower": [Vector3(-0.008, 0.036, 0.004), 2.4, 0.16], "scale": [Vector3(0.050, 0.013, 0.018), 0.9, 0.2]}

static var _lib: Node

var cat: Cat
var item: Node3D = null        ## what she has in her mouth, or has laid down
var find: Array = []           ## the FIND_LINES entry it is
var down := false              ## at your feet
var usable: Usable
var _dish: Node3D


func _init(c: Cat) -> void:
	cat = c
	name = "CatGifts"


func _ready() -> void:
	top_level = true
	usable = Usable.new()
	usable.radius = 1.6
	usable.pick_radius = 0.3
	usable.priority = 1   # it lies at her paws, and she would take the E
	usable.label = func(): return "E: pick up " + String(find[3]) if down and not GameState.ui_open and not cat.carried and cat.is_visible_in_tree() else ""
	usable.used.connect(func(_p): take())
	add_child(usable)
	show_dish.call_deferred()


static func model(nm: String) -> Node3D:
	if nm == "Gift_coin":
		return Hands.clone_item("Grocery_coin")
	if not is_instance_valid(_lib):
		_lib = (load(FILE) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): _lib.free())
	return _lib.get_node(nm).duplicate()


## In her teeth from the moment she sets out.
func bring(f: Array) -> void:
	clear()
	find = f
	item = model("Gift_" + String(f[2]))
	add_child(item)


func lay_down() -> void:
	var ahead := cat.position + Vector3(cos(cat.rotation.y), 0, -sin(cat.rotation.y)) * 0.34
	var at := ahead if cat.is_free(ahead.x, ahead.z, 0.05) else cat.position + Vector3(0.12, 0, 0.2)
	item.global_transform = (cat.get_parent() as Node3D).global_transform * Transform3D(Basis(Vector3.UP, cat.rotation.y + 0.7), Vector3(at.x, 0.012, at.z))
	usable.global_position = item.global_position + Vector3(0, 0.05, 0)
	down = true


func clear() -> void:
	if is_instance_valid(item):
		item.queue_free()
	item = null
	down = false


## E on it.
func take() -> void:
	if not down:
		return
	var g := GameState.g
	var n := GameState.n
	var said := ""
	match find[1]:
		"coin":
			var c := 6 if cat.bond() == 3 else 3
			g.coins = int(g.get("coins", 0)) + c
			g.earned = int(g.get("earned", 0)) + c
			said = "%d coins, a little chewed." % c
		"mitten":
			n.body = minf(100.0, float(n.get("body", 75.0)) + 25.0)
			said = "You put the mitten on. It's still warm from the hearth."
		"thyme":
			n.herbs = true
			said = "Wild thyme. Every bowl tonight will taste a little better."
		"flower":
			g.trust = minf(1.0, float(g.get("trust", .2)) + .03)
	if KEPT.has(find[2]):
		_keep(find[2])
		said = "You put %s in the dish on her window sill%s." % [find[3], ", with the others" if int(g.catGifts[find[2]]) > 1 or g.catGifts.size() > 1 else ""]
	elif said == "":
		said = "You put the sock back where it lives. For now."
	Sfx.play("pick_metal" if find[2] in ["coin", "bell"] else "slot_cloth")
	cat.toast(said)
	for i in 4:
		cat.hearts(cat.position + Vector3((randf() - .5) * .3, .45, (randf() - .5) * .3))
	clear()


func _keep(k: String) -> void:
	var g := GameState.g
	if not g.get("catGifts") is Dictionary:
		g["catGifts"] = {}
	g.catGifts[k] = int(g.catGifts.get(k, 0)) + 1
	show_dish()


## One of each kind she ever brought.
func show_dish() -> void:
	if is_instance_valid(_dish):
		_dish.free()
	_dish = null
	var have: Dictionary = GameState.g.get("catGifts", {})
	if have.is_empty():
		return
	_dish = model("Gift_dish")
	(cat.get_parent() as Node3D).add_child(_dish)
	_dish.position = DISH_AT
	for k in KEPT:
		if have.has(k):
			var o := model("Gift_" + k)
			o.transform = Transform3D(Basis(Vector3.UP, KEPT[k][1]) * Basis(Vector3.BACK, KEPT[k][2]), KEPT[k][0])
			_dish.add_child(o)


## A new night, or another save: what lay about is where it belongs.
func new_night() -> void:
	if down and KEPT.has(find[2]):
		_keep(find[2])
	clear()
	show_dish()


func update() -> void:
	if item == null or down:
		return
	item.global_transform = cat.rig.head.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(.135, -.045, 0))   # crosswise in her teeth, as the mouse (cat_toy.gd)
