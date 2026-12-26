class_name FishPail
extends Node3D
## The pail the catch waits in (Pond, by the pantry): water that sloshes, and fish that lie still, stir now and then, and flap their tails when
## somebody comes up. A flap throws the water about and splashes. Child of the pail's node.

const WATER_Y := 0.185
const WATER_R := 0.131

var flaps := 0             ## so far (the check)
var _fish: Array[Dictionary] = []
var _water: MeshInstance3D
var _cup = null
var _wait := 3.0
var _near := false


func _ready() -> void:
	_water = MeshInstance3D.new()
	_water.name = "PailWater"
	_water.mesh = _disc()
	_water.position.y = WATER_Y
	add_child(_water)


## The water's surface: rings enough for Liquids to bend.
static func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 7
	var round := 32
	for i in rings + 1:
		for j in round + 1:
			var a := TAU * j / round
			var p := Vector2(cos(a), sin(a)) * WATER_R * i / rings
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(1, 0, 0, 1))
			st.set_uv(p / WATER_R * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x, 0, p.y))
	for i in rings:
		for j in round:
			var k := i * (round + 1) + j
			for q in [k, k + round + 1, k + 1, k + 1, k + round + 1, k + round + 2]:
				st.add_index(q)
	var m := StandardMaterial3D.new()
	m.resource_name = "PailWater"
	m.albedo_color = Color("86aab0")
	st.set_material(m)
	return st.commit()


## The fish that are in it now (nodes already standing where they rest).
func hold(fish: Array) -> void:
	_fish.clear()
	for f: Node3D in fish:
		_fish.append({"n": f, "home": f.transform, "t": -1.0, "side": 1.0})
	_wait = 0.4   # the one just put in is lively


func flap(f: Dictionary, hard := 1.0) -> void:
	f.t = 0.0
	f.side = hard * (1.0 if randf() < 0.5 else -1.0)
	flaps += 1
	if _cup == null:
		_cup = Liquids.cup_of(_water)
	if _cup:
		_cup.dev_v += Vector2.from_angle(randf() * TAU) * 1.6 * hard
		_cup.two_v += Vector2.from_angle(randf() * TAU) * 0.10 * hard
		_cup.ring_v += 0.08 * hard
	Sfx.play("fish_flap", global_position + Vector3.UP * 0.2, 0.15 + 0.2 * hard, randf_range(0.92, 1.1))


func _process(dt: float) -> void:
	if _fish.is_empty() or not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 99.0
	var came := far < 1.7 and not _near
	_near = far < (2.1 if _near else 1.7)
	_wait -= dt
	if far < 7.0 and (came or _wait <= 0.0):
		_wait = randf_range(5.0, 14.0)
		flap(_fish.pick_random(), 1.0 if came else randf_range(0.5, 1.0))
	for f in _fish:
		if f.t >= 0.0:
			_move(f, dt)


## Three beats of the tail, dying away: the body twists about its tail end, down in the water.
func _move(f: Dictionary, dt: float) -> void:
	f.t += dt
	var k := exp(-f.t * 3.2) * smoothstep(0.0, 0.05, f.t)
	if f.t > 1.6:
		f.t = -1.0
		f.n.transform = f.home
		return
	var home: Transform3D = f.home
	var tail := home * Vector3(-0.09, 0, 0)
	var turn := Basis(Vector3.UP, sin(f.t * 26.0) * 0.55 * f.side * k) * Basis(home.basis.z.normalized(), sin(f.t * 21.0) * 0.16 * k)
	f.n.transform = Transform3D(turn, tail - turn * tail + Vector3.UP * absf(sin(f.t * 13.0)) * 0.03 * k) * home
