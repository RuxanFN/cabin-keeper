class_name Wake
extends Node3D
## The first night: Ada's inn is cold, dark, dirty and empty, and you bring it back to life
## (docs/superpowers/specs/2026-12-26-first-night-design.md). A child of the inn. It owns what that night adds to the room: the cold hearth and the
## match, the power coming back, the dust and the broom, Ada's envelope. `GameState.g.wake` (saved) holds the jobs done, so a night left halfway
## comes back as it was after the last finished one. Every other night, and in an old save, `on()` is false and nothing here is there.
## The list on the screen is tutorial.gd's; the shopping is shop_basket.gd's.

const JOBS := ["hello", "fire", "swept", "shoveled", "keys", "envelope", "bought", "stocked", "cooked", "open"]
const SHOVELED := 0.7                               ## how much of the porch and of the path has to be clear
const COINS := 20                                   ## Ada's envelope: exactly the four groceries
const LOG_AT := Vector3(1.50, 0.07, -1.88)          ## the last log, on the floor by the hearth
const FIREBOX := Vector3(-0.12, 0.33, -2.62)
const ENVELOPE_AT := Vector3(-2.24, 1.14, -2.58)    ## on the pantry's third shelf
const HOOK_AT := Vector3(2.87, 1.76, 2.92)          ## the key board, on the wall between the door and the plant
const KEYS_K := 1.6                                ## a little larger than life, or nobody sees them
const BROOM_AT := Vector3(2.89, 0.0, 2.735)   ## its handle's tip rests on the logs (their faces are at z WALL_Z), its head clear of the door frame
const BROOM_LEAN := Vector3(0.12, 0.0, 0.0)
const WALL_Z := 2.947
const REACH := 1.45
const STROKE := 0.92                                ## s for one push of the broom and back
const PUSH := 0.46                                  ## the part of it going forward, ...
const DOWN := Vector2(0.03, 0.42)                   ## ... and the part of it on the floor: the head goes round in one loop
const HEAD := Vector2(0.17, 0.12)                   ## m the broom's head is to each side and ahead
const GRIP_R := 1.2                                 ## m up its handle your right hand is
const LONG := 0.62                                  ## m the broom is pushed
const NOTES := [1.0, 1.125, 1.25, 1.5, 1.667]       ## each drift done rings a little higher

static var inst: Wake
var inn: Node3D
var broom_use: Usable
var envelope: Node3D
var keys: Node3D                 ## on their hook, until you take them
var log_: Node3D
var busy := false
var _power := 1.0
var _blink := -1.0                ## s since the lights began to come back
var _log_in := false
var dust: FloorDust              ## null once it is swept
var webs: Cobwebs
var _web := -1                    ## the cobweb the broom is up at, ...
var _high := 0.0                  ## ... and how far up it is (0 on the floor, 1 there)
var _web_at := Vector3.ZERO       ## its middle, in the world
var _broom: Node3D                ## by the door
var _held: Node3D                 ## in your hands
var _arm_r: Node3D
var _arm_l: Node3D
var _stroke := 0.0                ## 0-1 through a push, ...
var _pushes := 0                  ## ... and how many so far
var _lane := 0.0                  ## m beside where you look this push goes, ...
var _yaw := 0.0                   ## ... and which way it is turned
var _down := false                ## the straw is on the floor
var _was_far := 0.0
var _more := 0.0                 ## m this push starts further out than the last
var _work := 0.0                  ## 0 held beside you, 1 at work, ...
var _work_v := 0.0                ## ... on a spring, so it never starts or stops dead
var _was := Vector3.ZERO          ## this push's _more, _lane and _yaw, ...
var _next := Vector3.ZERO         ## ... and the next one's
var _short := Vector2.ZERO        ## m the head and the top hand are held back from a wall
var _straw: Array[ShaderMaterial] = []
var _bend := 0.0
var _bend_v := 0.0
var _cat_play := 0.0
var _swing: DoorSwing             ## the front door, while the gust holds it open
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
	Hands.carried["broom"] = {"has": func(): return GameState.n.get("broom", false) == true, "build": _build_held, "pose": _sweep.bind(0.0), "name": func(): return "Broom"}
	if "--check" not in OS.get_cmdline_user_args():
		begin()


