class_name TipJar
extends Node3D
## The tip jar on the kitchen counter (Kevin, 2027-01-02; docs/superpowers/specs/2027-01-02-tip-jar-design.md). A guest you fed tosses loose change into it,
## on top of the morning's tips. Full, you lean in (CloseView), a hammer breaks it, the coins pour over the counter, and three sweeps of your mitten bring
## them in; then the glass is brushed off and the next, bigger jar set down.
## `g.tipJar`: {n: coins in it, size: which jar, due: coins on the counter not swept up yet}. What is due is paid on loading.
## A child of the inn; everything is in the jar's own space: +x out of the counter toward you, -z to your right. Models: build_payoffs.py. Check: check_tip_jar.gd.

const AT := Vector3(-3.56, 0.861, -0.92)   ## the free end of the counter, left of the sink
const GLASS := preload("res://shaders/jar_glass.gdshader")
const MODEL := "res://assets/models/clay_payoffs.glb"
## Each jar: how many coins fill it, its radius, height and neck (as build_payoffs.py JARS), how many coins you see pour out.
const JARS := [[25, 0.074, 0.165, 0.056, 120], [50, 0.088, 0.205, 0.062, 150], [90, 0.104, 0.250, 0.074, 190], [140, 0.120, 0.300, 0.070, 240]]
const COIN_R := 0.0165
const COIN_T := 0.0056
const ROOM := Rect2(-0.335, -0.118, 0.565, 0.343)   ## the bare counter round it, x and z: the wall, the sink, its front edge and its end
const CROCK := Vector3(-0.245, 0.032, 0.078)        ## the spoon crock: x, z, radius
const CELL := 0.03
const SWEEPS := 3
const EYE := Vector3(0.47, 0.45, 0.01)
const LOOK := Vector3(0.045, 0.055, 0.02)
const ARM := 1.05
const RAISE := 0.55     ## s: the hammer comes up, ...
const BLOW := 0.13      ## ... and down
const SWEEP := 1.05     ## s: one sweep of the mitten, ...
const CARRY := 0.45     ## ... and your other hand away with them
const BRUSH := 0.9
const SET_DOWN := 1.1
const GRAVITY := 9.8

static var inst: TipJar

var state := ""         ## "", ready, blow, pour, wait, sweep, brush, set
var shown := 0.0        ## coins drawn in the jar, easing after g.tipJar.n
var view := CloseView.new()
var loose: Array = []   ## coins on the counter: {p, v, q, w, still, take}
var shards: Array = []  ## the same for the glass, with `node`
var _flights: Array = []   ## change on its way: {from, t, wait}
var _owed: Array = []      ## [guest, coins]: they toss it once their bowl is down
var _heap := {}
var _t := 0.0
var _sweep := 0
var _lot := []          ## what each sweep pays
var _jar: Node3D
var _fill: MultiMeshInstance3D
var _core: MeshInstance3D
var _cap: MultiMeshInstance3D
var _spill: MultiMeshInstance3D
var _air: MultiMeshInstance3D
var _glass := ShaderMaterial.new()
var _lib: Node
var _coin: Mesh
var _arms: WorldArms
var _fist: Node3D
var _palm: Node3D
var _cup: Node3D
var _hold: Array = []
var _hammer: Node3D
var _dust: GPUParticles3D
var _rng := RandomNumberGenerator.new()
var _p: Node3D
var _mgr: Node
var _hit := 0.0         ## the blow shakes your view, 1 .. 0


