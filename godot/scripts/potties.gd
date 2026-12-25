class_name Potties
extends Node3D
## The porta-potties (port PR 17; 1.0 "Porta-potties": POTTY_AT, wantsPotty, pottyFor, startPotty, updatePottyGuest, pottyStep,
## pottyPrompt, pottyScrub). A child of the inn, so every position is in the 1.0 cabin coordinates, like the guests'.
## Two booths on the porch's left (the second is upgrade `potty2`): a guest who has sat a while sets off now and then, out of the
## front door (it opens as they reach it and shuts behind them, through Fire.set_door), round the porch and the corner; the booth
## door swings, the little sign goes red, and a moment later they walk back and sit down again. After POTTY_DIRTY visits (saved
## in `GameState.g.potty`) a booth wants a scrub (look at it, E); a guest who finds it grubby marks the inn down (`loo_yuck`).
## The sauna (sauna.gd) is a booth too: it hands this script a booth dictionary with `sauna: true` and the same walk is used.
## Booth dictionary: i, A {pos, ry, front, inside, via}, node, door, free, busy, open, want, who, flies, sauna, swing.
## shortcut: no sounds (the audio PR), the scrub has no squeak or hearts.

const POTTY_AT := [
	{"pos": Vector3(-5.12, 0, 2.7), "ry": -PI / 2, "front": Vector3(-5.98, 0, 2.7), "inside": Vector3(-5.15, 0, 2.7)},
	{"pos": Vector3(-5.12, 0, 1.72), "ry": -PI / 2, "front": Vector3(-5.98, 0, 1.72), "inside": Vector3(-5.15, 0, 1.72), "up": "potty2"},
]
const DIRTY := 3                                   ## visits before it wants a scrub
const HUB := Vector3(0.6, 0, 1.6)                  ## the way out: across the room, through the front door, off the porch, round the corner
const DOOR := [Vector3(2.0, 0, 2.45), Vector3(2.0, 0, 3.75)]
const YARD := [Vector3(2.25, 0, 5.75), Vector3(-4.9, 0, 5.9), Vector3(-6.0, 0, 4.0)]
const DOOR_X := 2.0

static var inst: Potties

var inn: Node3D
var booths: Array = []
var _t := 0.0
var _lamp: OmniLight3D


func _ready() -> void:
	inst = self
	name = "Potties"
	inn = get_parent()
	var model := inn.get_node("Model")
	var found: Array = model.get_children().filter(func(c): return String(c.name).begins_with("Prop_portapotty"))
	found.sort_custom(func(a, b): return a.position.z > b.position.z)
	for i in mini(found.size(), POTTY_AT.size()):
		var node: Node3D = found[i]
		var A: Dictionary = POTTY_AT[i]
		var flies: Array = []
		for k in 3:
			var f := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.009
			s.height = 0.018
			s.radial_segments = 6
			s.rings = 3
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("141010")
			s.material = m
			f.mesh = s
			f.visible = false
			add_child(f)
			flies.append(f)
		var P := {"i": i, "A": A, "node": node, "door": node.find_child("PottyDoor", true, false), "free": node.find_child("PottySignFree", true, false),
			"busy": node.find_child("PottySignBusy", true, false), "open": 0.0, "want": 0.0, "who": null, "flies": flies, "sauna": false, "swing": -1.7}
		booths.append(P)
		var u := Usable.new()
		u.position = A.front
		u.radius = 1.6
		u.pick_height = 1.0
		u.pick_radius = 0.9
		u.label = func(): return prompt(i)
		u.used.connect(func(_p): scrub(i))
		add_child(u)
	_lamp = OmniLight3D.new()   # a warm glow over the booths, so they can be found in the dark
	_lamp.light_color = Color("FFB46A")
	_lamp.light_energy = 1.6 * NightSky.I2E
	_lamp.omni_range = 4.5
	_lamp.omni_attenuation = 2.0
	_lamp.position = Vector3(-5.9, 2.2, 2.2)
	add_child(_lamp)
	reset()


func on(P: Dictionary) -> bool:
	return P.sauna or not P.A.has("up") or GameState.has_up(P.A.up)


func uses(i: int) -> int:
	var l: Array = GameState.g.get("potty", [])
	return int(l[i]) if i < l.size() and l[i] != null else 0


func dirty(P: Dictionary) -> bool:
	return not P.sauna and uses(P.i) >= DIRTY


## New night (or new guests): nobody is in a booth and the doors are shut.
func reset() -> void:
	for P in booths:
		P.who = null
		P.want = 0.0
		P.open = 0.0
		if P.door:
			P.door.rotation.y = 0.0


