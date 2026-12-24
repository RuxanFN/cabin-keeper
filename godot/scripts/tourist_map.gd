class_name TouristMap
extends Node
## The keeper's fold-out tourist map of Maplewood Falls (M). It comes up folded in both mittens, cover first, pleats out sideways,
## drops its lower half and a red pin lands where the keeper is; M or Esc folds it away. Held as the notebook is (notebook.gd): in the hands' own
## world, the night going on behind it. The sheet and pin are build_tourist_map.py's, the picture bake_tourist_map.py's.
##
## The map is drawn, not to scale, so the pin goes by `anchors`: places known both in the world and on the paper. Near one it
## stands on it, between them it is weighed from all, nearest most.

const ART := "res://assets/ui/map/"
const SIZE := Vector2(0.40, 0.25)   ## the sheet, in metres
const PANEL := 0.08
const SHUT := 1.52                  ## how far the pleats stand folded and opened out, radians
const FLAT := 0.10
const POSE_POS := Vector3(0, -0.008, -0.36)
const POSE_TILT := -0.24
const POSE_SCALE := 1.24
const OPEN_SECS := 1.5
const SHUT_SECS := 0.7

var hands: Hands
var open := false
var k := 0.0                        ## 0 lowered, folded .. 1 raised, unfolded
var rig: Node3D
var pin: Node3D
var pin_uv := Vector2(-1, -1)       ## where the pin stands on the sheet, 0..1
var _turn: Node3D
var _mat: ShaderMaterial
var _arms: Array = []
var _t := 0.0
var _heard := 0
var _data := {}


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(ART + "tourist_map.json"))
	get_tree().create_timer(3.0).timeout.connect(func():   # built while the night settles in, as the notebook is, or the first M hitches
		if rig == null:
			_build())


func _notebook() -> Notebook:
	return get_tree().get_first_node_in_group("notebook") as Notebook


func open_map() -> void:
	if open or GameState.ui_open or _notebook() == null or _notebook().busy():
		return
	if rig == null:
		_build()
	if rig == null:
		return
	open = true
	_heard = 0
	Sfx.play("page_up")
	pin_uv = locate()
	GameState.ui_open = true
	GameState.n["nbOpen"] = true   # the night clock keeps running, as while reading the notebook


func close() -> void:
	if not open:
		return
	open = false
	Sfx.play("page_down")
	GameState.ui_open = false
	GameState.n["nbOpen"] = false


func _build() -> void:
	var player := get_tree().get_first_node_in_group("player")
	hands = (player.hands as Hands) if player else null
	if hands == null:
		return
	var root: Node = (load("res://assets/models/tourist_map.glb") as PackedScene).instantiate()
	rig = Node3D.new()
	rig.visible = false
	hands.view_root().add_child(rig)
	_turn = Node3D.new()
	_turn.scale = Vector3.ONE * POSE_SCALE
	rig.add_child(_turn)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet := root.find_child("Map_sheet", true, false) as MeshInstance3D
	pin = root.find_child("Map_pin", true, false)
	for n in [sheet, pin]:
		n.get_parent().remove_child(n)
		n.owner = null
		_turn.add_child(n)
	root.free()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/tourist_map.gdshader")
	_mat.set_shader_parameter("front_tex", load(ART + "tourist_map.png"))
	_mat.set_shader_parameter("back_tex", load(ART + "tourist_map_back.png"))
	sheet.material_override = _mat
	sheet.custom_aabb = AABB(Vector3(-0.25, -0.15, -0.15), Vector3(0.5, 0.3, 0.3))
	for s: float in [1.0, -1.0]:   # the notebook's own mittens, thumb over the front
		var a: Node3D = hands._make_arm(_grip(s, SIZE.x / 2), s < 0.0)
		if a:
			rig.add_child(a)
			_arms.append([s, a])


