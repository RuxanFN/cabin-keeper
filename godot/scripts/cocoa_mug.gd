class_name CocoaMug
extends Node3D
## Pouring a mug of cocoa by hand, on the hearthstone: your view leans in (CloseView), your left mitten sets the mug down, your right one takes
## the kettle by its grip. Hold E or the mouse button and it tips and pours; let go to stop, and what is in the air still lands. A gold band
## inside the mug shows where to stop. A perfect mug gets three marshmallows, dropped from your fingers over it (`drop`). Then you pick it up.
## The rule of the pour is CocoaPour; the game state (kettle, cup, coins) belongs to cocoa.gd, called back when a part is done.
## A step back leaves: before anything is poured the kettle just goes back; later the mug counts as it stands.

const AT := Vector3(-1.08, 0.14, -1.97)      ## the mug's foot, by the kettle's place
const HANDLE := -1.25                        ## its handle toward you, a little to the right
const GRIP := Vector3(0.0, 0.31, 0.0)        ## the kettle's wooden grip (along its x), ...
const GRIP_R := 0.019                        ## ... and how thick it is
const MUG_GRIP := Vector3(0.0765, 0.060, 0.0)
const TOP_Y := 0.0895                        ## m, the cocoa's top in the model
const EYE := Vector3(-0.17, 0.80, 0.74)      ## from the mug's foot
const LOOK := Vector3(0.07, 0.15, 0.0)
const FOV := 35.0

const POUR_MIN := 0.12      ## less than this is a slip of the finger: the pour goes on
const POUR_SHOW := 1.25     ## the full mug settles this long before the marshmallows

const DROP_Y := 0.245       ## m over the mug's foot, the marshmallow in your fingers
const IN := 0.036           ## m off the middle it may fall and still go in, ...
const IN_GOLD := 0.0158     ## ... the golden one ...
const RIM_HIT := 0.0585     ## ... and bounce off the rim
const AWAY := Vector3(0.30, 0.20, 0.45)   ## where the fingers come from
const AIM := 0.0004         ## m of hand per pixel of mouse
const DROP_TIME := 14.0
const DROP_SHOW := 0.9

var cc: Cocoa
var pour := {}              ## {sim, fill, brim, g, p, hold, calm}; empty when not pouring
var drop := {}              ## {t, aim, left, fall, in_mug, gold, sd, wob}
var pour_hold := 0.0        ## s the graded mug still stands there
var view := CloseView.new()
var _graded := {}
var _shown := 0.0           ## s left to look at the last marshmallow
var _left_it := false       ## nothing was poured: the mug goes away again
var _up := 0.0              ## s since the mug came
var _sim: CocoaPour
var _mug: Node3D
var _top: MeshInstance3D
var _mallows: Array[MeshInstance3D] = []
var _band: ShaderMaterial
var _stream: MeshInstance3D
var _spill: Node3D
var _ring: MeshInstance3D
var _kettle: Node3D
var _home: Transform3D
var _arms: WorldArms
var _right: Node3D          ## on the kettle
var _left: Node3D           ## sets the mug down
var _pinch: Node3D
var _fingers: Node3D        ## the marshmallow in them
var _next := 1.0            ## 0 they just let go .. 1 the next one is over the mug
var _hand := AWAY
var _move: HandMove         ## the mug on its way to your hand


func _ready() -> void:
	add_child(view)
	view.moved.connect(_hands_on)


func active() -> bool:
	return _sim != null


## The mug is filled but still on the hearth, or on its way up: not in your hand yet.
func giving() -> bool:
	return _sim != null or is_instance_valid(_move)


# ---------------------------------------------------------------- the pour

func start_pour(brim: bool) -> void:
	_close()
	var c := 0.93 if brim else 0.7 + randf() * 0.2
	_sim = CocoaPour.new()
	pour = {"sim": _sim, "fill": 0.0, "brim": brim, "hold": null, "calm": 0.0,
		"g": Vector2(0.86, 0.99) if brim else Vector2(c - 0.1, c + 0.1), "p": Vector2(0.915, 0.95) if brim else Vector2(c - 0.03, c + 0.03)}
	_open()
	Sfx.play("kettle_lid")


func _pouring() -> bool:
	return pour.hold if pour.hold != null else Keys.hold_or_tap("tap_pour", Usable.held())


