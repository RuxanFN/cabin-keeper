class_name Wake
extends Node3D
## The first night: Ada's inn is cold, dark, dirty and empty, and you bring it back to life
## (docs/superpowers/specs/2026-12-26-first-night-design.md). A child of the inn. It owns what that night adds to the room: the cold hearth and the
## match, the power coming back, the dust and the broom, Ada's envelope. `GameState.g.wake` (saved) holds the jobs done, so a night left halfway
## comes back as it was after the last finished one. Every other night, and in an old save, `on()` is false and nothing here is there.
## The list on the screen is tutorial.gd's; the shopping is shop_basket.gd's.

const JOBS := ["hello", "fire", "swept", "envelope", "bought", "stocked", "cooked", "open"]
const COINS := 20                                   ## Ada's envelope: exactly the four groceries
const LOG_AT := Vector3(1.02, 0.07, -1.62)          ## the last log, on the floor by the hearth
const FIREBOX := Vector3(-0.12, 0.33, -2.62)
const ENVELOPE_AT := Vector3(-3.66, 1.14, -2.12)    ## on the pantry's third shelf
const BROOM_AT := Vector3(2.98, 0.0, 2.9)
const BROOM_LEAN := Vector3(0.09, -0.5, 0.0)
const FLOOR := Rect2(-4.0, -2.9, 8.0, 5.9)          ## x, z, and how far
const RES := Vector2i(160, 118)
## Where the dust lies thick: the open floor the cat walks too (cat.gd WP). [x, z, radius]
const PATCHES := [[0.2, 0.55, 0.72], [1.45, 1.75, 0.62], [-0.95, 1.25, 0.6], [2.2, -0.15, 0.55], [-0.85, -0.35, 0.55]]
const BROOM_R := 0.42
const REACH := 1.55
const CLEAN := 0.14                                 ## this much left goes by itself

static var inst: Wake
var inn: Node3D
var broom_use: Usable
var envelope: Node3D
var log_: Node3D
var leaves: Array = []            ## [{n: Node3D, v: Vector3 or null, t: float}]
var busy := false
var _power := 1.0
var _was_dark := false
var _said_fire := false
var _blink := -1.0                ## s since the lights began to come back
var _log_in := false
var _map := PackedFloat32Array()
var _all := 1.0                   ## how much thick dust there was
var _img: Image
var _tex: ImageTexture
var _floor: MeshInstance3D
var _dirty := false
var _broom: Node3D                ## by the door
var _held: Node3D                 ## in your hands
var _arm_r: Node3D
var _arm_l: Node3D
var _last := Vector3.INF
var _stroke := 0.0
var _work := 0.0
var _puff: GPUParticles3D
var _leaving := false
var _cat_t := 0.0
var _cat_near := false
var _moon: Array = []             ## cold blue light in the dark room, gone once the fire burns


static func on() -> bool:
	return GameState.g.get("wake", {}).get("begun", false) and GameState.tut_active()


static func did(job: String) -> bool:
	return GameState.g.get("wake", {}).get(job, false)


## Before the fire was ever lit: no power, no warmth.
static func asleep() -> bool:
	return on() and not did("fire")


## 0 while the inn sleeps, 1 once it is awake, in between as the lights blink on.
static func power() -> float:
	return inst._power if inst else 1.0


## Is there something to do before the sign is turned? Opening a cold, empty inn would leave the list without an end.
static func not_ready() -> bool:
	return on() and not JOBS.all(func(j): return j == "open" or did(j))


static func finish(job: String) -> void:
	if did(job) or not on():
		return
	GameState.g.wake[job] = true
	GameState.save_game(false)


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "Wake"


func _ready() -> void:
	inst = self
	Hands.carried["broom"] = {"has": func(): return GameState.n.get("broom", false) == true, "build": _build_held, "name": func(): return "Broom"}
	if "--check" not in OS.get_cmdline_user_args():
		begin()


func _exit_tree() -> void:
	if busy:
		HandMove.cancel()
	if inst == self:
		inst = null
	if Hands.carried.get("broom", {}).get("build", Callable()).get_object() == self:
		Hands.carried.erase("broom")


