class_name TownMeet
## Regulars stopping to talk (TownLife.meets; docs/superpowers/specs/2026-12-19-town-aware-busy-design.md). Two who pass
## within NEAR m stop and face each other, or two on neighbouring benches chat where they sit, and swap a few lines, once
## a night. The keeper's car (TownReact) and the keeper talking to either end it. A walker held up is left `late`, so
## TownLife hurries them back onto their timetable.

const NEAR := 3.0
const BENCH := 8.0        ## m: two both sitting this close chat without getting up
const DOORWAY := 1.5      ## m round a shop's door spots: nobody stops there
const CLEAR := 0.4        ## m in from the asphalt: a kerb edge or a crossing's end is still the road

## Lines by pair (the two keys in ABC order), each [who, what]; short, they float over one head at a time.
const LINES := {
	"bram|pip": [["pip", "Bram! Did you plough the clouds too?"], ["bram", "Just the road, kid."],
		["pip", "You missed a bit of sky."], ["bram", "Mm. After my coffee."]],
	"elias|hazel": [["hazel", "Catch anything, Elias?"], ["elias", "Cold."],
		["hazel", "I'm knitting you a warmer hat."], ["elias", "...Not pink."]],
	"mara|pip": [["mara", "Pip! Did you post that letter?"], ["pip", "Which letter?"],
		["mara", "The one in your hand, dear."], ["pip", "Oh. That letter."]],
}
## For a pair with nothing of their own: each says their trait's opening, the other their trait's answer.
const OPENERS := {"chatty": "Have you heard about the drifts?", "quiet": "Evening.", "kind": "Are you keeping warm, love?",
	"gruff": "Snow again.", "dreamy": "Did you see the stars?", "tired": "Long night?", "tuneful": "Any requests?"}
const ANSWERS := {"chatty": "Oh, I've heard. I told everyone!", "quiet": "Mm.", "kind": "Warmer for seeing you.",
	"gruff": "Hm. Could be worse.", "dreamy": "Sorry, I was miles away.", "tired": "Ask me after I've slept.", "tuneful": "There's a song in that."}

static var done := {}     ## "a|b" -> the night they last talked (static: the town streams in again; nothing is saved)

var life: TownLife
var live: Array = []      ## meetings under way: {a, b, to: [a's, b's], lines, i, t, step, secs}


func _init(l: TownLife) -> void:
	life = l


## Who `key` is talking with, or "".
func with(key: String) -> String:
	for m in live:
		if m.a == key:
			return m.b
		if m.b == key:
			return m.a
	return ""


## End `key`'s meeting, if any, taking the words down.
func stop(key: String) -> void:
	for m in live.duplicate():
		if m.a == key or m.b == key:
			live.erase(m)
			for k in [m.a, m.b]:
				if life._st.has(k):
					var s: Dictionary = life._st[k].idle
					if s.say > 0.0:
						s.say = 0.001
					s.left = 0.0   # out of "talk" at once


func reset() -> void:
	for m in live.duplicate():
		stop(m.a)
	done.clear()


## Not on the road, nor in a shop's doorway.
static func ok_spot(l: TownLife, at: Vector3) -> bool:
	var road := l._nav().get_node("Road") as NavigationRegion3D
	var q := NavigationServer3D.region_get_closest_point(road.get_rid(), at)
	if l.react._on_road(at) or Vector2(q.x - at.x, q.z - at.z).length() < CLEAR:
		return false
	for place in TownPlaces.PLACES:
		if "_door_" in place and l.to_world(place).distance_to(at) < DOORWAY:
			return false
	return true


func _ready_to_talk(key: String) -> bool:
	if key == life.talking or with(key) != "" or not is_instance_valid(life.bodies.get(key)):
		return false
	var b: Guest = life.bodies[key]
	var st: Dictionary = life._st[key]
	if b.rise or st.has("dodge") or st.get("kerb", 0.0) > 0.0 or (st.sit_k >= 0.0 and st.sit_k < 1.0):
		return false
	return st.sit_k >= 1.0 or ok_spot(life, b.global_position)   # a seat is off the walkable, never in the way


