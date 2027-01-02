class_name RoadLift
extends Node3D
## A hitchhiker on the mountain road (Kevin's pick for life on the drive, 2026-12-10). About one day in four (DriveSeed "lift"),
## one of the unique residents with a questline waits at the right-hand verge partway toward town, holding up a hand-lettered
## sign (cabin-keeper/blender/build_hitch_sign.py, hitch_sign.glb), and waves as the car comes. Stop beside them (slower than
## drive_car.EXIT_SPEED) and press E: they walk round to the passenger door and climb in, sit in the passenger seat (the keeper's
## seated pose from car_cockpit._seat_driver, mirrored, the torso drawn smaller) with the sign on the back seat, and talk on the
## way: a Conversations of their own whose lines go on by themselves so the keeper can keep driving (1-2 or E pick the reply).
## Stopped at the road's end, by the town, they say goodbye, pay a few coins, count as `Quests.event("lift")` (for a future step),
## and get out. Drive past without stopping and they shrug. Only on the way to town, and once a day (`g.liftDay`).
## Hooks: mountain_road._ready adds it; drive_car asks `prompt` for its E prompt and `pick_up` before E gets the keeper out.
## Check: `-- --road --qa-lift [--shot <dir>]` (tools/qa_lift.gd).

const SIGN := preload("res://assets/models/hitch_sign.glb")
const QD := preload("res://data/quests_data.gd")
const CHANCE := 0.25          ## share of days somebody waits
const VERGE := 4.4            ## m right of the centreline they stand, just off the asphalt
const NEAR := 7.5             ## m from the car: close enough to offer the lift
const SHOW_AT := 160.0        ## they are there once the car is this far off...
const WAVE_AT := 90.0         ## ...and wave once it is this close
const EXIT := 2.0             ## m/s: drive_car.EXIT_SPEED
const HIP := Vector3(0.36, 0.87, 0.42)   ## car-local: the passenger's hips, the driver's (CarCockpit.HIP) mirrored
const HEEL := [Vector3(0.25, 0.66, -0.16), Vector3(0.47, 0.66, -0.16)]   ## car-local: heels on the floor of the passenger's footwell
const LAP := [Vector3(0.27, 0.94, 0.2), Vector3(0.45, 0.94, 0.2)]        ## car-local: the mittens rest on the thighs
const DOOR := Vector3(1.6, 0.0, 0.75)    ## car-local: where they stand to climb in and out, behind the open door's edge (drive_car.get_out, mirrored)
const BENCH := Transform3D(Basis(Vector3.UP, -0.12) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-0.3, 0.72, 1.45))   ## the sign, lying in the bed behind the driver
const THIGH := 0.3            ## hip to knee (Guest.leg_ik)
const SHIN := 0.33
const PAY := Vector2i(3, 6)

