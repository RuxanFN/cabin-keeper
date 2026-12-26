class_name ShopBasket
extends Node3D
## Shopping off the shelves at Pruitt's (the first night, and any day after: docs/superpowers/specs/2026-12-26-first-night-design.md). A basket from the
## stack by the door hangs in your left hand; your right takes a thing off its shelf and drops it in, or puts it back. At the counter you pack it all in a
## paper bag and Walt rings it up. The bag (TownFood "groceries", its things in `g.bag`) rides home and is unpacked at the pantry (visitors.gd).
## The basket is not saved: leave the shop with it and it is back on the stack, the things on their shelves.

signal took(kind: String)
signal paid(kinds: Array)

## `at`: where one stands or lies in the shop. `turn`: how. `lie`: how it lies in the basket. `grab`: where the hand closes, and on what.
const SIDE := {"at": Vector3(0.07, 0.10, 0.0), "along": Vector3.DOWN, "pose": "flat", "back": Vector3.RIGHT}   ## a palm on its right side
const GOODS := {
	"potatoes": {"name": "potatoes", "price": 5, "model": "Ing_potato", "many": 3, "at": Vector3(-2.85, 0.73, -0.62), "turn": 0.4, "loose": true,
		"lie": Vector3(-0.055, 0.075, 0.03), "lean": Vector3(0, 0.5, 0), "k": 1.0, "hand": {"at": Vector3(0.01, -0.008, 0.01), "along": Vector3.RIGHT, "pose": "flat", "palm_up": true}},
	"carrots": {"name": "carrots", "price": 5, "model": "Grocery_carrots", "at": Vector3(2.98, 0.80, -0.62), "turn": 0.35, "loose": true,
		"lie": Vector3(0.0, 0.135, -0.035), "lean": Vector3(0, 0.25, 0.12), "k": 0.85, "hand": {"at": Vector3(0.03, 0.03, 0.03), "along": Vector3.RIGHT}},
	"flour": {"name": "flour", "price": 5, "model": "Grocery_flour", "at": Vector3(-1.362, 1.51, -2.411), "turn": PI / 2.0,
		"lie": Vector3(0.07, 0.07, -0.01), "lean": Vector3(0.12, 0.35, -0.1), "k": 0.85, "hand": SIDE},
	"oats": {"name": "oats", "price": 5, "model": "Grocery_oats", "at": Vector3(-1.365, 1.51, -3.229), "turn": PI / 2.0,
		"lie": Vector3(-0.06, 0.07, -0.02), "lean": Vector3(0.1, -0.3, 0.08), "k": 0.85, "hand": SIDE},
}
const LIST := ["potatoes", "carrots", "flour", "oats"]
const STACK := Vector3(-2.1, 0.62, -0.52)       ## the top basket's foot
const CRATE := Vector3(3.0, 0.35, -0.62)        ## the crate of carrots by the window
const ON_COUNTER := Vector3(-0.41, 1.34, -5.1)
const BAG_AT := Vector3(0.545, 1.34, -5.0)
const HOLD := Vector3(-0.42, -0.16, -0.06)      ## the basket in the left hand, under Hands._hand
const K := 1.15
const BAG_HOLD := Vector3(-0.42, -0.17, -0.1)

var taken: Array = []        ## kinds in the basket
var have := false            ## the basket is yours for now
var busy := false
var _shown := {}             ## kind -> the one on the shelf
var _held: Node3D            ## the basket in the hands
var _uses := {}
var _packed: Node3D          ## the bag on the counter


func _ready() -> void:
	name = "ShopBasket"
	Hands.carried["shopbasket"] = {"has": func(): return have, "build": _build, "name": func(): return "Shopping basket"}
	var crate := Hands.clone_item("Grocery_crate")
	crate.position = CRATE
	crate.rotation.y = PI
	add_child(crate)
	for k in GOODS:
		var G: Dictionary = GOODS[k]
		if not G.get("loose", false):   # a gap on the shelf (cabin-keeper/blender/glb_holes.py): this is the one that stood there
			var m := thing(k)
			m.transform = spot(k)
			add_child(m)
			_shown[k] = m
		_uses[k] = _usable(G.at + Vector3.UP * 0.1, 1.5, 0.22, _label.bind(k), _use.bind(k))
	_uses.stack = _usable(STACK + Vector3.UP * 0.1, 1.5, 0.35, _stack_label, _use_stack)


