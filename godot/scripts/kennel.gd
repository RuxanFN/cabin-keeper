class_name Kennel
extends RoadPeople
## The husky kennel by the fair's road (Kevin, 2027-01-01; docs/superpowers/specs/2027-01-01-husky-kennel-design.md). Solveig Dahl's four dogs live
## here. Take a parcel off the rack, and the team runs to the sled: E drives it over the bridge to one of three far cabins and home (dog_sled.gd). Each
## parcel goes out once a day and pays coins. More parcels open the longer trails. Stroke Aila and run with her, and some nights she comes by the cabin (husky_visit.gd).
## `g.husky`: {parcels, bond, pet (day), out: {day, done: [k]}}. Models: clay_kennel.glb, clay_dogsled.glb (build_clay_kennel.py). Check: check_kennel.gd.
## In the road zone's space, which is the world's. RoadPeople gives Solveig her body, her poses and her talk.

const LIB := preload("res://assets/models/clay_kennel.glb")
const HOMES := ["rose", "teal", "gold"]   ## of road_models.gd WAY: Rose Cottage, Blue Gable, Lantern Farm
const TEAM := [["Aila", "huskygrey"], ["Bandit", "huskyblack"], ["Ginger", "huskyred"], ["Willow", "huskywhite"]]
const NEAR_M := 95.0         ## m: Solveig and the dogs are about when the keeper is this near
const HOUSE := Vector2(177.5, 420.2)
const DECK := 0.105          ## build_clay_kennel.py: its boards over the house's ground
const RACK := Vector2(186.4, 424.6)
const BOARD := Vector2(168.3, 425.0)
const MUSHER := Vector2(184.6, 425.0)
const FRIEND := 6            ## of bond: from here on Aila visits
const SPOTS := [Vector2(183.2, 428.6), Vector2(180.6, 430.4), Vector2(177.4, 428.2), Vector2(174.2, 430.6), Vector2(172.2, 427.4), Vector2(184.8, 432.0), Vector2(178.0, 433.0), Vector2(179.8, 426.2)]
const TALK := [
	"Aila leads. She'd run to the sea if I let her. Take a parcel and she'll be at the sled before you are.",
	"Keep them on the packed snow. The deep stuff beside it wears them out.",
	"Folk out on the snowfield can't get a truck through. So the dogs bring the post.",
	"Bandit steals mittens. If yours go missing, look under the deck.",
	"Three trails, three colours. Bring more parcels and I'll open the next one for you."]

var ground: TerrainProbe
var sled: DogSled
var dogs: Array[Husky] = []
var minds: Array = []        ## a dog each: {at, yaw, to, do, t, v}
var loaded := -1             ## the parcel on the sled, or on its way
var parcels: Array = []      ## Ken_parcel0..2
var boxes: Array = []        ## the chests at the far cabins
var _places: Array = []      ## where each parcel stands on the rack
var _folk := {}
var _lamps: Array = []
var _glow: StandardMaterial3D
var _bark := 3.0
var _t := 0.0


static func book() -> Dictionary:
	var h: Dictionary = GameState.g.get_or_add("husky", {"parcels": 0, "bond": 0, "pet": -1, "day": -1, "done": []})
	if int(h.day) != today():
		h.day = today()
		h.done = []
	return h


static func today() -> int:
	return int(GameState.g.get("night", 1))


static func is_open(k: int) -> bool:
	return int(book().parcels) >= SledTrails.AFTER[k]


static func sent(k: int) -> bool:
	return (book().done as Array).any(func(d): return int(d) == k)   # a save's numbers come back as floats


# ---------------------------------------------------------------- building it (off the tree)

func high(p: Vector2) -> float:
	var h := ground.height(p.x, p.y)
	return 0.0 if is_nan(h) else h


func on(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, high(p) + up, p.y)


