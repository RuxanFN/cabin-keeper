class_name ShopBasket
extends Node3D
## Shopping off the shelves at Pruitt's (the first night, and any day after: docs/superpowers/specs/2026-12-26-first-night-design.md). A basket from the
## stack by the door hangs in your left hand; your right takes a thing off its shelf and drops it in, or puts it back. At the counter you pack it all in a
## paper bag and Walt rings it up. The bag (TownFood "groceries", its things in `g.bag`) rides home and is unpacked at the pantry (visitors.gd).
## What is in it lies loose, as real bodies (basket_box.gd). On the first night Walt waits until all of Ada's list is in it (`missing`).
## Leave the shop with things in it and it waits for you on the stack, full, until the day is over (`g.cart`: {night, kinds}, saved).

signal took(kind: String)
signal paid(kinds: Array)

## `at`: where one stands or lies in the shop. `turn`: how. `lie`: how it lies in the basket. `grab`: where the hand closes, and on what.
const SIDE := {"at": Vector3(0.07, 0.10, 0.0), "along": Vector3.DOWN, "pose": "flat", "back": Vector3.RIGHT}   ## a palm on its right side
const GOODS := {
	"potatoes": {"name": "potatoes", "price": 5, "model": "Ing_potato", "many": 3, "at": Vector3(-2.85, 0.73, -0.62), "turn": PI + 0.4, "loose": true,
		"lie": Vector3(0.072, 0.012, 0.056), "lean": Vector3.ZERO, "k": 0.85, "near": true, "hand": {"at": Vector3(0.0, 0.06, 0.0), "pose": "flat", "side": 0.085}},
	"carrots": {"name": "carrots", "price": 5, "model": "Grocery_carrots", "at": Vector3(3.40, 0.82, -0.62), "turn": -PI / 2.0 + 0.2, "loose": true,
		"lie": Vector3(-0.108, 0.09, 0.056), "lean": Vector3(0, PI / 2.0, -PI / 2.0), "k": 0.8, "near": true, "hand": {"at": Vector3(-0.02, 0.04, 0.0), "pose": "flat", "side": 0.05}},
	"flour": {"name": "flour", "price": 5, "model": "Grocery_flour", "at": Vector3(-1.132, 1.51, -2.411), "turn": PI / 2.0,
		"lie": Vector3(-0.068, 0.009, -0.058), "lean": Vector3.ZERO, "k": 0.85, "hand": SIDE},
	"oats": {"name": "oats", "price": 5, "model": "Grocery_oats", "at": Vector3(-1.135, 1.51, -3.229), "turn": PI / 2.0,
		"lie": Vector3(0.066, 0.009, -0.058), "lean": Vector3.ZERO, "k": 0.85, "hand": SIDE},
	# the other recipes' things, on top of the two shelves in the middle
	"barley": {"name": "barley", "price": 2, "model": "Ing_barley", "at": Vector3(-1.21, TOP, -2.34), "turn": PI / 2.0,
		"lie": Vector3(0.0, 0.01, -0.02), "lean": Vector3.ZERO, "k": 0.8, "hand": {"at": Vector3(0.09, 0.12, 0.0), "along": Vector3.DOWN, "pose": "flat", "back": Vector3.RIGHT}},
	"honey": {"name": "honey", "price": 2, "model": "Ing_honey", "at": Vector3(-1.19, TOP, -2.56), "turn": PI / 2.0,
		"lie": Vector3(-0.085, 0.01, 0.045), "lean": Vector3.ZERO, "k": 0.85, "hand": {"at": Vector3(0.046, 0.05, 0.0), "along": Vector3.DOWN, "pose": "flat", "back": Vector3.RIGHT}},
	"cream": {"name": "cream", "price": 2, "model": "Ing_cream", "at": Vector3(-1.19, TOP, -2.74), "turn": PI / 2.0 + PI,
		"lie": Vector3(-0.085, 0.01, -0.045), "lean": Vector3.ZERO, "k": 0.85, "hand": {"at": Vector3(0.0, 0.055, 0.0), "pose": "flat", "side": 0.046}},
	"milk": {"name": "milk", "price": 2, "model": "Ing_milk", "at": Vector3(-1.19, TOP, -2.94), "turn": PI / 2.0 + PI,
		"lie": Vector3(0.075, 0.01, -0.045), "lean": Vector3.ZERO, "k": 0.85, "hand": {"at": Vector3(0.0, 0.07, 0.0), "pose": "flat", "side": 0.056}},
	"corn": {"name": "corn", "price": 2, "model": "Ing_corn", "many": 2, "set": [[Vector3(0.0, 0.0, -0.036), 0.0], [Vector3(0.0, 0.0, 0.036), 0.12]], "at": Vector3(1.0, TOP, -1.70), "turn": 0.1,
		"lie": Vector3(0.0, 0.012, 0.05), "lean": Vector3.ZERO, "k": 0.7, "hand": {"at": Vector3(0.0, 0.05, 0.0), "pose": "flat", "side": 0.09}},
	"mushrooms": {"name": "mushrooms", "price": 2, "model": "Ing_mushroom", "many": 2, "set": [[Vector3(-0.043, 0, 0), 0.3], [Vector3(0.043, 0, 0.01), 2.0]], "at": Vector3(0.96, TOP, -1.89), "turn": -PI / 2.0,
		"lie": Vector3(0.06, 0.01, -0.045), "lean": Vector3.ZERO, "k": 0.85, "hand": {"at": Vector3(0.0, 0.05, 0.0), "pose": "flat", "side": 0.085}},
	"onions": {"name": "onions", "price": 2, "model": "Ing_onion", "many": 2, "set": [[Vector3(-0.052, 0, 0), 0.3], [Vector3(0.052, 0, 0.01), 2.0]], "at": Vector3(0.96, TOP, -2.10), "turn": -PI / 2.0,
		"lie": Vector3(-0.055, 0.01, -0.04), "lean": Vector3.ZERO, "k": 0.8, "hand": {"at": Vector3(0.0, 0.06, 0.0), "pose": "flat", "side": 0.1}},
	"turnip": {"name": "turnip", "price": 2, "model": "Ing_turnip", "at": Vector3(0.97, TOP, -2.34), "turn": -PI / 2.0,
		"lie": Vector3(0.065, 0.012, 0.03), "lean": Vector3.ZERO, "k": 0.6, "hand": {"at": Vector3(0.0, 0.08, 0.0), "pose": "flat", "side": 0.105}},
}
const TOP := 1.82                                ## the middle shelves' tops
const MOST := 4                                  ## kinds in one basket, and in one bag
const LIST := ["potatoes", "carrots", "flour", "oats"]
const PACK := ["potatoes", "flour", "oats", "carrots", "turnip", "onions", "mushrooms", "corn", "milk", "cream", "honey", "barley"]   ## into the paper bag in this order (the carrots stand on the potatoes), and out of it the other way round
const STACK := Vector3(0.80, 0.50, -0.46)       ## the top basket's foot, just right of the door
const CRATE := Vector3(3.42, 0.35, -0.62)        ## the crate of carrots by the window
const ON_COUNTER := Vector3(0.06, 1.34, -5.34)
const BAG_AT := Vector3(0.42, 1.34, -5.28)
const HOLD := Vector3(-0.42, -0.135, -0.06)      ## the basket in the left hand, under Hands._hand
const K := 1.0
const NEAR := Vector3(0.2, 0.04, 0.16)         ## to the near side of the basket a thing goes round its right end, not through the handle
const LET_GO := 0.19                           ## m over the basket's floor a thing is let go of: clear of what stands in there
const BAG_HOLD := Vector3(-0.42, -0.17, -0.1)

