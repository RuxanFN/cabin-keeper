class_name PetShop
extends RoadPeople
## What lives in Tall Pines Pets (shop.gd adds one to the shop whose kind is "pets"): three puppies and three bunnies loose in their pens,
## kittens on the climbing tree, a puppy in the bath, cage birds, the macaw, the fish in the eight tanks, and Poppy Vane, who walks the
## floor all day feeding, brushing and tidying. Hilde stays at the till (town_clerk.gd).
## The animals are tools/tripo/animals.py's, one mesh a joint; the room round them is build_pets_inside.py's, and the places below are
## that script's, in the shop's own space (Blender x, y, z is x, -z, y here). RoadPeople gives Poppy her body, her hands and her talk.

const NEAR := 24.0          ## m from the shop's middle: nobody is built or moved past it
const FLOOR := 0.06
const STRAW := 0.11
const PUP_PEN := Vector3(-0.55, STRAW, -4.0)
const BUN_PEN := Vector3(2.05, STRAW, -4.0)
const PEN := Vector2(0.95, 0.75)        ## a pen's half size
const BOWL := Vector2(0.62, -0.42)      ## the food bowl in it
const TREE := Vector3(1.55, FLOOR, -1.25)
const PERCH := [Vector3(0, 1.22, 0), Vector3(0, 0.68, 0), Vector3(0, 0.08, 0.06), Vector3(0, 0, 0.62)]   ## top, low shelf, its foot, the floor in front
const PERCH_X := [-0.34, 0.32, 0.12, 0.30]
const HOPS := [[1], [0, 3], [3], [1, 2]]   ## which of them a kitten can jump to from each
const TUB := Vector3(2.05, FLOOR, -6.35)
const BACK := 8.84          ## the back wall's inside
const TANK := Vector3(1.02, 0.56, 0.46)
const FISH := [Color(0.95, 0.40, 0.12), Color(0.97, 0.70, 0.12), Color(0.18, 0.50, 0.86), Color(0.90, 0.22, 0.32), Color(0.95, 0.92, 0.86), Color(0.46, 0.30, 0.76), Color(0.18, 0.64, 0.46), Color(0.95, 0.40, 0.12)]
## What stands on the floor: middle x, z and size, for Poppy's way round it (build_pets_inside.py solids()).
const SOLID := [[-2.87, -8.52, 4.66, 0.64], [3.0, -8.5, 4.95, 0.68], [5.56, -5.15, 0.56, 3.35], [1.55, -1.25, 1.10, 1.30], [3.95, -2.05, 0.7, 0.7],
	[5.30, -1.05, 0.9, 0.8], [5.30, -2.05, 0.9, 0.8], [-4.35, -4.55, 0.74, 2.28], [-5.46, -2.0, 0.42, 0.42], [-5.15, -4.75, 0.36, 2.2],
	[-2.45, -1.70, 1.80, 0.90], [2.05, -6.35, 1.40, 0.94], [2.92, -6.55, 0.40, 0.40], [-5.20, -3.0, 0.50, 0.50], [-0.55, -4.0, 1.96, 1.56], [2.05, -4.0, 1.96, 1.56]]
## Poppy's round: where she stands, which way she faces, what she does there, and for how long.
const ROUND := [
	["feed", Vector3(-2.3, FLOOR, -7.74), PI, 9.0],
	["pups", Vector3(-0.85, FLOOR, -5.16), 0.0, 11.0],
	["wash", Vector3(1.93, FLOOR, -5.52), PI, 10.0],
	["buns", Vector3(2.2, FLOOR, -5.14), 0.0, 9.0],
	["tidy", Vector3(4.82, FLOOR, -5.3), PI / 2.0, 9.0],
	["birds", Vector3(1.5, FLOOR, -7.66), PI, 7.0],
	["feed", Vector3(-4.0, FLOOR, -7.74), PI, 8.0],
]
const LOOK := {"tripo": "petkeeper"}
const WHO := "Poppy Vane"
const ROLE := "Looks after the animals"
const SAY := [
	"The gold one is the brave one. The brown one is the smart one. The spotted one ate my shoelace.",
	"Bath day is every day, if you ask the puppies to stay out of the water bowl.",
	"Bunnies thump when they're cross. Nobody's thumped all week. I'm very proud.",
	"If the macaw says anything rude, he didn't learn it from me.",
	"You can pet them over the fence. They'll come to you, just give them a second.",
	"Every fish in here has a name. Don't ask me which is which."]

var shop: Node3D
var pups: Array = []        ## {n, body, head, legs, tail, ears, pen, at, yaw, do, t, ...}
var buns: Array = []
var kits: Array = []
var poppy := {}             ## {rig, at, yaw, way, stop, t, ph, talk}
var _birds: Array = []
var _bather := {}
var _shoal: MultiMesh
var _swim: Array = []
var _t := 0.0
var _grid: AStarGrid2D
var _rng := RandomNumberGenerator.new()
var _said := 0


func _init(s: Node3D) -> void:
	shop = s
	name = "PetShop"
	set_meta("moves", true)   # StaticBatch


func _ready() -> void:
	_rng.randomize()
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(-56, -84, 112, 78)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(-56, 56):
		for z in range(-84, -6):
			_grid.set_point_solid(Vector2i(x, z), not _free_at(x * 0.1, z * 0.1, 0.27))
	for p in [["pups", PUP_PEN, "E: pet the puppies"], ["buns", BUN_PEN, "E: pet the bunnies"]]:
		var u := Usable.new()
		u.position = p[1] + Vector3(0, 0.3, 0)
		u.radius = 2.3
		u.pick_radius = 0.8
		u.depth = 1.0
		u.label = func() -> String: return p[2] if shop.open_now() and not get(p[0]).is_empty() and not GameState.ui_open else ""
		u.used.connect(func(who: Node3D) -> void: _pet(get(p[0]), who))
		add_child(u)
	var talk := Usable.new()
	talk.name = "Talk"
	talk.radius = 2.2
	talk.pick_radius = 0.45
	talk.label = func() -> String: return "" if poppy.is_empty() or not poppy.rig.root.visible or GameState.ui_open else "E: talk to Poppy"
	talk.used.connect(func(_p: Node3D) -> void: _chat())
	add_child(talk)