func _ready() -> void:
	name = "TipJar"
	inst = self
	position = AT
	_rng.seed = 7
	_glass.shader = GLASS
	_lib = (load(MODEL) as PackedScene).instantiate()
	_coin = (_lib.get_node("Payoff_coin").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh if not _lib.get_node("Payoff_coin") is MeshInstance3D else (_lib.get_node("Payoff_coin") as MeshInstance3D).mesh
	_spill = _many(260)
	_air = _many(16)
	_cap = _many(60)
	add_child(view)
	view.moved.connect(_show)
	_settle_up()
	_stand_jar()
	shown = _in()
	_fill_to(shown)
	_dust = Fx.sparks(40, 0.9, Vector2(0.06, 0.06), 1.1, true)
	_dust.position.y = 0.08
	add_child(_dust)
	var u := Usable.new()
	u.position = Vector3(0.05, 0.1, 0)
	u.radius = 1.6
	u.pick_radius = 0.22
	u.label = _label
	u.used.connect(begin)
	add_child(u)


func _exit_tree() -> void:
	if inst == self:
		inst = null
	if state != "" and is_instance_valid(_p):
		_p.hands.job = ""
	_lib.free()


# ---------------------------------------------------------------- what is in it

static func _g() -> Dictionary:
	if not GameState.g.get("tipJar") is Dictionary:
		GameState.g["tipJar"] = {"n": 0, "size": 0, "due": 0}
	return GameState.g.tipJar


static func _in() -> int:
	return int(_g().n)


static func jar_no() -> int:
	return clampi(int(_g().size), 0, JARS.size() - 1)


static func full() -> bool:
	return _in() >= int(JARS[jar_no()][0])


## Coins left on the counter when the game was quit.
func _settle_up() -> void:
	var due := int(_g().due)
	if due > 0:
		_g().due = 0
		_pay(due)


func _pay(c: int) -> void:
	GameState.g.coins = int(GameState.g.coins) + c
	GameState.g.earned = int(GameState.g.get("earned", 0)) + c


func here() -> bool:
	return int(GameState.g.night) > 1


func _label() -> String:
	if not here() or state != "" or HandMove.running > 0:
		return ""
	return "E: smash the tip jar" if full() else "Tip jar: %d of %d coins" % [_in(), JARS[jar_no()][0]]


## What a guest leaves on top of their tip.
static func change(g: Guest) -> int:
	return 0 if g.allergic else 3 + (2 if g.liked else 0) + (2 if g.chef else 0)


func _on_guest(kind: String, g: Guest) -> void:
	if kind == "fed" and here():
		var c := change(g)
		if c > 0:
			_owed.append([g, c])


## `c` coins fly in from `from` (global), one after the other. They count at once, so nothing is lost if you leave.
func toss(c: int, from: Vector3) -> void:
	var was := full()
	_g().n = _in() + c
	for i in c:
		_flights.append({"from": to_local(from), "t": -0.22 * i, "last": i == c - 1 and full() and not was, "spin": _rng.randf() * TAU})


# ---------------------------------------------------------------- how it looks

func _many(n: int) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.mesh = _coin
	m.multimesh.instance_count = n
	m.multimesh.visible_instance_count = 0
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(9, 4, 9))
	add_child(m)
	return m


func _piece(nm: String) -> Node3D:
	var o := _lib.get_node(nm).duplicate() as Node3D
	o.transform = Transform3D.IDENTITY
	for m: MeshInstance3D in ([o] if o is MeshInstance3D else []) + o.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("Glass") or nm.begins_with("Payoff_shard"):
			m.material_override = _glass
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o


## The inside's radius `y` m up.
static func wide(i: int, y: float) -> float:
	var R: float = JARS[i][1]
	var H: float = JARS[i][2]
	var N: float = JARS[i][3]
	return minf(R, remap(clampf(y / H, 0.66, 0.87), 0.66, 0.87, R, N)) - 0.0075


static func brim(i: int) -> float:
	return float(JARS[i][2]) * 0.80


func _stand_jar() -> void:
	if _jar:
		_jar.queue_free()
		_fill.queue_free()
	var i := jar_no()
	_jar = _piece("Tipjar_%d" % i)
	_jar.rotation.y = PI / 2   # its tag to the room
	add_child(_jar)
	# the coins against the glass, in rings from the floor up: only those and the top are ever seen
	var spots: Array[Transform3D] = []
	var y := 0.014
	while y < brim(i):
		var r := wide(i, y) - COIN_R * 0.86
		var k := int(TAU * r / (COIN_R * 1.55))
		for j in k:
			var a := TAU * (j + _rng.randf() * 0.5) / k
			var lean := _rng.randf_range(-0.2, 0.75)
			var b := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35))
			spots.append(Transform3D(b, Vector3(cos(a) * (r - 0.004 * absf(lean)), y + _rng.randf() * 0.005, sin(a) * r)))
		y += 0.0078
	_fill = _many(spots.size())
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the jar's dark middle casts for them
	for j in spots.size():
		_fill.multimesh.set_instance_transform(j, spots[j])
	_fill.set_meta("spots", spots)
	if _core == null:
		_core = MeshInstance3D.new()   # the dark between them, behind the rings
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 1.0
		c.radial_segments = 20
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("7A5418")
		m.roughness = 0.8
		c.material = m
		_core.mesh = c
		add_child(_core)
	_show_jar(here())


