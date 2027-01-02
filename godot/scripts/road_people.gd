class_name RoadPeople
extends Node3D
## People along the drive, a different few each day (DriveSeed), spawned ahead of the car by distance along the road: a cross-country skier kicking and gliding along the verge, a resident walking a husky on a leash, and on
## most days (until 10 PM) two or three kids sledding down a packed-snow hill between the homes on the way into town. They keep
## past the plowed bank (VERGE) and have no colliders, so nothing is ever hit. Stop the car beside one (slower than DriveCar.EXIT_SPEED)
## and they stop, turn, wave and say one short line (Conversations.start_voice), once a drive each.
## People are `Guest` bodies in the town crowd's clay models (their first build is slow, and the town has built those by then); skis, poles, the dog and the sleds are road_people.glb (blender/build_road_people.py).
## mountain_road.gd adds it (`RoadPeople.add_to`) and asks it for close-ups (`shots`); world.gd runs `check` at the end of --road --check.

const GEAR := preload("res://assets/models/road_people.glb")
const VERGE := 6.2          ## the skier's and the walker's line, this far from the centreline (past the plowed bank)
const SPAWN_AHEAD := 110.0
const GONE_BEHIND := 45.0
const ROUTE := 35.0         ## each goes up and down the road this far either side of their spot
const CHAT_NEAR := 11.0     ## the car stopped this close: they stop, wave and say their line
const KID := 0.62           ## a kid is the person model at this scale
const SKI_UP := 0.02        ## a skier's soles stand this high, on the skis
const POLE_L := 1.12        ## pole length (the model is 1.25 m, shortened to the person model's arms)
const STRIDE := 2.8         ## metres of road per kick-and-glide cycle (two kicks)
const TURN_S := 2.2         ## a kid walks round their sled to its other end in this long
const HILL_H := 1.6         ## the sledding hill: this tall...
const HILL_L := 11.0        ## ...rising over this much ground from its foot...
const HILL_TOP := 2.4       ## ...a flat top this deep, then a short back slope...
const HILL_W := 3.2         ## ...and this wide either side of the run
const HILL_LAT := 13.0      ## its foot this far from the centreline (the run-out stops short of the road)
const ROPE := 1.3
const SEAT := {"Gear_toboggan": 0.075, "Gear_sled": 0.165}

const KID_LOOKS := [0, 1, 2, 6, 8, 9, 12]   ## TownFolk.OUTFITS that pass for children: no beards, no grey hair
const NAMES := ["Ingrid", "Tomas", "Maren", "Elias", "Hedda", "Jonas", "Sigrid", "Anton", "Liv", "Oskar", "Freya", "Nils"]
const KIDS := ["Pip", "Tilly", "Finn", "Ada", "Bo", "Wren"]
const DOGS := ["Juniper", "Pepper", "Nanook", "Clover", "Maple"]
const LINES := {
	"skier": ["Perfect glide tonight. The snow's like sugar.", "Out to the lookout and back. Best loop in the hills.",
		"Evening! Mind the bridge, the boards are slick.", "Wax for minus eight and it's minus twelve. Still flying!"],
	"walker": ["Say hello, %s! She thinks every car brings treats.", "Evening! %s and I do this loop every night, snow or not.",
		"%s found a fox track. We're not following it. Probably.", "Don't mind %s, she just wants to see who's driving."],
	"kids": ["Watch me go! I'm faster than my brother!", "Mom says one more run. That was three runs ago.",
		"Did you see? I went all the way to the bottom!", "We built a jump. It's a secret. Don't tell."],
}

var road: Node3D
var _dealt: Array = []   ## the outfits given out (_outfit)
var events: Array = []   ## skiers and walkers: {kind, s, s0, side, dir, state, rig, said, ph, amp, ...}
var hill = {}           ## the sledding hill: {s, side, o (its foot), u (uphill), v (across), node, kids, state, said}
var _soon: Array = []   ## the looks to build ahead (_plan)
var said_line = ""      ## the last line said, for the check
var _car_pos = Vector3(0, -1000, 0)
var _checked = null


## Build it and add it to the road zone (mountain_road.gd, on the zone's worker thread).
static func add_to(road_: Node3D) -> void:
	var p = RoadPeople.new()
	p.name = "People"
	road_.add_child(p)
	p.setup(road_)


func setup(road_: Node3D) -> void:
	road = road_
	var rng = DriveSeed.rng("people")
	if rng.randf() < 0.75:
		_build_hill(rng)
	var taken: Array = [456.0, 510.0]   # the gate on the way into town and its homes (town_way.gd)
	var want = rng.randi_range(1, 3)
	var tries = 0
	while events.size() < want and tries < 80:
		tries += 1
		var s = rng.randf_range(60.0, road.path_s[-1] - 90.0)
		var side = 1.0 if rng.randf() < 0.5 else -1.0
		if taken.any(func(t): return absf(t - s) < 45.0) or not _route_ok(s, side):
			continue
		taken.append(s)
		events.append(_event("skier" if rng.randf() < 0.5 else "walker", s, side, rng))
	print_verbose("people: ", events.map(func(e): return "%s@%d" % [e.kind, e.s]), " hill: ", hill.get("s", "none"))


## Whose bodies to build ahead: every one of the drive's, so nobody is built as the car comes up to them (10 ms each).
func _plan() -> void:
	_soon = events.map(func(e): return e.look)
	if not hill.is_empty():
		_soon.append_array(hill.looks.slice(0, hill.n))


func _event(kind: String, s: float, side: float, rng: RandomNumberGenerator) -> Dictionary:
	var dog: String = DOGS[rng.randi() % DOGS.size()]
	var line: String = LINES[kind][rng.randi() % LINES[kind].size()]
	return {"kind": kind, "s": s, "s0": s, "side": side, "dir": 1.0 if rng.randf() < 0.5 else -1.0, "state": "idle", "rig": null,
		"said": false, "ph": rng.randf() * TAU, "amp": 1.0, "frozen": false, "look": _outfit(rng, false),
		"name": NAMES[rng.randi() % NAMES.size()], "dog_name": dog, "line": line % dog if kind == "walker" else line,
		"dog_off": 1.3, "sniff": rng.randf_range(4.0, 9.0), "dog_s": s, "dog_ph": 0.0}


func _outfit(rng: RandomNumberGenerator, kid: bool) -> Dictionary:
	var all: Array = KID_LOOKS if kid else range(TownFolk.OUTFITS.size())
	var pool := all.filter(func(i): return not _dealt.has(i))   # every outfit once before any comes round again
	if pool.is_empty():
		_dealt.clear()
		pool = all
	_dealt.append(pool[rng.randi() % pool.size()])
	return TownFolk.OUTFITS[_dealt[-1]]