func _exit_tree() -> void:
	if busy:
		HandMove.cancel()
	if is_instance_valid(_swing) and not GameState.n.get("doorOpen", false):   # in the middle of the gust
		_swing.keeper_open = false
	if inst == self:
		inst = null
	if Hands.carried.get("broom", {}).get("build", Callable()).get_object() == self:
		Hands.carried.erase("broom")


## A new game: the inn as Ada left it. A night left halfway: as it was. Anything else: nothing at all.
func begin() -> void:
	var g := GameState.g
	_build_broom()   # every night: there is always another wet boot
	if not GameState.tut_active():
		Pantry.open_all()   # stocked as always, however that night ended
	if not GameState.tut_active() or g.tutReplay:
		return
	if not g.wake.get("begun", false):
		if int(g.tutStep) > 0:   # a save from the middle of the old tutorial: its pantry is full and its fire was lit
			g.wake = {"begun": true, "hello": int(g.tutStep) > 2, "fire": true, "swept": true, "shoveled": true, "keys": true, "envelope": true, "bought": true, "stocked": true, "cooked": int(g.tutStep) > 6}
			g.tutStep = 1
		else:
			g.wake = {"begun": true}
			g.pantry = {}
			g.shelves = []
	if did("bought"):   # shopped before there were keys to take
		g.wake.keys = true
	_build()


func _build() -> void:
	var n := GameState.n
	n.open = did("open")
	if not did("fire"):
		n.fire = 0.0
		n.cabin = 22.0
		n.wood = 0
		_power = 0.0
		log_ = LogToss.piece()
		log_.position = LOG_AT
		log_.rotation.y = 0.5
		add_child(log_)
		var u := Usable.new()   # the log itself, not only the hearth: it is what the list points at
		u.radius = 2.4
		u.pick_radius = 0.35
		u.label = func(): return "E: pick up the log" if log_.visible and not busy and HandMove.running == 0 else ""
		u.used.connect(func(_p): take_log())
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
	if not did("keys"):
		_build_keys()
	get_tree().call_group("cooking", "show_shelves")


# ---------------------------------------------------------------- the jobs, done for you (T)

## What the hands were in the middle of is dropped, and each thing stands where it was before.
func let_go() -> void:
	HandMove.cancel()
	busy = false
	_leaving = false
	if log_:
		log_.visible = not _log_in and int(GameState.n.wood) == 0
	if keys:
		keys.visible = true
		if did("keys"):
			keys.queue_free()
			keys = null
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
		"shoveled":
			_knows_snow()
			_snow().clear_all()
		"keys":
			if keys:
				keys.queue_free()
				keys = null
		"envelope":
			if not did("envelope"):
				g.coins = int(g.coins) + COINS
				if envelope:
					envelope.queue_free()
					envelope = null
		"bought":
			for j in ["keys", "envelope"]:   # the way there, and her coins to pay with
				if not did(j):
					do_for_you(j)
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
	Pantry.open_all()
	GameState.n.wood = maxi(4, int(GameState.n.wood))
	get_tree().call_group("cooking", "show_shelves")


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	if _blink >= 0.0:
		_blink_on(dt)
	_watch()
	_cat(dt)
	_sweep(dt)


## The jobs done elsewhere: the shopping, the shelves, the pot.
func _watch() -> void:
	if not on() or did("open"):
		return
	var n := GameState.n
	if log_ and not did("fire"):   # put on some other fire, the last log would be gone for good: there it lies again
		log_.visible = log_.visible or not _log_in and not busy and int(n.wood) == 0
	if not did("bought") and ShopBasket.LIST.all(func(k): return ShopBasket.got(k)):
		finish("bought")
	if not did("stocked") and GameState.g.shelves is Array and ShopBasket.LIST.all(func(k): return k in GameState.g.shelves):
		finish("stocked")
	if not did("cooked") and (n.pot == "ready" or n.pot == "cooking" and n.get("stirred", false)):
		finish("cooked")
	if not did("shoveled") and int(n.get("scoops", 0)) > 0 and snow_left() == "":
		_knows_snow()
		finish("shoveled")


