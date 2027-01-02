class_name TubGuests
extends Node3D
## Guests in the hot tub (hot_tub.gd adds it; docs/superpowers/specs/2027-01-02-hot-tub-design.md). Somebody fed, with nothing left to wish for, would go to
## sleep (guest.gd go_to_sleep): with the tub hot most of them have a soak first. Out of the front door, round the right side of the cabin, a towel off the
## stool, up the steps, down on the rim, legs over, and in. Two at most, and only one of them on the move out there. Then back to their seat and to sleep.
## The trip is the guest's `loo`, as the walk to a porta-potty is (potties.gd), with `tub` in it. They keep `wait_needs`, so a night saved meanwhile has
## somebody awake in their seat, and a guest home again goes to sleep by themselves.

const WAY := [Vector3(2.7, 0, 6.2), Vector3(6.4, 0, 6.2), Vector3(6.4, 0, 4.3), Vector3(5.3, 0, 2.2), Vector3(5.3, 0, -0.6), Vector3(6.0, 0, -2.5),
	Vector3(6.0, 0, -4.2), Vector3(5.35, 0, -4.95), Vector3(4.5, 0, -5.6)]
const TO_TOWEL := [Vector3(4.5, 0, -5.6), Vector3(3.9, 0, -6.7), Vector3(3.0, 0, -7.05)]
const TOWEL := Vector3(2.86, 0.60, -6.46)   ## on the stool
const FOOT := Vector3(4.05, 0, -5.3)        ## before the steps
const TOP := Vector3(3.24, 0, -5.2)         ## on the upper one, clear of the lantern
const RIM := Vector3(3.0, 0, -5.2)
const RIM_Y := 0.60                         ## the upper step's height
const SIT_H := 0.40                         ## from it up to the rim
const SEATS := [Vector3(1.42, 0, -5.55), Vector3(2.45, 0, -5.85)]
const LOOK := Vector3(2.05, 0, -4.85)       ## where they face: each other, and you
const SHOULDER := 0.07                      ## m over the water
const WANT := 0.75                          ## how many of them care for it

const PAIRS := [["Listen. Not a sound but the snow.", "And you, talking."], ["I can't feel my toes. In a good way.", "I can't feel mine at all. Are they there?"],
	["Somebody ought to bring us cocoa.", "Shh. Say it louder."], ["How long have we been in here?", "Long enough to be soup."],
	["Look up. All those stars.", "I had forgotten there were so many."], ["I am never getting out.", "Then budge up, I'm staying too."]]
const ALONE := ["Ahh. That goes right to the bones.", "Snow on my head, summer at my toes.", "I could fall asleep right here.", "Now this is what I call a holiday."]
const HELLO := ["Come in, the water is lovely!", "Room for one more!", "Mind the steps. Oh, it is worth it."]
const TO_YOU := ["Best thing in the whole yard, this.", "My shoulders have not been this happy in years.", "You heat it with wood? You can tell. It is softer.", "Five more minutes. Maybe ten."]

static var inst: TubGuests

var _tub: HotTub
var _chat := 6.0
var _answer := []   ## [who, what, s till they say it]
var _last := -1


func _init(tub: HotTub) -> void:
	_tub = tub
	inst = self
	name = "TubGuests"


func _exit_tree() -> void:
	if inst == self:
		inst = null


static func soaking(g) -> bool:
	return g.loo != null and g.loo.has("tub") and g.loo.ph == "soak"


## Those on a trip to the tub, now.
func out_there() -> Array:
	var m := get_tree().get_first_node_in_group("guests_mgr")
	return m.guests.filter(func(g): return is_instance_valid(g) and g.loo != null and g.loo.has("tub")) if m else []


static func _quiet(g) -> bool:
	return g.mgr.now >= g.talk_until


func company() -> bool:
	return out_there().any(func(g): return soaking(g))


