class_name MailCarrier
extends Node
## The mail carrier (1.0 "The mail carrier": MAILMAN, MAIL, mailSpawn, mailWalk, updateMail, mailUnload, mailArrive,
## mailDelivered, mailLeave, mailTalk, mailFeed). Hob Larkin brings up the crates you order in the shop, on a little sled.
## Order during the night and he sets off straight away; order in the morning and he is on the road early the next night.
## He pulls up beside the porch steps, unloads every crate by carrying it (walk round to the side of the sled, bend, lift,
## carry, bend, set it down: his hands stay on the crate), says a word and goes back down the road. A bowl of something hot
## in your hands while he is there is gladly taken (and tipped for); he never waits for one. He is not a guest.

const NAME := "Hob Larkin"
const LOOK := {"coat": 0x22355E, "pants": 0x3B4A63, "boots": 0x1C1616, "mitt": 0x22355E, "scarf": 0xB8322A, "skin": 0xD9A47E,
	"hair": 0x5A3720, "hairStyle": "short", "mustache": true, "scale": 1.0}
const DROP := [["Evening! Hob Larkin, valley post. Your order came up on the afternoon cart.", "Crates are by the steps. Mind your back lifting them."],
	["Post! One order, delivered, as promised.", "All by the steps. Signed, sealed, slightly snowy."],
	["Evening, keeper! Your supplies, hot off the cart. Well. Cold off the cart."],
	["Delivery for the cabin! The mountain tried to keep it. I said no."]]
const GIFT := ["And this is for you, from me. A little post box for your shelf.", "Ada always said the cabin needed one. Now it has one."]
const SOUP := ["Is that for me? You are a saint.", "*drinks it down in three long gulps* That will carry me all the way to the valley."]
const CHAT := ["Can't stop long. The route doesn't walk itself.", "Every crate on this mountain goes through my sled. Yours are the only ones that smell of soup.", "Order whenever you need. I'll always come up."]
const ROAD := Vector2(2.35, 15.5)
const PATH := [Vector2(2.4, 12.6), Vector2(2.45, 9.6), Vector2(3.6, 8.0), Vector2(4.3, 7.15)]
const ROPE := 1.6      ## the rope is to the sled's origin at its back end; the sled reaches 1 m toward him
const LINGER := 22.0
const SPEED := 0.95

var host: Visitors
var p: Guest
var sled: Node3D
var crates: Array = []
var ph := "off"        ## off, due, in, unload, linger, out
var at := 0.0
var wait := 0.0
var n := 0
var w := {"ph": 0.0}
var i := 0
var v := 0.0
var fed := false
var back: Array = []
var U := {}
var bowl: Node3D = null
var sip := 0.0
var bubble: Sprite3D
var say: Visitors.Say
var delivered := 0     ## crates he has set down, for --check


func _init(the_host: Visitors = null) -> void:
	host = the_host
	name = "MailCarrier"


func _ready() -> void:
	bubble = host.make_bubble("d_stew")
	bubble.name = "MailBubble"
	say = Visitors.Say.new()
	host.add_child(say)