## Where a mitten holds the edge `half` metres out from the middle.
func _grip(s: float, half: float) -> Dictionary:
	var at := Vector3(s * (half * POSE_SCALE - 0.004), -0.060, 0.012)
	var shoulder := Basis.from_euler(Vector3(POSE_TILT, 0, 0)).inverse() * (Vector3(s * 0.2, -0.36, 0.08) - POSE_POS)
	return {"at": at, "dir": shoulder - at, "along": Vector3(0, 1, 0), "back": Vector3(s, 0, -0.35), "pose": "book", "scale": Hands.ARM_SCALE * 0.76}


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	if open and (GameState.n.is_empty() or GameState.n.get("over", false)):
		close()   # the night ended under it
	if k <= 0.0 and not open or rig == null:
		return
	k = clampf(k + (minf(dt, 1.0 / 30.0) / OPEN_SECS if open else -dt / SHUT_SECS), 0.0, 1.0)   # capped steps, so a slow frame cannot make it jump
	var nb := _notebook()
	hands.drop = maxf(Notebook._smoother(clampf(k * 3.0, 0.0, 1.0)), Notebook._smoother(nb.k) if nb else 0.0) * 0.5
	rig.visible = k > 0.0
	pose(k)
	var step := 0 if k < 0.3 else 1 if k < 0.62 else 2 if k < 0.93 else 3   # a rustle as it spreads and as it drops open, a tap for the pin
	if open and step > _heard:
		_heard = step
		if step < 3:
			Sfx.play("flip")


static func _part(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)


## The whole unfolding from one number: up (to 0.35), the pleats out (0.28 to 0.7), the lower half down (0.62 to 0.92), the pin.
func pose(x: float) -> void:
	var up := 1.0 - pow(1.0 - clampf(x / 0.35, 0.0, 1.0), 3.0)
	var spread := _part(x, 0.28, 0.70)
	var theta := lerpf(SHUT, FLAT, spread)
	var phi := PI * (1.0 - _part(x, 0.62, 0.92))
	_mat.set_shader_parameter("theta", theta)
	_mat.set_shader_parameter("phi", phi)
	var sway: float = hands._sway.x
	rig.position = POSE_POS + Vector3(sway * 0.4, -(1.0 - up) * 0.42 + sin(_t * 1.3) * 0.002, (1.0 - spread) * 0.03)
	rig.basis = Basis.from_euler(Vector3(POSE_TILT - (1.0 - up) * 0.9 + sin(_t * 0.9) * 0.005, sway * 0.6, sin(_t * 0.7) * 0.004))
	_turn.rotation.y = -PI / 2 * (1.0 - spread)   # shut, the pleats stand edge on: turned so the cover faces you
	_turn.position.y = -SIZE.y / 4 * POSE_SCALE * (1.0 - _part(x, 0.62, 0.92))   # half as tall while folded: kept in the middle
	var half := maxf(PANEL / 2, SIZE.x / 2 * cos(theta))
	for a in _arms:
		var g := _grip(a[0], half)
		hands._aim_arm(a[1], g.at, g.dir, g.along, false, g.scale, g.back)
	var drop := _part(x, 0.90, 1.0)
	pin.visible = drop > 0.0
	pin.position = fold(pin_uv, theta, phi) + Vector3(0, 0.02, 0.05) * (1.0 - drop)
	pin.rotation = Vector3(-0.55, 0.30, 0)


## Where a spot on the sheet is, folded so far: the shader's own sum.
static func fold(uv: Vector2, theta: float, phi: float) -> Vector3:
	var x := (uv.x - 0.5) * SIZE.x
	var y := (0.5 - uv.y) * SIZE.y
	var c := clampi(int(uv.x * 5.0), 0, 4)
	var f := uv.x * 5.0 - c
	var h := PANEL * sin(theta)
	var p := Vector3(x * cos(theta), y, (1.0 - f if c % 2 == 0 else f) * h - h * 0.5)
	if y < 0.0:
		p.y = y * cos(phi)
		p.z += -y * sin(phi)
	return p