func _free_at(x: float, z: float, pad: float) -> bool:
	if absf(x) > 5.78 - pad or z < -BACK + pad or z > -0.55:
		return false
	for s: Array in SOLID:
		if absf(x - s[0]) < s[2] * 0.5 + pad and absf(z - s[1]) < s[3] * 0.5 + pad:
			return false
	return true


func _process(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var at := to_local(p.global_position)
	var near := Vector2(at.x, at.z + 4.5).length() < NEAR
	visible = near
	if not near:
		return
	if not _build():
		return   # one thing a frame
	_people_in(at)
	step(minf(dt, 0.1), at)


## Poppy is in while the shop is open. She leaves, and comes, only where nobody sees it.
func _people_in(at: Vector3) -> void:
	if poppy.is_empty():
		if Guest.ready(LOOK):
			poppy = {"rig": _person(LOOK, false), "at": ROUND[1][1], "yaw": 0.0, "way": [], "stop": 1, "t": 0.0, "ph": 0.0, "talk": 0.0}
			poppy.rig.gaiter.ground = Callable()
			poppy.rig.root.visible = false
		return
	var root: Node3D = poppy.rig.root
	if root.visible != shop.open_now():
		var cam := get_viewport().get_camera_3d()
		if cam == null or at.length() > 16.0 or not cam.is_position_in_frustum(root.global_position + Vector3.UP):
			root.visible = shop.open_now()


# ---------------------------------------------------------------- building

var _todo: Array = [["pup_gold", 0], ["pup_brown", 0], ["pup_spot", 0], ["bun_white", 1], ["bun_tan", 1], ["bun_grey", 1], ["kit_ginger", 2], ["kit_grey", 2], ["kit_cream", 2],
	["budgie_green", 3], ["budgie_green", 3], ["budgie_white", 3], ["macaw", 3], ["pup_gold", 4], ["fish", 5]]

func _build() -> bool:
	if _todo.is_empty():
		return true
	var w: Array = _todo.pop_front()
	match int(w[1]):
		0, 1:
			var into := pups if w[1] == 0 else buns
			var u := _rig(w[0])
			u.merge({"pen": PUP_PEN if w[1] == 0 else BUN_PEN, "at": Vector2(-0.5 + 0.45 * into.size(), 0.2 - 0.25 * (into.size() % 2)), "yaw": _rng.randf() * TAU, "do": "stand", "t": 0.3 * into.size(), "i": into.size()})
			into.append(u)
		2:
			var k := _rig(w[0])
			k.merge({"on": [0, 1, 3][kits.size()], "yaw": 0.0, "do": "sit", "t": 2.0 + 3.0 * kits.size(), "i": kits.size()})
			kits.append(k)
		3:
			var b := _rig(w[0])
			b["wings"] = [b.n.find_child("WingL", true, false), b.n.find_child("WingR", true, false)]
			var i := _birds.size()
			var at: Vector3 = [Vector3(0.97, 1.172, -BACK + 0.34), Vector3(1.15, 1.172, -BACK + 0.34), Vector3(1.95, 1.172, -BACK + 0.34), Vector3(-5.20, FLOOR + 1.24, -3.0)][i]
			b.merge({"base": at, "x": 0.0, "yaw0": deg_to_rad([20.0, -30.0, 15.0, 62.0][i]), "yaw": 0.0, "do": "sit", "t": _rng.randf() * 3.0, "roll": 0.0, "i": i})
			_birds.append(b)
		4:
			_bather = _rig(w[0])
			_bather.n.scale = Vector3.ONE * 1.3
			_bather.n.position = TUB + Basis(Vector3.UP, deg_to_rad(-12.0)) * Vector3(-0.12, 0.40, 0)
			_bather.n.rotation.y = deg_to_rad(-12.0)
			var foam := StandardMaterial3D.new()   # the tub's own suds, on his head
			foam.albedo_color = Color(0.96, 0.98, 1.0)
			foam.roughness = 0.6
			for s in [[Vector3(0.0, 0.135, 0.015), 0.040], [Vector3(0.030, 0.150, 0.035), 0.028], [Vector3(-0.026, 0.155, 0.020), 0.030], [Vector3(0.002, 0.182, 0.022), 0.021]]:
				var m := SphereMesh.new()
				m.radius = s[1]
				m.height = s[1] * 2.0
				m.material = foam
				var f := MeshInstance3D.new()
				f.mesh = m
				f.position = s[0]
				_bather.head.add_child(f)
		5:
			_fill_tanks()
	return false


func _rig(kind: String) -> Dictionary:
	var n := Hands.clone_item("Animal_" + kind)
	add_child(n)
	var part := func(p: String) -> Node3D: return n.find_child(p, true, false) as Node3D
	return {"n": n, "body": part.call("Body"), "head": part.call("Head"), "tail": part.call("Tail"), "ears": [part.call("EarL"), part.call("EarR")],
		"legs": [part.call("LegFL"), part.call("LegFR"), part.call("LegBL"), part.call("LegBR")], "ph": _rng.randf() * TAU, "k": 0.0, "pitch": 0.0, "wag": 0.0}


## All 32 fish in one draw, each in its tank's colour.
func _fill_tanks() -> void:
	var f := Hands.clone_item("Animal_fish")
	var src := f.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/tank_fish.gdshader")
	mat.set_shader_parameter("skin", (src.get_active_material(0) as BaseMaterial3D).albedo_texture)
	_shoal = MultiMesh.new()
	_shoal.transform_format = MultiMesh.TRANSFORM_3D
	_shoal.use_colors = true
	_shoal.use_custom_data = true
	_shoal.mesh = src.mesh
	_shoal.instance_count = 32
	f.free()
	for i in 32:
		var k := i / 4
		_shoal.set_instance_color(i, FISH[(k + (i % 4) / 2) % 8])
		_shoal.set_instance_custom_data(i, Color(_rng.randf(), 0, 0))
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		_swim.append({"tank": Vector3(-4.55 + (k % 4) * 1.12, FLOOR + [0.62, 1.40][k / 4], -BACK + 0.32), "x": _rng.randf_range(-0.36, 0.36), "y": 0.17 + 0.09 * (i % 4), "z": 0.06 + 0.03 * (i % 4),
			"side": side, "turn": side, "v": _rng.randf_range(0.05, 0.11), "s": _rng.randf_range(0.85, 1.2), "ph": _rng.randf() * TAU})
	var mi := MultiMeshInstance3D.new()
	mi.name = "Fish"
	mi.multimesh = _shoal
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- every frame

## `at`: the keeper, in the shop's space.
func step(dt: float, at: Vector3) -> void:
	_t += dt
	for u in pups:
		_pup(u, dt, at)
	for u in buns:
		_bun(u, dt, at)
	for u in kits:
		_kit(u, dt, at)
	for b in _birds:
		_bird(b, dt, at)
	if not _bather.is_empty():
		_bathe(dt, at)
	_school(dt)
	if not poppy.is_empty() and poppy.rig.root.visible:
		_work(dt, at)


## Each fish crosses its tank, turns before the glass and drifts up and down; the shader bends its tail.
func _school(dt: float) -> void:
	for i in _swim.size():
		var f: Dictionary = _swim[i]
		if absf(f.x) > 0.37 and signf(f.x) == f.side or _rng.randf() < dt * 0.06:
			f.side = -f.side
		f.turn = move_toward(f.turn, f.side, dt * 2.6)
		f.x = clampf(f.x + f.turn * f.v * dt, -0.42, 0.42)
		var yaw: float = PI / 2.0 * f.turn   # nose along x; through the glass side as it turns
		var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * f.s)
		_shoal.set_instance_transform(i, Transform3D(b, f.tank + Vector3(f.x, f.y + 0.018 * sin(_t * 0.7 + f.ph), f.z)))