# ------------------------------------------------------------------------------------------------------------- the road's frame

## Zone position `s` m along the road and `lat` m to its right (of the direction of travel), on the ground, smooth between the
## centreline's 2 m samples so someone moving along it does not step sideways.
func _at(s: float, lat: float) -> Vector3:
	var f = _seg(s)
	var p: Vector3 = (road.path[f[0]] as Vector3).lerp(road.path[f[0] + 1], f[1])
	var g = p + _fwd(s).cross(Vector3.UP) * lat
	var h = _ground(g.x, g.z)
	g.y = p.y if is_nan(h) else h
	return g


func _seg(s: float) -> Array:
	var ps: Array = road.path_s
	var i = clampi(ps.bsearch(s) - 1, 0, ps.size() - 2)
	return [i, clampf((s - ps[i]) / maxf(ps[i + 1] - ps[i], 0.01), 0.0, 1.0)]


func _fwd(s: float) -> Vector3:
	var f = _seg(s)
	var ps: Array = road.path_s
	return (road.tangent(ps[f[0]]) as Vector3).lerp(road.tangent(ps[f[0] + 1]), f[1]).normalized()


func _ground(x: float, z: float) -> float:
	return road.scatter.probe.height(x, z)


func _road_dist(p: Vector3) -> float:
	var best = INF
	for q: Vector3 in road.path:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length_squared())
	return sqrt(best)


## The verge from s - ROUTE to s + ROUTE: walkable, gentle and near the road's height all the way (no rail, bridge, creek or rock cut).
func _route_ok(s: float, side: float) -> bool:
	if s - ROUTE < 40.0 or s + ROUTE > road.path_s[-1] - 50.0:
		return false   # the bays and their wider pull-ins
	if side < 0.0 and s + ROUTE > 100.0 and s - ROUTE < 175.0:
		return false   # the lookout's pull-out and the lane's mouth on the left
	for k in range(-int(ROUTE), int(ROUTE) + 1, 5):
		var g = _at(s + k, side * VERGE)
		var c: Vector3 = road.path[_seg(s + k)[0]]
		var h = _ground(g.x, g.z)
		if is_nan(h) or not road.scatter.walkable(g.x, g.z) or road.scatter.probe.slope(g.x, g.z) > 0.45 or absf(h - c.y) > 1.6:
			return false
	for k in range(-int(ROUTE) - 1, int(ROUTE) + 2):   # a lump of snow under one foot lifts the other (and its ski) off the ground
		if absf(_at(s + k, side * (VERGE + 0.3)).y - _at(s + k, side * (VERGE - 0.3)).y) > 0.3:
			return false
	return true


# ------------------------------------------------------------------------------------------------------------- the sledding hill

## Build a packed-snow hill running up away from the road, in its own lot between the homes on the way into town, its mesh on the ground (the
## terrain's own snow material, like the drifts).
func _build_hill(rng: RandomNumberGenerator) -> bool:
	var spots := [[537.5, 1.0], [537.0, 1.0], [538.0, 1.0]]   # the lot kept for it, between the slate house and the green one (build_road.py twhill)
	for sp in spots:
		var s: float = sp[0]
		var side: float = sp[1]
		var o = _at(s, side * HILL_LAT)
		var u = _fwd(s).cross(Vector3.UP) * side
		var v = u.cross(Vector3.UP)
		var ok = true
		for uu in range(-5, int(HILL_L + HILL_TOP + 5), 2):
			for vv in [-HILL_W - 1.0, 0.0, HILL_W + 1.0]:
				var g = o + u * uu + v * vv
				var h = _ground(g.x, g.z)
				var c: Vector3 = road.path[_seg(s)[0]]
				if is_nan(h) or road.scatter.probe.slope(g.x, g.z) > 0.3 or h - c.y > 3.5 or h - c.y < -1.0 \
						or road.scatter._near_placed(g.x, g.z, 1.2) or road.scatter.fenced(g.x, g.z):
					ok = false
					break
			if not ok:
				break
		if not ok:
			continue
		hill = {"s": s, "side": side, "o": o, "u": u, "v": v, "kids": [], "state": "idle", "said": false, "node": null,
			"n": rng.randi_range(2, 3), "looks": [_outfit(rng, true), _outfit(rng, true), _outfit(rng, true)],
			"names": [KIDS[rng.randi() % 3], KIDS[3 + rng.randi() % 3], KIDS[rng.randi() % KIDS.size()]],
			"line": LINES.kids[rng.randi() % LINES.kids.size()]}
		_hill_mesh()
		return true
	return false


## The hill's height over the ground at (along, across) in its own frame: a smooth rise, a flat top, a short back slope, rounded sides.
func _bump(uu: float, vv: float) -> float:
	var along = 0.0
	if uu > HILL_L + HILL_TOP:
		along = HILL_H * smoothstep(HILL_L + HILL_TOP + 3.5, HILL_L + HILL_TOP, uu)
	elif uu > 0.0:
		along = HILL_H * smoothstep(0.0, HILL_L, uu)
	return along * smoothstep(HILL_W, HILL_W * 0.45, absf(vv))   # soft shoulders, no wall at the sides


## The snow's surface on the hill or the ground round it.
func _hill_y(uu: float, vv: float) -> float:
	var g: Vector3 = hill.o + hill.u * uu + hill.v * vv
	var h = _ground(g.x, g.z)
	return (hill.o.y if is_nan(h) else h) + maxf(_bump(uu, vv) - 0.06, 0.0)


func _hill_pt(uu: float, vv: float) -> Vector3:
	var g: Vector3 = hill.o + hill.u * uu + hill.v * vv
	g.y = _hill_y(uu, vv)
	return g


func _hill_mesh() -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var us: Array = []
	var uu = -0.6
	while uu <= HILL_L + HILL_TOP + 3.7:
		us.append(uu)
		uu += 0.5
	var nv = 17
	var grid: Array = []
	for a in us:
		var row: Array = []
		for k in nv:
			var vv = lerpf(-HILL_W - 0.2, HILL_W + 0.2, k / float(nv - 1))
			var g: Vector3 = hill.o + hill.u * a + hill.v * vv
			var h = _ground(g.x, g.z)
			g.y = (hill.o.y if is_nan(h) else h) + _bump(a, vv) - 0.06   # its edges just under the ground's snow
			row.append(g)
		grid.append(row)
	for i in grid.size() - 1:
		for k in nv - 1:
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i + 1][k]
			var c: Vector3 = grid[i][k + 1]
			var d: Vector3 = grid[i + 1][k + 1]
			for p in [a, b, c, b, d, c]:   # clockwise from above (v = u x up)
				st.add_vertex(p)
	st.index()   # shared corners: smooth normals, no facets or crease at the foot
	st.generate_normals()
	var mi = MeshInstance3D.new()
	mi.name = "SledHill"
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, road.scatter._ground_mat)   # the ground's own snow (SnowLook, SnowTrails): an override kept it out of both
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	hill.node = mi


