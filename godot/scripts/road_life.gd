class_name RoadLife
extends RoadPeople
## Life along the drive (Kevin 2026-12-13: "fill the drive up with life"), at the spots build_road.py leaves for build_roadside.py's
## life props. Every spot has its people at work, near or far, each in a little loop of their own:
##   vicefish   a fisher on an upturned bucket by the hole, jigging the rod, now and then pulling up a fish (the lake, below the lookout)
##   vrink      two or three skaters round the swept rink, one of them a kid
##   vfirepit   two villagers at the village's fire ring, warming their hands, stamping their feet
##   vfishstall the fishmonger behind the village's stall, a customer choosing; vnetrack: a villager mending the nets (build_village.py's props)
##   chop       a woodcutter by the fourth cabin: lift, swing, the round splits with a chop and a spray of chips, set the next one
##   mailboxes  the mail carrier going box to box, a letter into each, the bag on her hip
##   cocoa      the cocoa seller stirring the pot (steam), a mug now and then (the lookout's pull-out and the pass's second pull-out)
##   feeder     bullfinches pecking on the feeders; they flit off when you come close and come back later
##   brokencar  a wagon broken down on the pass's first pull-out, hazards blinking, its driver waving you down
## Stop the car near the woodcutter, the carrier, a seller or the stranded driver and they turn, wave and say a line (once a drive),
## like road_people.gd's skiers. Built from RoadPeople (its person, pose and say helpers); nothing here has colliders.
## The snowplow is road_traffic.gd's. mountain_road.gd adds this (`RoadLife.add_to`); world.gd runs `check` at the end of --road --check.

const SIDE := preload("res://assets/models/roadside.glb")
const NEAR := 170.0          ## spawn a spot's people when the car (or the keeper) is this close
const FAR := 200.0           ## put them away past this
const TALK := 13.0           ## the car stopped this close: the talkers turn and say their line
const BIRD_SCARE := 9.0      ## birds flit off when the car passes this close (or you walk up to 3.5 m)
const RINK_A := 4.9          ## the skaters' loop, half its length and half its width (inside Road_rink's 6 x 4 m polish)
const RINK_B := 2.9
const SAY := {
	"chop": ["Morning! This pile won't split itself.", "Three cords for the winter. Two to go!", "Mind the chips, they fly further than you'd think."],
	"mail": ["Letters for the hill folk. And a seed catalogue, every single week.", "Snow, sleet or a broken sled, the post gets through.",
		"Nothing for you today. The inn's post comes by sled, doesn't it?"],
	"cocoa": ["Cocoa's hot! First cup's on the house for anyone driving the hill.", "Marshmallows are extra. Just kidding, take two.",
		"Busy day? Warm your hands before you go on."],
	"fish": ["Fresh this morning, straight up through the ice. Perch, trout, take your pick.", "Hear the falls? You stop noticing after thirty years. Then one night it's all you hear.",
		"Walk the bridge under the water before you go. You'll come out damp and happy."],
	"stuck": ["Battery's flat as a pancake. My cousin's bringing cables up from town. Thanks for stopping!",
		"Ran her too long with the heater on, admiring the view. Help's on the way, don't worry!",
		"Stuck till the tow comes, but what a place to be stuck. Safe driving!"],
}
const ROLES := {"fish": "Selling fish", "chop": "Splitting wood", "mail": "The mail carrier", "cocoa": "Selling cocoa", "stuck": "Broken down"}

var spots: Array = []        ## {kind, xf, on, node(s), rigs, said, t, ...}
var _side_src: Node3D
var _empties := {}           ## prop kind -> {empty name -> its transform in the prop}
var pin = null              ## --life-shots: stand in for the car here (zone space), so the spot being shot stays spawned


static func add_to(road_: Node3D) -> void:
	var p = RoadLife.new()
	p.name = "Life"
	road_.add_child(p)
	p.setup(road_)


