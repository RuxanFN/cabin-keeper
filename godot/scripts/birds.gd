class_name Birds
extends Node3D
## 1.0's chickadees (`updateBirds`, OUT.birds, PERCHES) and the snowshoe hare (`updateHare`). Four birds with minds of their
## own: each sits on a perch (looking about in quick snaps, flicking its tail, hopping round), drops to the snow to forage
## (short hops and pecks), and flies between spots in bouncy bursts on Catmull-Rom paths (a spring off the perch, wingbeats,
## wings folded for a beat, a flared landing). Walk up and it flushes and the birds near it go too (crouch or sit and they let
## you closer). A blizzard, or the small hours (1-4 AM), sends the flock off to the trees; they sing at dawn. The hare comes
## to the yard edge now and then, grazes and slips off (and bolts if you come close). Sounds wait for the audio PR.
## Add under the Inn node (inn coordinates).

## The tops they stand on, measured on the models (`check_perches` holds them to it): the stump beside its axe, the snowman's hat, two fence posts by the gate, the
## porch rocker's rail, the arch over the gate, a third fence post. A fourth number 2 is snow that deepens over the winter.
const PERCHES := [[.76, .475, 6.6], [3.82, 1.435, 7.54], [0.0, 0.927, 11.2, 2], [4.92, 0.931, 11.2, 2], [-.85, 1.195, 3.82], [2.46, 2.99, 11.2], [-3.28, 0.944, 11.2, 2]]
const PERCH_RANKS := {1: 3, ROCKER: 2, 5: 5}   ## the snowman, the rocker and the arch are earned (Rank)
const YARD := -.06             ## the yard's own height, where no snow is mapped
const ROCKER := 4              ## index of the porch rocker's top rail: not while you sit in it
const FEEDER_AT := Vector2(-1.6, 6.8)
const FEEDER_PERCHES := [[-1.72, 1.47, 6.8, 1], [-1.48, 1.47, 6.8, 1]]
const BIRD_S := 1.7

class Bird:
	var g: Node3D
	var wl: Node3D
	var wr: Node3D
	var head: Node3D
	var tail: Node3D
	var st := "perch"            ## perch, ground, fly, away
	var spot: Array = []
	var kind := "perch"
	var path: PackedVector3Array
	var ft := 0.0
	var fdur := 1.0
	var fph := 0.0
	var wait := 5.0
	var look := 0.0
	var hy := 0.0
	var hp := 0.0
	var tail_k := 0.0
	var hop_t := 1.0
	var hop_from := Vector3.ZERO
	var hop_to := Vector3.ZERO
	var yaw0 := 0.0
	var yaw1 := 0.0
	var pecks := 0
	var peck_t := 1.0
	var pause := 0.0
	var alarm := -1.0            ## < 0: none
	var open := 0.0
	var flap := 0.0
	var away_at := Vector3.ZERO

var birds: Array[Bird] = []
var rng := RandomNumberGenerator.new()
var t := 0.0
var obstacles: Array = []        ## [x0, x1, z0, z1] boxes birds keep off the snow spot of
var hare: Node3D
var hare_head: Node3D
var hare_st := "gone"
var hare_wait := 40.0
var hare_stay := 0.0
var hare_pause := 1.0
var hare_hop := 1.0
var hare_from := Vector3.ZERO
var hare_to := Vector3.ZERO
var hare_dur := .45
var flushes := 0                 ## for the check
var player: Node3D