func _pick(u: Dictionary, what: String, secs: float) -> void:
	u.do = what
	u.t = secs


## A free place in the pen: off the fence, the bowl and the others.
func _spot(mates: Array, me: Dictionary) -> Vector2:
	for i in 12:
		var q := Vector2(_rng.randf_range(-0.66, 0.66), _rng.randf_range(-0.46, 0.46))
		if q.distance_to(BOWL) > 0.34 and mates.all(func(o): return o == me or q.distance_to(o.at) > 0.34):
			return q
	return me.at


## Goes toward `to` at `v` m/s, turning as it goes and keeping off the others, the bowl and the fence. True once there.
func _go_to(u: Dictionary, to: Vector2, v: float, dt: float, mates: Array) -> bool:
	var d: Vector2 = to - u.at
	if d.length() < 0.05:
		u.v = move_toward(u.get("v", 0.0), 0.0, dt * 4.0)
		return true
	var push := Vector2.ZERO
	for o in mates:
		if o != u:
			var a: Vector2 = u.at - o.at
			if a.length() < 0.30:
				push += a.normalized() * (0.30 - a.length()) * 9.0
	var b: Vector2 = u.at - BOWL
	if b.length() < 0.30 and to.distance_to(BOWL) > 0.3:
		push += b.normalized() * (0.30 - b.length()) * 9.0
	var dir := (d.normalized() + push).normalized()
	var want := atan2(dir.x, dir.y)
	u.yaw += clampf(angle_difference(u.yaw, want), -dt * 7.0, dt * 7.0)
	var facing := clampf(cos(angle_difference(u.yaw, want)), 0.0, 1.0)
	u.v = move_toward(u.get("v", 0.0), minf(v, d.length() * 4.0 + 0.08) * facing, dt * 3.0)
	u.at = (u.at + Vector2(sin(u.yaw), cos(u.yaw)) * u.v * dt).clamp(Vector2(-0.74, -0.54), Vector2(0.74, 0.54))
	return false


func _turn(u: Dictionary, to: Vector2, dt: float) -> void:
	var d: Vector2 = to - u.at
	if d.length() > 0.02:
		u.yaw += clampf(angle_difference(u.yaw, atan2(d.x, d.y)), -dt * 5.0, dt * 5.0)


## Turns the head toward a place in the shop's space, as far as a neck goes.
func _watch(u: Dictionary, to: Vector3, k: float, dt: float, down := 0.0) -> void:
	var h: Node3D = u.head
	var d: Vector3 = (u.n as Node3D).transform.affine_inverse() * to - Vector3(0, 0.25, 0.1)
	var yaw := clampf(atan2(d.x, d.z), -1.0, 1.0) * k
	var up := clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.5) * k
	var e := 1.0 - exp(-dt * 7.0)
	h.rotation = Vector3(lerpf(h.rotation.x, up + down - u.pitch * 0.8, e), lerp_angle(h.rotation.y, yaw, e), lerpf(h.rotation.z, 0.0, e))


## The four legs swung for the speed `v`, feet held to the floor while they are down; faster than a trot both front feet reach together.
func _trot(u: Dictionary, v: float, leg: float, dt: float) -> Array:
	var reach := clampf(0.28 + v * 0.35, 0.0, 0.62)   # the sine of a leg's swing
	u.ph += dt * TAU * v / (4.0 * leg * reach)
	var run := v > 0.62
	var out := []
	for i in 4:
		var w: float = u.ph + ([0.0, 0.7, PI, PI + 0.7] if run else [0.0, PI, PI + 0.5, 0.5])[i]
		w = atan2(sin(w), cos(w))
		var down := absf(w) <= PI / 2.0
		out.append(asin(w / (PI / 2.0) * reach) if down else asin(reach) * cos(w - signf(w) * PI / 2.0) * signf(w))
		(u.legs[i] as Node3D).scale.y = 1.0 if down else 1.0 - 0.16 * sin((absf(w) - PI / 2.0) * 2.0) * minf(1.0, v * 4.0)
	return out


