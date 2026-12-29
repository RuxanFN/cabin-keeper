class_name SkiRun
extends Node3D
## Skiing down the old ski hill, from the gate by the lift's top to the lodge (docs/superpowers/plans/2026-12-29-ski-hill-2-skiing.md). E at the gate
## puts the skis on, W pushes off and tucks, A and D turn, S brakes. Not on rails like the sled: you have a place, a way the skis point and a way
## you slide, which follows them, so a hard turn skids, sprays and costs speed. The slope under you gives the speed. Nothing throws you: soft snow
## by the fences slows, the fences turn you along them. Its middle is SkiLine.run; `s` is metres along it, `x` metres right of it.
## ski_hill.gd builds and owns it. World space. Models: clay_ski_slope.glb (build_skihill.py `slope`). HUD: hud_ski.gd.

const GATES := [[16.0, -1.6], [30.0, 2.0], [41.0, -2.0], [61.0, 1.5], [82.0, 1.6], [91.0, -1.6], [112.0, 1.5], [134.0, -1.8]]   ## [m along, m right of the middle]
const JUMPS := [[50.0, 0.0], [121.0, 0.0], [146.0, 0.0]]
const WIDE := 1.9            ## m from a gate's middle to each flag
const KW := 1.75             ## a jump: half its width, its length, its lip (build_skihill.py Kicker)
const KL := 3.2
const KH := 0.52
const LANE := 6.0            ## m either side of the middle the snow is packed
const SIDE := 7.0            ## m either side of it you can get
const START := 2.0           ## m along: the clock starts
const RUNOUT := 17.0         ## m of flat past the finish
const PAR := 22.0            ## s: the clock's star
const HAT := 5.0             ## s under it: the hat
const STAR := 3              ## coins
const EYE := 1.5
const TURN := 1.55           ## rad/s the skis come round
const GRIP := 4.5            ## how fast the slide follows the skis
const DRAG := 0.0115
const SPLITS := [0.25, 0.5, 0.75]
const TAKES := {"poster": "A framed ski poster hangs in your inn.", "skis": "Your own painted skis wait at the gate.", "hat": "A ski hat is in your wardrobe."}

static var _far := _measure()   ## m along at each point of SkiLine.run

var riding := false
var auto := INF              ## the check's and the pictures' steering (INF: the keys)
var tuck := false            ## and theirs
var at := Vector3.ZERO
var s := 0.0
var x := 0.0
var v := 0.0
var skis := 0.0              ## the way they point, as a body's rotation.y
var slide := 0.0             ## the way you go
var vy := 0.0
var air := 0.0
var time := -1.0
var done := false
var hops := 0
var passed := {}             ## gate -> s since
var stars := 0
var was_best := 0.0
var coins := 0               ## what the last run paid
var prizes: Array = []       ## and won
var hill: SkiHill
var _probe: TerrainProbe
var _jumps: Array[Transform3D] = []
var _flags: Array = []       ## each gate's two poles
var _lent: Array[Node3D] = []
var _own: Array[Node3D] = []
var _rack: Array[Node3D] = []   ## your own pair, stood in the snow by the gate
var _skier: Node3D           ## what moves: skis, poles, arms, body
var _skis: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _arms: Array = []
var _keeper: CharacterBody3D
var _sitter: KeeperBody
var _spray: CPUParticles3D
var _puff: CPUParticles3D
var _hud: HudSki
var _seg := 0
var _by := 0.0               ## the turn, eased
var _low := 0.0              ## how far down in a tuck, 0 to 1
var _dip := 0.0
var _push := 0.0             ## s left of a push with the poles
var _splits: Array = []
var _sat := 0.0
var _down := false
var _track: Array = [null, null]
var trail := PackedVector2Array()   ## the way you came, for the map
var _scrape := 0.0           ## s until a fence may sound again


# ---------------------------------------------------------------- where it runs

static func _measure() -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in SkiLine.run.size() - 1:
		out.append(out[-1] + SkiLine.run[i].distance_to(SkiLine.run[i + 1]))
	return out


static func length() -> float:
	return _far[-1]


## The way down `l` m along, eased over the points either side.
static func way(l: float) -> Vector2:
	return (_on(l + 1.2) - _on(l - 1.2)).normalized()