func _ready() -> void:
	name = "Birds"
	rng.randomize()
	for s in OutsideProps.SPOTS:
		if s[5] > 0:
			obstacles.append([s[1] - s[5], s[1] + s[5], s[2] - s[5], s[2] + s[5]])
	for i in 4:
		var m := Hands.clone_item("Prop_bird")
		var b := Bird.new()
		b.g = Node3D.new()
		b.g.add_child(m)
		b.g.scale = Vector3.ONE * BIRD_S
		add_child(b.g)
		b.wl = m.find_child("WingL", true, false)
		b.wr = m.find_child("WingR", true, false)
		b.head = m.find_child("Head", true, false)
		b.tail = m.find_child("Tail", true, false)
		b.wait = 3.0 + rng.randf() * 10.0
		var at: int = [0, 1, 3, 5][i]
		var p: Array = PERCHES[at if Rank.at() >= PERCH_RANKS.get(at, 0) else [0, 2, 3, 6][i]]   # on the fence till the snowman and the arch are there
		b.spot = p
		b.g.position = Vector3(p[0], top(p), p[2])
		b.g.rotation.y = rng.randf() * TAU
		birds.append(b)
	var hm := Hands.clone_item("Prop_hare")
	hare = Node3D.new()
	hare.add_child(hm)
	hare.scale = Vector3.ONE * 1.7
	hare.visible = false
	add_child(hare)
	hare_head = hm.find_child("Head", true, false)
	hare_wait = 30.0 + rng.randf() * 50.0


func _player_pos() -> Vector3:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	return to_local(player.global_position) if player else Vector3(0, 0, 40)


func _crouch_fear() -> float:
	if player == null:
		return 1.0
	if player.get("seated") == true:
		return .35
	return .55 if float(player.get("crouch")) > .5 else 1.0


func _sitting_porch() -> bool:
	var p := _player_pos()
	return player != null and player.get("seated") == true and absf(p.x) < 4.7 and p.z > 3.1 and p.z < 5.6


func _perches() -> Array:
	var l: Array = []
	for i in PERCHES.size():
		if Rank.at() >= PERCH_RANKS.get(i, 0) and not (i == ROCKER and _sitting_porch()):
			l.append(PERCHES[i])
	if GameState.has_up("feeder"):
		l.append_array(FEEDER_PERCHES)
		l.append_array(FEEDER_PERCHES)
	return l


func _roost() -> bool:
	var h := Fire.sky_hour()
	return h > 25.0 and h < 28.0


func _ground_ok(x: float, z: float) -> bool:
	if absf(x) > 7.6 or z < -12.4 or z > 10.6:
		return false
	if x > -5.4 and x < 5.4 and z > -4.7 and z < 5.8:
		return false   # the cabin and the porch
	if pow((x - Pond.C.x) / (Pond.RX + .5), 2) + pow((z - Pond.C.y) / (Pond.RZ + .5), 2) < 1.0:
		return false
	for o in obstacles:
		if x > o[0] - .3 and x < o[1] + .3 and z > o[2] - .3 and z < o[3] + .3:
			return false
	return true


func _ground_spot(b: Bird, min_from: float) -> Array:
	var pp := _player_pos()
	for i in 24:
		var x: float
		var z: float
		if GameState.has_up("feeder") and rng.randf() < .45:
			x = FEEDER_AT.x + (rng.randf() - .5) * 1.6
			z = FEEDER_AT.y + (rng.randf() - .5) * 1.6
		else:
			var a := rng.randf() * TAU
			var r := 2.0 + rng.randf() * 6.0
			x = b.g.position.x + cos(a) * r
			z = b.g.position.z + sin(a) * r
		if _ground_ok(x, z) and Vector2(x - pp.x, z - pp.z).length() > min_from:
			return [x, _snow(x, z), z]
	return []


## The top of the snow at x, z.
func _snow(x: float, z: float) -> float:
	var w := to_global(Vector3(x, 0, z))
	var h := SnowTrails.inst.ground_at(w.x, w.z) if SnowTrails.inst else NAN
	return YARD if is_nan(h) or absf(to_local(Vector3(w.x, h, w.z)).y - YARD) > .6 else to_local(Vector3(w.x, h, w.z)).y


## Where a perch's top is tonight.
static func top(p: Array) -> float:
	return p[1] + (Winter.RAIL * Winter.amount() + Winter.HEAP_RAIL * Winter.heap() if p.size() > 3 and p[3] == 2 else 0.0)


