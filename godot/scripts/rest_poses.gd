class_name RestPoses
## Everyone in every pose they rest in (Christian, 2027-01-01: "Opal and others rest with their arms sticking out"): check_guests.gd measures the
## arms, tools/rest_shots.gd takes the pictures.

const MOODS := ["neutral", "happy", "excited", "sad", "curious", "surprised", "grumpy", "shy", "sleepy", "cold", "content", "angry", "proud"]   ## what hands are seated to (Faces)
const ALL := ["neutral", "happy", "excited", "sad", "curious", "surprised", "grumpy", "shy", "sleepy", "cold", "content", "angry", "proud",
	"talk", "quilt", "doze", "doze_left", "doze_right", "cross", "bed", "bed_left", "bed_right", "bed_fed"]


## Who can sit in the cabin: the looks of everyone in the data, by model.
static func looks(gs: Guests) -> Dictionary:
	var out := {}
	var add := func(look: Dictionary) -> void:
		var k := String(look.get("tripo", look.get("costume", "")))
		if k != "" and not out.has(k) and Guest.has_body(look):
			out[k] = look
	for i in Guests.D.TRAVELERS.size():
		add.call(gs.traveler(i).look)
	for list: Array in [Guests.QD.UNIQUES, Guests.QD.PARTNERS.values(), Guests.QD.REGULAR_CHARS, Story.SD.SPECIALS, Story.SD.ODDBALLS, Story.SD.COMPANIONS.values()]:
		for d in list:
			add.call(d.look)
	add.call(StoryNights.tilly().look)
	for who in ["dot", "inge"]:
		add.call(gs.story.arc_guest(who).look)
	for k in Guests.TRIPO_FEMALE + Guests.TRIPO_MALE:
		add.call({"tripo": k})
	return out


## Somebody in seat `seat`, come to rest in `pose`: the game's own frames, run through by hand.
## "mug:2.4" and "cookie:2.4": that long into having one.
static func rest(gs: Guests, look: Dictionary, pose: String, seat := 0, secs := 8.0) -> Guest:
	var snack := pose.contains(":")
	if snack:
		secs = float(pose.get_slice(":", 1))
	var g := Guest.new()
	g.mgr = gs
	g.seat = seat
	var n := 0
	while (hash("Rest%d" % n) % 3 == 1) != (pose == "cross"):
		n += 1
	g.data = {"key": "rest", "name": "Rest%d" % n, "look": look, "trait": ""}
	gs.add_child(g)
	g.build()
	g.skin.set_process(false)
	g.visible = true
	var s: Dictionary = gs.seat(seat)
	g.position = Vector3(s.p.x, 0.02, s.p.z)
	g.rotation.y = s.ry
	g.state = "sitting"
	g.pose_sit(true, s.h)
	g.shawl = pose == "quilt"
	g._gaze_t = INF
	var t := 0.0
	if pose.begins_with("doze") or pose == "cross" or pose.begins_with("bed"):
		for i in 30:   # awake first, hands in the lap, as they all are
			_frame(g, t)
			t += DT
		if pose.begins_with("bed"):
			if pose == "bed_fed":
				g.hand_side = signf((g.arms[1] as Node3D).position.x)   # as a meal leaves it
			g.lie_down()
		g.state = "asleep"
		g.toss_t = INF
		g.pose = (0.24 if pose.begins_with("bed") else 0.22) * (1.0 if pose.ends_with("left") else -1.0 if pose.ends_with("right") else 0.0)
	else:
		g.convo_mood = pose if pose in MOODS else "neutral"
		if snack:
			for i in 30:
				_frame(g, t)
				t += DT
			g._serve({"k": "mug", "item": "Item_mug", "mallows": 3} if pose.begins_with("mug") else {"k": "cookie", "item": "Item_cookie_sugar"})
	for i in int(secs / DT):
		if pose == "talk":
			g.speech = {"text": "x".repeat(99), "shown": 0.0, "until": INF}
		_frame(g, t)
		t += DT
	return g


const DT := 1.0 / 30.0
const ELBOW := 0.22   ## m an elbow may be out past its shoulder (proud, hands on the hips, is 0.20), and a hand
const WIDE := 0.1

static func _frame(g: Guest, t: float) -> void:
	if g.state == "asleep":
		g._sleeping(DT, t)
	else:
		if g.snack:
			g._snacking(DT)
		g.face.live_face(DT, g.speech != null, g.eating())
		g.face.body_language(DT, t, g.speech != null)
	g.skin._process(DT)


## How far each arm goes, in metres of the model's own size: [the elbow out past the shoulder, the hand out past it, the elbow back behind it].
static func out(g: Guest) -> Array:
	var r := [0.0, 0.0, 0.0]
	for i in 2:
		var side := signf((g.arms[i] as Node3D).position.x)
		var sh := g.torso.to_local((g.arms[i] as Node3D).global_position)
		var el := g.torso.to_local((g.elbows[i] as Node3D).global_position)
		var ha := g.torso.to_local((g.elbows[i] as Node3D).to_global(g.hand_offs[i]))
		r[0] = maxf(r[0], (el.x - sh.x) * side)
		r[1] = maxf(r[1], (ha.x - sh.x) * side)
		r[2] = maxf(r[2], sh.z - el.z)
	return r


## A whole evening of `look` in seat `seat`, as the game plays it: let in, sat down, kept waiting, fed, given cocoa, asleep. `each` is called with the guest
## after every frame.
static func evening(gs: Guests, look: Dictionary, seat: int, each: Callable) -> void:
	gs.clear_guests()
	var d := gs.generic_guest()
	d.look = look
	d.carry = null
	d["trait"] = ""
	var g := gs.add_guest(d, seat)
	g.avoid = null
	g.needs = {"food": {"t": 999.0, "max": 999.0, "done": false, "failed": false}}
	g.skin.set_process(false)
	g.visible = true
	g.approach = true
	g.walk = null
	g.position = g._door_at(0)
	g.state = "knocking"
	gs.let_in()
	var t := 0.0
	var sat := -1.0
	var slept := -1.0
	while t < 200.0 and (slept < 0.0 or t - slept < 25.0):
		gs._process(DT)
		g.skin._process(DT)
		t += DT
		each.call(g)
		if sat < 0.0 and g.state == "sitting":
			sat = t
		if sat >= 0.0 and g.state == "sitting" and t - sat > 8.0:
			g.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
			g.receive("cocoa", {"mallows": 2})
		if g.state == "asleep" and slept < 0.0:
			slept = t