func update_pour(dt: float, left := false) -> void:
	var near := cc.near(Cocoa.KETTLE_AT, 2.6) and not left
	pour["left"] = pour.get("left", false) or not near
	var hold: bool = not pour.left and pour.fill < 1.06 and _pouring()
	_sim.step(dt, hold)
	pour.fill = _sim.fill()
	if not _sim.air.is_empty():   # higher as the mug fills: you can stop by ear
		Sfx.hold("cocoa", 0.6, 0.8 + minf(pour.fill, 1.0) * 0.75)
	if pour.left and _sim.quiet() and pour.fill < POUR_MIN:   # nothing much in it: you thought better of it
		pour = {}
		_left_it = true
		view.on = false
		return
	pour.calm = pour.calm + dt if not hold and _sim.quiet() and pour.fill >= POUR_MIN else 0.0
	if pour.calm < 0.12:
		return
	_graded = pour
	pour = {}
	pour_hold = POUR_SHOW
	GameState.n["cupFill"] = minf(_graded.fill, 1.0)
	GameState.n["mallows"] = 0
	cc.on_pour_done(_graded)


# ---------------------------------------------------------------- the marshmallows

func start_drop(gold: bool) -> void:
	drop = {"t": 0.0, "aim": 0.0, "left": 3, "fall": [], "in_mug": [], "gold": gold, "sd": randf() * 6.0, "wob": randf() < 0.4}


## How far your hand has drifted, m: the mouse brings it back over the mug.
static func sway(d: Dictionary) -> float:
	if d.wob:
		return 0.099 * sin(d.t * 1.2 + d.sd) + 0.045 * sin(d.t * 3.1 + d.sd)
	return 0.135 * sin(d.t * 1.25 + d.sd)


static func off(d: Dictionary) -> float:
	return d.aim - sway(d)


func drop_one() -> void:
	if drop.is_empty() or drop.left <= 0:
		return
	drop.left -= 1
	var gold: bool = drop.gold and drop.left == 0
	drop.fall.append({"at": Vector3(off(drop), DROP_Y, 0.0), "v": Vector3.ZERO, "gold": gold, "done": false, "in": false, "node": _mallow(gold)})
	_next = 0.0
	if _fingers:
		_fingers.queue_free()
		_fingers = null
	Sfx.play("mallow_take")


func update_drop(dt: float) -> void:
	var D := drop
	D.t += dt
	for m in D.fall:
		if m.done:
			continue
		var was: float = m.at.y
		m.v.y -= CocoaPour.GRAV * dt
		m.at += m.v * dt
		if m.v.y < 0.0 and was > CocoaPour.RIM and m.at.y <= CocoaPour.RIM:
			var d := absf(m.at.x)
			if d <= (IN_GOLD if m.gold else IN):
				m.done = true
				m["in"] = true
				_land(m)
			elif d <= RIM_HIT:   # clips the rim and bounces off
				m.v = Vector3(signf(m.at.x) * 0.22, 0.75, 0.12)
				m.at.y = CocoaPour.RIM
				Sfx.play("pick_look")
		if not m.done and m.at.y <= 0.008:
			m.done = true
			m.at.y = 0.008
	if (D.left <= 0 and D.fall.all(func(m): return m.done)) or D.t > DROP_TIME:
		drop = {}
		_shown = DROP_SHOW
		GameState.n["mallows"] = D.in_mug.size()
		cc.on_drop_done(D)


## Into the cocoa with a plop: it floats there from now on.
func _land(m: Dictionary) -> void:
	var i: int = drop.in_mug.size()
	drop.in_mug.append(m)
	Sfx.play("mallow_plop")
	if m.gold:
		Sfx.play("perfect_hit")
	_float(_mallows[i], m.gold)
	var c = Liquids.cup_of(_top)
	if c:
		c.p[i] = Vector2(m.at.x, 0.0).rotated(-_mug.rotation.y).limit_length(CocoaPour.INNER - c.rad[i])
		c.v[i] = Vector2.ZERO
		c.ring_v -= 0.09
		c.dev_v += Vector2(m.at.x, 0.004) * 30.0
		c._calm = 0.0
	if is_instance_valid(m.node):
		m.node.queue_free()


static func _float(mallow: MeshInstance3D, gold: bool) -> void:
	mallow.visible = true
	if gold:
		mallow.material_override = golden(mallow)