func _pick_perch(b: Bird, min_from: float) -> Array:
	var pp := _player_pos()
	var taken: Array = []
	for o in birds:
		if o != b:
			taken.append(o.spot)
	var list: Array = []
	for p in _perches():
		if p != b.spot and not taken.has(p) and Vector2(p[0] - pp.x, p[2] - pp.z).length() > min_from:
			list.append(p)
	return list[rng.randi() % list.size()] if list.size() > 0 else []


static func _under_porch(p: Vector3) -> bool:
	return absf(p.x) < 4.7 and p.z > 3.1 and p.z < 5.6


static func _crosses_cabin(a: Vector3, b: Vector3) -> Array:
	for k in range(1, 12):
		var x := lerpf(a.x, b.x, k / 12.0)
		var z := lerpf(a.z, b.z, k / 12.0)
		if x > -5.2 and x < 5.2 and z > -4.8 and z < 5.6:
			return [x, z]
	return []


## Catmull-Rom through the waypoints, baked to a polyline with even spacing so `u` is distance along it.
static func bake(pts: Array) -> PackedVector3Array:
	var raw := PackedVector3Array()
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in 12:
			raw.append(p1.cubic_interpolate(p2, p0, p3, k / 12.0))
	raw.append(pts[pts.size() - 1])
	return raw


static func path_len(path: PackedVector3Array) -> float:
	var l := 0.0
	for i in path.size() - 1:
		l += path[i].distance_to(path[i + 1])
	return l


static func path_at(path: PackedVector3Array, u: float) -> Array:   ## [point, tangent]
	var total := path_len(path)
	var want := clampf(u, 0.0, 1.0) * total
	var acc := 0.0
	for i in path.size() - 1:
		var d := path[i].distance_to(path[i + 1])
		if acc + d >= want or i == path.size() - 2:
			var k := 0.0 if d < 0.0001 else clampf((want - acc) / d, 0.0, 1.0)
			return [path[i].lerp(path[i + 1], k), (path[i + 1] - path[i]).normalized()]
		acc += d
	return [path[0], Vector3.FORWARD]


func fly(b: Bird, to: Array, kind: String, fast: bool) -> void:
	var p0 := b.g.position
	var p3 := Vector3(to[0], top(to), to[2])
	var pts: Array = [p0]
	var from: Vector3
	if _under_porch(p0):
		pts.append(Vector3(p0.x, p0.y + .1, 5.95))
		pts.append(Vector3(p0.x, 1.9 + (.3 if fast else 0.0), 7.0))
		from = pts[pts.size() - 1]
	else:
		var dx := p3.x - p0.x
		var dz := p3.z - p0.z
		var d := maxf(0.001, Vector2(dx, dz).length())
		from = Vector3(p0.x + dx / d * minf(.6, d * .2), p0.y + .3 + (.3 if fast else 0.0), p0.z + dz / d * minf(.6, d * .2))
		pts.append(from)
	var into: Array
	if _under_porch(p3):
		into = [Vector3(p3.x, 1.9, 7.0), Vector3(p3.x, p3.y + .12, 5.95)]
	elif to.size() > 3 and to[3] == 1:
		into = [Vector3(p3.x + (-.7 if p3.x < FEEDER_AT.x else .7), p3.y + .12, p3.z)]
	else:
		var dx := p3.x - from.x
		var dz := p3.z - from.z
		var d := maxf(0.001, Vector2(dx, dz).length())
		into = [Vector3(p3.x - dx / d * minf(.5, d * .2), p3.y + .25 + minf(.5, d * .05), p3.z - dz / d * minf(.5, d * .2))]
	var c: Array = _crosses_cabin(from, into[0])
	if c.size() > 0:
		pts.append(Vector3(clampf(c[0], -3.5, 3.5), 5.6, clampf(c[1], -3.0, 2.0)))   # up and over the roof
	pts.append_array(into)
	pts.append(p3)
	b.path = bake(pts)
	b.fdur = maxf(.55, path_len(b.path) / (4.6 if fast else 3.1))
	b.ft = 0.0
	b.fph = rng.randf()
	b.st = "fly"
	b.spot = to if kind == "perch" else []
	b.kind = kind
	b.g.visible = true
	b.hop_t = 1.0
	b.peck_t = 1.0
	Sfx.play("bird_flutter", b.g.global_position, 1.0 if fast else 0.6, 1.0, "SFX", 2.0)