var taken: Array = []        ## kinds in the basket
var have := false            ## the basket is yours for now
var busy := false
var _shown := {}             ## kind -> the one on the shelf
var _held: Node3D            ## the basket in the hands
var box: BasketBox           ## and what lies in it
var _uses := {}
var _top: Node3D             ## the basket on the stack
var _packed: Node3D          ## the bag on the counter
var _down: Node3D            ## the basket on the counter


func _ready() -> void:
	name = "ShopBasket"
	add_to_group("shop_basket")
	Hands.carried["shopbasket"] = {"has": func(): return have, "build": _build, "name": func(): return "Shopping basket"}
	box = BasketBox.new()
	add_child(box)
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
	_top = Hands.clone_item("Grocery_basket")   # the one on top of the stack is the one you take
	_top.transform = on_stack()
	add_child(_top)
	var left: Dictionary = GameState.g.get("cart", {})   # filled earlier today, and the town or the game has been away since
	if int(left.get("night", -1)) == int(GameState.g.night):
		taken = (left.kinds as Array).duplicate()
		for k in taken:
			box.add(k, over(k))
			if _shown.has(k):
				_shown[k].visible = false
		box.draw_in(_top)
	_uses.stack = _usable(STACK + Vector3.UP * 0.1, 1.5, 0.35, _stack_label, _use_stack)


