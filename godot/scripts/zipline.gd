class_name Zipline
extends Node3D
## The zipline home (Kevin, 2027-01-01; docs/superpowers/specs/2027-01-01-zipline-home-design.md). The old cable from the lookout tower down to the cabin
## lies in the snow. Three clamps hold its top end again (E at the tower's jetty), then the winch by the cabin pulls it tight (hold E), and from then on
## E on the swing seat flies you home over the treetops: W leans into it, S brakes, you look where you like. Your truck is in its bay when you get there.
## `g.zip`: clamps done, 0..CLAMPS, and READY once it is tight. Models: clay_zipline.glb (cabin-keeper/blender/build_clay_zipline.py).
## In the road zone's space, which is the world's. RoadScatter and Forest plant nothing tall under it (`under`). Check: check_zipline.gd.

const LIB := preload("res://assets/models/clay_zipline.glb")
const TOWER := Transform3D(Basis(Vector3(-0.703603, 0, -0.710593), Vector3.UP, Vector3(0.710593, 0, -0.703603)), Vector3(-188.39600, 49.78093, 336.95663))   ## the lookout tower's foot (build_road.py PropAt_tower_0); the check says if it moves
const JETTY := Vector3(3.45, 14.47, 4.05)   ## tower-local: the jetty's frame, just out from under the eaves at the deck's corner
const LAND := Vector3(-7.6, 0.17, 15.0)     ## the landing's frame left of the gate, up on the deep snow
const HIGH := 2.42          ## build_clay_zipline.py: the cable over the jetty's boards, over the landing's ground, and the seat and the bar under it
const LOW := 2.30
const SEAT := -1.64
const BAR := Vector3(0, -1.20, -0.34)
const WHEEL := 0.062
const PIN := Vector3(0, 0.075, 0)   ## the seat swings from a pin this far under the cable
const SAG := 4.0            ## m the tight cable hangs in the middle
const SLACK := 150.0        ## and how much more the loose one
const START := 0.78         ## m along: where the seat waits
const SHORT := 0.62         ## m before the landing's frame it stops
const EYE := 0.66           ## over the seat
const PULL := 8.6           ## m/s2 down a slope of 1, rolling
const DRAG := 0.0062        ## per m: about 15 m/s halfway down
const TUCK := 0.62          ## of it, leaning in
const BRAKE := 3.4          ## m/s2 by hand, down to SLOW
const SLOW := 3.0
const STOPS := 2.4          ## m/s2 into the landing
const CLAMPS := 3
const READY := 4
const TURNS := 7.0          ## s at the winch
const LANE := 3.0           ## m either side of it nothing tall grows
const TALL := 11.0          ## m: as tall as a pine gets
const BOX := Vector3(-0.30, 0.10, 0.62)     ## jetty space: the crate the loose clamps lie in
const ARM_K := 0.92
const LEAN := 0.40          ## m from your shoulder to the middle of the handle's round, leaned in: it is in reach all the way

static var riding := false
static var _at: PackedVector3Array = []     ## the cable's two ends

var jetty: Node3D
var land: Node3D
var trolley: Node3D
var s := START              ## m along
var v := 0.0
var turn := 0.0             ## the winch: 0 slack .. 1 tight
var auto := Vector2.INF     ## the check's and the pictures' keys (x: -1 leans in, 1 brakes)
var arrived := false
var _sat := 0.0
var _swing: Node3D
var _wheels: Array = []
var _clamps: Array = []     ## [node, its place on the cable]
var _crank: Node3D
var _cable: MeshInstance3D
var _ground: PackedFloat32Array = []
var _drawn := -1.0
var _tilt := Vector2.ZERO   ## the seat's swing: fore and aft, sideways; and how fast
var _tilt_v := Vector2.ZERO
var _keeper: Node3D
var _sitter: KeeperBody
var _arms: Array = []
var _winder: Node3D         ## your arm on the crank
var _view := CloseView.new()   ## your eyes, leaned in to the winch: an arm is never drawn longer than a real one (FpArm.LONG)
var _lamp: OmniLight3D
var _glow: StandardMaterial3D
var _snow: CPUParticles3D
var _down := false
var _click := 0.0


# ---------------------------------------------------------------- where it runs

static func ends() -> PackedVector3Array:
	if _at.is_empty():
		_at = [TOWER * JETTY + Vector3.UP * HIGH, LAND + Vector3.UP * LOW]
	return _at


static func length() -> float:
	var e := ends()
	return Vector2(e[1].x - e[0].x, e[1].z - e[0].z).length()