static func _on(l: float) -> Vector2:
	var run := SkiLine.run
	if l < 0.0:
		return run[0] + (run[0] - run[1]).normalized() * -l
	if l >= _far[-1]:
		return run[-1] + (run[-1] - run[-2]).normalized() * (l - _far[-1])
	var i := clampi(_far.bsearch(l, false) - 1, 0, run.size() - 2)
	return run[i].lerp(run[i + 1], (l - _far[i]) / (_far[i + 1] - _far[i]))


## `l` m along and `off` m right of the middle, on the map.
static func along(l: float, off := 0.0) -> Vector2:
	var d := way(l)
	return _on(l) + Vector2(-d.y, d.x) * off


## How far from the middle you can get there: the fences open out from the gate, and snowbanks close it in to the finish.
static func reach(l: float) -> float:
	var end := _far[-1] - RUNOUT
	return minf(lerpf(1.4, SIDE, smoothstep(0.0, 16.0, l)), lerpf(SIDE, 3.9, smoothstep(end - 24.0, end - 3.0, l)))


## The snow's top there, with the jumps on it.
func top(p: Vector2) -> float:
	var y := _probe.height(p.x, p.y)
	if is_nan(y):   # a ray straight down a seam between two triangles can slip through
		y = _probe.height(p.x + 0.013, p.y + 0.017)
	for j in _jumps:
		var q := j.affine_inverse() * Vector3(p.x, j.origin.y, p.y)
		if absf(q.x) < KW + 0.7 and absf(q.z) < KL / 2.0 + 0.4:
			y += KH * pow(clampf((q.z + KL / 2.0) / KL, 0.0, 1.0), 1.6) * (1.0 - smoothstep(KW, KW + 0.62, absf(q.x))) * (1.0 - smoothstep(KL / 2.0, KL / 2.0 + 0.34, q.z))
	return y


## Lying on the slope at `l`, `off`, facing `z` along it: tilted sideways as the snow is `half` m either side.
func _laid(l: float, off: float, z: Vector3, half: float) -> Basis:
	var a := along(l, off - half)
	var b := along(l, off + half)
	var side := Vector3(b.x - a.x, _probe.height(b.x, b.y) - _probe.height(a.x, a.y), b.y - a.y).normalized()
	if side.dot(Vector3.UP.cross(z)) < 0.0:
		side = -side
	return Basis(side, z.cross(side), z).orthonormalized()