## Puts the animal on the floor in a pose: the body tipped by `pitch` (nose down +), the legs as given, its lowest paw at `y`.
## `belly`: how low the body may sink, its underside on the floor.
func _put(u: Dictionary, where: Vector3, pitch: float, legs: Array, rate: float, dt: float, leg: float, belly := 0.0, hop := 0.0) -> void:
	var e := 1.0 - exp(-dt * rate)
	var n: Node3D = u.n
	n.rotation.y = u.yaw
	u.pitch = lerpf(u.pitch, pitch, 1.0 - exp(-dt * minf(rate, 12.0)))
	var b: Node3D = u.body
	b.rotation.x = u.pitch
	var low := INF
	for i in 4:
		var l: Node3D = u.legs[i]
		l.rotation.x = lerpf(l.rotation.x, legs[i], e)
		var foot := b.basis * (l.position + Basis(Vector3.RIGHT, l.rotation.x) * Vector3(0, -leg * l.scale.y, 0))
		low = minf(low, foot.y - 0.018 * absf(sin(l.rotation.x + u.pitch)))
	u.k = lerpf(u.k, belly, 1.0 - exp(-dt * 6.0))
	b.position.y = minf(-low, 0.0 if belly == 0.0 else INF) - u.k
	n.position = where + Vector3.UP * hop


func _ears(u: Dictionary, flap: float, dt: float) -> void:
	for i in 2:
		var ear: Node3D = u.ears[i]
		if ear:
			ear.rotation.z = lerpf(ear.rotation.z, flap * (1.0 if i == 0 else -1.0), 1.0 - exp(-dt * 12.0))


# ---------------------------------------------------------------- the puppies

const PUP_LEG := 0.12

func _pup(u: Dictionary, dt: float, keeper: Vector3) -> void:
	u.t -= dt
	var me: Vector3 = u.pen + Vector3(u.at.x, 0, u.at.y)
	var guest := _caller(u.pen, keeper)   # the keeper, or Poppy, leaning on the fence
	var called: bool = guest != Vector3.INF
	if called and u.do != "greet" and u.i != int(_t / 20.0) % 3 and u.get("shy", 0.0) < _t + (4.0 if guest == keeper else 0.0):   # one always has something better to do
		_pick(u, "greet", _rng.randf_range(5.0, 9.0))
	elif u.do == "greet" and (not called or u.t <= 0.0):
		u["shy"] = _t + _rng.randf_range(4.0, 9.0)
		_pick(u, "stand", 0.5)
	elif u.t <= 0.0 and u.do != "greet":
		_next_pup(u)
	var v: float = u.get("v", 0.0)
	var pitch := 0.0
	var legs := [0.0, 0.0, 0.0, 0.0]
	var rate := 9.0
	var belly := 0.0
	var hop := 0.0
	var wag := 0.5
	var down := 0.0
	var eyes := me + Vector3(sin(u.yaw) * 1.0, 0.25, cos(u.yaw) * 1.0)
	var moving := false
	match u.do:
		"walk":
			if _go_to(u, u.to, 0.34, dt, pups):
				u.t = minf(u.t, 0.0)
			moving = true
			down = 0.35 if sin(_t * 0.9 + u.i * 2.0) > 0.3 else 0.0   # nose to the straw
		"eat":
			if _go_to(u, BOWL + (Vector2(-0.35, 0.10) if u.i != 1 else Vector2(-0.08, 0.36)), 0.5, dt, pups):
				_turn(u, BOWL, dt)
				down = 0.85 + 0.12 * sin(_t * 11.0)
				pitch = 0.16
				legs = [-0.16, -0.16, -0.16, -0.16]
			else:
				moving = true
		"chase":   # one bolts round the pen, the other after it
			var o: Dictionary = u.mate
			var lead: bool = u.lead
			if lead and u.at.distance_to(u.to) < 0.12:
				u.to = Vector2(_rng.randf_range(0.35, 0.68) * -signf(u.at.x + 0.001), _rng.randf_range(-0.48, 0.48))
			_go_to(u, u.to if lead else o.at - Vector2(sin(o.yaw), cos(o.yaw)) * 0.25, 0.95 if lead else 0.9, dt, pups)
			moving = true
			wag = 1.0
			eyes = o.pen + Vector3(o.at.x, 0.2, o.at.y)
		"bow", "box":   # nose to nose: down on the elbows, tail going, then a pounce
			var o: Dictionary = u.mate
			var gap: float = u.at.distance_to(o.at)
			eyes = o.pen + Vector3(o.at.x, 0.2, o.at.y)
			wag = 1.0
			if gap > 0.50:
				_go_to(u, o.at, 0.5, dt, pups)
				moving = true
			else:
				u.v = 0.0
				_turn(u, o.at, dt)
				var beat := fmod(_t * 0.9 + u.i * 0.5, 1.0)
				if u.do == "bow" and beat < 0.62:
					pitch = 0.42
					legs = [-1.25, -1.25, -0.42, -0.42]
				elif beat < 0.9:
					pitch = -0.55
					hop = 0.05 * sin((beat - 0.62) / 0.28 * PI) if beat > 0.62 else 0.0
					legs = [-0.5 + 0.5 * sin(_t * 16.0), -0.5 - 0.5 * sin(_t * 16.0), 0.55, 0.55]
				rate = 14.0
		"sit":
			pitch = -0.50
			legs = [0.50, 0.50, -1.05, -1.05]
			if sin(_t * 0.35 + u.i * 2.1) > 0.75:   # a scratch behind the ear
				legs[2] = -2.0 + 0.35 * sin(_t * 30.0)
				down = 0.2
			eyes = to_local(get_viewport().get_camera_3d().global_position) if keeper.distance_to(me) < 4.0 and get_viewport().get_camera_3d() else eyes
		"sleep":
			belly = 0.066
			legs = [-1.45, -1.45, -1.30, -1.30]
			down = 0.50
			wag = 0.0
			(u.body as Node3D).scale = Vector3.ONE * (1.0 + 0.012 * sin(_t * 2.0 + u.i))
		"greet":
			var to: Vector3 = guest - u.pen if called else Vector3(u.at.x, 0, u.at.y)
			var fence := Vector2(to.x, to.z).clamp(Vector2(-0.70, -0.50), Vector2(0.70, 0.50))
			var along := Vector2(0.17 * (u.i - 1), 0) if absf(to.z) * PEN.x > absf(to.x) * PEN.y else Vector2(0, 0.17 * (u.i - 1))
			fence = (fence + along * 1.6).clamp(Vector2(-0.70, -0.50), Vector2(0.70, 0.50))
			eyes = guest if called else eyes
			eyes.y = 1.3
			wag = 1.4
			if u.at.distance_to(fence) > 0.09 and not u.get("up", false):
				_go_to(u, fence, 0.9, dt, pups)
				moving = true
			else:   # up on the fence, paws on the rail
				u["up"] = true
				u.v = 0.0
				_turn(u, Vector2(to.x, to.z), dt)
				pitch = -0.95
				hop = 0.035 * absf(sin(_t * 5.0 + u.i))
				legs = [-0.55 + 0.25 * sin(_t * 9.0), -0.55 - 0.25 * sin(_t * 9.0), 0.95, 0.95]
				rate = 12.0
	if u.do != "greet":
		u["up"] = false
	if u.do != "sleep":
		(u.body as Node3D).scale = Vector3.ONE
	if moving:
		v = u.v
		var g := _trot(u, v, PUP_LEG, dt)
		legs = g
		rate = 40.0
		if v > 0.62:   # a gallop rocks
			pitch = 0.16 * sin(u.ph + 0.6)
			hop = 0.022 * absf(sin(u.ph))
	else:
		u.v = move_toward(u.get("v", 0.0), 0.0, dt * 4.0)
		for l: Node3D in u.legs:
			l.scale.y = 1.0
	_put(u, u.pen + Vector3(u.at.x, 0, u.at.y), pitch, legs, rate, dt, PUP_LEG, belly, hop)
	_watch(u, eyes, 0.0 if down > 0.3 else 0.9, dt, down)
	u.wag = lerpf(u.wag, wag, 1.0 - exp(-dt * 5.0))
	(u.tail as Node3D).rotation = Vector3(0.5 * (1.0 - minf(1.0, u.wag * 2.0)), sin(_t * (9.0 + 8.0 * u.wag) + u.i) * 0.55 * minf(1.0, u.wag), 0)
	_ears(u, 0.10 + 0.32 * absf(sin(u.ph)) * smoothstep(0.3, 0.9, u.get("v", 0.0)) + hop * 5.0, dt)