func flush(b: Bird) -> void:   # spooked: off somewhere well away, and the birds nearby go too
	b.alarm = -1.0
	flushes += 1
	var p: Array = _pick_perch(b, 5)
	var gs: Array = [] if p.size() > 0 else _ground_spot(b, 6)
	if p.size() > 0:
		fly(b, p, "perch", true)
	elif gs.size() > 0:
		fly(b, gs, "ground", true)
	else:
		go_away(b, true)
	for o in birds:
		if o != b and o.st != "fly" and o.st != "away" and o.alarm < 0.0 and o.g.position.distance_to(b.g.position) < 4.0:
			o.alarm = .08 + rng.randf() * .35


func go_away(b: Bird, fast: bool) -> void:   # into the trees past the fence, on the side away from you
	var side := -1.0 if _player_pos().x > b.g.position.x else 1.0
	b.away_at = Vector3(side * (15.0 + rng.randf() * 4.0), 4.0 + rng.randf() * 2.0, clampf(b.g.position.z + (rng.randf() - .5) * 8.0, -14.0, 12.0))
	fly(b, [b.away_at.x, b.away_at.y, b.away_at.z], "away", fast)


static func wings(b: Bird, open: float, flap: float) -> void:   # open 0..1 lays the folded wing flat and swings it out; flap > 0 raises it
	b.open = open
	b.flap = flap
	for pair in [[b.wl, 1.0], [b.wr, -1.0]]:
		var w: Node3D = pair[0]
		if w == null:
			continue
		var sd: float = pair[1]
		w.basis = Basis(Quaternion(Vector3.BACK, -sd * flap) * Quaternion(Vector3.UP, sd * open * 1.3) * Quaternion(Vector3.BACK, sd * open * PI / 2.0))


var _call := 6.0   ## s to the next chick-a-dee


func _process(dt: float) -> void:
	dt = minf(dt, .1)
	t += dt
	var s := Fire.storm()
	var pp := _player_pos()
	for b in birds:
		_update_bird(b, dt, s, pp)
	_call -= dt
	if _call <= 0.0:   # one of those sitting about calls
		_call = rng.randf_range(9.0, 26.0)
		var here := birds.filter(func(b): return b.st == "perch" or b.st == "ground")
		if not here.is_empty():
			Sfx.play("bird_dee", (here[rng.randi() % here.size()].g as Node3D).global_position, 1.0, 1.0, "SFX", 5.0)
	_update_hare(dt, s, pp)