# ------------------------------------------------------------------------------------------------------------- spawning

## `g`: one already built on a thread (fair_people.gd), else one of `Guest.make_ahead`'s.
func _person(look: Dictionary, kid: bool, g: Guest = null) -> Dictionary:
	if g == null:
		g = Guest.take(look)
	var made := g != null
	if not made:
		g = Guest.new()
	g.data = {"look": look, "key": "road", "name": ""}
	add_child(g)
	if not made:
		g.build(true)
	g.remove_from_group("guests")   # a body, not a guest: no seat, needs or patience
	if kid:
		g.scale = Vector3.ONE * KID
	var walk := g._gaiter()
	walk.ground = _ground
	if kid:   # the kids skip along like Pip in town, on their hill, built over the ground
		walk.st = Gait.style("pip", look)
		walk.ground = func(x: float, z: float) -> float: return _snow_y(Vector3(x, 0.0, z))
	return {"root": g, "kid": kid, "legs": g.legs, "knees": g.knees, "arms": g.arms, "elbows": g.elbows, "torso": g.torso, "head": g.head,
		"hang": g.arm_hang, "hip": g._hip_at, "hip_y": g.hip_y, "hands": g.hand_offs, "foot": g.skin.foot, "gaiter": walk}


## The mitten's middle.
func _hand(r: Dictionary, i: int) -> Vector3:
	return (r.elbows[i] as Node3D).global_transform * (r.hands[i] as Vector3)


func _gear(kind: String) -> Node3D:
	if kind == "Animal_dog":
		var dog := Hands.clone_item(kind)
		add_child(dog)
		return dog
	var g = GEAR.instantiate()
	var n: Node3D = g.get_node(kind)
	g.remove_child(n)
	g.free()
	n.transform = Transform3D.IDENTITY
	add_child(n)
	return n


func _rope(col: Color) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.007
	cyl.bottom_radius = 0.007
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 1
	var m = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.9
	cyl.material = m
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _spawn(e: Dictionary) -> void:
	var r = _person(e.look, false)
	e.rig = r
	if e.kind == "skier":
		r["skis"] = [_gear("Gear_ski"), _gear("Gear_ski")]
		r["poles"] = [_gear("Gear_pole"), _gear("Gear_pole")]
	else:
		var d = _gear("Animal_dog")
		var u = {"legs": [], "ph": 0.0, "body": d.get_node("Body"), "head": d.get_node("Body/Head"), "tail": d.get_node("Body/Tail")}
		for k in ["LegFL", "LegFR", "LegBL", "LegBR"]:
			u.legs.append(d.get_node("Body/" + k))
		for n in [u.body, u.head, u.tail] + u.legs:
			(n as Node3D).rotation_order = EULER_ORDER_XYZ
		u["leg"] = (u.legs[0].position.y + u.legs[2].position.y) / 2.0
		r["dog"] = d
		r["u"] = u
		r["collar"] = d.get_node("Body/Head/Collar")
		r["leash"] = [_rope(Color("#8E2B24")), _rope(Color("#8E2B24"))]
	e.state = "go"
	_tick_person(e, 0.0)


func _despawn(e: Dictionary) -> void:
	var r: Dictionary = e.rig
	for k in ["root", "dog"]:
		if r.has(k):
			r[k].queue_free()
	for k in ["skis", "poles", "leash"]:
		for n in r.get(k, []):
			n.queue_free()
	e.rig = null


func _spawn_kids() -> void:
	hill.state = "on"
	var n: int = hill.n
	for i in n:
		var r = _person(hill.looks[i], true)
		var kind = "Gear_toboggan" if i % 2 == 0 else "Gear_sled"
		var k = {"rig": r, "sled": _gear(kind), "kind": kind, "rope": _rope(Color("#D9C9A3")), "lane": 1.0 if i % 2 == 0 else -1.0,
			"name": hill.names[i], "u": 0.0, "vv": 0.0, "sp": 0.0, "t": 0.0, "st": "", "sit": 1.0, "xf": Transform3D(), "from": Transform3D()}
		hill.kids.append(k)
		match i:   # staggered: one riding down, one climbing back up, one about to push off
			0:
				k.st = "ride"
				k.u = HILL_L * 0.75
				k.sp = 1.5
			1:
				k.st = "climb"
				k.u = HILL_L * 0.35
				k.vv = 1.6 * k.lane
				k.sit = 0.0
			_:
				k.st = "ready"
				k.u = HILL_L - 0.8
				k.t = 3.0
		_place_sled(k)
		_tick_kid(k, 0.0)


func _despawn_kids() -> void:
	for k in hill.kids:
		for n in [k.rig.root, k.sled, k.rope]:
			n.queue_free()
	hill.kids = []
	hill.state = "idle"


# ------------------------------------------------------------------------------------------------------------- every frame

func far_from(_eye: Vector3) -> float:   ## Paced: with nobody out it only looks who is next
	return 0.0 if hill.get("state") == "on" or events.any(func(e): return e.state not in ["idle", "gone"]) else INF


func _process(dt: float) -> void:
	var cam = get_tree().get_first_node_in_group("chase_cam") as Node3D   # the car coming, not the keeper on foot
	if cam == null or road == null or not Guest.warmed:   # their bodies are the town crowd's, built with the town
		return
	var car = get_tree().get_first_node_in_group("player_car") as Node3D
	var at: Vector3 = car.global_position if car else cam.global_position
	var stopped: bool = car != null and car.driving and absf(car.forward_speed()) < car.EXIT_SPEED
	if _soon.is_empty():
		_plan()
	Guest.make_ahead(_soon)
	tick(minf(dt, 0.1), road.progress(at) * road.path_s[-1], at, stopped, true)