func _process(dt: float) -> void:
	_t += dt
	for P in booths:
		if P.who != null and not is_instance_valid(P.who):
			P.who = null
			P.want = 0.0
		animate(P, dt)
		if P.sauna:
			continue
		var live: bool = on(P)
		if P.free:
			P.free.visible = P.who == null
		if P.busy:
			P.busy.visible = P.who != null
		for k in 3:
			var f: MeshInstance3D = P.flies[k]
			f.visible = live and dirty(P)
			if f.visible:   # a few flies circle a grubby one
				var a: float = _t * (2.2 + k * 0.7) + k * 2.1
				var c: Vector3 = P.A.pos
				f.position = Vector3(c.x + cos(a) * (0.25 + k * 0.06), 2.28 + sin(_t * 3.0 + k) * 0.08, c.z + sin(a * 1.3) * (0.22 + k * 0.05))
	_lamp.visible = GameState.has_up("potty2") or true
	_lamp.light_energy = 1.6 * (1.0 if NightEvents.power_on() else 0.0) * NightSky.I2E   # 1.0 boothLamp is on the mains


## The door eases open and shut as `want` says.
func animate(P: Dictionary, dt: float) -> void:
	P.open += clampf(P.want - P.open, -dt * 1.6, dt * 1.6)
	if P.door:
		var e: float = P.open * P.open * (3.0 - 2.0 * P.open)
		var was: float = P.door.rotation.y
		P.door.rotation.y = P.swing * e
		DoorSwing.sound(P.door, was, P.door.rotation.y, "shed")


# ---------------------------------------------------------------- the keeper

func prompt(i: int) -> String:
	var P: Dictionary = booths[i]
	if not on(P):
		return ""
	if P.who != null:
		return "Occupied (the little sign says so)"
	if dirty(P):
		return "E: scrub the porta-potty"
	return "The porta-potty (%s)" % ("clean enough for now" if uses(i) > 0 else "spotless, and it smells of pine")


func scrub(i: int) -> void:
	var P: Dictionary = booths[i]
	if not on(P) or P.who != null or not dirty(P):
		return
	var l: Array = GameState.g.get("potty", [])
	while l.size() <= i:
		l.append(0)
	l[i] = 0
	GameState.g["potty"] = l
	GameState.g.get("learned", {})["potty"] = true
	get_tree().call_group("hud", "note", "You scrub the porta-potty until it smells of pine again.")
	GameState.save_game()


# ---------------------------------------------------------------- the guests (called from Guest.tick)

## One call per guest per frame. Starts a trip now and then, steps one in progress; true means the guest is busy and Guest.tick
## should do nothing else this frame.
static func tick_guest(g, dt: float) -> bool:
	if inst == null:
		return false
	if g.loo != null:
		inst._walk(g, dt)
		return true
	if g.state != "sitting":
		return false
	if inst.wants(g) and randf() < dt * 0.025:
		var P: Variant = inst.booth_for(g)
		if P != null:
			inst.start(g, P)
			return true
	elif Sauna.inst != null and Sauna.inst.wants(g) and randf() < dt * 0.02:
		inst.start(g, Sauna.inst.booth)
		return true
	return false


func busy(g) -> bool:
	return g.hearth != null or g.lying or (g.speech != null and g.mgr.now < g.speech.until) or g.arguing or g.anim == "toloft" or g.seat >= 3


func wants(g) -> bool:
	if g.loo_want < 0:
		g.loo_want = 1 if randf() < 0.5 else 0
	return g.loo_want == 1 and g.loo == null and not g.loo_done and g.state == "sitting" and not busy(g) and g.mgr.now - g.seated_at > 12.0 		and served(g)


## Christian: a guest only heads out to the porta-potty once every wish of theirs is met (or given up on), not mid-order.
static func served(g) -> bool:
	return (g.needs as Dictionary).values().all(func(v): return v.done or v.failed)


func booth_for(g) -> Variant:
	var list: Array = booths.filter(func(P): return on(P) and P.who == null)
	var at := Vector2(g.position.x, g.position.z)
	list.sort_custom(func(a, b):
		if dirty(a) != dirty(b):
			return not dirty(a)
		return Vector2(a.A.front.x, a.A.front.z).distance_to(at) < Vector2(b.A.front.x, b.A.front.z).distance_to(at))
	return list[0] if not list.is_empty() else null


func _speed(v: float) -> float:
	return v * (1.0 - float(GameState.n.get("snowedIn", 0.0)) * 0.35)


func start(g, P: Dictionary) -> void:
	var seat: Dictionary = g.mgr.seat(g.seat)
	var front: Vector3 = g.mgr.seat_front(seat)
	var via: Array = [Vector3(-0.95, 0, -0.35)] if g.seat == 1 else ([Vector3(-0.6, 0, 0.9)] if g.seat == 2 else [])
	var way: Array = [front] + via + [HUB] + DOOR + YARD
	for v in P.A.get("via", []):
		way.append(v)
	way.append(P.A.front)
	var back := way.duplicate()
	back.reverse()
	P.who = g
	g.loo = {"P": P, "ph": "walk", "t": 0.0, "back": back, "opened": false, "dur": 0.0, "yuck": false}
	g.path = [Vector3(g.position.x, 0, g.position.z)] + way
	g.walk = null
	g.rise = true
	g.rise_h = seat.h
	var lq = g.get_meta("lap_quilt") if g.has_meta("lap_quilt") else null
	if lq:
		lq.visible = false
	if randf() < 0.5 and g.mgr.player_local().distance_to(g.position) < 6.0:
		g.say(_pick(["Is that the sauna I smell? I am going out for a steam.", "A sauna! Back when I am pink.", "Nothing like a steam on a night like this."]
			if P.sauna else ["Excuse me a moment.", "Back in a minute. Nature calls.", "Where is the... ah, I see it."]))