## The ride in each resident's own voice (1.0 CONVO steps): a few lines, one reply to pick, and the goodbye in town.
const RIDES := {
	"bram": {"ride": ["(excited) Ha! A car with a heater. The accordion thanks you, and so do I.",
		"I was going to walk to Maplewood. The accordion voted against it.",
		{"ask": [["Play us something?", ["(happy) In a car? The bellows would fill the whole cab.", "*squeezes out three soft notes anyway*"]],
			["Where are you playing tonight?", ["The bakery in Maplewood, if they'll have me. I play for my supper. Same as at yours."]]]},
		"This road has a rhythm, you know. Bump, bump, bend. Three-four time."],
		"bye": "(happy) Here we are! For the petrol. The next waltz is yours."},
	"ilse": {"ride": ["(shy) Thank you. My bag is heavy and the valley is... long.",
		"Somebody in Maplewood has a fever. I can feel it from here.",
		{"ask": [["Is it serious?", ["(content) Probably not. Soup and sleep. It usually is."]],
			["Warm enough?", ["(content) Feet warm, head cool. That is all of medicine, really."]]]},
		"You drive gently. Good. Bumps are bad for the bag. And for me."],
		"bye": "(shy) Here. For your kindness. Doctor's orders: something hot when you get home."},
	"auguste": {"ride": ["(grumpy) Finally. My shoes are Italian. They are not made for snow.",
		"The grocer in Maplewood has butter. Real butter. I must get there before anyone else does.",
		{"ask": [["Cooking tonight?", ["(grumpy) I am on holiday. I am not cooking.", "...I am cooking a little."]],
			["What's wrong with my butter?", ["(grumpy) Nothing. There is simply not enough of it."]]]},
		"Slower on the bends, please. I have eggs in my coat."],
		"bye": "Merci. For the petrol. And buy more butter."},
	"cass": {"ride": ["(grumpy) Hm. The seat is adequate. The heater is... trying.",
		"I have a review to file in Maplewood. Don't ask what about.",
		{"ask": [["Am I in it?", ["(smug) Everyone is in it. Some of you more kindly than others."]],
			["How's the ride?", ["Four stars. I'm docking one for the radio."]]]},
		"*scribbles in a notebook*"],
		"bye": "Here. Payment for the ride. This does not affect your rating. Much."},
	"ike": {"ride": ["(excited) Ha, you saved my boots! I was checking the pass on foot. The pass won.",
		"Juniper's back at the station. She'd have loved the window.",
		{"ask": [["Anything up there?", ["Fresh tracks by the bridge. Moose, I think. A big one. Drive soft."]],
			["Is the road clear?", ["(happy) Clear as I've seen it. Somebody up there likes you."]]]},
		"Wind's shifting north. More snow by morning."],
		"bye": "Here, for the petrol. Don't tell the station I hitched."},
	"nell": {"ride": ["(sleepy) Bless you. There's a baby on the way in Maplewood. Not mine. Theirs.",
		"Mind if I rest my eyes? I'll still talk. I'm good at that.",
		{"ask": [["Will you make it in time?", ["(content) Babies come when they like. They wait for the midwife, mostly."]],
			["Sleep, I'll wake you.", ["(sleepy) You're a dear. Wake me at the bakery."]]]},
		"*yawns* Your car's the right kind of warm. Babies like that kind."],
		"bye": "(sleepy) Already? Here, dear, for your trouble."},
	"grigor": {"ride": ["(grumpy) Don't say it. The plow is in a ditch. A plow. In a ditch.",
		"Forty winters I've plowed this pass. First time I've ridden it.",
		{"ask": [["Need a tow?", ["The garage sends the big truck. It is slower than me. Everything is."]],
			["The road's clear, at least.", ["(proud) Because I cleared it. Before the ditch."]]]},
		"Snow is just rain that wants to stay."],
		"bye": "(grumpy) Here. Coins. And if you see a plow in a ditch, you saw nothing."},
	"elspeth": {"ride": ["(curious) Splendid. Did you see that outcrop by the bend? Folded gneiss. Marvellous.",
		"I'm off to the library in Maplewood. They have maps older than the mountain. Well. Nearly.",
		{"ask": [["What's gneiss?", ["(excited) A rock that has been squeezed for a very long time and is all the better for it."]],
			["Shall I stop at it?", ["No, no. I've licked it already. Professionally."]]]},
		"Hm."],
		"bye": "(happy) Here, for the petrol. Mind the frost heaves on the way back. Geology, you see."},
	"quill": {"ride": ["(excited) A lift! And a fine motor car. Not for sale, I suppose? No? Shame.",
		"I've a sack of candles for the shops in Maplewood. Every town needs more candles.",
		{"ask": [["She's not for sale.", ["Everything's for sale, friend. The price just hasn't been found yet."]],
			["What sort of candles?", ["Beeswax, bayberry, and one shaped like a goose. The goose is a lot of candle."]]]},
		"I once sold a snow shovel to a man in a desert. He was very confused."],
		"bye": "(happy) Here, for your trouble. And if you ever want a goose candle..."},
	"sven": {"ride": ["(excited) Thanks! I'd have skied down, but the snow's no good below the bridge.",
		"Saga's already in town. She'll say she beat me. She did not beat me.",
		{"ask": [["Fancy a race?", ["In a car? Not fair.", "(smug) ...For you."]],
			["Who's faster, really?", ["Me. Saga says her. Saga is wrong about everything."]]]},
		"I could do this road in four minutes. On skis. Downhill both ways."],
		"bye": "(happy) Here, for the ride. Don't tell Saga I needed one."},
}

var road: Node3D
var s := -1.0                 ## where they wait, along the road; < 0: nobody today
var who := {}                 ## their UNIQUES entry
var state := "none"           ## none, idle (not shown yet), wait, board, ride, out, shrug, left, gone
var person: Guest
var sign: Node3D
var car: VehicleBody3D
var convo: Conversations      ## their own, so the inn's guests and the road never share one
var paid := 0
var _t := 0.0                 ## s in the current state
var _w := {"ph": 0.0}         ## Guest.gait's walk phase (the snowman's hops)
var _hold := 0.0              ## s the line on screen has been fully typed
var _talked := false
var _door_tw: Tween