func _show_jar(on: bool) -> void:
	for n in [_jar, _fill, _cap, _core]:
		n.visible = on


static func level(i: int, coins: float) -> float:
	return 0.012 + (brim(i) - 0.012) * minf(1.0, coins / float(JARS[i][0]))


func _fill_to(coins: float) -> void:
	var i := jar_no()
	var y := level(i, coins)
	var spots: Array = _fill.get_meta("spots")
	var k := 0
	while k < spots.size() and spots[k].origin.y < y - 0.003:
		k += 1
	_fill.multimesh.visible_instance_count = k if coins > 0.0 else 0
	var few := mini(ceili(coins), 60)   # the first ones lie on the glass floor, one by one
	var r := wide(i, y) - COIN_R * 0.8
	var all := mini(60, int(r * r / (COIN_R * COIN_R) * 1.5))
	var n := mini(few, all) if k == 0 else all
	for j in n:
		var a := j * 2.39996
		var d := r * sqrt((j + 0.4) / all)
		var bump := 0.006 * sin(j * 3.1) + 0.010 * (1.0 - d / r)   # a little heap in the middle
		_cap.multimesh.set_instance_transform(j, Transform3D(Basis.from_euler(Vector3(0.28 * sin(j * 1.7), j * 2.1, 0.28 * cos(j * 2.3))), Vector3(cos(a) * d, y - 0.002 + maxf(-0.002, bump), sin(a) * d)))
	_cap.multimesh.visible_instance_count = n
	_core.visible = k > 0 and _jar.visible
	_core.scale = Vector3(r * 0.86, maxf(0.001, y - 0.016), r * 0.86)
	_core.position.y = 0.012 + _core.scale.y / 2.0


func _process(dt: float) -> void:
	if state == "":
		if _jar.visible != here():
			_show_jar(here())
			_fill_to(shown)
		if _mgr == null:   # the guests come after the cabin
			_mgr = get_tree().get_first_node_in_group("guests_mgr")
			if _mgr:
				_mgr.event.connect(_on_guest)
		_toss_owed()
	_fly(dt)


func _toss_owed() -> void:
	for o in _owed.duplicate():
		var g = o[0]
		if not is_instance_valid(g):   # the night is over: it still goes in
			_owed.erase(o)
			_g().n = _in() + int(o[1])
			shown = _in()
			_fill_to(shown)
		elif g.state == "asleep" or g.state == "fed" and g.lap == null and g.mgr.now > g.fed_at + 3.0:
			_owed.erase(o)
			var from: Vector3 = g.global_position + Vector3.UP * 1.15 * g.scale.y
			toss(int(o[1]), from + from.direction_to(global_position) * 0.35)
			g.face.emote("happy", 2.0)