## Who stands at a pen's fence: the keeper first, else Poppy on her round, else nobody (INF).
func _caller(pen: Vector3, keeper: Vector3) -> Vector3:
	var d := keeper - pen
	if absf(d.x) < PEN.x + 0.95 and absf(d.z) < PEN.y + 0.95:
		return keeper
	if not poppy.is_empty() and poppy.rig.root.visible and poppy.way.is_empty() and ROUND[poppy.stop][0] == ("pups" if pen == PUP_PEN else "buns"):
		return poppy.at
	return Vector3.INF


func _next_pup(u: Dictionary) -> void:
	var mates := pups.filter(func(o): return o != u and not o.do in ["greet", "sleep", "chase", "bow", "box"])
	var r := _rng.randf()
	var asleep := pups.any(func(o): return o.do == "sleep")
	if r < 0.42 and not mates.is_empty() and not u.do in ["chase", "bow"]:
		var o: Dictionary = mates[_rng.randi() % mates.size()]
		var s := _rng.randf_range(4.0, 7.5)
		var game := "chase" if _rng.randf() < 0.5 else "bow"
		for q in [[u, o, true], [o, u, false]]:
			q[0]["mate"] = q[1]
			q[0]["lead"] = q[2]
			q[0]["to"] = -q[0].at
			_pick(q[0], game, s)
	elif r < 0.66:
		u["to"] = _spot(pups, u)
		_pick(u, "walk", 6.0)
	elif r < 0.78 and not pups.any(func(o): return o.do == "eat"):
		_pick(u, "eat", 7.0)
	elif r < 0.88 and not asleep and u.do != "sleep":
		_pick(u, "sleep", _rng.randf_range(9.0, 16.0))
	else:
		_pick(u, "sit", _rng.randf_range(3.0, 7.0))


# ---------------------------------------------------------------- the bunnies

const BUN_LEG := 0.062

func _bun(u: Dictionary, dt: float, keeper: Vector3) -> void:
	u.t -= dt
	var called := _caller(u.pen, keeper)
	if u.t <= 0.0:
		var r := _rng.randf()
		if r < 0.55:
			u["to"] = _spot(buns, u)
			if called != Vector3.INF and _rng.randf() < 0.7:   # curious, in their own time
				var c := called - BUN_PEN
				u.to = Vector2(c.x, c.z).clamp(Vector2(-0.68, -0.46), Vector2(0.68, 0.46))
			_pick(u, "hop", 8.0)
		elif r < 0.68 and not buns.any(func(o): return o.do == "eat"):
			u["to"] = BOWL + Vector2(-0.27, 0.06)
			_pick(u, "eat", 9.0)
		elif r < 0.85:
			_pick(u, "up", _rng.randf_range(2.0, 4.0))
		else:
			_pick(u, "loaf", _rng.randf_range(5.0, 10.0))
	var pitch := 0.0
	var legs := [0.0, 0.0, 0.0, 0.0]
	var hop := 0.0
	var down := 0.12 * sin(_t * 1.3 + u.i) * float(sin(_t * 0.8 + u.i * 3.0) > 0.4)
	var belly := 0.0
	var ear := 0.06
	var me: Vector3 = u.pen + Vector3(u.at.x, 0, u.at.y)
	var eyes := me + Vector3(sin(u.yaw + sin(_t * 0.5 + u.i * 2.0) * 0.7), 0.22, cos(u.yaw + sin(_t * 0.5 + u.i * 2.0) * 0.7))
	var there: bool = u.do in ["hop", "eat"] and u.at.distance_to(u.to) < 0.10
	if u.do in ["hop", "eat"] and (not there or u.get("air", 0.0) > 0.0):   # a spring, a landing, a think
		u["air"] = u.get("air", 0.0) - dt
		if u.air < -u.get("rest", 0.2):
			u.air = 0.32
			u["rest"] = _rng.randf_range(0.05, 0.16) if _rng.randf() < 0.75 else _rng.randf_range(0.5, 1.3)
			u["step"] = minf(0.24, u.at.distance_to(u.to))
		if u.air > 0.0:
			var q: float = 1.0 - u.air / 0.32
			u.at = (u.at + Vector2(sin(u.yaw), cos(u.yaw)) * u.step / 0.32 * dt).clamp(Vector2(-0.76, -0.56), Vector2(0.76, 0.56))
			for o in buns:
				var a: Vector2 = u.at - o.at
				if o != u and a.length() < 0.25:
					u.at += a.normalized() * (0.25 - a.length())
			u.at = u.at.clamp(Vector2(-0.76, -0.56), Vector2(0.76, 0.56))   # a friend's nudge never puts one through the fence
			hop = 0.075 * 4.0 * q * (1.0 - q) * clampf(u.step / 0.2, 0.4, 1.0)
			pitch = lerpf(-0.30, 0.34, q)
			legs = [lerpf(0.5, -0.7, q), lerpf(0.5, -0.7, q), lerpf(0.9, -0.5, q), lerpf(0.9, -0.5, q)]
			ear = 0.22
		else:
			_turn(u, u.to, dt * 1.6)
	elif u.do == "hop":
		u.t = minf(u.t, _rng.randf_range(0.0, 0.8))
	elif u.do == "eat":
		_turn(u, BOWL, dt)
		down = 0.55 + 0.07 * sin(_t * 15.0)
	elif u.do == "up":   # sat up tall, paws tucked, looking about
		pitch = -0.85
		legs = [0.2, 0.2, 0.55, 0.55]
		eyes = Vector3(keeper.x, 1.4, keeper.z) if keeper.distance_to(me) < 4.0 else eyes
	elif u.do == "loaf":
		belly = 0.012
		ear = -0.05
		down = 0.10
	_put(u, me, pitch, legs, 24.0 if hop > 0.0 else 10.0, dt, BUN_LEG, belly, hop)
	_watch(u, eyes, 0.0 if down > 0.3 else 0.8, dt, down + 0.02 * sin(_t * 19.0))   # the nose never stops
	_ears(u, ear + 0.03 * sin(_t * 2.1 + u.i), dt)
	for i in 2:   # back in the wind of a hop, one turned to a sound now and then
		(u.ears[i] as Node3D).rotation.x = lerpf((u.ears[i] as Node3D).rotation.x, -0.55 if hop > 0.0 or u.do == "loaf" else (0.25 if sin(_t * 0.7 + i * 2.0 + u.i) > 0.8 else 0.0), 1.0 - exp(-dt * 10.0))