## A new game: the inn as Ada left it. A night left halfway: as it was. Anything else: nothing at all.
func begin() -> void:
	var g := GameState.g
	if not GameState.tut_active():
		g.shelves = null   # stocked as always, however that night ended
	if not GameState.tut_active() or g.tutReplay:
		return
	if not g.wake.get("begun", false):
		if int(g.tutStep) > 0:   # a save from the middle of the old tutorial: its pantry is full and its fire was lit
			g.wake = {"begun": true, "hello": int(g.tutStep) > 2, "fire": true, "swept": true, "envelope": true, "bought": true, "stocked": true, "cooked": int(g.tutStep) > 6}
			g.tutStep = 1
		else:
			g.wake = {"begun": true}
			g.stock = 0
			g.shelves = []
	_build()


func _build() -> void:
	var n := GameState.n
	n.open = did("open")
	if not did("fire"):
		n.fire = 0.0
		n.cabin = 22.0
		n.wood = 0
		_power = 0.0
		_was_dark = true
		log_ = Hands.clone_item("Item_firewood")
		log_.position = LOG_AT
		log_.rotation.y = 0.5
		add_child(log_)
		var u := Usable.new()   # the log itself, not only the hearth: it is what the list points at
		u.radius = 2.4
		u.pick_radius = 0.35
		u.label = func(): return "" if _log_in else hearth_label()
		u.used.connect(func(_p): use_hearth())
		log_.add_child(u)
		for m in [[Vector3(-0.6, 2.5, 0.9), 1.3, 9.0], [Vector3(2.0, 2.2, 2.7), 1.1, 5.0]]:
			var l := OmniLight3D.new()
			l.position = m[0]
			l.light_color = Color("#7FA2E8")
			l.light_energy = m[1]
			l.omni_range = m[2]
			l.omni_attenuation = 0.7
			l.light_specular = 0.2
			add_child(l)
			_moon.append(l)
	if not did("swept"):
		_build_dirt()
	if not did("envelope"):
		_build_envelope()
	get_tree().call_group("cooking", "show_shelves")


# ---------------------------------------------------------------- the jobs, done for you (T)

## What the hands were in the middle of is dropped, and each thing stands where it was before.
func let_go() -> void:
	HandMove.cancel()
	busy = false
	_leaving = false
	if log_:
		log_.visible = not _log_in
	if _broom and not GameState.n.get("broom", false):
		_broom.visible = true
	if envelope:
		envelope.visible = true
		if did("envelope"):
			envelope.queue_free()
			envelope = null
	for c in get_tree().get_nodes_in_group("shop_basket"):
		c.let_go()
	var h := _hands()
	h.held_key = "~"   # built again, with what is still in it


## Skipping a job does its work, so the next one always finds the inn as it should be.
func do_for_you(job: String) -> void:
	let_go()
	var n := GameState.n
	var g := GameState.g
	match job:
		"hello":
			n.petted = true
		"fire":
			if not did("fire"):
				_log_in = true
				if log_:
					log_.visible = false
				_catch()
		"swept":
			if not did("swept"):
				_clean_up()
		"envelope":
			if not did("envelope"):
				g.coins = int(g.coins) + COINS
				if envelope:
					envelope.queue_free()
					envelope = null
		"bought":
			if not did("envelope"):   # her coins pay for it
				do_for_you("envelope")
			if not did("bought"):
				g.coins = maxi(0, int(g.coins) - ShopBasket.sum_of(ShopBasket.LIST.filter(func(k): return not ShopBasket.got(k))))
			ShopBasket.give_all()
		"stocked":
			ShopBasket.give_all()
			ShopBasket.stock_all()
		"cooked":
			var cook := get_tree().get_first_node_in_group("cooking") as Cooking
			if cook and cook.prep:   # in the middle of chopping, or of tipping it in
				cook.prep.chop = {}
				cook.prep.release()
			if n.pot == "empty":
				n.basket = []
				n.veg = null
				n.cutUp = false
				n.potDish = "soup"
				n.potIngs = ["potato", "carrot"]
				n.potCount = 3
				n.cook = 1.0
				n.pot = "cooking"   # ready the next frame
			n.fire = maxf(float(n.fire), 60.0)
		"open":
			var f := get_tree().get_first_node_in_group("night_flow") as NightFlow
			if f:
				f.open_for_the_night()
	finish(job)


