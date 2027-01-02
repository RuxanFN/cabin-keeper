class_name Fireworks
extends Node3D
## Fireworks at the cabin (Kevin, 2027-01-02; docs/superpowers/specs/2027-01-02-fireworks-design.md). The firehouse in town sells rockets (`g.rockets`; shop.gd).
## They stand in a red box on the porch. Take some, E plants one in the snow where you look, E again strikes a match to its fuse. It climbs, bursts
## over the yard and lights the valley; the boom comes after. Guests who sit waiting come out to watch and put a little in the tip jar for it.
## `g.rockets` counts every rocket you own till its fuse is lit, so one left standing in the snow is never lost. A child of the inn, in its space.
## Models: build_payoffs.py. Check: check_fireworks.gd.

const BOX := Vector3(0.86, 0.0, 3.42)   ## on the porch, left of the door
const K := 1.35            ## a rocket is .7 m
const DEEP := 0.10         ## m its stick goes into the snow
const GRIP := Vector3(0, 0.17, -0.02)   ## where the mitten has the stick, and ...
const FUSE := Vector3(0.002, 0.258, 0.026)   ## ... its fuse, in the model
const HOLD := 3            ## how many you take at a time
const FIZZ := 4.0          ## s from the match to the start
const CLIMB := 1.55
const FAR := 45.0          ## m from the cabin they may be planted
const LIGHTS := 3
const WATCH := 30.0        ## s the guests stay out after the last one
const SPOTS := [Vector3(2.55, 0, 6.5), Vector3(3.5, 0, 6.25), Vector3(1.75, 0, 7.5)]
const OOH := ["Ooooh!", "Look at that one!", "Oh, that's a big one!", "Wooo!", "Beautiful!", "Again! Again!"]
const COLORS := [Color("FF5A3C"), Color("FFC247"), Color("5BD1FF"), Color("7CFF8A"), Color("FF7AD0"), Color("B58CFF")]
const GOLD := Color("FFB64A")
## stars, of them inside; m/s out; how the air slows them, how they fall, s of tail, s of life, m thick
const KINDS := {
	"peony": {"n": 240, "in": 0, "speed": 38.0, "drag": 1.9, "fall": 2.6, "tail": 0.42, "life": 2.8, "thick": 0.15},
	"willow": {"n": 190, "in": 0, "speed": 24.0, "drag": 1.25, "fall": 4.6, "tail": 1.35, "life": 5.0, "thick": 0.12},
	"ring": {"n": 170, "in": 70, "speed": 38.0, "drag": 1.9, "fall": 2.0, "tail": 0.36, "life": 2.8, "thick": 0.18},
	"crackle": {"n": 250, "in": 0, "speed": 32.0, "drag": 1.8, "fall": 2.6, "tail": 0.30, "life": 3.6, "thick": 0.15},
	"double": {"n": 290, "in": 110, "speed": 40.0, "drag": 1.9, "fall": 2.2, "tail": 0.42, "life": 3.0, "thick": 0.15},
}

static var inst: Fireworks
static var _meshes := {}

var planted: Array = []    ## {node, use, lit: s since the match or -1, at, sparks, glow}
var sky: Array = []        ## climbing: {node, from, to, t, trail, light}
var bursts: Array = []     ## {node, mat, t, kind, flash, slot, said}
var last := ""             ## the kind before this one
var quiet := 999.0         ## s since anything happened
var _lib: Node
var _stand: Array = []     ## the rockets in the box
var _spot: Usable
var _aim = null            ## where you would plant one (global), null: nowhere
var _moving := false
var _striking := false
var _lights: Array = []    ## OmniLight3Ds the bursts take in turn
var _rng := RandomNumberGenerator.new()
var _p: Node3D