## One step for everyone: `car_s` is how far along the road the car is, `stopped` whether it is stopped (and driven).
## `lazy`: whoever is far off or out of view moves no oftener than their body is posed, as in town.
func tick(dt: float, car_s: float, car_pos: Vector3, stopped: bool, lazy := false) -> void:
	_car_pos = car_pos
	for e in events:
		if e.frozen or e.state == "gone":
			continue
		var ds: float = e.s - car_s
		if e.state == "idle":
			if ds < SPAWN_AHEAD and ds > -10.0 and Guest.ready(e.look):
				_spawn(e)
			continue
		if ds < -GONE_BEHIND or ds > SPAWN_AHEAD + 40.0:   # left behind, or the car turned back the way it came
			_despawn(e)
			e.state = "gone" if ds < 0.0 else "idle"
			continue
		var near: bool = stopped and _flat(e.rig.root.global_position - car_pos) < CHAT_NEAR
		if near and e.state == "go":
			e.state = "chat"
			if not e.said:
				e.said = true
				_say(e.name, "Out skiing" if e.kind == "skier" else "Walking %s" % e.dog_name, e.line)
		elif not near and e.state == "chat":
			e.state = "go"
		e["since"] = e.get("since", 0.0) + dt
		if not lazy or e.since >= TripoSkin.rest(e.rig.root):
			_tick_person(e, e.since)
			e.since = 0.0
	if hill.is_empty() or hill.get("frozen", false):
		return
	var dh: float = hill.s - car_s
	if hill.state == "idle" and dh < SPAWN_AHEAD and dh > -10.0 and NightClock.sky_hour() <= 22.0:   # the kids are in bed by ten
		_spawn_kids()
	elif hill.state == "on" and (dh < -GONE_BEHIND or dh > SPAWN_AHEAD + 40.0):
		_despawn_kids()
	if hill.state != "on":
		return
	var near_hill: bool = stopped and _flat(hill.o - car_pos) < CHAT_NEAR + 6.0
	if near_hill and not hill.said:
		hill.said = true
		var best: Dictionary = hill.kids[0]
		for k in hill.kids:
			if _flat(k.rig.root.global_position - car_pos) < _flat(best.rig.root.global_position - car_pos):
				best = k
		_say(best.name, "Sledding", hill.line)
	hill["wave"] = near_hill
	for k in hill.kids:
		k["since"] = k.get("since", 0.0) + dt
		if not lazy or k.since >= TripoSkin.rest(k.rig.root):
			_tick_kid(k, k.since)
			k.since = 0.0


func _flat(d: Vector3) -> float:
	return Vector2(d.x, d.z).length()


func _say(who: String, role: String, line: String) -> void:
	said_line = line
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	if mgr == null or mgr.convo == null or not mgr.convo.start_voice(who, role, [line]):
		if mgr:
			mgr.toast(line)


# ------------------------------------------------------------------------------------------------------------- the skier and the walker

func _tick_person(e: Dictionary, dt: float) -> void:
	var skier: bool = e.kind == "skier"
	var go: bool = e.state == "go"
	var sp = 0.0
	if go:
		sp = 2.3 + 0.6 * sin(e.ph * 2.0) if skier else 1.15   # the glide surges after each kick
		e.s += e.dir * sp * dt
		if absf(e.s - e.s0) > ROUTE:   # the end of their loop: turn round
			e.s = e.s0 + signf(e.s - e.s0) * ROUTE
			e.dir = -e.dir
		e.ph += sp * dt / STRIDE * TAU
	e.amp = move_toward(e.amp, 1.0 if go else 0.0, dt * 2.5)
	var r: Dictionary = e.rig
	var root: Node3D = r.root
	var p = _at(e.s, e.side * VERGE)
	var fwd = _fwd(e.s) * e.dir
	var yaw = atan2(fwd.x, fwd.z)
	if not go:
		yaw = atan2(_car_pos.x - p.x, _car_pos.z - p.z)   # turned to the car
	var was := _arm_pose(r)
	root.rotation.y = lerp_angle(root.rotation.y, yaw, 1.0 - pow(0.02, dt)) if dt > 0.0 else yaw
	root.position = p
	var a: float = e.amp
	var sw: float = sin(e.ph) * a
	var t = Time.get_ticks_msec() / 1000.0
	if skier:
		_pose(r, [sw * 0.42, -sw * 0.42], [0.2 + 0.4 * maxf(0.0, -cos(e.ph)) * a, 0.2 + 0.4 * maxf(0.0, cos(e.ph)) * a],
			[lerpf(-0.5, -sw * 0.65, a), lerpf(-0.5, sw * 0.65, a)], [lerpf(-1.3, -0.45 - 0.25 * maxf(0.0, sin(e.ph)), a), lerpf(-1.3, -0.45 - 0.25 * maxf(0.0, -sin(e.ph)), a)])
		# into the glide: the chest down over the skis, dipping with each push, the shoulders with the poles, the eyes ahead
		var lean: float = (0.2 + 0.05 * cos(e.ph * 2.0)) * a
		_torso(r, Vector3(lean, sw * 0.13, 0.0))
		r.head.rotation = Vector3(-lean * 0.7, -sw * 0.1, 0.0)
	else:
		var leash = _leash_hand(e)
		r.gaiter.walk(dt, sp)
		r.arms[leash].rotation = Vector3(-0.35, 0.0, r.hang if leash == 0 else -r.hang)
		r.elbows[leash].rotation = Vector3(-0.6, 0.0, 0.0)
	if not go:
		_wave(r, 1 - _leash_hand(e) if not skier else 1, t)
	_ease_arms(r, was, dt)
	if skier:
		_ground_feet(r, SKI_UP)
		_skis(r, root.basis.z.normalized())
		_poles(r, e, go)
	else:
		r.gaiter.plant()
		_dog(e, dt, go)


func _pose(r: Dictionary, legs: Array, knees: Array, arms: Array, elbows: Array) -> void:
	for i in 2:
		(r.legs[i] as Node3D).rotation.x = legs[i]
		(r.knees[i] as Node3D).rotation.x = knees[i]
		var tip: float = legs[i] + knees[i]   # the boot stays flat in front and comes up on its toes behind, not tipped with the shin
		(r.foot.nodes[i] as Node3D).rotation.x = -tip if tip < 0.0 and not r.kid else -0.5 * tip
		(r.arms[i] as Node3D).rotation = Vector3(arms[i], 0.0, r.hang if i == 0 else -r.hang)
		(r.elbows[i] as Node3D).rotation = Vector3(elbows[i], 0.0, 0.0)


## The torso turned about the hips, not about the ground it is measured from.
func _torso(r: Dictionary, rot: Vector3) -> void:
	var c := Vector3(0, r.hip_y, 0)
	r.torso.rotation = rot
	r.torso.position = c - r.torso.basis * c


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


func _arm_pose(r: Dictionary) -> Array:
	return (r.arms + r.elbows).map(func(n): return n.rotation)