func setup(road_: Node3D) -> void:
	road = road_
	_side_src = SIDE.instantiate()
	var rng = DriveSeed.rng("life")
	var at: Dictionary = road.props_at
	for kind in ["vicefish", "vrink", "vfirepit", "vfishstall", "vnetrack", "chop", "mailboxes", "cocoa", "feeder", "brokencar"]:
		for xf: Transform3D in at.get(kind, []):
			var s = {"kind": kind, "xf": xf, "on": false, "rigs": [], "nodes": [], "said": false, "t": rng.randf() * 10.0,
				"seed": rng.randi(), "looks": []}
			var n = 3 if kind == "vrink" else (2 if kind in ["vfirepit", "vfishstall"] else 1)
			for k in n:
				s.looks.append(_outfit(rng, kind == "vrink" and k == 2))
			s["name"] = NAMES[rng.randi() % NAMES.size()]
			if SAY.has(_talker(kind)):
				var lines: Array = SAY[_talker(kind)]
				s["line"] = lines[rng.randi() % lines.size()]
			spots.append(s)
	print_verbose("life: ", spots.map(func(s): return s.kind))
	if "--life-shots" in OS.get_cmdline_user_args():
		_shots.call_deferred(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--life-shots") + 1])


func _talker(kind: String) -> String:
	return {"vfishstall": "fish", "chop": "chop", "mailboxes": "mail", "cocoa": "cocoa", "brokencar": "stuck"}.get(kind, "")


## Where an empty sits in a prop (build_roadside.py's SeatFish, ChopAt, Box0 ...), in zone space for the spot.
func _mark(s: Dictionary, prop: String, empty: String) -> Transform3D:
	if not _empties.has(prop):
		var e = {}
		var root: Node3D = _side_src.get_node(prop)
		for c in root.get_children():
			e[String(c.name)] = (c as Node3D).transform
		_empties[prop] = e
	return s.xf * (_empties[prop].get(empty, Transform3D.IDENTITY) as Transform3D)


func _prop(name_: String) -> Node3D:
	var n: Node3D = Hands.clone_item("Prop_bullfinch") if name_ == "Road_bird" else _side_src.get_node(name_).duplicate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if name_ in ["Road_bird", "Road_letters", "Road_mug"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(n)
	return n


func _exit_tree() -> void:
	if _side_src:
		_side_src.free()
		_side_src = null


# ------------------------------------------------------------------------------------------------------------- spawning

func _process(dt: float) -> void:
	var cam = get_tree().get_first_node_in_group("chase_cam") as Node3D
	if cam == null or road == null or not Guest.warmed:
		return
	var car = get_tree().get_first_node_in_group("player_car") as Node3D
	var keeper = get_tree().get_first_node_in_group("player") as Node3D
	var at: Vector3 = car.global_position if car and car.driving else (keeper.global_position if keeper else cam.global_position)
	if pin != null:
		at = global_transform * (pin as Vector3)
	var stopped: bool = car != null and car.driving and absf(car.forward_speed()) < car.EXIT_SPEED
	var fast: bool = car != null and car.driving and absf(car.forward_speed()) > 3.0
	life_tick(minf(dt, 0.1), at, stopped, fast)


func life_tick(dt: float, at: Vector3, stopped: bool, fast: bool) -> void:
	_car_pos = at
	for s in spots:
		var d = _flat(global_transform * s.xf.origin - at)
		if not s.on and d < NEAR:
			_spawn_spot(s)
		elif s.on and d > FAR:
			_despawn_spot(s)
		if not s.on:
			continue
		s.t += dt
		var talk: bool = s.has("line") and stopped and d < TALK
		if talk and not s.said:
			s.said = true
			_say(s.name, ROLES[_talker(s.kind)], s.line)
		s["talk"] = talk
		call("_tick_" + s.kind.trim_prefix("v"), s, dt, d, fast)


func _spawn_spot(s: Dictionary) -> void:
	s.on = true
	match s.kind:
		"vicefish":
			var r = _person(s.looks[0], false)
			r["rod"] = _prop("Road_rod")
			s.rigs.append(r)
		"vrink":
			for k in 3:
				s.rigs.append(_person(s.looks[k], k == 2))
		"vfirepit", "vfishstall":
			for k in 2:
				s.rigs.append(_person(s.looks[k], false))
		"vnetrack":
			s.rigs.append(_person(s.looks[0], false))
		"chop":
			var r = _person(s.looks[0], false)
			r["axe"] = _prop("Road_axe")
			s.rigs.append(r)
			var round_: Node3D = _prop("Road_round")
			round_.transform = _mark(s, "Road_chop", "ChopRound")
			s.nodes.append(round_)
			s["round"] = round_
			s["chips"] = _chips(round_.position)
			s.nodes.append(s.chips)
		"mailboxes":
			var r = _person(s.looks[0], false)
			r["letters"] = _prop("Road_letters")
			r["bag"] = _prop("Road_mailbag")
			s.rigs.append(r)
		"cocoa":
			var r = _person(s.looks[0], false)
			r["mug"] = _prop("Road_mug")
			s.rigs.append(r)
			var steam = ChimneySmoke.make_puffs(2.2, 4.0, 0.35, 0.22, 0.45)
			steam.name = "Steam"
			add_child(steam)
			steam.position = _mark(s, "Road_cocoa", "SteamPot").origin
			s.nodes.append(steam)
		"feeder":
			var birds: Array = []
			for k in 3:
				var b = _prop("Road_bird")
				b.scale = Vector3.ONE * 1.15
				birds.append({"node": b, "k": k, "ph": randf() * 5.0, "yaw": randf() * TAU, "away": 0.0, "out": Vector3.ZERO})
				s.nodes.append(b)
			s["birds"] = birds
		"brokencar":
			_spawn_wagon(s)
			s.rigs.append(_person(s.looks[0], false))
	call("_tick_" + s.kind.trim_prefix("v"), s, 0.0, 999.0, false)


func _despawn_spot(s: Dictionary) -> void:
	s.on = false
	for r: Dictionary in s.rigs:
		for k in ["root", "rod", "axe", "letters", "bag", "mug"]:
			if r.has(k):
				(r[k] as Node).queue_free()
	for n: Node in s.nodes:
		n.queue_free()
	s.rigs = []
	s.nodes = []


## A little burst of wood chips at the block, emitted on every split.
func _chips(at: Vector3) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var m = BoxMesh.new()
	m.size = Vector3(0.06, 0.015, 0.035)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("C9A777")
	m.material = mat
	p.mesh = m
	p.position = at + Vector3(0, 0.15, 0)
	add_child(p)
	return p


# ------------------------------------------------------------------------------------------------------------- shared posing

## Lift or drop the person so their lowest sole rests on the flat plane at `y` (the ice, a cleared yard: no terrain probe there).
func _plant(r: Dictionary, y: float) -> void:
	var low = INF
	for w: Vector3 in _soles(r):
		low = minf(low, w.y)
	if low < INF:
		(r.root as Node3D).global_position.y += y - low


## Put a held thing in hand `i`, its long way (+Y) along `up`, its front (+Z) turned toward `front`.
func _hold(item: Node3D, r: Dictionary, i: int, up: Vector3, front: Vector3) -> void:
	var y = up.normalized()
	var x = y.cross(front).normalized()
	if x.length() < 0.1:
		x = y.cross(Vector3.FORWARD).normalized()
	item.global_transform = Transform3D(Basis(x, y, x.cross(y)), _hand(r, i))


## The way the forearm `i` points out of the fist (elbow to hand).
func _fore(r: Dictionary, i: int) -> Vector3:
	return -((r.elbows[i] as Node3D).global_basis.y).normalized()


func _face(r: Dictionary, at: Vector3, fwd: Vector3) -> void:
	var root: Node3D = r.root
	root.global_position = global_transform * at
	root.global_rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)


func _turn_to_car(r: Dictionary, s: Dictionary, dt: float) -> void:   ## while talking, turn the head-on yaw to the car
	if not s.get("talk", false):
		return
	var root: Node3D = r.root
	var to = _car_pos - root.global_position
	root.global_rotation.y = lerp_angle(root.global_rotation.y, atan2(to.x, to.z), 1.0 - pow(0.02, maxf(dt, 0.016)))


# ------------------------------------------------------------------------------------------------------------- the spots

## Sat on the bucket over the hole, the rod in the right fist dipping in little jigs; every 25 s or so a strike: the rod lifts and a fish
## comes up (the catch is put away again, it's catch and release in this weather).
func _tick_icefish(s: Dictionary, _dt: float, _d: float, _fast: bool) -> void:
	var r: Dictionary = s.rigs[0]
	var seat = _mark(s, "Road_icefish", "SeatFish")
	var root: Node3D = r.root
	root.global_transform = global_transform * Transform3D(seat.basis, seat.origin)
	_pose(r, [-1.45, -1.4], [1.5, 1.45], [-0.35, -0.95], [-0.75, -0.7])
	var hip: float = (r.legs[0] as Node3D).global_position.y - root.global_position.y
	root.global_position.y = (global_transform * seat.origin).y - hip + 0.04
	var cyc = fmod(s.t, 25.0)
	var jig = 0.1 * maxf(0.0, sin(s.t * 3.1)) * float(cyc < 20.0)
	var lift = smoothstep(20.0, 21.0, cyc) * (1.0 - smoothstep(23.5, 24.5, cyc))
	(r.arms[1] as Node3D).rotation.x += -jig - 0.9 * lift
	(r.elbows[1] as Node3D).rotation.x += -0.4 * lift
	var hole: Vector3 = global_transform * (s.xf * Vector3(0, 0, 0.95))
	var hand = _hand(r, 1)
	_hold(r.rod, r, 1, (hole - hand).normalized().lerp(Vector3.UP, 0.25 + 0.5 * lift), root.global_basis.z)


## Round the rink: an ellipse, each skater at their own speed, the push-and-glide sway, arms swinging slow, leaning into the curve.
func _tick_rink(s: Dictionary, _dt: float, _d: float, _fast: bool) -> void:
	var mid = _mark(s, "Road_rink", "RinkMid")
	var ax: Vector3 = mid.basis.x.normalized()
	var az: Vector3 = mid.basis.z.normalized()
	for k in s.rigs.size():
		var r: Dictionary = s.rigs[k]
		var sp = 1.6 + 0.35 * k   # m/s
		var th = s.t * sp / 4.0 + k * 2.1
		var a = RINK_A * (1.0 - 0.18 * k)
		var b = RINK_B * (1.0 - 0.18 * k)
		var p = mid.origin + ax * (a * cos(th)) + az * (b * sin(th))
		var tang = (ax * (-a * sin(th)) + az * (b * cos(th))).normalized()
		_face(r, p, tang)
		var ph = s.t * sp / 1.6 * TAU + k
		var sw = sin(ph)
		_pose(r, [0.2 * sw, -0.2 * sw], [0.35 + 0.15 * maxf(0.0, sw), 0.35 + 0.15 * maxf(0.0, -sw)], [-0.5 * sw - 0.15, 0.5 * sw - 0.15], [-0.3, -0.3])
		for i in 2:   # the push: each leg in turn sweeps out to its side
			(r.legs[i] as Node3D).rotation.z = (0.28 if i == 0 else -0.28) * maxf(0.0, sw if i == 0 else -sw)
		var root: Node3D = r.root
		root.global_rotation = Vector3(0.12, root.global_rotation.y, -0.1)   # leaning forward and into the curve
		_plant(r, (global_transform * mid.origin).y - 0.005)


## Two at the fire ring, facing the fire, hands held out to it, rubbing them now and then, stamping a foot.
func _tick_firepit(s: Dictionary, _dt: float, _d: float, _fast: bool) -> void:
	for k in s.rigs.size():
		var r: Dictionary = s.rigs[k]
		var a = 0.9 + k * 2.4
		var off = s.xf.basis * Vector3(sin(a), 0, cos(a)) * 1.25
		_face(r, s.xf.origin + off, -off)
		var t: float = s.t + k * 3.7
		var rub = maxf(0.0, sin(t * 0.6)) > 0.7
		var stamp = 0.35 * maxf(0.0, sin(t * 2.2)) * float(fmod(t, 9.0) < 1.5)
		_pose(r, [-stamp, 0.0], [stamp * 1.6, 0.0], [-1.05, -1.05], [-0.35 - (0.25 * sin(t * 9.0) if rub else 0.0), -0.35 + (0.25 * sin(t * 9.0) if rub else 0.0)])
		for i in 2:   # hands in toward the middle, palms to the fire
			(r.arms[i] as Node3D).rotation.z = 0.25 if i == 0 else -0.25
		_plant(r, (global_transform * s.xf.origin).y + 0.03)


## The village's fish stall: the fishmonger behind the counter, setting the fish straight, and a customer before it who points one out now and then.
func _tick_fishstall(s: Dictionary, _dt: float, _d: float, _fast: bool) -> void:
	for k in 2:
		var r: Dictionary = s.rigs[k]
		var z: Vector3 = s.xf.basis.z.normalized()
		_face(r, s.xf.origin + (-z * 0.42 if k == 0 else z * 1.45 + s.xf.basis.x * 0.35), z if k == 0 else -z)
		var t: float = s.t + k * 2.3
		var busy := smoothstep(0.55, 0.8, sin(t * 0.7))   # the one sets the fish out, the other points
		var sway := 0.05 * sin(t * 1.3)
		if k == 0:
			_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.7 - 0.35 * busy + sway, -0.7 - 0.35 * busy - sway], [-0.45, -0.45])
		else:
			_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.15 + sway, lerpf(-0.15, -1.15, busy)], [-0.25, lerpf(-0.25, -0.1, busy)])
		_plant(r, (global_transform * s.xf.origin).y + 0.05)