func _ready() -> void:
	name = "Fireworks"
	inst = self
	_rng.randomize()
	_lib = (load(TipJar.MODEL) as PackedScene).instantiate()
	var box := _piece("Payoff_rocketbox")
	box.position = BOX + Vector3.UP * Guest.porch_y(BOX.z, 0.0)
	box.rotation.y = 0.12
	add_child(box)
	for i in 6:
		var r := _piece("Payoff_rocket_%d" % (i % 3))
		r.transform = Transform3D(Basis.from_euler(Vector3(0.10 * (i / 3) - 0.04, i * 1.3, (i % 3 - 1) * -0.11)).scaled(Vector3.ONE * K), Vector3((i % 3 - 1) * 0.095, 0.03, (i / 3 - 0.5) * 0.085))
		box.add_child(r)
		_stand.append(r)
	var u := Usable.new()
	u.position = Vector3(0, 0.25, 0)
	u.radius = 1.9
	u.pick_radius = 0.30
	u.label = _box_label
	u.used.connect(_use_box)
	box.add_child(u)
	_stand.append(box)
	_spot = Usable.new()
	_spot.radius = 3.4
	_spot.pick_radius = 0.45
	_spot.priority = -1
	_spot.label = func(): return "" if _aim == null or _busy() else "Too windy for fireworks" if _windy() else "E: plant the rocket"
	_spot.used.connect(func(_p2): plant())
	_spot.top_level = true
	add_child(_spot)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.omni_range = 150.0
		l.omni_attenuation = 0.55
		l.light_specular = 0.25
		l.light_energy = 0.0
		l.visible = false
		l.top_level = true
		add_child(l)
		_lights.append(l)
	Hands.carried["rocket"] = {"has": func(): return held() > 0 and not _moving, "build": _build_held, "name": func(): return "Rocket" if held() == 1 else "Rockets: %d" % held()}


func _exit_tree() -> void:
	if inst == self:
		inst = null
		Hands.carried.erase("rocket")
	_lib.free()


# ---------------------------------------------------------------- the rockets you have

static func have() -> int:
	return int(GameState.g.get("rockets", 0))


static func held() -> int:
	return mini(int(GameState.n.get("rocketHand", 0)), have())


func _unlit() -> int:
	return planted.filter(func(r): return r.lit < 0.0).size()


func in_box() -> int:
	return maxi(0, have() - held() - _unlit())


func _piece(nm: String) -> Node3D:
	var o := _lib.get_node(nm).duplicate() as Node3D
	o.transform = Transform3D.IDENTITY
	return o


func _busy() -> bool:
	return _moving or _striking or HandMove.running > 0


func _windy() -> bool:
	return GameState.n.get("event", "") == "blizzard"


func _box_label() -> String:
	if _busy():
		return ""
	if held() > 0:
		return "E: put the rockets back"
	return "E: take some rockets" if in_box() > 1 else "E: take the rocket" if in_box() == 1 else ""


func _use_box(p: Node3D) -> void:
	var h: Hands = p.hands
	if held() > 0:
		GameState.n.rocketHand = 0
		Sfx.play("basket_drop", (_stand[6] as Node3D).global_position, 0.7)
		return
	if in_box() == 0:
		return
	var from: Transform3D = (_stand[mini(in_box(), 6) - 1] as Node3D).global_transform
	var n := mini(HOLD, in_box())
	_moving = true
	GameState.n.rocketHand = n
	Sfx.play("wood_pick" if Sfx.index.has("wood_pick") else "pickup", from.origin, 0.8)
	HandMove.go(h, _piece("Payoff_rocket_0"), HandMove.world(func(): return from), func(): return h.hand_at() * _held_at(), {"at": GRIP, "along": Vector3.UP, "r": 0.0075, "keep": true, "move_t": 0.5, "arc": 0.10,
		"put": func(was: Transform3D):
			_moving = false
			h.hand_over("rocket", was)})


static func _held_at() -> Transform3D:
	var b := Basis.from_euler(Vector3(-0.62, 0.3, 0.50)).scaled(Vector3.ONE * K * 0.72)
	return Transform3D(b, -(b * GRIP))


func _build_held(h: Hands) -> Node3D:
	var g := Node3D.new()
	var r := _piece("Payoff_rocket_0")
	r.transform = _held_at()
	g.add_child(r)
	var arm := h._make_arm({"at": Vector3.ZERO, "dir": Hands.ARM_SHOULDER - Hands.HAND_REST, "along": r.basis.y.normalized(), "pose": "grip", "r": 0.0075}, false)
	if arm:
		g.add_child(arm)
	return g