func _fly(dt: float) -> void:
	var i := jar_no()
	var mouth := Vector3(0, float(JARS[i][2]) + 0.01, 0)
	var k := 0
	for f in _flights.duplicate():
		f.t += dt
		if f.t < 0.0:
			continue
		var a: Vector3 = f.from
		var way := clampf(a.distance_to(mouth) / 4.5, 0.45, 1.1)
		var q: float = f.t / way
		if f.t - dt <= 0.0:
			Sfx.play("flip", to_global(a), 0.4, 1.5)
		var at: Vector3
		if q < 1.0:
			at = a.lerp(mouth, q) + Vector3.UP * (0.35 + 0.10 * a.distance_to(mouth)) * 4.0 * q * (1.0 - q)
		else:
			at = mouth.lerp(Vector3(0, level(i, shown), 0), minf(1.0, (f.t - way) / 0.09))
		if f.t >= way + 0.09 or state != "":
			_flights.erase(f)
			shown = minf(_in(), shown + 1.0)
			_fill_to(shown)
			if state == "":
				Sfx.play(Sfx.either("tip_clink", "coins"), global_position, 0.9, 1.0 + 0.25 * minf(1.0, shown / float(JARS[i][0])))
				if f.last:
					shown = _in()
					Sfx.play(Sfx.either("jar_rattle", "coins_big"), global_position)
					get_tree().call_group("hud", "note", "The tip jar is full. Time for the hammer!")
			continue
		if k < 16:
			_air.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), f.t * 19.0 + f.spin), at))
			k += 1
	_air.multimesh.visible_instance_count = k


# ---------------------------------------------------------------- the blow

func begin(p: Node3D) -> void:
	if state != "" or not here() or not full() or GameState.ui_open:
		return
	_p = p
	for f in _flights:
		f.t = 99.0
	_build_hands()
	state = "ready"
	_t = 0.0
	_hit = 0.0
	view.aim(to_global(EYE), to_global(LOOK), 56.0)
	view.begin(p)


func _build_hands() -> void:
	_arms = WorldArms.new(_p.hands, Vector3.ZERO)
	_arms.size = ARM
	_arms.leans = true
	_arms.shoulder = Vector3(0.20, -0.40, 0.06)
	add_child(_arms)
	_arms.glow.light_cull_mask = 0xFFFFF
	_arms.glow.light_energy = 0.10
	_arms.glow.global_position = to_global(Vector3(0.45, 0.55, -0.1))
	_fist = _arms.arm("grip", false, 0.0155)
	_palm = _arms.arm("cradle", false)
	_cup = _arms.arm("cradle", true)
	_hold = [_arms.arm("cradle", false), _arms.arm("cradle", true)]
	_hammer = _piece("Payoff_hammer")
	_hammer.visible = false
	_hammer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hammer)


## Pressed while you lean in: E, the left button or the pad's.
func _unhandled_input(e: InputEvent) -> void:
	if state == "" or GameState.ui_open or not view.on:
		return
	if e.is_action_pressed("interact") or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		get_viewport().set_input_as_handled()
		press()


func press() -> void:
	if state == "ready" and _t >= RAISE:
		state = "blow"
		_t = 0.0
		Sfx.play("whoosh", global_position, 0.8)
	elif state == "wait":
		state = "sweep"
		_t = 0.0


func _smash() -> void:
	var i := jar_no()
	var total := _in()
	shown = 0.0
	# paid sweep by sweep, and owed until then
	_g().n = 0
	_g().due = total
	_g().size = mini(i + 1, JARS.size() - 1)
	GameState.save_game(false)
	_lot = []
	for k in SWEEPS:
		_lot.append(total * (k + 1) / SWEEPS - total * k / SWEEPS)
	_heap = {}
	loose = []
	var H := brim(i)
	for k in int(JARS[i][4]):
		var y := 0.012 + H * _rng.randf()
		var r := wide(i, y) * sqrt(_rng.randf())
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var push := _rng.randf_range(0.15, 0.95) * (0.45 + y / H)
		loose.append({"p": out * r + Vector3.UP * y, "v": out * push + Vector3(-0.10, _rng.randf_range(0.1, 1.5) * y / H, 0.10), "q": Quaternion.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)),
			"w": Vector3(_rng.randf_range(-16, 16), _rng.randf_range(-9, 9), _rng.randf_range(-16, 16)), "still": false, "take": -1})
	shards = []
	for k in 18 + i * 3:
		var n := _piece("Payoff_shard_%d" % (k % 3))
		var a := k * 2.4
		var y := float(JARS[i][2]) * (0.1 + 0.85 * ((k * 7) % 18) / 18.0)
		_loose_bit(n, Vector3(cos(a) * float(JARS[i][1]), y, sin(a) * float(JARS[i][1])), Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.5, 1.5) + Vector3.UP * _rng.randf_range(0.4, 1.9), _rng.randf_range(0.7, 1.25))
	var tag := _piece("Tipjar_%d" % i)   # the tag and its string come down with it
	for m in tag.find_children("Glass*", "", true, false):
		m.visible = false
	_loose_bit(tag, Vector3.ZERO, Vector3(0.35, 0.5, 0.25), 1.0)
	shards[-1].q = Quaternion(Vector3.UP, PI / 2)
	shards[-1].w = Vector3(0, 0, -5)
	shards[-1].tag = true
	_show_jar(false)
	_dust.restart()
	_hit = 1.0
	Sfx.play(Sfx.either("jar_smash", "crash_glass"), global_position, 1.0, 1.0)
	Sfx.play("coins_big", global_position, 1.0, 0.9)   # the coins over the glass, and the prize over both
	Sfx.play("jackpot", global_position, 0.8)
	for g in get_tree().get_nodes_in_group("guests"):   # whoever is awake in the room cheers
		if g is Guest and g.state in ["sitting", "fed"]:
			g.face.emote("excited", 3.0)
	get_tree().call_group("cat", "hear", global_position)