func _init(road_: Node3D) -> void:
	road = road_
	name = "Lift"


func _ready() -> void:
	add_to_group("road_lift")
	convo = Conversations.new()
	add_child(convo)
	var qa := "--qa-lift" in OS.get_cmdline_user_args()
	plan(qa)
	if qa:
		add_child(load("res://tools/qa_lift.gd").new())


## Who waits today, and where (nobody, most days). `force`: always somebody (the QA run).
func plan(force := false) -> void:
	_clear()
	state = "none"
	s = -1.0
	paid = 0
	_talked = false
	var rng := DriveSeed.rng("lift")
	if not force and (rng.randf() >= CHANCE or int(GameState.g.get("liftDay", -1)) == DriveSeed.day()):
		return
	var met: Dictionary = GameState.g.get("met", {})
	var here := QD.UNIQUES.filter(func(u): return RIDES.has(u.key) and Guest.has_body(u.look)).map(func(u): return u.key)
	var pool: Array = here.filter(func(k): return int(met.get(k, 0)) > 0)   # somebody you know, if you know anybody
	if pool.is_empty():
		pool = here
	var key: String = pool[rng.randi() % pool.size()]
	for u in QD.UNIQUES:
		if u.key == key:
			who = u
	var total: float = road.path_s[-1]
	var at := rng.randf_range(0.3, 0.55) * total
	while at < total * 0.8:
		if _spot_ok(at):
			s = at
			state = "idle"
			print_verbose("lift: ", key, " at ", int(s))
			return
		at += 9.0


## Open, level ground at the verge, no rail or fence between it and the road, and no animal crossing close by.
func _spot_ok(at: float) -> bool:
	var g := _at(at, VERGE)
	var sc: RoadScatter = road.scatter
	if not sc.walkable(g.x, g.z) or sc.fenced(g.x, g.z) or sc.fenced(_at(at, VERGE - 1.4).x, _at(at, VERGE - 1.4).z):
		return false
	if absf(g.y - _at(at, 0.0).y) > 0.7 or sc.probe.slope(g.x, g.z) > 0.35:
		return false
	return road.wildlife == null or not road.wildlife.events.any(func(e): return absf(e.s - at) < 45.0)


## World position of road distance `at`, `lat` metres right of the way to town, on the ground (RoadWildlife._at).
func _at(at: float, lat: float) -> Vector3:
	var i := clampi(road.path_s.bsearch(at), 1, road.path.size() - 2)
	var p: Vector3 = road.path[i]
	var g: Vector3 = p + road.tangent(at).cross(Vector3.UP) * lat
	var h: float = road.scatter.probe.height(g.x, g.z)
	g.y = p.y if is_nan(h) or lat == 0.0 else h
	return g


## The ground under `p` as the feet meet it: the colliders first (the plowed banks at the verge stand above the terrain the probe
## knows: on the probe's height they stood knee-deep), the terrain probe where there are none.
func _ground(p: Vector3) -> Vector3:
	var up := Vector3.UP * 4.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + up, p - up, 1, [car.get_rid()] if car else []))
	if hit:
		return Vector3(p.x, hit.position.y, p.z)
	var h: float = road.scatter.probe.height(p.x, p.z)
	return Vector3(p.x, p.y if is_nan(h) else h, p.z)


func _go(st: String) -> void:
	state = st
	_t = 0.0


func _clear() -> void:
	for n in [person, sign]:
		if is_instance_valid(n):
			n.queue_free()
	person = null
	sign = null


# ---------------------------------------------------------------- the car's hooks

static func _of(t: SceneTree) -> RoadLift:
	return t.get_first_node_in_group("road_lift") as RoadLift


## drive_car's prompt while driving: the offer, when stopped beside them.
static func prompt(car_: VehicleBody3D, say: String) -> String:
	var l := _of(car_.get_tree())
	return "E: give %s a lift" % l.who.name if l and l.state == "wait" and l._near(car_) else say


## E in the car while slow: picks them up (or goes on with what they are saying) instead of getting out. True when it did.
static func pick_up(car_: VehicleBody3D) -> bool:
	var l := _of(car_.get_tree())
	if l == null:
		return false
	if l.convo.on:
		l.convo.advance()
		return true
	if l.state == "wait" and l._near(car_):
		l.car = car_
		l._go("board")
		if (GameState.g.route as Dictionary).is_empty():
			DriveMap.route_to("Bakery")   # in the middle of Maplewood
		return true
	return false


func _near(c: VehicleBody3D) -> bool:
	return person != null and c.global_position.distance_to(person.global_position) < NEAR and absf(c.forward_speed()) < EXIT


