class_name CatGift
extends Node3D
## The little thing Biscuit brings you: crosswise in her teeth, then on the floor at your feet, until E picks it up. What is worth
## keeping goes in her dish on the front window's sill (`g.catGifts`, there from the first one on); the rest is used up at once.
## Cat.brings_find picks it and walks her over; what is left lying is gone in the morning. A child of Cat, moved in the inn's space.
## Models: cabin-keeper/blender/clay_gifts.py.

## name: what she drops. got: what you read as you pick it up. at: where a kept one lies in the dish [place, turn about x, y, z].
const ALL := {
	"coin": {"name": "a coin she found under the bed"},
	"mitten": {"name": "a lost mitten", "got": "You put the mitten on. It is still warm from the hearth."},
	"thyme": {"name": "a sprig of wild thyme", "got": "Every bowl tonight will taste a little better."},
	"sock": {"name": "one of your own socks", "got": "You wondered where that sock went."},
	"cone": {"name": "a pinecone", "at": [Vector3(-.052, .012, -.034), Vector3(0, .9, 0)]},
	"flower": {"name": "a dried flower", "at": [Vector3(.018, .028, .052), Vector3(0, .12, .16)]},
	"scale": {"name": "a shiny fish scale", "at": [Vector3(.064, .012, -.010), Vector3(0, .4, 0)]},
	"button": {"name": "a big blue button", "at": [Vector3(-.058, .012, .024), Vector3(0, 2.6, 0)]},
	"feather": {"name": "a blue jay's feather", "at": [Vector3(.030, .024, -.052), Vector3(0, .1, .13)]},
	"bell": {"name": "a little brass bell", "at": [Vector3(-.004, .012, .004), Vector3(0, -.3, 0)]},
	"marble": {"name": "a glass marble", "at": [Vector3(-.018, .012, -.068), Vector3.ZERO]},
}
const DISH_AT := Vector3(-2.52, 1.012, 2.87)   ## inn space, clear of the acorn lamp on the same sill

var cat: Cat
var kind := ""           ## "" when there is none about
var st := ""             ## mouth, floor
var _model: Node3D
var _dish: Node3D
var _usable: Usable


func _init(c: Cat) -> void:
	cat = c
	name = "CatGift"


func _ready() -> void:
	top_level = true
	_usable = Usable.new()
	_usable.radius = 1.9
	_usable.pick_radius = .3
	_usable.priority = 1   # it lies in front of her
	_usable.label = func(): return "E: pick up " + String(ALL[kind].name).trim_suffix(" she found under the bed") if st == "floor" and not GameState.ui_open else ""
	_usable.used.connect(func(_p): take())
	add_child(_usable)
	fill_dish.call_deferred()


static func model(k: String) -> Node3D:
	if k != "cone":
		return Hands.clone_item("Gift_" + k)
	var src: Node = Felling.FIND_MODEL.instantiate()   # the one that falls out of a felled pine
	var m := src.find_child("Find_cone", true, false).duplicate() as Node3D
	src.free()
	m.transform = Transform3D.IDENTITY.scaled(Vector3.ONE * .45)
	return m


## What she could bring tonight: each keepsake once, a scale only when there has been a fish.
static func choices() -> Array:
	var had: Array = GameState.g.get("catGifts", [])
	return ALL.keys().filter(func(k): return k not in had and (k != "scale" or int(GameState.g.get("fish", {}).get("total", 0)) > 0))


func bring(k: String) -> void:
	clear()
	kind = k
	st = "mouth"
	_model = model(k)
	if _model:
		add_child(_model)


func clear() -> void:
	kind = ""
	st = ""
	if _model:
		_model.queue_free()
		_model = null


## Down at your feet, a paw's length in front of her.
func drop() -> void:
	st = "floor"
	var ahead := cat.position + Vector3(cos(cat.face), 0, -sin(cat.face)) * .32
	var p := ahead if cat.is_free(ahead.x, ahead.z, .05) else cat.position
	global_transform = (cat.get_parent() as Node3D).global_transform * Transform3D(Basis(Vector3.UP, cat.face + .5), Vector3(p.x, .004, p.z))
	Sfx.play("toy_toss", global_position, .8, 1.15, "SFX", 2.5)


func take() -> void:
	if st != "floor":
		return
	var k := kind
	var n: Dictionary = GameState.n
	var g: Dictionary = GameState.g
	clear()
	match k:
		"coin":   # the HUD rings for it
			var c := 6 if cat.bond() == 3 else 3
			g.coins = int(g.get("coins", 0)) + c
			g.earned = int(g.get("earned", 0)) + c
		"mitten":
			n.body = minf(100.0, float(n.get("body", 75.0)) + 25.0)
		"thyme":
			n.herbs = true
	if ALL[k].has("at"):
		var had: Array = g.get("catGifts", [])
		had.append(k)
		g.catGifts = had
		g.trust = minf(1.0, float(g.get("trust", .2)) + .03)
		fill_dish()
		Sfx.play("mrrp", cat.global_position)
		cat.toast("You put it in her dish on the windowsill." if had.size() > 1 else "You put it in a little dish on the front windowsill, to keep.")
	elif ALL[k].has("got"):
		cat.toast(ALL[k].got)


func fill_dish() -> void:
	var had: Array = GameState.g.get("catGifts", [])
	if _dish:
		_dish.queue_free()
		_dish = null
	if had.is_empty() or not is_inside_tree():
		return
	_dish = Node3D.new()
	_dish.name = "GiftDish"
	_dish.position = DISH_AT
	cat.get_parent().add_child(_dish)
	_dish.add_child(model("dish"))
	for k in had:
		if ALL.has(k):
			var m := model(k)
			m.position = ALL[k].at[0]
			m.rotation = ALL[k].at[1]
			_dish.add_child(m)
	var u := Usable.new()
	u.radius = 1.6
	u.pick_radius = .16
	u.position.y = .03
	u.label = func(): return "" if GameState.ui_open else "%s's treasures, %d of %d" % [cat.cat_name(), had.size(), ALL.values().filter(func(a): return a.has("at")).size()]
	_dish.add_child(u)


## Every frame from Cat: in her teeth it goes where her head goes. Called away, she drops it where she is.
func update() -> void:
	if st == "mouth":
		global_transform = cat.rig.head.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(.15, -.028, 0))
