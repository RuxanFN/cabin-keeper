class_name PorchVisitors
extends Node
## Porch visitors (1.0 "Porch visitors": PORCH_KINDS, makeAnimal, quadGait, quadStoop, stoopFor, porchSpawn, porchFeed,
## updatePorch). Some nights an animal, or the Yeti, comes up the road and waits at the foot of the porch steps for something
## to eat; they never come inside. The polar bear wants a fish, the reindeer a carrot (rarely Rudolph, nose and all), the Yeti
## a bowl of whatever is in the pot. Hold it, look at them, E: they eat right there in the snow, pay and head home.
## The animals are clay models (tools/tripo/animals.py): pivots Body, Head, LegFL/FR/BL/BR. The Yeti is a `Guest` body.

const KINDS := {
	"polarbear": {"name": "The polar bear", "animal": "polarbear", "wants": "fish", "from": 4, "pay": 7, "speed": 0.75, "stop": Vector2(2.75, 7.05), "head": 1.5,
		"arrive": "A polar bear has padded up to the porch steps. It is sniffing very hard in the direction of the fish bucket.",
		"thanks": "The polar bear swallows the fish in two bites, licks its nose and nudges 7 coins out of the snow for you.",
		"left": "The polar bear gave up on a fish and ambled back toward the ice."},
	"reindeer": {"name": "A reindeer", "animal": "reindeer", "wants": "carrot", "from": 3, "pay": 5, "speed": 0.85, "stop": Vector2(2.75, 6.95), "head": 2.3,
		"arrive": "A reindeer has wandered up to the porch steps. It looks at you, then very pointedly at the pantry.",
		"thanks": "The reindeer crunches the carrot happily and shakes 5 coins loose from its harness bell for you.",
		"left": "The reindeer lost interest and trotted back into the trees."},
	"rudolph": {"name": "Rudolph", "animal": "reindeer", "red": true, "wants": "carrot", "from": 3, "pay": 15, "speed": 0.85, "stop": Vector2(2.75, 6.95), "head": 2.3,
		"arrive": "A reindeer is waiting at the porch steps, and its nose is glowing red. It cannot be. It is.",
		"thanks": "Rudolph crunches the carrot, his nose flares bright, and he leaves 15 coins in the snow. Someone up north tips well.",
		"left": "Rudolph could not wait any longer. A red glow fades away up the road."},
	"yeti": {"name": "The Yeti", "wants": "bowl", "from": 5, "pay": 10, "speed": 0.7, "stop": Vector2(2.95, 5.95), "head": 2.55,
		"look": {"hairStyle": "bald", "scale": 1.3, "w": 1.2},
		"arrive": "The Yeti is waiting at the foot of the porch steps, much too big for the door. It would very much like a bowl of something hot.",
		"thanks": "The Yeti drains the bowl in one long slurp, sets the empty bowl on the step very carefully, and leaves 10 coins beside it.",
		"left": "The Yeti waited a long time, then lumbered sadly back into the snow."},
}
const ROAD := [Vector2(2.6, 15.5), Vector2(2.6, 12.0), Vector2(2.8, 10.4), Vector2(2.95, 8.3)]
const WANT := {"fish": ["a fish", "fish"], "carrot": ["a carrot", "carrot"], "bowl": ["a bowl of something hot", "d_stew"]}

var host: Visitors
var due = null        ## {kind, at, witch} or null
var v = null          ## the visitor on the road now: {kind, K, p, bubble, food, path, i, ph, t, wait, W, v, ...}
var fed_count := 0    ## for --check
var _t := 0.0


func _init(the_host: Visitors = null) -> void:
	host = the_host
	name = "PorchVisitors"


static func smooth01(x: float) -> float:
	return MailCarrier.smooth01(x)


static func ang_diff(a: float, b: float) -> float:
	return MailCarrier.ang_diff(a, b)


# ---------------------------------------------------------------- the animals