## What still wants shovelling: "porch", then "path", "" once enough of both is clear.
func snow_left() -> String:
	for a in ["porch", "path"]:
		if _snow().clear_area[a] < SHOVELED:
			return a
	return ""


func _snow() -> PorchSnow:
	return inn.get_node("PorchSnow")


## You know how to shovel: the later lesson about it (TutorialSteps.lessons) is not needed.
func _knows_snow() -> void:
	GameState.g.learned["snow"] = true


## What is left to sweep, nearest to you.
func dusty():
	return dust.nearest(inn.to_local(_player().global_position)) if dust else null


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
	if _log_in:
		return "E: light the fire"
	if _hands().held_key_now() == "wood":
		return "E: throw the log in"
	return "Hold the log to throw it in" if int(GameState.n.wood) > 0 else "Pick up the log first"


## The last log, off the floor and into your hand.
func take_log() -> void:
	if busy or HandMove.running > 0 or not log_.visible:
		return
	busy = true
	var h := _hands()
	HandMove.go(h, LogToss.piece(), HandMove.world(func(): return log_.global_transform), LogToss.held.bind(h),
		{"at": LogToss.PALM, "along": Vector3.RIGHT, "pose": "log", "keep": true, "arc": 0.05, "move_t": 0.55, "clear": true,
		"taken": func():
			log_.visible = false
			Sfx.play("pickup", log_.global_position),
		"put": func(was: Transform3D):
			busy = false
			GameState.n.wood = 1
			h._last_inv = h.inv_items()
			h.hand_over("wood", was)})


func use_hearth() -> void:
	if busy or HandMove.running > 0 or not _log_in and _hands().held_key_now() != "wood":
		return
	busy = true
	if not _log_in:
		var t := LogToss.new()
		t.hands = _hands()
		t.to = func(): return inn.global_transform * Transform3D(Basis(Vector3.UP, 0.12), FIREBOX)
		t.landed.connect(func():
			_log_in = true
			_puff())
		t.done.connect(func(): busy = false)
		t.from = LogToss.held(t.hands)
		GameState.n.wood = 0
		t.was = t.hands.hand_off()
		_hands().view_root().add_child(t)
		return
	var s := MatchStrike.new()
	s.hands = _hands()
	s.to = _at(FIREBOX + Vector3(0.02, 0.0, 0.16))
	s.caught.connect(_catch)
	s.done.connect(func(): busy = false)
	_hands().view_root().add_child(s)


## Old ash, where the log came down.
func _puff() -> void:
	var p := Fx.powder(14, 1.1, 0.13, 0.4)
	p.position = FIREBOX
	add_child(p)
	p.restart()
	p.finished.connect(p.queue_free)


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

func _build_dirt() -> void:
	dust = FloorDust.new()
	add_child(dust)
	webs = Cobwebs.new()
	add_child(webs)
	dust.drift_done.connect(func(i: int, at: Vector3):
		if dust.done() < FloorDust.DRIFTS.size():
			Sfx.play("sweep_clear", inn.to_global(at), 0.8, NOTES[clampi(dust.done() - 1, 0, NOTES.size() - 1)]))


func _build_broom() -> void:
	_broom = Hands.clone_item("Item_broom")
	_broom.position = BROOM_AT
	_broom.rotation = BROOM_LEAN
	add_child(_broom)
	broom_use = Usable.new()
	broom_use.position = BROOM_AT + Vector3(0, 0.8, 0)
	broom_use.radius = 1.8
	broom_use.pick_radius = 0.35
	broom_use.priority = 1
	broom_use.label = func(): return "" if busy or _leaving or HandMove.running > 0 else "E: take the broom" if not GameState.n.get("broom", false) else "" if dust else "E: put the broom back"
	broom_use.used.connect(func(_p): put_back() if GameState.n.get("broom", false) else take_broom())
	add_child(broom_use)