func _loose_bit(n: Node3D, at: Vector3, v: Vector3, size: float) -> void:
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.scale = Vector3.ONE * size
	n.position = at
	add_child(n)
	shards.append({"node": n, "p": at, "v": v, "q": Quaternion.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)), "w": Vector3(_rng.randf_range(-12, 12), _rng.randf_range(-8, 8), _rng.randf_range(-12, 12)), "still": false, "take": -1, "tag": false, "size": size})


## Falls, bounces off the counter and what stands round it, slides, and lies still on whatever is under it.
func _tumble(c: Dictionary, dt: float, heap: bool) -> void:
	if c.still:
		return
	c.v.y -= GRAVITY * dt
	c.p += c.v * dt
	c.q = (Quaternion.from_euler(c.w * dt) * c.q).normalized()
	var m := COIN_R
	for s in [[0, ROOM.position.x + m, ROOM.end.x - m], [2, ROOM.position.y + m, ROOM.end.y - m]]:
		var ax: int = s[0]
		if c.p[ax] < s[1] or c.p[ax] > s[2]:
			c.p[ax] = clampf(c.p[ax], s[1], s[2])
			c.v[ax] *= -0.25
	var off := Vector2(c.p.x - CROCK.x, c.p.z - CROCK.y)
	if off.length() < CROCK.z + m:
		off = off.normalized() * (CROCK.z + m)
		c.p.x = clampf(CROCK.x + off.x, ROOM.position.x + m, ROOM.end.x - m)
		c.p.z = CROCK.y + off.y
	var cell := Vector2i(floori(c.p.x / CELL), floori(c.p.z / CELL))
	var ground: float = _heap.get(cell, 0.0)
	if c.p.y > ground or c.v.y > 0.0:
		return
	c.p.y = ground
	if c.v.y < -0.35:
		c.v = Vector3(c.v.x * 0.6, -c.v.y * 0.32, c.v.z * 0.6)
		c.w *= 0.5
		return
	c.v.y = 0.0
	var low := cell   # off a steep heap it slides down
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if float(_heap.get(cell + d, 0.0)) < float(_heap.get(low, 0.0)) - COIN_T * 1.6 and ROOM.grow(-m).has_point(Vector2(cell + d) * CELL + Vector2.ONE * CELL / 2):
			low = cell + d
	if low != cell:
		c.v += Vector3(low.x - cell.x, 0, low.y - cell.y) * 0.16
	c.v *= exp(-dt * 11.0)
	if low == cell and Vector2(c.v.x, c.v.z).length() < 0.05:
		c.still = true
		c.v = Vector3.ZERO
		var tilt := 0.0 if ground == 0.0 else 0.22
		c.flat = Quaternion.from_euler(Vector3(_rng.randf_range(-tilt, tilt), _rng.randf() * TAU, _rng.randf_range(-tilt, tilt)))
		if c.get("tag", false):
			c.flat = Quaternion(Vector3.UP, PI / 2) * Quaternion(Vector3.RIGHT, -PI / 2)   # on its back, to be read
			c.p.y += 0.0
		if heap:
			_heap[cell] = ground + COIN_T * 0.72