# ---------------------------------------------------------------- the kittens

const KIT_LEG := 0.10

func _perch(i: int) -> Vector3:
	return TREE + PERCH[i] + Vector3(PERCH_X[i], 0, 0)


func _kit(u: Dictionary, dt: float, keeper: Vector3) -> void:
	u.t -= dt
	var here := _perch(u.on)
	var pitch := 0.0
	var legs := [0.0, 0.0, 0.0, 0.0]
	var belly := 0.0
	var down := 0.0
	var swish := 0.35
	var hop := Vector3.ZERO
	if u.t <= 0.0 and u.do != "jump":
		var free: Array = HOPS[u.on].filter(func(s): return kits.all(func(o): return o.on != s and o.get("to", -1) != s))
		if not free.is_empty() and _rng.randf() < 0.55:
			u["to"] = free[_rng.randi() % free.size()]
			u["q"] = -0.5
			_pick(u, "jump", 9.0)
		else:
			u["face"] = _rng.randf_range(-PI, PI)   # out of the window, or into the room
			_pick(u, ["sit", "groom", "nap", "bat"][_rng.randi() % 4], _rng.randf_range(4.0, 9.0))
	var eyes := here + Vector3(sin(u.yaw + sin(_t * 0.4 + u.i)) * 1.0, 0.2, cos(u.yaw + sin(_t * 0.4 + u.i)))
	if keeper.distance_to(here) < 2.6 and not u.do in ["nap", "groom"]:
		eyes = Vector3(keeper.x, 1.4, keeper.z)
	var face: float = u.get("face", 2.6 + 0.4 * u.i)
	match u.do:
		"sit", "groom":
			pitch = -0.62
			legs = [0.62, 0.62, -0.95, -0.95]
			if u.do == "groom":
				legs[0] = -1.05 + 0.22 * sin(_t * 7.0)
				down = 0.55 + 0.14 * sin(_t * 7.0)
		"nap":
			belly = 0.046
			legs = [-1.4, -1.4, -1.35, -1.35]
			down = 0.42
			swish = 0.08
		"bat":   # a paw at whatever is not there
			pitch = -0.30
			legs = [-0.9 + 0.8 * sin(_t * 8.0), 0.30, 0.10, 0.10]
			swish = 0.7
		"jump":
			var to := _perch(u.to)
			var d := to - here
			face = atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.05 else u.yaw
			u.q += dt / (0.5 if u.q < 0.0 else 0.46)
			swish = 0.9
			if u.q < 0.0:   # gathers itself
				pitch = -0.12 * signf(d.y)
				belly = 0.022
				legs = [-0.35, -0.35, -0.55, -0.55]
			elif u.q < 1.0:
				var q: float = u.q
				hop = d * q + Vector3.UP * (4.0 * q * (1.0 - q) * (0.16 + 0.10 * absf(d.y)) + maxf(d.y, 0.0) * 0.35 * sin(q * PI))
				pitch = lerpf(-0.75, 0.45, q)
				legs = [-0.9, -0.9, 0.9, 0.9]
			else:
				u.on = u.to
				u.to = -1
				here = _perch(u.on)
				_pick(u, "sit", _rng.randf_range(3.0, 7.0))
	u.yaw += clampf(angle_difference(u.yaw, face), -dt * 6.0, dt * 6.0)
	_put(u, here, pitch, legs, 14.0 if u.do == "jump" else 9.0, dt, KIT_LEG, belly)
	(u.n as Node3D).position += hop
	_watch(u, eyes, 0.0 if down > 0.3 else 0.9, dt, down)
	var tail: Node3D = u.tail
	tail.rotation = Vector3(-0.45 * absf(sin(u.pitch)), sin(_t * 1.7 + u.i * 2.0) * swish, sin(_t * 1.1 + u.i) * swish * 0.4)


# ---------------------------------------------------------------- the birds and the bath