## At the net rack: a villager working along the net, both hands in it, a step along every few seconds.
func _tick_netrack(s: Dictionary, _dt: float, _d: float, _fast: bool) -> void:
	var r: Dictionary = s.rigs[0]
	var z: Vector3 = s.xf.basis.z.normalized()
	var u := fmod(s.t, 24.0) / 4.0
	var stop := absf(floorf(u) - 3.0) + smoothstep(0.8, 1.0, fmod(u, 1.0)) * (1.0 if u >= 3.0 else -1.0)   # 3, 2, 1, 0, 1, 2 and back to 3
	var walk := sin(s.t * 8.0) * 0.3 * float(fmod(u, 1.0) > 0.8)
	_face(r, s.xf.origin - z * 0.62 + s.xf.basis.x.normalized() * (stop - 1.5) * 0.75, z)
	_pose(r, [walk, -walk], [absf(walk), absf(walk)], [-1.25 + 0.12 * sin(s.t * 3.1), -1.15 + 0.12 * sin(s.t * 3.1 + 1.5)], [-0.4, -0.5])
	_plant(r, (global_transform * s.xf.origin).y + 0.05)


## The woodcutter: set the round, step back, lift the axe high, swing; the round splits with a chop and the chips fly. Every few
## rounds a breather, leaning on the axe. Stopping by: they lean on the axe, turn and say their line.
const CHOP := 3.0
func _tick_chop(s: Dictionary, dt: float, _d: float, _fast: bool) -> void:
	var r: Dictionary = s.rigs[0]
	var at = _mark(s, "Road_chop", "ChopAt")
	_face(r, at.origin, at.basis.z)
	var cyc = fmod(s.t, CHOP * 4.0 + 4.0)   # four rounds, then a breather
	var rest: bool = cyc > CHOP * 4.0 or s.get("talk", false)
	var c = fmod(cyc, CHOP) / CHOP
	var up = 0.0
	if not rest:
		up = smoothstep(0.1, 0.55, c) * (1.0 - smoothstep(0.62, 0.7, c))   # a slow lift, a fast swing
	var bend = smoothstep(0.62, 0.7, c) * (1.0 - smoothstep(0.85, 1.0, c)) * float(not rest)
	_pose(r, [-0.2 * bend, -0.2 * bend], [0.3 * bend, 0.3 * bend], [lerpf(-0.85, -3.0, up), lerpf(-0.85, -3.0, up)], [lerpf(-0.3, -0.5, up), lerpf(-0.3, -0.5, up)])
	if rest:
		_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.45, -0.55], [-0.5, -0.4])
	for i in 2:
		(r.arms[i] as Node3D).rotation.z = 0.18 if i == 0 else -0.18
	var root: Node3D = r.root
	root.global_rotation.x = 0.35 * bend
	_turn_to_car(r, s, dt)
	_plant(r, (global_transform * at.origin).y + 0.03)
	var fwd: Vector3 = root.global_basis.z
	if rest:
		_hold(r.axe, r, 1, Vector3.UP * -1.0 + fwd * 0.2, fwd)   # head down on the snow, leaning on the handle
	else:
		var along := _fore(r, 1).slerp((Vector3.UP - fwd * 0.35).normalized(), up)
		var grip := ((_hand(r, 0) + _hand(r, 1)) / 2.0).lerp(root.to_global(Vector3(0, 1.5, 0.4)), up)   # both hands on the handle, raised before the brow: the head is too big to reach over
		(root as Guest).reach_arm(1, grip + along * 0.07)
		(root as Guest).reach_arm(0, grip - along * 0.07)
		_hold(r.axe, r, 1, along, fwd)
	var round_: Node3D = s.round
	var hit: bool = not rest and c > 0.68 and not s.get("hit", false)
	if hit:
		s["hit"] = true
		round_.visible = false
		(s.chips as CPUParticles3D).restart()
		Sfx.play("chop", global_transform * round_.position, 0.9, randf_range(0.9, 1.1), "SFX", 10.0)
	if c < 0.3 and s.get("hit", false):   # the next round set on the block
		s["hit"] = false
		round_.visible = true