## Holding T: a clean, warm, stocked and open inn.
func all_for_you() -> void:
	if not on() or GameState.g.tutReplay:
		return
	for j in JOBS:
		if not did(j):
			do_for_you(j)
	GameState.g.shelves = null
	GameState.g.stock = maxi(10, int(GameState.g.stock))
	GameState.n.wood = maxi(4, int(GameState.n.wood))
	get_tree().call_group("cooking", "show_shelves")


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	if _blink >= 0.0:
		_blink_on(dt)
	_watch()
	_cat(dt)
	_sweep(dt)
	_blow(dt)


## The jobs done elsewhere: the shopping, the shelves, the pot.
func _watch() -> void:
	if not on() or did("open"):
		return
	var n := GameState.n
	if not did("bought") and ShopBasket.LIST.all(func(k): return ShopBasket.got(k)):
		finish("bought")
	if not did("stocked") and GameState.g.shelves is Array and ShopBasket.LIST.all(func(k): return k in GameState.g.shelves):
		finish("stocked")
	if not did("cooked") and (n.pot == "ready" or n.pot == "cooking" and n.get("stirred", false)):
		finish("cooked")
	if did("fire") and _blink < 0.0 and not _said_fire and _power >= 1.0 and _was_dark:
		_said_fire = true
		HangSign.drop(self, "The fire is lit")


## Where the dust lies thickest.
func dusty():
	var best := -1.0
	var at = null
	for q in PATCHES:
		var c := _cell(q[0], q[1])
		var s := 0.0
		for y in range(-8, 9, 2):
			for x in range(-8, 9, 2):
				var i := clampi(int(c.y) + y, 0, RES.y - 1) * RES.x + clampi(int(c.x) + x, 0, RES.x - 1)
				s += _map[i] if _map.size() > i else 0.0
		if s > best:
			best = s
			at = Vector3(q[0], 0.25, q[1])
	return at


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func _hands() -> Hands:
	return _player().hands


func _at(p: Vector3) -> Callable:
	return HandMove.world(func(): return inn.global_transform * Transform3D(Basis.IDENTITY, p))


## Biscuit comes to the door as you open it, sits down and looks up at you until you have said hello.
func _cat(dt: float) -> void:
	if not on() or did("hello"):
		return
	if GameState.n.petted:
		finish("hello")
		return
	var c := get_tree().get_first_node_in_group("cat") as Cat
	var p := _player()
	if c == null or p == null or c.carried:
		return
	var q := inn.to_local(p.global_position)
	var shut: bool = not GameState.n.doorOpen and Fire.outside_at(q.x, q.z)
	if shut and q.length() < 40.0 and not _cat_near:   # asleep close by, so the way to the door is short
		_cat_near = true
		c.path = []
		c.position = Vector3(0.7, 0.0, 0.5)
	if shut or q.length() > 12.0:
		return
	c.timer = maxf(c.timer, 5.0)
	c.look_to = "player"
	c.look_t = 2.0
	_cat_t -= dt
	if _cat_t > 0.0 or not c.path.is_empty():
		return
	_cat_t = 1.0
	var spot := Vector3(1.95, 0, 1.45)
	if Vector2(c.position.x - spot.x, c.position.z - spot.z).length() > 0.45:
		c.go_to_point(spot, {"pose": "sit", "face_at": q, "timer": 30.0}, 1.5)
		c.meow("mrrp")
	else:
		c.pose = "sit"
		c.face = Cat._face_to(q.x - c.position.x, q.z - c.position.z)


# ---------------------------------------------------------------- the fire

## What the cold hearth offers (fire.gd asks while the inn sleeps).
func hearth_label() -> String:
	if busy or HandMove.running > 0:
		return ""
	return "E: light the fire" if _log_in else "E: put the log in"