func build(road_: Node3D, models: Node) -> void:
	name = "Kennel"
	road = road_
	ground = road.scatter.probe
	for kind: String in road.props_at:   # no river rocks through the bridge
		if kind.begins_with("wrock"):
			road.props_at[kind] = road.props_at[kind].filter(func(xf): return Geometry2D.get_closest_point_to_segment(Vector2(xf.origin.x, xf.origin.z), SledTrails.BRIDGE[0], SledTrails.BRIDGE[1]).distance_to(Vector2(xf.origin.x, xf.origin.z)) > 4.0)
	var lib := LIB.instantiate()
	var level := -INF
	for x in [-3.6, 0.0, 3.6]:
		for z in [-1.4, 1.4, 2.4]:
			level = maxf(level, high(HOUSE + Vector2(x, z)))
	_put(lib, "Ken_house", Vector3(HOUSE.x, level - 0.02, HOUSE.y), 0.0)
	_put(lib, "Ken_rack", on(RACK), 0.0)
	_put(lib, "Ken_board", on(BOARD), -0.5)
	for k in 3:
		parcels.append(_put(lib, "Ken_parcel%d" % k, Vector3.ZERO, 0.0, false))
		_places.append(Transform3D(Basis(Vector3.UP, [0.1, -0.12, 0.2][k]), on(RACK) + Vector3([-0.62, 0.0, 0.62][k], 0.78, 0)))
		parcels[k].transform = _places[k]
	for i in 7:
		var a := Vector2(170.0 + i * 3.0, 436.2)
		_rail(lib, a, a + Vector2(3, 0))
	for i in 2:
		_rail(lib, Vector2(170.0, 433.2 - i * 3.0 + 3.0), Vector2(170.0, 433.2 - i * 3.0))
	_bridge(lib)
	_posts(lib)
	for k in 3:
		_home(lib, models, k)
	lib.free()
	_trail()
	_pines()
	sled = DogSled.new(self)
	add_child(sled)


func _put(lib: Node, what: String, at: Vector3, yaw: float, solid := true) -> Node3D:
	var n := lib.find_child(what, true, false).duplicate() as Node3D
	n.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(n)
	if solid:
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if not String(mi.name).contains("Glow"):
				preload("res://scripts/static_collision.gd")._box(mi) if what in ["Ken_box", "Ken_rack", "Ken_board"] else _tri(mi)
	return n


func _tri(mi: MeshInstance3D) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = mi.mesh.create_trimesh_shape()
	b.add_child(c)
	mi.add_child(b)


func _rail(lib: Node, a: Vector2, b: Vector2) -> void:
	var p := on(a)
	var q := on(b)
	var x := (q - p).normalized()
	var z := x.cross(Vector3.UP).normalized()
	var n := _put(lib, "Ken_fence", Vector3.ZERO, 0.0)
	n.transform = Transform3D(Basis(x, Vector3.UP, z), (p + q) * 0.5)


func _bridge(lib: Node) -> void:
	var a := on(SledTrails.BRIDGE[0], 0.05)
	var b := on(SledTrails.BRIDGE[1], 0.05)
	var n := _put(lib, "Ken_bridge", Vector3.ZERO, 0.0)
	var d := b - a
	n.transform = Transform3D(Basis.looking_at(d.normalized()) * Basis.from_scale(Vector3(1, 1, d.length() / 16.0)), (a + b) * 0.5)


## What the sled runs on at a point: the snow, or the bridge's boards.
func top(p: Vector2) -> float:
	var a: Vector2 = SledTrails.BRIDGE[0]
	var b: Vector2 = SledTrails.BRIDGE[1]
	var t := (p - a).dot(b - a) / (b - a).length_squared()
	if t <= 0.0 or t >= 1.0 or absf((p - a).cross((b - a).normalized())) > 2.1:
		return high(p)
	return lerpf(high(a), high(b), t) + 0.05


## A post every 26 m in the trail's colour, on its right, and the three together where they part.
func _posts(lib: Node) -> void:
	for k in 3:
		var l := 14.0
		while l < SledTrails.length(k) - 8.0:
			var p := SledTrails.at(k, l, 3.5)
			var own := l > 112.0 and l < SledTrails.length(k) - 112.0
			if SledTrails.off(p) > 3.2 and absf(l - SledTrails.stop(k)) > 7.0 and (own or k == 0 and p.distance_to(SledTrails.BRIDGE[0]) > 5.0 and p.distance_to(SledTrails.BRIDGE[1]) > 5.0):
				_put(lib, "Ken_post%d" % k, on(p), SledTrails.yaw(k, l), false)
			l += 26.0
		_put(lib, "Ken_post%d" % k, on(Vector2(293.5, 408.9) + Vector2(0.45, -0.2) * k), SledTrails.yaw(0, 105.0), false)