static func _face(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


static func _to(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


# ---------------------------------------------------------------- building it (off the tree)

func build(lib: Node, yard: Node, sc: RoadScatter, the_hill: SkiHill) -> void:
	name = "SkiRun"
	hill = the_hill
	_probe = sc.probe
	var put := func(key: String, xf: Transform3D, under: Node3D = self) -> Node3D:
		var n := lib.get_node(key).duplicate() as Node3D
		n.transform = xf
		under.add_child(n, true)
		return n
	for i in GATES.size():
		var pair := []
		for g in [-1.0, 1.0]:
			var p := along(GATES[i][0], GATES[i][1] + g * WIDE)
			var d: Vector2 = way(GATES[i][0]).orthogonal() * -g   # the cloth flies outward
			pair.append(put.call("GateRed" if i % 2 == 0 else "GateBlue", Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(p.x, _probe.height(p.x, p.y), p.y))))
		_flags.append(pair)
	for j in JUMPS:
		var a := along(j[0] - KL / 2.0, j[1])
		var b := along(j[0] + KL / 2.0, j[1])
		var from := Vector3(a.x, _probe.height(a.x, a.y), a.y)
		var to := Vector3(b.x, _probe.height(b.x, b.y), b.y)
		var z := (to - from).normalized()
		put.call("Kicker", Transform3D(_laid(j[0], j[1], z, KW), (from + to) / 2.0))   # its lip downhill
		var flat := Vector3(z.x, 0, z.z).normalized()
		_jumps.append(Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), (from + to) / 2.0))
	var end := length() - RUNOUT
	var e := along(end)
	put.call("FinishArch", Transform3D(Basis(Vector3.UP, _face(way(end))), Vector3(e.x, _probe.height(e.x, e.y), e.y)))
	for g in [-1.0, 1.0]:
		var p := along(end, 4.5 * g)
		hill.lift._post(Vector3(p.x, _probe.height(p.x, p.y), p.y), 0.09, 3.8)
	var st := SurfaceTool.new()   # snow ploughed up either side, in to the finish
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for g in [-1.0, 1.0]:
		var l := end - 17.0
		while l < end + 1.0:
			var p := along(l, g * (reach(l) + 1.25))
			var d := way(l)
			sc.mound(st, Vector3(p.x, _probe.height(p.x, p.y), p.y), Vector3(d.x, 0, d.y), 1.9, 0.75, 0.42 + 0.1 * sin(l * 2.1 + g))
			l += 2.1
	st.generate_normals()
	var banks := MeshInstance3D.new()
	banks.name = "NoColSkiBanks"
	banks.mesh = st.commit()
	banks.mesh.surface_set_material(0, sc._ground_mat)
	add_child(banks)
	var by := SkiLine.put(Vector2(151.5, -8.3))   # the pairs you may borrow, by the gate
	var rack := yard.get_node("SkiRack").duplicate() as Node3D
	var out := (by - SkiLine.put(Vector2(151.5, 0))).normalized()
	var on := func(p: Vector2) -> Vector3: return Vector3(p.x, _probe.height(p.x, p.y), p.y)
	var back: Vector3 = (on.call(by - out * 0.8) - on.call(by + out * 0.8)).normalized()
	var across: Vector3 = (on.call(by - out.orthogonal() * 1.5) - on.call(by + out.orthogonal() * 1.5)).normalized()
	if across.dot(Basis(Vector3.UP, _face(out)).x) < 0.0:
		across = -across
	rack.transform = Transform3D(Basis(across, back.cross(across), back).orthonormalized(), on.call(by) - Vector3(0, 0.07, 0))   # the hill is round there: its own snow would stick out
	add_child(rack)
	SkiHill.SOLID.build(rack)
	if rack is MeshInstance3D:
		SkiHill.SOLID._body(rack, SkiHill.SOLID._shape(rack.mesh, "tri"))
	for g in [-1.0, 1.0]:   # yours stand in the snow beside it, tips up
		var foot := rack.transform * Vector3(1.75 + g * 0.07, 0, 0.1)
		foot.y = _probe.height(foot.x, foot.z) + 0.52
		_rack.append(put.call("SkiOwn", Transform3D(rack.transform.basis * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, g * 0.03), foot)))
		foot = rack.transform * Vector3(1.75 + g * 0.2, 0, 0.22)
		foot.y = _probe.height(foot.x, foot.z) + 1.08
		_rack.append(put.call("PoleOwn", Transform3D(rack.transform.basis * Basis(Vector3.BACK, g * 0.05), foot)))
	_skier = Node3D.new()
	_skier.name = "Skier"
	_skier.visible = false
	add_child(_skier)
	for g in [-1.0, 1.0]:
		var ski := Node3D.new()
		var pole := Node3D.new()
		_skier.add_child(ski)
		_skier.add_child(pole)
		_skis.append(ski)
		_poles.append(pole)
		var flip := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		for n in [put.call("SkiLent", flip, ski), put.call("PoleLent", flip, pole)]:
			_lent.append(n)
		for n in [put.call("SkiOwn", flip, ski), put.call("PoleOwn", flip, pole)]:
			_own.append(n)
	_spray = SledRun.snow_spray()
	_skier.add_child(_spray)
	_puff = SledRun.snow_puff(_spray)
	_skier.add_child(_puff)


func open() -> void:
	process_physics_priority = 10   # after the player has set the camera, which leans here
	add_to_group("ski_run")
	_hud = HudSki.new(self)
	add_child(_hud)
	hill._use("ski", hill.gate.origin + Vector3.UP * 1.1, 2.4, _says, func() -> void: begin(get_tree().get_first_node_in_group("player")))


## Everything as the save has it, the skis off.
func reset() -> void:
	get_off()
	var own: bool = "skis" in SkiHill.book().get("won", [])
	for n in _lent:
		n.visible = not own
	for n in _own:
		n.visible = own
	for n in _rack:
		n.visible = own and not riding


# ---------------------------------------------------------------- on and off

func _says() -> String:
	if riding or not SkiHill.book().runs:
		return ""
	return "The run is closed in a blizzard" if _stormy() else "E: ski down"