func _update_bird(b: Bird, dt: float, s: float, pp: Vector3) -> void:
	var pos := b.g.position
	if b.st == "away":   # off in the trees: back when the weather allows
		b.g.visible = false
		b.wait -= dt
		if b.wait <= 0.0 and s < .55 and not _roost():
			var p: Array = _pick_perch(b, 4)
			if p.size() > 0:
				b.g.position = b.away_at
				fly(b, p, "perch", false)
			else:
				b.wait = 5.0
		return
	if b.st == "fly":
		b.ft = minf(1.0, b.ft + dt / b.fdur)
		var u := lerpf(b.ft, b.ft * b.ft * (3.0 - 2.0 * b.ft), .45)
		var pt := path_at(b.path, u)
		var P: Vector3 = pt[0]
		var D: Vector3 = pt[1]
		b.fph += dt / .4   # bounding flight: a burst of wingbeats, then wings tucked for a beat
		var cyc := fposmod(b.fph, 1.0)
		var lift := b.ft < .12
		var land := b.ft > .84 and b.kind != "away"
		if lift or land:
			wings(b, 1.0, .3 + sin(t * 72.0) * .9)
		elif cyc < .68:
			wings(b, 1.0, .2 + sin(cyc / .68 * PI * 6.0) * .85)
		else:
			wings(b, .12, -.1)
		var bob := sin(b.fph * TAU) * .045 * sin(b.ft * PI)
		b.g.position = Vector3(P.x, P.y + bob, P.z)
		if Vector2(D.x, D.z).length() > .01:
			var dy := wrapf(atan2(D.x, D.z) - b.g.rotation.y, -PI, PI)
			var turn := dy * minf(1.0, dt * 14.0)
			b.g.rotation.y += turn
			b.g.rotation.z = lerpf(b.g.rotation.z, clampf(-turn / maxf(dt, .001) * .08, -.6, .6), minf(1.0, dt * 8.0))   # bank into turns
		b.g.rotation.x = -.6 * (b.ft - .84) / .16 if land else clampf(-atan2(D.y, Vector2(D.x, D.z).length()) * .5, -.5, .5)   # nose up to flare
		if b.head:
			b.head.rotation.y = lerpf(b.head.rotation.y, 0.0, minf(1.0, dt * 10.0))
			b.head.rotation.x = lerpf(b.head.rotation.x, 0.0, minf(1.0, dt * 10.0))
		if b.ft >= 1.0:
			if b.kind == "away":
				b.st = "away"
				b.wait = 15.0 + rng.randf() * 30.0
				return
			b.st = b.kind
			b.wait = 4.0 + rng.randf() * 7.0 if b.kind == "ground" else 6.0 + rng.randf() * 16.0
			b.tail_k = 1.0
			b.pause = .3
			b.pecks = 0
			b.g.rotation.x = 0.0
			b.g.rotation.z = 0.0
			b.g.position = (b.path[b.path.size() - 1])
		return
	# perched or on the snow
	b.g.visible = true
	var roost := s > .7 or _roost()
	if roost and b.alarm < 0.0:
		b.alarm = rng.randf() * 1.5   # a blizzard coming in, or the small hours: off to the trees one after another
	if b.alarm >= 0.0:
		b.alarm -= dt
		if b.alarm < 0.0:
			if roost:
				go_away(b, false)
			else:
				flush(b)
			return
	var fear := (2.8 if b.st == "ground" else 2.1) * _crouch_fear()
	var on_rocker := b.spot.size() > 0 and b.spot == PERCHES[ROCKER] and _sitting_porch()
	if Vector2(pp.x - pos.x, pp.z - pos.z).length() < fear or on_rocker:
		flush(b)
		return
	if b.open > .01 or absf(b.flap) > .01:
		wings(b, lerpf(b.open, 0.0, minf(1.0, dt * 12.0)), lerpf(b.flap, 0.0, minf(1.0, dt * 12.0)))   # fold up
	b.g.scale.y = BIRD_S * (1.0 + sin(t * 2.4 + b.hy) * .02)   # breathing
	b.tail_k = maxf(0.0, b.tail_k - dt * 2.2)
	if rng.randf() < dt * .35:
		b.tail_k = 1.0
	if b.tail:
		b.tail.rotation.x = sin(b.tail_k * PI * 3.0) * .45 * b.tail_k
	b.look -= dt   # a head that never stops: quick snaps to look about, or the peck
	if b.look <= 0.0:
		b.look = .25 + rng.randf() * 1.2
		b.hy = (rng.randf() - .5) * 2.2
		b.hp = (rng.randf() - .5) * .5
	var feeding: bool = b.st == "ground" or (b.spot.size() > 3 and b.spot[3] == 1)
	if b.peck_t < 1.0:
		b.peck_t = minf(1.0, b.peck_t + dt / .15)
		var pk := sin(b.peck_t * PI)
		if b.head:
			b.head.rotation.x = .25 + pk * .9
			b.head.rotation.y = lerpf(b.head.rotation.y, 0.0, minf(1.0, dt * 20.0))
		b.g.rotation.x = pk * .4
	else:
		if b.head:
			b.head.rotation.y = lerpf(b.head.rotation.y, b.hy, minf(1.0, dt * 28.0))
			b.head.rotation.x = lerpf(b.head.rotation.x, b.hp, minf(1.0, dt * 28.0))
		b.g.rotation.x = lerpf(b.g.rotation.x, 0.0, minf(1.0, dt * 10.0))
	if b.hop_t < 1.0:   # a hop: on a perch it turns round; on the snow it moves on a little
		b.hop_t = minf(1.0, b.hop_t + dt / .17)
		var k := b.hop_t
		b.g.position = Vector3(lerpf(b.hop_from.x, b.hop_to.x, k), lerpf(b.hop_from.y, b.hop_to.y, k) + sin(k * PI) * .04, lerpf(b.hop_from.z, b.hop_to.z, k))
		b.g.rotation.y = lerpf(b.yaw0, b.yaw1, k)
		wings(b, .15 * sin(k * PI), .3 * sin(k * PI))
		return
	b.pause -= dt
	if feeding and b.pause <= 0.0 and b.pecks > 0:
		b.pecks -= 1
		b.peck_t = 0.0
		Sfx.play("bird_peck", b.g.global_position, 0.8, 1.0, "SFX", 1.2)
		b.pause = .25 + rng.randf() * .25
	elif b.pause <= 0.0:
		var yaw := b.g.rotation.y
		b.hop_from = pos
		b.hop_to = pos
		b.yaw0 = yaw
		if b.st == "ground":
			var dir := yaw + (rng.randf() - .5) * 1.8
			var ln := .1 + rng.randf() * .14
			var nx := pos.x + sin(dir) * ln
			var nz := pos.z + cos(dir) * ln
			if not _ground_ok(nx, nz):
				dir += PI
				nx = pos.x + sin(dir) * ln
				nz = pos.z + cos(dir) * ln
			if _ground_ok(nx, nz):
				b.hop_to = Vector3(nx, _snow(nx, nz), nz)
				b.yaw1 = yaw + wrapf(dir - yaw, -PI, PI)
				b.hop_t = 0.0
			b.pecks = 1 + rng.randi() % 3 if rng.randf() < .75 else 0
			b.pause = .15 + rng.randf() * .4
		else:
			if rng.randf() < .35:
				b.yaw1 = yaw + (-1.0 if rng.randf() < .5 else 1.0) * (.7 + rng.randf() * 1.6)   # turn round on the perch
				b.hop_t = 0.0
			b.pecks = 1 + rng.randi() % 3 if feeding else 0
			b.pause = .8 + rng.randf() * 2.2
	b.wait -= dt
	if b.wait <= 0.0:   # somewhere new: down to the snow to forage, or another perch
		var g2 := _ground_spot(b, 4) if rng.randf() < .45 else []
		var p: Array = [] if g2.size() > 0 else _pick_perch(b, 3)
		if g2.size() > 0:
			fly(b, g2, "ground", false)
		elif p.size() > 0:
			fly(b, p, "perch", false)
		else:
			b.wait = 3.0