func _home(lib: Node, models: Node, k: int) -> void:
	var c := SledTrails.home(k)
	var l := SledTrails.stop(k)
	var side := signf(SledTrails.HOME_OFF[k])
	var w := SledTrails.way(k, l)
	var face := Vector2(-w.y, w.x) * -side   # toward the trail
	var yaw := atan2(face.x, face.y)
	var level := -INF
	for x in [-3.0, 0.0, 3.0]:
		for z in [-3.0, 0.0, 3.0]:
			level = maxf(level, high(c + Vector2(x, z)))
	road.way._put(models.WAY[HOMES[k]], Transform3D(Basis(Vector3.UP, yaw + HOME_TURN[k]), Vector3(c.x, level - 0.25, c.y)), 27.0)
	boxes.append(_put(lib, "Ken_box", on(SledTrails.at(k, l + 0.6, side * 2.5)), yaw))


const HOME_TURN := [0.0, 0.0, 0.0]


## The packed snow: a ribbon laid over the ground, two runner grooves and the paws' scuffs between them.
func _trail() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var over := [-1.75, -1.15, -0.45, -0.27, -0.09, 0.09, 0.27, 0.45, 1.15, 1.75]
	var rise := [0.01, 0.045, 0.060, 0.012, 0.045, 0.045, 0.012, 0.060, 0.045, 0.01]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base := 0
	for k in 3:
		var n := int(SledTrails.length(k) / SledTrails.STEP)
		for i in n + 1:
			var l := i * SledTrails.STEP
			for j in over.size():
				var p := SledTrails.at(k, l, over[j])
				var up := maxf(top(p), maxf(top(SledTrails.at(k, l - 0.35, over[j])), top(SledTrails.at(k, l + 0.35, over[j]))))   # no ground through it
				st.set_uv(Vector2(over[j] * 0.5, l * 0.5))
				var tone: float = [0.97, 0.93, 0.93, 0.74, 0.88, 0.88, 0.74, 0.93, 0.93, 0.97][j] + (rng.randf_range(-0.07, 0.03) if j in [4, 5] else 0.0)   # the runners' grooves, and the paws' scuffs between
				st.set_color(Color(tone * 0.95, tone * 0.975, tone * 1.03, 0.0 if j in [0, 9] else 1.0))
				st.add_vertex(Vector3(p.x, up + rise[j] + 0.006 * k, p.y))
			if i > 0:
				for j in over.size() - 1:
					var a := base + (i - 1) * over.size() + j
					var b := a + over.size()
					for v in [a, b, a + 1, a + 1, b, b + 1]:
						st.add_index(v)
		base += (n + 1) * over.size()
	st.generate_normals()
	st.generate_tangents()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "SledTrail"
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # its edges fade into the deep snow
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED   # out and home lie over each other by the yard
	mat.albedo_color = Color(0.86, 0.90, 0.97)
	mat.roughness = 0.95
	mat.normal_enabled = true
	mat.normal_scale = 0.35
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 5.0
	tex.width = 256
	tex.height = 256
	mat.normal_texture = tex
	var mi := MeshInstance3D.new()
	mi.name = "SledTrail"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Groves along the trails: the snowfield was bare.
func _pines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var spots := {1: [], 2: [], 3: [], 4: []}
	var taken: Array[Vector2] = []
	for i in 46:
		var k := rng.randi() % 3
		var c := SledTrails.at(k, rng.randf_range(104.0, SledTrails.length(k) - 104.0), rng.randf_range(8.0, 24.0) * (1.0 if rng.randf() < 0.5 else -1.0))
		for j in rng.randi_range(2, 6):
			var p := c + Vector2(rng.randfn(0.0, 4.5), rng.randfn(0.0, 4.5))
			if p.x < 292.0 or SledTrails.near(Vector3(p.x, 0, p.y)) or taken.any(func(q): return q.distance_to(p) < 3.4) or is_nan(ground.height(p.x, p.y)):
				continue
			taken.append(p)
			spots[1 + rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.35)), on(p, -0.2)))
	var wood := Node3D.new()
	wood.name = "Pines"
	add_child(wood)
	Pines.plant(wood, spots, Callable(), 120.0)