func make_animal(kind: String, red := false) -> Node3D:
	var a := Hands.clone_item("Animal_" + kind, true)
	assert(a != null, "Animal_%s missing" % kind)
	var u := {"animal": kind, "red": red}
	var all := a.find_children("*", "Node3D", true, false)
	var pivot := func(k: String):   # the bear's pivots are Body, Head...; the reindeer's came out of Blender as Body001, Head001...
		var re := RegEx.create_from_string("^%s[._]?\\d*$" % k)
		for o in all:
			if re.search(String(o.name)):
				return o
		return null
	u["body"] = pivot.call("Body")
	u["head"] = pivot.call("Head")
	var legs := []
	for k in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		legs.append(pivot.call(k))
	u["legs"] = legs
	for o in [u.body, u.head] + legs:
		assert(o != null, "Animal_%s has no pivot" % kind)
		o.rotation_order = EULER_ORDER_XYZ
	u["foreHip"] = [legs[0].position.y, legs[0].position.z]   # the leg pivots sit at the hips, the feet on the ground
	u["hindHip"] = [legs[2].position.y, legs[2].position.z]
	u["legLenF"] = legs[0].position.y
	u["legLen"] = (legs[0].position.y + legs[2].position.y) / 2.0
	if red:   # Rudolph: the same reindeer, with a nose you can see from the road
		var nose: Node3D = pivot.call("ReindeerNose")
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s)
				if mat is BaseMaterial3D and mat.resource_name == "ReindeerNose":
					var c := mat.duplicate() as BaseMaterial3D
					c.albedo_color = Color("E0201A")
					c.emission_enabled = true
					c.emission = Color("FF2A10")
					c.emission_energy_multiplier = 2.4
					m.set_surface_override_material(s, c)
		var l := OmniLight3D.new()
		l.light_color = Color("FF3A20")
		l.light_energy = 1.4 * NightSky.I2E
		l.omni_range = 2.4
		l.omni_attenuation = 2.0
		(nose if nose else a).add_child(l)
		l.position = Vector3(0, 0, 0.06)
		u["noseLight"] = l
	a.set_meta("u", u)
	return a


## A four-legged walk, locked to how fast the animal is really moving: each leg spends half its cycle planted (the hip turns
## so the foot travels back under the body at exactly the body's speed, no sliding), then swings forward, shortening a
## touch so the paw or hoof clears the snow. Diagonal pairs move nearly together; the bear rolls its shoulders and carries
## its head low, the reindeer stays tidy. A print and a footstep as each foot lands.
func quad_gait(a: Node3D, W: Dictionary, dt: float, vel: float) -> void:
	var u: Dictionary = a.get_meta("u")
	var bear: bool = u.animal == "polarbear"
	var amp := smooth01(vel / 0.3)
	var f := (0.8 if bear else 0.95) + vel * (0.45 if bear else 0.5)   # stride cycles per second
	var sin_a := clampf(vel / (2.0 * f) / (2.0 * u.legLen), 0.0, 0.55)
	var A := asin(sin_a)
	W.ph += dt * TAU * f
	var offs := [0.0, PI, PI + 0.5, 0.5]
	for i in 4:
		var w := atan2(sin(W.ph + offs[i]), cos(W.ph + offs[i]))   # -pi..pi; planted from -pi/2 to pi/2
		var planted := absf(w) <= PI / 2.0
		var hip: float
		if planted:
			hip = asin(clampf(w / (PI / 2.0) * sin_a, -1.0, 1.0))
		else:
			hip = A * cos(w - signf(w) * PI / 2.0) * signf(w)
		var lift := 0.0 if planted else sin((absf(w) - PI / 2.0) * 2.0)   # 0 at lift-off and touch-down, 1 mid-swing
		var leg: Node3D = u.legs[i]
		leg.rotation.x = hip * amp
		leg.scale.y = 1.0 - lift * (0.09 if bear else 0.07) * amp
		if NpcPrints.planted(W, i, w) and amp > 0.3:
			NpcPrints.foot_down(a, leg, sin_a * u.legLen * 0.5, i, amp * (0.55 if bear else 0.4), "paw" if bear else "hoof")
	var roll := sin(W.ph)
	var body: Node3D = u.body
	body.rotation.x = 0.0
	body.position.z = 0.0
	body.position.y = -u.legLen * (1.0 - cos(A)) * 0.5 * amp + absf(cos(W.ph)) * (0.018 if bear else 0.012) * amp   # rides over the planted legs
	body.rotation.z = roll * (0.035 if bear else 0.012) * amp
	var head: Node3D = u.head
	head.rotation.x = (sin(W.ph * 2.0) * 0.04 + (0.14 if bear else 0.0)) * amp   # nods twice a stride
	head.rotation.y = roll * 0.05 * amp