## The arms go to a new pose (waving, taking the poles up again) from where they were, over a few frames.
func _ease_arms(r: Dictionary, was: Array, dt: float) -> void:
	if dt <= 0.0:
		return   # placed, not moving
	var j: Array = r.arms + r.elbows
	for i in j.size():
		j[i].rotation = (was[i] as Vector3).lerp(j[i].rotation, 1.0 - exp(-dt * 12.0))


## Heel and toe of each boot, world.
func _soles(r: Dictionary) -> Array:
	var out := []
	for f: Node3D in r.foot.nodes:
		for z: float in [r.foot.heel, r.foot.toe]:
			out.append(f.global_transform * Vector3(0, -r.foot.ankle, z))
	return out


## Arm `i` raised out to its side, waving.
func _wave(r: Dictionary, i: int, t: float) -> void:
	var sd = 1.0 if i == 0 else -1.0
	(r.arms[i] as Node3D).rotation = Vector3(-0.2, 0.0, sd * (2.55 + 0.25 * sin(t * 9.0)))
	(r.elbows[i] as Node3D).rotation = Vector3(-0.35, 0.0, sd * 0.25 * sin(t * 9.0 + 0.6))


## Lift or drop the whole person so their lowest heel or toe stands on the snow (`lift` over it).
func _ground_feet(r: Dictionary, lift: float) -> void:
	var root: Node3D = r.root
	var best = -INF
	for w: Vector3 in _soles(r):
		var h = _snow_y(w) if r.kid else _ground(w.x, w.z)   # the kids are on their hill, built over the ground
		if not is_nan(h):
			best = maxf(best, h + lift - w.y)
	if best > -INF:
		root.position.y += best


func _sole_gap(r: Dictionary, lift: float) -> float:   ## how far the lowest sole is off the snow (+ floating, - buried)
	var gap = INF
	for w: Vector3 in _soles(r):
		var h = _snow_y(w) if r.kid else _ground(w.x, w.z)   # the kids are on their hill, built over the ground
		if not is_nan(h):
			gap = minf(gap, w.y - h - lift)
	return gap


## Each ski under its boot's toe, flat on the snow along the way the skier faces; a lifted foot lifts its ski.
func _skis(r: Dictionary, fwd: Vector3) -> void:
	fwd.y = 0.0
	fwd = fwd.normalized()
	for i in 2:
		var toe = (r.foot.nodes[i] as Node3D).global_transform * Vector3(0, -r.foot.ankle, r.foot.toe - 0.025)
		var hf = _ground(toe.x + fwd.x * 0.8, toe.z + fwd.z * 0.8)
		var hb = _ground(toe.x - fwd.x * 0.8, toe.z - fwd.z * 0.8)
		var h = _ground(toe.x, toe.z)
		var pitch = 0.0 if is_nan(hf) or is_nan(hb) else atan2(hf - hb, 1.6)
		var y = maxf(h if not is_nan(h) else toe.y, toe.y - SKI_UP)
		(r.skis[i] as Node3D).global_transform = Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)) * Basis(Vector3.RIGHT, -pitch), Vector3(toe.x, y, toe.z))


## Each pole from its mitten to the snow behind (planted, pushing) or a little off it (swinging forward); hanging from a waving hand.
func _poles(r: Dictionary, e: Dictionary, go: bool) -> void:
	var root: Node3D = r.root
	var fwd = root.basis.z.normalized()
	var out = root.basis.x.normalized()
	for i in 2:
		var hand = _hand(r, i)
		var g = _ground(hand.x, hand.z)
		if is_nan(g):
			g = root.position.y
		var sd = 1.0 if i == 0 else -1.0
		var swing = sin(e.ph) * (1.0 if i == 0 else -1.0)   # this arm swinging forward: the pole is off the snow
		var lift = 0.12 * maxf(0.0, swing) * e.amp if go else 0.0
		var h = hand.y - g - lift
		var tip: Vector3
		if h > POLE_L - 0.05:
			tip = hand + Vector3.DOWN * POLE_L * 0.97 - fwd * POLE_L * 0.24
		else:
			var dirh = (-fwd * 0.95 + out * sd * 0.3).normalized() if go else (out * sd * 0.85 + fwd * 0.25).normalized()
			tip = Vector3(hand.x, g + lift, hand.z) + dirh * sqrt(maxf(POLE_L * POLE_L - h * h, 0.01))
		var y = (hand - tip).normalized()
		var x = y.cross(fwd).normalized()
		(r.poles[i] as Node3D).global_transform = Transform3D(Basis(x, y * (POLE_L / 1.25), x.cross(y)), hand + y * 0.07)


func _leash_hand(e: Dictionary) -> int:   ## the hand on the dog's side (the dog keeps to the side away from the road)
	return 1 if e.side * e.dir > 0.0 else 0


## The husky trots ahead on the leash, stops now and then to sniff, then catches up; sits up and wags when the car stops.
func _dog(e: Dictionary, dt: float, go: bool) -> void:
	var r: Dictionary = e.rig
	var d: Node3D = r.dog
	var u: Dictionary = r.u
	var vel = 0.0
	e.sniff -= dt
	if e.sniff < 0.0 and e.sniff > -1.8 and go:   # nose down in the snow: the walker carries on, the leash pays out
		vel = 0.0
	else:
		if e.sniff <= -1.8:
			e.sniff = randf_range(5.0, 10.0)
		var want: float = e.s + e.dir * 1.3
		var gap: float = (want - e.dog_s) * e.dir
		vel = clampf(gap * 2.0, 0.0, 2.6) if go else 0.0
		if not go:
			e.dog_s = move_toward(e.dog_s, want, dt * 1.5)
	e.dog_s += e.dir * vel * dt
	var p = _at(e.dog_s, e.side * (VERGE + 0.75))
	var fwd = _fwd(e.dog_s) * e.dir
	var yaw = atan2(fwd.x, fwd.z) if go else atan2(_car_pos.x - p.x, _car_pos.z - p.z)
	d.rotation.y = lerp_angle(d.rotation.y, yaw, 1.0 - pow(0.02, dt)) if dt > 0.0 else yaw
	d.position = p
	dog_gait(u, dt, vel)
	var head: Node3D = u.head
	var sniffing: bool = go and e.sniff < 0.0
	head.rotation.x = lerpf(head.rotation.x, 0.55 if sniffing else head.rotation.x, 1.0 - pow(0.01, dt))
	(u.tail as Node3D).rotation.z = sin(Time.get_ticks_msec() / 1000.0 * (14.0 if not go else 5.0)) * (0.35 if not go else 0.15)
	var hand = _hand(r, _leash_hand(e))
	var clip = (r.collar as Node3D).global_position
	var mid = (hand + clip) / 2.0 + Vector3.DOWN * clampf(0.35 - hand.distance_to(clip) * 0.15, 0.03, 0.3)   # it sags when slack
	_stretch(r.leash[0], hand, mid)
	_stretch(r.leash[1], mid, clip)