func _exit_tree() -> void:
	if busy or paying():   # the town went to sleep with something on its way
		HandMove.cancel()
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


func _process(dt: float) -> void:
	_talk(dt)
	if not have and not busy and not taken.is_empty() and not paying() and int(GameState.g.get("cart", {}).get("night", -1)) != int(GameState.g.night):   # yesterday's
		put_back()
	if not have or busy:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and to_local(p.global_position).distance_to(Vector3(0, 0.4, -3.6)) > 5.6:   # out of the door with it
		if taken.is_empty():
			put_back()
		else:
			_leave()


const CPS := 30.0
var _sub: Subtitle           ## what Walt says
var _who: Guest
var _hush := 0.0

## Walt says it, along the bottom of the screen like everyone else.
func tell(b: Guest, words: String) -> void:
	if _sub == null:
		var layer := CanvasLayer.new()
		layer.layer = 4
		add_child(layer)
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.theme = PixelUi.theme()
		layer.add_child(root)
		_sub = Subtitle.new()
		_sub.modulate.a = 0.0
		root.add_child(_sub)
	_who = b
	_hush = 2.6
	_sub.say(TownFolk.CLERKS.grocery.name, words)


func _talk(dt: float) -> void:
	if _sub == null:
		return
	_sub.type(dt, CPS, TalkType.voice(TownFolk.CLERKS.grocery.name))
	var on := not _sub.typed()
	if not on:
		_hush -= dt
	_sub.modulate.a = move_toward(_sub.modulate.a, 1.0 if _hush > 0.0 else 0.0, dt * 4.0)
	if is_instance_valid(_who) and _who.mouth:
		_who.mouth.visible = on
		if on:
			_who.mouth.scale = Vector3(0.85, 0.3 + 0.8 * absf(sin(_sub.shown * 0.9)), 0.4)


# ---------------------------------------------------------------- the things

## One of a kind, as it is carried: a few potatoes, a bunch, a sack, a box.
static func thing(kind: String) -> Node3D:
	var G: Dictionary = GOODS[kind]
	if not G.has("many"):
		return Hands.clone_item(G.model)
	var g := Node3D.new()
	for i in int(G.many):
		var o := Hands.clone_item(G.model)
		var S: Array = G.get("set", [[Vector3(-0.042, 0, 0.0), 1.45], [Vector3(0.042, 0, 0.004), 1.75], [Vector3(0.0, 0.056, 0.0), 0.5]])[i]
		o.position = S[0]
		o.rotation.y = S[1]
		g.add_child(o)
	return g


## Where it is let go of over the basket, in the basket's space.
static func over(kind: String) -> Transform3D:
	return Transform3D(lie(kind).basis, Vector3(GOODS[kind].lie.x, LET_GO, GOODS[kind].lie.z))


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
		return "E: take basket" if taken.is_empty() else "E: take your basket (as you left it)"
	return "E: put back" if taken.is_empty() else ""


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
	var m := Hands.clone_item("Grocery_basket")
	if not taken.is_empty():
		box.draw_in(m)
	Sfx.play("basket_pick", to_global(STACK))
	HandMove.go(_hands(), m, HandMove.world(func(): return global_transform * on_stack()), hold_at.bind(_hands(), HOLD, K),
		{"left": true, "keep": true, "at": _handle(m), "move_t": 0.6, "arc": 0.12, "clear": true,
		"taken": func(): _top.visible = false,
		"put": func(was: Transform3D):
			busy = false
			have = true
			_hands().hand_over("shopbasket", was, true)})


static func on_stack() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), STACK)


## The top of its handle.
static func _handle(m: Node3D) -> Vector3:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("HandleCore") or mi.mesh.resource_name.contains("HandleCore"):
			var b := Hands._rel(mi, m) * mi.get_aabb()
			return Vector3(b.get_center().x, b.end.y - 0.004, b.get_center().z)
	return Vector3(0, 0.3, 0)


## Held in the left hand, in the hands' view.
static func hold_at(h: Hands, at: Vector3, k: float) -> Transform3D:
	return h.hand_at() * Transform3D(Basis.from_scale(Vector3.ONE * k), at)


func _build(h: Hands) -> Node3D:
	var g := Node3D.new()
	var o := Hands.clone_item("Grocery_basket")
	o.scale = Vector3.ONE * K
	o.position = HOLD
	g.add_child(o)
	_held = o
	box.draw_in(o)
	left_arm(h, g)
	return g