func _exit_tree() -> void:
	if Hands.carried.get("shopbasket", {}).get("build", Callable()).get_object() == self:
		Hands.carried.erase("shopbasket")


func _usable(at: Vector3, radius: float, pick: float, label: Callable, use: Callable) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick
	u.label = func(): return "" if busy or not _open() else label.call()
	u.used.connect(func(_p): use.call())
	add_child(u)
	return u


func _open() -> bool:
	return not get_parent().has_method("open_now") or get_parent().open_now()


func _process(_dt: float) -> void:
	if not have or busy:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and to_local(p.global_position).distance_to(Vector3(0, 0.4, -3.6)) > 5.6:   # out of the door with it
		put_back()


# ---------------------------------------------------------------- the things

## One of a kind, as it is carried: a few potatoes, a bunch, a sack, a box.
static func thing(kind: String) -> Node3D:
	var G: Dictionary = GOODS[kind]
	if not G.has("many"):
		return Hands.clone_item(G.model)
	var g := Node3D.new()
	for i in int(G.many):
		var o := Hands.clone_item(G.model)
		o.position = [Vector3(-0.036, 0, 0.012), Vector3(0.037, 0, 0.018), Vector3(0.002, 0.047, -0.004)][i]
		o.rotation.y = i * 2.1 + 0.3
		g.add_child(o)
	return g


## Where it is in the shop, in this node's space.
static func spot(kind: String) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, GOODS[kind].turn), GOODS[kind].at)


static func lie(kind: String) -> Transform3D:
	var G: Dictionary = GOODS[kind]
	return Transform3D(Basis.from_euler(G.lean).scaled(Vector3.ONE * G.k), G.lie)


static func sum_of(kinds: Array) -> int:
	return kinds.reduce(func(n, k): return n + int(GOODS[k].price), 0)


func sum() -> int:
	return sum_of(taken)


# ---------------------------------------------------------------- the basket

func _hands() -> Hands:
	return get_tree().get_first_node_in_group("player").hands


func _stack_label() -> String:
	if not have:
		return "E: take a basket"
	return "E: put the basket back" if taken.is_empty() else ""


func _use_stack() -> void:
	if have:
		put_back()
		Sfx.play("basket_pick")
	else:
		take_basket()


func take_basket() -> void:
	if have or busy:
		return
	busy = true
	var m := Hands.clone_item("Item_basket")
	Sfx.play("basket_pick", to_global(STACK))
	HandMove.go(_hands(), m, HandMove.world(func(): return global_transform * Transform3D(Basis.IDENTITY, STACK)), hold_at.bind(_hands(), HOLD, K),
		{"left": true, "keep": true, "at": _handle(m), "move_t": 0.55, "put": func():
			busy = false
			have = true
			_select("shopbasket")})


## The top of its handle.
static func _handle(m: Node3D) -> Vector3:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("HandleCore") or mi.mesh.resource_name.contains("HandleCore"):
			var b := Hands._rel(mi, m) * mi.get_aabb()
			return Vector3(b.get_center().x, b.end.y - 0.004, b.get_center().z)
	return Vector3(0, 0.3, 0)


## Held in the left hand, in the hands' view.
static func hold_at(h: Hands, at: Vector3, k: float) -> Transform3D:
	return h._hand.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * k), at)


## Into the hands without rising into view again: the hand is there already.
func _select(key: String) -> void:
	var h := _hands()
	h.select_slot(key)
	h.held_key = "~"
	h._process(0.0)
	h._swap = 1.0


func _build(h: Hands) -> Node3D:
	var g := Node3D.new()
	var o := Hands.clone_item("Item_basket")
	o.scale = Vector3.ONE * K
	o.position = HOLD
	g.add_child(o)
	_held = o
	for k in taken:
		_lay(k)
	_settle()
	left_arm(h, g)
	return g


## The left hand on the handle of what hangs in `g`.
static func left_arm(h: Hands, g: Node3D) -> void:
	var S := {"part": "HandleCore", "top": true, "shoulder": Hands.SHOULDER_L}
	var spec := h._seat_spec(g, g, S)
	if not spec.is_empty():
		var arm := h._make_arm(spec, true)
		g.add_child(arm)
		h._seat_contact(g, arm, S)