# ---------------------------------------------------------------- each frame

func _process(dt: float) -> void:
	if state == "none" or state == "gone":
		return
	car = get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	if car == null:
		return
	dt = minf(dt, 0.1)
	_t += dt
	var ds: float = s - road.progress(car.global_position) * road.path_s[-1]   # metres the car still has to go to reach them
	match state:
		"idle":
			if ds < SHOW_AT and ds > 0.0:   # only on the way to town
				_spawn()
				_go("wait")
		"wait":
			_stand(dt, ds < WAVE_AT and ds > -3.0)
			if ds < -10.0 and absf(car.forward_speed()) > EXIT:
				_go("shrug")
		"shrug":
			_stand(dt, false, smoothstep(0.0, 0.4, _t) * (1.0 - smoothstep(1.6, 2.2, _t)))
			if _t > 2.2:
				_go("left")
		"left":
			_stand(dt, false)
			if absf(ds) > SHOW_AT:
				_clear()
				_go("gone")
		"board":
			_board(dt)
		"ride":
			_ride(dt)
		"out":
			_stand(dt, _t < 6.0)
			if _t > 40.0 or car.global_position.distance_to(person.global_position) > 80.0:
				_clear()
				_go("gone")


func _spawn() -> void:
	person = Guest.new()
	var look: Dictionary = who.look.duplicate()
	person.data = {"look": look, "key": who.key, "name": who.name}
	add_child(person)
	person.build()
	person.remove_from_group("guests")   # a body, not a guest: no seat, needs or patience
	person.stand_still()
	person.global_position = _ground(_at(s, VERGE))
	var t: Vector3 = road.tangent(s)
	var face := -t.cross(Vector3.UP) * 0.8 - t * 0.6   # toward the road, turned to the traffic coming from the inn
	person.rotation.y = atan2(face.x, face.z)
	sign = SIGN.instantiate()
	add_child(sign)


## Standing: the sign up in the left mitten, the head following the car, the right arm waving (`wave`) or both thrown out in a
## shrug (`shrug` 0..1).
func _stand(dt: float, wave: bool, shrug := 0.0) -> void:
	var p := person
	var to_car := car.global_position - p.global_position
	var look := clampf(angle_difference(p.rotation.y, atan2(to_car.x, to_car.z)), -1.1, 1.1)
	p.head.rotation.y = lerp_angle(p.head.rotation.y, look, 1.0 - pow(0.02, dt))
	p.head.rotation.z = lerpf(p.head.rotation.z, 0.22 * shrug, 1.0 - pow(0.01, dt))
	var held := Vector3(0.06, 0.96, 0.34).lerp(Vector3(0.42, 1.0, 0.22), shrug)
	var grip := p.to_global(held)
	p.reach_arm(0, grip)
	sign.global_transform = Transform3D(Basis(Vector3.UP, p.rotation.y).rotated(p.global_basis.x.normalized(), -0.12 * shrug), grip)
	if wave:
		p.reach_arm(1, p.to_global(Vector3(-0.3 + 0.11 * sin(_t * 7.0), 1.74, 0.14)))
	elif shrug > 0.0:
		p.reach_arm(1, p.to_global(Vector3(-0.24, 0.82, 0.08).lerp(Vector3(-0.42, 1.0, 0.22), shrug)))
	else:
		p.arms[1].rotation = Vector3(0, 0, -0.07)
		p.elbows[1].rotation = Vector3(-0.15, 0, 0)


## Walking round to the passenger door, then in.
func _board(dt: float) -> void:
	var p := person
	var d := car.to_global(DOOR) - p.global_position
	d.y = 0.0
	if d.length() > 0.2 and _t < 5.0:
		var v := 1.1
		p.global_position = _ground(p.global_position + d.normalized() * minf(v * dt, d.length()))
		p.rotation.y = lerp_angle(p.rotation.y, atan2(d.x, d.z), 1.0 - pow(0.001, dt))
		p.gait(_w, dt, v)
		var grip := p.to_global(Vector3(0.06, 0.96, 0.34))
		p.reach_arm(0, grip)
		sign.global_transform = Transform3D(Basis(Vector3.UP, p.rotation.y), grip)
		return
	_seat()