func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d = b - a
	var l = maxf(d.length(), 0.001)
	var y = d / l
	var x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) / 2.0)


# ------------------------------------------------------------------------------------------------------------- the kids

## One kid's loop: wait at the top on the sled, push off, slide down and coast out, stand up, pull the sled back up beside the run,
## swing it round at the top and sit down again. Only one rides at a time.
func _tick_kid(k: Dictionary, dt: float) -> void:
	var t = Time.get_ticks_msec() / 1000.0
	match k.st:
		"ready":
			k.t -= dt
			var busy: bool = hill.kids.any(func(o): return o != k and o.st in ["ride", "up"])
			if k.t <= 0.0 and not busy:
				k.st = "ride"
				k.sp = 1.0   # a push off with both mittens
		"ride":
			var gr = (_hill_y(k.u + 0.3, 0.0) - _hill_y(k.u - 0.3, 0.0)) / 0.6
			var drag = 0.55 + 0.14 * k.sp * k.sp + (3.0 if k.u < 0.0 else 0.0)   # the packed run is slick; the run-out's soft snow is not
			k.sp = maxf(0.0, k.sp + (9.8 * gr / sqrt(1.0 + gr * gr) - drag) * dt)
			k.u = maxf(k.u - k.sp * dt, -4.0)
			if k.sp <= 0.0 and k.u < 2.0 and dt > 0.0:
				k.st = "up"
				k.t = 0.9
		"up":
			k.t -= dt
			k.sit = clampf(k.t / 0.9, 0.0, 1.0)
			if k.t <= 0.0:
				k.st = "climb"
				k.u += 0.2   # from where they stood up beside it
				k.vv = 0.75 * k.lane
		"climb":
			if not hill.get("wave", false):
				k.vv = move_toward(k.vv, 1.6 * k.lane, dt * 0.5)
				k.u += 0.85 * dt
				k.t += dt
			if k.u >= HILL_L + 1.0:
				k.st = "turn"
				k.t = TURN_S
				k.from = (k.sled as Node3D).global_transform
				k["from_v"] = k.vv
		"turn":
			k.t -= dt
			if k.t <= 0.0:
				k.st = "sit"
				k.t = 0.8
				k.u = HILL_L - 0.8
				k.vv = 0.0
		"sit":
			k.t -= dt
			k.sit = clampf(1.0 - k.t / 0.8, 0.0, 1.0)
			if k.t <= 0.0:
				k.st = "ready"
				k.t = randf_range(0.8, 2.5)
	var r: Dictionary = k.rig
	var root: Node3D = r.root
	_place_sled(k)
	var sled: Node3D = k.sled
	var seat: float = SEAT[k.kind]
	var was := _arm_pose(r)
	if k.st in ["ride", "ready", "sit", "up"]:
		# sat on the sled, knees up, mittens on the rope (blended to standing beside it while getting up or sitting down)
		var s = smoothstep(0.0, 1.0, k.sit)
		var sat = sled.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * KID), Vector3(0, seat - (r.hip_y - 0.12) * KID, -0.2))
		var stand = Transform3D(Basis(Vector3.UP, atan2(-hill.u.x, -hill.u.z)).scaled(Vector3.ONE * KID), _hill_pt(k.u + 0.2, k.vv + 0.75 * k.lane))
		root.global_transform = stand.interpolate_with(sat, s)
		r.gaiter.reset()   # off their feet: the walk starts afresh from where they stand up
		for i in 2:
			r.legs[i].position = r.hip[i]
		_torso(r, Vector3.ZERO)
		r.head.rotation = Vector3.ZERO
		_pose(r, [lerpf(0.0, -2.2, s), lerpf(0.0, -2.2, s)], [lerpf(0.0, 1.95, s), lerpf(0.0, 1.95, s)],
			[lerpf(0.0, -0.85, s), lerpf(0.0, -0.85, s)], [lerpf(-0.2, -0.45, s), lerpf(-0.2, -0.45, s)])
		if s < 0.5:
			_ground_feet(r, 0.0)
	else:
		# on foot, pulling the sled up by its rope
		var wave: bool = hill.get("wave", false)
		var p = _hill_pt(k.u, k.vv)
		var yaw = atan2(hill.u.x, hill.u.z)
		if k.st == "turn":   # round to the sled's side, ready to sit
			var w: float = 1.0 - k.t / TURN_S
			p = _hill_pt(lerpf(k.u, HILL_L - 0.6, smoothstep(0.0, 1.0, w)), lerpf(k.from_v, 0.75 * k.lane, smoothstep(0.0, 0.8, w)))
			yaw += PI
		if wave:
			yaw = atan2(_car_pos.x - p.x, _car_pos.z - p.z)
		var now: Vector3 = root.global_position
		root.rotation.y = lerp_angle(root.rotation.y, yaw, 1.0 - pow(0.004, dt)) if dt > 0.0 else yaw
		root.global_transform = Transform3D(Basis(Vector3.UP, root.rotation.y).scaled(Vector3.ONE * KID), p)
		r.gaiter.walk(dt, _flat(p - now) / dt if dt > 0.0 else 0.0)
		if k.st == "climb":   # the rope hand trails behind
			r.arms[1].rotation = Vector3(0.3, 0.0, -r.hang)
			r.elbows[1].rotation = Vector3(-0.2, 0.0, 0.0)
		if wave:
			_wave(r, 0, t)
		r.gaiter.plant()
	_ease_arms(r, was, dt)
	var hand = _hand(r, 1)
	var knot = (sled.find_child("RopeAt*", false, false) as Node3D).global_position
	if k.st in ["ride", "ready"]:
		hand = (_hand(r, 0) + hand) / 2.0
	_stretch(k.rope, knot, hand)


