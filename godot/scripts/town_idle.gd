class_name TownIdle
## Bits of life for the town's people (town_crowd.gd, town_life.gd) wherever they are. Standing about they keep a small
## routine: look round, rub their hands against the cold, check a watch, hug themselves, stamp their boots; at a shop
## window they browse and point. Two stood together chat (one talks with their hands, the other listens and nods, now and
## then both laugh). Walking, standing or sitting, a keeper coming close gets a glance (once, for a few seconds). `say`
## floats a word over the head in the town's cream pixel font. The caller keeps one `fresh()` Dictionary per body and
## calls `tick` every physics frame after it has moved the body (the gait owns the arms while walking).

const STAND := ["look", "look", "cold", "watch", "hug", "stamp"]
const BROWSE := ["browse", "browse", "point", "look"]
const GLANCE := 6.0        ## m: closer than this the keeper is worth a look
const CHATTER := ["Cold one tonight.", "Did you see the lake?", "Ha!", "No way.", "Really?", "Mm-hm.", "The cocoa's good.",
	"More snow tomorrow.", "How's your mother?", "Oh, stop.", "Right?", "I know!"]


const FLINCH := 0.5        ## s
const WAVE := 1.6

static var wind := 0.0     ## 0-1, a storm: walkers lean into it, heads down (TownLife sets it)


## `s.eye` is a place to look at for `eye_t` s, after `eye_d` s (nobody reacts at the same moment), which wins over the
## glance; `word`, `flinch` and `wave` start with the look. `hold` to `beat_t` are TownHold's (what's in their hands).
static func fresh() -> Dictionary:
	return {"do": "look", "left": randf_range(1.0, 4.0), "t": randf() * 10.0, "hy": 0.0, "hx": 0.0, "look": 0.0,
		"glance": 0.0, "glen": 1.0, "cd": randf_range(0.0, 3.0), "label": null, "say": 0.0,
		"eye": Vector3.ZERO, "eye_t": 0.0, "eye_d": 0.0, "word": "", "flinch": 0.0, "wave": 0.0,
		"hold": "", "prop": null, "hold_t": 0.0, "beat": randf_range(3.0, 10.0), "beat_t": -1.0}