func _stormy() -> bool:
	return String(GameState.n.get("event", "")) == "blizzard"


func begin(p: CharacterBody3D) -> void:
	if riding or p == null or p.seated or not SkiHill.book().runs or _stormy():
		return
	reset()
	riding = true
	_keeper = p
	for n in _rack:
		n.visible = false
	_home()
	_skier.visible = true
	p.sit(at, skis, EYE)
	p.cam.rotation.x = -0.12
	p.hands.set_shown(false)
	_sitter = KeeperBody.new(p)
	_skier.add_child(_sitter)
	for i in 2:
		var g := -1.0 if i == 0 else 1.0
		var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3(g * 0.31, 1.09, -0.62), "dir": Vector3(g * 0.12, 0.02, 1.0), "along": Vector3(0, 1, -0.25), "scale": 0.9}, i == 0)
		if a:
			_skier.add_child(a)
			_arms.append(a)
	_pose(0.0)
	Sfx.play("ski_clip", at)
	_hud.open()


## At the gate, standing still.
func _home() -> void:
	s = 0.6
	x = 0.0
	v = 0.0
	vy = 0.0
	air = 0.0
	time = -1.0
	done = false
	hops = 0
	stars = 0
	coins = 0
	prizes = []
	passed.clear()
	_splits.clear()
	trail.clear()
	_seg = 0
	_by = 0.0
	_low = 0.0
	_dip = 0.0
	_push = 0.0
	_sat = 0.0
	_track = [null, null]
	_down = true   # the E that brought you here
	var p := along(s)
	at = Vector3(p.x, top(p), p.y)
	skis = _face(way(s))
	slide = skis


func again() -> void:
	if not riding:
		return
	_home()
	_keeper.sit(at, skis, EYE)
	_keeper.set("_blend", {})   # a cut, not a flight up the hill
	_keeper.reset_physics_interpolation()
	_keeper.cam.rotation.x = -0.12
	_pose(0.0)
	_hud.open()


func get_off() -> void:
	if not riding:
		return
	var p := _keeper
	_off()
	if is_instance_valid(p) and p.seated:
		p.stand(at + Vector3.UP * 0.12)
	Sfx.play("ski_clip", at, 0.7)


func _off() -> void:
	riding = false
	Sfx.hold("sled", 0.0)
	Sfx.hold("carve", 0.0)
	_spray.emitting = false
	_skier.visible = false
	_hud.close()
	if is_instance_valid(_keeper):
		_keeper.cam.rotation.z = 0.0
		_keeper.hands.set_shown(true)
	_keeper = null
	if is_instance_valid(_sitter):
		_sitter.queue_free()
	_sitter = null
	for a in _arms:
		a.queue_free()
	_arms.clear()
	for n in _rack:
		n.visible = "skis" in SkiHill.book().get("won", [])


func _exit_tree() -> void:
	if riding:
		Sfx.hold("sled", 0.0)
		Sfx.hold("carve", 0.0)


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	_wave(dt)
	if riding and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if not riding:
		return
	_sat += dt
	var held := Usable.held()
	var tapped := held and not _down
	_down = held
	if _sat > 0.3 and v < 0.6 and not GameState.ui_open and tapped:
		if done and hill.running():
			_hud.blink(again)
		else:
			get_off()
		return
	var want := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back")
	if auto != INF:
		want = Vector2(auto, -1.0 if v < 1.0 or tuck else 0.0)
	if done and v < 0.05 and want.length() > 0.3 and auto == INF:
		get_off()   # walking takes them off
		return
	_ride(dt, want)
	_pose(dt)
	_keeper.global_position = at
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-dt * 9.0))
	if not _keeper.blending():
		var bob := float(GameState.settings.get("bob", 1.0))
		_keeper.cam.fov += smoothstep(4.0, 13.0, v) * 10.0 * bob
		_keeper.cam.position.y -= _dip * bob + _low * 0.30
		_keeper.cam.rotation.z = _by * 0.075 * smoothstep(1.0, 7.0, v) * bob