## The mail carrier goes along the four boxes: steps to one, opens it, a letter in, flag down, the next. Bag on her hip.
func _tick_mailboxes(s: Dictionary, dt: float, _d: float, _fast: bool) -> void:
	var r: Dictionary = s.rigs[0]
	var cyc = fmod(s.t, 16.0)
	var k = int(cyc / 4.0)
	var c = fmod(cyc, 4.0)
	var box = _mark(s, "Road_mailboxes", "Box%d" % k)
	var prev = _mark(s, "Road_mailboxes", "Box%d" % ((k + 3) % 4))
	var at = _mark(s, "Road_mailboxes", "MailAt")
	var face: Vector3 = -at.basis.z   # toward the boxes
	var stand = box.origin + at.basis.z * 0.6
	var from = prev.origin + at.basis.z * 0.6
	var root: Node3D = r.root
	var secs := clampf(from.distance_to(stand) / 0.8, 1.0, 2.4)   # the first box is a walk back from the last
	var p = from.lerp(stand, smoothstep(0.0, secs, c))
	p.y = at.origin.y + 0.02
	var went: Vector3 = global_transform * p - root.global_position
	var sp := _flat(went) / dt if dt > 0.0 else 0.0
	if sp > 3.0:
		sp = 0.0   # put here, not walked
	var to: Vector3 = _car_pos - root.global_position if s.get("talk", false) else went if sp > 0.15 and c < secs * 0.75 else global_transform.basis * face
	var yaw := atan2(to.x, to.z)
	root.global_position = global_transform * p
	root.global_rotation = Vector3(0, lerp_angle(root.global_rotation.y, yaw, 1.0 - exp(-dt * 6.0)) if dt > 0.0 else yaw, 0)
	var was := _arm_pose(r)
	r.gaiter.walk(dt, sp)
	var reach = smoothstep(secs + 0.1, secs + 0.6, c) * (1.0 - smoothstep(3.3, 3.8, c))
	r.arms[0].rotation = Vector3(-0.7, 0.0, 0.07)
	r.elbows[0].rotation = Vector3(-0.9, 0.0, 0.0)
	r.arms[1].rotation = r.arms[1].rotation.lerp(Vector3(-1.35, 0.0, -r.hang), reach)
	if s.get("talk", false):
		_wave(r, 1, s.t)
	_ease_arms(r, was, dt)
	r.gaiter.plant()
	_hold(r.letters, r, 0 if reach < 0.5 else 1, Vector3.UP, root.global_basis.z)
	(r.bag as Node3D).global_transform = Transform3D(root.global_basis, root.global_transform * Vector3(0.24, 0.62, -0.02))