func quad_still(a: Node3D) -> void:
	var u: Dictionary = a.get_meta("u")
	for l in u.legs:
		l.rotation.x = 0.0
		l.scale.y = 1.0
	u.body.position = Vector3.ZERO
	u.body.rotation = Vector3.ZERO
	u.head.rotation = Vector3.ZERO


## Bending down to eat off the snow: the body tips forward about the hind hips, the forelegs reach forward so the paws stay
## planted, and the head goes down. k blends it in (0 standing, 1 all the way down); th is the body's tip.
func quad_stoop(a: Node3D, k: float, th: float, hang: float) -> void:
	var u: Dictionary = a.get_meta("u")
	var t := th * k
	var c := cos(t)
	var s := sin(t)
	var hy: float = u.hindHip[0]
	var hz: float = u.hindHip[1]
	var fy: float = u.foreHip[0]
	var fz: float = u.foreHip[1]
	u.body.rotation = Vector3(t, 0, 0)
	u.body.position = Vector3(0, hy - (hy * c - hz * s), hz - (hy * s + hz * c))
	var fy_w: float = fy * c - fz * s + u.body.position.y
	var phi := acos(clampf(fy_w / u.legLenF, -1.0, 1.0))
	for i in [0, 1]:
		u.legs[i].rotation.x = -phi - t
		u.legs[i].scale.y = 1.0
	for i in [2, 3]:
		u.legs[i].rotation.x = -t
		u.legs[i].scale.y = 1.0
	u.head.rotation = Vector3(hang * k, 0, 0)


## The lowest point of the head (the muzzle, when it is bent down), in world space.
func head_low(a: Node3D) -> Vector3:
	var best := Vector3(0, 1e9, 0)
	var u: Dictionary = a.get_meta("u")
	for mi in (u.head as Node3D).find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible:
			continue
		var f := m.mesh.get_faces()
		var xf := m.global_transform
		for j in range(0, f.size(), 3):
			var q: Vector3 = xf * f[j]
			if q.y < best.y:
				best = q
	return best


## How far to tip so the muzzle just reaches food lying in the snow; worked out once per animal, from its own model.
func stoop_for(a: Node3D) -> Dictionary:
	var u: Dictionary = a.get_meta("u")
	if u.has("stoop"):
		return u.stoop
	var hang := 1.05 if u.animal == "polarbear" else 1.25
	var th := 0.0
	var low := Vector3.ZERO
	while th <= 0.6:
		quad_stoop(a, 1.0, th, hang)
		low = head_low(a)
		if low.y < 0.1:
			break
		th += 0.02
	var local := a.to_local(low)
	quad_still(a)
	u["stoop"] = {"th": th, "hang": hang, "mouth": Vector2(local.x, local.z)}
	return u.stoop


# ---------------------------------------------------------------- the night

func clear() -> void:
	var V = v
	v = null
	if V == null:
		return
	for o in [V.p, V.bubble, V.food]:
		if is_instance_valid(o):
			o.queue_free()


## At the start of a night: maybe someone comes to the porch later on (never on a mail night, so the steps stay clear).
func reset() -> void:
	clear()
	due = null
	if GameState.n.is_empty():
		return
	var witch := randf() < 0.25   # or, now and then, three in the morning: something comes up the road
	var night := int(GameState.g.night)
	if night < 3 or night == GameState.FINAL_NIGHT or host.mail.ordered() > 0 or GameState.n.get("event") == "reunion" or (randf() > 0.3 and not witch):
		return
	var met: Dictionary = GameState.g.get("visitMet", {})
	var pool := ["polarbear", "reindeer", "yeti"].filter(func(k): return night >= KINDS[k].from and (k != "yeti" or not met.has("yeti") or night - int(met.yeti) >= 6))
	if pool.is_empty():
		return
	var kind: String = pool.pick_random()
	if kind == "reindeer" and randf() < 0.12:
		kind = "rudolph"   # Rudolph: rare
	due = {"kind": kind, "at": GameState.NIGHT_LEN * 0.7, "witch": true} if witch else {"kind": kind, "at": 60.0 + randf() * 90.0, "witch": false}