# ---------------------------------------------------------------- into the snow

func _physics_process(_dt: float) -> void:
	_aim = null
	if _p == null:
		_p = get_tree().get_first_node_in_group("player")
		return
	if held() == 0 or _p.hands.held_key_now() != "rocket" or not _p.visible or _p.seated or _p.global_position.distance_to(global_position) > FAR:
		return
	var cam: Camera3D = _p.cam
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 3.2)
	q.exclude = [_p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.8 or Vector2(hit.position.x - _p.global_position.x, hit.position.z - _p.global_position.z).length() < 0.55:
		return
	var tr := SnowTrails.inst
	if not (SnowTrails.is_deep(String(hit.collider.name)) or tr and tr.is_snow(hit.position)) or roofed(hit.position):
		return
	if planted.any(func(r): return r.node.global_position.distance_to(hit.position) < 0.35):
		return
	_aim = hit.position
	_spot.global_position = hit.position


## Something over it: a roof, a tree's boughs are not in the way (they have no colliders).
func roofed(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 14.0)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func plant() -> void:
	if _aim == null or _busy() or _windy() or held() == 0:
		return
	var h: Hands = _p.hands
	var at: Vector3 = _aim
	var away := Vector3(at.x - _p.global_position.x, 0, at.z - _p.global_position.z).normalized()
	var place := Transform3D(Basis(Vector3.UP.cross(away).normalized(), 0.14) * Basis(Vector3.UP, atan2(-away.x, -away.z)).scaled(Vector3.ONE * K), at + Vector3.DOWN * DEEP)
	var kind := have() % 3
	var from := h.hand_at() * _held_at()
	_moving = true
	GameState.n.rocketHand = held() - 1
	HandMove.go(h, _piece("Payoff_rocket_%d" % kind), func(): return from, HandMove.world(func(): return place.translated(Vector3.UP * 0.0)), {"in_hand": true, "out_t": 0.05, "move_t": 0.6, "drop": 0.0, "arc": 0.06, "at": GRIP, "along": Vector3.UP, "r": 0.0075, "was": h.hand_off(),
		"put": func():
			_moving = false
			stand(place, kind)})


## One stands in the snow, its fuse toward you.
func stand(place: Transform3D, kind: int) -> Dictionary:
	var r := _piece("Payoff_rocket_%d" % kind)
	r.top_level = true
	add_child(r)
	r.global_transform = place
	r.reset_physics_interpolation()
	var u := Usable.new()
	u.position = Vector3(0, 0.30, 0)
	u.radius = 2.4
	u.pick_radius = 0.28
	var R := {"node": r, "use": u, "lit": -1.0, "sparks": null, "glow": null, "kind": kind}
	u.label = func(): return "" if R.lit >= 0.0 or _busy() else "E: light the fuse"
	u.used.connect(func(_p2): strike(R))
	r.add_child(u)
	planted.append(R)
	quiet = 0.0
	Sfx.play(Sfx.either("rocket_plant", "snow_pack"), place.origin, 1.0)
	call_out()
	return R


func strike(R: Dictionary) -> void:
	if R.lit >= 0.0 or _busy() or _p == null:
		return
	_striking = true
	var m := MatchStrike.new()
	m.hands = _p.hands
	m.to = HandMove.world(func(): return Transform3D(Basis(), (R.node as Node3D).global_transform * FUSE))
	m.caught.connect(func(): light(R))
	m.done.connect(func(): _striking = false)
	_p.hands.view_root().add_child(m)


func light(R: Dictionary) -> void:
	if R.lit >= 0.0 or not is_instance_valid(R.node):
		return
	R.lit = 0.0
	GameState.g.rockets = maxi(0, have() - 1)
	quiet = 0.0
	var s := Fx.sparks(34, 0.45, Vector2(0.004, 0.004), 0.9)
	var pm := s.process_material as ParticleProcessMaterial
	pm.spread = 70.0
	pm.gravity = Vector3(0, -2.5, 0)
	s.position = FUSE
	s.emitting = true
	R.node.add_child(s)
	R.sparks = s
	var l := OmniLight3D.new()
	l.light_color = Color("FFB060")
	l.omni_range = 3.2
	l.position = FUSE + Vector3(0, 0.05, 0.10)
	R.node.add_child(l)
	R.glow = l
	Sfx.play(Sfx.either("fuse_fizz", "broth_fizz"), R.node.global_position, 1.0, 1.0 if Sfx.index.has("fuse_fizz") else 1.3)


# ---------------------------------------------------------------- up

func _process(dt: float) -> void:
	if _p and (_striking or not sky.is_empty() or not bursts.is_empty() or planted.any(func(r): return r.lit > 0.0)):
		_p.hands.stow = 1.0   # your hands go down: a match needs both, and then there is the sky to see
	var n := in_box() if GameState.n.size() else 0
	for i in 6:
		(_stand[i] as Node3D).visible = i < n
	(_stand[6] as Node3D).visible = have() > 0 or n > 0
	quiet = 0.0 if not sky.is_empty() or not bursts.is_empty() else quiet + dt
	for R in planted.duplicate():
		if R.lit < 0.0:
			continue
		var was: float = R.lit
		R.lit += dt
		quiet = 0.0
		for k: String in KINDS:   # made one a frame while the fuse burns, so the first burst does not stall
			if not _meshes.has(k):
				_mesh(k)
				break
		R.glow.light_energy = 0.9 + 0.5 * _rng.randf()
		R.sparks.position = FUSE + Vector3(0, 0.05 * minf(1.0, R.lit / FIZZ), -0.02 * minf(1.0, R.lit / FIZZ))   # it burns up into the tube
		if floori(R.lit / 1.1) != floori(was / 1.1) and not Sfx.index.has("fuse_fizz"):
			Sfx.play("broth_fizz", R.node.global_position, 1.0, 1.3 + 0.08 * R.lit)
		if R.lit >= FIZZ:
			planted.erase(R)
			_start(R)
	for S in sky.duplicate():
		_climb(S, dt)
	for B in bursts.duplicate():
		_burn(B, dt)


func _start(R: Dictionary) -> void:
	var from: Vector3 = R.node.global_position
	var away: Vector3 = R.node.global_basis.y
	away = Vector3(away.x, 0, away.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35))
	var to := from + away * _rng.randf_range(20.0, 28.0) + Vector3.UP * _rng.randf_range(29.0, 35.0)
	R.use.queue_free()
	R.sparks.queue_free()
	var t := Fx.sparks(150, 1.0, Vector2(0.03, 0.03), 1.4)
	var pm := t.process_material as ParticleProcessMaterial
	pm.direction = Vector3.DOWN
	pm.spread = 22.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -3.0, 0)
	pm.scale_min = 2.0
	pm.scale_max = 5.0
	t.visibility_aabb = AABB(Vector3.ONE * -50, Vector3.ONE * 100)
	t.position = Vector3(0, 0.28, 0)
	t.emitting = true
	R.node.add_child(t)
	var l: OmniLight3D = R.glow
	l.omni_range = 14.0
	l.light_energy = 3.0
	l.position = Vector3(0, 0.2, 0)
	R.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sky.append({"node": R.node, "from": from, "to": to, "t": 0.0, "trail": t, "light": l, "spin": _rng.randf() * TAU})
	if Sfx.index.has("rocket_up"):
		Sfx.play("rocket_up", from, 1.4)
	Sfx.play("sled_air", from, 1.3, 1.5)   # the rush of air under its whistle
	Sfx.play("whoosh", from, 1.3, 0.7)