func use_hearth() -> void:
	if busy or HandMove.running > 0:
		return
	busy = true
	if not _log_in:
		var m := Hands.clone_item("Item_firewood")
		HandMove.go(_hands(), m, HandMove.world(func(): return log_.global_transform), HandMove.world(func(): return inn.global_transform * Transform3D(Basis(Vector3.UP, 0.12), FIREBOX)),
			{"at": Vector3(0.0, 0.05, 0.0), "along": Vector3.RIGHT, "arc": 0.12, "move_t": 0.7, "drop": 0.05,
			"taken": func(): log_.visible = false,
			"put": func():
				_log_in = true
				Sfx.play("wood", inn.to_global(FIREBOX)),
			"gone": func(): busy = false})
		return
	var s := MatchStrike.new()
	s.hands = _hands()
	s.to = _at(FIREBOX + Vector3(0.02, 0.0, 0.16))
	s.caught.connect(_catch)
	s.done.connect(func(): busy = false)
	_hands().view_root().add_child(s)


## Is there a log on the hearth to see?
func log_in() -> bool:
	return _log_in


## The fire takes: the flames climb, and a moment later the lights blink on, one after another.
func _catch() -> void:
	if did("fire"):
		return
	var n := GameState.n
	n.fire = 6.0
	n.fedFire = true
	n.wood = maxi(2, int(n.wood))   # what lay behind it in the basket
	var h := _hands()
	h._last_inv = h.inv_items()   # not into your hands by itself
	for l: OmniLight3D in _moon:
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 3.0)
		tw.tween_callback(l.queue_free)
	_moon.clear()
	finish("fire")
	Sfx.play("fire_catch", inn.to_global(FIREBOX))
	create_tween().tween_method(func(v: float): n.fire = maxf(float(n.fire), v), 6.0, 78.0, 3.2).set_trans(Tween.TRANS_SINE)
	get_tree().create_timer(1.9).timeout.connect(func(): _blink = 0.0)


func _blink_on(dt: float) -> void:
	_blink += dt
	var was := _power
	_power = 1.0
	for s in [[0.10, 0.55], [0.22, 0.0], [0.42, 0.75], [0.52, 0.2], [0.62, 0.85], [0.95, 0.7]]:
		if _blink < s[0]:
			_power = s[1]
			break
	if _power > was + 0.3:
		Sfx.play("lamp_on", null, 0.7)
	if _blink > 1.2:
		_blink = -1.0
		_power = 1.0
	get_tree().call_group("night_flow", "_apply_power")


# ---------------------------------------------------------------- the dust and the broom

func _cell(x: float, z: float) -> Vector2:
	return Vector2((x - FLOOR.position.x) / FLOOR.size.x * RES.x, (z - FLOOR.position.y) / FLOOR.size.y * RES.y)