func _draw_loose(dt: float) -> void:
	for c in loose + shards:
		if c.still and c.has("flat"):
			c.q = (c.q as Quaternion).slerp(c.flat, 1.0 - exp(-dt * 22.0))
	_spill.multimesh.visible_instance_count = loose.size()
	for k in loose.size():
		_spill.multimesh.set_instance_transform(k, Transform3D(Basis(loose[k].q), loose[k].p))
	for s in shards:
		s.node.transform = Transform3D(Basis(s.q).scaled(Vector3.ONE * s.size), s.p)


# ---------------------------------------------------------------- your hands

## The hammer, `k` 0 drawn back .. 1 on the glass.
func _hammer_at(k: float) -> Transform3D:
	var i := jar_no()
	var R: float = JARS[i][1]
	var n := Vector3(0.62, 0.52, -0.58).normalized()
	var hit := Vector3(0, float(JARS[i][2]) * 0.60, 0) + Vector3(n.x, 0.0, n.z).normalized() * R + n * 0.060
	var z := -n
	var y := Vector3(-0.45, 0.62, 0.20)
	y = (y - z * y.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	var foot := hit - b * Vector3(0, 0.290, 0)
	var back := Basis(b.x, -0.80) * b
	return Transform3D(Basis(back.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), k)), foot + Vector3(-0.10, 0.10, 0.03) * (1.0 - k))


## Every frame after your eyes have moved.
func _show(dt: float) -> void:
	if state == "":
		if view.k == 0.0 and _arms:
			_arms.queue_free()
			_arms = null
			_hammer.queue_free()
			_hammer = null
		return
	if not is_instance_valid(_p) or not view.on:   # something else took your eyes: it is all yours anyway
		_all_in()
		return
	_t += dt
	for n: Node3D in [_fist, _palm, _cup] + _hold:
		n.visible = false
	_hit = maxf(0.0, _hit - dt * 3.2)
	if _hit > 0.0:
		view.global_transform = view.global_transform.translated_local(Vector3(sin(_t * 91.0), cos(_t * 77.0), 0) * 0.007 * _hit * _hit * (1.0 if not GameState.settings.get("calm", false) else 0.0))
	var steps := maxi(1, ceili(dt / 0.0085))
	for s in steps:
		for c in loose:
			_tumble(c, dt / steps, true)
		for c in shards:
			_tumble(c, dt / steps, false)
	_p.hands.job = {"ready": "E: swing" if _t >= RAISE else "", "wait": "E: sweep up the coins"}.get(state, "")
	match state:
		"ready":
			if CloseView.stepped():
				_leave()
				return
			var up := smoothstep(0.0, 1.0, _t / RAISE)
			var x := _hammer_at(0.0)
			_swing(x.translated(Vector3(0.30, -0.55, -0.20) * (1.0 - up) + Vector3.UP * 0.006 * sin(_t * 3.0)))
		"blow":
			var k := minf(1.0, _t / BLOW)
			_swing(_hammer_at(k * k))
			if k >= 1.0:
				_smash()
				state = "pour"
				_t = 0.0
		"pour":
			# through the jar a little, then up and away
			var on := smoothstep(0.0, 0.07, _t)
			var off := smoothstep(0.16, 0.75, _t)
			var i := maxi(0, jar_no() - 1)
			var x := _last.translated(-_last.basis.z.normalized() * -0.05 * on)
			_swing(x.translated(Vector3(0.34, -0.50, -0.34) * off + Vector3.UP * 0.20 * sin(PI * off)))
			_hammer.visible = off < 1.0 and i >= 0
			if _t > 1.15 and (loose.all(func(c): return c.still) or _t > 2.6):
				for c in loose:
					c.still = true
				_share_out()
				state = "wait"
				_t = 0.0
		"sweep":
			_sweep_hand()
		"brush":
			_brush_hand(dt)
		"set":
			_set_hand()
	if not loose.is_empty() or not shards.is_empty():
		_draw_loose(dt)
	elif _spill.multimesh.visible_instance_count:
		_spill.multimesh.visible_instance_count = 0