func dirt_left() -> float:
	return dust.left() if dust else 0.0


func take_broom() -> void:
	if busy or HandMove.running > 0:
		return
	busy = true
	Sfx.play("pickup", _broom.global_position)
	var m := Hands.clone_item("Item_broom")
	HandMove.go(_hands(), m, HandMove.world(func(): return _broom.global_transform), func(): return broom_pose(0.0).translated(Vector3.UP * _hands().stow * 0.9), {"at": Vector3(0, GRIP_R, 0), "along": Vector3.UP, "r": 0.0165, "keep": true, "arc": 0.02, "move_t": 0.6, "clear": true,
		"taken": func(): _broom.visible = false,
		"put": func(was: Transform3D):
			busy = false
			GameState.n.broom = true
			Sfx.play("broom_tap", null, 0.6)
			var h := _hands()
			h._last_inv = h.inv_items()
			h.hand_over("broom", was)})


func _build_held(h: Hands) -> Node3D:
	var g := Node3D.new()
	_work = 0.0
	_work_v = 0.0
	_stroke = 0.0
	_held = Hands.clone_item("Item_broom")
	g.add_child(_held)
	_dress_straw()
	_arm_r = h._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "pose": "grip", "r": 0.0165}, false)
	_arm_l = h._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "pose": "grip", "r": 0.0165}, true)
	g.add_child(_arm_r)
	g.add_child(_arm_l)
	return g


## The straw gives: it drags behind a push and springs back after it (broom_straw.gdshader).
func _dress_straw() -> void:
	_straw.clear()
	for mi: MeshInstance3D in _held.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(i)
			if was is BaseMaterial3D and was.resource_name.contains("Straw"):
				var m := ShaderMaterial.new()
				m.shader = preload("res://shaders/broom_straw.gdshader")
				m.set_shader_parameter("albedo_tex", (was as BaseMaterial3D).albedo_texture)
				m.set_shader_parameter("normal_tex", (was as BaseMaterial3D).normal_texture)
				mi.set_surface_override_material(i, m)
				_straw.append(m)


## Where in its push the broom is: [m ahead of the spot you look at, m off the floor]. It never stops: at the end of the push the head is already
## coming up, and it is still on its way forward again as it comes down.
func _reach_of(q: float) -> Vector2:
	var x := smoothstep(0.0, PUSH, q) if q < PUSH else 1.0 - smoothstep(PUSH, 1.0, q)
	var up := fposmod(q - DOWN.y, 1.0) / (1.0 - DOWN.y + DOWN.x)
	return Vector2(lerpf(-0.36, LONG - 0.36, x), 0.13 * pow(sin(minf(up, 1.0) * PI), 2.0))


## Ahead and to the side of you, along the floor, this push's turn in it.
func _ways() -> Array:
	var ahead := -get_viewport().get_camera_3d().global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized().rotated(Vector3.UP, _yaw)
	return [ahead, ahead.cross(Vector3.UP)]


## The broom's foot on the floor, in the world, without the lift.
func _foot() -> Vector3:
	var w := _ways()
	return aim() + w[0] * (_reach_of(_stroke).x + _more) + w[1] * _lane