func _build_dirt() -> void:
	_map.resize(RES.x * RES.y)
	var drift := FastNoiseLite.new()   # ragged drifts, not round spots
	drift.seed = 3
	drift.frequency = 0.9
	for y in RES.y:
		for x in RES.x:
			var p := Vector2(FLOOR.position.x + (x + 0.5) / RES.x * FLOOR.size.x, FLOOR.position.y + (y + 0.5) / RES.y * FLOOR.size.y)
			var v := 0.27   # a film of dust everywhere, ...
			for q in PATCHES:   # ... and thick where the wind came in under the door
				v = maxf(v, smoothstep(1.3, 0.6, p.distance_to(Vector2(q[0], q[1])) / float(q[2]) + 0.9 * drift.get_noise_2d(p.x, p.y)))
			var edge := minf(minf(x, RES.x - 1 - x), minf(y, RES.y - 1 - y)) / 6.0
			_map[y * RES.x + x] = v * clampf(edge, 0.0, 1.0)
	_all = _thick()
	_img = Image.create_empty(RES.x, RES.y, false, Image.FORMAT_RF)
	_img.set_data(RES.x, RES.y, false, Image.FORMAT_RF, _map.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	_floor = MeshInstance3D.new()
	_floor.name = "Dust"
	var pm := PlaneMesh.new()
	pm.size = FLOOR.size
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/floor_dirt.gdshader")
	m.set_shader_parameter("map", _tex)
	m.set_shader_parameter("noise", Fx.noise())
	pm.material = m
	_floor.mesh = pm
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.position = Vector3(FLOOR.get_center().x, 0.012, FLOOR.get_center().y)
	add_child(_floor)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for q in PATCHES:
		for i in 6:
			var o := Hands.clone_item("Wake_leaf")
			var r := sqrt(rng.randf()) * float(q[2]) * 0.95
			var a := rng.randf() * TAU
			o.position = Vector3(q[0] + cos(a) * r, 0.016, q[1] + sin(a) * r)
			o.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
			o.scale = Vector3.ONE * rng.randf_range(0.75, 1.15)
			add_child(o)
			leaves.append({"n": o, "v": null, "t": 0.0})
	_puff = Fx.vapor(26, 0.9, 0.34, Color(0.62, 0.54, 0.45, 0.4), 2.2)
	_puff.emitting = false
	add_child(_puff)
	_broom = (load("res://assets/models/broom.glb") as PackedScene).instantiate()
	_broom.position = BROOM_AT
	_broom.rotation = BROOM_LEAN
	add_child(_broom)
	broom_use = Usable.new()
	broom_use.position = BROOM_AT + Vector3(0, 0.8, 0)
	broom_use.radius = 1.8
	broom_use.pick_radius = 0.35
	broom_use.priority = 1
	broom_use.label = func(): return "" if GameState.n.get("broom", false) or busy or did("swept") else "E: take the broom"
	broom_use.used.connect(func(_p): take_broom())
	add_child(broom_use)


## The thick dust still there.
func _thick() -> float:
	var s := 0.0
	for v in _map:
		s += maxf(0.0, v - 0.3)
	return s


func dirt_left() -> float:
	return 0.0 if _floor == null else _thick() / _all


func take_broom() -> void:
	if busy or HandMove.running > 0:
		return
	busy = true
	Sfx.play("pickup", _broom.global_position)
	var m := (load("res://assets/models/broom.glb") as PackedScene).instantiate() as Node3D
	HandMove.go(_hands(), m, HandMove.world(func(): return _broom.global_transform), func(): return broom_pose(0.0), {"at": Vector3(0, 0.95, 0), "along": Vector3.UP, "keep": true, "arc": 0.02, "move_t": 0.6,
		"taken": func(): _broom.visible = false,
		"put": func():
			busy = false
			GameState.n.broom = true
			var h := _hands()
			h._last_inv = h.inv_items()
			h.select_slot("broom")
			h.held_key = "~"
			h._process(0.0)
			h._swap = 1.0})


func _build_held(h: Hands) -> Node3D:
	var g := Node3D.new()
	_held = (load("res://assets/models/broom.glb") as PackedScene).instantiate()
	g.add_child(_held)
	_arm_r = h._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "pose": "grip"}, false)
	_arm_l = h._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "pose": "grip"}, true)
	g.add_child(_arm_r)
	g.add_child(_arm_l)
	return g


## The broom in the hands' view: its foot on the floor ahead while `work` is 1, across your body at rest.
func broom_pose(work: float) -> Transform3D:
	var cam := get_viewport().get_camera_3d()
	var v := cam.get_global_transform_interpolated().affine_inverse()
	var foot_rest := Vector3(0.62, -0.95, -1.05)
	var top_rest := Vector3(0.06, 0.12, -0.62)
	var spot := aim()
	var side := cam.global_basis.x
	side.y = 0.0
	side = side.normalized()
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var k := sin(_stroke)
	var foot: Vector3 = v * (spot + side * k * 0.26 + Vector3.UP * (0.01 + 0.05 * maxf(0.0, cos(_stroke)) * 0.6))
	var top: Vector3 = v * (cam.global_position + ahead * 0.2 + side * (0.34 + k * 0.05) + Vector3.UP * -0.5)
	foot = foot_rest.lerp(foot, work)
	top = top_rest.lerp(top, work)
	var y := (top - foot).normalized()
	var z := (Vector3.BACK - y * y.z).normalized()
	return Transform3D(Basis(y.cross(z).normalized(), y, z), foot)