## The cable `l` metres along, hanging `sag` m in the middle.
static func at(l: float, sag := SAG) -> Vector3:
	var e := ends()
	var t := l / length()
	return e[0].lerp(e[1], t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)


## Which way it runs, level.
static func way() -> Vector3:
	var d := ends()[1] - ends()[0]
	return Vector3(d.x, 0, d.z).normalized()


## Would a tree whose foot is at `p` reach up into the ride? (road_scatter.gd, forest.gd)
static func under(p: Vector3, tall := TALL) -> bool:
	var to := p - ends()[0]
	var l := to.dot(way())
	if l < -2.0 or l > length() + 3.0 or absf(way().cross(to).y) > LANE:
		return false
	return at(l).y - 2.6 < p.y + tall


static func state() -> int:
	return int(GameState.g.get("zip", 0))


func _ready() -> void:
	add_child(_view)
	_view.moved.connect(func(_dt): _hold_crank())
	name = "Zipline"
	add_to_group("zipline")
	process_physics_priority = 10   # after the player has set the camera
	riding = false
	var lib := LIB.instantiate()
	var b := Basis.looking_at(way())
	jetty = _stand(lib, "Zip_jetty", Transform3D(b, TOWER * JETTY))
	land = _stand(lib, "Zip_land", Transform3D(b, LAND))
	trolley = _stand(lib, "Zip_seat", Transform3D(b, at(START)))
	lib.free()
	_swing = trolley.find_child("Hang", true, false)
	for i in 2:
		_wheels.append(trolley.find_child("Axle%d" % i, true, false))
	for i in CLAMPS:
		var c: Node3D = jetty.find_child("ClampAt%d" % i, true, false)
		_clamps.append([c, c.position])
	_crank = land.find_child("CrankPivot", true, false)
	_lantern()
	_solid(jetty, [[Vector3(0, -0.06, 0), Vector3(1.06, 0.12, 3.5)], [Vector3(-0.5, 0.6, 0.15), Vector3(0.08, 1.2, 3.1)], [Vector3(0.5, 0.6, -0.37), Vector3(0.08, 1.2, 2.06)],
		[Vector3(0, 0.6, -1.72), Vector3(1.0, 1.2, 0.06)], [Vector3(-0.5, 1.2, 0), Vector3(0.14, 2.4, 0.14)], [Vector3(0.5, 1.2, 0), Vector3(0.14, 2.4, 0.14)]])
	_solid(land, [[Vector3(0, 0.02, 0.71), Vector3(1.62, 0.32, 2.67)], [Vector3(0, -0.08, 0.71), Vector3(2.3, 0.2, 3.3)], [Vector3(-0.62, 1.2, 0), Vector3(0.17, 2.4, 0.17)], [Vector3(0.74, 0.65, 0), Vector3(0.42, 1.3, 0.24)]])
	_use_at(jetty, Vector3(-0.44, 1.25, 0.22), 1.7, _clamp_says, _clamp)
	var w := _use_at(land, Vector3(1.0, 1.0, 0.0), 2.0, _winch_says, func(_p): pass)
	w.pick_radius = 0.6
	w.hold = true
	var u := _use_at(_swing, PIN + Vector3(0, SEAT + 0.20, 0), 1.9, _seat_says, _seat_used)
	u.pick_radius = 0.6
	_snow = SledRun.snow_spray()
	_snow.position = Vector3(0, -0.1, 0.1)
	trolley.add_child(_snow)
	_cable = MeshInstance3D.new()
	_cable.name = "NoColZipCable"
	_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.13, 0.14)
	m.roughness = 0.6
	m.metallic = 0.4
	_cable.material_override = m
	add_child(_cable)
	refresh()


func _stand(lib: Node, n: String, xf: Transform3D) -> Node3D:
	var m := lib.get_node(n) as Node3D
	lib.remove_child(m)
	m.owner = null
	m.transform = xf
	add_child(m)
	return m


func _solid(under_: Node3D, boxes: Array) -> void:
	var body := StaticBody3D.new()
	for b in boxes:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = b[1]
		c.position = b[0]
		body.add_child(c)
	under_.add_child(body)


func _use_at(on: Node3D, p: Vector3, r: float, says: Callable, does: Callable) -> Usable:
	var u := Usable.new()
	u.position = p
	u.radius = r
	u.label = says
	u.used.connect(does)
	on.add_child(u)
	return u