## Once a physics frame: meetings move on, and new ones start.
var _look := 0.0   ## s until anyone looks for someone to talk to again

func tick(dt: float) -> void:
	for m in live.duplicate():
		var gone := false
		for i in 2:
			var k: String = [m.a, m.b][i]
			gone = gone or k == life.talking or not is_instance_valid(life.bodies.get(k)) or life._st[k].to != m.to[i]
		m.t += dt
		if gone or m.t >= m.secs:
			stop(m.a)
		elif m.i < m.lines.size() and m.t >= m.i * m.step:
			_say(m)
	_look -= dt
	if _look > 0.0:
		return
	_look = 0.2
	var keys: Array = []
	for f in TownFolk.REGULARS:
		if _ready_to_talk(f.key):
			keys.append(f.key)
	keys.sort()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var a: String = keys[i]
			var b: String = keys[j]
			if with(a) == "" and with(b) == "" and int(done.get(a + "|" + b, -1)) != int(GameState.g.night) and _near(a, b):
				_start(a, b)


func _near(a: String, b: String) -> bool:
	var p: Vector3 = life.bodies[a].global_position
	var q: Vector3 = life.bodies[b].global_position
	var sitting: bool = life._st[a].sit_k >= 1.0 and life._st[b].sit_k >= 1.0
	if p.distance_to(q) > (BENCH if sitting else NEAR) or absf(p.y - q.y) > 1.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.4, q + Vector3.UP * 1.4)
	var keeper := life._keeper() as CollisionObject3D
	if keeper:
		ray.exclude = [keeper.get_rid()]
	return life.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()   # not through a wall


func _start(a: String, b: String) -> void:
	done[a + "|" + b] = int(GameState.g.night)
	var lines: Array = LINES.get(a + "|" + b, [])
	if lines.is_empty():
		var t := func(k: String) -> String: return life._folk[k].trait
		lines = [[a, OPENERS[t.call(a)]], [b, ANSWERS[t.call(b)]]]
	var secs := randf_range(8.0, 12.0)
	live.append({"a": a, "b": b, "to": [life._st[a].to, life._st[b].to], "lines": lines, "i": 0, "t": 0.0,
		"step": secs / lines.size(), "secs": secs})
	for k in [a, b]:
		var st: Dictionary = life._st[k]
		if not st.arrived:
			st.late = true   # they make it up on the way (TownLife._caught_up)


## The next line, over its speaker's head alone, with their hands talking and the other's listening.
func _say(m: Dictionary) -> void:
	var line: Array = m.lines[m.i]
	m.i += 1
	for k in [m.a, m.b]:
		var s: Dictionary = life._st[k].idle
		s.left = m.step
		if k == line[0]:
			s.do = "talk"
			TownIdle.say(life.bodies[k], s, line[1], m.step)
		else:
			s.do = "listen"
			if s.say > 0.0:
				s.say = 0.001


## `key`'s frame while they talk: true, and TownLife leaves them be. Standing they turn to each other; sitting, only heads.
func hold(key: String, b: Guest, st: Dictionary, dt: float, keeper: Node3D) -> bool:
	var other := with(key)
	if other == "":
		return false
	var o: Guest = life.bodies.get(other)
	if not is_instance_valid(o):
		return false
	if st.sit_k >= 1.0:
		TownIdle.tick(b, st.idle, dt, "sit", keeper, o)
		return true
	if b.walk:
		b.walk.v = 0.0
	var to := life.to_local(o.global_position) - b.position
	b.rotation.y += b._ang_diff(atan2(to.x, to.z), b.rotation.y) * minf(1.0, dt * 4.0)
	TownIdle.tick(b, st.idle, dt, "chat", keeper, o)
	return true