## The cocoa seller behind the counter: stirring the pot in slow rounds, then lifting a mug as if pouring one, then stirring again.
func _tick_cocoa(s: Dictionary, dt: float, _d: float, _fast: bool) -> void:
	var r: Dictionary = s.rigs[0]
	var at = _mark(s, "Road_cocoa", "VendorAt")
	_face(r, at.origin, at.basis.z)
	var t: float = s.t
	var pour = smoothstep(0.0, 0.5, fmod(t, 14.0) - 9.0) * (1.0 - smoothstep(0.0, 0.5, fmod(t, 14.0) - 12.5))
	_pose(r, [0.0, 0.0], [0.0, 0.0], [lerpf(-0.6, -1.15, pour), -1.0 + 0.12 * sin(t * 2.4)], [lerpf(-0.4, -0.6, pour), -0.75 + 0.15 * cos(t * 2.4)])
	(r.arms[1] as Node3D).rotation.z = -0.25 + 0.12 * sin(t * 2.4)
	_turn_to_car(r, s, dt)
	if s.get("talk", false):
		_wave(r, 1, t)
	_plant(r, (global_transform * at.origin).y + 0.02)
	var root: Node3D = r.root
	_hold(r.mug, r, 0, Vector3.UP, root.global_basis.z)
	(r.mug as Node3D).visible = pour > 0.1