func _way(S: Dictionary, q: float) -> Vector3:
	var up := pow(sin(minf(q, 1.0) * PI / 2.0), 1.35)
	var side := q * q
	var wob := Vector3(cos(S.spin + q * 15.0), 0, sin(S.spin + q * 15.0)) * 0.25 * q
	return Vector3(lerpf(S.from.x, S.to.x, side), lerpf(S.from.y, S.to.y, up), lerpf(S.from.z, S.to.z, side)) + wob


func _climb(S: Dictionary, dt: float) -> void:
	S.t += dt
	var q: float = S.t / CLIMB
	var at := _way(S, q)
	var up := (_way(S, q + 0.02) - at).normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	S.node.global_transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * K), at)
	S.light.light_energy = 3.0 * (1.0 - 0.5 * q) * (0.8 + 0.4 * _rng.randf())
	if q < 1.0:
		return
	sky.erase(S)
	S.trail.emitting = false
	S.trail.reparent(self)
	get_tree().create_timer(1.3).timeout.connect(S.trail.queue_free)
	S.node.queue_free()
	burst(at)


# ---------------------------------------------------------------- and out

## `n` stars thrown from the middle, each a ribbon of STEPS pieces (firework.gdshader).
static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	const STEPS := 7
	var P: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i: int in P.n:
		var inner: bool = i < int(P["in"])
		var m := int(P["in"]) if inner else int(P.n) - int(P["in"])
		var j := i if inner else i - int(P["in"])
		var dir: Vector3
		if kind == "ring" and not inner:
			var a := TAU * j / m
			dir = Vector3(cos(a), 0.0, sin(a)).rotated(Vector3(1, 0, 0.3).normalized(), 1.0)
		else:   # evenly over a ball, a little untidy
			var y := 1.0 - 2.0 * (j + 0.5) / m
			var a := j * 2.39996
			dir = (Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.16).normalized()
		var sp: float = P.speed * (0.46 if inner else 1.0) * (rng.randf_range(0.55, 1.0) if kind == "willow" else rng.randf_range(0.90, 1.0) if kind != "ring" or inner else 1.0)
		var c := Color(rng.randf(), rng.randf() * 0.02, rng.randf_range(0.35, 0.62), 1.0 if inner else 0.0)
		var at := v.size()
		for s in STEPS + 1:
			for side in 2:
				v.append(dir * sp)
				uv.append(Vector2(side, float(s) / STEPS))
				col.append(c)
			if s < STEPS:
				var b := at + s * 2
				idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3.ONE * -34.0, Vector3.ONE * 62.0)
	_meshes[kind] = mesh
	return mesh