## Its foot and where the top of its handle points, in the hands' view: pushed over the floor ahead while `work` is 1, beside you at rest.
func _ends(work: float) -> Array:
	var cam := get_viewport().get_camera_3d()
	var v := cam.get_global_transform_interpolated().affine_inverse()
	var w := _ways()
	var r := _reach_of(_stroke)
	var lead := _reach_of(fposmod(_stroke + 0.07, 1.0)).x   # the hands go first, the head follows
	var foot: Vector3 = v * (_foot() + Vector3.UP * (0.006 + r.y))
	var top: Vector3 = v * (cam.global_position + w[0] * (0.02 + 0.42 * (lead + 0.05)) + w[1] * (0.3 + _lane * 0.35) + Vector3.UP * (-0.72 - 0.08 * lead))
	foot = Vector3(0.14, -1.08, -1.0).lerp(foot, work)   # at rest upright on your right, where the hands are when they sweep: no long way to go and stop
	top = Vector3(0.36, 0.02, -0.6).lerp(top, work)
	if _high > 0.0:   # up at a cobweb, wiped from side to side; on the way the head goes out ahead of you, or the broom would turn over in your face
		var up := smoothstep(0.0, 1.0, _high)
		var wipe := sin(_stroke * TAU)
		var foot_up := v * _web_at + Vector3(0.17 * wipe, 0.05 * cos(_stroke * TAU * 2.0) + 0.02, 0.1)
		var top_up := Vector3(0.24 + 0.05 * wipe, -0.62, -0.12)
		foot = foot.lerp(Vector3(0.1, -0.9, -1.9), up).lerp(Vector3(0.1, -0.9, -1.9).lerp(foot_up, up), up)
		top = top.lerp(Vector3(0.28, -0.95, -0.25), up).lerp(Vector3(0.28, -0.95, -0.25).lerp(top_up, up), up)
	return [foot, top]


## The broom in the hands' view, short of any wall.
func broom_pose(work: float) -> Transform3D:
	var c := get_viewport().get_camera_3d().get_global_transform_interpolated()
	var v := c.affine_inverse()
	var e := _ends(work)
	var foot: Vector3 = v * _back(c * (e[0] as Vector3), c.origin, _short.x)
	var top: Vector3 = v * (_back(c * (e[1] as Vector3), c.origin, _short.y) + Vector3.DOWN * _short.y * 0.7)   # and lower, not in your face
	var y := (top - foot).normalized()
	var face: Vector3 = Vector3.BACK.lerp(v.basis * -(_ways()[0] as Vector3), work)   # flat on to the way it goes
	var z := (face - y * y.dot(face)).normalized()
	return Transform3D(Basis(y.cross(z).normalized(), y, z), foot + Vector3.DOWN * _hands().stow * 0.9)


## `p` drawn in toward you by `m`, along the floor.
static func _back(p: Vector3, eye: Vector3, m: float) -> Vector3:
	var d := Vector3(p.x - eye.x, 0.0, p.z - eye.z)
	return p - d.normalized() * minf(m, maxf(0.0, d.length() - 0.1))