func _pick(a: Array) -> String:
	return a[randi() % a.size()]


## On the way: up on the porch boards, and the front door opens as they reach it and shuts once they're through (only a door they
## opened themselves; one the keeper left open stays open).
func _step(L: Dictionary, p: Vector3) -> float:
	var y := 0.0
	if p.z > 3.0 and p.z < 5.5 and absf(p.x) < 4.4:
		y = Guest.porch_y(p.z, 0.0) * smoothstep(3.0, 3.3, p.z)
	var d := Vector2(p.x - DOOR_X, p.z - 3.1).length()
	var fire := inn.get_node_or_null("Fire")
	if fire:
		if d < 0.95 and not GameState.n.get("doorOpen", false):
			fire.set_door(true)
			L.opened = true
		elif L.opened and d > 1.5:
			L.opened = false
			if GameState.n.get("doorOpen", false):
				fire.set_door(false)
	return y


func _face(g, to: Vector3, dt: float) -> void:
	var want := atan2(to.x - g.position.x, to.z - g.position.z)
	g.rotation.y += g._ang_diff(want, g.rotation.y) * minf(1.0, dt * 5.0)


func _walk(g, dt: float) -> void:
	var L: Dictionary = g.loo
	var P: Dictionary = L.P
	var seat: Dictionary = g.mgr.seat(g.seat)
	L.t += dt
	match L.ph:
		"walk":
			var done: bool = g.path_walk(dt, _speed(0.85))
			g.position.y = _step(L, g.position)
			if done:
				L.ph = "open"
				L.t = 0.0
				P.want = 1.0
		"open":
			_face(g, P.A.inside, dt)
			if L.t > 0.8:
				L.ph = "in"
				g.path = [Vector3(g.position.x, 0, g.position.z), P.A.inside]
				g.walk = null
				g.rise = false
		"in":
			if g.path_walk(dt, 0.55):
				L.ph = "busy"
				L.t = 0.0
				P.want = 0.0
				L.dur = 16.0 + randf() * 8.0 if P.sauna else 6.0 + randf() * 5.0
				L.yuck = not P.sauna and dirty(P)
				if not P.sauna:
					var l: Array = GameState.g.get("potty", [])
					while l.size() <= P.i:
						l.append(0)
					l[P.i] = uses(P.i) + 1
					GameState.g["potty"] = l
		"busy":
			_face(g, P.A.front, dt)
			if L.t > L.dur:
				L.ph = "open2"
				L.t = 0.0
				P.want = 1.0
		"open2":
			_face(g, P.A.front, dt)
			if L.t > 0.7:
				L.ph = "out"
				g.path = [Vector3(g.position.x, 0, g.position.z), P.A.front]
				g.walk = null
		"out":
			if g.path_walk(dt, 0.7):
				P.want = 0.0
				P.who = null
				L.ph = "back"
				g.path = [Vector3(g.position.x, 0, g.position.z)] + (L.back as Array).slice(1)
				g.walk = null
				if L.yuck:
					g.loo_yuck = true
					g.say(_pick(["That could do with a scrub. Just saying.", "Hm. Somebody should clean that.", "I have seen cleaner barns."]))
					g.mgr.toast("The porta-potty needs a scrub. Look at it and click.")
				elif P.sauna:
					g.sauna = true
					g.face.emote("happy", 6.0)
					if randf() < 0.6:
						g.say(_pick(["Ahh. I am made of butter now.", "That was exactly what I needed.", "Pink as a boiled shrimp, and happy.", "Whoever built that sauna, bless them."]))
				elif dirty(P):
					g.mgr.toast("The porta-potty needs a scrub. Look at it and click.")
		"back":
			var done: bool = g.path_walk(dt, _speed(0.85))
			g.position.y = _step(L, g.position)
			if done:
				L.ph = "sit"
				L.t = 0.0
				L.from = g.position
				L.ry0 = g.rotation.y
		"sit":   # turn, back into the seat, sit
			var k0 := minf(1.0, L.t / 1.3)
			var k1: float = g._smooth01(k0 / 0.5)
			var k2: float = g._smooth01((k0 - 0.42) / 0.58)
			g.rotation.y = L.ry0 + g._ang_diff(seat.ry, L.ry0) * k1
			g.position = Vector3(lerpf(L.from.x, seat.p.x, k2), 0.02 * k2, lerpf(L.from.z, seat.p.z, k2))
			g.pose_sit_blend(k2, seat.h)
			if k0 >= 1.0:
				g.position = seat.p
				g.position.y = 0.02
				g.rotation.y = seat.ry
				g.pose_sit(true, seat.h)
				g.loo = null
				g.loo_done = true
				var lq = g.get_meta("lap_quilt") if g.has_meta("lap_quilt") else null
				if lq:
					lq.visible = true


func _exit_tree() -> void:
	if inst == self:
		inst = null
