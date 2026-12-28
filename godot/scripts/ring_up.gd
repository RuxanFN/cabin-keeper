class_name RingUp
extends Node
## Walt at the till (shop_basket.gd): he draws your basket to his side of the counter, tips it toward him, takes each thing out of it, keys it in with
## the other hand, and lowers it into a paper bag he holds open; he says what it comes to, you toss the coins on the counter, he sweeps
## them up into the till, slides the bag over and stows the basket.
## Everything is in the shop's own space. While this runs it has the clerk's body (TownClerk.job): he shifts from foot to foot with the gait's own
## steps, leans from the hips, and his head goes to what he is at. Each hand is sent somewhere (`_send`), and what happens when is a list (`_at`).
## Walk off before you have paid and it all goes back; after, and the bag is yours all the same.

signal paid
signal over

const FLOOR := 0.35
const BEHIND := -5.85                       ## Walt's z, up against the counter (its edge is at -5.53)
const PULLED := Vector3(0.06, 1.34, -5.36)  ## the basket once he has drawn it in
const AWAY := Vector3(-0.16, 0.7, -5.68)    ## and under the counter
const X_BASKET := 0.47                      ## where he stands for what
const X_TILL := 0.82
const X_BAG := 0.52
const TILL := Vector3(1.30, 1.34, -5.2)     ## the register's foot (glb_holes.py moved it here, beside where he bags)
const KEYS := Vector3(1.24, 1.59, -5.36)
const DRAWER := Vector3(1.16, 1.46, -5.42)
const COINS := Vector3(0.60, 1.34, -5.10)     ## in front of the bag, clear of the bell
const TIP := 0.38                           ## rad the basket leans to him, its near rim down out of the way of his arm
const PUSHED := 0.2                         ## m the bag goes over to you
const RIM := 0.33                           ## m over the counter his hand stays above the open bag: he lets go there
const PACE := 0.75                          ## m/s along the counter
const OUT := 0.10                           ## m a thing hangs before his palm, for you to see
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
var state := "ring"      ## ring, pay, wait, coins, push, take, done
var total := 0
var _left: Array
var _k := ""
var _t := 0.0
var _cues := []          ## [s, what], still to come
var _x := 0.4
var _vx := 0.0
var _x0 := 0.4           ## where he stood before
var _z0 := 0.0
var _z := 0.0
var _y := 0.0
var _want_x := X_BASKET
var _hand := [{}, {}]    ## left (the till's side), right: {from, to (null: down by his side), t, secs, arc}
var _lift := [1.2, 1.2]  ## rad each elbow is out from hanging: high as he reaches into the basket, so the forearm comes down over the rim
var _lean := Vector3.ZERO    ## the torso: forward, turned, tipped
var _want_lean := Vector3.ZERO
var _look = null         ## what he looks at, in the shop (null: you)
var _head := Vector2.ZERO
var _item: Node3D
var _hold := {}          ## how the thing in his hand came out of the basket
var _coins: Node3D
var _coins_held := false
var _wave := 0.0


func _ready() -> void:
	name = "RingUp"
	_left = kinds.duplicate()
	_left.reverse()   # the first to go in the bag is popped first
	var at := cart.to_local(body.global_position)
	_x = at.x
	_x0 = at.x
	_z0 = at.z
	_z = at.z
	_y = at.y
	_lean = body.torso.rotation
	_head = Vector2(body.head.rotation.x, body.head.rotation.y)
	for i in 2:
		_hand[i] = {"from": cart.to_local(_palm(i)), "to": null, "t": 0.0, "secs": 0.3, "arc": 0.0}
	if Wake.on():
		cart.tell(body, "So you're Ada's %s! She said you'd come." % ("grandson" if GameState.g.get("keeper", "f") == "m" else "granddaughter"))
	else:
		cart.tell(body, _one("hello", HELLO))
	_draw_in()


static var _last := {}

static func _one(what: String, of: Array) -> String:
	var i := randi() % of.size()
	if i == _last.get(what, -1):
		i = (i + 1) % of.size()
	_last[what] = i
	return of[i]


func _exit_tree() -> void:
	for x in [_item, _coins]:
		if is_instance_valid(x):
			x.queue_free()


# ---------------------------------------------------------------- what he does, when

func _at(s: float, what: Callable) -> void:
	_cues.append([s, what])


func _begin() -> void:
	_t = 0.0
	_cues = []


## A hand on its way to `to` (null: down by his side), `arc` m higher halfway.
func _send(i: int, to, secs: float, arc := 0.0) -> void:
	_hand[i] = {"from": _hand_at(i), "to": to, "t": 0.0, "secs": secs, "arc": arc}