# ---------------------------------------------------------------- opening it (in the tree)

func open() -> void:
	add_to_group("kennel")
	sled.rig()
	_folk = {"rig": {}, "t": 0.0, "i": 0, "xf": Transform3D(Basis(Vector3.UP, 0.15), on(MUSHER))}
	for k in 3:
		_use(_places[k].origin + Vector3(0, 0.12, 0), 2.4, 0.22, _parcel_says.bind(k), take.bind(k))
	_use(on(MUSHER) + Vector3(0, 1.25, 0), 2.3, 0.45, func(): return "" if _folk.rig.is_empty() else "E: talk to Solveig", _talk)
	_use(on(BOARD) + Vector3(0, 1.3, 0), 3.0, 0.9, _board_says, func(): pass)
	for i in 4:
		var d := Husky.new(TEAM[i][1])
		d.name = TEAM[i][0]
		add_child(d)
		dogs.append(d)
		minds.append({"at": SPOTS[i * 2], "yaw": randf() * TAU, "to": SPOTS[i * 2], "do": ["sit", "lie", "stand", "sleep"][i], "t": 6.0 + i * 4.0, "v": 0.0})
		d.harness.visible = false
		var u := _use(Vector3(0, 0.62, 0.15), 1.9, 0.38, _dog_says.bind(i), stroke.bind(i))
		u.reparent(d, false)
	var house := find_child("Ken_house", false, false) as Node3D
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(1.0, 0.80, 0.48)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.68, 0.34)
	for mi: MeshInstance3D in house.find_children("*Glow*", "MeshInstance3D", true, false):
		mi.material_override = _glow
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at := house.find_child("LampAt", true, false) as Node3D
	_lamps.append(Fair.lamp(house, house.to_local(at.global_position) + Vector3(0, 0, 0.25), 2.2, 9.0))
	_lamps.append(Fair.lamp(house, Vector3(-1.3, 1.7, 2.9), 0.9, 7.0))
	var args := OS.get_cmdline_user_args()
	if "--kennel-shots" in args:
		var qa: Node = load("res://tools/kennel_shots.gd").new()
		qa.dir = args[args.find("--kennel-shots") + 1]
		add_child(qa)


func _use(at: Vector3, r: float, pick: float, says: Callable, act: Callable) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = r
	u.pick_radius = pick
	u.label = func(): return "" if GameState.ui_open or sled.riding else says.call()
	u.used.connect(func(_p): if u.label.call().begins_with("E: "): act.call())
	add_child(u)
	return u


func _board_says() -> String:
	for k in 3:
		if not is_open(k):
			var more: int = SledTrails.AFTER[k] - int(book().parcels)
			return "%d more parcel%s to open the trail to %s" % [more, "" if more == 1 else "s", SledTrails.NAMES[k]]
	return "All three trails are open"


func _parcel_says(k: int) -> String:
	if loaded >= 0 or sent(k):
		return ""
	if not is_open(k):
		var more: int = SledTrails.AFTER[k] - int(book().parcels)
		return "For %s. That trail opens after %d more parcel%s" % [SledTrails.NAMES[k], more, "" if more == 1 else "s"]
	return "E: load the parcel for %s, %d coins" % [SledTrails.NAMES[k], SledTrails.PAY[k]]


## The parcel goes onto the sled, and the dogs run to their places in front of it.
func take(k: int) -> void:
	if loaded >= 0 or sent(k) or not is_open(k):
		return
	loaded = k
	sled.home(k)
	var n: Node3D = parcels[k]
	var to := sled.global_transform * sled.load_at
	PatHand.pat(Fair.player(self), HandMove.world(func(): return Transform3D(Basis(), n.global_position + Vector3.UP * 0.2)))
	var tw := create_tween()
	tw.tween_method(func(t: float): n.transform = _places[k].interpolate_with(to, t).translated(Vector3.UP * sin(t * PI) * 0.7), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		n.transform = to
		Sfx.play("thud", n.global_position, 0.5))
	Sfx.play("husky_eager", sled.global_position, 1.0)
	for m in minds:
		m.do = "hitch"