func spawn(kind: String) -> void:
	clear()
	var K: Dictionary = KINDS[kind]
	var p: Node3D
	if K.has("animal"):
		p = make_animal(K.animal, K.get("red", false))
		host.add_child(p)
	else:
		var look: Dictionary = (K.look as Dictionary).duplicate()
		p = host.make_person(look, kind, "yeti")
		p.visible = true
	p.position = Vector3(ROAD[0].x, 0, ROAD[0].y)
	p.rotation.y = PI
	var us := Usable.new()
	us.position = Vector3(0, K.head - 0.4, 0)
	us.radius = 3.4
	us.pick_radius = 0.9
	us.label = _label
	us.used.connect(func(_pl): feed())
	p.add_child(us)
	var bubble := host.make_bubble(WANT[K.wants][1])
	var path: Array = ROAD.slice(1)
	path.append(K.stop)
	v = {"kind": kind, "K": K, "p": p, "bubble": bubble, "food": null, "path": path, "i": 0, "ph": "in", "t": 0.0, "wait": 0.0, "W": {"ph": 0.0}, "v": 0.0}
	if kind == "yeti":
		GameState.g.visitMet["yeti"] = GameState.g.night


func pname(V) -> String:
	return "the Yeti" if V.kind == "yeti" else ("Rudolph" if V.kind == "rudolph" else ("the polar bear" if V.K.animal == "polarbear" else "the reindeer"))


func has_food(want: String) -> bool:
	var n := GameState.n
	if want == "bowl":
		return bool(n.get("bowl")) and n.get("sel") == "bowl"
	return want in (n.get("basket", []) as Array) and not n.get("cutUp")   # cut up for the pot already


func where(want: String) -> String:
	if want == "fish":
		return "Take one from the fish bucket by the pantry" if int(GameState.n.get("fishStock", 0)) > 0 else "Catch one at the pond behind the cabin"
	if want == "carrot":
		return "Take one from the pantry shelf"
	return "Hold the bowl in your hands" if GameState.n.get("bowl") else "Ladle a bowl from the pot"


func _label() -> String:
	if v == null:
		return ""
	var nm: String = pname(v)
	var cap := nm[0].to_upper() + nm.substr(1)
	if v.ph == "eat":
		return cap + " is eating"
	if v.ph != "wait":
		return ""
	if has_food(v.K.wants):
		return "E: give %s %s" % [nm, WANT[v.K.wants][0]]
	return "%s wants %s" % [cap, WANT[v.K.wants][0]]


var _say_in := 0.0   ## s to its next sound at the steps


## A huff, a snort or a shy rumble from whoever waits, and the reindeer's harness bells.
func _call() -> void:
	_say_in = randf_range(9.0, 20.0)
	var deer: bool = v.K.get("animal", "") == "reindeer"
	Sfx.play("yeti_hum" if v.kind == "yeti" else ("deer_snort" if deer else "bear_huff"), v.p.global_position + Vector3.UP * 1.2)
	if deer:
		Sfx.play("deer_bells", v.p.global_position + Vector3.UP * 1.2)


func arrive() -> void:
	v.ph = "wait"
	v.wait = 0.0
	v.t = 0.0
	if v.K.has("animal"):
		quad_still(v.p)
	else:
		(v.p as Guest).stand_still()
	host.note(v.K.arrive)
	_call()
	host.logbook_meet(v.kind, v.K.name, true)


## Feeding: the food leaves your hands and goes down in the snow (or into the Yeti's hands), and they eat.
func feed() -> bool:
	if v == null or v.ph != "wait" or not has_food(v.K.wants):
		return false
	var n := GameState.n
	var w: String = v.K.wants
	var p: Node3D = v.p
	var food: Node3D = null
	if w == "bowl":
		v["dish"] = n.get("bowlDish")
		n["bowl"] = false
		GameState.g["served"] = int(GameState.g.get("served", 0)) + 1
		food = Hands.clone_item("Item_bowl")
		if food:
			var soup := Hands.tint_soup(food, Recipes.color(v.dish if v.dish else "soup"))
			if soup:
				v["soup"] = soup
				v["soup_y"] = soup.position.y
			food.position = Vector3(0, 1.08, 0.3)
			p.add_child(food)
		(p as Guest).stand_still()   # square to the door: no twist left over, so both hands meet the bowl alike
	else:
		var basket: Array = n.basket
		basket.erase(w)
		n["veg"] = Recipes.basket_dish(basket)
		food = Hands.clone_item("Fish_trout", true) if w == "fish" else Hands.clone_item("Ing_carrot")
		if food:   # tossed down into the snow right where the muzzle will reach when it bends to eat
			food.scale = Vector3.ONE * (1.1 if w == "fish" else 1.3)
			p.rotation.y = PI
			quad_still(p)
			var S := stoop_for(p)
			var at := p.to_global(Vector3(S.mouth.x, 0, S.mouth.y + 0.1))   # just past the muzzle, so you can see it being eaten
			host.add_child(food)
			food.position = host.to_local(Vector3(at.x, 0, at.z)) + Vector3(0, 0.9, 0)
			food.rotation.y = p.rotation.y + 0.6
			food.set_meta("land", host.prints.top_at(at.x, at.z) + 0.03)
			v["toss"] = 0.0
	v.food = food
	v.ph = "eat"
	v.t = 0.0
	v["eatDur"] = 7.0 if w == "bowl" else 7.5
	v.bubble.visible = false
	return true