func burst(at: Vector3, kind := "") -> void:
	if kind == "":
		kind = KINDS.keys().filter(func(k): return k != last).pick_random()
	last = kind
	var P: Dictionary = KINDS[kind]
	var a: Color = GOLD if kind == "willow" else COLORS.pick_random()
	var b: Color = COLORS.filter(func(c): return c != a).pick_random()
	var m := MeshInstance3D.new()
	m.mesh = _mesh(kind)
	m.top_level = true
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/firework.gdshader")
	for k in ["drag", "fall", "tail", "life", "thick"]:
		mat.set_shader_parameter(k, P[k])
	mat.set_shader_parameter("outer", a)
	mat.set_shader_parameter("inner", b)
	mat.set_shader_parameter("crackle", 1.0 if kind == "crackle" else 0.0)
	mat.set_shader_parameter("power", 2.2 if GameState.n.get("event", "") == "fog" else 4.0)
	m.material_override = mat
	add_child(m)
	m.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at)
	var flash := MeshInstance3D.new()   # the blink of the burst, and its glow in the air
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 70.0
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_texture = Fx.dot()
	fm.disable_fog = true
	fm.disable_receive_shadows = true
	flash.material_override = fm
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(flash)
	var l: OmniLight3D = _lights.pop_front()   # the one lit longest ago
	_lights.append(l)
	for o in bursts:
		if o.light == l:
			o.light = null
	l.global_position = at
	l.light_color = a.lerp(Color.WHITE, 0.38)
	bursts.append({"node": m, "mat": mat, "flash": fm, "t": 0.0, "kind": kind, "color": a, "light": l, "life": P.life, "pop": 0.0})
	var eye := get_viewport().get_camera_3d()
	var far := eye.global_position.distance_to(at) if eye else 40.0
	get_tree().create_timer(far / 340.0).timeout.connect(_boom)
	cheer(at)
	get_tree().call_group("cat", "hear", at)