func hitched() -> bool:
	return loaded >= 0 and minds.all(func(m): return m.do == "ready")


func _talk() -> void:
	var say: String = TALK[_folk.i % TALK.size()]
	if int(book().bond) >= FRIEND and not GameState.g.husky.get("told", false):
		GameState.g.husky["told"] = true
		say = "Aila likes you. She slips out some nights, and I think I know whose fire she's after."
	else:
		_folk.i += 1
	_say("Solveig Dahl", "Runs the husky kennel", say)


func _dog_says(i: int) -> String:
	return "" if minds[i].do in ["hitch", "ready", "run"] else "E: stroke %s" % TEAM[i][0]


func stroke(i: int) -> void:
	var d := dogs[i]
	PatHand.pat(Fair.player(self), HandMove.world(d.crown))
	minds[i].do = "sit" if minds[i].do != "sleep" else "lie"
	minds[i].t = 7.0
	minds[i]["joy"] = 4.0
	Sfx.play("husky_bark", d.global_position, 0.7)
	if i == 0:
		pet_aila()


## Once a day it brings her closer.
static func pet_aila() -> void:
	var h := book()
	if int(h.get("pet", -1)) != today():
		h.pet = today()
		befriend(1)


static func befriend(n: int) -> void:
	var h := book()
	var was := int(h.bond)
	h.bond = was + n
	if was < FRIEND and h.bond >= FRIEND:
		GameState.get_tree().call_group("hud", "note", "Aila is fond of you. Some nights she'll come by the cabin.")
	GameState.save_game()


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	var p := Fair.player(self)
	if p == null or dogs.is_empty():
		return
	dt = minf(dt, 0.1)
	_t += dt
	var h := NightClock.sky_hour()
	var dusk := Fair.dusk(h)
	_glow.emission_energy_multiplier = lerpf(0.25, 1.9, dusk)
	for l: OmniLight3D in _lamps:
		l.light_energy = float(l.get_meta("full")) * dusk
		l.visible = dusk > 0.01
	var near := p.global_position.distance_to(on(MUSHER)) < NEAR_M
	for k in 3:
		parcels[k].visible = (loaded == k and not sled.given) or (loaded != k and not sent(k))
	if near:
		_solveig(dt, p.global_position)
	elif not _folk.rig.is_empty():
		_folk.rig.root.visible = false
	for i in 4:
		dogs[i].visible = near or sled.riding
		if dogs[i].visible and minds[i].do != "run":
			_live(i, dt, p.global_position)
	if near and not sled.riding:
		_bark -= dt
		if _bark < 0.0:
			_bark = randf_range(9.0, 22.0)
			Sfx.play("husky_bark" if randf() < 0.8 else "husky_howl", dogs[randi() % 4].global_position, 0.5)


func _solveig(dt: float, at: Vector3) -> void:
	if _folk.rig.is_empty():
		if Guest.warmed:
			_folk.rig = _person({"tripo": "musher"}, false)
		return
	var r: Dictionary = _folk.rig
	r.root.visible = true
	_folk.t += dt
	var xf: Transform3D = _folk.xf
	var fwd := xf.basis.z
	var to := (at - xf.origin) * Vector3(1, 0, 1)
	var want := clampf(fwd.signed_angle_to(to, Vector3.UP), -1.1, 1.1) if to.length() < 6.0 and to.length() > 0.3 else 0.35 * sin(_folk.t * 0.23)
	_folk["yaw"] = lerpf(_folk.get("yaw", 0.0), want, 1.0 - exp(-dt * 4.0))
	(r.head as Node3D).rotation.y = _folk.yaw * 0.6
	_face(r, xf.origin, fwd.rotated(Vector3.UP, _folk.yaw * 0.4))
	var coil := smoothstep(0.2, 0.6, sin(_folk.t * 0.4))   # now and then she rubs her mittens warm
	_pose(r, [0.0, 0.0], [0.0, 0.0], [lerpf(-0.10, -0.75, coil), lerpf(-0.10, -0.75, coil)], [lerpf(-0.25, -1.25 + 0.15 * sin(_folk.t * 8.0), coil), lerpf(-0.25, -1.25 - 0.15 * sin(_folk.t * 8.0), coil)])
	_plant(r, xf.origin.y)