func finish() -> void:
	var V = v
	if is_instance_valid(V.food):
		V.food.queue_free()
	V.food = null
	GameState.g.coins = int(GameState.g.coins) + int(V.K.pay)
	host.note(V.K.thanks)
	if V.kind == "yeti":
		(V.p as Guest).stand_still()
		host.get_tree().call_group("story", "visitor_gift", "yeti")   # the plaster footprint cast, on his first bowl (port PR 13)
	else:
		quad_still(V.p)
	GameState.g["porchFed"] = int(GameState.g.get("porchFed", 0)) + 1
	fed_count += 1
	host.quest_event("porch", {"kind": V.kind})
	GameState.g.learned["porch"] = true
	leave(true)
	GameState.save_game()


func leave(fed: bool) -> void:
	if not fed:
		host.note(v.K.left)
		v.bubble.visible = false
	v.ph = "out"
	v.i = 0
	v.v = 0.0
	var back: Array = ROAD.duplicate()
	back.reverse()
	v.path = back


func tick(dt: float) -> void:
	if GameState.n.is_empty():
		return
	_t += dt
	if due != null and v == null:
		if GameState.n.get("open", true) and host.now() > due.at:
			var k: String = due.kind
			var wch: bool = due.witch
			due = null
			spawn(k)
			if wch:
				host.note("Three in the morning. Something is coming up the road, slow and heavy in the snow.")
		return
	if v == null:
		return
	var p: Node3D = v.p
	var u: Dictionary = p.get_meta("u") if p.has_meta("u") else {}
	v.t += dt
	match v.ph:
		"in", "out":
			var tgt: Vector2 = v.path[v.i]
			var d2 := tgt - Vector2(p.position.x, p.position.z)
			var dist := d2.length()
			var last: bool = v.i == v.path.size() - 1
			v.v = lerpf(v.v, v.K.speed * (minf(1.0, dist / 0.7 + 0.12) if last else 1.0), 1.0 - exp(-dt * 4.0))
			if dist < (0.03 if last else 0.35):
				if not last:
					v.i += 1
				elif v.ph == "out":
					clear()
					return
				elif v.K.has("animal") or (p as Guest).rest(dt):
					arrive()
					return
				else:
					return
			else:
				var st := minf(dist, v.v * dt)
				p.position.x += d2.x / dist * st
				p.position.z += d2.y / dist * st
				if dist > 0.1:
					p.rotation.y += ang_diff(atan2(d2.x, d2.y), p.rotation.y) * minf(1.0, dt * 3.5)
			if v.K.has("animal"):
				quad_gait(p, v.W, dt, v.v)
			else:
				(p as Guest).gait(v.W, dt, v.v)
		"wait":
			v.wait += dt
			_say_in -= dt
			if _say_in <= 0.0:
				_call()
			p.rotation.y += ang_diff(PI, p.rotation.y) * minf(1.0, dt * 3.0)   # face the door
			if v.K.has("animal"):   # looks about, sniffs, shifts a paw now and then
				var wt: float = v.wait
				u.head.rotation.y = sin(wt * 0.55) * 0.35
				u.head.rotation.x = 0.08 + sin(wt * 0.9) * 0.06 + (pow(maxf(0.0, sin(wt * 2.3)), 6.0) * 0.12 if u.animal == "polarbear" else 0.0)
				u.legs[0].rotation.x = -pow(maxf(0.0, sin(wt * 0.7)), 10.0) * 0.35
				u.body.position.y = sin(wt * 1.6) * 0.006
				if u.has("noseLight"):
					u.noseLight.light_energy = (1.2 + sin(_t * 3.0) * 0.3) * NightSky.I2E
			else:
				var g := p as Guest
				g.head.rotation.y = sin(v.wait * 0.5) * 0.3
				g.torso.rotation.z = sin(v.wait * 0.8) * 0.02
				g.stand(dt)
			if v.wait > 150.0:
				leave(false)
		"eat":
			_eat(dt, p, u)
	if v != null and v.ph == "wait":   # the wish bubble over their head while they wait
		v.bubble.visible = true
		v.bubble.global_position = p.global_position + Vector3(0, v.K.head + sin(_t * 2.0) * 0.04, 0)