## `mode`: "walk", "stand", "browse", "sit" or "chat" (with `other`, the body they're talking to).
static func tick(b: Guest, s: Dictionary, dt: float, mode: String, keeper: Node3D, other: Node3D = null) -> void:
	s.t += dt
	s.left -= dt
	s.cd -= dt
	s.glance -= dt
	_label(s, dt)
	var k := 1.0 - exp(-dt * 6.0)
	# the head: the keeper if glancing, else the one they talk to, else what the routine says
	var want_y := 0.0
	var want_x := 0.0
	var to_k := Vector3.ZERO
	if keeper:
		to_k = b.to_local(keeper.global_position)
		var near := to_k.length() / maxf(b.scale.y, 0.01) < GLANCE and to_k.z > -0.5
		if near and s.cd <= 0.0 and s.glance <= 0.0:
			s.glance = randf_range(1.6, 3.2)
			s.glen = s.glance
			s.cd = s.glance + randf_range(6.0, 12.0)
	if mode != "walk" and mode != "sit":
		if s.left <= 0.0:
			var was: String = s.do
			_pick(s, mode, other)
			if s.do == "laugh" and was != "laugh":
				Sfx.person("laugh", b.data, b.global_position + Vector3.UP * 1.6, 0.8)
	if s.eye_d > 0.0:
		s.eye_d -= dt
		if s.eye_d <= 0.0 and s.word != "":
			say(b, s, s.word, 2.0)
			s.word = ""
	elif s.eye_t > 0.0:
		s.eye_t -= dt
		s.flinch = maxf(0.0, s.flinch - dt)
		s.wave = maxf(0.0, s.wave - dt)
	if s.eye_d <= 0.0 and s.eye_t > 0.0:
		var to_e := b.to_local(s.eye)
		want_y = clampf(atan2(to_e.x, to_e.z), -1.2, 1.2)
	elif s.glance > 0.0 and keeper:
		want_y = clampf(atan2(to_k.x, to_k.z), -1.1, 1.1)
		want_x = clampf(-atan2(to_k.y + 0.1, Vector2(to_k.x, to_k.z).length()), -0.3, 0.3)
		want_x += 0.25 * sin(clampf((s.glen - s.glance) / 0.7, 0.0, 1.0) * PI)   # a small nod as they look up
	elif other and is_instance_valid(other):
		var to_o := b.to_local(other.global_position)
		want_y = clampf(atan2(to_o.x, to_o.z), -1.0, 1.0)
	elif mode == "walk":
		want_y = 0.0
	else:
		if s.t - s.look > 2.5 and randf() < dt * 0.6:
			s.look = s.t
			s.ly = randf_range(-0.8, 0.8)
		want_y = s.get("ly", 0.0)
		if s.do == "browse":
			want_y = 0.35 * sin(s.t * 0.4)
			want_x = 0.15
		if TownHold.EYES_ON.has(s.hold):   # eyes on their work, up from it now and then
			var up := TownHold.beat(s)
			want_y *= up
			want_x = TownHold.EYES_ON[s.hold] * (1.0 - up)
	var acting: bool = s.eye_d <= 0.0 and s.eye_t > 0.0
	if s.do == "watch" and s.left > 0.6 and mode != "walk" and not acting:
		want_y = 0.35
		want_x = 0.5
	if mode == "walk":
		want_x += 0.2 * wind
	if s.hold == "mug":
		want_y *= 1.0 - TownHold.beat(s)
		want_x = lerpf(want_x, -0.1, TownHold.beat(s))
	s.hy = lerpf(s.hy, want_y, 1.0 - exp(-dt * 4.0))
	s.hx = lerpf(s.hx, want_x, 1.0 - exp(-dt * 4.0))
	var turned: float = b.gaiter.twist if mode == "walk" and b.gaiter else 0.0
	b.head.rotation.y = s.hy - turned * 0.85   # looking where they look, not swung about by the shoulders
	b.head.rotation.x = s.hx
	var jump: float = sin(s.flinch / FLINCH * PI) if acting else 0.0
	if mode == "walk":
		if b.walk == null or b.walk.rise >= 1.0:   # not while getting up off a bench
			if b.gaiter:
				b.gaiter.lean = lerpf(0.04 * wind, -0.15, jump)
			s.up = move_toward(s.get("up", 0.0), 1.0 if acting and s.wave > 0.0 else 0.0, dt * 4.0)
			if acting and s.wave > 0.0:   # over the gait, which takes the arm back by itself
				ease_joint(b.arms[1], Vector3(-0.2, 0, -(2.55 + 0.25 * sin(s.t * 9.0))), s.up)
				b.elbows[1].rotation.x = lerpf(b.elbows[1].rotation.x, -0.35, s.up)
		TownHold.pose(b, s, dt, mode)
		return
	if mode == "sit":
		TownHold.pose(b, s, dt, mode)
		return
	# arms and legs: the routine's pose, eased in
	var p := [Vector3(0, 0, b.arm_hang), Vector3(0, 0, -b.arm_hang), Vector3(-0.15, 0, 0), Vector3(-0.15, 0, 0)]
	var t: float = s.t
	var lean: float = TownHold.BEND.get(s.hold, 0.0) if s.has("work") else 0.0
	match s.do:
		"cold":
			p = _hands(b, Vector3(0.03, 1.07, 0.27), Vector3(-0.03, 1.06, 0.27))
			p[2].y = sin(t * 10.0) * 0.17   # the forearms rub: moving the hands' targets had the elbows hunting for room
			p[3].y = p[2].y
			lean = 0.06
		"hug":
			p = _hands(b, Vector3(-0.11, 1.1, 0.24), Vector3(0.11, 1.12, 0.23))
			b.torso.rotation.z += sin(t * 18.0) * 0.006   # a shiver
		"watch":
			if s.left > 0.6:
				var w := _hands(b, Vector3(0.02, 1.2, 0.33), Vector3(-0.05, 1.12, 0.3))
				p[0] = w[0]
				p[2] = w[2]
		"point":
			if s.left > 1.0:
				p[1] = Vector3(-1.25, 0.0, -0.12)
				p[3] = Vector3(-0.2, 0, 0)
		"browse":
			lean = 0.07
		"stamp":
			if b.gaiter:
				b.gaiter.stamp(0 if sin(t * 3.5) > 0.0 else 1)
			p[0] = Vector3(0, 0, 0.2)
			p[1] = Vector3(0, 0, -0.2)
		"talk":
			p[0] = Vector3(-0.25 - 0.15 * sin(t * 3.1), 0, 0.12)
			p[1] = Vector3(-0.25 - 0.15 * sin(t * 2.3 + 1.0), 0, -0.12)
			p[2] = Vector3(-1.1 + 0.3 * sin(t * 4.2), 0.2 * sin(t * 2.7), 0)
			p[3] = Vector3(-1.0 + 0.3 * sin(t * 3.6 + 0.8), -0.2 * sin(t * 2.2), 0)
			b.head.rotation.x += 0.05 * sin(t * 5.0)
		"listen":
			b.head.rotation.x += 0.1 * maxf(0.0, sin(t * 2.2)) * float(fmod(t, 6.0) < 2.0)   # a nod now and then
		"laugh":
			lean = -0.06 + 0.04 * absf(sin(t * 13.0))
			b.head.rotation.x -= 0.15
			p[2] = Vector3(-0.6, 0, 0)
			p[3] = Vector3(-0.6, 0, 0)
	if acting and s.wave > 0.0:
		p[1] = Vector3(-0.2, 0.0, -(2.55 + 0.25 * sin(t * 9.0)))
		p[3] = Vector3(-0.35, 0, 0)
	b.torso.rotation.x = lerpf(b.torso.rotation.x, lerpf(lean, -0.14, jump), 1.0 - exp(-dt * 16.0) if jump > 0.0 else k)
	b.set_meta("idle_do", s.do)
	b.stand(dt)
	for i in 2:
		ease_joint(b.arms[i], p[i], k)
		ease_joint(b.elbows[i], p[2 + i], k)
	TownHold.pose(b, s, dt, mode)
	if b.mouth:
		var talking: bool = s.do == "talk" or s.say > 0.0
		b.mouth.visible = talking
		if talking:
			b.mouth.scale = Vector3(0.85, 0.3 + 0.8 * absf(sin(t * 16.0 + sin(t * 4.3) * 2.0)), 0.4)