# ---------------------------------------------------------------- you are here

## The keeper's place on the sheet.
func locate() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return place(player.global_position, anchors())


static func place(at: Vector3, known: Array) -> Vector2:
	var sum := Vector2.ZERO
	var all := 0.0
	for a in known:
		var w := 1.0 / pow(maxf(Vector2(at.x, at.z).distance_squared_to(a[0]), 0.25), 2.0)
		sum += a[1] * w
		all += w
	return sum / all


## [world x and z, place on the sheet], for whatever of the world is there yet.
func anchors() -> Array:
	var out := []
	var inn := get_parent() as Node3D
	_know(out, inn.global_position, _uv(_data.home))
	var run := get_tree().get_first_node_in_group("sled_run")
	if run:
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SledRun.COURSE))
		_line(out, range(c.x.size()).map(func(i): return run.to_global(Vector3(c.x[i], 0, c.z[i]))), _data.sled, 8)
	var w := get_tree().current_scene.get_node_or_null("World")
	var road = w.road if w else null
	if road == null or road.path.is_empty():
		return out
	var world := func(P): return P.map(func(p): return road.to_global(p))
	var way: Array = world.call(road.path)
	var town: Transform3D = road.global_transform * road.town_at
	# the drive in three stretches, so its two turnings sit where they are drawn
	var cut := [0, _near(way, road.to_global(road.lane_path[0])), _near(way, road.to_global(road.pass_path[0])), _near(way, town * Vector3(_data.street[0][0], 0, 0))]
	var drawn: Array = _data.drive
	var pts := drawn.map(func(q): return Vector3(q[0], 0, q[1]))
	var turn := func(q): return _near(pts, Vector3(q[0], 0, q[1]))
	var at := [0, turn.call(_data.village[0]), turn.call(_data["pass"][0]), drawn.size() - 1]
	for i in 3:
		_line(out, way.slice(cut[i], cut[i + 1] + 1), drawn.slice(at[i], at[i + 1] + 1), 14)
	_line(out, world.call(road.lane_path), _data.village, 10)
	_line(out, world.call(road.pass_path), _data["pass"], 16)
	_know(out, road.to_global(road.VALLEY), _uv(_data.lake))
	for q in _data.street:
		_know(out, town * Vector3(q[0], 0, 0), Vector2(q[1], q[2]))
	_know(out, town * TownPlaces.PLACES.square.pos, _uv(_data.square))
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layout.json")).place
	for key in _data.places:
		var p: Vector3 = Vector3(shops[key].x, 0, shops[key].z) if shops.has(key) else TownPlaces.PLACES[key].pos
		_know(out, town * p, _uv(_data.places[key]))
	return out


static func _uv(q: Array) -> Vector2:
	return Vector2(q[0], q[1])


static func _know(out: Array, at: Vector3, uv: Vector2) -> void:
	out.append([Vector2(at.x, at.z), uv])


static func _near(P: Array, q: Vector3) -> int:
	var best := 0
	for i in P.size():
		if Vector2(P[i].x - q.x, P[i].z - q.z).length_squared() < Vector2(P[best].x - q.x, P[best].z - q.z).length_squared():
			best = i
	return best


## A way in the world and the same way as drawn, end to end, known at `n` + 1 places along it.
static func _line(out: Array, way: Array, drawn: Array, n: int) -> void:
	for i in n + 1:
		var t := float(i) / n
		var j := t * (drawn.size() - 1)
		_know(out, way[roundi(t * (way.size() - 1))], _uv(drawn[int(j)]).lerp(_uv(drawn[mini(int(j) + 1, drawn.size() - 1)]), j - int(j)))


# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_M and (open or not GameState.ui_open):
		if open:
			close()
		else:
			open_map()
		get_viewport().set_input_as_handled()
	elif open and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
