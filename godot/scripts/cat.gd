class_name Cat
extends Node3D
## Biscuit (1.0 "Biscuit: a small low-poly cat with a mind of her own", CAT, catBrain, catDecide, catHelper, petCat, kittens).
## A child of the inn, so every position is in the 1.0 cabin's coordinates. She sleeps, wakes, stretches, picks a spot by her
## needs (energy, hunger, company) and the night (fire, soup, a knock), finds her way round furniture and people on a floor grid
## (route), hops up to the bed, window and rocker, sits by guests, follows you, rubs your legs, climbs in your lap, does the
## zoomies, and brings you finds. E pets her; hold E to pick her up (the timing bar), E on a guest introduces her. Her body
## is cat_rig.gd, the kittens are kittens.gd. She writes `GameState.n.cat_pos` (world) every frame for Guests.
## shortcut: no meow/purr sounds (audio PR), no
## "Quests.event("pet")` yet (quests.gd lands in PR 12: the TODO is in `petted()`), kittens come from `GameState.g.kittens`
## (the night-flow PR sets it on night 13) and `sync_kittens()` makes them.

const HUB := Vector3(.2, 0, .45)
const BOUNDS := Rect2(-3.62, -2.45, 7.24, 5.3)
const WP := [Vector3(.2, 0, .45), Vector3(1.25, 0, 1.55), Vector3(-.9, 0, 1.2), Vector3(2.25, 0, -.1), Vector3(-.45, 0, .1),
	Vector3(2.45, 0, .55), Vector3(-2.6, 0, .35), Vector3(0, 0, -1.4)]
const BASKET_AT := Vector3(2.62, 0, -2.47)   ## Decor_catbasket (InnDress.PLACES), between the stove and the gramophone
const BASKET_YAW := -.5
const DOOR_LOOK := Vector3(1.75, .9, 3.0)
const GRACE := .22     ## hold E: nothing shows for this long (a tap pets her)
## In your arms: where she is from your eyes (right, up, back), then the two mittens in her own space (x: her nose, to your left;
## z: away from you): the middle of the palm, the way the fingers point, the way the back of the hand faces.
const ARMS_AT := Vector3(.09, -.59, -.12)
const ARMS_TURN := .5   ## rad her nose points away from you, so her bottom is tucked in under your right arm
const CRADLE := [
	{"at": Vector3(-.01, .20, .11), "fingers": Vector3(1, -.25, .15), "back": Vector3(0, .35, 1)},   # the right comes over her hip, nearly straight, and holds her to you by her far side
	{"at": Vector3(.05, -.002, -.035), "fingers": Vector3(-.5, .12, .8), "back": Vector3(0, -1, -.2)},   # the left is under her chest
]
const SHOULDER := Vector3(.36, -.16, .44)   ## your right one, from your eyes: far enough back that the sleeve's end is out of view looking straight down
## On your left shoulder (G): where she is from your eyes, in the way you face, and how far her nose turns in towards your cheek.
const PERCH_AT := Vector3(-.42, -.42, -.26)
const PERCH_TURN := -.35
const PERCH_SCALE := .76
const HOLD := .75      ## ... then the bar fills and she is lifted
const PAT := {"stand": Vector3(0.02, 0.36, 0), "sit": Vector3(0.07, 0.44, 0), "loaf": Vector3(0.0, 0.27, 0), "sleep": Vector3(0.0, 0.24, 0), "crouch": Vector3(0.0, 0.29, 0)}   ## where the hand pats her
const PET_LINES := [" purrs.", " leans into your hand.", " slow blinks.", " stretches a paw."]

const BOND := [.3, .55, .8]    ## g.trust at which she warms to you, is a friend, is family (bond() counts them)
const BOND_LINES := [" is getting used to you.",
	" is your friend now.",
	" thinks you're family."]
const FOND := .5               ## opinion(): at or over this a guest is a favourite ...
const DOUBT := -.25            ## ... at or under this she keeps her distance
const TRAIT_PULL := {"shy": .35, "sleepy": .3, "cheerful": .2, "curious": .1, "romantic": .1, "chatty": -.1, "grumpy": -.35}

var rig: CatRig
var kittens: Kittens
var toy: CatToy
var gift: CatGift
var play := 0                   ## how many more times she will bat the mouse this round
var usable: Usable
var pose := "sleep"
var path: Array = []            ## [{p: Vector3, hop: bool, small: bool}]
var hop := {}                   ## {from, to, t, prep, air, arc} while she is in the air
var timer := 20.0
var spot := "rug"
var face := .6
var pet_t := 0.0
var meow_t := 8.0
var following := false
var energy := .45
var hunger := .3
var social := .5
var speed := 0.0
var max_sp := .75
var act := ""
var act_t := 0.0
var act_d := 1.0
var next_ := ""
var dyn := {}                   ## what she does on arriving at a free spot
var idle_t := 4.0
var look_to = null              ## null, "player", a Guest or a Vector3 (cabin space)
var look_t := 2.0
var mood := "calm"
var mood_t := 0.0
var mouth_t := 0.0
var pets: Array = []
var follow_t := 0.0
var land := 0.0
var was_outside := false
var _snowed := -99.0   ## when a snowball last brought her to the window
var greet_t := 0.0
var knock_seen := false
var guest_last = null
var rub_a := 0.0
var rub_dir := 1.0
var rubbing := false
var follow_route := false
var wag_boost := 0.0
var carried := false
var perched := false            ## ... on your shoulder (then `carried` is true too, but your hands are your own)
var _nuzzle := 20.0             ## s until she rubs her cheek on yours
var _hands_were_free := false
var aloft := false              ## off the floor by somebody else's doing (cat_rig.gd: no paw reaches for it): on the way down out of your arms, or carried by LostCat
var _lift_t := 0.0              ## s since you reached for her
var _lift_from := Transform3D() ## where she was then, in the world
var _knelt := false              ## you went down for her by yourself (CatHold.kneel)
var _set_t := -1.0              ## s since you began to set her down (-1: nobody is): she is where she goes at once, and only drawn on the way
var _set_from := Transform3D()  ## how you held her then, from your eyes
var _arms: Array = []           ## CatHold: your two arms round her while she is carried
var pet_count := 0
var last_trust := -99.0
var chat_t := 0.0
var fire_warned := false
var pot_warned := false
var _hold := -1.0               ## seconds E has been held on her, or -1
var _blk := PackedByteArray()   ## 0.1 m grid of floor she cannot stand on, built from the physics world
var _grid_key := ""
var _left := INF                ## the nearest she has come to the next point of her path, and for how long she has got no nearer
var _held := 0.0
var _nav: AStarGrid2D           ## the same grid, for finding her way (route)
var _rng := RandomNumberGenerator.new()
var _shadow: MeshInstance3D
var _lick = null                ## the kitten she is washing
var _nook = null                ## where she hides from a bad storm
var _fish := -1                 ## g.fish.total as she last smelled it
var _bar: CatMeter
var _fx: Array = []             ## hearts and z's drifting up: [{n: Node3D, v: Vector3, life: float}]
var _zt := 2.0
var _clock := 0.0
static var _heart_tex: ImageTexture


func _init() -> void:
	name = "Cat"


func _ready() -> void:
	_rng.randomize()
	rig = CatRig.new()
	add_child(rig.root)
	_shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(.62, .38)
	q.orientation = PlaneMesh.FACE_Y
	_shadow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _blob_tex()
	m.render_priority = 1
	_shadow.material_override = m
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_shadow.top_level = true
	usable = Usable.new()
	usable.position = Vector3(0, .25, 0)
	usable.radius = 1.7
	usable.pick_radius = .4
	usable.label = _prompt
	usable.hold = true   # a tap pets, a hold picks up
	usable.used.connect(func(_p): press())
	add_child(usable)
	var cl := CanvasLayer.new()
	cl.layer = 3
	add_child(cl)
	_bar = CatMeter.new()   # 1.0 #mgMeter
	PixelHud.rimmed(cl).add_child(_bar)
	kittens = Kittens.new(self)
	add_child(kittens)
	toy = CatToy.new(self)
	add_child(toy)
	gift = CatGift.new(self)
	add_child(gift)
	place_cat()
	add_to_group("cat")
	var args := OS.get_cmdline_user_args()
	if "--cat-shots" in args:   # dev: close-ups of her poses, see README
		var shots: Node = load("res://tools/cat_shots.gd").new()
		shots.dir = args[args.find("--cat-shots") + 1]
		add_child(shots)
	if "--cat-motion" in args:   # dev: frame strips of each animation, see README
		var mo: Node = load("res://tools/cat_motion.gd").new()
		mo.dir = args[args.find("--cat-motion") + 1]
		add_child(mo)
	if "--cat-film" in args:   # dev: the same as film, see README
		var film: Node = load("res://tools/cat_film.gd").new()
		film.dir = args[args.find("--cat-film") + 1]
		add_child(film)



