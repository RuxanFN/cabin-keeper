class_name SkiLift
extends Node3D
## The ski hill's double chairlift (ski_hill.gd owns it and says when it runs): the towers, the two great wheels, the cable (ski_line.gd) and its
## chairs, each with its own swing (ski_chair.gd), and the keeper riding one. World space: this node stands on the zone's origin.

const SPEED := 2.5                    ## m/s
const EASE := SPEED / 4.0             ## 4 s to stop
const MANY := 22
const FIRST := 4.5                    ## m past the boarding mark, where the chair that fell off belongs
const STEADY := 13.0                  ## m from a wheel: no more rocking
const NEAR := 80.0                    ## m: past this a chair only follows the cable
const COLOURS := ["ChairRed", "ChairTeal", "ChairGold"]
const BAR_AT := Vector3(0, -1.72, -0.20)
const BAR_UP := -1.75
const SEAT := Vector3(0.24, -2.2, 0.0)
const EYE := 0.74                     ## over the seat
const LAMP_AT := Vector3(0, 6.35, 0.70)
const LAMP_LIGHT := 2.6

var line: SkiLine
var speed := 0.0
var going := false                    ## ski_hill.gd: whether it should run now
var rider: CharacterBody3D
var chairs: Array[Dictionary] = []    ## node, bar, snow, swing, home (m along at the start), on, crook, fall
var lamps: Array[Dictionary] = []     ## mat, light, on
var hud_said := false
var _way := 0.0
var _wheels: Array[Node3D] = []
var _seat := -1
var _from := 0.0                      ## the mark the ride began at
var taken := {}                       ## chairs with a skier on them (ski_people.gd)
var _wait: CharacterBody3D            ## stands at a mark for the next chair
var _yaw := 0.0
var _sitter: KeeperBody
var _creak := 0.0


# ---------------------------------------------------------------- building it (off the tree)

func build(lib: Node, the_line: SkiLine) -> void:
	name = "SkiLift"
	line = the_line
	for xf in line.towers():
		var t := piece(lib, "Tower", xf)
		_post(xf.origin, 0.36, 7.0)
		var glass := lib.get_node("LampTower").duplicate() as MeshInstance3D
		t.add_child(glass)
		var m := ShaderMaterial.new()
		m.shader = Fair.BULB
		m.set_shader_parameter("chase", 0.0)
		glass.material_override = m
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.position = LAMP_AT
		l.light_color = Color(1.0, 0.78, 0.50)
		l.omni_range = 16.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = PerfTune.FAR
		l.distance_fade_length = PerfTune.FAR
		t.add_child(l)
		lamps.append({"mat": m, "light": l, "on": false})
	for w in [["BullLow", line.foot], ["BullTop", line.top]]:
		_wheels.append(piece(lib, w[0], Transform3D(line.frame, w[1] + Vector3.UP * SkiLine.LOW)))
	_cable()
	for i in MANY:
		var n := piece(lib, COLOURS[i % 3], Transform3D())
		var bar := lib.get_node("Bar").duplicate() as Node3D
		bar.position = BAR_AT
		n.add_child(bar)
		var snow := lib.get_node("ChairSnow").duplicate() as Node3D
		n.add_child(snow)
		chairs.append({"node": n, "bar": bar, "snow": snow, "swing": SkiChair.new(), "home": FIRST + i * line.length() / MANY, "on": true,
			"crook": sin(i * 2.4) * 0.10, "fall": -1.0, "last": 0.0})
	reset(true, false)


## A copy of one node of a model, put at `xf`.
func piece(lib: Node, key: String, xf: Transform3D) -> Node3D:
	var n := lib.get_node(key).duplicate() as Node3D
	n.transform = xf
	add_child(n)
	return n


func _post(at: Vector3, r: float, h: float) -> void:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	var cs := CollisionShape3D.new()
	cs.shape = c
	cs.position = at + Vector3.UP * h / 2.0
	var b := StaticBody3D.new()
	b.add_child(cs)
	add_child(b)


## The cable: a thin five-sided rope through the line's points.
func _cable() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := line.points()
	var last: Array[Vector3] = []
	for i in range(0, P.size() + 1):
		var p := P[i % P.size()]
		var way := (P[(i + 1) % P.size()] - P[(i - 1 + P.size()) % P.size()]).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var top := side.cross(way)
		var now: Array[Vector3] = []
		for k in 5:
			now.append(side * cos(k * TAU / 5.0) + top * sin(k * TAU / 5.0))
		if i > 0:
			var q := P[i - 1]
			for k in 5:
				var j := (k + 1) % 5
				for v in [[last[k], q], [now[k], p], [now[j], p], [last[k], q], [now[j], p], [last[j], q]]:
					st.set_normal(v[0])
					st.add_vertex(v[1] + v[0] * 0.022)
		last = now
	var mi := MeshInstance3D.new()
	mi.name = "NoColCable"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.11, 0.11, 0.12)
	m.roughness = 0.6
	m.metallic = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)