## Instead of to sleep (guest.gd). True: they are off, or wait in their seat till the way is clear.
func take(g) -> bool:
	if g.tub_want < 0:
		g.tub_want = 1 if randf() < WANT else 0
	if g.tub_want != 1 or g.sauna or g.loo != null or g.seat >= 3 or g.lying or g.hearth != null or g.arguing or g.legless() or not HotTub.hot() \
			or GameState.n.get("event", "") == "blizzard" or GameState.n.get("over", false) or Potties.inst == null:
		return false
	var taken := out_there().map(func(x): return x.loo.tub)
	var free := range(SEATS.size()).filter(func(i): return not i in taken)
	if free.is_empty():
		return false
	g.wait_needs = true
	g.loo = {"tub": free[0], "ph": "wait", "t": 0.0, "opened": false, "towel": null}
	return true


## One of them is on the way somewhere: nobody else sets out or climbs, so they never meet on the steps.
func _others_still(g) -> bool:
	return out_there().all(func(x): return x == g or x.loo.ph in ["wait", "soak"])


func _go(g, way: Array) -> void:
	g.path = [Vector3(g.position.x, 0, g.position.z)] + way
	g.walk = null


func _next(L: Dictionary, ph: String) -> void:
	L.ph = ph
	L.t = 0.0


## The ground under somebody on the steps: each tread, taken over a hand's width.
static func stair(x: float) -> float:
	return 0.30 * smoothstep(3.74, 3.56, x) + 0.30 * smoothstep(3.44, 3.28, x)


func walk(g, dt: float) -> void:
	var L: Dictionary = g.loo
	var seat: Dictionary = g.mgr.seat(g.seat)
	L.t += dt
	match L.ph:
		"wait":
			if not HotTub.hot() or g.mgr.convo.on or not _others_still(g):
				return
			var via: Array = [Vector3(-1.6, 0, 0.3)] if g.seat == 1 else ([Vector3(-0.6, 0, 0.9)] if g.seat == 2 else [])
			L.home = [g.mgr.seat_front(seat)] + via + [Potties.HUB] + Potties.DOOR + [Potties.YARD[0]] + WAY
			_go(g, L.home + TO_TOWEL.slice(1))
			g.rise = true
			g.rise_h = seat.h
			if g.mgr.player_local().distance_to(g.position) < 6.0:
				g.say(["A soak before bed. Perfect.", "The tub is steaming. Excuse me.", "Bed can wait. I'm off to the tub."].pick_random())
			_next(L, "out")
		"out":
			var done: bool = g.path_walk(dt, Potties.inst._speed(0.95))
			g.position.y = Potties.inst._step(L, g.position)
			if done:
				_next(L, "towel")
		"towel":
			if _towel(g, L, dt, clampf(L.t / 1.7, 0.0, 1.0)):
				_go(g, [TO_TOWEL[1], Vector3(4.4, 0, -5.9), FOOT + Vector3(0.1, 0, 0), TOP])
				g.rise = false
				_next(L, "climb")
		"climb":
			var done: bool = g.path_walk(dt, 0.65)
			g.position.y = stair(g.position.x) if g.position.z > -5.6 else 0.0
			if done:
				L.ry0 = g.rotation.y
				_next(L, "perch")
		"perch":   # turn round on the step and sit down on the rim
			_perch(g, L, clampf(L.t / 1.5, 0.0, 1.0), L.ry0)
			if L.t >= 1.5:
				_next(L, "over")
		"over":
			_over(g, L, clampf(L.t / 2.4, 0.0, 1.0))
			if L.t >= 2.4:
				Sfx.play("swim_in", _tub._at_global("TubWater"), 0.35)
				g.sauna = true   # half a star, as the sauna gives: one or the other, not both
				g.face.emote("happy", 8.0)
				L.dur = randf_range(60.0, 80.0)
				L.ry = g.rotation.y
				L.y = g.position.y
				_next(L, "soak")
		"soak":
			g.position.y = L.y + 0.008 * sin(L.t * 1.1 + L.tub * 2.0)
			_alive(g, dt)
			if L.t > L.dur and _others_still(g) and _quiet(g):
				_next(L, "back_over")
				Sfx.play("swim_out", _tub._at_global("TubWater"), 0.35)
		"back_over":
			_over(g, L, 1.0 - clampf(L.t / 2.4, 0.0, 1.0))
			if L.t >= 2.4:
				_next(L, "up")
		"up":
			_perch(g, L, 1.0 - clampf(L.t / 1.1, 0.0, 1.0), PI / 2.0)
			if L.t >= 1.1:
				g.stand_still()
				_go(g, [FOOT, Vector3(4.4, 0, -5.9), TO_TOWEL[1], TO_TOWEL[2]])
				g.rise = false
				_next(L, "down")
		"down":
			var done: bool = g.path_walk(dt, 0.65)
			g.position.y = stair(g.position.x) if g.position.z > -5.6 else 0.0
			if done:
				_next(L, "untowel")
		"untowel":
			if _towel(g, L, dt, 1.0 - clampf(L.t / 1.7, 0.0, 1.0)):
				L.towel.queue_free()
				L.towel = null
				var back: Array = L.home.duplicate()
				back.reverse()
				_go(g, [TO_TOWEL[1]] + back)
				_next(L, "back")
		"back":
			var done: bool = g.path_walk(dt, Potties.inst._speed(0.95))
			g.position.y = Potties.inst._step(L, g.position)
			if done:
				L.from = g.position
				L.ry0 = g.rotation.y
				_next(L, "sit")
		"sit":   # as in potties.gd
			var k0 := minf(1.0, L.t / 1.3)
			var k2: float = g._smooth01((k0 - 0.42) / 0.58)
			g.rotation.y = L.ry0 + g._ang_diff(seat.ry, L.ry0) * g._smooth01(k0 / 0.5)
			g.position = Vector3(lerpf(L.from.x, seat.p.x, k2), 0.02 * k2, lerpf(L.from.z, seat.p.z, k2))
			g.pose_sit_blend(k2, seat.h)
			if k0 >= 1.0:
				g.loo = null   # guest.gd sends them to sleep: fed, settled and `wait_needs`