func _ride(dt: float, want: Vector2) -> void:
	var fell := _face(way(s + 2.0))   # the run's own way, just ahead
	var brake := maxf(want.y, 0.0)
	_low = move_toward(_low, clampf(-want.y, 0.0, 1.0) * smoothstep(2.5, 5.0, v), dt * 3.0)
	_push = maxf(_push - dt, 0.0)
	if want.y < -0.2 and v < 2.4 and not done and _push <= 0.0:
		_push = 0.7
		Sfx.play("sled_push", at, 0.6)
	if _push > 0.35:
		v += 4.6 * dt
	_by = lerpf(_by, -want.x * TURN * (1.0 - 0.35 * _low), 1.0 - exp(-dt * 7.0))
	if air <= 0.0:
		skis += _by * dt
		if absf(want.x) < 0.1:   # left alone they come round to the fall line
			skis += wrapf(fell - skis, -PI, PI) * (1.0 - exp(-dt * 0.9))
	else:
		skis += _by * 0.4 * dt
	skis = fell + clampf(wrapf(skis - fell, -PI, PI), -1.3, 1.3)
	var was := slide
	var skid := wrapf(skis - slide, -PI, PI)
	if air <= 0.0:
		slide += skid * (1.0 - exp(-dt * GRIP))
	var f := _to(slide)
	var p := Vector2(at.x, at.z)
	var soft := smoothstep(LANE - 0.4, LANE + 0.8, absf(x)) * float(s < length() - RUNOUT - 24.0)
	if air <= 0.0:
		var fall := (top(p - f * 0.7) - top(p + f * 0.7)) / 1.4
		var slow := DRAG * (1.0 - 0.6 * _low) * v * v + 0.3 * (1.0 - 0.7 * _low) + pow(sin(skid), 2.0) * 1.6 * v + soft * 0.35 * v + brake * 6.0
		v = maxf(v + 9.8 * fall / sqrt(1.0 + fall * fall) * dt - (slow * dt if v > 0.0 else 0.0), 0.0)
		if done:   # heels out
			v = maxf(v - 5.0 * dt, 0.0)
		elif time >= 0.0 and brake < 0.3:
			v = maxf(v, minf(v + 4.0 * dt, 3.0))   # never stuck on the way: the poles push
	elif done:
		v = maxf(v - 1.0 * dt, 0.0)
	v = minf(v, 15.0)
	if s < START and v < 0.05 and want.y > -0.2 and _push <= 0.0:
		v = 0.0   # waiting at the gate
	p += f * v * dt
	if trail.is_empty() or trail[-1].distance_squared_to(p) > 1.0:
		trail.append(p)
	_find(p)
	var wide := reach(s)
	if absf(x) > wide:   # the fence turns you along it
		if _scrape <= 0.0 and v > 3.0:
			Sfx.play("snow_thump", at, 0.4)
			_burst(0.6)
		_scrape = 0.8
		x = clampf(x, -wide, wide)
		p = _on(s) + (p - _on(s)).normalized() * wide
		var ahead := _face(way(s))
		slide = lerp_angle(slide, ahead, 1.0 - exp(-dt * 14.0))
		skis = lerp_angle(skis, ahead, 1.0 - exp(-dt * 7.0))
		v *= exp(-dt * 0.5)
	_scrape -= dt
	if s >= length() - 1.0:
		v = 0.0
	at.x = p.x
	at.z = p.y
	_keeper.rotation.y += wrapf(slide - was, -PI, PI)
	_rise(dt, p, f)
	_marks(p)
	var gliding := air <= 0.0 and v > 0.3
	if gliding:
		Sfx.hold("sled", clampf(v / 12.0, 0.0, 1.0) * 0.5, 0.85 + v * 0.03)
		Sfx.hold("carve", clampf((absf(_by) * v / 11.0 + absf(sin(skid)) * v / 5.0 + brake * v / 6.0) * 0.6, 0.0, 0.9), 0.85 + v * 0.025)
	else:
		Sfx.hold("sled", 0.0)
		Sfx.hold("carve", 0.0)
	_spray.emitting = gliding and v > 2.5 and (absf(skid) > 0.09 or brake > 0.3 or done or soft > 0.4)