func _lay(kind: String) -> Node3D:
	var m := thing(kind)
	m.name = kind
	m.transform = lie(kind)
	_held.add_child(m)
	return m


## What lies in it shifts a little as you walk.
func _settle() -> void:
	for c in _held.get_children():
		if c is Loose:
			c.free()
	var L := []
	for k in taken:
		var m := _held.get_node_or_null(NodePath(k))
		if m:
			L.append(m)
	if not L.is_empty():
		Loose.fill(_held, L, {"give": 0.006, "grip": 0.6, "spring": 40.0, "damp": 4.0, "knock": "basket_pick"})


# ---------------------------------------------------------------- off the shelf and back

func _label(kind: String) -> String:
	var G: Dictionary = GOODS[kind]
	if not have:
		return "Take a basket first"
	if _hands().held_key_now() != "shopbasket":
		return "E: hold the basket"
	return "E: put back the " + G.name if kind in taken else "E: take %s (%d coins)" % [G.name, G.price]


func _use(kind: String) -> void:
	if not have:
		return
	if _hands().held_key_now() != "shopbasket":
		_hands().select_slot("shopbasket")
	elif kind in taken:
		give_back(kind)
	else:
		take(kind)


func take(kind: String) -> void:
	if busy or not have or kind in taken:
		return
	busy = true
	var G: Dictionary = GOODS[kind]
	var h := _hands()
	HandMove.go(h, thing(kind), HandMove.world(func(): return global_transform * spot(kind)), _in_basket.bind(kind),
		G.hand.merged({"drop": 0.12, "arc": 0.1,
		"taken": func():
			Sfx.play("pickup", to_global(G.at))
			if _shown.has(kind):
				_shown[kind].visible = false,
		"put": func():
			taken.append(kind)
			if is_instance_valid(_held):
				_lay(kind)
				_settle()
			Sfx.play("basket_drop"),
		"gone": func():
			busy = false
			took.emit(kind)}))


func give_back(kind: String) -> void:
	if busy or not kind in taken:
		return
	busy = true
	var G: Dictionary = GOODS[kind]
	HandMove.go(_hands(), thing(kind), _in_basket.bind(kind), HandMove.world(func(): return global_transform * spot(kind)),
		G.hand.merged({"arc": 0.08,
		"taken": func():
			taken.erase(kind)
			_held.get_node(NodePath(kind)).free()
			_settle(),
		"put": func():
			if _shown.has(kind):
				_shown[kind].visible = true
			Sfx.play("shelf_put", to_global(G.at)),
		"gone": func(): busy = false}))


func _in_basket(kind: String) -> Transform3D:
	return (_held.global_transform if is_instance_valid(_held) else hold_at(_hands(), HOLD, K)) * lie(kind)


## The basket goes back on the stack and everything in it on its shelf.
func put_back() -> void:
	have = false
	taken = []
	for k in _shown:
		_shown[k].visible = true


# ---------------------------------------------------------------- the counter

## What the counter offers while you have a basket, "" for its usual menu (shop.gd).
func counter_prompt() -> String:
	if busy or is_instance_valid(_packed):
		return " "
	if not have or taken.is_empty():
		return ""
	return "E: pay %d coins" % sum() if can_pay() else "%d coins, you have %d" % [sum(), int(GameState.g.coins)]


func can_pay() -> bool:
	return int(GameState.g.coins) >= sum() or GameState.tut_active()   # the first night Ada has paid Walt already, if her coins went on something else