## The sled: on the run facing down while sat on, towed behind the kid while climbing (a trailer on its rope), swung round at the top.
func _place_sled(k: Dictionary) -> void:
	var sled: Node3D = k.sled
	var down = -(hill.u as Vector3)
	match k.st:
		"climb":
			var kid = _hill_pt(k.u, k.vv)
			var xf: Transform3D = sled.global_transform
			var h = xf.basis.z
			h.y = 0.0
			h = h.normalized() if h.length() > 0.01 else down
			var front = xf.origin + h * 0.45
			var to = kid - front
			to.y = 0.0
			if to.length() > ROPE:
				front += to.normalized() * (to.length() - ROPE)
			var back = xf.origin - h * 0.45
			var nh = front - back
			nh.y = 0.0
			nh = nh.normalized()
			_sled_at(sled, front - nh * 0.45, nh)
		"turn":
			var to_xf = _sled_xf(_hill_pt(HILL_L - 0.8, 0.0), down)
			sled.global_transform = k.from.interpolate_with(to_xf, smoothstep(1.3, 0.0, k.t))
		_:
			var c = hill.o + hill.u * k.u
			_sled_at(sled, c, down)


func _sled_at(sled: Node3D, c: Vector3, h: Vector3) -> void:
	sled.global_transform = _sled_xf(c, h)


## Flat on the snow along heading `h`, pitched to the surface under its front and back.
func _sled_xf(c: Vector3, h: Vector3) -> Transform3D:
	var f = c + h * 0.45
	var b = c - h * 0.45
	f.y = _snow_y(f)
	b.y = _snow_y(b)
	var z = (f - b).normalized()
	var x = Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), (f + b) / 2.0)


func _snow_y(p: Vector3) -> float:   ## the hill's surface (or the ground) under any point
	var d = p - (hill.o as Vector3)
	return _hill_y(d.dot(hill.u), d.dot(hill.v))


# ------------------------------------------------------------------------------------------------------------- shots and the check

## Make sure there is one of each (a skier, a walker, the hill), whatever the day's seed: for the shots and the check.
func ensure_all() -> String:
	var rng = DriveSeed.rng("people-check")
	if hill.is_empty() and not _build_hill(rng):
		return "no room for the sledding hill between the homes on the way into town"
	for kind in ["skier", "walker"]:
		if events.any(func(e): return e.kind == kind):
			continue
		var made = false
		for s in range(70, int(road.path_s[-1]) - 90, 7):
			for side in [1.0, -1.0]:
				if not made and absf(s - 232.0) > 40.0 and not events.any(func(e): return absf(e.s - s) < 45.0) and _route_ok(s, side):
					events.append(_event(kind, s, side, rng))
					made = true
		if not made:
			return "no stretch of verge for a %s anywhere along the road" % kind
	return ""


func _first(kind: String) -> Dictionary:
	for e in events:
		if e.kind == kind:
			return e
	return {}


## Close-ups of the skier mid-stride, the walker and the husky, the kids on the hill and a wave (a shot's fifth entry stages it).
func shots() -> Array:
	if ensure_all() != "":
		return []
	var up = Vector3.UP
	var sk = _first("skier")
	var wk = _first("walker")
	var out = []
	for pair in [[sk, "skier", 7.45], [wk, "walker", 7.6]]:
		var e: Dictionary = pair[0]
		e.shot_s = e.s   # they walk on during the drive; _stage puts them back here
		var at = _snowed(_at(e.s, e.side * VERGE))
		var side = _fwd(e.s).cross(up) * e.side
		out.append(["p_%s.png" % pair[1], _cam(at + side * 4.2 + _fwd(e.s) * 1.5, at, 1.4), at + up * 0.8, pair[2], _stage.bind(e, false)])
		out.append(["p_%s_feet.png" % pair[1], _cam(at + side * 1.6 + _fwd(e.s) * 1.2, at, 0.5), at + up * 0.15 + side * (0.4 if pair[1] == "walker" else 0.0), pair[2] + 0.05, _stage.bind(e, false)])
	var wa = _snowed(_at(wk.s, wk.side * VERGE))
	out.append(["p_wave.png", _cam(wa - _fwd(wk.s).cross(up) * wk.side * 5.0, wa, 2.4), wa + up * 1.1, 7.7, _stage.bind(wk, true)])
	var o: Vector3 = hill.o
	var hu: Vector3 = hill.u
	var hv: Vector3 = hill.v
	out.append(["p_hill.png", o - hu * 9.0 + hv * 9.0 + up * 3.5, o + hu * 5.0 + up * 0.8, 7.8, _stage_hill])
	out.append(["p_sled.png", _hill_pt(HILL_L * 0.45, 0.0) - hu * 2.2 + hv * 1.6 + up * 1.0, _hill_pt(HILL_L * 0.55, 0.0) + up * 0.3, 7.85, _stage_hill])
	out.append(["p_climb.png", _hill_pt(HILL_L * 0.3, 1.6) + hv * 3.0 + up * 0.9 - hu * 0.5, _hill_pt(HILL_L * 0.3, 1.0) + up * 0.3, 7.9, _stage_hill])
	return out


## A point on the snow (the road's height where the probe has none).
func _snowed(p: Vector3) -> Vector3:
	var h = _ground(p.x, p.z)
	return p if is_nan(h) else Vector3(p.x, h, p.z)


## A shot camera at p, `up` over the snow there and over the subject's, so the roadside bank never fills the frame.
func _cam(p: Vector3, subject: Vector3, up: float) -> Vector3:
	var q = _snowed(p)
	return Vector3(q.x, maxf(q.y, subject.y) + up, q.z)


func _stage(e: Dictionary, wave: bool) -> void:
	if e.rig == null:
		_spawn(e)
	e.s = e.get("shot_s", e.s)
	e.dog_s = e.s + e.dir * 1.3
	e.frozen = true
	e.state = "chat" if wave else "go"
	e.ph = 1.1
	e.amp = 0.0 if wave else 1.0
	_car_pos = _at(e.s, -e.side * 1.5)
	if e.kind == "walker":   # caught mid-stride, or stopped and turned round
		e.s -= 0.0 if wave else e.dir * 1.15 * 1.5
		for _i in 90:
			_tick_person(e, 1.0 / 60.0)
		return
	_tick_person(e, 0.0)


func _stage_hill() -> void:
	if hill.state != "on":
		_spawn_kids()
	hill.frozen = true
	var ks: Array = hill.kids
	ks[0].st = "ride"
	ks[0].u = HILL_L * 0.5
	ks[0].sit = 1.0
	ks[1].st = "climb"
	ks[1].u = HILL_L * 0.3
	ks[1].vv = 1.6 * ks[1].lane
	ks[1].sit = 0.0
	for k in ks:
		for _i in 30:   # let the towed sled settle in behind
			_tick_kid(k, 0.0 if k.st == "ride" else 0.02)


