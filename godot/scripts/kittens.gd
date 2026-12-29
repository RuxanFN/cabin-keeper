class_name Kittens
extends Node3D
## Biscuit's kittens (1.0 syncKittens, updateKittens, petKitten): `GameState.g.kittens` of them, the cat model at .48. They
## trail behind her when she walks, curl up beside her when she naps, otherwise potter, sit and wash in a ring round her.
## E on the nearest one pets it; the first pet names it (`g.kittenNames`).
## shortcut: no routes round Biscuit (a blocked step just picks a new goal), no visits to cat lovers or yarn.

const NAMES := ["Crumpet", "Pickle", "Thimble", "Juniper", "Button", "Sprout"]
const LINES := ["purring like a tiny engine", "has a whisker bent the wrong way", "thinks your bootlace is prey",
	"smells faintly of the woodpile", "is trying to look fierce"]

var cat: Cat
var list: Array = []          ## [{o: Node3D, rig: CatRig, wait, phase, face, name, goal, mode, p, v, hop}]
var usable: Usable
var _rng := RandomNumberGenerator.new()


func _init(the_cat: Cat) -> void:
	cat = the_cat
	name = "Kittens"
	_rng.randomize()


func _ready() -> void:
	top_level = true   # kittens live in the inn's space, not Biscuit's
	usable = Usable.new()
	usable.radius = 1.7
	usable.pick_radius = .35
	usable.label = func():
		var k = nearest()
		if k == null or GameState.ui_open or cat.carried:
			return ""
		return "E: pet " + (k.name if k.name != "" else "the kitten")
	usable.used.connect(func(_p): pet())
	add_child(usable)
	sync()


func sync() -> void:
	while list.size() < int(GameState.g.get("kittens", 0)):
		var rig := CatRig.new("res://assets/models/kitten_tripo.glb")
		var o := Node3D.new()
		o.scale = Vector3.ONE * .48
		o.add_child(rig.root)
		add_child(o)
		var nm: String = ""
		var saved: Array = GameState.g.get("kittenNames", [])
		if list.size() < saved.size() and saved[list.size()] != null:
			nm = String(saved[list.size()])
		var bx := cat.position.x - .6 - list.size() * .4
		o.position = Vector3(bx, 0, cat.position.z + .3)
		list.append({"o": o, "rig": rig, "wait": _rng.randf() * 3.0, "phase": _rng.randf() * 6.0, "face": 0.0, "name": nm,
			"goal": null, "mode": "potter", "p": {}, "v": 0.0, "hop": 0.0})


func nearest() -> Variant:
	var best = null
	var bd := 1.7
	var pl := cat.player_local()
	for k in list:
		var d: float = Vector2(k.o.position.x - pl.x, k.o.position.z - pl.z).length()
		if d < bd:
			bd = d
			best = k
	return best


func line_for(k: Dictionary) -> String:
	var i := NAMES.find(k.name)
	return LINES[(i + int(float(GameState.n.get("time", 0.0)) / 40.0)) % LINES.size()]


func pet() -> void:
	var k = nearest()
	if k == null:
		return
	var idx := list.find(k)
	var names: Array = GameState.g.get("kittenNames", [])
	if k.name == "":
		k.name = NAMES[idx % NAMES.size()]
		while names.size() <= idx:
			names.append(null)
		names[idx] = k.name
		GameState.g.kittenNames = names
		cat.toast("The little one tumbles over for a belly rub. You decide this one is called " + k.name + ".")
	else:
		cat.toast(k.name + " " + line_for(k) + ".")
	k.hop = .45
	PatHand.pat(cat._player(), HandMove.world(func(): return k.o.global_transform.translated(Vector3.UP * .26)))
	k.wait = 2.5
	Sfx.play("kitten_mew", to_global(k.o.position), 1.0, 1.0, "SFX", 3.0)
	Sfx.play("kitten_purr", to_global(k.o.position), 1.0, 1.0, "SFX", 2.0)
	for i in 4:
		cat.hearts(k.o.position + Vector3((_rng.randf() - .5) * .2, .35, (_rng.randf() - .5) * .2))
	GameState.n.petCount = int(GameState.n.get("petCount", 0)) + 1


func _in_body(x: float, z: float, pad := 1.0) -> bool:
	if cat.position.y > .2 or cat.carried:
		return false
	var f := cat.rotation.y
	var dx := x - cat.position.x
	var dz := z - cat.position.z
	var lx := dx * cos(f) - dz * sin(f)
	var lz := dx * sin(f) + dz * cos(f)
	return pow(lx / (.64 * pad), 2) + pow(lz / (.42 * pad), 2) < 1.0


func _ok(x: float, z: float, m := .08) -> bool:
	return cat.is_free(x, z, m) and not (GameState.has_up("catbed") and Vector2(x - Cat.BASKET_AT.x, z - Cat.BASKET_AT.z).length() < .62)


