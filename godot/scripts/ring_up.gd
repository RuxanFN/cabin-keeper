class_name RingUp
extends Node
## Walt at the till (shop_basket.gd): he takes each thing out of the basket on his counter, keys it in with the other hand (the price flag climbs), and
## stands it in a paper bag; you pay, he sweeps the coins into the till and slides the bag over. Everything is in the shop's own space. While this
## runs it has the clerk's body (TownClerk.job). Walk off before you have paid and it all goes back; after, and the bag is yours all the same.

signal paid
signal over

const FLOOR := 0.35
const BEHIND := -5.92                       ## Walt's z, up against the counter
const X_BASKET := -0.08
const X_TILL := 0.88
const TILL := Vector3(1.30, 1.34, -5.2)     ## the register's foot (glb_holes.py moved it here, beside where he bags)
const KEYS := Vector3(1.27, 1.59, -5.34)
const FLAG := Vector3(1.16, 1.90, -5.06)
const COINS := Vector3(0.68, 1.34, -4.915)
const GO := 0.5
const TAKE := 0.28
const BACK := 0.5
const KEY := 0.5
const BAG := 0.48
## What Walt says: one of each, never the same twice running.
const HELLO := ["Evening. Find everything?", "Back again! Let's see what you've got.", "Set it right there. I'll ring you up."]
const SAYS := {
	"potatoes": ["Good potatoes, these. Made for soup.", "Potatoes. You can't go wrong with those."],
	"flour": ["Flour. Mind the corner, it leaks.", "Flour. Baking something?"],
	"oats": ["Oats. My breakfast for forty years.", "Oats. They'll keep all winter."],
	"carrots": ["And carrots. Fresh this morning.", "Carrots. The cat won't eat them. I've tried."],
}
const BYE := ["Here you go. Drive safe, the road's icy.", "All yours. Keep warm up there.", "Thank you kindly. Say hello to Biscuit."]

var cart: ShopBasket
var body: Guest
var basket: Node3D
var bag: Node3D
var kinds: Array
var state := "ring"      ## ring, pay, coins, push, take
var total := 0
var _left: Array
var _k := ""
var _t := 0.0
var _x := 0.4
var _x0 := 0.4
var _z0 := 0.0
var _y := 0.0
var _item: Node3D
var _in_hand := false
var _s := {"arm": [Quaternion(), Quaternion()], "elbow": [Quaternion(), Quaternion()]}
var _flag: Node3D
var _num: Label3D
var _pop := 0.0
var _keyed := 0
var _coins: Node3D


func _ready() -> void:
	name = "RingUp"
	_left = kinds.duplicate()
	_left.reverse()   # the first to go in the bag is popped first
	var at := _shop().to_local(body.global_position)
	_x = at.x
	_x0 = at.x
	_z0 = at.z
	_y = at.y
	for i in 2:
		_s.arm[i] = body.arms[i].quaternion
		_s.elbow[i] = body.elbows[i].quaternion
	_flag = Hands.clone_item("Till_flag")
	_flag.position = FLAG
	_flag.scale = Vector3(1, 0.01, 1)
	cart.add_child(_flag)
	_num = Label3D.new()
	_num.font = load(UiStyle.PIXEL)
	_num.font_size = 64
	_num.pixel_size = 0.0012
	_num.outline_size = 0
	_num.modulate = Color("#7A2A1E")
	_num.position = Vector3(0, 0.118, 0.0085)
	_num.shaded = true
	_flag.add_child(_num)
	if Wake.on():
		cart.tell(body, "So you're Ada's %s! She said you'd come." % ("grandson" if GameState.g.get("keeper", "f") == "m" else "granddaughter"))
	else:
		cart.tell(body, _one("hello", HELLO))
	_next()


static var _last := {}

static func _one(what: String, of: Array) -> String:
	var i := randi() % of.size()
	if i == _last.get(what, -1):
		i = (i + 1) % of.size()
	_last[what] = i
	return of[i]


func _shop() -> Node3D:
	return cart


func _exit_tree() -> void:
	for x in [_flag, _item, _coins]:
		if is_instance_valid(x):
			x.queue_free()