## Into the passenger seat: car_cockpit._seat_driver's pose, mirrored (hips in the cushion, the torso leaning back and drawn
## smaller, the legs bent down to the floor by two-bone IK), the mittens in the lap and the sign on the back seat.
func _seat() -> void:
	_swing_door()
	remove_child(person)
	car.add_child(person)
	person.stand_still()
	person.scale = Vector3.ONE   # everyone fits the seat the same: the costume scale would put a tall head through the roof
	person.transform = Transform3D(Basis(Vector3.UP, PI), HIP - Vector3(0, 0.64, 0))   # the model faces +Z, the car -Z
	var hip := Vector3(0, 0.64, 0)
	person.torso.transform = Transform3D(Basis(Vector3.RIGHT, CarCockpit.RECLINE).scaled(Vector3.ONE * CarCockpit.TORSO_K), hip) * Transform3D(Basis(), -hip)
	for i in 2:   # person-local: +Z forward (the person is turned PI), so car-local z flips
		var t: Vector3 = HEEL[i] - HIP
		var fwd := -t.z
		var dl := clampf(Vector2(fwd, t.y).length(), 0.05, THIGH + SHIN - 0.001)
		var phi := atan2(fwd, -t.y)   # from straight down, forward positive
		var al := acos(clampf((THIGH * THIGH + dl * dl - SHIN * SHIN) / (2.0 * THIGH * dl), -1, 1))
		var be := acos(clampf((THIGH * THIGH + SHIN * SHIN - dl * dl) / (2.0 * THIGH * SHIN), -1, 1))
		person.legs[i].rotation = Vector3(-(phi + al), 0, 0.06 * (1 if i == 0 else -1))
		person.knees[i].rotation = Vector3(PI - be, 0, 0)
	for i in 2:
		person.reach_arm(i, car.to_global(LAP[i]))
	for m in person.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # it moves with the car (car_cockpit does the same)
	remove_child(sign)
	car.add_child(sign)
	sign.transform = BENCH
	_go("ride")


func _ride(dt: float) -> void:
	var talking: bool = convo.on and convo.cur != null and convo.opts == null
	var look := 0.0
	if talking:
		look = 0.55 if convo.cur.who == "them" else 0.35   # toward the driver (the person's +X is the car's -X)
	else:
		look = 0.12 * sin(_t * 0.3)   # out of the windscreen, now and then at the view
	person.head.rotation.y = lerp_angle(person.head.rotation.y, look, 1.0 - pow(0.05, dt))
	if convo.on:
		_auto(dt)
	elif not _talked and _t > 1.6:   # once the door is shut and the car is off
		_talked = true
		convo.start_voice(who.name, who.role, RIDES[who.key].ride)
	elif _talked and road.progress(car.global_position) > 0.985 and absf(car.forward_speed()) < EXIT:   # stopped by the town
		convo.start_voice(who.name, who.role, [{"do": _pay}, RIDES[who.key].bye], _get_out)


## The lines go on by themselves (the keeper has both hands on the wheel); a reply waits to be picked, but not for ever.
func _auto(dt: float) -> void:
	_hold += dt
	if convo.opts != null:
		if _hold > 15.0:
			_hold = 0.0
			convo.choose(convo.sel)
	elif convo.cur == null or convo.shown < convo.cur.text.length():
		_hold = 0.0
	elif _hold > 1.4 + convo.cur.text.length() * 0.03:
		_hold = 0.0
		convo.advance()


func _pay():
	paid = randi_range(PAY.x, PAY.y)
	GameState.g.coins += paid
	GameState.g["liftDay"] = DriveSeed.day()
	get_tree().call_group("hud", "note", "+%d coins: a lift for %s." % [paid, who.name])
	Quests.event("lift", {"key": who.key})
	GameState.save_game()
	return []


func _get_out() -> void:
	_swing_door()
	car.remove_child(person)
	add_child(person)
	person.scale = Vector3.ONE * float(who.look.get("scale", 1.0))
	person.stand_still()
	person.global_position = _ground(car.to_global(DOOR))
	var to_car := car.global_position - person.global_position
	person.rotation.y = atan2(to_car.x, to_car.z)
	car.remove_child(sign)
	add_child(sign)
	_go("out")


## The passenger door (build_car.py DoorR) swings out and shuts again behind them.
func _swing_door() -> void:
	var door := car.find_child("DoorR", true, false) as Node3D
	if door == null:
		return
	if car.has_method("_sound"):
		car._sound("door_open", -6.0)
	if _door_tw:
		_door_tw.kill()
	_door_tw = create_tween()
	_door_tw.tween_property(door, "rotation:y", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_door_tw.tween_interval(0.9)
	_door_tw.tween_property(door, "rotation:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_door_tw.tween_callback(func(): if car and car.has_method("_sound"): car._sound("door_close", -4.0))