## The basket goes down on the counter, each thing into a paper bag, and the bag into your hand.
func pay() -> void:
	if busy or taken.is_empty() or not can_pay():
		return
	busy = true
	var h := _hands()
	var kinds := taken.duplicate()
	h.select_slot("shopbasket")
	h._process(0.0)
	var bk := Hands.clone_item("Item_basket")
	bk.position = ON_COUNTER
	for k in kinds:
		var m := thing(k)
		m.name = k
		m.transform = lie(k)
		bk.add_child(m)
	bk.visible = false
	add_child(bk)
	_packed = Hands.clone_item("Grocery_bag")
	_packed.position = BAG_AT
	_packed.scale = Vector3.ONE * 0.01
	add_child(_packed)
	Sfx.play("bag_open", to_global(BAG_AT))
	_packed.create_tween().tween_property(_packed, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var going := Hands.clone_item("Item_basket")
	for k in kinds:
		var m := thing(k)
		m.transform = lie(k)
		going.add_child(m)
	var start := _held.global_transform
	have = false
	h.held_key = "~"
	h._process(0.0)
	HandMove.go(h, going, func(): return start, HandMove.world(func(): return bk.global_transform),
		{"left": true, "at": _handle(going), "out_t": 0.01, "move_t": 0.5, "arc": 0.05,
		"put": func():
			bk.visible = true
			Sfx.play("basket_down", to_global(ON_COUNTER)),
		"gone": _pack.bind(bk, kinds, kinds.duplicate())})


func _pack(bk: Node3D, left: Array, kinds: Array) -> void:
	if left.is_empty():
		_ring_up(bk, kinds)
		return
	var k: String = left.pop_back()   # the last one in lies on top
	var G: Dictionary = GOODS[k]
	var i := kinds.size() - 1 - left.size()
	HandMove.go(_hands(), thing(k), HandMove.world(func(): return bk.global_transform * lie(k)), HandMove.world(func(): return _packed.global_transform * in_bag(k)),
		G.hand.merged({"out_t": 0.2, "move_t": 0.42, "back_t": 0.16, "arc": 0.17, "drop": 0.06,
		"taken": func(): bk.get_node(NodePath(k)).visible = false,
		"put": func():
			var m := thing(k)
			m.transform = in_bag(k)
			_packed.add_child(m)
			Sfx.play("bag_in", to_global(BAG_AT), 1.0, 1.0 + 0.05 * i),
		"gone": _pack.bind(bk, left, kinds)}))


## How each stands in the bag: the tall ones at the back, the carrots' tops out over the rim.
static func in_bag(kind: String) -> Transform3D:
	var P: Array = {"potatoes": [Vector3(0.03, 0.05, 0.025), Vector3.ZERO, 0.8], "flour": [Vector3(-0.045, 0.07, -0.02), Vector3(0, 0.15, 0.05), 0.95],
		"oats": [Vector3(0.05, 0.10, -0.02), Vector3(0, -0.2, -0.06), 0.95], "carrots": [Vector3(0.0, 0.245, 0.032), Vector3(0, 0.0, -1.35), 0.95]}[kind]
	return Transform3D(Basis.from_euler(P[1]).scaled(Vector3.ONE * P[2]), P[0])


func _ring_up(bk: Node3D, kinds: Array) -> void:
	Sfx.play("coins", to_global(BAG_AT))
	GameState.g.coins = maxi(0, int(GameState.g.coins) - sum_of(kinds))
	GameState.g["bag"] = kinds
	TownFood.pile("togo").append("groceries")
	GameState.save_game()
	taken = []
	var h := _hands()
	h._last_inv = h.inv_items()   # it is on the counter yet: not into the hands by itself
	HandMove.go(h, build_bag(kinds), HandMove.world(func(): return _packed.global_transform), hold_at.bind(h, BAG_HOLD, 1.0),
		{"left": true, "keep": true, "at": _handle(_packed), "move_t": 0.6,
		"taken": func(): _packed.visible = false,
		"put": func():
			busy = false
			_packed.queue_free()
			_select("togo")
			bk.queue_free()
			for k in _shown:   # Walt fills the gaps
				_shown[k].visible = true
			paid.emit(kinds)})


## The paper bag with these things in it.
static func build_bag(kinds: Array) -> Node3D:
	var o := Hands.clone_item("Grocery_bag")
	for k in kinds:
		var m := thing(k)
		m.name = k
		m.transform = in_bag(k)
		o.add_child(m)
	return o


## Held in the left hand by its strings (TownFood's "groceries").
static func hold_bag(h: Hands) -> Node3D:
	var g := Node3D.new()
	var o := build_bag(GameState.g.get("bag", []))
	o.name = "Bag"
	o.position = BAG_HOLD
	g.add_child(o)
	left_arm(h, g)
	return g