## Round on the upper step (k 0: as they stand, facing `ry0`; 1: sitting on the rim, their back to the water).
func _perch(g, _L: Dictionary, k: float, ry0: float) -> void:
	var sit: float = g._smooth01((k - 0.5) / 0.5)
	g.rotation.y = ry0 + g._ang_diff(PI / 2.0, ry0) * g._smooth01(k / 0.55)
	g.position = Vector3(lerpf(TOP.x, RIM.x, sit), RIM_Y, RIM.z)
	g.pose_sit_blend(sit, SIT_H)


## k 0: sitting on the rim, facing out. Legs up, round over the pond's side, down into the water, to their seat. 1: there.
func _over(g, L: Dictionary, k: float) -> void:
	var at: Vector3 = SEATS[L.tub]
	var to := LOOK - at
	var turn: float = g._smooth01((k - 0.12) / 0.43)
	var slide: float = g._smooth01((k - 0.50) / 0.42)
	var sink: float = g._smooth01((k - 0.62) / 0.38)
	var up: float = g._smooth01(k / 0.14) * (1.0 - g._smooth01((k - 0.52) / 0.2))
	var into := 3.0 * PI / 2.0
	g.rotation.y = lerpf(PI / 2.0, into, turn) + g._ang_diff(atan2(to.x, to.z), into) * slide
	g.pose_sit_blend(1.0, SIT_H)
	for i in 2:
		g.legs[i].rotation.x -= 0.16 * up
		g.knees[i].rotation.x *= 1.0 - 0.92 * up
	var low: float = _tub._at("TubWater").y + SHOULDER - ((g.arms[0] as Node3D).global_position.y - g.global_position.y)
	g.position = Vector3(lerpf(RIM.x, at.x, slide), lerpf(RIM_Y, low, sink), lerpf(RIM.z, at.z, slide))