# ------------------------------------------------------------------ the hare

func _hare_hop(dx: float, dz: float, ln: float, dur: float) -> void:
	var l := maxf(0.001, Vector2(dx, dz).length())
	hare_from = hare.position
	hare_to = Vector3(hare_from.x + dx / l * ln, 0, hare_from.z + dz / l * ln)
	if hare_st == "graze" and absf(hare_to.x) < 9.4:
		hare_to.x = signf(hare_to.x if hare_to.x != 0.0 else 1.0) * 9.4   # never inside the fence
	hare_to.z = clampf(hare_to.z, -12.0, 11.0)
	hare_hop = 0.0
	hare_dur = dur


func _update_hare(dt: float, s: float, pp: Vector3) -> void:
	if hare_st == "gone":
		hare_wait -= dt
		if hare_wait <= 0.0 and s < .7:
			var side := -1.0 if rng.randf() < .5 else 1.0
			hare.position = Vector3(side * (11.5 + rng.randf() * 2.0), 0, -8.0 + rng.randf() * 15.0)
			hare.visible = true
			hare_st = "graze"
			hare_stay = 22.0 + rng.randf() * 25.0
			hare_pause = .5
			hare_hop = 1.0
		return
	var pd := Vector2(pp.x - hare.position.x, pp.z - hare.position.z).length()
	if hare_st == "graze" and (pd < 3.2 or s > .8 or hare_stay <= 0.0):
		hare_st = "leave"
		hare_hop = 1.0
		hare_pause = 0.0
	if hare_hop < 1.0:   # mid-hop: a low arc with a bit of stretch
		hare_hop = minf(1.0, hare_hop + dt / hare_dur)
		var k := hare_hop
		hare.position = Vector3(lerpf(hare_from.x, hare_to.x, k), sin(k * PI) * (.38 if hare_st == "leave" else .22), lerpf(hare_from.z, hare_to.z, k))
		hare.scale = Vector3(1.7, 1.7 * (1.0 + sin(k * PI) * .1), 1.7 * (1.0 + sin(k * PI) * .08))
		if hare_head:
			hare_head.rotation.x = -.25 * sin(k * PI)
		return
	hare.scale = Vector3.ONE * 1.7
	hare.position.y = 0.0
	if hare_st == "leave":   # bolt: quick hops away from you, then gone into the dark
		var ax := 1.0 if hare.position.x >= 0.0 else -1.0
		var az := (hare.position.z - pp.z) * .3
		if absf(hare.position.x) > 17.0:
			hare.visible = false
			hare_st = "gone"
			hare_wait = 70.0 + rng.randf() * 140.0
			return
		hare.rotation.y = atan2(ax, az)
		_hare_hop(ax, az, 1.2, .3)
		return
	hare_stay -= dt
	hare_pause -= dt
	if hare_head:
		hare_head.rotation.x = maxf(0.0, sin(t * 8.0)) * .35 * (1.0 if hare_pause > .3 else 0.0)   # nibbling
	if hare_pause <= 0.0:
		var a := rng.randf() * TAU
		hare.rotation.y = atan2(cos(a), sin(a))
		_hare_hop(cos(a), sin(a), .5 + rng.randf() * .4, .42)
		hare_pause = 1.2 + rng.randf() * 3.0