## Side steps along the perch, a bob, the head cocked over, and now and then the wings.
func _bird(b: Dictionary, dt: float, keeper: Vector3) -> void:
	b.t -= dt
	if b.t <= 0.0:
		b.do = ["sit", "cock", "step", "flap", "bob"][_rng.randi() % 5]
		b.t = _rng.randf_range(0.7, 2.4) if b.do != "flap" else 0.8
		b["to"] = _rng.randf_range(-0.05, 0.05)
		b["tilt"] = _rng.randf_range(-0.5, 0.5)
		b["turn"] = _rng.randf_range(-1.1, 1.1)
	var big := 1.6 if b.i == 3 else 1.0
	var flap := 0.0
	var hop := 0.0
	if b.do == "step" and absf(b.x - b.to) > 0.004:
		b.x = move_toward(b.x, b.to, dt * 0.07)
		hop = 0.008 * big * absf(sin(_t * 12.0))
	elif b.do == "flap":
		flap = 0.55 + 0.55 * sin(_t * (18.0 if b.i == 3 else 34.0))
		hop = 0.012 * big
	var n: Node3D = b.n
	n.rotation.y = b.yaw0
	n.position = b.base + n.basis.x * b.x * big + Vector3.UP * hop
	var e := 1.0 - exp(-dt * 9.0)
	var h: Node3D = b.head
	var turn: float = b.get("turn", 0.0)
	if b.i == 3 and keeper.distance_to(b.base) < 3.0:   # the macaw knows when he has company
		turn = clampf(angle_difference(b.yaw0, atan2(keeper.x - b.base.x, keeper.z - b.base.z)), -1.3, 1.3)
	h.rotation = h.rotation.lerp(Vector3(0.45 * absf(sin(_t * 6.0)) if b.do == "bob" else 0.0, turn, b.get("tilt", 0.0) if b.do == "cock" else 0.0), e)
	(b.body as Node3D).rotation.x = lerpf((b.body as Node3D).rotation.x, 0.14 * sin(_t * 6.0) if b.do == "bob" else 0.0, e)
	for i in 2:
		(b.wings[i] as Node3D).rotation.z = lerpf((b.wings[i] as Node3D).rotation.z, flap * (1.0 if i == 0 else -1.0), 1.0 - exp(-dt * 40.0))
	(b.tail as Node3D).rotation.x = 0.10 * sin(_t * 1.9 + b.i)


## The one in the tub: content while he is scrubbed, and a good shake now and then.
func _bathe(dt: float, keeper: Vector3) -> void:
	var u := _bather
	var washing: bool = not poppy.is_empty() and poppy.rig.root.visible and poppy.way.is_empty() and ROUND[poppy.stop][0] == "wash"
	var shake := 1.0 if fmod(_t, 13.0) < 0.9 and not washing else 0.0
	var h: Node3D = u.head
	var look := clampf(angle_difference((u.n as Node3D).rotation.y, atan2(keeper.x - TUB.x, keeper.z - TUB.z)), -1.0, 1.0) if keeper.distance_to(TUB) < 3.5 else 0.6 * sin(_t * 0.5)
	var want := Vector3(-0.22 if washing else 0.05 * sin(_t * 1.2), 0.0 if washing else look, (0.10 * sin(_t * 5.0)) if washing else 0.0)
	h.rotation = h.rotation.lerp(want, 1.0 - exp(-dt * 7.0))
	h.rotation.z += shake * 0.45 * sin(_t * 32.0)
	(u.body as Node3D).rotation.y = shake * 0.16 * sin(_t * 32.0 + 0.8)
	_ears(u, 0.1 + shake * 0.8 * absf(sin(_t * 32.0)), dt)


# ---------------------------------------------------------------- Poppy

func _path(from: Vector3, to: Vector3) -> Array:
	var cell := func(p: Vector3) -> Vector2i:
		var c := Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))
		var best := c
		var far := INF
		for x in range(-4, 5):
			for z in range(-4, 5):
				var q: Vector2i = c + Vector2i(x, z)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q) and Vector2(x, z).length() < far:
					far = Vector2(x, z).length()
					best = q
		return best
	var raw := _grid.get_id_path(cell.call(from), cell.call(to))
	var out := []
	var at := Vector2(from.x, from.z)
	var i := 0
	while i < raw.size():   # straight on for as far as the way is clear
		var j := raw.size() - 1
		while j > i and not _clear(at, Vector2(raw[j]) * 0.1):
			j -= 1
		at = Vector2(raw[j]) * 0.1
		out.append(Vector3(at.x, FLOOR, at.y))
		i = j + 1
	out.append(to)
	return out


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.08)
	for i in range(1, n + 1):
		var q := a.lerp(b, i / float(n))
		if not _free_at(q.x, q.y, 0.25):
			return false
	return true