## The left hand on the handle of what hangs in `g`.
static func left_arm(h: Hands, g: Node3D, r := 0.0128) -> void:
	var S := {"part": "HandleCore", "top": true, "r": r, "shoulder": Hands.SHOULDER_L}
	var spec := h._seat_spec(g, g, S)
	if not spec.is_empty():
		spec.along = Vector3.RIGHT   # the bag's two strings are wider apart than long: taken for the way they run, the fist sat across them
		var arm := h._make_arm(spec, true)
		g.add_child(arm)
		h._seat_contact(g, arm, S)


# ---------------------------------------------------------------- off the shelf and back

func _label(kind: String) -> String:
	var G: Dictionary = GOODS[kind]
	if kind in GameState.g.get("bag", []):
		return "Already in your bag"
	if not _wanted(kind):
		return "Ada's list first" if Wake.on() and not Wake.did("bought") else "None of your recipes use this yet"
	if not have:
		return "Take a basket first"
	if _hands().held_key_now() != "shopbasket":
		return "E: hold basket"
	if kind in taken:
		return "E: put back"
	return "Your basket is full" if _full() else "E: take %s (%d coins)" % [G.name, G.price]


func _full() -> bool:
	return taken.size() + (GameState.g.get("bag", []) as Array).size() >= MOST


## Ada's list on the first night. After that what she wrote down, and what your recipes use: a new recipe brings its own things into it.
static func _wanted(kind: String) -> bool:
	return kind in LIST or not (Wake.on() and not Wake.did("bought")) and Pantry.BOUGHT[kind][0] in Pantry.used()


func _use(kind: String) -> void:
	if not have or kind in GameState.g.get("bag", []) or not _wanted(kind):
		return
	if _hands().held_key_now() != "shopbasket":
		_hands().select_slot("shopbasket")
	elif kind in taken:
		give_back(kind)
	else:
		take(kind)


func take(kind: String) -> void:
	if busy or not have or kind in taken or _full():
		return
	busy = true
	var G: Dictionary = GOODS[kind]
	var h := _hands()
	HandMove.go(h, thing(kind), HandMove.world(func(): return global_transform * spot(kind)), func(): return _basket_at() * over(kind),
		G.hand.merged({"arc": 0.08, "round": NEAR if G.get("near", false) else Vector3.ZERO,
		"taken": func():
			Sfx.play("pickup", to_global(G.at))
			if _shown.has(kind):
				_shown[kind].visible = false,
		"put": func():
			taken.append(kind)
			_keep()
			box.add(kind, over(kind))
			Sfx.play("basket_drop"),
		"gone": func():
			busy = false
			took.emit(kind)}))


func give_back(kind: String) -> void:
	if busy or not kind in taken:
		return
	busy = true
	var G: Dictionary = GOODS[kind]
	var m := thing(kind)
	var last := [box.mid(kind)]
	HandMove.go(_hands(), m, func():
			if box.has(kind):
				last[0] = box.mid(kind)
			return _basket_at() * last[0], HandMove.world(func(): return global_transform * spot(kind)),
		G.hand.merged({"arc": 0.08, "lift": 0.16,
		"taken": func():
			taken.erase(kind)
			_keep()
			box.lift_out(kind, m, 0.3),
		"put": func():
			if _shown.has(kind):
				_shown[kind].visible = true
			Sfx.play("shelf_put", to_global(G.at)),
		"gone": func(): busy = false}))


func _basket_at() -> Transform3D:
	return _held.global_transform if is_instance_valid(_held) else hold_at(_hands(), HOLD, K)


func _keep() -> void:
	GameState.g["cart"] = {"night": int(GameState.g.night), "kinds": taken.duplicate()}


## Out of the door: the basket waits on the stack with your things in it.
func _leave() -> void:
	have = false
	_top.visible = true
	box.draw_in(_top)


## The basket goes back on the stack and everything in it on its shelf.
func put_back() -> void:
	have = false
	if _top:
		_top.visible = true
	taken = []
	GameState.g.erase("cart")
	box.clear()
	for k in _shown:
		_shown[k].visible = true


# ---------------------------------------------------------------- the counter

## What the counter offers while you have a basket, "" for its usual menu (shop.gd).
func counter_prompt() -> String:
	if is_instance_valid(till) and not busy:
		if till.state == "pay":
			return "E: pay %d coins" % sum() if can_pay() else "%d coins, you have %d" % [sum(), int(GameState.g.coins)]
		if till.state == "take":
			return "E: take bag"
	if busy or is_instance_valid(_packed):
		return " "
	if not have or taken.is_empty():
		return ""
	if not missing().is_empty():
		return "Still need " + _and(missing())
	if can_pay() and _clerk() != null:
		return "E: put down"
	return "E: pay %d coins" % sum() if can_pay() else "%d coins, you have %d" % [sum(), int(GameState.g.coins)]