## Turn joint `j` part of the way (`k`, 0-1) to the pose `to` (its angles), the short way round. Never lerp the angles
## themselves: one pose has many sets of them, and an arm went in circles and behind the back from one to another.
static func ease_joint(j: Node3D, to: Vector3, k: float) -> void:
	j.quaternion = j.quaternion.slerp(Basis.from_euler(to, j.rotation_order).get_rotation_quaternion(), k)


## The `mode` of someone stood at `place`: at a shop's window or its shelves they browse; the cold is for outdoors.
static func standing(place: String) -> String:
	return "browse" if place.ends_with("_door_out") or place.ends_with("_door_in") else "stand"


static func _pick(s: Dictionary, mode: String, other: Node3D) -> void:
	if mode == "chat":
		var theirs: String = other.get_meta("idle_do", "") if other else ""
		s.do = "listen" if theirs == "talk" else ("laugh" if theirs == "laugh" or randf() < 0.12 else ("talk" if randf() < 0.55 else "listen"))
		s.left = randf_range(2.5, 5.0) if s.do != "laugh" else 1.6
	elif s.hold != "":   # their hands are full
		s.do = "look"
		s.left = randf_range(4.0, 9.0)
	else:
		s.do = (BROWSE if mode == "browse" else STAND).pick_random()
		s.left = randf_range(4.0, 9.0) if s.do != "stamp" else 1.8


## The arm and elbow rotations that put the left hand on `l` and the right on `r` (body-local, metres up from the feet,
## +z in front, clear of the belly): reach_arm works them out, and the arms are put back so the caller can ease into them.
static func _hands(b: Guest, l: Vector3, r: Vector3) -> Array:
	var out := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var a0: Vector3 = b.arms[i].rotation
		var e0: Vector3 = b.elbows[i].rotation
		b.elbows[i].rotation = Vector3.ZERO   # no twist left over from talking
		b.reach_arm(i, b.global_transform * TownHold._front(b, l if i == 0 else r))
		out[i] = b.arms[i].rotation
		out[2 + i] = b.elbows[i].rotation
		b.arms[i].rotation = a0
		b.elbows[i].rotation = e0
	return out


## A word over the head for `secs` seconds (the crowd's hello, a chat line).
static func say(b: Guest, s: Dictionary, text: String, secs := 2.2) -> void:
	if s.label and is_instance_valid(s.label):
		s.label.queue_free()
	var l := Label3D.new()
	l.text = text
	l.font = load(UiStyle.PIXEL)
	l.font_size = 40
	l.pixel_size = 0.004
	l.modulate = UiStyle.CREAM
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.06, 0.04, 0.7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.0
	b.add_child(l)
	s.label = l
	TalkType.aloud(b, text, TalkType.voice(String(b.data.get("name", "")), b.data))
	s.say = secs


static func _label(s: Dictionary, dt: float) -> void:
	if s.say <= 0.0:
		return
	s.say -= dt
	if s.say <= 0.0 and s.label and is_instance_valid(s.label):
		s.label.queue_free()
		s.label = null