func _hand_at(i: int) -> Vector3:
	var h: Dictionary = _hand[i]
	var to: Vector3 = h.to if h.to != null else cart.to_local(body.to_global(Vector3(0.27 if i == 0 else -0.27, 0.74, 0.08)))
	var q := clampf(h.t / h.secs, 0.0, 1.0)
	return (h.from as Vector3).lerp(to, q * q * q * (10.0 + q * (6.0 * q - 15.0))) + Vector3(0, h.arc * sin(PI * smoothstep(0.0, 1.0, q)), 0)


## Leaning over: forward, turned (+ the right shoulder ahead), tipped (+ to the basket's side).
func _bow(fore: float, turn: float, tip: float) -> void:
	_want_lean = Vector3(fore, turn, tip)


## A mitten on the counter's edge before him.
func _rest_on(i: int, x: float) -> Vector3:
	return Vector3(x + (0.27 if i == 0 else -0.27), 1.39, -5.47)


## Both hands on your basket, and it slides over to his side.
func _draw_in() -> void:
	_begin()
	_want_x = 0.18
	_look = null
	var rim := Vector3(0.16, 0.13, -0.02)
	var at := basket.position
	_at(0.25, func():
		_look = at
		_bow(0.42, 0.0, 0.0)
		for i in 2:
			_send(i, at + rim * Vector3(1.0 if i == 0 else -1.0, 1, 1), 0.5, 0.06))
	_at(0.82, func():
		_bow(0.16, 0.0, 0.0)
		Sfx.play("shelf_put", cart.to_global(at), 0.5, 0.8)
		basket.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_method(func(q: float): basket.position = at.lerp(PULLED, q * q * q * (10.0 + q * (6.0 * q - 15.0))), 0.0, 1.0, 0.55)
		for i in 2:
			_send(i, PULLED + rim * Vector3(1.0 if i == 0 else -1.0, 1, 1), 0.55))
	_at(1.45, _tip.bind(TIP))
	_at(1.7, _next)


## The basket leans toward him by `to` rad, on its near bottom edge.
func _tip(to: float) -> void:
	var a := -basket.rotation.x
	basket.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_method(func(r: float):
		basket.rotation.x = -r
		basket.position = PULLED + Vector3(0, 0.1 * sin(r), 0), a, to, 0.28).set_trans(Tween.TRANS_SINE)