## The towel: from the stool to round their neck. k 0: on the stool, rolled up small; 1: worn. True at the end it is going to.
func _towel(g, L: Dictionary, dt: float, k: float) -> bool:
	var put: bool = L.ph == "untowel"
	g.rotation.y += g._ang_diff(atan2(TOWEL.x - g.position.x, TOWEL.z - g.position.z), g.rotation.y) * minf(1.0, dt * 6.0)
	if L.towel == null and not put and k > 0.35:
		L.towel = Hands.clone_item("Prop_tubtowel")
		g.torso.add_child(L.towel)
	var worn := _neck(g)
	var stool: Transform3D = g.torso.global_transform.affine_inverse() * (global_transform * Transform3D(Basis(Vector3.UP, g.rotation.y), TOWEL))
	var lift: float = g._smooth01((k - 0.35) / 0.5)
	if L.towel:
		var size := Basis.from_scale(worn.basis.get_scale() * lerpf(0.45, 1.0, lift))
		L.towel.transform = Transform3D(size, stool.origin.lerp(worn.origin, lift) + Vector3(0, 0, 0.16) * sin(lift * PI))
	var reach: float = g._smooth01(k / 0.3) * (1.0 - g._smooth01((k - 0.85) / 0.15))
	g.stand_still()
	g.torso.rotation.x = 0.30 * reach * (1.0 - lift)
	if reach > 0.0:
		for i in 2:
			var arm: Node3D = g.arms[i]
			var from := [arm.quaternion, (g.elbows[i] as Node3D).rotation.x]
			var side := signf(arm.position.x) * 0.11
			var hold: Vector3 = (L.towel as Node3D).global_position if L.towel else global_transform * TOWEL
			g.reach_arm(i, hold + g.global_basis.x.normalized() * side)
			arm.quaternion = (from[0] as Quaternion).slerp(arm.quaternion, reach)
			g.elbows[i].rotation.x = lerpf(from[1], g.elbows[i].rotation.x, reach)
	return k <= 0.0 if put else k >= 1.0


## Where a towel lies on this body, in the torso's space: between the shoulders, as wide as they are.
func _neck(g) -> Transform3D:
	var a: Vector3 = g.arms[0].position
	var b: Vector3 = g.arms[1].position
	var wide := absf(a.x - b.x) / 0.40 * 1.12
	return Transform3D(Basis.from_scale(Vector3.ONE * wide), (a + b) / 2.0 + Vector3(0, 0.115, 0.015))


## Breathing, talking and looking about, as in a chair (guest.gd tick).
func _alive(g, dt: float) -> void:
	var t: float = g.mgr.now
	var talking: bool = g.speech != null and g.speech.shown < g.speech.text.length()
	if g.mouth:
		g.mouth.visible = talking
		if talking:
			g.mouth.scale = Vector3(0.85, 0.3 + 0.8 * absf(sin(t * 16.0 + sin(t * 4.3) * 2.0)), 0.4)
	g.face.live_face(dt, talking, false)
	g.face.body_language(dt, t, talking)


func _process(dt: float) -> void:
	_chat -= dt
	if not _answer.is_empty():
		_answer[2] -= dt
		if _answer[2] <= 0.0:
			if is_instance_valid(_answer[0]) and soaking(_answer[0]):
				_answer[0].say(_answer[1])
			_answer = []
	if _chat > 0.0 or GameState.ui_open:
		return
	_chat = randf_range(11.0, 19.0)
	var who := out_there().filter(func(g): return soaking(g) and _quiet(g))
	if who.is_empty():
		return
	who.shuffle()
	if who.size() == 1:
		who[0].say(ALONE[_other(ALONE.size())])
		return
	var p: Array = PAIRS[_other(PAIRS.size())]
	who[0].say(p[0])
	_answer = [who[1], p[1], 3.6]


## Never the same one twice running.
func _other(n: int) -> int:
	_last = (_last + randi_range(1, n - 1)) % n if _last >= 0 else randi() % n
	return _last


## You got in.
func greet() -> void:
	for g in out_there():
		if soaking(g) and _quiet(g):
			g.face.emote("happy", 5.0)
			g.say(HELLO.pick_random())
			_chat = maxf(_chat, 9.0)
			return