## Where that is along the run and off its middle: the nearest of the points about the last one.
func _find(p: Vector2) -> void:
	var run := SkiLine.run
	var best := INF
	for i in range(maxi(_seg - 5, 0), mini(_seg + 6, run.size() - 1)):
		var q := Geometry2D.get_closest_point_to_segment(p, run[i], run[i + 1])
		if q.distance_squared_to(p) < best:
			best = q.distance_squared_to(p)
			_seg = i
			s = _far[i] + run[i].distance_to(q)
	var d := way(s)
	x = p.distance_to(_on(s)) * signf((p - _on(s)).dot(Vector2(-d.y, d.x)))


## Up and down: off a jump's lip the snow falls away faster than you do, and you fly. Then what lies on the way.
func _rise(dt: float, p: Vector2, f: Vector2) -> void:
	var y := top(p)
	vy -= 9.8 * dt
	at.y += vy * dt
	if at.y <= y:
		if air > 0.16:
			hops += 1
			_dip = clampf(air * 0.26, 0.05, 0.2)
			_burst(1.0)
			_hud.landed(air)
			Sfx.play("ski_land", at, clampf(0.35 + air, 0.35, 0.9))
		air = 0.0
		at.y = y
		vy = (y - top(p - f * 0.3)) / 0.3 * v
	else:
		if air <= 0.16 and air + dt > 0.16:
			Sfx.play("sled_air", at)
		air += dt
	for i in GATES.size():
		if not i in passed and absf(s - GATES[i][0]) < 0.5 and absf(x - GATES[i][1]) < WIDE:
			passed[i] = 0.0
			v += 0.3
			Sfx.play("ski_gate", at, 0.8, pow(2.0, passed.size() / 12.0))
			_hud.rang()
	if time < 0.0 and s >= START:
		time = 0.0
	elif time >= 0.0 and not done:
		time += dt
		var end := length() - RUNOUT
		if _splits.size() < SPLITS.size() and s >= lerpf(START, end, SPLITS[_splits.size()]):
			var old: Array = SkiHill.book().get("splits", [])
			if old.size() == SPLITS.size():
				_hud.split(time - float(old[_splits.size()]))
			_splits.append(snappedf(time, 0.01))
		if s >= end:
			_finish()


func _burst(k: float) -> void:
	_puff.amount = int(50 * k)
	_puff.initial_velocity_max = 2.4 + k
	_puff.restart()


## Two tracks in the snow.
func _marks(p: Vector2) -> void:
	var trails := SnowTrails.inst
	if trails == null:
		return
	var r := Vector2(cos(skis), -sin(skis)) * 0.16
	for i in 2:
		var q := p + r * (-1.0 if i == 0 else 1.0)
		if air > 0.0 or v < 0.2 or not trails.is_snow(Vector3(q.x, at.y, q.y)):
			_track[i] = null
		elif _track[i] == null:
			_track[i] = q
		elif q.distance_to(_track[i]) > 0.12:
			trails.press_ski(_track[i], q)
			_track[i] = q


## The gates' flags stir in the wind, and swing as you brush through.
func _wave(dt: float) -> void:
	for i in passed:
		passed[i] += dt
		for g in 2:
			var n: Node3D = _flags[i][g]
			n.rotation.z = sin(passed[i] * 11.0) * 0.16 * exp(-passed[i] * 1.7) * (1.0 if g == 0 else -1.0)