## The next thing: out of the basket, keyed in, into the bag.
func _next() -> void:
	_begin()
	if _left.is_empty():
		_ask()
		return
	_k = _left.pop_back()
	var k := _k
	var first := _left.size() == kinds.size() - 1
	var grab := [Vector3.ZERO]
	_item = ShopBasket.thing(k)
	var box := _box(_item)
	_item.visible = false
	cart.add_child(_item)
	_look = PULLED + Vector3(0, 0.1, 0)
	_want_x = X_BASKET
	_bow(0.08, 0.10, 0.05)   # over it and no nearer: his arm only folds so far, and the hand would come out past the far rim
	_send(0, _rest_on(0, X_BASKET), 0.45, 0.05)
	_send(1, PULLED + Vector3(0, 0.3, 0), 0.32, 0.12)
	_at(0.30, func():   # down on it, wherever it has rolled to
		var x := basket.transform * cart.box.mid(k)
		var b := x * box
		grab[0] = Vector3(b.get_center().x, maxf(b.end.y - 0.03, PULLED.y + 0.15), minf(b.get_center().z, PULLED.z - 0.06))   # his mitten reaches on past it: never over the far rim
		_look = grab[0]
		_send(1, grab[0], 0.26))
	_at(0.64, func():
		var x := basket.transform * cart.box.mid(k)
		_hold = {"rot": x.basis.get_rotation_quaternion(), "k": x.basis.get_scale(), "off": x.origin - cart.to_local(_palm(1)), "t": 0.0}
		cart.box.lift_out(k, _item, 0.3)
		_item.visible = true
		_carry(0.0)
		Sfx.play("pickup", cart.to_global(PULLED), 0.8)
		_look = _item
		_bow(0.10, 0.0, 0.03)
		_send(1, Vector3(0.27, 1.76, -5.36), 0.55, 0.05))
	_at(0.84, func():
		if not first:   # over the first he is still saying hello
			cart.tell(body, _one(k, SAYS[k])))
	_at(1.0, func():
		_want_x = X_TILL
		_send(0, KEYS + Vector3(-0.03, 0.08, 0), 0.42, 0.06)
		_send(1, Vector3(0.67, 1.74, -5.38), 0.5, 0.04))
	_at(1.3, func():
		_look = KEYS
		_bow(0.16, -0.22, -0.05))
	for i in 2:   # two keys, each a short stab
		var key := KEYS + Vector3(-0.03 + 0.07 * i, 0, 0)
		_at(1.46 + 0.28 * i, func(): _send(0, key, 0.09))
		_at(1.56 + 0.28 * i, func():
			Sfx.play("till_key", cart.to_global(TILL))
			_send(0, key + Vector3(0.035, 0.07, 0), 0.15))
	_at(1.92, func():
		total += int(ShopBasket.GOODS[k].price)
		_look = null
		Sfx.play("till_ding", cart.to_global(TILL), 1.0, 1.0 + 0.04 * (kinds.size() - _left.size())))
	var into := bag.position + ShopBasket.in_bag(k).origin + Vector3(0, _hang(k), -OUT)
	into.y = maxf(into.y, bag.position.y + RIM)
	var top := into + Vector3(0, 0.08, 0)
	_at(2.02, func():
		_want_x = X_BAG
		_bow(0.12, 0.06, 0.0)
		_send(0, bag.position + Vector3(0.15, 0.24, -0.03), 0.42, 0.04)   # it holds the bag open
		_send(1, top, 0.42, 0.05))
	_at(2.2, func(): _look = bag.position + Vector3(0, 0.2, 0))
	_at(2.46, func():
		_bow(0.24, 0.08, 0.0)
		_send(1, into, 0.3))
	_at(2.78, func():
		var o := _item
		_item = null
		o.name = k
		o.reparent(bag)
		var was := o.transform
		var home := ShopBasket.in_bag(k)
		o.create_tween().tween_method(func(q: float): o.transform = was.interpolate_with(home, q), 0.0, 1.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_send(1, top, 0.2))
	_at(2.92, func(): Sfx.play("bag_in", cart.to_global(bag.position)))
	_at(3.0, _next)


## All in: what it comes to.
func _ask() -> void:
	state = "pay"
	_k = ""
	_want_x = X_BAG
	_look = null
	_bow(0.03, 0.0, 0.0)
	_send(1, _rest_on(1, X_BAG), 0.45, 0.05)
	_tip(0.0)
	_send(0, COINS + Vector3(0.04, 0.16, -0.06), 0.5, 0.03)   # there, on the counter
	cart.tell(body, "That's %d coins, please." % total)
	_at(1.3, func(): _send(0, _rest_on(0, X_BAG), 0.5, 0.04))


func _take_coins() -> void:
	state = "coins"
	_begin()
	_look = COINS
	_want_x = X_BAG
	_bow(0.42, -0.35, 0.0)
	_send(0, COINS + Vector3(0, 0.06, -0.03), 0.42, 0.08)
	_at(0.3, _gather)
	_at(0.55, func():
		_coins_held = true
		_look = DRAWER
		_want_x = X_TILL
		_bow(0.14, -0.15, -0.04)
		_send(0, DRAWER, 0.55, 0.12))
	_at(1.08, func():
		_coins_held = false
		if is_instance_valid(_coins):
			_coins.queue_free()
		Sfx.play("till", cart.to_global(TILL)))
	_at(1.3, _push)


func _push() -> void:
	state = "push"
	_begin()
	_look = bag.position + Vector3(0, 0.15, 0)
	_want_x = bag.position.x
	_bow(0.18, 0.0, 0.0)
	var from := bag.position
	var to := from + Vector3(0, 0, PUSHED)
	var side := func(i: int): return Vector3(0.155 if i == 0 else -0.155, 0.13, -0.06)
	for i in 2:
		_send(i, from + side.call(i), 0.45, 0.10)
	_at(0.5, func():
		_bow(0.42, 0.0, 0.0)
		_look = null
		bag.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_method(func(q: float): bag.position = from.lerp(to, q * q * q * (10.0 + q * (6.0 * q - 15.0))), 0.0, 1.0, 0.45)
		for i in 2:
			_send(i, to + side.call(i), 0.45))
	_at(1.02, func():
		cart.tell(body, "Now go light that kitchen up. Drive safe!" if Wake.on() else _one("bye", BYE))
		_farewell()
		paid.emit())


## Yours. He stows the basket under the counter and waves you off.
func _farewell() -> void:
	state = "take"
	_begin()
	_look = null
	_bow(0.03, 0.0, 0.0)
	_send(0, _rest_on(0, X_BAG), 0.4, 0.04)
	_send(1, PULLED + Vector3(0.16, 0.13, -0.02), 0.5, 0.06)
	_at(0.3, func():
		_want_x = X_BASKET
		_look = PULLED)
	_at(0.62, func(): _bow(0.22, 0.0, 0.1))
	_at(1.1, func():
		_look = null
		_bow(0.02, 0.0, 0.0)
		_send(1, null, 0.5))
	_at(1.25, func(): _send(0, Vector3(X_BASKET + 0.42, 1.80, -5.55), 0.4))
	_at(1.6, func(): _wave = 1.3)
	_at(2.9, func(): _send(0, _rest_on(0, X_BASKET), 0.5))


## You have the bag, or walked off: back to where he stood, and the body is the clerk's again.
func finish() -> void:
	if state == "bye":
		return
	state = "bye"
	_begin()
	_k = ""
	_hold = {}
	if is_instance_valid(_item):
		_item.queue_free()
	if is_instance_valid(_coins):
		_coins.queue_free()
	_wave = 0.0
	_look = null
	_want_x = _x0
	_bow(0.0, 0.0, 0.0)
	for i in 2:
		_send(i, null, 0.5)
	_at(1.4, queue_free)


# ---------------------------------------------------------------- his body

func _physics_process(dt: float) -> void:
	if not is_instance_valid(body):   # the town has gone to sleep around you
		if state != "bye":
			over.emit()
		queue_free()
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if state != "bye" and p and cart.to_local(p.global_position).distance_to(Vector3(0, FLOOR, -4.4)) > 9.0:
		over.emit()   # shop_basket.gd clears the counter, and calls `finish`
	_t += dt
	while not _cues.is_empty() and _t >= _cues[0][0]:
		var c: Callable = _cues.pop_front()[1]
		c.call()
		if is_queued_for_deletion():
			return
	for h in _hand:
		h.t += dt
	_stance(dt, p)
	for i in 2:
		var to := _hand_at(i)
		if i == 0 and _wave > 0.0:
			_wave -= dt
			to.x += 0.07 * sin(_wave * 15.0) * smoothstep(0.0, 0.25, _wave) * smoothstep(1.3, 1.1, _wave)
		if i == 1 and state == "take" and is_instance_valid(basket) and _t > 0.5 and _t < 1.1:
			to = basket.position + Vector3(0.16, 0.13, -0.02)
			_hand[1].from = to
		var over := i == 1 and state == "ring" and to.x < PULLED.x + 0.22 and _k != ""
		_lift[i] = lerpf(_lift[i], 2.3 if over or i == 0 and state == "coins" else 1.2, 1.0 - exp(-dt * 9.0))
		body.reach_held(i, cart.to_global(to), body.hand_offs[i], 0.0, _lift[i])
		body._reached[i] = true
	if not _hold.is_empty() and is_instance_valid(_item):
		_carry(dt)
	if _coins_held and is_instance_valid(_coins):
		_coins.position = cart.to_local(_palm(0)) - Vector3(0, 0.035, 0)


## Along the counter in real steps, the torso leaning from the hips, the head on what he is at.
func _stance(dt: float, p: Node3D) -> void:
	var go := clampf((_want_x - _x) * 6.0, -PACE, PACE)
	_vx = move_toward(_vx, go, dt * 4.0)
	_x += _vx * dt
	var z := _z0 if state == "bye" else BEHIND
	var vz := clampf((z - _z) * 5.0, -0.5, 0.5)
	_z += vz * dt
	body.global_position = cart.to_global(Vector3(_x, _y, _z))
	var yaw: float = ((body.get_parent() as Node3D).global_basis.inverse() * cart.global_basis).get_euler().y
	body.rotation.y = lerp_angle(body.rotation.y, yaw + _vx * 0.25, 1.0 - exp(-dt * 8.0))
	var going := Vector2(_vx, vz).length()
	body._gaiter().walk(dt, going if going > 0.08 else 0.0, false)
	_lean = _lean.lerp(_want_lean, 1.0 - exp(-dt * 7.0))
	body.torso.rotation = _lean + Vector3(0.008 * sin(Time.get_ticks_msec() * 0.0018), 0, 0)   # breathing
	body.gaiter._hang()
	var at: Vector3
	if _look is Node3D and is_instance_valid(_look):
		at = _look.global_position
	elif _look is Vector3:
		at = cart.to_global(_look)
	elif p:
		at = p.global_position + Vector3(0, 1.55, 0)
	var d: Vector3 = body.torso.to_local(at) - body.head.position - Vector3(0, 0.12, 0)
	var to := Vector2(clampf(atan2(-d.y, Vector2(d.x, d.z).length()), -0.25, 0.42), clampf(atan2(d.x, d.z), -0.75, 0.75))
	_head = _head.lerp(to, 1.0 - exp(-dt * 8.0))
	body.head.rotation = Vector3(_head.x, _head.y, 0)


## The thing in his right hand: as it lay in the basket, then upright under the palm, as it goes in the bag.
func _carry(dt: float) -> void:
	_hold.t += dt
	var q := smoothstep(0.0, 0.5, _hold.t)
	var b := ShopBasket.in_bag(_k).basis
	var how := Basis((_hold.rot as Quaternion).slerp(b.get_rotation_quaternion(), q)).scaled((_hold.k as Vector3).lerp(b.get_scale(), q))
	_item.transform = Transform3D(how, cart.to_local(_palm(1)) + (_hold.off as Vector3).lerp(Vector3(0, -_hang(_k), OUT), q))


## The box round a thing, in its own space.
static func _box(o: Node3D) -> AABB:
	var b := AABB()
	for m: MeshInstance3D in ([o] if o is MeshInstance3D else []) + o.find_children("*", "MeshInstance3D", true, false):
		var c := Hands._rel(m, o) * m.get_aabb()
		b = b.merge(c) if b.has_volume() else c
	return b


func _hang(k: String) -> float:
	return {"flour": 0.12, "oats": 0.11, "carrots": 0.07, "potatoes": 0.09}[k]


func _palm(i: int) -> Vector3:
	return body.to_global(TownHold._hand(body, i))


## Every coin leaves your hand on its own, hops twice on the wood and lies where it stops: `from` and all else in the shop's space.
func _toss(from: Vector3) -> void:
	_coins = Node3D.new()
	_coins.position = COINS
	cart.add_child(_coins)
	for i in total:
		var c := Hands.clone_item("Grocery_coin")
		var out := 0.021 * sqrt(i + 0.3)   # sunflower seeds: none lies on another
		var home := Vector3(cos(i * 2.4) * out, 0, sin(i * 2.4) * out)
		var at := from - COINS + Vector3(randf_range(-0.03, 0.03), randf_range(-0.01, 0.02), randf_range(-0.02, 0.02))
		var about := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var turn := randf() * TAU
		_coins.add_child(c)
		c.position = at
		var fly := func(t: float):   # s since it left the hand
			var k := clampf(t / 0.58, 0.0, 1.0)
			var p := at.lerp(home, 1.0 - (1.0 - k) * (1.0 - k))
			if t < 0.30:
				var q := t / 0.30
				p.y = lerpf(at.y, 0.0, q * q) + 0.05 * 4.0 * q * (1.0 - q)
			elif t < 0.46:
				p.y = 0.030 * sin(PI * (t - 0.30) / 0.16)
			else:
				p.y = 0.009 * sin(PI * minf((t - 0.46) / 0.12, 1.0))
			c.position = p
			c.basis = Basis(about, TAU * 2.0 * pow(1.0 - k, 1.5)) * Basis(Vector3.UP, turn)
		c.create_tween().tween_method(fly, 0.0, 0.58, 0.58).set_delay(0.014 * i)
	cart.get_tree().create_timer(0.28).timeout.connect(func():
		if is_instance_valid(cart):
			Sfx.play("coins", cart.to_global(COINS)))


## His palm sweeps them into little stacks under it.
func _gather() -> void:
	if not is_instance_valid(_coins):
		return
	for i in _coins.get_child_count():
		var c := _coins.get_child(i) as Node3D
		c.create_tween().tween_property(c, "position", Vector3(0.017 * (1 if i % 2 else -1), 0.0052 * floorf(i / 4.0), 0.017 * (1 if i % 4 > 1 else -1)), 0.22).set_trans(Tween.TRANS_SINE)


## Your coins, tossed on the counter.
func pay(h: Hands) -> void:
	state = "wait"
	var c := cart   # not this node's own: you may walk off with the hand still on its way back
	var from := COINS + Vector3(0.02, 0.17, 0.16)
	HandMove.go(h, Hands.clone_item("Grocery_coins"), func(): return (h.view_camera() as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.25, -0.45, -0.35)),
		HandMove.world(func(): return c.global_transform * Transform3D(Basis.IDENTITY, from)), {"in_hand": true, "out_t": 0.15, "move_t": 0.42, "at": Vector3(0, -0.006, 0.01), "pose": "flat", "palm_up": true, "arc": 0.05,
		"put": func():
			if state != "wait":
				return
			_toss(from)
			_at(_t + 1.25, _take_coins)})