func update(dt: float, t: float) -> void:
	if list.is_empty():
		return
	global_transform = cat.get_parent().global_transform
	var bx := cat.position.x
	var bz := cat.position.z
	var up := cat.position.y > .2 or cat.carried
	var f := cat.rotation.y
	var fx := cos(f)
	var fz := -sin(f)                                 # her forward axis; her side axis is (-fz, fx)
	var sp: Dictionary = cat.spots().get(cat.spot, {})
	var pl := cat.player_local()
	var centre := Vector2(pl.x, pl.z) if cat.carried else (Vector2(sp.approach.x, sp.approach.z) if (up and sp.has("approach")) else (Vector2(bx + .6, bz) if up else Vector2(bx, bz)))
	var moving := not up and cat.speed > .08
	var napping := cat.pose == "sleep" and not up and not moving
	for i in list.size():
		var K: Dictionary = list[i]
		var o: Node3D = K.o
		var side := 1.0 if i % 2 else -1.0
		K.wait -= dt
		var want = null
		if moving:   # ducklings: trail along behind her, a little to either side
			want = Vector2(bx - fx * (.75 + i * .35) - fz * .3 * side, bz - fz * (.75 + i * .35) + fx * .3 * side)
			if not _ok(want.x, want.y, .05):
				want = Vector2(bx - fx * .8, bz - fz * .8)
			K.mode = "follow"
		elif napping and not (K.wait <= 0.0 and _rng.randf() < .35):   # now and then one slips off while she sleeps
			if K.wait <= 0.0:
				K.wait = 6.0 + _rng.randf() * 8.0
			want = Vector2(bx - fz * .5 * side - fx * .1, bz + fx * .5 * side - fz * .1)
			K.mode = "nap"
		elif K.wait <= 0.0:   # idle round her: potter about, sit and wash, or bounce over to a sibling
			K.mode = "sit" if _rng.randf() < .35 else "potter"
			if _rng.randf() < .15:
				Sfx.play("kitten_mew", to_global(o.position), .7, 1.0, "SFX", 2.5)
			var sib: Dictionary = list[(i + 1) % list.size()]
			for tries in 14:
				if want != null:
					break
				var x: float
				var z: float
				if list.size() > 1 and _rng.randf() < .25:
					var ang := _rng.randf() * TAU
					x = sib.o.position.x + cos(ang) * .45
					z = sib.o.position.z + sin(ang) * .45
					K.mode = "play"
					Sfx.play("toy_scamper", to_global(o.position), .6, 1.15, "SFX", 2.0)
				else:
					var ang := _rng.randf() * TAU
					var rr := .8 + _rng.randf() * .55
					x = centre.x + cos(ang) * rr
					z = centre.y + sin(ang) * rr
				if _ok(x, z, .08) and not _in_body(x, z, 1.15) and list.all(func(k2): return k2 == K or Vector2(k2.o.position.x - x, k2.o.position.z - z).length() > .4):
					want = Vector2(x, z)
			K.wait = 5.0 + _rng.randf() * 5.0 if K.mode == "sit" else 2.0 + _rng.randf() * 3.0
		if cat.washing(K):   # hold still for your mother
			want = null
			K.goal = null
			K.mode = "potter"
			K.wait = 1.5
		if want != null and (K.goal == null or K.goal.distance_to(want) > .25):
			K.goal = want
		if K.hop > 0.0:
			K.hop -= dt
		# walk to the goal at a kitten's pace, easing in to stops
		var v := 0.0
		var wp = K.goal
		var arrived := true
		if wp != null:
			var dx: float = wp.x - o.position.x
			var dz: float = wp.y - o.position.z
			var d := Vector2(dx, dz).length()
			if d < .05:
				K.goal = null
			else:
				arrived = false
				var pace := 1.2 if K.mode == "play" else (clampf(cat.speed * 1.15 + d * .4, .5, 1.3) if K.mode == "follow" else .7)
				K.v = lerpf(K.v, minf(pace, .25 + d * 2.2), 1.0 - exp(-dt * 6.0))
				v = K.v
				var st := minf(d, v * dt)
				var nx := o.position.x + dx / d * st
				var nz := o.position.z + dz / d * st
				if not _in_body(nx, nz) and _ok(nx, nz, .02):
					o.position.x = nx
					o.position.z = nz
				else:
					K.goal = null
					K.wait = minf(K.wait, .3)
				K.face = atan2(-dz, dx)
		else:
			K.v = 0.0
		# gentle spacing: siblings and you
		for k2 in list:
			if k2 == K:
				continue
			var ex: float = o.position.x - k2.o.position.x
			var ez: float = o.position.z - k2.o.position.z
			var ed := Vector2(ex, ez).length()
			if ed < .34 and ed > 1e-4:
				var push := (.34 - ed) * minf(1.0, dt * 6.0)
				if _ok(o.position.x + ex / ed * push, o.position.z + ez / ed * push, .02):
					o.position.x += ex / ed * push
					o.position.z += ez / ed * push
		var ex := o.position.x - pl.x
		var ez := o.position.z - pl.z
		var ed := Vector2(ex, ez).length()
		if ed < .45 and ed > 1e-4:
			var nx := o.position.x + ex / ed * (.45 - ed) * minf(1.0, dt * 8.0)
			var nz := o.position.z + ez / ed * (.45 - ed) * minf(1.0, dt * 8.0)
			if _ok(nx, nz, .02) and not _in_body(nx, nz):
				o.position.x = nx
				o.position.z = nz
		o.position.y = sin(maxf(0.0, K.hop) / .45 * PI) * .09 if K.hop > 0.0 else 0.0   # a little bounce
		if arrived:   # look at Biscuit (or line up with her for a nap)
			K.face = f if napping else atan2(-(bz - o.position.z), bx - o.position.x)
		o.rotation.y += angle_difference(o.rotation.y, K.face) * minf(1.0, dt * 7.0)
		var walking := v > .05
		var asleep := napping and arrived
		K.phase += dt * CatRig.stride_hz(v / .48) if walking else 0.0
		var groom: bool = not walking and not asleep and K.mode == "sit" and sin(t * .7 + i * 3.0) > .3
		K.rig.animate_kitten(K.p, K.phase, t, i, walking, asleep, groom, side, dt, v / .48)
	# the Usable rides on the kitten you are nearest
	var near = nearest()
	if near != null:
		usable.global_position = cat.get_parent().to_global(near.o.position + Vector3(0, .15, 0))