# ---------------------------------------------------------------- broken and mended

## As the save has it: `up` whether the fallen chair is on the cable, `ran` whether the lift has ever run.
func reset(up: bool, ran: bool) -> void:
	get_off()
	taken.clear()
	speed = 0.0
	going = false
	for c in chairs:
		c.on = true
		c.snow.visible = not ran
		c.snow.position = Vector3.ZERO
		c.fall = -1.0
		c.crook = 0.0 if ran else sin(c.home * 2.4) * 0.10
	chairs[0].on = up
	for l in lamps:
		l.on = false
	_pose(0.0, 0.0)


func whole() -> bool:
	return chairs.all(func(c): return c.on)


func lit() -> int:
	return lamps.filter(func(l): return l.on).size()


## The first start's jolt comes down the line one chair after another; the snow slides off each seat.
func jerk(i: int) -> void:
	if i >= chairs.size():
		return
	var c := chairs[i]
	c.swing.pitch = 0.0
	c.swing.roll = c.crook
	c.crook = 0.0
	c.swing.knock(1.0)
	if c.snow.visible:
		c.fall = 0.0


## By the hour: how bright a lit lamp burns, 0 to 1.
func glow(dusk: float) -> void:
	for l in lamps:
		var k: float = lerpf(0.45, 1.0, dusk) if l.on else 0.0
		l.mat.set_shader_parameter("level", 0.05 + k)
		l.light.light_energy = LAMP_LIGHT * dusk if l.on else 0.0
		l.light.visible = l.light.light_energy > 0.01


# ---------------------------------------------------------------- running

func far_from(eye: Vector3) -> float:   ## Paced
	return SkiLine.near(eye.x, eye.z)


func _physics_process(dt: float) -> void:
	if rider and (not is_instance_valid(rider) or not rider.seated):   # something else stood you up
		_off()
	if _wait and (not is_instance_valid(_wait) or _wait.seated or _wait.global_position.distance_to(_mark(_from).origin) > 3.4):
		_wait = null
	var was := speed
	speed = move_toward(speed, SPEED if going or rider or taken or _wait and speed > 0.0 else 0.0, EASE * dt)
	_way += speed * dt
	for w in _wheels:
		w.rotate_object_local(Vector3.UP, speed * dt / SkiLine.HALF)
	_pose(dt, (speed - was) / dt)
	_meet()
	if rider:
		_carry(dt)