var _last := Transform3D()

func _swing(x: Transform3D) -> void:
	if state != "pour":
		_last = x
	_hammer.visible = true
	_hammer.transform = x
	var w := _hammer.global_transform
	_arms.reach(_fist, w * Vector3(0, 0.075, 0), w.basis.y.normalized())


## Which sweep takes which coin: from your right to your left, a third each.
func _share_out() -> void:
	var by := loose.duplicate()
	by.sort_custom(func(a, b): return a.p.z < b.p.z)
	for k in by.size():
		by[k].take = mini(SWEEPS - 1, k * SWEEPS / by.size())
	_sweep = 0


func _sweep_hand() -> void:
	var mine := loose.filter(func(c): return c.take == _sweep)
	var z := 0.0
	for c in mine:
		z += c.p.z / mine.size()
		if not c.has("from"):
			c.from = c.p
			c.jit = Vector2(_rng.randf_range(0.0, 0.05), _rng.randf())
	if _t < 0.02:
		_lot_z = clampf(z, -0.10, 0.16)
	var edge := ROOM.end.x
	var down := smoothstep(0.0, 0.24, _t)
	var pull := smoothstep(0.22, 0.85, _t / SWEEP * 1.05)
	var away := smoothstep(SWEEP - 0.1, SWEEP + CARRY, _t)
	var far := Vector3(-0.095, 0.055, _lot_z)
	var at := far + Vector3(0.20, 0.20, -0.06) * (1.0 - down)
	at = at.lerp(Vector3(edge + 0.03, 0.045, _lot_z), pull) + Vector3(0.18, -0.10, -0.25) * away
	# the other hand waits under the edge, palm up
	var cup := Vector3(edge + 0.075, -0.035, _lot_z + 0.01) + Vector3(0.16, -0.32, 0.10) * (1.0 - down) + Vector3(0.14, -0.42, 0.12) * away
	_flat_hand(_palm, at, Vector3.UP)
	_flat_hand(_cup, cup + Vector3(0, -0.02, 0), Vector3.DOWN)
	if _said < 1 and pull > 0.02:
		_said = 1
		Sfx.play(Sfx.either("coins_sweep", "coins"), global_position, 1.0)
	var n := 0
	for c in mine:
		var lead: float = at.x + 0.035 + c.jit.x
		if pull > 0.0 and lead > c.from.x and not c.has("fell"):
			c.p = Vector3(maxf(c.from.x, lead), minf(c.from.y, 0.02 + c.jit.y * 0.012), lerpf(c.from.z, _lot_z + (c.jit.y - 0.5) * 0.10, pull))
			if c.p.x > edge + 0.01:
				c.fell = _t
		if c.has("fell"):   # over the edge, into your hand
			var q := minf(1.0, (_t - float(c.fell)) / 0.13)
			var a := n * 2.4
			var slot := cup + Vector3(cos(a) * 0.030 * sqrt(float(n % 9) / 9.0), 0.004 + 0.0042 * floorf(n / 9.0), sin(a) * 0.038 * sqrt(float(n % 9) / 9.0))
			c.p = Vector3(edge + 0.01, 0.005, lerpf(c.from.z, _lot_z, 0.8)).lerp(slot, q * q)
			n += 1
	if _t >= SWEEP + CARRY * 0.35 and _said < 2:
		_said = 2
		var pay := int(_lot[_sweep])
		_g().due = int(_g().due) - pay
		_pay(pay)
		if pay > 0:
			get_tree().call_group("hud", "coin_fly", pay)
	if _t >= SWEEP + CARRY:
		loose = loose.filter(func(c): return c.take != _sweep)
		_said = 0
		_t = 0.0
		_sweep += 1
		state = "wait" if _sweep < SWEEPS else "brush"


var _said := 0
var _lot_z := 0.0