## The spot on the floor you look at, never further than the broom reaches.
func aim() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var from := cam.global_position
	var d := -cam.global_basis.z
	var base := inn.global_position.y
	var flat := Vector3(d.x, 0, d.z).normalized()
	var far := REACH
	# never at your own toes: the head of the broom stays ahead of the hands
	if d.y < -0.05:
		far = clampf(Vector2(d.x, d.z).length() * (from.y - base) / -d.y, 0.95, REACH)
	return Vector3(from.x, base, from.z) + flat * far


func sweeping() -> bool:
	return _work > 0.5


func _sweep(dt: float) -> void:
	if not GameState.n.get("broom", false) or not is_instance_valid(_held) or _leaving:
		return
	var h := _hands()
	var on_it := h.held_key_now() == "broom" and not GameState.ui_open and Usable.tool_held(get_tree())
	_work = move_toward(_work, 1.0 if on_it else 0.0, dt * 5.0)
	_stroke += dt * 7.5 * _work
	var x := broom_pose(smoothstep(0.0, 1.0, _work))
	_held.global_transform = x.translated(Vector3.DOWN * (1.0 - h._swap) * 0.5)
	for a in [[_arm_r, 0.86, Vector3(0.5, -0.75, -0.05)], [_arm_l, 1.13, Vector3(-0.5, -0.7, -0.05)]]:
		var at: Vector3 = _held.global_transform * Vector3(0, a[1], 0)
		h._aim_arm(a[0], (a[0].get_parent() as Node3D).global_transform.affine_inverse() * at, (a[0].get_parent() as Node3D).global_basis.inverse() * (a[2] - at),
			(a[0].get_parent() as Node3D).global_basis.inverse() * _held.global_basis.y, false, Hands.ARM_SCALE, null)
	if _work < 0.9 or not on_it:
		_last = Vector3.INF
		return
	GameState.n["clickUsed"] = true
	var side := get_viewport().get_camera_3d().global_basis.x
	var p := inn.to_local(aim() + Vector3(side.x, 0, side.z) * sin(_stroke) * 0.26)
	if _last != Vector3.INF:
		var v := (p - _last) / maxf(dt, 0.001)
		_brush(p, v, dt)
	_last = p


func _brush(p: Vector3, v: Vector3, dt: float) -> void:
	var c := _cell(p.x, p.z)
	var r := BROOM_R / FLOOR.size.x * RES.x
	var took := 0.0
	for y in range(maxi(0, int(c.y - r)), mini(RES.y, int(c.y + r) + 1)):
		for x in range(maxi(0, int(c.x - r)), mini(RES.x, int(c.x + r) + 1)):
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / r
			if d < 1.0:
				var i := y * RES.x + x
				var to := maxf(0.0, _map[i] - 9.0 * dt * (1.0 - d * d))
				took += _map[i] - to
				_map[i] = to
	_dirty = true
	_puff.position = p + Vector3(0, 0.05, 0)
	_puff.emitting = took > 1.0
	if absf(cos(_stroke)) > 0.97 and Engine.get_process_frames() % 3 == 0:
		Sfx.play("broom", inn.to_global(p), 0.6, randf_range(0.94, 1.06))
	for L in leaves:
		if L.v == null and Vector2(L.n.position.x - p.x, L.n.position.z - p.z).length() < BROOM_R * 0.9:
			var f := -get_viewport().get_camera_3d().global_basis.z
			L.v = Vector3(clampf(v.x, -1.5, 1.5) * 0.5 + f.x * 0.9, randf_range(1.0, 1.7), clampf(v.z, -1.5, 1.5) * 0.5 + f.z * 0.9)
	if dirt_left() < CLEAN:
		_clean_up()


## Leaves on their way: a hop, a tumble, and gone.
func _blow(dt: float) -> void:
	for L in leaves:
		if L.v == null:
			continue
		L.t += dt
		var n: Node3D = L.n
		L.v.y -= 4.5 * dt
		n.position += L.v * dt
		n.rotation += Vector3(5.0, 3.0, 4.0) * dt
		n.scale = n.scale.normalized() * 1.6 * maxf(0.02, 1.0 - smoothstep(0.25, 0.75, L.t))
	for L in leaves.filter(func(l): return l.t > 0.75):
		L.n.queue_free()
		leaves.erase(L)
	if _dirty and _img:
		_dirty = false
		_img.set_data(RES.x, RES.y, false, Image.FORMAT_RF, _map.to_byte_array())
		_tex.update(_img)