## A dog about the yard: it strolls, sits, lies down, sleeps; called to the sled it runs there and leans into its harness.
func _live(i: int, dt: float, keeper: Vector3) -> void:
	var m: Dictionary = minds[i]
	var d := dogs[i]
	m.t -= dt
	m["joy"] = maxf(0.0, m.get("joy", 0.0) - dt)
	var here := Vector3(m.at.x, d.position.y, m.at.y)
	var close := here.distance_to(keeper) < 4.5
	var eyes := keeper + Vector3.UP * 1.5 if close else Vector3.INF
	if m.do in ["hitch", "walk"]:
		var goal: Vector2 = sled.place_of(i) if m.do == "hitch" else m.to
		if _walk(m, goal, 3.6 if m.do == "hitch" else 1.1, dt):
			if m.do == "hitch":
				var w := SledTrails.way(loaded, sled.l + 3.0)
				m.yaw = rotate_toward(m.yaw, atan2(w.x, w.y), dt * 6.0)
				if absf(angle_difference(m.yaw, atan2(w.x, w.y))) < 0.05:
					m.do = "ready"
					d.harness.visible = true
			else:
				m.do = ["sit", "lie", "stand", "sleep"][randi() % 4]
				m.t = randf_range(8.0, 24.0)
		d.go(m.v, dt, eyes)
	elif m.do == "ready":
		d.rest("pull", dt, Vector3.INF, 1.0)
	else:
		if m.t < 0.0 and m.joy <= 0.0:
			if close and m.do != "sleep" and i != 1:   # a visitor is more interesting
				m.do = "sit"
				m.t = randf_range(4.0, 8.0)
			else:
				var free := SPOTS.filter(func(s): return s.distance_to(m.at) > 1.5 and minds.all(func(o): return o == m or (o.to as Vector2).distance_to(s) > 1.3) and s.distance_to(Vector2(keeper.x, keeper.z)) > 1.2)
				m.to = free.pick_random() if not free.is_empty() else m.at
				m.do = "walk"
		if close and m.do in ["sit", "stand"]:
			m.yaw = lerp_angle(m.yaw, atan2(keeper.x - m.at.x, keeper.z - m.at.y), 1.0 - exp(-dt * 2.0))
		d.rest(m.do, dt, eyes, 1.0 if m.joy > 0.0 else 0.7 if close else 0.25)
	stand(d, m.at, m.yaw, dt)


func _walk(m: Dictionary, to: Vector2, speed: float, dt: float) -> bool:
	var d: Vector2 = to - m.at
	if d.length() < 0.06:
		m.v = 0.0
		return true
	var want := atan2(d.x, d.y)
	m.yaw = rotate_toward(m.yaw, want, dt * 5.0)
	m.v = move_toward(m.v, minf(speed, d.length() * 3.0 + 0.15) * clampf(cos(angle_difference(m.yaw, want)), 0.08, 1.0), dt * 6.0)
	m.at = m.at.move_toward(to, m.v * dt)
	return false


## Sets a dog on the snow, along its slope.
func stand(d: Husky, at: Vector2, yaw: float, dt: float) -> void:
	var f := Vector2(sin(yaw), cos(yaw)) * 0.3
	var slope := atan2(top(at - f) - top(at + f), 0.6)
	d.position = Vector3(at.x, top(at) + (0.045 if SledTrails.off(at) < 1.75 else 0.0), at.y)
	d.rotation = Vector3(lerpf(d.rotation.x, slope, 1.0 - exp(-dt * 8.0)) if dt > 0.0 else slope, yaw, 0)


## The run is over: the harness comes off and the yard is theirs again.
func back() -> void:
	loaded = -1
	for i in 4:
		minds[i].merge({"at": Vector2(dogs[i].position.x, dogs[i].position.z), "yaw": dogs[i].rotation.y, "do": "walk", "to": SPOTS[i * 2], "v": 0.0}, true)
		dogs[i].harness.visible = false
	for k in 3:
		parcels[k].transform = _places[k]