func _eat(dt: float, p: Node3D, u: Dictionary) -> void:
	var k := clampf(v.t / v.eatDur, 0.0, 1.0)
	if v.K.has("animal"):
		# the food drops into the snow; the animal sniffs it, bends right down, takes it in bites (the head dips and lifts a
		# little with each one, chewing between), and the last bite goes; then it straightens up and goes
		var S := stoop_for(p)
		var t0 := 0.6
		var t1: float = v.eatDur - 1.1
		var down := smooth01((v.t - 0.35) / 0.9) * (1.0 - smooth01((v.t - t1 - 0.2) / 0.8))
		var food: Node3D = v.food
		var land: float = food.get_meta("land") if is_instance_valid(food) else 0.0
		if is_instance_valid(food) and food.position.y > land:
			v.toss += dt
			food.position.y = maxf(land, 0.9 - 4.9 * v.toss * v.toss)
		var bites := 4.0
		var in_bite := clampf((v.t - t0 - 0.6) / (t1 - t0 - 0.6), 0.0, 1.0) * bites
		var bk := fmod(in_bite, 1.0)
		if in_bite > 0.0 and in_bite < bites and int(in_bite) != int(v.get("bit", -1)):
			v["bit"] = int(in_bite)
			Sfx.play("critter_nibble", p.global_position + Vector3.UP * 0.4)
		var bite := pow(sin(bk * PI), 2.0)
		var chewing: bool = v.t > t0 + 0.6 and v.t < t1
		quad_stoop(p, down, S.th, S.hang - (bite * 0.14 if chewing else 0.0))
		u.head.rotation.y = sin(v.t * 5.0) * 0.04 if chewing else 0.0
		u.head.rotation.z = sin(v.t * 9.0) * 0.02 if chewing else 0.0
		if is_instance_valid(food):
			if not food.has_meta("s0"):
				food.set_meta("s0", food.scale.x)
			var left := 1.0 - floorf(in_bite) / bites
			food.scale = Vector3.ONE * float(food.get_meta("s0")) * maxf(0.25, left)
			food.visible = v.t < t1
		if u.has("noseLight"):
			u.noseLight.light_energy = (2.0 + sin(_t * 7.0) * 0.6) * NightSky.I2E
	else:   # the Yeti cups the bowl in both hands, raises it to his mouth, tips it and drinks it down, then lowers it
		var g := p as Guest
		var lift := smooth01(k / 0.22)
		var tip := smooth01((k - 0.25) / 0.55)
		var down := smooth01((k - 0.88) / 0.12)
		g.head.rotation.y = 0.0
		g.head.rotation.z = 0.0
		g.torso.rotation = Vector3.ZERO
		var mouth := g.to_local(g.head.to_global(g.mouth_off))
		var rest := Vector3(0, 1.0, 0.34)
		var up := lift * (1.0 - down)
		var food: Node3D = v.food
		if is_instance_valid(food):
			food.position = rest.lerp(Vector3(0, mouth.y - 0.07, mouth.z + 0.02), up * 0.92)   # on his centre line, so the arms mirror
			food.rotation = Vector3(-tip * (1.0 - down), 0, 0)
			# each hand round the side of the bowl, palm on the curve under the rim
			g.reach_arm(0, food.to_global(Vector3(0.125, 0.035, 0)), host.hand_off(g, 0))
			g.reach_arm(1, food.to_global(Vector3(-0.125, 0.035, 0)), host.hand_off(g, 1))
		g.head.rotation.x = -tip * 0.32 * (1.0 - down)
		if v.has("soup") and is_instance_valid(v.soup):
			v.soup.position.y = v.soup_y - tip * 0.03
	if v.t >= v.eatDur:
		finish()