## A mitten held level: `back` is where the back of the hand faces. The forearm comes straight from your shoulder.
func _flat_hand(a: Node3D, at: Vector3, back: Vector3) -> void:
	var g := to_global(at)
	var sh := _arms._shoulder(a)
	var d := (sh - g).normalized()
	var b := (global_basis * back).normalized()
	_arms._hands._aim_arm(a, g, (d - b * d.dot(b) * 0.75).normalized(), global_basis.z, false, _arms.size, b)
	_arms.straight(a)


## The glass off the counter, in one go from the wall to the edge and down.
func _brush_hand(dt: float) -> void:
	var down := smoothstep(0.0, 0.22, _t)
	var pull := smoothstep(0.20, BRUSH, _t)
	var away := smoothstep(BRUSH, BRUSH + 0.3, _t)
	var at := (Vector3(-0.09, 0.05, 0.0) + Vector3(0.22, 0.20, -0.08) * (1.0 - down)).lerp(Vector3(ROOM.end.x + 0.06, 0.05, 0.0), pull) + Vector3(0.20, -0.2, -0.25) * away
	_flat_hand(_palm, at, Vector3.UP)
	if _said < 1 and pull > 0.03:
		_said = 1
		Sfx.play("sweep_clear", global_position, 0.8)
	for s in shards:
		s.still = true
		if s.has("fall"):
			s.fall += GRAVITY * dt
			s.p += Vector3(0.5, -s.fall, 0) * dt
			s.node.visible = s.p.y > -0.75
		elif at.x + 0.04 > s.p.x and pull > 0.0:
			s.p.x = at.x + 0.04
			if s.p.x > ROOM.end.x:
				s.fall = 0.3
	if _t >= BRUSH + 0.3:
		_clear_glass()
		_stand_jar()
		shown = _in()   # somebody may have tossed some in meanwhile
		_fill_to(shown)
		_said = 0
		state = "set"
		_t = 0.0
		_set_hand()


func _clear_glass() -> void:
	for s in shards:
		s.node.queue_free()
	shards = []


## The next jar, in both hands from below the edge.
func _set_hand() -> void:
	var k := minf(1.0, _t / SET_DOWN)
	var e := smoothstep(0.0, 1.0, k)
	var at := Vector3(0.50, -0.50, 0.0).lerp(Vector3.ZERO, e) + Vector3.UP * 0.42 * sin(PI * minf(1.0, e))* (1.0 - e * 0.35)
	var off := smoothstep(SET_DOWN, SET_DOWN + 0.4, _t)
	if k >= 1.0:
		at = Vector3.ZERO
		if _said < 1:
			_said = 1
			Sfx.play(Sfx.either("jar_set", "pick_glass"), global_position, 1.0)
	_jar.position = at
	var R: float = JARS[jar_no()][1]
	var H: float = JARS[jar_no()][2]
	for s in 2:
		var side := Vector3(0.1, 0, -1.0 if s == 0 else 1.0).normalized()
		var h := at + Vector3(0.0, H * 0.46, 0) + side * (R + 0.014 + 0.11 * off) + Vector3(0.28, -0.16, 0) * off
		var g := to_global(h)
		var b := (global_basis * side).normalized()
		var d := (_arms._shoulder(_hold[s]) - g).normalized()
		_arms._hands._aim_arm(_hold[s], g, (d - b * d.dot(b) * 0.8).normalized(), b.cross(d), false, _arms.size, b)
		_arms.straight(_hold[s])
		_hold[s].visible = off < 1.0
	if off >= 1.0:
		_jar.position = Vector3.ZERO
		_said = 0
		_leave()


func _leave() -> void:
	state = ""
	_t = 0.0
	view.on = false
	_p.hands.job = ""
	for n: Node3D in [_fist, _palm, _cup] + _hold + [_hammer]:
		n.visible = false


## Left halfway: every coin is in your pocket and the next jar stands there.
func _all_in() -> void:
	var broke := state not in ["ready", "blow", "set"]
	_settle_up()
	loose = []
	_spill.multimesh.visible_instance_count = 0
	_clear_glass()
	if broke:
		_stand_jar()
		shown = _in()
		_fill_to(shown)
	_jar.position = Vector3.ZERO
	_said = 0
	_leave()