static func golden(mallow: MeshInstance3D) -> Material:
	var g := (mallow.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	g.albedo_color = Color(1.0, 0.72, 0.22)
	g.emission_enabled = true
	g.emission = Color(0.9, 0.5, 0.08)
	g.emission_energy_multiplier = 0.35
	return g


## A marshmallow of its own, its middle at the node.
func _mallow(gold: bool) -> Node3D:
	var n := Node3D.new()
	var src := _mallows[0]
	var m := MeshInstance3D.new()
	m.mesh = src.mesh
	m.position = -src.mesh.get_aabb().get_center()
	if gold:
		m.material_override = golden(src)
	n.add_child(m)
	n.visible = false
	add_child(n)
	return n


# ---------------------------------------------------------------- a mug as full and as topped as it is (the held one too: cocoa.gd)

static func dress(mug: Node3D, fill: float, mallows: int, gold := false) -> void:
	var top := mug.find_child("CocoaTop", true, false) as MeshInstance3D
	top.position.y = CocoaPour.level(fill) - TOP_Y
	for i in 3:
		var m := top.get_node("Mallow%d" % i) as MeshInstance3D
		m.visible = i < mallows
		if gold and i == mallows - 1:
			_float(m, true)


# ---------------------------------------------------------------- the stage

func _open() -> void:
	var p := get_tree().get_first_node_in_group("player")
	_left_it = false
	_up = 0.0
	_hand = AWAY
	_next = 1.0
	_shown = 0.0
	_mug = Hands.clone_item("Item_mug")
	_mug.position = AT
	_mug.rotation.y = HANDLE
	dress(_mug, 0.0, 0)
	add_child(_mug)
	_top = _mug.find_child("CocoaTop", true, false)
	_top.visible = false
	_mallows = []
	for i in 3:
		_mallows.append(_top.get_node("Mallow%d" % i))
	_band = ShaderMaterial.new()
	_band.shader = load("res://shaders/cocoa_band.gdshader")
	_paint_band()
	(_mug.find_child("MugGlaze", true, false) as MeshInstance3D).material_overlay = _band
	_spill = Hands.clone_item("Cocoa_spill")
	_spill.position = AT
	_spill.visible = false
	add_child(_spill)
	_stream = MeshInstance3D.new()
	_stream.mesh = ImmediateMesh.new()
	_stream.position = AT
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.material_override = _cocoa_look()
	add_child(_stream)
	_ring = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 0.058
	_ring.mesh = q
	_ring.material_override = ShaderMaterial.new()
	_ring.material_override.shader = load("res://shaders/drop_ring.gdshader")
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_kettle = (get_parent().get_parent() as Node).dress.model.get_node_or_null("Item_kettle")
	if _kettle:
		_home = _kettle.global_transform
	_arms = WorldArms.new(p.hands, to_global(AT + Vector3(-0.7, 1.0, 0.9)))
	add_child(_arms)
	_right = _arms.arm("grip", false, GRIP_R)
	_left = _arms.arm("grip", true, 0.0066)
	_pinch = _arms.arm("pinch", false)
	view.aim(to_global(AT + EYE), to_global(AT + LOOK), FOV)
	view.begin(p)


func _paint_band() -> void:
	_band.set_shader_parameter("good", Vector2(CocoaPour.level(pour.g.x), CocoaPour.level(pour.g.y)))
	_band.set_shader_parameter("gold", Vector2(CocoaPour.level(pour.p.x), CocoaPour.level(pour.p.y)))


func _cocoa_look() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.115, 0.055)
	m.roughness = 0.22
	return m


func _close() -> void:
	if _kettle and _sim:
		_kettle.global_transform = _home
	if _sim and _spill.visible:   # what ran over dries up by itself
		_spill.reparent(cc)
		var dry := _spill.create_tween()
		dry.tween_property(_spill.get_node("Puddle"), "scale", Vector3(0.05, 1, 0.05), 8.0)
		dry.tween_callback(_spill.queue_free)
	for c in get_children():
		if c != view:
			c.queue_free()
	_sim = null
	_mug = null
	_kettle = null
	_fingers = null
	pour = {}
	drop = {}
	pour_hold = 0.0


func _exit_tree() -> void:
	if _kettle and _sim and is_instance_valid(_kettle) and _kettle.is_inside_tree():
		_kettle.global_transform = _home


func _process(dt: float) -> void:
	if _sim == null or GameState.ui_open:   # a menu holds the pour, it does not end it
		return
	if not view.on and view.k == 0.0:   # your own eyes again, while the kettle still goes home
		_hands_on(dt)
		if _sim == null:
			return
	var back := Input.is_action_just_pressed("back")
	_up = maxf(0.0, minf(_up, 0.6) - dt) if _left_it else _up + dt
	_next = minf(1.0, _next + dt / 0.45)
	if not pour.is_empty():
		update_pour(dt, back)
		return
	_sim.step(dt, false, true)   # the kettle goes back, the last drops land
	if pour_hold > 0.0:
		pour_hold -= dt
		return
	if not drop.is_empty():
		if back or not cc.near(Cocoa.KETTLE_AT, 2.6):   # that will do
			drop.left = 0
		drop.aim = clampf(drop.aim + Input.get_axis("left", "right") * dt * 0.28, -0.22, 0.22)
		update_drop(dt)
		return
	_shown -= dt
	if _shown <= 0.0 and not _graded.is_empty() and _sim.slide == 0.0:
		_take()