## Bullfinches on the feeder: peck, look about, shuffle round. Too close (a car going by, someone walking up) and they flit away up
## and off; they come back one by one after a while.
func _tick_feeder(s: Dictionary, dt: float, d: float, fast: bool) -> void:
	var scare = (fast and d < BIRD_SCARE) or d < 3.5
	for b: Dictionary in s.birds:
		var n: Node3D = b.node
		var perch = _mark(s, "Road_feeder", "Perch%d" % b.k)
		if scare and b.away <= 0.0:
			b.away = randf_range(14.0, 26.0)
			b.out = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 6.0 + Vector3.UP * 4.0
			b["t0"] = 0.0
		if b.away > 0.0:
			b.away -= dt
			b["t0"] = b.get("t0", 0.0) + dt
			var f = smoothstep(0.0, 1.2, b.t0)
			n.visible = f < 0.98
			n.position = perch.origin + (b.out as Vector3) * f + Vector3.UP * sin(b.t0 * 40.0) * 0.03
			if b.away <= 0.0:
				n.visible = true
			continue
		b.ph += dt
		var peck = maxf(0.0, sin(b.ph * 5.0)) * float(fmod(b.ph, 3.0) < 1.6)
		if fmod(b.ph, 3.0) < dt:   # a shuffle round now and then
			b.yaw += randf_range(-1.2, 1.2)
		n.position = perch.origin + Vector3(0, absf(sin(b.ph * 16.0)) * 0.01 * float(fmod(b.ph, 3.0) > 2.8), 0)
		n.rotation = Vector3(peck * 0.7, b.yaw, 0)
		n.visible = true