## How many m short of `p` a thing `size` to each side and ahead has to stay, or it is in a wall or the furniture.
func _too_far(p: Vector3, size: Vector2) -> float:
	var eye := get_viewport().get_camera_3d().global_position
	var from := Vector3(eye.x, maxf(p.y, inn.global_position.y + 0.12), eye.z)
	var d := Vector3(p.x - eye.x, 0.0, p.z - eye.z)
	var n := d.normalized()
	var most := 0.0
	for side in [0.0, size.x, -size.x]:
		var a: Vector3 = from + n.cross(Vector3.UP) * side
		var q := PhysicsRayQueryParameters3D.create(a, a + d + n * size.y, ~SnowTrails.DRIFT_BLOCK)
		q.exclude = [(_player() as CharacterBody3D).get_rid()]
		var hit := inn.get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider is StaticBody3D:
			most = maxf(most, d.length() + size.y - a.distance_to(hit.position))
	return most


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
	_cat_play -= dt
	if not GameState.n.get("broom", false) or not is_instance_valid(_held) or _leaving:
		return
	var h := _hands()
	var on_it := h.held_key_now() == "broom" and not GameState.ui_open and Usable.tool_held(get_tree())
	# let go of in the middle of a push, it is finished first, and the way back carries on into how you hold it at rest
	var to := 1.0 if on_it or _stroke > 0.05 and _stroke < DOWN.y else 0.0
	var k := 130.0 if to > _work else 60.0
	var tick := minf(dt, 0.033)
	_work_v += ((to - _work) * k - _work_v * 2.0 * sqrt(k)) * tick
	_work = clampf(_work + _work_v * tick, 0.0, 1.0)
	if not (webs and _web >= 0 and _high == 1.0 and webs.webs[_web].torn and _stroke < 0.85):   # a wipe is finished, web or no web
		_web = webs.looked_at(get_viewport().get_camera_3d(), _web) if webs and on_it else -1
	if _web >= 0:
		_web_at = inn.to_global(webs.webs[_web].mid)
	var was_high := _high
	_high = move_toward(_high, 1.0 if _web >= 0 else 0.0, dt * 2.6)
	if _high == 1.0 and was_high < 1.0:
		Sfx.play("broom_push", _web_at, 0.5, randf_range(1.15, 1.25))
	var before := _stroke
	if _high == 1.0 and _stroke > 0.3 and _web >= 0:
		webs.tear(_web, inn.to_local(get_viewport().get_camera_3d().global_transform * _held.global_transform * Vector3(0, 0.12, 0)))
		Sfx.play("broom_leaves", _web_at, 0.4, 1.3)
	var go_on := on_it and _work > 0.9
	if go_on or _stroke > 0.0:
		_stroke += dt / STROKE
		if _stroke >= 1.0:
			_stroke = _stroke - 1.0 if go_on else 0.0
			before = 0.0
			_pushes += 1
			_was = _next
	if _stroke > PUSH:   # on the way back it swings over to the next lane
		if before <= PUSH:
			var side := [0.14, -0.14, 0.0][_pushes % 3] as float
			_next = Vector3([0.05, -0.04, 0.0, -0.07, 0.03][_pushes % 5], side, side * -2.0)
		var over := _was.lerp(_next, smoothstep(PUSH, 1.0, _stroke))
		_more = over.x
		_lane = over.y
		_yaw = over.z
	var eye := get_viewport().get_camera_3d().global_transform
	var e := _ends(_work)
	for i in 2:   # short of the wall at once, and out again without a jump
		var m := _too_far(eye * (e[i] as Vector3), HEAD if i == 0 else Vector2(0.05, 0.12)) * (1.0 - _high)
		_short[i] = lerpf(_short[i], m, 1.0 - exp(-dt * (40.0 if m > _short[i] else 7.0)))
	_held.global_transform = broom_pose(_work).translated(Vector3.DOWN * (1.0 - h._swap) * 0.5)
	for a in [[_arm_r, GRIP_R, Vector3(0.62, -0.75, 0.05)], [_arm_l, 0.88, Vector3(-0.42, -0.75, -0.05)]]:
		var at: Vector3 = _held.global_transform * Vector3(0, a[1], 0)
		h._aim_arm(a[0], (a[0].get_parent() as Node3D).global_transform.affine_inverse() * at, (a[0].get_parent() as Node3D).global_basis.inverse() * (a[2] - at),
			(a[0].get_parent() as Node3D).global_basis.inverse() * _held.global_basis.y, false, Hands.ARM_SCALE, null)
		if not a[0].has_node(^"Joints"):
			FpArm.make(a[0])
		var pole := Vector3(0.7 * signf(a[2].x), -0.7, 0.0)   # square to the broom at the hand, the arm bends back to its shoulder: straight, the left one was a pole across the picture
		(a[0].get_node(^"Joints") as FpArm).reach(FpArm.elbow_at(a[0].global_transform * Vector3(0, 0, FpArm.WRIST), a[2], pole, Hands.ARM_SCALE), a[2], true)
	if on_it:   # not while a push plays out after you let go, or it would swallow your next click
		GameState.n["clickUsed"] = true
	var down := _work > 0.9 and _stroke > DOWN.x * 0.5 and _stroke < DOWN.y and _high < 0.05
	var head := inn.to_local(_back(_foot(), eye.origin, _short.x))
	var speed := 0.0
	if down:
		var w := _ways()
		var dir := inn.global_basis.inverse() * (w[0] as Vector3)
		var far := _reach_of(_stroke).x
		if not _down or before > _stroke:
			_was_far = far
			if dust:   # swept clean for good: later nights have the broom but no dust
				dust.flew.clear()
			Sfx.play("broom_push", _foot(), 0.75, randf_range(0.95, 1.06))
		var step := maxf(0.0, far - _was_far)
		_was_far = far
		speed = step / maxf(dt, 0.001)
		if step > 0.0005:
			var most := 0.05   # a slow frame goes over the floor in several steps, so no strip is left out
			var n := ceili(step / most)
			for i in n:
				if dust and not dust.gone:
					dust.sweep(head - dir * step * (1.0 - float(i + 1) / n), Vector2(dir.x, dir.z).normalized(), step / n, dt / n)
			if NpcPrints._inst and NpcPrints._inst.wet:
				NpcPrints._inst.wet.wipe(head, Vector2(dir.x, dir.z).normalized(), step)
	elif _down and dust:
		dust.lift()
		if int(dust.flew.get(FloorDust.LEAF, 0)) > 0:
			Sfx.play("broom_leaves", _foot(), 0.7, randf_range(0.94, 1.08))
		_cat_joins()
	_down = down
	# the straw, on a spring
	var want := clampf(speed * 0.055, 0.0, 0.1) if down else 0.0
	_bend_v += ((want - _bend) * 420.0 - _bend_v * 15.0) * minf(dt, 0.033)
	_bend = clampf(_bend + _bend_v * minf(dt, 0.033), -0.08, 0.13)
	for m in _straw:
		m.set_shader_parameter("bend", _bend)
		m.set_shader_parameter("press", clampf(_bend * 9.0, 0.0, 1.0))
	if dust and not dust.gone and dust.done() == FloorDust.DRIFTS.size() and not _down:   # the push that did it is played out
		_clean_up()


