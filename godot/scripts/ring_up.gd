class_name RingUp
extends Node
## Walt at the till (shop_basket.gd): he takes each thing out of your basket, shows it, rings it up and lowers it into a paper bag he holds open; he
## says what it comes to, you toss the coins on the counter, he picks them up, hands you the bag and stows the basket.
## He stands in one spot all the while and only his arms and head work: walking to the till and bowing over each thing looked like hopping (Christian, 2026-12-28).
## Everything is in the shop's own space. While this runs it has the clerk's body (TownClerk.job): he steps up to the counter once,
## and his head goes to what he is at. Each hand is sent somewhere (`_send`), and what happens when is a list (`_at`).
## Walk off before you have paid and it all goes back; after, and the bag is yours all the same.

signal paid
signal over

const FLOOR := 0.35
const BEHIND := -5.85                       ## Walt's z, up against the counter (its edge is at -5.53)
const PULLED := ShopBasket.ON_COUNTER       ## your basket, within his reach
const AWAY := Vector3(-0.16, 0.7, -5.68)    ## and under the counter
const X := 0.32                             ## where he stands: the basket at his right hand, the bag at his left
const TILL := Vector3(1.30, 1.34, -5.2)     ## the register's foot (glb_holes.py moved it here, beside where he bags)
const POCKET := Vector3(0.40, 1.20, -5.60)  ## his apron's, behind the counter
const COINS := Vector3(0.665, 1.34, -5.22)    ## beside the bag, clear of the bell, and no further off than his hand comes
const SLOW := 1.1                           ## of the times below: a little faster than he was, 0.75 (Christian, 2027-01-01)
const FLY := 0.70                           ## s a coin is on its way
const GRAB := 0.75                          ## s until he has your basket by the handle, and ...
const DOWN := 1.95                          ## ... until it stands under the counter
const HANDLE := Vector3(0, 0.36, 0)         ## the top of its handle, under his palm
const PUSHED := 0.1                         ## m the bag goes over to you
const RIM := 0.33                           ## m over the counter his hand stays above the open bag: he lets go there
const TIPS := 0.07                          ## m from his palm to where his fingers push the coins along
const PACE := 0.4                           ## m/s up to the counter
const OUT := 0.10                           ## m a thing hangs before his palm, for you to see
## What Walt says: one of each, never the same twice running.
const HELLO := ["Evening. Find everything?", "Back again! Let's see what you've got.", "Set it right there. I'll ring you up."]
const SAYS := {
	"potatoes": ["Good potatoes, these. Made for soup.", "Potatoes. You can't go wrong with those."],
	"flour": ["Flour. Mind the corner, it leaks.", "Flour. Baking something?"],
	"oats": ["Oats. My breakfast for forty years.", "Oats. They'll keep all winter."],
	"carrots": ["And carrots. Fresh this morning.", "Carrots. The cat won't eat them. I've tried."],
	"turnip": ["A turnip. Now that's a stew.", "One turnip. They're sweeter after a frost."],
	"onions": ["Onions. Keep a hanky handy.", "Onions. Good with anything."],
	"mushrooms": ["Mushrooms. Picked from my own cellar.", "Mushrooms. Slice them thick."],
	"corn": ["Corn. Sweet as can be.", "Corn. Somebody's having chowder."],
	"milk": ["Milk. Came in cold this morning.", "Milk. Hold that one upright."],
	"cream": ["Cream. You do spoil them.", "Cream. Just a little goes far."],
	"honey": ["Honey. My sister's bees.", "Honey. Warm the jar if it sets."],
	"barley": ["Barley. Give it time to cook.", "Barley. That'll fill them up."],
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
var _want_x := X
var _hand := [{}, {}]    ## left (the till's side), right: {from, to (null: down by his side), t, secs, arc}
var _lift := [1.2, 1.2]  ## rad each elbow is out from hanging: high as he reaches into the basket, so the forearm comes down over the rim
var _lean := Vector3.ZERO    ## the torso: forward, turned, tipped
var _want_lean := Vector3.ZERO
var _lean_to := Vector3.ZERO   ## between the two: it sets off gently as well as stops gently
var _head_to := Vector2.ZERO
var _at_hand := [null, null]   ## where each hand is, a beat behind where it is sent: no start or turn is sudden
var _hand_v := [Vector3.ZERO, Vector3.ZERO]
var _look = null         ## what he looks at, in the shop (null: you)
var _head := Vector2.ZERO
var _item: Node3D
var _hold := {}          ## how the thing in his hand came out of the basket
var _coins: Node3D
var _coins_held := false
var _sweep := false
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
	_lean_to = _lean
	_head = Vector2(body.head.rotation.x, body.head.rotation.y)
	_head_to = _head
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moved on physics ticks here, unlike everyone else in town (TownLife.drive)
	body.reset_physics_interpolation()
	body.skin.posed = true   # his arms are ours: the guests' own arm care moved them again every frame, and they shook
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
	if is_instance_valid(body):
		body.skin.posed = false
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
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


## A nod to you, his hands on the counter.
func _draw_in() -> void:
	_begin()
	_bow(0.05, 0.0, 0.0)
	_send(0, _rest_on(0, X), 0.6)
	_send(1, null, 0.6)   # the basket stands where that hand would rest
	_at(1.1, _next)


## The next thing: out of the basket, rung up, into the bag.
func _next() -> void:
	_begin()
	if _left.is_empty():
		_ask()
		return
	_k = _left.pop_back()
	var k := _k
	var first := _left.size() == kinds.size() - 1
	_item = ShopBasket.thing(k)
	var box := _box(_item)
	_item.visible = false
	cart.add_child(_item)
	_look = PULLED + Vector3(0, 0.1, 0)
	_send(0, bag.position + Vector3(0.15, 0.24, -0.03), 0.6, 0.03)   # it holds the bag open
	_send(1, PULLED + Vector3(0, 0.3, 0), 0.5, 0.06)
	_at(0.45, func():   # down on it, wherever it has rolled to
		var b := basket.transform * cart.box.mid(k) * box
		_send(1, Vector3(b.get_center().x, maxf(b.end.y - 0.03, PULLED.y + 0.15), minf(b.get_center().z, PULLED.z - 0.06)), 0.32))   # his mitten reaches on past it: never over the far rim
	_at(0.82, func():
		var x := basket.transform * cart.box.mid(k)
		_hold = {"rot": x.basis.get_rotation_quaternion(), "k": x.basis.get_scale(), "off": x.origin - cart.to_local(_palm(1)), "t": 0.0}
		cart.box.lift_out(k, _item, 0.3)
		_item.visible = true
		_carry(0.0)
		Sfx.play("pickup", cart.to_global(PULLED), 0.8)
		_look = _item
		_send(1, Vector3(0.20, 1.72, -5.36), 0.6, 0.03))
	_at(1.0, func():
		if not first:   # over the first he is still saying hello
			cart.tell(body, _one(k, SAYS[k])))
	_at(1.45, func():
		total += int(ShopBasket.GOODS[k].price)
		_look = null
		Sfx.play("till_ding", cart.to_global(TILL), 1.0, 1.0 + 0.04 * (kinds.size() - _left.size())))
	var into := bag.position + ShopBasket.in_bag(k, kinds).origin + _hang(k) + Vector3(0, 0, -OUT)
	into.y = maxf(into.y, bag.position.y + RIM)
	var top := into + Vector3(0, 0.08, 0)
	_at(1.75, func():
		_look = bag.position + Vector3(0, 0.2, 0)
		_send(1, top, 0.5, 0.03))
	_at(2.25, func(): _send(1, into, 0.32))
	_at(2.6, func():
		var o := _item
		_item = null
		o.name = k
		o.reparent(bag)
		var was := o.transform
		var home := ShopBasket.in_bag(k, kinds)
		o.create_tween().tween_method(func(q: float): o.transform = was.interpolate_with(home, q), 0.0, 1.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_send(1, top, 0.3))
	_at(2.74, func(): Sfx.play("bag_in", cart.to_global(bag.position)))
	_at(2.9, _next)


## All in: what it comes to.
func _ask() -> void:
	state = "pay"
	_k = ""
	_look = null
	_send(1, null, 0.6)
	_send(0, COINS + Vector3(0.04, 0.16, -0.06), 0.5, 0.03)   # there, on the counter
	cart.tell(body, "That's %d coins, please." % total)
	_at(1.3, func(): _send(0, _rest_on(0, X), 0.5, 0.04))


func _take_coins() -> void:
	state = "coins"
	_begin()
	_look = COINS
	_bow(0.16, 0.0, 0.0)
	_send(0, COINS + Vector3(0, 0.05, 0.03), 0.5, 0.08)   # down behind them, ...
	_at(0.55, func():   # ... and back to him along the counter, and they go with it
		_sweep = true
		_bow(0.05, 0.0, 0.0)
		Sfx.play("coins", cart.to_global(COINS), 0.5, 0.9)
		_send(0, Vector3(COINS.x, COINS.y + 0.05, -5.45), 0.55))
	_at(1.15, _gather)
	_at(1.35, func(): _send(0, POCKET, 0.5, 0.05))
	_at(1.85, func():
		_coins_held = false
		if is_instance_valid(_coins):
			_coins.queue_free()
		Sfx.play("till", cart.to_global(TILL)))
	_at(2.0, _push)


func _push() -> void:
	state = "push"
	_begin()
	_look = bag.position + Vector3(0, 0.15, 0)
	var from := bag.position
	var to := from + Vector3(0, 0, PUSHED)
	var side := func(i: int): return Vector3(0.155 if i == 0 else -0.155, 0.13, -0.06)
	for i in 2:
		_send(i, from + side.call(i), 0.45, 0.10)
	_at(0.5, func():
		_bow(0.10, 0.0, 0.0)
		_look = null
		bag.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_speed_scale(SLOW).tween_method(func(q: float): bag.position = from.lerp(to, q * q * q * (10.0 + q * (6.0 * q - 15.0))), 0.0, 1.0, 0.45)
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
	_bow(0.05, 0.0, 0.0)
	_send(0, _rest_on(0, X), 0.4, 0.04)
	_send(1, PULLED + HANDLE, 0.65, 0.05)
	_at(0.3, func():
		_look = PULLED)
	_at(DOWN, func():
		_look = null
		_bow(0.05, 0.0, 0.0)
		_send(1, null, 0.5))
	_at(DOWN + 0.3, func(): _send(0, Vector3(X + 0.42, 1.80, -5.55), 0.4))
	_at(DOWN + 0.65, func(): _wave = 1.3)
	_at(DOWN + 1.95, func(): _send(0, _rest_on(0, X), 0.5))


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
	dt *= SLOW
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
		if i == 1 and state == "take" and is_instance_valid(basket) and _t > GRAB and _t < DOWN:
			to = basket.position + HANDLE
			_hand[1].from = to
		var over := i == 1 and state == "ring" and to.x < PULLED.x + 0.22 and _k != ""
		_lift[i] = lerpf(_lift[i], 1.8 if over else 1.2, 1.0 - exp(-dt * 5.0))
		to = _ease_to(i, to, dt)
		body.reach_held(i, cart.to_global(to), body.hand_offs[i], 0.0, _lift[i])
		body._reached[i] = true
	if not _hold.is_empty() and is_instance_valid(_item):
		_carry(dt)
	if _coins_held and is_instance_valid(_coins):
		_coins.position = cart.to_local(_palm(0)) - Vector3(0, 0.035, 0)
	elif _sweep and is_instance_valid(_coins):
		_push_coins(dt)


## Hand `i` follows `to` on a spring that never overshoots.
func _ease_to(i: int, to: Vector3, dt: float) -> Vector3:
	if _at_hand[i] == null:
		_at_hand[i] = to
	var w := 22.0
	var off: Vector3 = _at_hand[i] - to
	var c: Vector3 = (_hand_v[i] + off * w) * dt
	var e := exp(-w * dt)
	_hand_v[i] = (_hand_v[i] - c * w) * e
	_at_hand[i] = to + (off + c) * e
	return _at_hand[i]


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
	_lean_to = _lean_to.lerp(_want_lean, 1.0 - exp(-dt * 11.0))
	_lean = _lean.lerp(_lean_to, 1.0 - exp(-dt * 11.0))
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
	_head_to = _head_to.lerp(to, 1.0 - exp(-dt * 10.0))
	_head = _head.lerp(_head_to, 1.0 - exp(-dt * 10.0))
	body.head.rotation = Vector3(_head.x, _head.y, 0)


## The thing in his right hand: as it lay in the basket, then upright under the palm, as it goes in the bag.
func _carry(dt: float) -> void:
	_hold.t += dt
	var q := smoothstep(0.0, 0.5, _hold.t)
	var b := ShopBasket.in_bag(_k, kinds).basis
	var how := Basis((_hold.rot as Quaternion).slerp(b.get_rotation_quaternion(), q)).scaled((_hold.k as Vector3).lerp(b.get_scale(), q))
	_item.transform = Transform3D(how, cart.to_local(_palm(1)) + (_hold.off as Vector3).lerp(Vector3(0, 0, OUT) - _hang(_k), q))


## The box round a thing, in its own space.
static func _box(o: Node3D) -> AABB:
	var b := AABB()
	for m: MeshInstance3D in ([o] if o is MeshInstance3D else []) + o.find_children("*", "MeshInstance3D", true, false):
		var c := Hands._rel(m, o) * m.get_aabb()
		b = b.merge(c) if b.has_volume() else c
	return b


## From a thing's own middle point to his palm beside it.
func _hang(k: String) -> Vector3:
	var high: float = {"flour": 0.12, "oats": 0.11, "carrots": 0.07, "potatoes": 0.09}.get(k, 0.0)
	return Vector3(0, high, 0) if high > 0.0 else ShopBasket.in_bag(k, kinds).basis * _box(_item).get_center()


func _palm(i: int) -> Vector3:
	return body.to_global(TownHold._hand(body, i))


## The coins as they lie in your palm, one node each.
func _handful() -> Node3D:
	var o := Node3D.new()
	for i in total:
		var c := Hands.clone_item("Grocery_coin")
		var r := 0.0 if i % 6 == 0 else 0.021   # a heap: six to a layer
		var a := i * TAU / 5.0 + 0.6 * floorf(i / 6.0)
		c.position = Vector3(cos(a) * r, 0.0055 * floorf(i / 6.0), sin(a) * r)
		c.rotation = Vector3(0.18 * sin(i * 1.7), i * 2.1, 0.18 * cos(i * 2.3))
		o.add_child(c)
	return o


## Every coin leaves your hand on its own, from where it lay in the palm (`from`, in the shop's space), hops twice on the wood and lies where it stops.
func _toss(from: Array) -> void:
	_coins = Node3D.new()
	_coins.position = COINS
	cart.add_child(_coins)
	for i in total:
		var c := Hands.clone_item("Grocery_coin")
		var out := 0.021 * sqrt(i + 0.3)   # sunflower seeds: none lies on another
		var home := Vector3(cos(i * 2.4) * out, 0, sin(i * 2.4) * out)
		var at: Vector3 = (from[i] as Transform3D).origin - COINS
		var lay := (from[i] as Transform3D).basis
		var about := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var turn := randf() * TAU
		_coins.add_child(c)
		c.transform = Transform3D(lay, at)
		var fly := func(t: float):   # s since it left the hand
			var k := clampf(t / FLY, 0.0, 1.0)
			var p := at.lerp(home, 1.0 - (1.0 - k) * (1.0 - k))
			if t < 0.40:
				var q := t / 0.40
				p.y = lerpf(at.y, 0.0, q * q) + 0.10 * 4.0 * q * (1.0 - q)
			elif t < 0.56:
				p.y = 0.030 * sin(PI * (t - 0.40) / 0.16)
			else:
				p.y = 0.009 * sin(PI * minf((t - 0.56) / 0.12, 1.0))
			c.position = p
			var b := Basis(about, TAU * 2.0 * pow(1.0 - k, 1.5)) * Basis(Vector3.UP, turn)
			c.basis = Basis(lay.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), smoothstep(0.0, 0.12, t))).scaled(lay.get_scale().lerp(Vector3.ONE, k))
		c.create_tween().tween_method(fly, 0.0, FLY, FLY).set_delay(0.012 * i)
	cart.get_tree().create_timer(0.38).timeout.connect(func():
		if is_instance_valid(cart):
			Sfx.play("coins", cart.to_global(COINS)))


## His fingers draw the coins they meet along the wood before them, close together.
func _push_coins(dt: float) -> void:
	var hand := cart.to_local(_palm(0)) - _coins.position
	for i in _coins.get_child_count():
		var c := _coins.get_child(i) as Node3D
		var z := hand.z + TIPS - 0.014 * (i % 4)
		if c.position.z > z:
			c.position = c.position.move_toward(Vector3(clampf(c.position.x, hand.x - 0.045, hand.x + 0.045), 0.0052 * floorf(i / 8.0), z), dt * 1.5)


## At the edge his hand closes on them, and from here on they go with it.
func _gather() -> void:
	_sweep = false
	if not is_instance_valid(_coins):
		return
	_coins_held = true
	var under := cart.to_local(_palm(0)) - Vector3(0, 0.035, 0)
	for i in _coins.get_child_count():
		var c := _coins.get_child(i) as Node3D
		c.position += _coins.position - under
		c.create_tween().tween_property(c, "position", Vector3(0.017 * (1 if i % 2 else -1), 0.0052 * floorf(i / 4.0), 0.017 * (1 if i % 4 > 1 else -1)), 0.2).set_trans(Tween.TRANS_SINE)
	_coins.position = under


## Your coins: they come up in your palm, you see them there, and a flick sends them off it onto the counter.
func pay(h: Hands) -> void:
	state = "wait"
	var heap := _handful()
	var began := Time.get_ticks_msec()
	var show_at := Vector3(0.13, -0.19, -0.50)   # in the hands' own view
	var arm := Vector3(0.45, -0.6, 0.7).normalized()
	var lay := Basis(Quaternion(Vector3.UP, (Vector3.UP - arm * arm.y).normalized()))   # flat on the palm, which leans toward you
	var place := func(at: Vector3) -> Transform3D: return (h.view_camera() as Node3D).global_transform * Transform3D(lay, at)
	var rise := func() -> Transform3D:   # up into the picture, then down a little to swing
		var t := (Time.get_ticks_msec() - began) / 1000.0
		return place.call(Vector3(0.25, -0.5, -0.36).lerp(show_at, smoothstep(0.0, 0.4, t)) + Vector3(0, -0.035, 0.05) * smoothstep(0.62, 0.85, t))
	HandMove.go(h, heap, rise, place.bind(show_at + Vector3(-0.02, 0.05, -0.14)),
		{"in_hand": true, "out_t": 0.85, "move_t": 0.16, "back_t": 0.35, "at": Vector3(0, -0.045, 0.03), "pose": "flat", "palm_up": true, "arc": 0.0, "steady": arm,   # on the open palm, not in it
		"put": func():
			if state != "wait":
				return
			var eye := h.get_viewport().get_camera_3d()
			var to_shop := cart.global_transform.affine_inverse() * eye.get_global_transform_interpolated() * h.view_camera().global_transform.affine_inverse()
			_toss(heap.get_children().map(func(c): return to_shop * (c as Node3D).global_transform))
			_at(_t + 1.15, _take_coins)})