## The stranded wagon: hazards blinking; its driver stands by the front waving both arms as a car comes up the pass, then one arm and
## their line once you stop.
func _spawn_wagon(s: Dictionary) -> void:
	var w: Node3D = RoadTraffic.CAR.instantiate()
	w.set_script(null)
	w.name = "Stranded"
	add_child(w)
	w.transform = s.xf
	var paint = StandardMaterial3D.new()
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var m = (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
			if m and m.resource_name == "CarPaint":
				if paint.resource_name == "":
					paint = m.duplicate()
					paint.albedo_color = Color("5B6E7A")
				(mi as MeshInstance3D).set_surface_override_material(i, paint)
	for l in ["HeadlightL", "HeadlightR"]:
		(w.get_node(l) as Light3D).visible = false
	var box = _aabb(w)
	var lights: Array = []
	for corner in [Vector3(box.position.x + 0.1, box.position.y + 0.75, box.end.z - 0.05), Vector3(box.end.x - 0.1, box.position.y + 0.75, box.end.z - 0.05),
			Vector3(box.position.x + 0.1, box.position.y + 0.7, box.position.z + 0.05), Vector3(box.end.x - 0.1, box.position.y + 0.7, box.position.z + 0.05)]:
		var l = OmniLight3D.new()
		l.light_color = Color("FFA030")
		l.omni_range = 3.5
		l.position = corner
		w.add_child(l)
		lights.append(l)
	s.nodes.append(w)
	s["wagon"] = w
	s["box"] = box
	s["hazards"] = lights
	var tri = _prop("Road_triangle")
	tri.transform = s.xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, box.end.z + 6.0))
	s.nodes.append(tri)


func _aabb(n: Node3D) -> AABB:   ## the node's meshes' box in its own space
	var box = AABB()
	var first = true
	var inv = n.global_transform.affine_inverse()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _tick_brokencar(s: Dictionary, dt: float, d: float, _fast: bool) -> void:
	var on = fmod(s.t, 1.0) < 0.5
	for l: OmniLight3D in s.hazards:
		l.light_energy = 2.2 if on else 0.0
	var r: Dictionary = s.rigs[0]
	var box: AABB = s.box
	var at: Transform3D = s.xf * Transform3D(Basis.IDENTITY, Vector3(box.position.x - 0.9, 0, box.position.z + 0.6))
	var to = _car_pos - global_transform * at.origin
	to.y = 0.0
	var root: Node3D = r.root
	root.global_position = global_transform * at.origin
	var want = atan2(to.x, to.z) if d < 90.0 else atan2(at.basis.x.x, at.basis.x.z)
	root.global_rotation.y = lerp_angle(root.global_rotation.y, want, 1.0 - pow(0.05, maxf(dt, 0.016))) if dt > 0.0 else want
	_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.2, -0.2], [-0.3, -0.3])
	if s.get("talk", false):
		_wave(r, 1, s.t)
	elif d < 90.0:   # flagging you down
		_wave(r, 0, s.t)
		_wave(r, 1, s.t + 0.3)
	else:   # hands in pockets, stamping against the cold
		_pose(r, [0.25 * maxf(0.0, sin(s.t * 2.0)), 0.0], [0.4 * maxf(0.0, sin(s.t * 2.0)), 0.0], [0.1, 0.1], [-1.3, -1.3])
	_plant(r, (global_transform * s.xf.origin).y + 0.02)


# ------------------------------------------------------------------------------------------------------------- --check and shots

## Every spot's people built and run for 30 s: nobody floats or sinks, the held things stay in their hands, the woodcutter splits
## rounds, the carrier reaches every box, the birds flit off from a passing car, and stopping by the woodcutter gets his line.
func check() -> String:
	if _checked == null:
		_checked = _check_life()
		if _checked == "":
			print("life ok: %s, line '%s'" % [spots.map(func(s): return s.kind), said_line])
	return _checked


func _held(r: Dictionary, item: String, i: int) -> float:
	return (r[item] as Node3D).global_position.distance_to(_hand(r, i))