static func smooth01(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func ang_diff(a: float, b: float) -> float:
	return atan2(sin(a - b), cos(a - b))


func ordered() -> int:
	return int(GameState.g.get("crateOrder", 0))


func clear() -> void:
	for o in [p, sled]:
		if is_instance_valid(o):
			o.queue_free()
	for c in crates:
		if is_instance_valid(c) and c.get_parent() == host:
			c.queue_free()
	bubble.visible = false
	say.stop()
	p = null
	sled = null
	crates = []
	ph = "off"
	n = 0
	bowl = null


## At the start of a night, or right after an order: if anything is on order, Hob is on his way.
func reset() -> void:
	if ph == "unload":   # the night ended mid-unload: the rest still land by the steps
		GameState.g["crates"] = mini(Visitors.CRATE_MAX, int(GameState.g.get("crates", 0)) + crates.filter(func(c): return is_instance_valid(c) and c.visible).size())
	clear()
	due(10.0 + randf() * 15.0)


func due(delay: float) -> void:
	if GameState.n.is_empty() or ordered() == 0 or ph != "off":
		return
	ph = "due"
	at = host.now() + delay


func spawn() -> void:
	if p:
		clear()
	p = host.make_person(LOOK, "mailman", "mailman")
	p.position = Vector3(ROAD.x, 0, ROAD.y)
	p.rotation.y = PI
	p.visible = true
	var us := Usable.new()
	us.position = Vector3(0, 1.1, 0)
	us.radius = 2.6
	us.pick_radius = 0.7
	us.label = _label
	us.used.connect(func(_pl): talk())
	p.add_child(us)
	sled = Hands.clone_item("Prop_mailSled", true)
	assert(sled != null, "Prop_mailSled missing from extras")
	for o in sled.find_children("SledLog*", "Node3D", true, false):
		o.visible = false   # he brings what you ordered and nothing else
	n = maxi(1, mini(Visitors.CRATE_MAX, ordered()))
	crates = []
	for k in n:
		var c := Hands.clone_item("Item_shipcrate")
		if c == null:
			break
		c.scale = Vector3.ONE * 0.8
		c.position = Vector3(0.0 if k == 2 else ((-0.1 if k else 0.1) * (1.0 if n > 1 else 0.0)), 0.17 + (0.3 if k == 2 else 0.0), -0.08 + (0.05 if k == 1 else 0.0))
		if n > 1 and k < 2:
			c.position.z += 0.22 if k else -0.22
		sled.add_child(c)
		crates.append(c)
	sled.position = Vector3(ROAD.x, 0, ROAD.y + ROPE)
	host.add_child(sled)
	bubble.visible = false
	ph = "in"
	i = 0
	wait = 0.0
	w = {"ph": 0.0}
	v = 0.0
	fed = false
	delivered = 0
	host.logbook_meet("mailman", NAME, false)


func _label() -> String:
	if p == null or ph == "out" or ph == "off" or ph == "due":
		return ""
	if ph == "linger" and GameState.n.get("bowl") and not fed and GameState.n.get("sel") == "bowl":
		return "E: Give Hob the bowl · he will tip"
	return "E: Talk to Hob"


func _flat(o: Node3D) -> Vector2:
	return Vector2(o.position.x, o.position.z)


func walk(dt: float, path: Array, then: Callable) -> void:
	var to: Vector2 = path[i]
	var d2 := to - _flat(p)
	var d := d2.length()
	var last := i == path.size() - 1
	v = lerpf(v, SPEED * (minf(1.0, d / 0.7 + 0.15) if last else 1.0), 1.0 - exp(-dt * 4.0))
	if d < (0.04 if last else 0.3):
		if not last:
			i += 1
			return
		then.call()
		return
	var st := minf(d, v * dt)
	p.position.x += d2.x / d * st
	p.position.z += d2.y / d * st
	p.rotation.y += ang_diff(atan2(d2.x, d2.y), p.rotation.y) * minf(1.0, dt * 6.0)
	p.gait(w, dt, v)


func tick(dt: float) -> void:
	if GameState.n.is_empty() or ph == "off":
		return
	say.tick(dt)
	if ph == "due":
		if host.now() > at:
			spawn()
		return
	if p == null:
		return
	if is_instance_valid(p.head):
		say.global_position = p.head.global_position + Vector3(0, 0.6, 0)
	match ph:
		"in":
			walk(dt, PATH, arrive)
		"out":
			walk(dt, back, func():   # anything ordered while he was here: straight back up
				clear()
				due(4.0))
		"unload":
			_unload(dt)
		"linger":
			_linger(dt)
	if sled == null or ph == "unload" or p == null:
		return
	var d2 := _flat(p) - _flat(sled)
	var L := d2.length()
	if L > ROPE:   # it only swings round when the rope pulls: a slack rope left it sweeping into his legs
		sled.position.x += d2.x / L * (L - ROPE)
		sled.position.z += d2.y / L * (L - ROPE)
		sled.rotation.y += ang_diff(atan2(-d2.x, -d2.y), sled.rotation.y) * minf(1.0, dt * 5.0)


func _linger(dt: float) -> void:
	wait += dt
	p.rotation.y += ang_diff(PI * 0.9, p.rotation.y) * minf(1.0, dt * 3.0)
	p.head.rotation.y = sin(wait * 0.6) * 0.25
	if sip > 0.0:
		sip -= dt
		var k := clampf(1.0 - sip / 3.0, 0.0, 1.0)
		p.reach_arm(0, bowl.to_global(Vector3(-0.11, 0.03, 0)))
		p.reach_arm(1, bowl.to_global(Vector3(0.11, 0.03, 0)))
		bowl.position = Vector3(0, 1.12 + smooth01(k / 0.3) * 0.3, 0.26 - smooth01(k / 0.3) * 0.1)
		bowl.rotation.x = -smooth01((k - 0.3) / 0.5) * 0.9
		p.head.rotation.x = -smooth01((k - 0.3) / 0.5) * 0.3
		if sip <= 0.0:
			bowl.queue_free()
			bowl = null
			p.stand_still()
			GameState.g.coins = int(GameState.g.coins) + 5
			wait = LINGER - 3.0
	var near: bool = host.player_flat().distance_to(_flat(p)) < 6.0
	bubble.visible = not fed and bool(GameState.n.get("bowl")) and near
	bubble.global_position = p.global_position + Vector3(0, 2.15 + sin(wait * 2.0) * 0.04, 0)
	if wait > LINGER and sip <= 0.0:
		leave()


# ---------------------------------------------------------------- unloading

## A spot beside the sled, in its own frame (z runs from his end, -1, to the back, .42), as a flat point in the host's frame.
func side_pt(lz: float, side: float) -> Vector2:
	var l := host.to_local(sled.to_global(Vector3(side * 0.62, 0, lz)))
	return Vector2(l.x, l.z)


func hold(c: Node3D) -> void:   # a mitten on each side of the crate
	p.reach_arm(0, c.to_global(Vector3(0.34, 0.2, 0)))
	p.reach_arm(1, c.to_global(Vector3(-0.34, 0.2, 0)))


func carry_at() -> Vector3:
	var f := p.rotation.y
	return Vector3(p.position.x + sin(f) * 0.4, 0.62, p.position.z + cos(f) * 0.4)


func spot() -> Array:
	return Visitors.CRATE_SPOTS[mini(int(GameState.g.get("crates", 0)), Visitors.CRATE_SPOTS.size() - 1)]


func _face(to: Vector2, dt: float) -> void:
	var d := to - _flat(p)
	p.rotation.y += ang_diff(atan2(d.x, d.y), p.rotation.y) * minf(1.0, dt * 6.0)


## Unloading, one crate at a time. His hands stay on the crate the whole way.
func _unload(dt: float) -> void:
	if U.i >= crates.size():
		p.stand_still()
		p.torso.rotation.x = 0.0
		delivered_all()
		return
	var c: Node3D = crates[U.i]
	if U.ph == "walk":
		walk(dt, U.leg, func():
			p.stand_still()
			U.ph = "drop" if U.carry else "lift"
			U.t = 0.0)
		if U.carry:
			c.position = carry_at()
			c.rotation.y = p.rotation.y
			hold(c)
		return
	U.t += dt / 0.95
	var t := minf(1.0, U.t)
	var bend := sin(t * PI)
	p.torso.rotation.x = bend * 0.55
	for l in p.legs:
		l.rotation.x = -bend * 0.35
	for k in p.knees:
		k.rotation.x = bend * 0.7
	_plant_feet()
	if U.ph == "lift":
		var gp := host.to_local(c.global_position)
		_face(Vector2(gp.x, gp.z), dt)
		if t >= 0.5 and c.get_parent() != host:
			c.reparent(host, true)
			U.from = c.position
			U.from_ry = c.rotation.y
		if c.get_parent() == host:
			var k := smooth01((t - 0.5) / 0.5)
			c.position = (U.from as Vector3).lerp(carry_at(), k)
			c.position.y += sin(k * PI) * 0.12
			c.rotation.y = U.from_ry + ang_diff(p.rotation.y, U.from_ry) * k
			c.scale = Vector3.ONE * (0.8 + 0.2 * k)
		if t > 0.2:
			hold(c)
		if t >= 1.0:
			U.carry = true
			U.ph = "walk"
			U.erase("from")
			i = 0
			var S: Array = spot()
			var dv := Vector2(p.position.x - S[0], p.position.z - S[2])
			var d := dv.length()
			if d == 0.0:
				d = 1.0
			U.leg = [Vector2(S[0], S[2]) + dv / d * 0.62]
	else:   # drop: down onto its spot by the steps
		var S: Array = spot()
		_face(Vector2(S[0], S[2]), dt)
		if not U.has("from"):
			U.from = c.position
			U.from_ry = c.rotation.y
		var k := smooth01(t / 0.55)
		var from: Vector3 = U.from
		c.position = Vector3(lerpf(from.x, S[0], k), lerpf(from.y, S[1], k), lerpf(from.z, S[2], k))
		c.rotation.y = U.from_ry + ang_diff(S[3], U.from_ry) * k
		if t < 0.55:
			hold(c)
		else:
			for a in 2:
				p.arms[a].rotation = Vector3(-bend * 0.8, 0, (-1 if a else 1) * 0.12)
		if t >= 0.55 and c.visible:
			c.visible = false
			GameState.g["crates"] = mini(Visitors.CRATE_MAX, int(GameState.g.get("crates", 0)) + 1)
			delivered += 1
			host.place_crates()
		if t >= 1.0:
			U.i += 1
			U.carry = false
			U.erase("from")
			U.ph = "walk"
			i = 0
			U.leg = [side_pt(-0.1, U.side)]


func arrive() -> void:
	p.stand_still()
	ph = "unload"
	wait = 0.0
	var S: Array = Visitors.CRATE_SPOTS[0]
	var pile := sled.to_local(host.to_global(Vector3(S[0], 0, S[2])))
	var side := -1.0 if pile.x < 0.0 else 1.0   # the side of the sled the pile is on
	U = {"i": 0, "side": side, "ph": "walk", "t": 0.0, "carry": false, "leg": [side_pt(-1.25, side), side_pt(-0.1, side)]}
	i = 0
	GameState.g["crateOrder"] = maxi(0, ordered() - crates.size())
	GameState.save_game()
	Sfx.play("ding")
	host.note("Hob the mail carrier brought your supplies up to the porch steps.")


func delivered_all() -> void:
	var g := GameState.g
	var first: bool = not (g.visitGifts as Dictionary).has("mailman")
	var visits := int(g.get("mailVisits", 0))
	p.stand_still()
	ph = "linger"
	wait = 0.0
	g["mailVisits"] = visits + 1
	if first:
		g.visitGifts["mailman"] = g.night
		host.get_tree().call_group("story", "visitor_gift", "mailman")   # the post box goes on the visitors' shelf (port PR 13)
	host.logbook_meet("mailman", NAME, true)
	var lines: Array = (DROP[visits % DROP.size()] as Array).duplicate()
	if first:
		lines.append_array(GIFT)
	say.say(lines)
	host.note("%d supply crates are waiting by the porch steps." % crates.size() if crates.size() > 1 else "A supply crate is waiting by the porch steps.")
	GameState.save_game()


func leave() -> void:
	if p == null:
		return
	p.stand_still()
	bubble.visible = false
	ph = "out"
	i = 0
	v = 0.0
	back = [Vector2(3.6, 8.0), Vector2(2.45, 9.6), Vector2(2.4, 12.6), ROAD]
	if sled:   # round the sled on the pile's side and past its back end before heading down the road
		var side: float = U.side if not U.is_empty() else 1.0
		back = [side_pt(-0.3, side), side_pt(0.95, side * 0.6), Vector2(2.45, 9.6), Vector2(2.4, 12.6), ROAD]


# ---------------------------------------------------------------- talking and feeding

func talk() -> void:
	if p == null or ph == "out":
		return
	if ph == "linger" and GameState.n.get("bowl") and not fed and GameState.n.get("sel") == "bowl":
		feed()
		return
	say.say([CHAT.pick_random()])


func feed() -> void:
	fed = true
	var dish = GameState.n.get("bowlDish")
	GameState.n["bowl"] = false
	var b := Hands.clone_item("Item_bowl")
	if b == null:
		return
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(s)
			if m is BaseMaterial3D and m.resource_name == "Soup":
				var c := m.duplicate() as BaseMaterial3D
				c.albedo_color = Recipes.color(dish if dish else "soup")
				(mi as MeshInstance3D).set_surface_override_material(s, c)
	b.position = Vector3(0, 1.12, 0.26)
	p.add_child(b)
	bowl = b
	sip = 3.2
	bubble.visible = false
	say.say(SOUP)


## Crouching swings the thighs forward and folds the knees, which lifts the boots off the snow and leaves the legs hanging from his
## coat. Lower the whole body by however far the soles rose so he squats with his boots planted.
func _plant_feet() -> void:
	p.position.y = 0.0
	var lowest := INF
	for n in ["BootL", "BootR"]:
		var m := p.find_child(n, true, false) as MeshInstance3D
		if m:
			lowest = minf(lowest, (m.global_transform * m.get_aabb()).position.y)
	if lowest < INF:
		p.position.y = -clampf(lowest - host.global_position.y, 0.0, 0.4)