func _inside() -> bool:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	return mgr != null and mgr.player_inside()


func _boom() -> void:
	var v := 0.45 if _inside() else 1.0
	if Sfx.index.has("fw_boom"):
		Sfx.play("fw_boom", null, v, _rng.randf_range(0.92, 1.08))
		return
	Sfx.play("thud", null, 1.0 * v, 0.5)   # until it is recorded: a deep thud, a crack over it, and the mountains' answer
	Sfx.play("fell_crack", null, 0.5 * v, 0.7)
	get_tree().create_timer(0.75).timeout.connect(func(): Sfx.play("thud", null, 0.35 * v, 0.38))
	get_tree().create_timer(1.5).timeout.connect(func(): Sfx.play("thud", null, 0.16 * v, 0.33))


func _burn(B: Dictionary, dt: float) -> void:
	B.t += dt
	var t: float = B.t
	B.mat.set_shader_parameter("age", t)
	var on := exp(-t * 2.2) * 0.6 + 0.55 * (1.0 - smoothstep(0.35, 1.0, t / B.life))
	if B.kind == "crackle" and t > B.life * 0.35:
		on *= 0.7 + 0.5 * _rng.randf()
		B.pop -= dt
		if B.pop <= 0.0 and t < B.life * 0.95:
			B.pop = _rng.randf_range(0.04, 0.10) if not Sfx.index.has("fw_crackle") else 99.0
			Sfx.play(Sfx.either("fw_crackle", "fire_pop"), null, 0.35 if B.pop < 1.0 else 0.9, _rng.randf_range(1.2, 1.9) if B.pop < 1.0 else 1.0)
	var c: Color = B.color
	var f := exp(-t * 9.0) * 0.9 + 0.10 * on
	B.flash.albedo_color = Color(c.r, c.g, c.b).lerp(Color.WHITE, exp(-t * 12.0)) * f
	if B.light != null:
		B.light.visible = true
		B.light.light_energy = 3.6 * on * (0.25 if _inside() else 1.0)   # it has no shadows: indoors only what would come in at the windows
	if t >= B.life * 1.1:
		if B.light != null:
			B.light.visible = false
		B.node.queue_free()
		bursts.erase(B)


# ---------------------------------------------------------------- the guests come out to see

func _mgr() -> Guests:
	return get_tree().get_first_node_in_group("guests_mgr") as Guests


func call_out() -> void:
	var m := _mgr()
	if m == null or Potties.inst == null or _windy() or _p == null or _p.global_position.distance_to(global_position) > FAR * 0.6:
		return
	var taken := m.guests.filter(func(g): return g.loo != null and g.loo.has("show")).map(func(g): return g.loo.spot)
	for g: Guest in m.guests:
		var free := range(SPOTS.size()).filter(func(i): return not i in taken)
		if free.is_empty():
			return
		if g.state != "sitting" or g.loo != null or g.lap != null or m.convo.on or Potties.inst.busy(g):
			continue
		taken.append(free[0])
		var seat: Dictionary = m.seat(g.seat)
		var way: Array = [m.seat_front(seat)] + ([Vector3(-1.6, 0, 0.3)] if g.seat == 1 else [Vector3(-0.6, 0, 0.9)] if g.seat == 2 else []) + [Potties.HUB] + Potties.DOOR + [Potties.YARD[0], SPOTS[free[0]]]
		var back := way.duplicate()
		back.reverse()
		g.loo = {"show": true, "spot": free[0], "ph": "walk", "t": -0.5 * taken.size(), "back": back, "opened": false, "seen": 0, "up": 0.0, "look": null}
		g.path = [Vector3(g.position.x, 0, g.position.z)] + way
		g.walk = null
		g.rise = true
		g.rise_h = seat.h
		if taken.size() == 1:
			g.say("Is that a rocket? I'm coming out!")