## Biscuit goes for a leaf that flies by, or sneezes in the dust.
func _cat_joins() -> void:
	var c := get_tree().get_first_node_in_group("cat") as Cat
	if c == null or c.carried or _cat_play > 0.0 or c.act != "":
		return
	var leaf := dust.last_leaf
	var at := inn.to_local(_foot())
	if at.distance_to(c.position) < 1.3:
		_cat_play = 9.0
		c.pose = "sit"   # nobody sleeps through this
		c.do_act("startle", 0.8)
		Sfx.play("cat_sneeze", c.global_position + Vector3.UP * 0.2)
	elif c.awake() and leaf != Vector3.INF and leaf.distance_to(c.position) < 3.0 and c.path.is_empty():
		_cat_play = 7.0
		c.face = Cat._face_to(at.x - c.position.x, at.z - c.position.z)
		c.do_act("bat", 1.4)


## All swept: a gust takes it out of the door. The broom stays in your hands: your boots leave wet marks for it all night.
func _clean_up() -> void:
	finish("swept")
	if dust:
		dust.away()
		dust = null
		webs.away()
		webs = null
		_gust()


## The broom goes back to its corner.
func put_back() -> void:
	if not GameState.n.get("broom", false) or HandMove.running > 0:
		return
	var h := _hands()
	var from := broom_pose(_work)
	_leaving = true
	GameState.n.broom = false
	var was := h.hand_off()
	HandMove.go(h, Hands.clone_item("Item_broom"), func(): return from, HandMove.world(func(): return _broom.global_transform),
		{"at": Vector3(0, GRIP_R, 0), "along": Vector3.UP, "r": 0.0165, "in_hand": true, "was": was, "out_t": 0.05, "move_t": 0.8, "arc": 0.03,
		"put": func():
			_broom.visible = true
			_leaving = false
			Sfx.play("wood", _broom.global_position, 0.4)})