## Skis flat on the snow and turned the way they point; knees, hands and poles with what you do.
func _pose(dt: float) -> void:
	var p := Vector2(at.x, at.z)
	var f := _to(skis)
	var r := Vector2(-f.y, f.x)
	var nose := (top(p + f * 0.6) - top(p - f * 0.6)) / 1.2 if air <= 0.0 else clampf(vy / maxf(v, 1.0), -0.4, 0.4) * 0.7
	var tilt := (top(p + r * 0.3) - top(p - r * 0.3)) / 0.6 if air <= 0.0 else 0.0
	var to := Basis(Vector3.UP, skis) * Basis(Vector3.RIGHT, atan(nose)) * Basis(Vector3.BACK, atan(tilt))
	_skier.basis = to if dt == 0.0 else Basis(_skier.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), 1.0 - exp(-dt * 16.0)))
	_skier.position = at
	var lean := _by * smoothstep(1.0, 7.0, v)
	var push := sin(clampf(_push / 0.7, 0.0, 1.0) * PI)
	var look := smoothstep(0.35, 1.1, -_keeper.cam.rotation.x) if _keeper else 0.0   # looking down, your hands come in to your sides: the sleeves' ends stay out of view
	for i in 2:
		var g := -1.0 if i == 0 else 1.0
		var in_turn := maxf(-g * lean, 0.0)   # the inside hand goes forward
		_skis[i].transform = Transform3D(Basis(Vector3.BACK, lean * 0.22), Vector3(g * 0.16, 0.0, -0.05 * in_turn))
		var hand := Vector3(g * (0.31 - 0.10 * _low), 1.09 - 0.30 * _low - 0.16 * push - 0.04 * in_turn - _dip, -0.62 - 0.06 * in_turn + 0.22 * push + (0.62 + 1.1 * maxf(_skier.basis.z.y, 0.0)) * look)
		if i < _arms.size():
			_arms[i].position = _arms[i].position.lerp(hand, 1.0 if dt == 0.0 else 1.0 - exp(-dt * 12.0))
			hand = _arms[i].position
		var back := 0.42 + 0.75 * _low + 0.45 * push - 0.30 * in_turn   # the shafts trail behind you
		_poles[i].transform = Transform3D(Basis(Vector3.RIGHT, -back) * Basis(Vector3.BACK, g * 0.10), hand + Vector3(0, 0.05, 0))
	if _sitter:
		var bend := 0.10 + 0.20 * _low + _dip * 0.6 + 0.05 * push
		_sitter.position = Vector3(0, 0.045 - bend, KeeperBody.BACK)
		LookoutBench.pose_seated(_sitter, 0.64 - bend, -0.05)
		_sitter._slant(dt, bend - 0.045)
	_spray.position = Vector3(signf(-lean) * 0.2, 0.05, 0.35)


# ---------------------------------------------------------------- the check's and the pictures' skier

## The steering that takes you through the gates and over the jumps; `racing`: past them all, the quickest way down.
func steer(racing := false, look := 7.0) -> float:
	var aim := along(s + look)
	for q in [] if racing else GATES + JUMPS:
		var ahead: float = q[0] + 1.5 - s
		if ahead > 0.0 and ahead < 13.0 and (ahead < aim.distance_to(Vector2(at.x, at.z)) + 1.5 or ahead > 7.0):
			aim = along(q[0] + 1.0, q[1])
			break
	var to := _face(aim - Vector2(at.x, at.z))
	return clampf(wrapf(slide - to, -PI, PI) * 2.6, -1.0, 1.0)


# ---------------------------------------------------------------- what it gives

func _finish() -> void:
	done = true
	var b := SkiHill.book()
	was_best = float(b.get("best", 0.0))
	stars = 1 + int(time <= PAR) + int(passed.size() == GATES.size())
	b["down"] = int(b.get("down", 0)) + 1
	if was_best <= 0.0 or time < was_best:
		b["best"] = snappedf(time, 0.01)
		b["splits"] = _splits.duplicate()
	coins = pay(stars)
	prizes = win(stars, time)
	GameState.save_game()
	_burst(2.0)
	Sfx.play("sled_stop", at, 0.8)
	if coins > 0:   # hud_top.gd is hidden while you ski, and silent
		Sfx.earn(coins)
	if prizes:
		Sfx.play("upgrade_fit")
	_hud.finish()


## Coins for each star not yet earned today; what that came to.
static func pay(n: int) -> int:
	var b := SkiHill.book()
	var today := int(GameState.g.night)
	var had: Array = b.get("paid", [0, 0])
	var before := int(had[1]) if int(had[0]) == today else 0
	b["paid"] = [today, maxi(n, before)]
	var c := maxi(n - before, 0) * STAR
	GameState.g.coins = int(GameState.g.coins) + c
	return c


## The prizes this run wins, each only once.
static func win(n: int, t: float) -> Array:
	var b := SkiHill.book()
	if not b.has("won"):
		b["won"] = []
	var out := []
	for q in [["poster", true], ["skis", n == 3], ["hat", t <= PAR - HAT]]:
		if q[1] and not q[0] in b.won:
			b.won.append(q[0])
			out.append(q[0])
			if q[0] == "hat":
				var mine: Array = GameState.g.get("wardrobe", [])
				mine.append("hat:ski")
				GameState.g["wardrobe"] = mine
	(Engine.get_main_loop() as SceneTree).call_group("ski_poster", "show")
	return out