func _next() -> void:
	_t = 0.0
	_keyed = 0
	if _left.is_empty():
		state = "pay"
		_k = ""
		cart.tell(body, "That's %d coins, please." % total)
		return
	_k = _left.pop_back()


func _physics_process(dt: float) -> void:
	if state == "done":
		return
	if not is_instance_valid(body):   # the town has gone to sleep around you
		_give_up()
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and cart.to_local(p.global_position).distance_to(Vector3(0, FLOOR, -4.4)) > 9.0:
		_give_up()
		return
	_t += dt
	var hand := [null, null]   # where each hand goes, in the shop
	var want_x := X_TILL
	match state:
		"ring":
			want_x = _ring(hand)
		"coins":
			var c := COINS + Vector3(0, 0.05, 0)
			hand[0] = c.lerp(KEYS + Vector3(0, -0.12, -0.02), smoothstep(0.45, 0.85, _t))
			if _t > 0.42 and is_instance_valid(_coins) and _coins.get_parent() == cart:
				_coins.position = cart.to_local(_palm(0)) - Vector3(0, 0.035, 0)
			if _t > 0.9 and _keyed == 0:
				_keyed = 1
				if is_instance_valid(_coins):
					_coins.queue_free()
				Sfx.play("till", cart.to_global(TILL))
			if _t > 1.35:
				state = "push"
				_t = 0.0
		"push":
			var q := smoothstep(0.35, 0.8, _t)
			bag.position = ShopBasket.BAG_AT + Vector3(0, 0, 0.05 * q)
			for i in 2:
				hand[i] = bag.position + Vector3(0.155 if i == 0 else -0.155, 0.17, -0.10) if _t < 0.95 else null
			want_x = 0.55
			if _t > 1.15:
				state = "take"
				cart.tell(body, "Now go light that kitchen up. Drive safe!" if Wake.on() else _one("bye", BYE))
				paid.emit()
		"take":
			want_x = 0.55
			if _t < 0.8 and is_instance_valid(basket):
				hand[1] = basket.position + Vector3(0.17, 0.16, -0.02)
	_x = lerpf(_x, want_x, 1.0 - exp(-dt * 7.0))
	var at := Vector3(_x, _y, lerpf(_z0, BEHIND, smoothstep(0.0, 1.0, minf(1.0, absf(_x - _x0) * 3.0 + _t + float(kinds.size() - _left.size() - 1)))))
	var par := body.get_parent() as Node3D
	body.global_position = cart.to_global(at)
	var turn := clampf((want_x - _x) * 0.9, -0.5, 0.5)
	body.rotation.y = lerp_angle(body.rotation.y, (par.global_basis.inverse() * cart.global_basis).get_euler().y + turn, 1.0 - exp(-dt * 8.0))
	body.torso.rotation = Vector3(0.10 if state == "ring" else 0.03, 0, -turn * 0.12)
	body.stand(dt)
	for i in 2:
		var to: Vector3 = body.to_local(cart.to_global(hand[i])) if hand[i] != null else Vector3(0.27 if i == 0 else -0.27, 0.74, 0.08)
		TownHold._reach(body, _s, i, to, dt)
	if _in_hand and is_instance_valid(_item):
		var a := ShopBasket.lie(_k).basis
		var b := ShopBasket.in_bag(_k).basis
		var how := Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), _turn)).scaled(a.get_scale().lerp(b.get_scale(), _turn))
		_item.global_transform = Transform3D(cart.global_basis * how, _palm(1) - cart.global_basis.y * _hang(_k) + cart.global_basis.z * 0.05)
	_pop = move_toward(_pop, 1.0 if total > 0 else 0.0, dt * 5.0)
	var e := 1.0 - pow(1.0 - _pop, 3.0)
	_flag.scale = Vector3(1, maxf(0.01, e * (1.0 + 0.25 * sin(_pop * PI))), 1)
	_flag.position.y = FLAG.y + 0.012 * maxf(0.0, _bump)
	_bump = move_toward(_bump, 0.0, dt * 4.0)


var _bump := 0.0
var _turn := 0.0       ## the thing in his hand: 0 as it lay in the basket .. 1 as it goes in the bag