func _pose(dt: float, pull: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3.INF
	for i in chairs.size():
		var c := chairs[i]
		if not c.on:
			continue
		var s := fposmod(_way + c.home, line.length())
		var grip := line.at(s)
		var sw: SkiChair = c.swing
		if dt > 0.0 and (i == _seat or grip.origin.distance_squared_to(eye) < NEAR * NEAR):
			for h in line.holds:
				if c.last < h and s >= h and s - c.last < 2.0:
					sw.knock(0.30)
					if grip.origin.distance_squared_to(eye) < 900.0:
						Sfx.play("ski_clunk", grip.origin, 0.5, randf_range(0.94, 1.06))
			var w := grip.basis.inverse() * Vector3(Snowfall.wind.x, 0, Snowfall.wind.y)
			var load := 1.0 if i == _seat or taken.has(i) else 0.0
			var lean := Vector2.ZERO
			var steady := minf(grip.origin.distance_to(line.foot), grip.origin.distance_to(line.top)) < STEADY
			if i == _seat and not GameState.ui_open and not steady:
				var k := Input.get_vector("left", "right", "forward", "back")
				lean = Vector2(-k.x, -k.y)
			var bend := speed * speed / SkiLine.HALF if s > line.top_s() and s < line.down_s() or s > line.home_s() else 0.0
			sw.step(dt, pull, Vector2(w.z, w.x), load, lean, bend)
			if steady:   # rails there calm it, or a hard rock carried it into the motor
				sw.roll_speed *= exp(-4.0 * dt)
				sw.pitch_speed *= exp(-1.5 * dt)
			if i != _seat:
				c.bar.rotation.x = move_toward(c.bar.rotation.x, 0.0, dt * 1.6)
		c.last = s
		if c.fall >= 0.0:
			c.fall += dt
			c.snow.position = Vector3(0, -4.9 * c.fall * c.fall, 0.25 * c.fall)
			if c.fall > 0.9:
				c.fall = -1.0
				c.snow.visible = false
		var give := 1.0
		for h in line.holds:
			give = minf(give, absf(s - h) / 5.0)
		var xf := sw.pose(grip, give)
		xf.basis = xf.basis * Basis(Vector3.BACK, c.crook)
		c.node.transform = xf


# ---------------------------------------------------------------- the ride

## Beside a mark, out of the chairs' way, facing up the hill or down it.
func _mark(s: float) -> Transform3D:
	var up := is_equal_approx(s, 0.0) or is_equal_approx(s, line.top_s())
	var end := line.foot if is_equal_approx(s, 0.0) or is_equal_approx(s, line.home_s()) else line.top
	var at := end + line.frame.x * (3.35 if up else -3.35)
	if is_inside_tree():
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.4, at + Vector3.DOWN * 3.0, 1)
		for p in get_tree().get_nodes_in_group("player"):   # their own head, when they stand on it
			ray.exclude += [(p as CollisionObject3D).get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			at = hit.position
	return Transform3D(line.frame, at)


## Waits at the mark for the next chair. False if there is none to wait for.
func board(p: CharacterBody3D, from_top: bool) -> bool:
	if speed <= 0.0 or rider or _wait or p.seated:
		return false
	_from = line.down_s() if from_top else 0.0
	p.global_position = _mark(_from).origin + Vector3.UP * 0.02
	_wait = p
	return true


## May a skier have this chair?
func vacant(i: int) -> bool:
	return chairs[i].on and i != _seat and not taken.has(i)


func take(i: int, on: bool) -> void:
	if on:
		taken[i] = true
	else:
		taken.erase(i)
	chairs[i].swing.knock(0.8)


## The free chair at the boarding mark this moment, or -1.
func at_mark() -> int:
	for i in chairs.size():
		if vacant(i) and speed > 0.5 and fposmod(chairs[i].last, line.length()) < speed * 0.1 + 0.05:
			return i
	return -1


func waiting() -> bool:
	return _wait != null


func riding() -> bool:
	return rider != null


func _sit(p: CharacterBody3D, i: int) -> void:
	_wait = null
	rider = p
	_seat = i
	var c := chairs[i]
	var n: Node3D = c.node
	_yaw = atan2(-n.global_basis.z.x, -n.global_basis.z.z)
	p.sit(n.global_transform * SEAT, _yaw, EYE)
	p.cam.rotation.x = -0.04
	p.hands.set_shown(false)
	c.swing.knock(0.9)
	_sitter = KeeperBody.new(p)
	n.add_child(_sitter)
	_sitter.transform = Transform3D(Basis(Vector3.UP, PI), SEAT + Vector3(0, 0.12 - 0.64, 0.02))
	LookoutBench.pose_seated(_sitter, 0.46, -0.42)
	Sfx.play("creak_small", n.global_position, 0.7)
	if not hud_said:
		hud_said = true
		get_tree().call_group("hud", "note", "Walk forward and back, or side to side, to rock the chair.")


## The keeper goes where the seat goes and turns with it; the eye tips a little with its swing.
func _carry(dt: float) -> void:
	var c := chairs[_seat]
	var n: Transform3D = global_transform * c.node.transform
	rider.global_position = n * (SEAT + Vector3.UP * EYE) - Vector3.UP * EYE
	var yaw := atan2(-n.basis.z.x, -n.basis.z.z)
	rider.rotation.y += wrapf(yaw - _yaw, -PI, PI)
	_yaw = yaw
	var going_up := is_zero_approx(_from)
	var end := line.top_s() if going_up else line.home_s()
	var left: float = end - c.last
	c.bar.rotation.x = move_toward(c.bar.rotation.x, BAR_UP if left < 8.0 or c.last - _from < 2.5 else 0.0, dt * 1.6)
	if not rider.blending():
		rider.cam.rotation.z = -asin(clampf(n.basis.y.dot(rider.global_basis.x), -1.0, 1.0)) * 0.6 * float(GameState.settings.get("bob", 1.0))
	_creak -= dt * (absf(c.swing.pitch_speed) + absf(c.swing.roll_speed))
	if _creak <= 0.0:
		_creak = randf_range(0.5, 0.9)
		Sfx.play("creak_small", n.origin, 0.35, randf_range(0.75, 0.95))
	if left <= 0.0:
		get_off()


func get_off() -> void:
	if rider == null:
		_wait = null
		return
	var p := rider
	var up := is_zero_approx(_from)
	_off()
	if is_instance_valid(p) and p.seated:
		var at := _mark(line.top_s() if up else line.home_s())
		p.stand(at.origin + Vector3.UP * 0.03)
		p.rotation.y = atan2(at.basis.z.x, at.basis.z.z) if up else atan2(-at.basis.z.x, -at.basis.z.z)
	Sfx.play("creak_small", p.global_position, 0.6)


func _off() -> void:
	if _seat >= 0:
		chairs[_seat].swing.knock(0.8)
	if is_instance_valid(rider):
		rider.cam.rotation.z = 0.0
		rider.hands.set_shown(true)
	if is_instance_valid(_sitter):
		_sitter.queue_free()
	_sitter = null
	rider = null
	_seat = -1


## Sits whoever waits on the chair that comes to the mark.
func _meet() -> void:
	if _wait == null:
		return
	for i in chairs.size():
		var c := chairs[i]
		var by := fposmod(c.last - _from, line.length())
		if vacant(i) and by < speed * 0.1 + 0.05:
			_sit(_wait, i)
			return