## Nearly there: the rest goes by itself, and the broom back to its corner.
func _clean_up() -> void:
	finish("swept")
	Sfx.play("sparkle", null, 0.6)
	for L in leaves:
		if L.v == null:
			L.v = Vector3(randf_range(-0.4, 0.4), randf_range(1.0, 1.8), randf_range(-0.4, 0.4))
	var floor_ := _floor
	_floor = null
	if _puff:
		_puff.emitting = false
	if floor_:
		var tw := floor_.create_tween()
		tw.tween_method(func(v: float): ((floor_.mesh as PlaneMesh).material as ShaderMaterial).set_shader_parameter("fade", v), 1.0, 0.0, 1.4)
		tw.tween_callback(floor_.queue_free)
	if not GameState.n.get("broom", false):
		return
	var h := _hands()
	var from := broom_pose(smoothstep(0.0, 1.0, _work))
	_leaving = true
	GameState.n.broom = false
	h.held_key = "~"
	h._process(0.0)
	HandMove.go(h, (load("res://assets/models/broom.glb") as PackedScene).instantiate(), func(): return from, HandMove.world(func(): return _broom.global_transform),
		{"at": Vector3(0, 0.95, 0), "along": Vector3.UP, "in_hand": true, "out_t": 0.45, "move_t": 0.8, "arc": 0.03,
		"put": func():
			_broom.visible = true
			_leaving = false
			Sfx.play("wood", _broom.global_position, 0.4)})


# ---------------------------------------------------------------- Ada's envelope, in the empty pantry

func _build_envelope() -> void:
	envelope = Hands.clone_item("Wake_envelope")
	envelope.position = ENVELOPE_AT
	envelope.rotation = Vector3(-0.22, PI / 2.0, 0)
	add_child(envelope)
	envelope.rotation_order = EULER_ORDER_YXZ


static func pantry_label() -> String:
	if inst == null or inst.busy or HandMove.running > 0:
		return ""
	if not did("envelope"):
		return "E: open Ada's envelope"
	return "" if did("stocked") else "The pantry is empty"


## Up to your eyes, the flap opens, her coins fly into the purse, and into your pocket with it.
func open_envelope() -> void:
	if busy or HandMove.running > 0 or envelope == null:
		return
	busy = true
	var h := _hands()
	var seen := func() -> Transform3D: return (h.view_camera() as Node3D).global_transform * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0.02, -0.14, -0.42))
	var pocket := func() -> Transform3D: return (h.view_camera() as Node3D).global_transform * Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0.22, -0.7, -0.35))
	var hand := {"at": Vector3(0.05, 0.004, 0.0), "along": Vector3.RIGHT, "pose": "flat", "palm_up": true}
	var from := HandMove.world(func(): return envelope.global_transform if is_instance_valid(envelope) else global_transform)
	Sfx.play("paper", envelope.global_position)
	HandMove.go(h, Hands.clone_item("Wake_envelope"), from, seen, hand.merged({"keep": true, "arc": 0.03,
		"taken": func(): envelope.visible = false,
		"put": func():
			var m := Hands.clone_item("Wake_envelope")
			var flap := m.find_child("FlapAt", true, false) as Node3D
			HandMove.go(h, m, seen, pocket, hand.merged({"in_hand": true, "out_t": 1.5, "move_t": 0.45, "back_t": 0.05, "arc": 0.0, "gone": func():
				busy = false
				if envelope:
					envelope.queue_free()
					envelope = null}))
			var tw := m.create_tween()
			tw.tween_property(flap, "rotation:x", flap.rotation.x - 2.5, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func():
				GameState.g.coins = int(GameState.g.coins) + COINS
				finish("envelope")
				Sfx.play("coins")
				get_tree().call_group("hud", "coin_fly", COINS))}))