func _work(dt: float, keeper: Vector3) -> void:
	var P := poppy
	var r: Dictionary = P.rig
	var was := _arm_pose(r)
	var to_keeper: Vector3 = (keeper - P.at) * Vector3(1, 0, 1)
	var v := 0.0
	var face: float = P.yaw
	var squat := 0.0
	var bend := 0.0
	var arms = null   ## [[shoulder x, elbow x] left, right]
	var nod := 0.0
	var close := 0.0   ## the hands brought together in front
	P.talk = maxf(0.0, P.talk - dt)
	if GameState.ui_open and P.talk > 0.0:
		P.talk = maxf(P.talk, 1.0)
	if P.talk > 0.0:
		face = atan2(to_keeper.x, to_keeper.z)
	elif not P.way.is_empty():
		var d: Vector3 = (P.way[0] - P.at) * Vector3(1, 0, 1)
		if d.length() < 0.06:
			P.way.pop_front()
		else:
			face = atan2(d.x, d.z)
			var off := absf(angle_difference(P.yaw, face))
			var blocked := to_keeper.length() < 0.85 and to_keeper.normalized().dot(d.normalized()) > 0.2
			v = 0.0 if blocked else 0.95 * clampf(1.3 - off, 0.0, 1.0) * clampf(d.length() * 3.0, 0.35, 1.0)
			P.at += d.normalized() * minf(v * dt, d.length())
		if P.way.is_empty():
			P.t = ROUND[P.stop][3]
	else:
		P.t -= dt
		face = ROUND[P.stop][2]
		var t := _t
		var settled := absf(angle_difference(P.yaw, face)) < 0.4
		match String(ROUND[P.stop][0]) if settled else "":
			"feed":   # a pinch of flakes over the top row, a look along the tanks
				var s := 0.5 + 0.5 * sin(t * 0.9)
				arms = [[-0.35, -0.9], [-2.05 - 0.10 * s, -0.45 + 0.16 * sin(t * 13.0) * s]]
			"pups", "buns":   # down by the fence, a hand over it
				squat = 0.17
				bend = 0.42
				close = 0.22
				nod = 0.15
				arms = [[-1.30, -0.45], [-1.72 + 0.10 * sin(t * 6.0), -0.12 + 0.18 * sin(t * 6.0 + 1.0)]]
			"wash":
				bend = 0.40
				nod = 0.15
				squat = 0.05
				close = 0.42
				arms = [[-1.68 + 0.14 * sin(t * 8.0), -0.30], [-1.68 - 0.14 * sin(t * 8.0), -0.30]]
			"tidy":   # one tin up, one tin along
				var s := 0.5 + 0.5 * sin(t * 1.4)
				arms = [[lerpf(-0.8, -1.75, s), -0.5], [lerpf(-1.75, -0.8, s), -0.5]]
				nod = lerpf(0.1, -0.15, s)
			"birds":
				arms = [[-0.3, -0.7], [-1.45 + 0.08 * sin(t * 3.0), -0.75]]
				nod = 0.06 * sin(t * 3.0)
		if P.t <= 0.0:
			P.stop = (P.stop + 1) % ROUND.size()
			P.way = _path(P.at, ROUND[P.stop][1])
	P.yaw += clampf(angle_difference(P.yaw, face), -dt * 4.5, dt * 4.5)
	var root: Node3D = r.root
	root.position = P.at
	root.rotation.y = P.yaw
	var g: Gait = r.gaiter
	var e := 1.0 - exp(-dt * 5.0)
	g.squat = lerpf(g.squat, squat, e)
	P["bend"] = lerpf(P.get("bend", 0.0), bend, e)
	g.lean = P.bend
	g.walk(dt, v)
	if arms:
		for i in 2:
			(r.arms[i] as Node3D).rotation = Vector3(arms[i][0], 0.0, (r.hang * 0.6 - close) * (1.0 if i == 0 else -1.0))
			(r.elbows[i] as Node3D).rotation = Vector3(arms[i][1], 0.0, 0.0)
		_ease_arms(r, was, dt)
	var head: Node3D = r.head
	var turn := 0.0
	if to_keeper.length() < 2.6:   # a look over at whoever walks by
		turn = clampf(angle_difference(P.yaw, atan2(to_keeper.x, to_keeper.z)), -0.9, 0.9)
		turn = turn if absf(angle_difference(P.yaw, atan2(to_keeper.x, to_keeper.z))) < 1.7 else 0.0
	head.rotation = head.rotation.lerp(Vector3(nod, turn * 0.8, 0.0), e)
	g.plant()
	(get_node("Talk") as Node3D).position = P.at + Vector3(0, 1.25, 0)


func _chat() -> void:
	poppy.talk = 3.0
	_say(WHO, ROLE, SAY[_said % SAY.size()])
	_said += 1


## The nearest of them comes to your hand.
func _pet(who: Array, player: Node3D) -> void:
	var at := to_local(player.global_position)
	var near: Dictionary = who[0]
	for u in who:
		if (u.pen + Vector3(u.at.x, 0, u.at.y)).distance_to(at) < (near.pen + Vector3(near.at.x, 0, near.at.y)).distance_to(at):
			near = u
	if who == pups:
		_pick(near, "greet", 6.0)
		Sfx.play("puppy", near.n.global_position, 1.0)
	else:
		_pick(near, "loaf", 3.0)
	var n: Node3D = near.n
	PatHand.pat(player, HandMove.world(func() -> Transform3D: return Transform3D(n.global_basis, (near.head as Node3D).global_position + Vector3.UP * (0.13 if who == pups else 0.09))))


# ---------------------------------------------------------------- the check (world.gd "pets")

## A simulated minute and a half: everybody moved, nobody left their pen or walked through anything, and Poppy made her round.
func check():   ## untyped: a script error gives null, which fails
	while not _build():
		pass
	var until := Time.get_ticks_msec() + 20000
	while poppy.is_empty():
		_people_in(Vector3(0, 0, 30))
		if Time.get_ticks_msec() > until:
			return "pets: Poppy never came in"
		await get_tree().process_frame
	set_process(false)
	poppy.rig.root.visible = true
	var went := {}
	var did := {}
	var from := (pups + buns).map(func(u): return u.at)
	var legs := 0.0
	for i in 2700:
		var was: float = pups[0].legs[0].rotation.x
		step(1.0 / 30.0, Vector3(0, 0, -20))
		legs += absf(pups[0].legs[0].rotation.x - was)
		for u in pups + buns:
			did[u.do] = true
			if absf(u.at.x) > PEN.x - 0.15 or absf(u.at.y) > PEN.y - 0.15 or not u.at.is_finite():
				return "pets: a %s is at %s, through its fence" % ["puppy" if u in pups else "bunny", u.at]
		if poppy.way.is_empty():
			went[poppy.stop] = true
		elif not _free_at(poppy.at.x, poppy.at.z, 0.12):
			return "pets: Poppy walked through something at %s" % poppy.at
	set_process(true)
	for i in from.size():
		if (pups + buns)[i].at.distance_to(from[i]) < 0.01:
			return "pets: animal %d never left its place" % i
	if legs < 10.0 or did.size() < 7:
		return "pets: the puppies hardly move (%.1f rad of legs, %s)" % [legs, did.keys()]
	if went.size() < 4:
		return "pets: Poppy made %d stops in a minute and a half" % went.size()
	# the keeper at the fence: two of them come, and E pets one
	var came := false
	for i in 360:
		step(1.0 / 30.0, PUP_PEN + Vector3(0, 0, 1.3))
		came = came or pups.any(func(u): return u.do == "greet" and u.get("up", false))
	if not came:
		return "pets: no puppy came to the fence"
	return ""