func _lantern() -> void:
	var g: MeshInstance3D = land.find_child("LanternGlow", true, false)
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(1.0, 0.80, 0.48)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.62, 0.28)
	g.material_override = _glow
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.42)
	_lamp.light_energy = 2.4
	_lamp.omni_range = 9.0
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 45.0
	_lamp.distance_fade_length = 15.0
	g.add_child(_lamp)


## As the save has it.
func refresh() -> void:
	turn = 1.0 if state() == READY else 0.0
	for i in CLAMPS:
		_clamps[i][0].position = _clamps[i][1] if i < state() else _loose(i)
		_clamps[i][0].rotation = Vector3.ZERO if i < state() else Vector3(-1.45, 0.5 * (i - 1), 0)
	_home()
	_drawn = -1.0


func _loose(i: int) -> Vector3:
	return BOX + Vector3(0.10 * (i - 1), 0.0, 0.03 * (i % 2))


# ---------------------------------------------------------------- the cable

## The ground under it, one ray a point: only the loose cable lies on it.
func _feel_ground() -> void:
	var space := get_world_3d().direct_space_state
	for i in N + 1:
		var p := to_global(at(i * length() / N))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 80.0))
		_ground.append(to_local(hit.position).y if hit else -100.0)


const N := 180
func _string() -> void:
	var loose := SLACK * pow(1.0 - turn, 2.0)
	if loose > 0.0 and _ground.is_empty():
		_feel_ground()
	var side := way().cross(Vector3.UP)
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in N + 1:
		var l := i * length() / N
		var p := at(l)
		if l > 2.2:   # past the seat, which stays where it hangs
			var t := (l - 2.2) / (length() - 2.2)
			p.y -= loose * 4.0 * t * (1.0 - t)
		if loose > 0.0 and i > 0 and i < N:
			p.y = maxf(p.y, _ground[i] - 0.05)   # the snow has it
		for k in 5:
			var out := side * cos(k * TAU / 5.0) + Vector3.UP * sin(k * TAU / 5.0)
			pts.append(p + out * 0.016)
			nor.append(out)
			if i < N:
				var a := i * 5 + k
				var b := i * 5 + (k + 1) % 5
				idx.append_array([a, a + 5, b + 5, a, b + 5, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cable.mesh = m
	_drawn = turn


# ---------------------------------------------------------------- mending it

func _clamp_says() -> String:
	return "E: tighten a clamp  (%d of %d)" % [state() + 1, CLAMPS] if state() < CLAMPS else ""


func _clamp(p: Node3D) -> void:
	if state() >= CLAMPS:
		return
	var i := state()
	GameState.g["zip"] = i + 1
	var c: Node3D = _clamps[i][0]
	PatHand.pat(p, HandMove.world(func(): return Transform3D(Basis(), c.global_position)))
	var tw := create_tween().set_parallel()
	tw.tween_property(c, "position", _clamps[i][1], 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "rotation", Vector3.ZERO, 0.35)
	Sfx.later(0.25, "zip_clamp")
	if state() == CLAMPS:
		get_tree().call_group("hud", "note", "This end holds now. The winch by the cabin will pull the cable tight.")
	GameState.save_game()


func _winch_says() -> String:
	if state() < CLAMPS:
		return "The far end is loose, up at the lookout tower"
	return "Hold E: turn the winch" if state() < READY else ""


func _wind(dt: float, p: Node3D) -> void:
	var on: bool = state() == CLAMPS and p != null and not p.seated and not GameState.ui_open and Usable.held() and (_winder != null or p.get("_target") != null and p._target.get_parent() == land)   # once begun, as long as you hold on: leaned in, your eyes are off it
	if on != (_winder != null) and p != null and p.hands:
		if on:
			p.hands.set_shown(false)
			_winder = _arm(p, 1, self)
			_winder.visible = false
			var c: Vector3 = _crank.global_transform * Vector3(0.28, 0, 0)   # what its handle goes round
			var far: Vector3 = c - p.cam.global_transform * Hands.SHOULDER
			var eye: Vector3 = p.cam.global_position + far.normalized() * maxf(0.0, far.length() - LEAN)
			_view.aim(eye, c, p.cam.fov)
			_view.begin(p)
		else:
			_view.on = false
			_winder.queue_free()
			_winder = null
	if not on or _view.seen < 0.95:
		return
	turn = minf(1.0, turn + dt / TURNS)
	_crank.rotation.x -= dt * 4.2
	Sfx.bed("winch", _crank.global_position, 0.8, 4.0)
	if turn >= 1.0:
		GameState.g["zip"] = READY
		Sfx.play("zip_taut", land.global_position + Vector3.UP * LOW, 1.0, 1.0, "SFX", 12.0)
		_shake_snow()
		get_tree().call_group("hud", "note", "The zipline runs again! Ride it home from the top of the lookout tower.")
		GameState.save_game()


## Your mitten on the crank's handle, once your eyes are there.
func _hold_crank() -> void:
	if not _view.on and _view.k == 0.0 and not riding:   # your own eyes again, and your own hands
		var p := get_tree().get_first_node_in_group("player")
		if p and p.hands:
			p.hands.set_shown(true)
	if not is_instance_valid(_winder) or _winder.is_queued_for_deletion():
		return
	_winder.visible = _view.seen >= 0.95
	var hand: Vector3 = _crank.global_transform * Vector3(0.28, 0.235, 0)
	var axis := _crank.global_basis.x.normalized()
	var eye := _view.global_transform
	var sh: Vector3 = eye * (Hands.SHOULDER + Vector3(0.16, 0.0, 0.0))
	var b := Hands._grip_frame(axis, sh - hand, 0.3) * Basis.from_scale(Vector3.ONE * ARM_K)   # the handle points at you: the fist closes round it from the right, the wrist bent
	_winder.global_transform = Transform3D(b, hand - b * (_winder.get_meta("cup") as Vector3))
	var w := _winder.global_transform * Vector3(0, 0, FpArm.WRIST)
	sh = FpArm.lean(w, sh, ARM_K)
	(_winder.get_node(^"Joints") as FpArm).reach((w + sh) * 0.5 + Vector3.DOWN * 0.06, sh)


## What lay on the cable comes down as it snaps tight.
func _shake_snow() -> void:
	for i in 8:
		var q := SledRun.snow_puff(_snow)
		q.position = to_local(at(length() - 1.0 - i * 2.2)) + Vector3.DOWN * 0.1
		q.direction = Vector3.DOWN
		add_child(q)
		q.restart()
		q.finished.connect(q.queue_free)


func _arm(p: Node3D, i: int, on: Node3D) -> Node3D:
	var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": 0.0175}, i == 0)
	on.add_child(a)
	if on == self:
		a.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	FpArm.make(a)
	return a


# ---------------------------------------------------------------- the ride

func _seat_says() -> String:
	if state() < READY:
		return "" if state() < CLAMPS else "The cable hangs loose. Turn the winch by the cabin"
	if riding:
		return "E: hop off" if arrived else "S: slow down" if _sat < 8.0 else ""
	return "E: ride home" if not arrived else ""


func _seat_used(p: Node3D) -> void:
	if state() == READY and not riding and not arrived and not p.seated:
		sit(p)


func sit(p: Node3D) -> void:
	riding = true
	_keeper = p
	_sat = 0.0
	v = 0.0
	_place()
	p.sit(_swing.global_transform * (PIN + Vector3(0, SEAT, 0)), jetty.global_rotation.y, EYE)
	p.cam.rotation.x = -0.12
	_sitter = KeeperBody.new(p)
	_swing.add_child(_sitter)
	_sitter.transform = Transform3D(Basis(), PIN + Vector3(0, SEAT + 0.02 - 0.64, 0.04))
	LookoutBench.pose_seated(_sitter, 0.43, -0.30)
	p.hands.set_shown(false)
	for i in 2:
		_arms.append(_arm(p, i, _swing))
	_grip()
	_truck_home()
	Sfx.play("creak_small", trolley.global_position, 0.7)
	if not GameState.g.get("zipTold", false):
		GameState.g["zipTold"] = true
		get_tree().call_group("hud", "note", "The ski patrol drives your truck home when you take the zipline.")


## Somebody drives the truck down: it is in its bay by the time you land.
func _truck_home() -> void:
	var car := get_tree().get_first_node_in_group("player_car")
	var inn := get_parent().get_parent().get_parent() if get_parent().get_parent() is World else null
	if car == null or inn == null or not "BAY" in inn.get_script().get_script_constant_map():
		return
	if not car.driving and car.global_position.distance_to(jetty.global_position) < 160.0:
		car._put(Transform3D(Basis(Vector3.UP, PI), inn.BAY))


func get_off() -> void:
	var p := _keeper
	_off()
	if p and p.seated:
		p.stand(land.global_transform * Vector3(0, 0.24, 1.55) if arrived else jetty.global_transform * Vector3(0, 0.06, 0.5))
	Sfx.play("creak_small", trolley.global_position, 0.6)


func _off() -> void:
	riding = false
	_snow.emitting = false
	if is_instance_valid(_keeper) and _keeper.hands:
		_keeper.hands.set_shown(true)
	_keeper = null
	if _sitter:
		_sitter.queue_free()
		_sitter = null
	for a in _arms:
		a.queue_free()
	_arms.clear()


func _exit_tree() -> void:
	riding = false


func _home() -> void:
	s = START
	v = 0.0
	arrived = false
	_tilt = Vector2.ZERO
	_tilt_v = Vector2.ZERO
	_place()
	trolley.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	_wind(dt, p)
	if _drawn != turn and p != null and (turn == 1.0 or absf(turn - _drawn) > 0.008):
		_string()
	trolley.visible = true
	var lit := NightSky.sun_direction(NightClock.sky_hour()).y < Driveway.LAMP_ON_BELOW
	_lamp.visible = lit
	_glow.emission_energy_multiplier = 2.2 if lit else 0.0
	if riding and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if not riding:
		if arrived and p and p.global_position.distance_to(trolley.global_position) > 30.0:
			_home()   # it is hauled back up for next time
		return
	_sat += dt
	var down := Usable.held()
	var tapped := down and not _down and _sat > 0.3
	_down = down
	var keys := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back") if auto == Vector2.INF else auto
	if arrived:
		if not GameState.ui_open and (tapped or keys.length() > 0.3 and _sat > 0.5):
			get_off()
			return
	elif _sat > 0.9:
		_roll(dt, keys.y)
	_sway(dt)
	_place()
	_keeper.global_position = _swing.global_transform * (PIN + Vector3(0, SEAT, 0))
	for arm in _arms:
		arm.visible = not _keeper.blending()   # while your eyes glide into the seat they pass the sleeves' ends
	if not _keeper.blending():
		var bob := GameState.sway()
		_keeper.cam.fov += smoothstep(6.0, 18.0, v) * 10.0 * bob
		_keeper.cam.rotation.z = -_tilt.y * 0.6 * bob
	_snow.emitting = v > 5.0
	Sfx.bed("zip", trolley.global_position, clampf(v / 14.0, 0.0, 1.0), 5.0)
	Sfx.hold("bed_zip", clampf(v / 14.0, 0.0, 1.0), 0.62 + v * 0.026)


func _roll(dt: float, key: float) -> void:
	var was := v
	var slope := (at(s).y - at(s + 0.5).y) / 0.5
	v += (PULL * slope - DRAG * (TUCK if key < -0.2 else 1.0) * v * v) * dt
	if key > 0.2 and v > SLOW:
		v = maxf(SLOW, v - BRAKE * dt)
	var left := length() - SHORT - s
	v = clampf(v, 0.5, sqrt(2.0 * STOPS * maxf(left, 0.0)) + 0.25)
	s += v * dt
	_tilt_v.x += (v - was) * 0.55   # the seat lags behind, and runs on when it brakes
	_click += v * dt
	if left < 0.02:
		arrived = true
		_sat = 0.0
		v = 0.0
		s = length() - SHORT
		_tilt_v.x -= 0.5
		Sfx.play("zip_stop", trolley.global_position, 0.9)
		GameState.g["zipRuns"] = int(GameState.g.get("zipRuns", 0)) + 1
		GameState.save_game()


func _sway(dt: float) -> void:
	var gust := Vector2(0, sin(_sat * 0.9) * 0.5 + sin(_sat * 2.3) * 0.3) * minf(v, 12.0) * 0.022
	_tilt_v += (gust - _tilt * 6.0 - _tilt_v * 1.5) * dt
	_tilt += _tilt_v * dt


func _place() -> void:
	var p := at(s)
	var d := (at(s + 0.3) - at(s - 0.3)).normalized()
	trolley.transform = Transform3D(Basis.looking_at(d), p)
	_swing.global_basis = global_basis * Basis.looking_at(way()) * Basis(Vector3.RIGHT, -_tilt.x) * Basis(Vector3.BACK, _tilt.y)
	for w in _wheels:
		w.rotation.x = -fmod(s / WHEEL, TAU)


## Both mittens on the bar. They ride under the seat, so they move with it between two physics steps.
func _grip() -> void:
	var g := _swing.global_transform
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		FpArm.hold(_arms[i], g * (PIN + BAR + Vector3(0.118 * side, 0, 0)), g.basis.x * -side, g * (PIN + Vector3(0, SEAT + EYE, 0) + Vector3(0.23 * side, -0.34, 0.10)), ARM_K)