## One frame of a guest who is out for it (Potties.tick_guest).
func walk(g: Guest, dt: float) -> void:
	var L: Dictionary = g.loo
	var seat: Dictionary = g.mgr.seat(g.seat)
	L.t += dt
	match L.ph:
		"walk":
			if L.t < 0.0:
				return
			var done: bool = g.path_walk(dt, Potties.inst._speed(1.15))
			g.position.y = Potties.inst._step(L, g.position)
			if done:
				L.ph = "watch"
				L.t = 0.0
				g.stand_still()
		"watch":
			L.up = move_toward(L.up, 0.0, dt * 0.8)
			var to: Vector3 = L.look if L.look != null else Vector3(g.position.x + 0.5, 0, g.position.z + 6.0)
			if L.look == null and not planted.is_empty():
				to = g.mgr.to_local(planted[0].node.global_position)
			var flat := Vector2(to.x - g.position.x, to.z - g.position.z)
			g.rotation.y += g._ang_diff(atan2(flat.x, flat.y), g.rotation.y) * minf(1.0, dt * 3.5)
			var high: bool = not sky.is_empty() or not bursts.is_empty()
			g.head.rotation.x = lerp_angle(g.head.rotation.x, -0.55 if high else 0.05, 1.0 - exp(-dt * 4.0))
			var k := smoothstep(0.0, 0.35, L.up)
			for i in 2:   # both arms up for a good one, and shaken
				var s := 1.0 if i == 0 else -1.0
				g.arms[i].rotation = Vector3(-2.55 * k + 0.14 * k * sin(L.t * 13.0 + i), 0.0, s * (g.arm_hang + 0.10 * k))
				g.elbows[i].rotation.x = lerpf(-0.15, -0.35, k)
			g.position.y = 0.05 * k * absf(sin(L.t * 8.0))
			if quiet > WATCH or (quiet > 5.0 and have() == 0) or not g.mgr.open and quiet > 5.0:
				L.ph = "back"
				g.stand_still()
				g.head.rotation.x = 0.0
				g.position.y = 0.0
				g.path = [Vector3(g.position.x, 0, g.position.z)] + (L.back as Array).slice(1)
				g.walk = null
		"back":
			var done: bool = g.path_walk(dt, Potties.inst._speed(0.95))
			g.position.y = Potties.inst._step(L, g.position)
			if done:
				L.merge({"ph": "sit", "t": 0.0, "from": g.position, "ry0": g.rotation.y}, true)
		"sit":
			var k0 := minf(1.0, L.t / 1.3)
			var k1: float = g._smooth01(k0 / 0.5)
			var k2: float = g._smooth01((k0 - 0.42) / 0.58)
			g.rotation.y = L.ry0 + g._ang_diff(seat.ry, L.ry0) * k1
			g.position = Vector3(lerpf(L.from.x, seat.p.x, k2), 0.02 * k2, lerpf(L.from.z, seat.p.z, k2))
			g.pose_sit_blend(k2, seat.h)
			if k0 >= 1.0:
				g.position = seat.p + Vector3.UP * (0.02 - seat.p.y)
				g.rotation.y = seat.ry
				g.pose_sit(true, seat.h)
				g.loo = null
				if L.seen > 0 and TipJar.inst and TipJar.inst.here():
					TipJar.inst.toss(2, g.global_position + Vector3.UP * 1.1)


func cheer(at: Vector3) -> void:
	var m := _mgr()
	if m == null:
		return
	var said := false
	for g: Guest in m.guests:
		if g.loo == null or not g.loo.has("show") or not g.loo.ph in ["walk", "watch"] or g.position.z < 4.0:
			continue
		g.loo.seen += 1
		g.loo.look = m.to_local(at)
		g.face.emote("excited", 3.5)
		get_tree().create_timer(_rng.randf_range(0.15, 0.6)).timeout.connect(func():
			if is_instance_valid(g) and g.loo != null:
				g.loo.up = 1.9)
		if not said:
			said = true
			g.say(OOH.pick_random())
		elif _rng.randf() < 0.6:
			Sfx.person("laugh", g.data, g.global_position + Vector3.UP * 1.1)