## For the check: every perch must be the top of something you can see, within 2 cm, with nothing over it. `inn`: the real one. "" or what is wrong.
static func check_perches(inn: Node3D) -> String:
	var inv := inn.global_transform.affine_inverse()
	var best := []
	for p in PERCHES:
		best.append(-INF)
	for m: MeshInstance3D in inn.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree() or m.find_parent("Birds"):
			continue
		var xf := inv * m.global_transform
		var box := xf * m.mesh.get_aabb()
		var tm: TriangleMesh = null
		for i in PERCHES.size():
			var p: Array = PERCHES[i]
			var hi: float = p[1] + .25   # the bird's own height
			if p[0] < box.position.x or p[0] > box.end.x or p[2] < box.position.z or p[2] > box.end.z or box.end.y < p[1] - .5 or box.position.y > hi:
				continue
			if tm == null:
				tm = m.mesh.generate_triangle_mesh()
			var back := xf.affine_inverse()
			var hit := tm.intersect_segment(back * Vector3(p[0], hi, p[2]), back * Vector3(p[0], p[1] - .5, p[2])) if tm else {}
			if not hit.is_empty():
				best[i] = maxf(best[i], (xf * (hit.position as Vector3)).y)
	for i in PERCHES.size():
		if absf(best[i] - top(PERCHES[i])) > .02:
			return "bird perch %d at %s: its feet are %.3f, the top under them %.3f" % [i, PERCHES[i], top(PERCHES[i]), best[i]]
	return ""