## What is on Ada's list and not in the basket yet: the first night Walt waits for all of it. Any later day you buy what you like.
func missing() -> Array:
	return LIST.filter(func(k): return not k in taken and not got(k)) if Wake.on() and not Wake.did("bought") else []


static func _and(kinds: Array) -> String:
	return kinds[0] if kinds.size() == 1 else ", ".join(kinds.slice(0, -1)) + " and " + kinds[-1]


func can_pay() -> bool:
	return int(GameState.g.coins) >= sum() or Wake.on() and not Wake.did("bought")   # the first night Ada has paid Walt already, if her coins went on something else


## The basket goes down on the counter, each thing into a paper bag, and the bag into your hand.
func pay() -> void:
	if is_instance_valid(till) and not busy:
		if till.state == "pay":
			if not can_pay():
				return
			_spend(till.kinds)
			till.pay(_hands())
		elif till.state == "take":
			_take_bag()
		return
	if busy or taken.is_empty():
		return
	if not missing().is_empty():
		if _clerk():
			tell(_clerk(), "Ada's list says %s too. I'll wait." % _and(missing()))
		return
	if not can_pay():
		return
	busy = true
	var h := _hands()
	var kinds := PACK.filter(func(k): return k in taken)
	h.select_slot("shopbasket")
	h._process(0.0)
	var bk := Hands.clone_item("Grocery_basket")
	bk.position = ON_COUNTER
	bk.visible = false
	add_child(bk)
	_down = bk
	_packed = Hands.clone_item("Grocery_bag")
	_packed.position = BAG_AT
	_packed.scale = Vector3.ONE * 0.01
	add_child(_packed)
	Sfx.play("bag_open", to_global(BAG_AT))
	_packed.create_tween().tween_property(_packed, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var going := Hands.clone_item("Grocery_basket")
	var start := _held.global_transform
	have = false
	var was := h.hand_off(true)
	box.draw_in(going)
	HandMove.go(h, going, func(): return start, HandMove.world(func(): return bk.global_transform),
		{"left": true, "was": was, "in_hand": true, "at": _handle(going), "out_t": 0.01, "move_t": 0.5, "arc": 0.05,
		"put": func():
			bk.visible = true
			box.draw_in(bk)
			_fold(bk)
			Sfx.play("basket_down", to_global(ON_COUNTER)),
		"gone": _to_walt.bind(bk, kinds) if _clerk() else _pack.bind(bk, kinds, kinds.duplicate())})


## Set down, its handle swings over to the back and lies there, out of the way of whoever unpacks it; `up`: and stands again, to be taken by.
static func _fold(bk: Node3D, up := false) -> void:
	for h: Node3D in bk.find_children("*HandleCore*", "", true, false):
		var rest: Transform3D = h.get_meta("rest", h.transform)
		h.set_meta("rest", rest)
		var pin := Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0))
		h.create_tween().tween_method(func(a: float): h.transform = pin * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) * pin.affine_inverse() * rest, -1.3 if up else 0.0, 0.0 if up else -1.3, 0.4 if up else 0.55).set_trans(Tween.TRANS_SINE if up else Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		return


var till: RingUp         ## Walt at work on your basket
## Inside the shop's walls?
func indoors(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) < 3.84 and q.z < 0.0 and q.z > -7.84 and q.y > -1.0 and q.y < 4.0


## On the counter or already in Walt's hands.
func paying() -> bool:
	return is_instance_valid(till) or is_instance_valid(_packed)


var walt: Guest          ## tests: a clerk without the town

func _clerk() -> Guest:
	if walt:
		return walt
	var s := get_parent()
	var c = s.get("_clerk")   # not `is Shop`: this file must load without the town
	return s.clerk if c and s.clerk and not s.closing and c.job == null and not c._entering else null


func _to_walt(bk: Node3D, kinds: Array) -> void:
	busy = false
	var b := _clerk()
	if b == null:   # just off to supper: you pack it yourself
		busy = true
		_pack(bk, kinds.duplicate(), kinds)
		return
	till = RingUp.new()
	till.cart = self
	till.body = b
	till.basket = bk
	till.bag = _packed
	till.kinds = kinds
	if get_parent().get("_clerk"):
		get_parent()._clerk.job = till
	till.over.connect(_clear_counter)   # you walked out: unpaid, it all goes back; paid, the bag is yours
	till.paid.connect(func():   # Walt takes it by the handle, lifts it off his counter and sets it down behind (his hand goes with it: RingUp._farewell)
		if is_instance_valid(bk):
			_fold(bk, true)
			var tw := bk.create_tween().set_trans(Tween.TRANS_SINE).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_speed_scale(RingUp.SLOW)
			tw.tween_property(bk, "position", Vector3(RingUp.AWAY.x, 1.44, RingUp.AWAY.z), 0.6).set_ease(Tween.EASE_IN_OUT).set_delay(RingUp.GRAB)
			tw.tween_property(bk, "position", RingUp.AWAY, 0.6).set_ease(Tween.EASE_IN_OUT)
			tw.tween_callback(bk.queue_free))
	till.tree_exiting.connect(_settle_up)
	add_child(till)


## What is paid for is yours, also if you never took the bag.
func _settle_up() -> void:
	if is_instance_valid(till) and till.state in ["wait", "coins", "push", "take"]:
		till.state = "done"
		_yours(till.kinds)


func _clear_counter() -> void:
	_settle_up()
	if is_instance_valid(till):
		till.finish()
		till = null
	for x in [_down, _packed]:
		if is_instance_valid(x) and not x.is_queued_for_deletion():
			x.queue_free()
	_packed = null
	put_back()


## The hands were stopped short (Wake.let_go): the counter is cleared, and what was on its way to or from the basket is where it was.
func let_go() -> void:
	busy = false
	if paying():
		_clear_counter()
	for k in _shown:
		_shown[k].visible = not k in taken
	_top.visible = not have


func _spend(kinds: Array) -> void:
	GameState.g.coins = maxi(0, int(GameState.g.coins) - sum_of(kinds))


## The bag is yours from here on, whatever happens.
func _yours(kinds: Array) -> void:
	var bag: Array = GameState.g.get("bag", [])
	bag.append_array(kinds)
	bag.sort_custom(func(a, b): return PACK.find(a) < PACK.find(b))
	GameState.g["bag"] = bag
	GameState.n["shopped"] = true   # the map shows the way home (DriveMap.errand)
	GameState.g.erase("cart")
	if not "groceries" in TownFood.pile("togo"):
		TownFood.pile("togo").append("groceries")
	GameState.save_game(false)


func _take_bag() -> void:
	busy = true
	var kinds := till.kinds
	till.state = "done"
	_yours(kinds)
	var h := _hands()
	h._last_inv = h.inv_items()   # it is on the counter yet: not into the hands by itself
	HandMove.go(h, build_bag(kinds), HandMove.world(func(): return _packed.global_transform), hold_at.bind(h, BAG_HOLD, 1.0),
		{"left": true, "keep": true, "at": _handle(_packed), "move_t": 0.6, "clear": true,
		"taken": func(): _packed.visible = false,
		"put": func(was: Transform3D):
			busy = false
			_packed.queue_free()
			till.finish()
			till = null
			h.hand_over("togo", was, true)
			put_back()   # Walt fills the gaps
			paid.emit(kinds)})


func _pack(bk: Node3D, left: Array, kinds: Array) -> void:
	if left.is_empty():
		_ring_up(bk, kinds)
		return
	var k: String = left.pop_front()
	var G: Dictionary = GOODS[k]
	var i := kinds.size() - 1 - left.size()
	var m := thing(k)
	var last := [box.mid(k)]
	HandMove.go(_hands(), m, HandMove.world(func():
			if box.has(k):
				last[0] = box.mid(k)
			return bk.global_transform * last[0]), HandMove.world(func(): return _packed.global_transform * in_bag(k, kinds)),
		G.hand.merged({"out_t": 0.2, "move_t": 0.42, "back_t": 0.16, "arc": 0.17, "drop": 0.06,
		"taken": func(): box.lift_out(k, m, 0.25),
		"put": func():
			var o := thing(k)
			o.transform = in_bag(k, kinds)
			_packed.add_child(o)
			Sfx.play("bag_in", to_global(BAG_AT), 1.0, 1.0 + 0.05 * i),
		"gone": _pack.bind(bk, left, kinds)}))


## Where there is room in the bag, by who of Ada's list has it: [middle and foot, size].
const ROOM := {"flour": [Vector3(-0.064, 0.009, -0.042), Vector3(0.118, 0.3, 0.08)], "oats": [Vector3(0.064, 0.009, -0.042), Vector3(0.118, 0.3, 0.08)],
	"potatoes": [Vector3(0.0, 0.011, 0.046), Vector3(0.24, 0.095, 0.078)], "carrots": [Vector3(0.0, 0.14, 0.046), Vector3(0.24, 0.16, 0.078)]}
const WAYS := [Vector3.ZERO, Vector3(0, PI / 2.0, 0), Vector3(0, 0, PI / 2.0), Vector3(0, PI / 2.0, PI / 2.0)]   ## how a pair may lie
static var _sizes := {}


## How each stands in the bag with the rest of it (`all`): the tall ones at the back, the carrots' tops out over the rim. Ada's four have their own
## places; anything else takes one of those that are free, turned and made as small as it must be.
static func in_bag(kind: String, all: Array) -> Transform3D:
	if not kind in LIST:
		var free := ROOM.keys().filter(func(k): return not k in all)
		for k in PACK:
			if k in all and not k in LIST:
				var best := _in_room(k, ROOM[free[0]])
				var at = free[0]
				for f in free.slice(1):
					var x := _in_room(k, ROOM[f])
					if f != "carrots" and x.basis.get_scale().x > best.basis.get_scale().x + 0.01:   # on top of the others only when the rest is taken
						best = x
						at = f
				free.erase(at)
				if k == kind:
					return best
	var P: Array = {"potatoes": [Vector3(0.0, 0.011, 0.043), Vector3.ZERO, 0.68], "flour": [Vector3(-0.064, 0.009, -0.043), Vector3.ZERO, 0.88],
		"oats": [Vector3(0.064, 0.009, -0.043), Vector3.ZERO, 0.88], "carrots": [Vector3(0.05, 0.185, 0.012), Vector3(0, -PI / 2.0, -PI / 2.0), 0.82]}[kind]
	return Transform3D(Basis.from_euler(P[1]).scaled(Vector3.ONE * P[2]), P[0])


func _ring_up(bk: Node3D, kinds: Array) -> void:
	Sfx.play("coins", to_global(BAG_AT))
	_spend(kinds)
	_yours(kinds)
	taken = []
	GameState.g.erase("cart")
	var h := _hands()
	h._last_inv = h.inv_items()   # it is on the counter yet: not into the hands by itself
	HandMove.go(h, build_bag(kinds), HandMove.world(func(): return _packed.global_transform), hold_at.bind(h, BAG_HOLD, 1.0),
		{"left": true, "keep": true, "at": _handle(_packed), "move_t": 0.6, "clear": true,
		"taken": func(): _packed.visible = false,
		"put": func(was: Transform3D):
			busy = false
			_packed.queue_free()
			h.hand_over("togo", was, true)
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
		m.transform = in_bag(k, kinds)
		o.add_child(m)
	return o


## Held in the left hand by its strings (TownFood's "groceries").
static func hold_bag(h: Hands) -> Node3D:
	var g := Node3D.new()
	var o := build_bag(GameState.g.get("bag", []))
	o.name = "Bag"
	o.position = BAG_HOLD
	g.add_child(o)
	left_arm(h, g, 0.0075)
	return g


## As large as it fits in there.
static func _in_room(kind: String, room: Array) -> Transform3D:
	if not _sizes.has(kind):
		var o := thing(kind)
		_sizes[kind] = RingUp._box(o)
		o.free()
	var best := Transform3D(Basis.from_scale(Vector3.ONE * 0.01), room[0])
	for w in WAYS.slice(0, 4 if GOODS[kind].has("many") else 2):
		var b: AABB = Transform3D(Basis.from_euler(w), Vector3.ZERO) * (_sizes[kind] as AABB)
		var k := minf(0.88, minf(room[1].x / b.size.x, minf(room[1].y / b.size.y, room[1].z / b.size.z)))
		if k > best.basis.get_scale().x + 0.01:
			best = Transform3D(Basis.from_euler(w).scaled(Vector3.ONE * k), room[0] - k * Vector3(b.get_center().x, b.position.y, b.get_center().z))
	return best


# ---------------------------------------------------------------- home: onto the pantry shelves

## Bought or already put away.
static func got(kind: String) -> bool:
	return kind in GameState.g.get("bag", []) or GameState.g.get("shelves") is Array and kind in GameState.g.shelves


## Skipped jobs (Wake.do_for_you): the shopping done, and the shelves filled.
static func give_all() -> void:
	var g := GameState.g
	for c in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("shop_basket"):
		c.put_back()
	for k in LIST:
		if not got(k):
			g.bag.append(k)
	g.bag.sort_custom(func(a, b): return PACK.find(a) < PACK.find(b))
	if not g.bag.is_empty() and not "groceries" in TownFood.pile("togo"):
		TownFood.pile("togo").append("groceries")


static func stock_all() -> void:
	var g := GameState.g
	for k in g.bag:
		Pantry.put(k)
		if g.get("shelves") is Array and not k in g.shelves:
			g.shelves.append(k)
	g.bag = []
	TownFood.pile("togo").erase("groceries")
	(Engine.get_main_loop() as SceneTree).call_group("cooking", "show_shelves")


static func unpack_label() -> String:
	var bag: Array = GameState.g.get("bag", [])
	if HandMove.running > 0 or bag.is_empty():
		return ""
	return "E: put away"


## The next thing out of the bag and onto its shelf.
static func unpack() -> void:
	var bag: Array = GameState.g.get("bag", [])
	var tree := Engine.get_main_loop() as SceneTree
	var cook := tree.get_first_node_in_group("cooking") as Cooking
	if HandMove.running > 0 or bag.is_empty() or cook == null:
		return
	var h: Hands = tree.get_first_node_in_group("player").hands
	if h.held_key_now() != "togo" or TownFood.top("togo") != "groceries":
		TownFood.pile("togo").erase("groceries")   # on top, and in your hand
		TownFood.pile("togo").append("groceries")
		h.select_slot("togo")
		h.held_key = "~"
		h._process(0.0)
	var k: String = bag[-1]
	var G: Dictionary = GOODS[k]
	var held := h.held.get_node("Bag") as Node3D
	# it comes up over the rim to meet the hand, which has it by its right side with the arm straight up from below: down in the bag the arm would come through the paper
	var size := RingUp._box(held.get_node(NodePath(k)))   # of a recipe's own thing: a palm on its side
	var mid := size.get_center()
	var wide := size.size.x / 2.0
	var grip: Dictionary = {"flour": {"at": Vector3(0.07, 0.17, 0.0)}, "oats": {"at": Vector3(0.066, 0.15, 0.0)}, "potatoes": {"at": Vector3(0.0, 0.06, 0.0), "side": 0.085},
		"carrots": {"at": Vector3(-0.06, 0.03, 0.0), "side": 0.05}}.get(k, {"at": mid, "side": wide})
	var up := Transform3D(Basis.IDENTITY, {"flour": Vector3(0.128, 0.15, 0), "oats": Vector3(0, 0.15, 0), "potatoes": Vector3(0.06, 0.24, -0.03), "carrots": Vector3(0, 0.06, 0)}.get(k, Vector3(0.03, 0.2, 0)))
	var lay := in_bag(k, bag)
	var peek := held.get_node(NodePath(k)) as Node3D
	peek.create_tween().tween_property(peek, "transform", up * lay, 0.3).set_trans(Tween.TRANS_SINE)
	HandMove.go(h, thing(k), func(): return (held.global_transform if is_instance_valid(held) else hold_at(h, BAG_HOLD, 1.0)) * up * lay, HandMove.world(cook.shelf_spot.bind(k)),
		grip.merged({"lift": 0.1, "steady": Vector3(0.25, -0.8, 0.55), "along": Vector3.DOWN, "back": null if grip.has("side") else Vector3.RIGHT, "pose": "flat", "out_t": 0.32, "move_t": 0.75, "back_t": 0.6,
		"taken": func():
			if is_instance_valid(held):
				held.get_node(NodePath(k)).visible = false
			Sfx.play("bag_in"),
		"put": func(): _put_away(k, cook)}))


static func _put_away(k: String, cook: Cooking) -> void:
	var g := GameState.g
	g.bag.erase(k)
	if g.get("shelves") is Array and not k in g.shelves:
		g.shelves.append(k)
	Pantry.put(k)
	cook.show_shelves()
	Sfx.play("shelf_put", cook.shelf_spot(k).origin)
	if g.bag.is_empty():
		TownFood.pile("togo").erase("groceries")
		var h: Hands = cook.get_tree().get_first_node_in_group("player").hands
		var empty := Hands.clone_item("Grocery_bag")
		var was := h.hand_off(true)
		HandMove.go(h, empty, hold_at.bind(h, BAG_HOLD, 1.0), func(): return hold_at(h, BAG_HOLD + Vector3(-0.1, -0.6, 0.1), 1.0),
			{"left": true, "was": was, "in_hand": true, "at": _handle(empty), "out_t": 0.01, "back_t": 0.01, "arc": 0.0})
	GameState.save_game()