func _input(e: InputEvent) -> void:
	if GameState.ui_open or _sim == null or not view.on:
		return
	if e is InputEventMouseMotion:
		if not drop.is_empty():
			drop.aim = clampf(drop.aim + e.relative.x * AIM * float(GameState.settings.get("sens", 1.0)), -0.22, 0.22)
		get_viewport().set_input_as_handled()   # the view holds still while your hands are at it
	elif e.is_action_pressed("interact") or e is InputEventMouseButton and e.pressed:
		if not drop.is_empty() and pour_hold <= 0.0 and _next >= 1.0 and (not e is InputEventMouseButton or e.button_index == MOUSE_BUTTON_LEFT):
			drop_one()
		get_viewport().set_input_as_handled()   # nor does the wheel change what you hold


## Up off the hearth by its handle and into your hand.
func _take() -> void:
	_graded = {}
	view.on = false
	var h := cc._hands()
	if h == null or not GameState.n.get("cup"):
		return
	var here := _mug
	var from := here.global_transform
	var n: Dictionary = GameState.n
	var held := Hands.clone_item("Item_mug")
	dress(held, float(n.get("cupFill", 1.0)), int(n.get("mallows", 0)), bool(n.get("goldMallow", false)))
	_move = HandMove.go(h, held, HandMove.world(func(): return from), func(): return h.hand_at() * Cocoa.mug_held(),
		{"at": MUG_GRIP, "along": Vector3.UP, "r": 0.0066, "keep": true, "clear": true, "out_t": CloseView.EASE * 0.9, "move_t": 0.6,
		"taken": _lifted.bind(here),
		"put": func(was: Transform3D):
			_move = null
			h.hand_over("cup", was)})


## The hand is on it: the one on the hearth, which stood there till now, is the one in your hand.
func _lifted(here) -> void:
	Sfx.play("cup_lift", null, 0.7)
	if is_instance_valid(here):
		here.visible = false
	if is_instance_valid(_spill):
		for i in 4:
			_spill.get_node("RunAt%d" % i).visible = false


# ---------------------------------------------------------------- drawn after the view, each frame

func _hands_on(dt: float) -> void:
	if _sim == null:
		return
	if view.k == 0.0 and not view.on and _sim.slide == 0.0 and (_mug == null or _up == 0.0 or not _left_it):
		_close()
		return
	var full := CocoaPour.level(_sim.fill())
	if _mug:
		var near := smoothstep(0.0, 0.5, _up)
		_mug.position = AT + Vector3(-0.28, 0.10, 0.34) * (1.0 - near) + Vector3.UP * 0.05 * sin(near * PI)
		_top.visible = _sim.landed > 0.004
		_top.position.y = full - TOP_Y
		if _sim.hit > 0.9:   # the stream stirs it
			var c = Liquids.cup_of(_top)
			if c:
				c.ring_v -= dt * 0.9 * sin(_up * 31.0)
				c.dev_v += Vector2(-2.0, 0.6 * sin(_up * 17.0)).rotated(-_mug.rotation.y) * dt
				c._calm = 0.0
		_band.set_shader_parameter("show", near * clampf(pour_hold * 2.0 if pour.is_empty() else 1.0, 0.0, 1.0))
		var P := pour if not pour.is_empty() else _graded
		_band.set_shader_parameter("lit", 1.0 if P and _sim.landed >= P.p.x and _sim.landed <= P.p.y else 0.0)
	var over := _sim.spilled()
	_spill.visible = over > 0.0
	if over > 0.0:
		var k := smoothstep(0.0, 0.055, over)
		for i in 4:
			(_spill.get_node("RunAt%d" % i) as Node3D).scale = Vector3(1, clampf(k * 2.0 - i * 0.2, 0.05, 1.0), 1)
		(_spill.get_node("Puddle") as Node3D).scale = Vector3(maxf(0.05, k), 1, maxf(0.05, k))
	_draw_stream(full)
	_place_kettle()
	_place_left()
	_place_pinch(dt)
	for m in drop.get("fall", []):
		if is_instance_valid(m.node):
			m.node.visible = true
			m.node.position = AT + m.at