static func _blob_tex() -> GradientTexture2D:
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, .55))
	gr.set_color(1, Color(0, 0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(1, .5)
	t.width = 64
	t.height = 64
	return t


# ---------------------------------------------------------------- the world around her

var n: Dictionary:
	get: return GameState.n

var g: Dictionary:
	get: return GameState.g


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func player_local() -> Vector3:
	var p := _player()
	return get_parent().to_local(p.global_position) if p else Vector3(0, 0, 9)


func inside() -> bool:
	var v := player_local()
	return v.x > -4.0 and v.x < 4.0 and v.z > -3.0 and v.z < 3.0


func dist_player() -> float:
	var v := player_local()
	return Vector2(v.x - position.x, v.z - position.z).length()


func busy() -> bool:
	return not path.is_empty() or not hop.is_empty() or following or act != ""


func awake() -> bool:
	return pose != "sleep"


func guests() -> Array:
	return get_tree().get_nodes_in_group("guests").filter(func(x): return x.has_method("pending"))


func gpos(x) -> Vector3:
	return get_parent().to_local(x.global_position)


## Guests who are seated and awake (1.0: sitting or fed, not lying down).
func seated_guests() -> Array:
	return guests().filter(func(x): return x.state in ["sitting", "fed"] and not x.get("lying") and x.is_inside_tree())


func any_knocking() -> bool:
	return guests().any(func(x): return x.state == "knocking")


func wants_cat() -> bool:
	return seated_guests().any(func(x): return x.pending().has("cat"))


func toast(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func cat_name() -> String:
	return String(g.get("catName", "Biscuit"))


var _row := 0   ## of the grid being built

## `us` > 0: some of it for now. False while there is more to do.
func _grid_build(us := 0) -> bool:
	var t0 := Time.get_ticks_usec()
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = .12
	q.shape = s
	q.collision_mask = 0xFFFFFFFF
	var pl := _player()
	if pl:
		q.exclude = [pl.get_rid()]
	var w := int(ceil(BOUNDS.size.x / .1)) + 1
	var h := int(ceil(BOUNDS.size.y / .1)) + 1
	_blk.resize(w * h)
	for iz in range(_row, h):
		if us > 0 and Time.get_ticks_usec() - t0 > us:
			_row = iz
			return false
		for ix in w:
			q.transform = Transform3D(Basis.IDENTITY, get_parent().to_global(Vector3(BOUNDS.position.x + ix * .1, .3, BOUNDS.position.y + iz * .1)))
			_blk[iz * w + ix] = 1 if not space.intersect_shape(q, 1).is_empty() else 0
	_row = 0
	_grid_key = str(g.get("up", {}).keys())
	_nook = null
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(0, 0, w, h)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for iz in h:
		for ix in w:
			var c := Vector2i(ix, iz)
			if _blk[iz * w + ix] == 1:
				_nav.set_point_solid(c)
			elif _cell_blocked(BOUNDS.position.x + (ix - 1) * .1, BOUNDS.position.y + iz * .1) or _cell_blocked(BOUNDS.position.x + (ix + 1) * .1, BOUNDS.position.y + iz * .1) \
					or _cell_blocked(BOUNDS.position.x + ix * .1, BOUNDS.position.y + (iz - 1) * .1) or _cell_blocked(BOUNDS.position.x + ix * .1, BOUNDS.position.y + (iz + 1) * .1):
				_nav.set_point_weight_scale(c, 2.5)   # she keeps a paw's width off the furniture when there is room
	return true


func _cell_blocked(x: float, z: float) -> bool:
	var w := int(ceil(BOUNDS.size.x / .1)) + 1
	var ix := roundi((x - BOUNDS.position.x) / .1)
	var iz := roundi((z - BOUNDS.position.y) / .1)
	return ix < 0 or iz < 0 or ix >= w or iz * w + ix >= _blk.size() or _blk[iz * w + ix] == 1


## Floor she can stand on: inside the cabin and clear of furniture by `m` metres (1.0 catFree).
func is_free(x: float, z: float, m := .15) -> bool:
	if not BOUNDS.has_point(Vector2(x, z)):
		return false
	if _blk.is_empty() or _grid_key != str(g.get("up", {}).keys()):
		_grid_build()
	var r := maxf(0.0, m - .12)
	var steps := int(ceil(r / .1))
	for dz in range(-steps, steps + 1):
		for dx in range(-steps, steps + 1):
			if Vector2(dx, dz).length() * .1 <= r + .05 and _cell_blocked(x + dx * .1, z + dz * .1):
				return false
	return true


## The ends may sit right against furniture (spots do); the stretch between must be clear.
func line_clear(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := int(ceil(d / .08))
	for i in range(1, steps):
		var s := float(i) / steps * d
		if s < .18 or d - s < .18:
			continue
		var f := float(i) / steps
		if not is_free(a.x + (b.x - a.x) * f, a.z + (b.z - a.z) * f):
			return false
	return true


## People she walks round: guests on their feet on the cabin floor, in cabin space.
func _standing() -> Array:
	var out: Array = []
	for x in guests():
		if x.is_inside_tree() and x.state != "none" and not x.get("lying") and absf(gpos(x).y) < .3 and BOUNDS.has_point(Vector2(gpos(x).x, gpos(x).z)):
			out.append(gpos(x))
	return out


## Everyone she must not walk into: [where, how near she may come].
func _folk() -> Array:
	var out: Array = [[player_local(), .5]] if inside() else []
	for p in _standing():
		out.append([p, .36])
	return out


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi((p.x - BOUNDS.position.x) / .1), 0, _nav.region.size.x - 1), clampi(roundi((p.z - BOUNDS.position.y) / .1), 0, _nav.region.size.y - 1))


## The walkable cell nearest to `c` (her spots may sit right against furniture).
func _open_cell(c: Vector2i) -> Vector2i:
	if not _nav.is_point_solid(c):
		return c
	var best := c
	var bd := 1e9
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var q := c + Vector2i(dx, dy)
			if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q) and Vector2(dx, dy).length() < bd:
				bd = Vector2(dx, dy).length()
				best = q
	return best


## The way from one floor point to another round the furniture and anyone standing about: an A* over the floor grid, then
## pulled straight wherever the line between two of its points is clear. Always ends at `to`.
func route(from: Vector3, to: Vector3) -> Array:
	is_free(0.0, 0.0)   # the grid is built, and up to date
	var people := _standing().filter(func(p): return minf(Vector2(p.x - from.x, p.z - from.z).length(), Vector2(p.x - to.x, p.z - to.z).length()) > .4)
	var clear := func(a: Vector3, b: Vector3) -> bool:
		return line_clear(a, b) and people.all(func(p): return Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(Vector2(p.x, p.z)) > .3)
	if clear.call(from, to):
		return [to]
	var shut: Array[Vector2i] = []
	for p in people:
		var c := _cell(p)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var q := c + Vector2i(dx, dy)
				if Vector2(dx, dy).length() <= 3.2 and _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
					_nav.set_point_solid(q)
					shut.append(q)
	var ids := _nav.get_id_path(_open_cell(_cell(from)), _open_cell(_cell(to)), true)
	for q in shut:
		_nav.set_point_solid(q, false)
	var pts: Array = [from]
	for q in ids:
		pts.append(Vector3(BOUNDS.position.x + q.x * .1, 0, BOUNDS.position.y + q.y * .1))
	pts.append(to)
	var out: Array = []
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not clear.call(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


## A free patch of floor beside someone, reachable, closest to her, and not under anyone's feet. Null when there is none.
func spot_near(x: float, z: float, rs := [.6, .75, .9]) -> Variant:
	var best = null
	var bd := 1e9
	var me := Vector3(position.x, 0, position.z)
	var folk := _folk()
	for r in rs:
		for i in 16:
			var a := i / 16.0 * TAU
			var p := Vector3(x + cos(a) * r, 0, z + sin(a) * r)
			if not is_free(p.x, p.z, .18) or folk.any(func(f): return Vector2(p.x - f[0].x, p.z - f[0].z).length() < f[1]):
				continue
			var d := me.distance_to(p) + (0.0 if line_clear(me, p) else 1.5)
			if d < bd:
				bd = d
				best = p
	return best


func plan(dest: Vector3, approach = null) -> Array:
	var out: Array = []
	var from := Vector3(position.x, 0, position.z)
	if position.y > .08:   # down off the bed or the sill, or out of her basket, first
		var here: Dictionary = spots().get(spot, {})
		var a = here.approach if here.has("approach") else spot_near(position.x, position.z, [.5, .7])
		if a == null:
			a = HUB
		out.append({"p": a, "hop": true})
		from = a
	for p in route(from, approach if approach != null else dest):
		out.append({"p": p})
	if approach != null:
		out.append({"p": dest, "hop": true})
	return out


func fire_face(x: float, z: float) -> float:
	return atan2(-(-2.3 - z), 0.0 - x)


## 1.0 CAT_SPOTS: where she likes to be, and how much she wants to be there right now.
func spots() -> Dictionary:
	var fire := float(n.get("fire", 70.0))
	var cot := GameState.has_up("cot")
	var bench := GameState.has_up("bench")
	return {
		"chair": {"p": Vector3(1.20, .50, -.67), "approach": Vector3(.80, 0, -1.25), "pose": "sleep", "face": 2.15, "w": 0.0 if seat_taken(0) else 1.4},
		"cot": {"p": Vector3(-3.50, .415, .30) if cot else Vector3(-3.61, .325, -.21), "approach": Vector3(-2.85, 0, .30 if cot else -.16), "pose": "sleep", "face": -.5,
			"w": 0.0 if cot and seat_taken(1) else 1.0},   # a pouf until the cot is bought
		"wool": {"p": Vector3(-2.62, .515, 2.58) if bench else Vector3(-2.77, .27, 2.69), "approach": Vector3(-2.62, 0, 2.05), "pose": "sleep", "face": .9, "w": 1.2},   # the basket of wool, then that end of the window seat: a guest sits at the other
		"quilts": {"p": Vector3(.34, .815, 2.69), "approach": Vector3(.38, 0, 2.1), "pose": "sleep", "face": .25, "w": 1.2 if GameState.has_up("quilts") else 0.0},
		"rug": {"p": Vector3(-.2, 0, -1.25), "pose": "sleep", "face": .6, "w": 3.0 if fire > 30.0 else 0.0},
		"bed": {"p": Vector3(3.25, .64, .55), "approach": Vector3(2.45, 0, .55), "pose": "sleep", "face": 2.3, "w": 4.0 if fire < 30.0 else 1.2},
		"window": {"p": Vector3(-3.87, 1.01, .35), "approach": Vector3(-3.2, 0, .35), "pose": "sit", "face": PI / 2.0, "w": 1.3},
		"plant": {"p": Vector3(2.4, 0, 1.9), "pose": "sit", "face": -.75, "w": 1.3},
		"rocker": {"p": Vector3(-1.25, .5, -.6), "approach": Vector3(-.62, 0, .05), "pose": "sleep", "face": fire_face(-1.25, -.6), "w": .8},
		"pot": {"p": Vector3(.62, 0, -1.72), "pose": "sit", "face": 1.86, "w": 4.0 if str(n.get("pot", "")) in ["cooking", "ready"] else 0.0},
		"mat": {"p": Vector3(1.75, 0, 2.3), "pose": "sit", "face": -1.2, "w": 12.0 if any_knocking() else (5.0 if (bond() >= 2 and not inside()) else 0.0)},
		"catbed": {"p": BASKET_AT + Vector3(0, .125, .02).rotated(Vector3.UP, BASKET_YAW), "approach": BASKET_AT + Vector3(-.40, 0, .47), "pose": "sleep", "face": BASKET_YAW, "w": 5.0 if GameState.has_up("catbed") else 0.0},
	}


## Somebody has that seat (Guests.SEATS), or is on the way to it.
func seat_taken(i: int) -> bool:
	return guests().any(func(x): return x.seat == i and x.state in ["knocking", "arriving", "sitting", "fed", "asleep"])


## Where she wakes at the start of a night: the catbed when you own it, else the rug by a warm fire or the bed.
func place_cat() -> void:
	var sp := "catbed" if GameState.has_up("catbed") else ("rug" if float(n.get("fire", 70.0)) > 30.0 else "bed")
	var m := mind()
	if int(m.get("night", 0)) != int(g.get("night", 1)):   # habits fade a little each night she does not keep them
		m.night = int(g.get("night", 1))
		for k in m.spots:
			m.spots[k] = float(m.spots[k]) * .93
	for k in ["rug", "bed", "rocker", "chair", "cot", "wool", "quilts"]:   # unless she has a favourite place to sleep
		if habit(k) > maxf(.4, habit(sp)) and float(spots()[k].w) > 0.0:
			sp = k
	var s: Dictionary = spots()[sp]
	position = s.p
	face = s.face
	rotation.y = face
	_end_set()
	if carried:
		_free_hands()
	rig.root.scale = Vector3.ONE
	spot = sp
	pose = "sleep"
	path = []
	hop = {}
	timer = 25.0 + _rng.randf() * 20.0
	following = false
	act = ""
	next_ = ""
	dyn = {}
	speed = 0.0
	energy = .45
	mood = "calm"
	knock_seen = false
	play = 0
	if toy:
		toy.home()
	if gift:
		gift.clear()
	_publish()


func go_to(spot_name: String) -> void:
	var s: Dictionary = spots().get(spot_name, {})
	if s.is_empty():
		return
	follow_route = false   # a way she was following you by is over: this arrival counts
	path = plan(s.p, s.get("approach"))
	spot = spot_name
	dyn = {}
	following = false
	pose = "stand"
	act = ""
	max_sp = 1.25 if spot_name in ["mat", "pot"] else .75


func go_to_point(p: Vector3, d: Dictionary, sp := .75) -> void:
	follow_route = false
	path = plan(p)
	spot = "floor"
	dyn = d
	following = false
	pose = "stand"
	act = ""
	max_sp = sp


## You are getting into the bed she is on (BedClimb): she hops over to its foot, on the far side, and settles there again.
func make_room() -> void:
	if carried or position.y < .4 or Vector2(position.x - 3.35, position.z - .55).length() > 1.2 or not hop.is_empty():
		return
	path = []
	following = false
	dyn = {"pose": "sleep", "face": 2.3, "timer": 60.0}   # curled up as she lands: the rest of her stands still for the cinematic
	act = ""
	spot = "bed"
	hop = {"from": position, "to": Vector3(3.66, .68, 1.08), "t": 0.0, "prep": .26, "air": .42, "arc": .2}


## 2.0 (porch_snow.gd's ALL CLEAR): she pads to the mat by the door and sits looking out at the clean porch.
func admire_porch() -> void:
	if carried or not is_visible_in_tree():
		return
	go_to("mat")
	toast(cat_name() + " admires the clean porch.")


func follow() -> void:
	path = plan(Vector3(position.x, 0, position.z)).slice(0, 1) if position.y > .08 else []
	follow_route = false
	spot = "player"
	dyn = {}
	following = true
	follow_t = 15.0 + _rng.randf() * 12.0
	pose = "stand"
	act = ""


func do_act(nm: String, dur: float) -> void:
	act = nm
	act_t = 0.0
	act_d = dur
	if nm in ["yawn", "knead"]:
		Sfx.play("cat_" + nm, global_position + Vector3(0, .2, 0), 1.0, 1.0, "SFX", 3.0)


func meow(kind := "") -> void:
	var k := kind
	if k == "":
		k = "mrrp" if _rng.randf() < .25 else ("long" if _rng.randf() < .2 else "meow")
	mouth_t = 1.0 if k == "long" else (.3 if k == "mrrp" else .6)
	Sfx.play("meow_long" if k == "long" else k, global_position + Vector3(0, 0.2, 0), 1.5, 1.0, "SFX", 10.0)   # 2.0: from where she is; a wide unit size keeps her as loud as 1.0's flat voice across the room


func hint(key: String, text: String) -> void:
	var h: Dictionary = g.hints if g.get("hints") is Dictionary else {}
	if h.has(key):
		return
	h[key] = 1
	g.hints = h
	get_tree().create_timer(1.4).timeout.connect(func(): toast(text))


# ---------------------------------------------------------------- how she feels about you, the guests and her spots

## What she remembers, in the save: `guests` ("key name" -> how far they have won her round), `spots` (habits, 0..1), the
## highest `bond` you were told about and the `night` her habits last faded.
static func mind() -> Dictionary:
	if not (GameState.g.get("catMind") is Dictionary):
		GameState.g["catMind"] = {"guests": {}, "spots": {}, "bond": 0, "night": 0}
	return GameState.g.catMind


## 0 wary, 1 warming, 2 a friend, 3 family.
func bond() -> int:
	var t := float(g.get("trust", .2))
	return BOND.filter(func(b): return t >= b).size()


static func _who(d: Dictionary) -> String:
	return "%s %s" % [d.get("key", ""), d.get("name", "")]


## What she makes of a guest, -1..1, the same every time she meets them: their nature, a whim of her own, and what she
## remembers. Only made-up grown-ups who do not love cats can be doubted. Guests.guest_helps makes her right about people.
static func opinion(d: Dictionary) -> float:
	if d.get("key", "") == "pip":   # she was Pip's cat once
		return 1.0
	var who := _who(d)
	var o := (absi(who.hash()) % 1000) / 1000.0 - .5 + float(TRAIT_PULL.get(d.get("trait"), 0.0)) + float(mind().guests.get(who, 0.0))
	if d.get("catLover", false):
		o += .35
	if d.get("catLover", false) or d.get("kid", false) or not String(d.get("key", "")).trim_prefix("g").is_valid_int():
		o = maxf(o, .1)
	return clampf(o, -1.0, 1.0)


## She has spent time with a guest: she will remember it when they come back.
func warm_to(x, amount: float) -> void:
	var seen: Dictionary = mind().guests
	var who := _who(x.data)
	seen[who] = minf(1.0, float(seen.get(who, 0.0)) + amount)
	x.set_meta("cat_greeted", true)


func habit(k: String) -> float:
	return float(mind().spots.get(k, 0.0))


## Something nice happened where she is settled: she grows fonder of the spot.
func _like_spot(amount: float) -> void:
	if path.is_empty() and hop.is_empty() and spots().has(spot):
		mind().spots[spot] = minf(1.0, habit(spot) + amount)


## Tells you, once a save, that she has come to trust you more.
func _bond_news() -> void:
	var b := bond()
	if b > int(mind().get("bond", 0)):
		mind().bond = b
		mood = "happy"
		mood_t = 6.0
		toast(cat_name() + BOND_LINES[b - 1])


# ---------------------------------------------------------------- the room, the mouse and the kittens

## Audio plays a gust: in a calm she only turns an ear; in a storm it makes her jump, and in a bad one she hides.
func gust() -> void:
	if carried or not can_process():
		return
	rig.twitch(0)
	rig.twitch(1)
	if busy() or spot == "lap" or Fire.storm() < .55 or (pose == "sleep" and _rng.randf() < .6):
		return
	mood = "scared"
	mood_t = 5.0
	pose = "crouch"
	look_to = Vector3(-3.9, 1.4, .35)   # the window
	look_t = 3.0
	do_act("startle", 1.1)


## A mouse in the wall (AmbientLife), at `at` in the world: her ears go to it, and her eyes if she is awake and idle.
func hear(at: Vector3) -> void:
	if carried or not can_process():
		return
	rig.twitch(0)
	rig.twitch(1)
	if not busy() and pose != "sleep":
		look_to = (get_parent() as Node3D).to_local(at)
		look_t = 3.0


## Up against your boots if she trusts you and you are near, else the snuggest corner of the cabin.
func hide_from_storm() -> void:
	mood = "scared"
	mood_t = 20.0
	var pl := player_local()
	if bond() >= 2 and inside() and dist_player() < 4.0:
		var p = spot_near(pl.x, pl.z, [.55, .7, .85])
		if p != null:
			go_to_point(p, {"pose": "loaf", "face_at": pl, "timer": 25.0}, 1.8)
			hint("storm", cat_name() + " hides at your boots from the wind.")
			return
	var c = nook()
	if c != null:
		go_to_point(c, {"pose": "loaf", "face_at": HUB, "timer": 25.0}, 1.9)
		hint("storm", cat_name() + " hates this wind.")


## The open patch of floor, well away from the door, with the most furniture and wall close round it.
func nook() -> Variant:
	is_free(0.0, 0.0)
	if _nook == null:
		var top := 0
		var hub := _open_cell(_cell(HUB))
		for iz in range(1, int(BOUNDS.size.y / .2)):
			for ix in range(1, int(BOUNDS.size.x / .2)):
				var p := Vector3(BOUNDS.position.x + ix * .2, 0, BOUNDS.position.y + iz * .2)
				if p.distance_to(Vector3(DOOR_LOOK.x, 0, DOOR_LOOK.z)) < 3.0 or not is_free(p.x, p.z, .3):
					continue
				var walls := 0
				for a in 16:
					for r in [.4, .55, .7]:
						walls += int(_cell_blocked(p.x + cos(a * TAU / 16.0) * r, p.z + sin(a * TAU / 16.0) * r))
				if walls > top and not _nav.get_id_path(hub, _cell(p)).is_empty():
					top = walls
					_nook = p
	return _nook


## You tracked snow in: she has to find out what it does.
func bat_snow() -> bool:
	var p = spot_near(1.8, 2.2, [.4, .55, .7])
	if p == null:
		return false
	go_to_point(p, {"pose": "crouch", "face_at": Vector3(1.8, 0, 2.2), "timer": 5.0, "after": "bat"}, 1.2)
	mood = "play"
	mood_t = 8.0
	return true


## A snowball (snowballs.gd) landed at `at`: in here she runs to it and finds nothing to catch; out there she watches.
func snowball(at: Vector3, in_here: bool) -> void:
	if carried or not awake() or not hop.is_empty() or not can_process() or any_knocking() or energy < .15:
		return
	if not in_here:
		if spot != "window" and not busy() and _clock - _snowed > 40.0:
			_snowed = _clock
			go_to("window")
		return
	var p = spot_near(at.x, at.z, [.45, .6, .75])
	if p == null:
		return
	go_to_point(p, {"pose": "crouch", "face_at": at, "timer": 4.0, "pounce": true, "melted": true}, 2.0)
	mood = "play"
	mood_t = 8.0


## The mouse has landed: tossed by you, or knocked on by her own paw.
func chase(by_you := false) -> void:
	if by_you:
		play = 0
		if carried or any_knocking() or not hop.is_empty() or not can_process():
			return
		if energy < .15 or (pose == "sleep" and energy < .35):
			toast(cat_name() + " is too sleepy to play.")
			return
		play = 2 + _rng.randi() % 2
	if play == 0:
		return
	if pose == "sleep":
		pose = "sit"
	var p = spot_near(toy.at.x, toy.at.z, [.6, .75])
	if p == null:
		play = 0
		return
	go_to_point(p, {"pose": "crouch", "face_at": toy.at, "timer": 2.0, "pounce": true}, 2.0)
	mood = "play"
	mood_t = 8.0
	Sfx.play("cat_chirp" if by_you else "toy_scamper", global_position, 1.0, 1.0, "SFX", 3.0)


## She has had her fun: with a friend she brings it back, else she leaves it lying and has a wash.
func _play_done() -> void:
	play = 0
	energy = maxf(0.0, energy - .06)
	social = maxf(0.0, social - .2)
	if _clock - last_trust > 20.0:
		last_trust = _clock
		g.trust = minf(1.0, float(g.get("trust", .2)) + .04)
	var pl := player_local()
	var p = spot_near(pl.x, pl.z, [.7, .85, 1.0]) if inside() else null
	if p != null and (bond() >= 2 or (bond() == 1 and _rng.randf() < .4)):
		toy.st = "mouth"
		go_to_point(p, {"pose": "sit", "face_at": pl, "timer": 12.0, "fetch": true}, 1.0)
	else:
		pose = "sit"
		do_act("groom", 3.5)


## Is this the kitten she is on her way to, or washing? It holds still for her.
func washing(k: Dictionary) -> bool:
	return _lick != null and is_same(_lick, k) and (act == "lick" or dyn.get("lick", false))


# ---------------------------------------------------------------- what she feels like doing

func decide() -> void:
	play = 0   # called away in the middle of a game: it is over
	follow_route = false
	if pose == "sleep" and act == "":
		next_ = "decide"
		do_act("wake", 3.0)
		return
	if any_knocking() and spot != "mat":
		go_to("mat")
		return
	var tired := energy < .25
	var here := inside()
	var close := bond()
	var me := player_local()
	var opts: Array = []
	var time := float(n.get("time", 0.0))
	var st := float(n.get("storm", 0.0))
	var sps := spots()
	for k in sps:
		if k == spot:
			continue
		var s: Dictionary = sps[k]
		var w: float = s.w * (1.0 + 1.5 * habit(k))
		if close >= 2 and here and s.pose == "sleep" and Vector2(s.p.x - me.x, s.p.z - me.z).length() < 2.6:
			w *= 1.8   # a friend naps where you are
		if s.pose == "sleep":
			w *= 3.0 if tired else (.12 if energy > .7 else .6)
		elif tired:
			w *= .4
		if k == "pot":
			w *= .4 + hunger * 2.2
		var late := time > GameState.NIGHT_LEN * .55
		var early := time < GameState.NIGHT_LEN * .2
		if s.pose == "sleep":
			w *= 2.2 if late else (.5 if early else 1.0)   # after midnight she mostly naps
		else:
			w *= 1.5 if early else 1.0                      # early on she is up and nosy
		if k == "window":
			var ev := str(n.get("event", ""))
			w *= 2.5 if ev in ["clear", "calm"] else (.25 if st > .7 else 1.0)   # stargazing; storms make her hide
		if k in ["rug", "catbed", "bed"] and st > .7:
			w *= 1.6
		if w > 0.0:
			opts.append([k, w])
	if here and dist_player() > 1.2:
		opts.append(["player", (.5 + social * 2.6) * (.3 if tired else 1.0) * [.3, 1.0, 1.2, 1.4][close]])
	var pl := _player()
	if here and pl and pl.seated and spot != "lap":
		opts.append(["lap", (1.2 + social * 3.0 + (2.0 if tired else 0.0)) * [.15, 1.0, 1.4, 1.8][close]])
	var gs := seated_guests().filter(func(x): return x != guest_last and opinion(x.data) > DOUBT)
	var doubted := seated_guests().filter(func(x): return opinion(x.data) <= DOUBT and not x.get_meta("cat_eyed", false))
	if not doubted.is_empty() and not tired:
		opts.append(["eye", 2.0])
	if not gs.is_empty():
		var wants := gs.any(func(x): return x.pending().has("cat"))
		opts.append(["guest", .7 + social * 1.6 + (2.5 if wants else 0.0) + (1.0 if gs.any(func(x): return opinion(x.data) >= FOND) else 0.0)])
	if not tired:
		opts.append(["wander", 1.3])
		if not kittens.list.is_empty():
			opts.append(["kittens", 2.0])
		opts.append(["zoom", 1.1 if energy > .6 else .2])
	opts.append(["stay", 1.1])
	var total := 0.0
	for o in opts:
		total += o[1]
	var r := _rng.randf() * total
	var pick := "stay"
	for o in opts:
		r -= o[1]
		if r <= 0.0:
			pick = o[0]
			break
	match pick:
		"player":
			follow()
		"lap":
			var ry := pl.rotation.y
			var fwd := Vector3(-sin(ry), 0, -cos(ry))
			var seat := player_local()
			var lap := Vector3(seat.x + fwd.x * .3, seat.y + .5, seat.z + fwd.z * .3)
			var ap = spot_near(seat.x + fwd.x * .85, seat.z + fwd.z * .85, [0, .2, .35])
			if ap != null:
				path = plan(lap, ap)
				spot = "lap"
				following = false
				pose = "stand"
				act = ""
				max_sp = .8
				dyn = {"pose": "sleep" if energy < .5 else "loaf", "face": atan2(-fwd.z, fwd.x), "timer": 35.0 + _rng.randf() * 35.0, "lap": true}
			else:
				timer = 5.0
		"guest":
			var needy := gs.filter(func(x): return x.pending().any(func(k): return k in ["cat", "cold"]))
			var pool: Array = needy if (not needy.is_empty() and _rng.randf() < .75) else gs
			var who = pool[_rng.rand_weighted(PackedFloat32Array(pool.map(func(x): return 1.0 + 3.0 * maxf(0.0, opinion(x.data)))))]   # favourites first
			var gp: Vector3 = gpos(who)
			var p = spot_near(gp.x, gp.z)
			if p != null:
				guest_last = who
				go_to_point(p, {"pose": "sit" if _rng.randf() < .5 else "loaf", "face_at": gp, "timer": 14.0 + _rng.randf() * 12.0, "guest": who})
			else:
				timer = 6.0
		"kittens":   # one of them needs a wash
			_lick = kittens.list[_rng.randi() % kittens.list.size()]
			var kp: Vector3 = _lick.o.position
			var p = spot_near(kp.x, kp.z, [.44, .5])
			if p != null:
				go_to_point(p, {"pose": "sit", "face_at": kp, "timer": 6.0, "lick": true})
			else:
				timer = 4.0
		"eye":   # someone she is not sure about: she watches them from across the room
			var who = doubted[_rng.randi() % doubted.size()]
			who.set_meta("cat_eyed", true)
			var gp: Vector3 = gpos(who)
			var p = spot_near(gp.x, gp.z, [1.9, 2.2, 2.5])
			if p != null:
				go_to_point(p, {"pose": "sit", "face_at": gp, "timer": 12.0, "eye": who})
			else:
				timer = 5.0
		"wander":
			for i in 12:
				var p := Vector3(BOUNDS.position.x + .3 + _rng.randf() * (BOUNDS.size.x - .6), 0, BOUNDS.position.y + .3 + _rng.randf() * (BOUNDS.size.y - .6))
				if is_free(p.x, p.z, .25):
					go_to_point(p, {"pose": "sit" if _rng.randf() < .6 else "loaf", "face": _rng.randf() * TAU, "timer": 7.0 + _rng.randf() * 8.0, "sniff": true})
					return
			timer = 5.0
		"zoom":   # the zoomies: a dash out and back between a few open patches of floor, then a pounce
			var stops: Array = WP.filter(func(w): return is_free(w.x, w.z))
			stops.shuffle()
			stops = stops.slice(0, 3)
			if stops.is_empty():
				timer = 5.0
				return
			path = plan(stops[0])
			for i in range(1, stops.size()):
				for p in route(stops[i - 1], stops[i]):
					path.append({"p": p})
			spot = "floor"
			dyn = {"pose": "crouch", "pounce": true, "face": face, "timer": 1.6}
			pose = "stand"
			max_sp = 2.3
			act = ""
			mood = "play"
			mood_t = 6.0
		"stay":
			timer = 8.0 + _rng.randf() * 8.0
			var sp: Dictionary = spots().get(spot, {})
			if tired and not sp.is_empty() and sp.pose == "sleep":
				pose = "stand"
				do_act("knead", 3.6)
				timer = 40.0 + _rng.randf() * 40.0
		_:
			go_to(pick)


## E on her. Returns "huff" when she has had enough (six pets in 15 s), else "ok".
func petted() -> String:
	Sfx.play("purr", global_position + Vector3(0, 0.2, 0), 1.3, 1.0, "SFX", 10.0)
	# TODO(PR 12): Quests.event("pet") once scripts/quests.gd lands
	var now := _clock
	pets = pets.filter(func(x): return now - x < 15.0)
	pets.append(now)
	if pets.size() >= 6:   # too much of a good thing
		pets = []
		pet_t = 0.0
		mood = "annoyed"
		mood_t = 4.0
		g.trust = maxf(0.0, float(g.get("trust", .2)) - .08)
		path = []
		following = false
		if pose == "sleep":
			pose = "sit"
		do_act("huff", 1.3)
		return "huff"
	if now - last_trust > 20.0:
		last_trust = now
		g.trust = minf(1.0, float(g.get("trust", .2)) + .04)
	_like_spot(.05)
	pet_t = 3.0
	social = maxf(0.0, social - .3)
	mood = "happy"
	mood_t = 6.0
	timer = maxf(timer, 8.0)
	if not path.is_empty() and hop.is_empty():
		path = []
		following = false
		pose = "sit"
		spot = "floor"
		dyn = {}
		act = ""
	if act in ["groom", "rub"]:
		act = ""
	var pl := player_local()
	face = _face_to(pl.x - position.x, pl.z - position.z) * .4 + face * .6
	if pose == "sleep" and _rng.randf() < .5:
		pose = "sit"
	return "ok"


## The whole of petting her (1.0 petCat): the notebook counters, guests near her who wanted to meet her, hearts.
func pet() -> String:
	n.petted = true
	n.petCount = int(n.get("petCount", 0)) + 1
	var r := petted()
	PatHand.pat(_player(), HandMove.world(func(): return global_transform.translated_local(PAT[pose if pose in PAT else "stand"])))
	if r == "huff":
		toast(cat_name() + " has had enough pets.")
		return r
	for gu in guests():
		if gu.state in ["sitting", "fed"] and gpos(gu).distance_to(position) < 2.4:
			gu.pet_near = true
			gu.need_done("cat")
			warm_to(gu, .1)
	if _rng.randf() < .35:
		get_tree().create_timer(.4).timeout.connect(meow)
	g.petted = int(g.get("petted", 0)) + 1
	for i in 6:
		hearts(position + Vector3((_rng.randf() - .5) * .3, .45, (_rng.randf() - .5) * .3))
	toast(cat_name() + PET_LINES[int(g.petted) % PET_LINES.size()])
	return "ok"


func arrive() -> void:
	var sp: Dictionary = spots().get(spot, {})
	speed = 0.0
	max_sp = .75
	if not dyn.is_empty():
		var d := dyn
		pose = d.pose
		if d.has("face_at"):
			face = _face_to(d.face_at.x - position.x, d.face_at.z - position.z)
		else:
			face = d.get("face", face)
		timer = d.timer
		if d.has("guest") and is_instance_valid(d.guest):
			d.guest.pet_near = true   # a cat lover notices who she picked
			warm_to(d.guest, .1)
			if opinion(d.guest.data) >= FOND:
				hint("fond", cat_name() + " likes " + d.guest.data.name + ".")
		if d.has("eye") and is_instance_valid(d.eye):
			look_to = d.eye
			look_t = 12.0
			hint("doubt", cat_name() + " watches " + d.eye.data.name + ". Carry her over to them.")
		if d.get("lap", false):
			var pl := _player()
			if pl == null or not pl.seated:
				timer = 0.0
				spot = "floor"
			else:
				social = 0.0
				mood = "happy"
				mood_t = 6.0
		if d.get("fetch", false):
			var ahead := position + Vector3(cos(face), 0, -sin(face)) * .3
			toy.drop(ahead if is_free(ahead.x, ahead.z, .05) else position)
			meow("mrrp")
			hint("fetch", cat_name() + " wants another throw.")
		if d.get("lick", false):
			do_act("lick", 4.0)
			look_to = d.face_at + Vector3(0, .12, 0)
			look_t = 4.0
		elif d.get("pounce", false):
			do_act("stalk", 1.6)
			if d.get("melted", false):
				get_tree().create_timer(2.4).timeout.connect(meow.bind("mrrp"))
		elif d.has("after"):
			mood = "happy"
			mood_t = 3.0
			do_act(d.after, 1.3 if d.after == "bat" else 3.5)
			if d.after == "bat":
				look_to = d.get("face_at", toy.at)
				look_t = 2.0
		elif d.get("sniff", false):
			do_act("sniff", 1.4)
		dyn = {}
		return
	if sp.is_empty():
		return
	face = sp.face
	if sp.pose == "sleep":
		pose = "stand"
		do_act("knead", 3.6)
		timer = 40.0 + _rng.randf() * 40.0
		if not kittens.list.is_empty() and position.y < .2:   # nap time: she calls them in
			meow("mrrp")
			for k in kittens.list:
				k.wait = 8.0
	else:
		pose = sp.pose
		timer = 10.0 + _rng.randf() * 12.0
	if spot == "pot":   # she watches it simmer
		look_to = Vector3(0, .6, -2.3)
		look_t = 6.0
	if spot in ["pot", "mat"]:
		get_tree().create_timer(.6).timeout.connect(meow)


## Little things she does while she stays put.
func idle() -> void:
	var near_p := inside() and dist_player() < 2.2
	var r := _rng.randf()
	if pose == "sleep":
		return
	if energy < .35 and r < .25:
		do_act("yawn", 1.5)
		return
	if r < .32:
		if pose == "stand":
			pose = "sit"
		do_act("groom", 3.5 + _rng.randf() * 2.5)
		return
	if r < .52:
		wag_boost = 2.2   # a few big swishes
		return
	if r < .64 and pose == "sit" and timer > 6.0:
		pose = "loaf"
		return
	if r < .78 and near_p:
		look_to = "player"
		look_t = 3.0
		if _rng.randf() < .5:
			do_act("slowblink", 1.4)
		return
	look_to = null
	look_t = 0.0


## Where she is looking, in the world (null: straight ahead).
func look_point() -> Variant:
	if pet_t > 0.0 or (typeof(look_to) == TYPE_STRING and look_to == "player"):
		return _player().cam.global_position
	if look_to is Vector3:
		return get_parent().to_global(look_to)
	if typeof(look_to) == TYPE_OBJECT and is_instance_valid(look_to):
		return look_to.global_position + Vector3(0, 1.2, 0)
	return null


static func _face_to(dx: float, dz: float) -> float:
	return atan2(-dz, dx)


## Moves her toward a point with a little acceleration; she slows to turn and eases into a stop. Returns what is left.
func step_to(tx: float, tz: float, dt: float, last: bool) -> float:
	var dx := tx - position.x
	var dz := tz - position.z
	var d := Vector2(dx, dz).length()
	if d < .03:
		return 0.0
	face = _face_to(dx, dz)
	var err := absf(angle_difference(rotation.y, face))
	var want := .1 if err > 1.2 else max_sp * (.5 if err > .6 else 1.0)
	if last:
		want = minf(want, .2 + d * 1.6)
	speed = lerpf(speed, want, 1.0 - exp(-dt * 4.0))
	var st := minf(d, speed * dt)
	position.x += dx / d * st
	position.z += dz / d * st
	# step around the player and the guests instead of through them
	for f in _folk():
		var px: float = position.x - f[0].x
		var pz: float = position.z - f[0].z
		var pd := Vector2(px, pz).length()
		if pd < f[1] and pd > 1e-3:
			var push: float = f[1] - pd
			var nx := position.x + px / pd * push - pz / pd * push * .5   # and a little to one side, so nobody stops her dead
			var nz := position.z + pz / pd * push + px / pd * push * .5
			if is_free(nx, nz, .08):
				position.x = nx
				position.z = nz
	return d - st


# ---------------------------------------------------------------- the brain

func brain(dt: float, t: float) -> void:
	var sleeping := pose == "sleep"
	var here := inside()
	var d_p := dist_player()
	var time := float(n.get("time", 0.0))
	# needs drift slowly
	energy = clampf(energy + (dt / 80.0 if sleeping else -dt / (60.0 if max_sp > 1.5 else 260.0)), 0.0, 1.0)
	hunger = clampf(hunger + dt / 320.0 - (dt / 18.0 if (spot == "pot" and path.is_empty()) else 0.0), 0.0, 1.0)
	social = clampf(social + dt / 160.0 - (dt / 35.0 if (here and d_p < 1.6 and not sleeping) else 0.0), 0.0, 1.0)
	mood_t -= dt
	if mood_t <= 0.0:
		mood = "calm"
	# a knock: ears swing to the door; she often goes to see
	if any_knocking():
		if not knock_seen:
			knock_seen = true
			look_to = DOOR_LOOK
			look_t = 3.0
			rig.twitch(0)
			rig.twitch(1)
			if not busy() and (not sleeping or _rng.randf() < .5):
				timer = .5 if sleeping else .2
	else:
		knock_seen = false
	# the player comes in from the cold: she trots over to say hello
	if was_outside and here and bond() == 0:   # she does not know you well enough to come running: she only looks up
		if not sleeping:
			look_to = "player"
			look_t = 4.0
	elif was_outside and here and not sleeping and not busy() and t > greet_t:
		greet_t = t + 50.0
		if _rng.randf() > .3 or not bat_snow():
			follow()
			max_sp = 1.2
			mood = "happy"
			mood_t = 6.0
		get_tree().create_timer(.5).timeout.connect(meow.bind("mrrp"))
		get_tree().create_timer(1.5).timeout.connect(meow.bind("meow"))
	was_outside = not here
	if here and not sleeping and act == "":
		_bond_news()
	var keeper := _player()
	if here and d_p < 2.0 and keeper and keeper.seated:   # you sit with her: this is a good spot
		_like_spot(dt / 400.0)
	helper(here, time)
	var fish := int(g.get("fish", {}).get("total", 0))
	if _fish < 0 or fish < _fish:
		_fish = fish
	elif fish > _fish and here and not busy() and not any_knocking():   # you came in smelling of fish
		_fish = fish
		if sleeping:
			pose = "sit"
		follow()
		max_sp = 1.3
		look_to = "player"
		look_t = 5.0
		meow("long")
		toast(cat_name() + " smells fish. She's hungry.")
	if not busy():
		timer -= dt
		if timer <= 0.0:
			decide()
		else:
			idle_t -= dt
			if idle_t <= 0.0:
				idle_t = 3.0 + _rng.randf() * 5.0
				idle()
		if spot == "pot" and pose == "sit":
			meow_t -= dt
			if meow_t <= 0.0:
				meow_t = 9.0 + _rng.randf() * 8.0
				meow("long")
				look_to = "player"
				look_t = 2.5
		# awake and you come close: now and then she looks up and says something
		if not sleeping and here and d_p < 2.2 and t > chat_t:
			chat_t = t + 35.0 + _rng.randf() * 45.0
			if _rng.randf() < .6:
				meow()
				look_to = "player"
				look_t = 2.0
	# acts run on their own clock
	if act != "":
		act_t += dt
		var a := act
		if a == "rub" and here:
			rub_a += dt * 1.15 * rub_dir
			var pl := player_local()
			var tx := pl.x + cos(rub_a) * .48
			var tz := pl.z + sin(rub_a) * .48
			if is_free(tx, tz, .1):
				max_sp = .5
				step_to(tx, tz, dt, false)
				rubbing = true
			else:
				act_t = act_d
		if a == "knead" and act_t > 2.3:
			face += dt * 4.6   # turn a circle before lying down
		if act_t >= act_d:
			act = ""
			rubbing = false
			match a:
				"knead":
					pose = "sleep"
				"wake":
					pose = "sit"
					if next_ == "decide":
						next_ = ""
						decide()
					elif next_ != "" and spots().has(next_):
						var k := next_
						next_ = ""
						go_to(k)
						max_sp = 1.25
				"startle":
					if Fire.storm() > .8:
						hide_from_storm()
					else:
						pose = "sit"
				"lick":
					_lick = null
				"bat":
					pose = "sit"
					if play > 0 and toy.st == "floor":
						play -= 1
						if play == 0 or not toy.knock(rotation.y):
							_play_done()
				"stalk" when play > 0 and toy.st == "floor" and toy.at.distance_to(position) < 1.3:   # the knitted one
					var off := (Vector3(position.x, 0, position.z) - toy.at).normalized()
					path = [{"p": toy.at + off * .34, "hop": true, "small": true}]
					dyn = {"pose": "crouch", "face_at": toy.at, "timer": 5.0, "after": "bat"}
				"stalk":   # pounce at an imaginary mouse just ahead
					var to := Vector3(position.x + cos(rotation.y) * .6, 0, position.z - sin(rotation.y) * .6)
					if is_free(to.x, to.z, .12) and line_clear(Vector3(position.x, 0, position.z), to):
						path = [{"p": to, "hop": true, "small": true}]
						dyn = {"pose": "sit", "face": rotation.y, "timer": 6.0 + _rng.randf() * 5.0, "after": "groom"}
					else:
						pose = "sit"
						do_act("groom", 3.0)
				"huff":
					guest_last = null
					var far: Array = spots().keys().filter(func(k): return spots()[k].w > 0.0 and k != spot)
					go_to(far[_rng.randi() % far.size()] if not far.is_empty() else "rug")
				"rub":
					pose = "sit"
					var pl := player_local()
					face = _face_to(pl.x - position.x, pl.z - position.z)
					look_to = "player"
					look_t = 3.0
	# following: trail the player round the room, sit when close, wind round their legs sometimes
	if following and path.is_empty() and hop.is_empty():
		follow_t -= dt
		var pl := player_local()
		var tx := clampf(pl.x, BOUNDS.position.x, BOUNDS.end.x)
		var tz := clampf(pl.z, BOUNDS.position.y, BOUNDS.end.y)
		var d := Vector2(tx - position.x, tz - position.z).length()
		var me := Vector3(position.x, 0, position.z)
		if not here or follow_t <= 0.0:
			following = false
			spot = "floor"
			pose = "sit"
			timer = 6.0 + _rng.randf() * 6.0
		elif d > ((.72 if bond() > 0 else 1.5) if pose == "stand" else (1.5 if bond() > 0 else 2.3)):   # wary, she trails well behind
			pose = "stand"
			act = ""
			if not line_clear(me, Vector3(tx, 0, tz)):
				var r := route(me, Vector3(tx, 0, tz))
				if r.size() == 2 and me.distance_to(r[0]) < .12:   # as near as the furniture lets her get
					speed = 0.0
					pose = "sit"
					look_to = "player"
					look_t = 3.0
				elif r.size() > 1:
					path = r.slice(0, r.size() - 1).map(func(p): return {"p": p})
					follow_route = true
			else:
				max_sp = 1.3 if d > 2.5 else .85
				step_to(tx, tz, dt, true)
		elif pose == "stand" and act == "":
			speed = 0.0
			face = _face_to(tx - position.x, tz - position.z)
			if bond() > 0 and social > .35 and _rng.randf() < .5:
				rub_a = atan2(position.z - pl.z, position.x - pl.x)
				rub_dir = 1.0 if _rng.randf() < .5 else -1.0
				do_act("rub", 3.0 + _rng.randf() * 2.0)
				mood = "happy"
				mood_t = 5.0
			else:
				pose = "sit"
				look_to = "player"
				look_t = 3.0
				if _rng.randf() < .5:
					get_tree().create_timer(.3).timeout.connect(meow)


## She notices things before you do: a traveler on the path, a freezing guest, a dying fire, soup going spare.
func helper(here: bool, time: float) -> void:
	if not hop.is_empty():
		return
	if not n.has("catFindAt"):
		n.catFindAt = 90.0 + _rng.randf() * 160.0
	if not n.has("catFind") and time > float(n.catFindAt) and _rng.randf() < .4 and brings_find(time):
		return
	var go_spot := func(k: String, sp := 1.25):
		if spot == k and path.is_empty():
			return
		if pose == "sleep":
			next_ = k
			do_act("wake", 1.6)
		else:
			act = ""
			go_to(k)
			max_sp = sp
	if path.is_empty() and spots().has(spot) and (spot == "chair" and seat_taken(0) or spot == "cot" and GameState.has_up("cot") and seat_taken(1)):   # a guest wants the seat
		go_spot.call("rug")
		return
	# someone will knock soon
	for x in guests():
		if x.state == "none" and is_finite(x.knock_at) and x.knock_at - time > 0.0 and x.knock_at - time < 10.0 and not x.get_meta("cat_warned", false):
			x.set_meta("cat_warned", true)
			go_spot.call("mat")
			look_to = DOOR_LOOK
			look_t = 12.0
			if here:
				hint("door", cat_name() + " hears someone coming.")
			return
	# someone she liked is back
	if not following and not any_knocking() and pose != "sleep":
		for x in seated_guests():
			if not x.get_meta("cat_greeted", false) and float(mind().guests.get(_who(x.data), 0.0)) >= .2 and opinion(x.data) > DOUBT and g.get("journal", {}).has(x.data.get("key", "")):
				var gp := gpos(x)
				var p = spot_near(gp.x, gp.z)
				x.set_meta("cat_greeted", true)
				if p != null:
					go_to_point(p, {"pose": "sit", "face_at": gp, "timer": 16.0, "guest": x}, 1.1)
					mood = "happy"
					mood_t = 8.0
					toast(cat_name() + " remembers " + x.data.name + ".")
					return
	# a guest is freezing: curl up beside them
	if not following and not any_knocking():
		for x in seated_guests():
			if x.state == "sitting" and x.pending().has("cold") and opinion(x.data) > DOUBT and not x.get_meta("cat_helped", false):
				x.set_meta("cat_helped", true)
				var gp := gpos(x)
				var p = spot_near(gp.x, gp.z, [.55, .7, .85])
				if p != null:
					if pose == "sleep":
						pose = "sit"
					go_to_point(p, {"pose": "loaf", "face_at": gp, "timer": 45.0, "guest": x}, 1.1)
					hint("cold", cat_name() + " curls up against " + x.data.name + " to warm them. Bring a quilt.")
				return
	var fire := float(n.get("fire", 70.0))
	if fire < 18.0 and fire > 0.0 and not fire_warned:   # the fire is dying
		fire_warned = true
		go_spot.call("rug", 1.1)
		get_tree().create_timer(2.5).timeout.connect(meow.bind("long"))
		if here:
			hint("fire", cat_name() + " says the fire is low.")
		return
	if fire > 35.0:
		fire_warned = false
	var pot := str(n.get("pot", "empty"))
	if pot == "ready" and not n.get("bowl", false) and seated_guests().any(func(x): return x.pending().has("food")) and not pot_warned:
		pot_warned = true
		go_spot.call("pot", 1.1)
		hint("pot", cat_name() + " says the food is ready.")
		return
	if pot != "ready":
		pot_warned = false


func brings_find(time: float) -> bool:
	if n.has("catFind") or carried or time < 70.0 or not inside() or float(g.get("trust", .2)) < .3:
		return false
	var pl := player_local()
	var p = spot_near(pl.x, pl.z, [.6, .8, 1.0])
	if p == null:
		return false
	var opts := CatGift.choices()
	var f: String = opts[_rng.randi() % opts.size()]
	if not CatGift.ALL[f].has("at") and bond() >= 2:   # a friend gets the better things she finds
		f = opts[_rng.randi() % opts.size()]
	n.catFind = f
	n.catFindT = time
	gift.bring(f)
	if pose == "sleep":
		pose = "sit"
	go_to_point(p, {"pose": "sit", "face_at": pl, "timer": 10.0}, 1.1)
	return true


## She drops what she found at your feet (CatGift has the rest).
func update_find() -> void:
	var f = n.get("catFind")
	if f == null or n.get("catFound", false):
		return
	var time := float(n.get("time", 0.0))
	if gift.st != "mouth":   # a save from the middle of it: she starts again
		n.erase("catFind")
		return
	var near := Vector2(position.x - player_local().x, position.z - player_local().z).length() < 1.3 and path.is_empty() and not carried
	if not near:
		if time - float(n.get("catFindT", 0.0)) > 30.0:   # called away (a knock, a guest)? she will try again later
			n.erase("catFind")
			gift.clear()
			n.catFindAt = time + 40.0
		return
	meow()
	gift.drop()
	n.catFound = f
	for i in 6:
		hearts(position + Vector3((_rng.randf() - .5) * .3, .5, (_rng.randf() - .5) * .3))
	toast(cat_name() + " drops " + CatGift.ALL[f].name + " at your feet.")


# ---------------------------------------------------------------- picking her up

func _prompt() -> String:
	if _set_t >= 0.0:
		return ""
	if carried or has_meta("lost") or GameState.ui_open:   # lost_cat.gd has her
		return ""
	var nm := cat_name()
	return "E: pet %s (hold to pick up)" % nm if not wants_cat() else "E: pick up " + nm


## E pressed on her: a guest who wants to meet her makes it a pick-up at once; else tap = pet, hold = pick up.
func press() -> void:
	if carried or _set_t >= 0.0:
		return
	if wants_cat() or Keys.held(KEY_SHIFT):
		pick_up()
		return
	_hold = 0.0


func pick_up() -> void:
	_end_set()
	if gift.st == "mouth":   # what she was bringing you falls out of her mouth; she does not carry it about after that (Christian, 2027-01-02)
		gift.drop()
		if n.has("catFind"):
			n.catFound = n.catFind
	_lift_t = 0.0
	_lift_from = global_transform
	_knelt = position.y < .25 and CatHold.kneel(_player())
	carried = true
	perched = false
	_hands_were_free = bool(n.get("handsFree", false))
	n.handsFree = true   # both hands are full of cat
	path = []
	hop = {}
	act = ""
	following = false
	pose = "held"
	mood = "calm"
	look_to = "player"
	look_t = 3.0
	dyn = {}
	_hold = -1.0
	_bar.visible = false
	get_tree().create_timer(.25).timeout.connect(meow.bind("mrrp"))
	toast("E: set down or introduce. G: shoulder.")


## Your hands are your own again. On your shoulder they already were.
func _free_hands() -> void:
	_rise()
	carried = false
	if not perched:
		n.handsFree = _hands_were_free
	perched = false


## G, while you hold her: up on your left shoulder she goes, and rides along while you work.
func perch() -> void:
	_free_hands()
	carried = true
	perched = true
	_nuzzle = 5.0
	look_to = null
	meow("mrrp")
	toast(cat_name() + " on your shoulder. G: down.")


## A free bit of floor in front of you, or beside you; null if there is none.
func _before_you() -> Variant:
	var at := player_local()
	var yaw := _player().global_rotation.y - (get_parent() as Node3D).global_rotation.y
	for turn: float in [0.0, .35, -.35, .7, -.7, 1.1, -1.1]:
		for d: float in [.72, .55]:
			var p := at + Basis(Vector3.UP, yaw + turn) * Vector3(0, 0, -d)
			if is_free(p.x, p.z, .12):
				return p
	return spot_near(at.x, at.z, [.45, .6])


func put_down(near = null) -> void:
	var p = spot_near(near.x, near.z, [.55, .7, .85]) if near != null else _before_you()
	if p == null:
		p = Vector3(player_local().x, 0, player_local().z)
	var held := carried and not perched and _arms.size() == 2 and is_inside_tree()
	if held:
		_set_from = CatHold.eyes(_player()).affine_inverse() * global_transform
	_free_hands()
	rig.root.scale = Vector3.ONE
	top_level = false
	position = Vector3(p.x, 0, p.z)
	if held:   # your hands are full until she stands
		_set_t = 0.0
		aloft = true
		n.handsFree = true
		_knelt = CatHold.kneel(_player())
	pose = "sit"
	spot = "floor"
	timer = 10.0 + _rng.randf() * 8.0
	path = []
	dyn = {}
	speed = 0.0
	if near != null:
		face = _face_to(near.x - p.x, near.z - p.z)
	rotation.y = face


## While she is in your arms: E on a seated guest introduces her; anywhere else sets her down.
func _input(e: InputEvent) -> void:
	if not carried or GameState.ui_open:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_G:
		get_viewport().set_input_as_handled()
		if perched:
			use_arms()
		else:
			perch()
	elif not perched and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		use_arms()


## The seated guest near enough to be introduced to her, or null.
func _guest_near() -> Variant:
	var pl := player_local()
	var best = null
	var bd := 2.2
	for x in seated_guests():
		var d := gpos(x).distance_to(pl)
		if d < bd:
			bd = d
			best = x
	return best


## What E (or a left click) does while she is in your arms, for the prompt under the crosshair.
func arms_prompt() -> String:
	if GameState.ui_open:
		return ""
	if load("res://scripts/car_cat.gd").can_board(self):
		return "E: take %s for a ride" % cat_name()
	var g = _guest_near()
	return "E: introduce %s to %s" % [cat_name(), g.data.name] if g != null else "E: set %s down (G: onto your shoulder)" % cat_name()


func use_arms() -> void:
	if load("res://scripts/car_cat.gd").try_board(self):   # beside the keeper's car: she rides along (car_cat.gd; loaded here, not named: it extends this script)
		return
	var best = _guest_near()
	if best != null:
		var gp := gpos(best)
		put_down(gp)
		best.pet_near = true
		var doubt: bool = opinion(best.data) <= DOUBT
		warm_to(best, maxf(.3, .1 - opinion(best.data)))   # you vouched for them: she comes round
		if best.pending().has("cat"):
			best.need_done("cat")
		for i in 4:
			hearts(position + Vector3((_rng.randf() - .5) * .3, .4, (_rng.randf() - .5) * .3))
		toast(cat_name() + (" sniffs " + best.data.name + ". She's changed her mind." if doubt \
			else " settles beside " + best.data.name + "."))
	else:
		put_down()


## Lying across your arms, below your eyes, her head to your left; the arms run from your shoulders to the CRADLE holds (CatHold). She turns her side to you as
## they come, and then they lift her.
func _ride(dt: float) -> void:
	var pl := _player()
	_lift_t += dt
	_take_arms()
	var eye := CatHold.eyes(pl)
	var to := eye.basis.get_euler().y + PI - ARMS_TURN
	var was := _lift_from.basis.get_euler().y
	var coming := CatHold.coming(angle_difference(was, to))
	var r := clampf(_lift_t / coming, 0.0, 1.0)
	var up := clampf((_lift_t - coming) / CatHold.LIFT, 0.0, 1.0)
	var held := Transform3D(Basis(Vector3.UP, to), eye.origin + eye.basis * ARMS_AT)
	var x := CatHold.between(eye, _lift_from, held, up)
	if up > .25:
		_rise()
	top_level = true
	face = lerp_angle(was, to, smoothstep(0.0, 1.0, r))
	global_transform = Transform3D(Basis(Vector3.UP, face) * Basis.from_scale(x.basis.get_scale()), x.origin)
	pose = "held" if r >= 0.8 else "stand"
	speed = 0.0
	for i in 2:
		_arms[i].place(x, CRADLE[i], r, eye, SHOULDER)


func _rise() -> void:
	if _knelt:
		_knelt = false
		_player().crouching = false


func _take_arms() -> void:
	if not _arms.is_empty():
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # she keeps up with the drawn camera
	for i in 2:
		_arms.append(CatHold.new(_player().hands, self, i == 1))


## Down again: she is drawn on the way to where she already is, turned as you hold her, and turns as she likes once your hands are off her.
func _set_step(dt: float) -> void:
	_set_t += dt
	var eye := CatHold.eyes(_player())
	var held := eye * _set_from
	var turn := Basis(Vector3.UP, held.basis.get_euler().y)
	var down := clampf(_set_t / CatHold.LIFT, 0.0, 1.0)
	var off := clampf((_set_t - CatHold.LIFT) / 0.45, 0.0, 1.0)
	var x := CatHold.between(eye, global_transform, Transform3D(turn, held.origin), 1.0 - down)
	rig.root.global_transform = x if off <= 0.0 else global_transform * Transform3D(Basis(Vector3.UP, lerp_angle(angle_difference(rotation.y, turn.get_euler().y), 0.0, smoothstep(0.0, 1.0, off))), Vector3.ZERO)
	pose = "held" if down < 0.85 else "stand" if off < 0.8 else "sit"
	aloft = down < 1.0
	for i in 2:
		_arms[i].place(x, CRADLE[i], 1.0 - off, eye, SHOULDER)
	if off >= 0.5:
		_rise()
	if off >= 1.0:
		_end_set()


func _end_set() -> void:
	if _set_t < 0.0:
		return
	_set_t = -1.0
	_rise()
	aloft = false
	rig.root.transform = Transform3D.IDENTITY
	n.handsFree = _hands_were_free
	_let_go()


## On your shoulder: she sits by your cheek, at the edge of what you see, leans against your turns, and rubs her cheek on yours now and then.
func _sit_on_you(dt: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var eye: Transform3D = _player().cam.get_global_transform_interpolated()
	var yaw := Basis(Vector3.UP, eye.basis.get_euler().y)
	top_level = true
	global_position = eye.origin + yaw * PERCH_AT
	var to := yaw.get_euler().y + PI / 2.0 + PERCH_TURN
	face = to if absf(angle_difference(face, to)) > .35 else lerp_angle(face, to, 1.0 - exp(-dt * 14.0))
	rotation.y = face
	pose = "perch"
	rig.root.scale = Vector3.ONE * PERCH_SCALE
	speed = 0.0
	_nuzzle -= dt
	if _nuzzle <= 0.0:
		_nuzzle = _rng.randf_range(25.0, 50.0)
		pet_t = 2.2
		Sfx.play("purr", global_position + Vector3(0, .2, 0), .8, 1.0, "SFX", 10.0)


func _let_go() -> void:
	for a in _arms:
		a.free_arm()
	_arms = []
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	reset_physics_interpolation()


# ---------------------------------------------------------------- frame

const AWAY := 120.0   ## m: with the keeper this far off she stays as she is, nobody can see her

func _process(dt: float) -> void:
	_clock += dt
	if not carried and _arms.is_empty() and _player() and _player().global_position.distance_squared_to(global_position) > AWAY * AWAY:
		return   # her brain and her routes were 0.5 ms a frame, and 17 at once now and then, with you in town
	var playing := not GameState.ui_open and Engine.get_physics_frames() > 3   # the floor grid needs the colliders in
	_shadow.visible = not carried
	if carried and not perched:
		_ride(dt)
	elif _set_t >= 0.0:
		_set_step(dt)
	elif not _arms.is_empty():
		_let_go()
	if perched:
		_sit_on_you(dt)
	elif not carried and _set_t < 0.0 and physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF:
		_let_go()
	_hold_step(dt)
	if playing and not carried and _set_t < 0.0:   # in your arms she stays put: her brain sent her walking, hopping and washing there
		if DisplayServer.get_name() == "headless" or _grid_key == str(g.get("up", {}).keys()) or _grid_build(1000):   # the floor first, a little a frame: 17 ms in one go
			brain(dt, _clock)
	update_find()
	var walking := false
	var hop_k := -1.0
	var land_k := 0.0
	# hops: crouch to wind up, leap in an arc, squash on landing
	if not hop.is_empty():
		hop.t += dt
		if hop.t < hop.prep:
			pose = "crouch"
			face = _face_to(hop.to.x - hop.from.x, hop.to.z - hop.from.z)
		else:
			var k := minf(1.0, (hop.t - hop.prep) / hop.air)
			hop_k = k
			position = hop.from.lerp(hop.to, k)
			position.y += sin(k * PI) * hop.arc
			pose = "stand"
			if k >= 1.0:
				position = hop.to
				hop = {}
				land = .22
				if path.is_empty() and not following:
					arrive()
	elif playing and not path.is_empty():
		var nx: Dictionary = path[0]
		var to: Vector3 = nx.p
		if nx.get("hop", false):
			var dy := absf(to.y - position.y)
			var dist := Vector2(to.x - position.x, to.z - position.z).length()
			var small: bool = nx.get("small", false)
			hop = {"from": position, "to": to, "t": 0.0, "prep": .1 if small else .26, "air": .32 if small else .42 + dy * .08,
				"arc": .14 if small else .16 + dy * .22 + dist * .05}
			path.pop_front()
			speed = 0.0
		else:
			pose = "stand"
			var left := step_to(to.x, to.z, dt, path.size() == 1)
			walking = speed > .04
			_held = 0.0 if left < _left - .01 or left > _left + .3 else _held + dt
			if _held == 0.0:
				_left = left
			if _held > 2.0 and path.size() > 1:   # someone is standing in the way: she thinks again
				path = []
				following = false
				follow_route = false
				dyn = {}
				spot = "floor"
				pose = "sit"
				timer = 1.5
			elif left < .04 or _held > 2.0:   # there, or as near as she can get
				_held = 0.0
				_left = INF
				path.pop_front()
				if path.is_empty():
					if follow_route:
						follow_route = false
					elif not following:
						arrive()
	elif rubbing or (following and pose == "stand" and speed > .04):
		walking = speed > .04
	if not walking and not rubbing:
		speed = lerpf(speed, 0.0, 1.0 - exp(-dt * 8.0))
	if land > 0.0:
		land -= dt
		land_k = maxf(0.0, land / .22)
	rotation.y += angle_difference(rotation.y, face) * minf(1.0, dt * (10.0 if speed > 1.2 else 7.0)) if not carried else 0.0
	# where she looks
	if playing:
		look_t -= dt
		if look_t <= 0.0 and pose != "sleep":
			var r := _rng.randf()
			var near := inside() and dist_player() < 4.0
			var gu = null
			for x in guests():
				if x.state != "none" and x.is_inside_tree() and gpos(x).distance_to(position) < 3.5:
					gu = x
					break
			look_to = "player" if (near and r < .45) else (gu if (gu != null and r < .65) else (Vector3(0, .5, -2.5) if r < .8 else null))
			look_t = 1.5 + _rng.randf() * 3.0
	rig.animate(self, dt, _clock, walking, hop_k, land_k, playing)
	mouth_t -= dt
	pet_t -= dt
	# the shadow follows her along the floor
	var gy := position.y
	if not hop.is_empty() and hop.t > hop.prep:
		gy = hop.from.y + (hop.to.y - hop.from.y) * minf(1.0, (hop.t - hop.prep) / hop.air)
	_shadow.global_position = get_parent().to_global(Vector3(position.x, gy + .012, position.z)) if not carried else global_position
	_shadow.global_rotation = Vector3(0, global_rotation.y, 0)
	# her z's while she sleeps
	if pose == "sleep" and rig.p.eyes > .5 and playing:
		_zt -= dt
		if _zt <= 0.0:
			_zt = 2.4 + _rng.randf() * 1.6
			spawn_z(rig.head.global_position + Vector3(0, .12, 0))
	_fx_step(dt)
	kittens.update(dt, _clock)
	toy.update(dt)
	gift.update()
	_publish()


func _publish() -> void:
	n.cat_pos = global_position


## While E is held on her: a tap pets her, a hold fills the bar and picks her up (1.0 MG.catHold).
func _hold_step(dt: float) -> void:
	if _hold < 0.0:
		return
	if Usable.held() and not GameState.ui_open:
		_hold += dt
		if _hold >= HOLD:
			pick_up()
		elif _hold >= GRACE:
			_bar.visible = true
			_bar.set_fill((_hold - GRACE) / (HOLD - GRACE))
	else:
		_hold = -1.0
		_bar.visible = false
		pet()


# ---------------------------------------------------------------- hearts and z's

static var _heart_mat: StandardMaterial3D

## 1.0's `hearts` particles: tex.flake (a 64 px soft round glow, white 1 -> .75 at 35% -> 0 at the rim), drawn additive
## and tinted pink, so each "heart" is a small warm glowing bead rising off her, not a pixel picture.
static func _heart() -> StandardMaterial3D:
	if _heart_mat == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length() / 32.0
				var a := lerpf(1.0, 0.75, d / 0.35) if d < 0.35 else lerpf(0.75, 0.0, clampf((d - 0.35) / 0.65, 0.0, 1.0))
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		_heart_tex = ImageTexture.create_from_image(img)
		_heart_mat = StandardMaterial3D.new()
		_heart_mat.albedo_texture = _heart_tex
		_heart_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_heart_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_heart_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_heart_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_heart_mat.vertex_color_use_as_albedo = true   # Sprite3D.modulate carries the pink and the fade
		_heart_mat.no_depth_test = false
		_heart_mat.disable_receive_shadows = true
	return _heart_mat


## 1.0 emit(hearts, ...): up at .5 m/s with a little drift, 1.4 s, pink [1, .45 -> .65, .55] (stepParticles colour).
func hearts(at: Vector3, life := 1.4) -> void:
	var s := Sprite3D.new()
	s.material_override = _heart()
	s.texture = _heart_tex
	s.pixel_size = 0.0011   # 64 px -> ~.07 m, what 1.0's .12 point size draws at fov 60
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.top_level = true
	s.modulate = Color(1, .45, .55)
	add_child(s)
	s.global_position = get_parent().to_global(at)
	_fx.append({"n": s, "v": Vector3((_rng.randf() - .5) * .2, .5, (_rng.randf() - .5) * .2), "life": life, "max": life, "heart": true})


func spawn_z(at: Vector3) -> void:
	SleepZ.spawn(self, at, 0.65)   # 1.0 spawnZ(..., .65)


func _fx_step(dt: float) -> void:
	for f in _fx:
		f.life -= dt
		f.n.global_position += f.v * dt
		var a: float = clampf(f.life / f.max * 2.0, 0.0, 1.0)
		if f.has("heart"):   # additive: dim the colour itself, and warm it from pink to rose as it rises (1.0 [1, .45 + k * .2, .55])
			var k: float = 1.0 - f.life / f.max
			f.n.modulate = Color(1, .45 + k * .2, .55) * a
		else:
			f.n.modulate.a = a
		if f.life <= 0.0:
			f.n.queue_free()
	_fx = _fx.filter(func(f): return f.life > 0.0)


## Kittens (G.kittens) appear the night after they are born; call again whenever the count changes.
func sync_kittens() -> void:
	kittens.sync()