func _check_life() -> String:
	for want in ["vicefish", "vrink", "vfirepit", "vfishstall", "vnetrack", "chop", "mailboxes", "cocoa", "feeder", "brokencar"]:
		if not spots.any(func(s): return s.kind == want):
			return "life: no %s spot on the road (build_road.py)" % want
	for s in spots:
		if not s.on:
			_spawn_spot(s)
	var far = Vector3(0, -1000, 0)
	var chop: Dictionary = spots.filter(func(s): return s.kind == "chop")[0]
	var splits = 0
	var boxes = {}
	for step in 300:   # 30 s
		for s in spots:
			s.t += 0.1
			call("_tick_" + s.kind.trim_prefix("v"), s, 0.1, 999.0, false)
			for r: Dictionary in s.rigs:
				var low = INF
				for w: Vector3 in _soles(r):
					low = minf(low, w.y)
				var base: float = (global_transform * s.xf.origin).y
				if s.kind != "vicefish" and absf(low - base) > 0.12:
					return "life: the %s's boots are %.2f m off its ground" % [s.kind, low - base]
				for item in ["rod", "axe", "letters"]:
					if r.has(item) and minf(_held(r, item, 1), _held(r, item, 0) if item == "letters" else INF) > 0.75:   # the letters pass from one hand to the other
						return "life: the %s's %s left their hand" % [s.kind, item]
				if r.has("bag") and (r.bag as Node3D).global_position.distance_to((r.root as Node3D).global_position) > 1.2:
					return "life: the mail bag left the carrier"
			if s.kind == "mailboxes":
				boxes[int(fmod(s.t, 16.0) / 4.0)] = true
		if chop.get("hit", false) and not chop.get("_counted", false):
			splits += 1
		chop["_counted"] = chop.get("hit", false)
	if splits < 3:
		return "life: the woodcutter split only %d rounds in 30 s" % splits
	if boxes.size() < 4:
		return "life: the carrier reached only %d of the 4 mailboxes" % boxes.size()
	if not road.traffic.cars.any(func(c): return c.get("plow", false)):
		return "life: no snowplow among the oncoming cars"
	var fd: Dictionary = spots.filter(func(s): return s.kind == "feeder")[0]
	var at: Vector3 = global_transform * fd.xf.origin
	life_tick(0.1, at + Vector3(4, 0, 0), false, true)
	if not fd.birds.all(func(b): return b.away > 0.0):
		return "life: the birds did not flit off from a car going by"
	var near = global_transform * chop.xf.origin + chop.xf.basis.z * 6.0
	chop.said = false
	life_tick(0.1, near, true, false)
	if said_line != chop.line:
		return "life: stopping by the woodcutter got no line ('%s')" % said_line
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	if mgr and mgr.convo and mgr.convo.on:
		mgr.convo.end()
	life_tick(0.1, far, false, false)
	return ""


## Close-ups for --life-shots: [file, eye, subject] in zone space, one per spot kind (the first of each).
func life_shots() -> Array:
	var out: Array = []
	var seen = {}
	for s in spots:
		if seen.has(s.kind):
			continue
		seen[s.kind] = true
		var o: Vector3 = s.xf.origin
		var f: Vector3 = s.xf.basis.z.normalized()
		var side: Vector3 = s.xf.basis.x.normalized() * (-2.0 if s.kind == "brokencar" else 1.0)   # the wagon: from the road side, where its driver stands
		var dist: float = {"vrink": 13.0, "vfirepit": 6.0, "brokencar": 11.0, "feeder": 1.6, "vicefish": 5.0}.get(s.kind, 5.5)
		var up: float = {"vrink": 5.0, "feeder": 1.55, "brokencar": 2.2}.get(s.kind, 1.8)
		var subj: Vector3 = o + Vector3.UP * (1.45 if s.kind == "feeder" else 0.9)
		out.append(["life_%s.png" % s.kind.trim_prefix("v"), o + (f * 0.85 + side * 0.5).normalized() * dist + Vector3.UP * up, subj, s])
	return out


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	while get_tree().get_first_node_in_group("player") == null or not Guest.warmed:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	for ui in get_tree().root.find_children("*", "CanvasLayer", true, false):
		ui.visible = false
	for sh in life_shots():
		var s: Dictionary = sh[3]
		pin = s.xf.origin + Vector3(0, 0, 40)   # far enough to stay quiet (no line), near enough to stay spawned
		for k in 30:
			await get_tree().process_frame
		s.t = 22.0 if s.kind == "vicefish" else (1.5 if s.kind == "chop" else s.t)   # mid-strike, mid-lift
		cam.make_current()
		cam.look_at_from_position(global_transform * (sh[1] as Vector3), global_transform * (sh[2] as Vector3))
		for k in 10:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(sh[0]))
		print("saved ", sh[0])
	get_tree().quit()