## One thing: out of the basket, keyed in, into the bag. Where he should stand.
func _ring(hand: Array) -> float:
	var from := cart.to_local(basket.to_global(ShopBasket.lie(_k).origin)) + Vector3(0, _hang(_k), 0)
	var into := bag.position + ShopBasket.in_bag(_k).origin + Vector3(0, _hang(_k), 0)
	var chest := Vector3(_x - 0.12, 1.60, BEHIND + 0.56)
	var t := _t
	_turn = smoothstep(0.0, BAG * 0.5, t - GO - TAKE - BACK - KEY)
	if t < GO + TAKE:
		hand[1] = from + Vector3(0, 0.1 * (1.0 - smoothstep(GO - 0.15, GO + TAKE - 0.06, t)), 0)
		return X_BASKET
	if not _in_hand and _keyed == 0:
		_in_hand = true
		if _left.size() < kinds.size() - 1:   # over the first he is still saying hello
			cart.tell(body, _one(_k, SAYS[_k]))
		_item = ShopBasket.thing(_k)
		cart.add_child(_item)
		basket.get_node(NodePath(_k)).visible = false
		Sfx.play("pickup", cart.to_global(ShopBasket.ON_COUNTER), 0.8)
	t -= GO + TAKE
	if t < BACK:
		hand[1] = from.lerp(chest, smoothstep(0.0, BACK, t)) + Vector3(0, 0.08 * sin(PI * t / BACK), 0)
		hand[0] = KEYS + Vector3(0, 0.07, 0) if t > BACK * 0.5 else null
		return X_TILL
	t -= BACK
	if t < KEY:   # two keys, and the flag jumps
		hand[1] = chest
		hand[0] = KEYS + Vector3(0.03 if t > KEY * 0.5 else -0.03, 0.055 * absf(cos(t / KEY * TAU)), 0)
		if _keyed == 0 and t > KEY * 0.25:
			_keyed = 1
			Sfx.play("till_key", cart.to_global(TILL))
		if _keyed == 1 and t > KEY * 0.75:
			_keyed = 2
			total += int(ShopBasket.GOODS[_k].price)
			_num.text = str(total)
			_bump = 1.0
			Sfx.play("till_ding", cart.to_global(TILL), 1.0, 1.0 + 0.04 * (kinds.size() - _left.size()))
		return X_TILL
	t -= KEY
	var over_ := into + Vector3(0, 0.2, 0)
	hand[1] = chest.lerp(over_, smoothstep(0.0, BAG * 0.55, t)).lerp(into, smoothstep(BAG * 0.55, BAG, t))
	if t >= BAG + 0.05:
		_in_hand = false
		_item.queue_free()
		var m := ShopBasket.thing(_k)
		m.name = _k
		m.transform = ShopBasket.in_bag(_k)
		bag.add_child(m)
		Sfx.play("bag_in", cart.to_global(ShopBasket.BAG_AT))
		_next()
	return X_TILL


func _hang(k: String) -> float:
	return {"flour": 0.12, "oats": 0.11, "carrots": 0.07, "potatoes": 0.06}[k]


func _palm(i: int) -> Vector3:
	return body.to_global(TownHold._hand(body, i))


## Your coins, across the counter.
func pay(h: Hands) -> void:
	state = "wait"
	var c := cart   # not this node's own: you may walk off with the hand still on its way back
	HandMove.go(h, Hands.clone_item("Grocery_coins"), func(): return (h.view_camera() as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.25, -0.45, -0.35)),
		HandMove.world(func(): return c.global_transform * Transform3D(Basis.IDENTITY, COINS)), {"in_hand": true, "out_t": 0.15, "at": Vector3(0, -0.006, 0.01), "pose": "flat", "palm_up": true, "drop": 0.03, "arc": 0.03,
		"put": func():
			_coins = Hands.clone_item("Grocery_coins")
			_coins.position = COINS
			cart.add_child(_coins)
			Sfx.play("coins", cart.to_global(COINS))
			_keyed = 0
			_t = 0.0
			state = "coins"})


func _give_up() -> void:
	over.emit()
	queue_free()