## The door swings open for the wind and shuts behind it. Only the door you see: to the night it stays as it was.
func _gust() -> void:
	Sfx.play("dust_out", inn.to_global(FloorDust.DOOR + Vector3.UP), 0.9)
	var tw := create_tween()
	for c in inn.get_children():
		if c is DoorSwing and not c.keeper_open:
			_swing = c
	if _swing:
		_swing.keeper_open = true
		tw.tween_callback(func():
			if not GameState.n.get("doorOpen", false):
				_swing.keeper_open = false
			_swing = null).set_delay(3.2)
	tw.tween_callback(func(): Sfx.play("sparkle", null, 0.6)).set_delay(0.1)


# ---------------------------------------------------------------- the car keys, by the door

func _build_keys() -> void:
	var board := Hands.clone_item("Wake_keyhook")
	board.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * KEYS_K), HOOK_AT)
	add_child(board)
	keys = Hands.clone_item("Wake_keys")
	keys.transform = board.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.021))
	add_child(keys)
	var u := Usable.new()
	u.position = HOOK_AT
	u.radius = 1.8
	u.pick_radius = 0.3
	u.label = func(): return "" if keys == null or not keys.visible or busy or HandMove.running > 0 else "E: take the car keys"
	u.used.connect(func(_p): take_keys())
	add_child(u)


## Off the hook, up to your eyes with a jingle, and into your pocket.
func take_keys() -> void:
	if busy or HandMove.running > 0 or keys == null:
		return
	busy = true
	var h := _hands()
	var from := HandMove.world(func(): return keys.global_transform if is_instance_valid(keys) else global_transform)
	var seen := func() -> Transform3D: return (h.view_camera() as Node3D).global_transform * Transform3D(Basis.from_euler(Vector3(-1.0, 0.25, 0.0)).scaled(Vector3.ONE * KEYS_K), Vector3(0.05, -0.06, -0.42))
	var pocket := func() -> Transform3D: return (h.view_camera() as Node3D).global_transform * Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * KEYS_K), Vector3(0.24, -0.62, -0.3))
	var hand := {"at": Vector3(0, -0.045, -0.04), "along": Vector3.RIGHT, "pose": "flat", "palm_up": true, "clear": true}   # on the open palm: a fist hid them
	HandMove.go(h, Hands.clone_item("Wake_keys"), from, seen, hand.merged({"keep": true, "lift": 0.05, "move_t": 0.5,
		"taken": func():
			keys.visible = false
			Sfx.play("trinket", keys.global_position),
		"put": func(_was):
			var m := Hands.clone_item("Wake_keys")
			HandMove.go(h, m, func():   # they swing to a stop under the hand
				var s: float = m.get_meta("t", 0.0)
				return seen.call() * Transform3D(Basis(Vector3.BACK, 0.5 * sin(s * 13.0) * exp(-s * 4.0)), Vector3.ZERO), pocket, hand.merged({"in_hand": true, "out_t": 0.85, "move_t": 0.4, "back_t": 0.05, "arc": 0.0,
				"gone": func():
					busy = false
					if keys:
						keys.queue_free()
						keys = null}))
			m.create_tween().tween_method(func(s: float): m.set_meta("t", s), 0.0, 2.0, 2.0)
			Sfx.play("trinket", null, 0.8, 1.15)
			finish("keys")}))


# ---------------------------------------------------------------- Ada's envelope, in the empty pantry

func _build_envelope() -> void:
	envelope = Hands.clone_item("Wake_envelope")
	envelope.position = ENVELOPE_AT
	envelope.rotation = Vector3(-0.22, 0, 0)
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
	var hand := {"at": Vector3(0.078, 0.008, 0.0), "along": Vector3.RIGHT, "pose": "pinch", "tip": MatchStrike.PINCH, "back": Vector3.FORWARD, "clear": true}   # by its corner, the thumb in front: any further in, it goes through the paper
	var from := HandMove.world(func(): return envelope.global_transform if is_instance_valid(envelope) else global_transform)
	Sfx.play("paper", envelope.global_position)
	HandMove.go(h, Hands.clone_item("Wake_envelope"), from, seen, hand.merged({"keep": true, "arc": 0.03,
		"taken": func(): envelope.visible = false,
		"put": func(_was):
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
				get_tree().call_group("hud", "coin_fly", COINS))}))