func _place_kettle() -> void:
	if _kettle == null or _right == null:
		return
	var s := _sim.slide
	var k := smoothstep(0.35, 1.0, s)
	var there := global_transform * Transform3D(Basis(), AT) * CocoaPour.kettle(_sim.tilt)
	var x := _home.interpolate_with(there, k)
	x.origin.y += 0.07 * sin(k * PI)
	_kettle.global_transform = x if s > 0.0 else _home
	var on := smoothstep(0.0, 0.33, s)
	_right.visible = on > 0.0
	if on > 0.0:
		var away := to_global(AT + Vector3(0.42, 0.16, 0.62))
		_arms.reach(_right, away.lerp(x * GRIP, on), x.basis.x.normalized() * -1.0)


func _place_left() -> void:
	if _left == null or _mug == null:
		return
	var off_ := smoothstep(0.6, 1.0, _up)
	_left.visible = off_ < 1.0
	if off_ < 1.0:
		var g := _mug.global_transform * MUG_GRIP
		_arms.reach(_left, g + global_basis * (Vector3(-0.30, -0.06, 0.42) * off_), _mug.global_basis.y.normalized())


func _place_pinch(dt: float) -> void:
	if _pinch == null:
		return
	var has: bool = not drop.is_empty() and pour_hold <= 0.0 and drop.left > 0
	var gold: bool = has and drop.gold and drop.left == 1
	var x := off(drop) if has else 0.0
	var k := 0.0
	if has:   # after a drop the fingers go back for the next one
		k = smoothstep(0.0, 1.0, minf(absf(_next * 2.0 - 1.0), clampf(drop.t / 0.35, 0.0, 1.0)))
		_hand = AWAY.lerp(Vector3(x, DROP_Y, 0.0), k)
	else:
		_hand = _hand.lerp(AWAY, 1.0 - exp(-dt * 9.0))
	_pinch.visible = has or _hand.distance_to(AWAY) > 0.05
	if _pinch.visible:
		var h := to_global(AT + _hand)
		var sh := _arms._shoulder(_pinch)
		_arms._hands._aim_arm(_pinch, h, (sh - h).normalized() + Vector3.UP * 0.35, global_basis.x, false, Hands.ARM_SCALE, global_basis * Vector3(0.35, 0.9, -0.2))
		_pinch.position = h - _pinch.basis * MatchStrike.PINCH
		_arms.straight(_pinch)
	if has and _fingers == null and _next >= 0.5:
		_fingers = _mallow(gold)
	if _fingers:
		_fingers.visible = true
		_fingers.position = AT + _hand
	_ring.visible = has and _next >= 0.5
	if _ring.visible:
		_ring.position = AT + Vector3(x, CocoaPour.RIM + 0.006, 0.0)
		_ring.material_override.set_shader_parameter("show", k)
		_ring.material_override.set_shader_parameter("lit", 1.0 if absf(x) <= (IN_GOLD if gold else IN) else 0.0)


## What runs from the spout: a tube round the falling lumps, thick and thin as they are.
func _draw_stream(full: float) -> void:
	var im := _stream.mesh as ImmediateMesh
	im.clear_surfaces()
	var air := _sim.air
	if air.is_empty():
		return
	var pts := PackedVector3Array()   # x, y, radius; from the lowest up
	for b in air:
		pts.append(Vector3(b.x, maxf(b.y, full), b.r * clampf(0.8 + (b.y - full) * 2.0, 0.8, 1.15)))
	var lo := pts[0]
	if _sim.hit > 0.5:
		pts.insert(0, Vector3(lo.x - 0.002, full - 0.002, lo.z * 1.25))
	else:
		pts.insert(0, Vector3(lo.x, lo.y - lo.z, 0.0005))   # its front end, round
	if _sim.flowing():
		var lip := CocoaPour.kettle(_sim.tilt) * CocoaPour.SPOUT
		pts.append(Vector3(lip.x + 0.006, lip.y + 0.001, pts[-1].z))
	else:
		var hi := pts[-1]
		pts.append(Vector3(hi.x, hi.y + hi.z * 1.5, 0.0005))
	const N := 8
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		for s in N:
			var c0 := Vector2.from_angle(TAU * s / N)
			var c1 := Vector2.from_angle(TAU * (s + 1) / N)
			for v in [[a, c0], [b, c0], [b, c1], [a, c0], [b, c1], [a, c1]]:
				im.surface_set_normal(Vector3(v[1].x, 0.0, v[1].y))
				im.surface_add_vertex(Vector3(v[0].x + v[1].x * v[0].z, v[0].y, v[1].y * v[0].z))
	im.surface_end()