## --road --check: one of each, run for a while; nobody walks onto the road, floats or sinks, the kids go round their loop, and stopping the
## car beside the skier gets a wave and a line. Returns "" or what went wrong. Runs once (world.gd asks twice).
func check() -> String:
	if _checked == null:
		_checked = _check()
		if _checked == "":
			print("people ok: %s, hill at %.0f m, line '%s'" % [events.map(func(e): return "%s@%d" % [e.kind, e.s]), hill.s, said_line])
	return _checked


func _check() -> String:
	var bad = ensure_all()
	if bad != "":
		return bad
	for e in events:
		e.frozen = false
		if e.rig == null:
			_spawn(e)
	if hill.state != "on":
		_spawn_kids()
	hill.frozen = false
	var far = Vector3(0, -1000, 0)
	var rode = {}
	for step in 1800:   # 90 s, at 20 frames a second: any slower and a step is too short to follow
		var dt = 0.05
		for e in events:
			if e.state == "gone" or e.rig == null:
				continue
			_tick_person(e, dt)
			var r: Dictionary = e.rig
			var lift = SKI_UP if e.kind == "skier" else 0.0
			for f: Vector3 in r.gaiter._at if e.kind == "walker" else []:
				if not is_nan(_ground(f.x, f.z)) and absf(f.y - _ground(f.x, f.z)) > 0.06:
					return "the walker's step lands %.2f m off the snow at %.0f m along" % [f.y - _ground(f.x, f.z), e.s]
			var gap = _sole_gap(r, lift)
			if absf(gap) > (0.05 if e.kind == "walker" else 0.03):   # a walking boot sinks a little into sloping snow
				return "the %s's boots are %.2f m off the snow at %.0f m along" % [e.kind, gap, e.s]
			var nodes: Array = [r.root] + r.get("skis", []) + ([r.dog] if r.has("dog") else [])
			for n: Node3D in nodes:
				if _road_dist(n.global_position) < VERGE - 1.5:
					return "the %s (%s) came within %.1f m of the road's middle at %.0f m along" % [e.kind, n.name, _road_dist(n.global_position), e.s]
			if e.kind == "skier":
				for ski: Node3D in r.skis:
					var h = _ground(ski.global_position.x, ski.global_position.z)
					if ski.global_position.y < h - 0.03 or ski.global_position.y > h + 0.2:
						return "a ski is %.2f m off the snow" % (ski.global_position.y - h)
			else:
				var d: Node3D = r.dog
				if absf(d.global_position.y - _ground(d.global_position.x, d.global_position.z)) > 0.03:
					return "the dog floats or sinks"
				if (r.collar as Node3D).global_position.distance_to(_hand(r, _leash_hand(e))) > 3.0:
					return "the dog ran %.1f m off on its leash" % (r.collar as Node3D).global_position.distance_to(r.root.global_position)
		for k in hill.kids:
			_tick_kid(k, dt)
			var key = "%s%d" % [k.name, hill.kids.find(k)]
			if not String(rode.get(key, "")).ends_with(k.st):
				rode[key] = rode.get(key, "") + "," + k.st
			if k.sp > 6.5:
				return "a kid's sled reached %.1f m/s" % k.sp
			for n: Node3D in [k.rig.root, k.sled]:
				if _road_dist(n.global_position) < 7.0:
					return "a kid's %s came within %.1f m of the road's middle (%s)" % [n.name, _road_dist(n.global_position), k.st]
			var sl: Node3D = k.sled
			var under = _snow_y(sl.global_position)
			if k.st != "turn" and absf(sl.global_position.y - under) > 0.08:
				return "a sled is %.2f m off the snow (%s)" % [sl.global_position.y - under, k.st]
			if k.st == "ride" and k.sp > 0.5 and _sole_gap(k.rig, 0.0) < -0.12:
				return "a kid's boots went through the snow on the way down"
			if k.st == "climb" and absf(_sole_gap(k.rig, 0.0)) > 0.05:
				return "a climbing kid's boots are %.2f m off the hill" % _sole_gap(k.rig, 0.0)
	for key in rode:
		if not ("climb,turn" in rode[key] and "ride" in rode[key].substr(rode[key].find("climb,turn"))):
			return "a kid did not go round the sledding loop in 90 s (%s)" % rode[key]
	# stop beside the skier: they stop, face the car, wave and say their line; driving on sets them going again
	var sk = _first("skier")
	sk.state = "go"
	sk.said = false
	var at: Vector3 = (sk.rig.root as Node3D).global_position - _fwd(sk.s).cross(Vector3.UP) * sk.side * 4.0
	for _i in 10:   # the arm comes up over half a second
		tick(0.1, sk.s, at, true)
	if sk.state != "chat" or said_line != sk.line:
		return "stopping beside the skier got no greeting (state %s, line '%s')" % [sk.state, said_line]
	var arm: Node3D = sk.rig.arms[1]
	if arm.rotation.z > -2.0:
		return "the skier did not wave (arm at %.2f)" % arm.rotation.z
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	if mgr and mgr.convo and mgr.convo.on:
		mgr.convo.end()
	tick(0.1, sk.s, at + Vector3(0, 0, 0), false)
	if sk.state != "go":
		return "the skier did not set off again when the car drove on"
	return ""


## A four-legged walk locked to the dog's speed (porch_visitors.gd quad_gait, without the prints): each leg is planted half its cycle
## while the hip swings the foot back under the body at the body's own speed, so no foot slides, then swings forward.
static func dog_gait(u: Dictionary, dt: float, vel: float) -> void:
	var amp := smoothstep(0.0, 0.3, vel)
	var f := 0.9 + vel * 0.45
	var leg: float = u.leg
	var sin_a := clampf(vel / (2.0 * f) / (2.0 * leg), 0.0, 0.55)
	var a := asin(sin_a)
	u.ph += dt * TAU * f * (1.0 if vel > 0.0 else 0.0)
	var offs := [0.0, PI, PI + 0.5, 0.5]
	for i in 4:
		var w := atan2(sin(u.ph + offs[i]), cos(u.ph + offs[i]))
		var planted := absf(w) <= PI / 2.0
		var hip := asin(clampf(w / (PI / 2.0) * sin_a, -1.0, 1.0)) if planted else a * cos(w - signf(w) * PI / 2.0) * signf(w)
		var lift := 0.0 if planted else sin((absf(w) - PI / 2.0) * 2.0)
		var l: Node3D = u.legs[i]
		l.rotation.x = hip * amp
		l.scale.y = 1.0 - lift * 0.07 * amp
	var body: Node3D = u.body
	body.position.y = -leg * (1.0 - cos(a)) * 0.5 * amp + absf(cos(u.ph)) * 0.012 * amp
	(u.head as Node3D).rotation.x = sin(u.ph * 2.0) * 0.04 * amp
