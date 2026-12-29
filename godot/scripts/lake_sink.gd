class_name LakeSink
extends Node
## Drive into the valley lake (Kevin, 2026-12-11): past the shelf ice the car sinks nose first with a splash while the
## screen fades to black, then it is back on the village lane, stopped and facing away from the water. The water itself
## has no collider (the lakebed is flat ground 7 cm under it), so this watches the car's position instead. The keeper who steps
## off the pier or the shelf goes in too (Kevin, 2026-12-22: the lake is for boating now), and is back where they last stood dry.
## Hooks: mountain_road._ready adds it. Check: the end of `-- --road --village --check` (world._lake_sink_wrong).

const EDGE := 0.3     ## m of open water (Lake.open) before you go in
const SINK := 2.6     ## s from going in to back on the lane
const DEPTH := 2.4    ## m the car sinks
const BACK := 12.0    ## m beyond the shore the respawn spot on the lane must be

const ARM := 172.0    ## degrees: the way the arm runs
const ARM_L := 46.0
const ARM_W := 19.0

var road: Node3D
var _car: VehicleBody3D
var _t := -1.0        ## s since the car went in; -1 while it is on land
var _from: Transform3D
var _fade: ColorRect
var _dry := Vector3.INF   ## where the keeper last stood dry, zone space
var _wet := -1.0          ## s since they went in


func _init(r: Node3D) -> void:
	road = r
	name = "LakeSink"


func _ready() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 90
	add_child(cl)
	_fade = ColorRect.new()
	_fade.color = Color(0.01, 0.02, 0.04, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade)


## The lake's shore round its centre (build_road.py lake_r): a round bay and a long arm to the south, a = atan2(dx, dz).
static func lake_r(a: float) -> float:
	var d := wrapf(rad_to_deg(a) - ARM, -180.0, 180.0) / ARM_W
	return 23.0 + 2.5 * sin(a * 3.0 + 1.0) + 1.5 * sin(a * 5.0) + ARM_L * exp(-d * d) * (1.0 + 0.07 * sin(a * 23.0))


static func road_valley() -> Vector3:
	return preload("res://scripts/mountain_road.gd").VALLEY


func _physics_process(dt: float) -> void:
	_watch_keeper(dt)
	if _car == null or not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as VehicleBody3D
		if _car == null:
			return
	if _t < 0.0:
		var p := road.to_local(_car.global_position)
		if p.y < road_valley().y + 0.7 and Lake.inst and Lake.inst.open(p) > EDGE:   # not from up on the quay
			_go_in()
		return
	_t += dt
	var k := smoothstep(0.0, SINK * 0.8, _t)
	var xf := _from
	xf.basis = Basis(_from.basis.x, -0.35 * k) * xf.basis   # nose first
	xf.origin.y -= DEPTH * k
	_car.global_transform = xf
	_fade.color.a = smoothstep(0.1, 1.1, _t)
	if _t >= SINK:
		_respawn()


func _watch_keeper(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p == null or Lake.inst == null:
		return
	if _wet >= 0.0:
		_wet += dt
		_fade.color.a = smoothstep(0.05, 0.7, _wet)
		if _wet > 1.1:
			_wet = -1.0
			p.global_position = road.to_global(_dry + Vector3.UP * 0.1)
			p.velocity = Vector3.ZERO
			Sfx.play("swim_out")
			p.reset_physics_interpolation()
			create_tween().tween_property(_fade, "color:a", 0.0, 0.9)
			get_tree().call_group("hud", "note", "Brr! Straight back out again. Your boots squelch.")
		return
	if p.get("seated") or (_car and _car.driving):
		return
	var at := road.to_local(p.global_position)
	if at.y > Lake.Y + 0.4 or Lake.inst.open(at) < EDGE:
		if p.is_on_floor():
			_dry = at if at.y > Lake.Y + 0.4 or Lake.inst.open(at) < -0.5 else at - Lake.inst.out_from(at)   # not on the very lip
	elif _dry != Vector3.INF:
		_wet = 0.0
		Sfx.play("swim_in")
		Sfx.later(0.7, "swim_stroke")
		Lake.inst.ring(at.x, at.z, 4.0)


func _go_in() -> void:
	_t = 0.0
	_from = _car.global_transform
	_car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_car.freeze = true
	Sfx.play("fish_plop", _car.global_position, 1.0, 0.45, "SFX", 12.0)
	var at := road.to_local(_car.global_position)
	Lake.inst.ring(at.x, at.z, 9.0)


## Back on the village lane: the lane point nearest where it sank that is well clear of the shore, facing away from the water.
func _respawn() -> void:
	var at := road.to_local(_from.origin)
	var lp: Array[Vector3] = road.lane_path
	var best := -1
	for i in lp.size():
		if Lake.inst.shore(lp[i]) < -BACK and (best < 0 or lp[i].distance_to(at) < lp[best].distance_to(at)):
			best = i
	var xf := Transform3D(Basis(), road.path[0] if lp.is_empty() else lp[best])
	if best >= 0:
		var j := mini(best + 1, lp.size() - 1) if best == 0 else best - 1
		var along := (lp[j] - lp[best]) * Vector3(1, 0, 1)
		var away := (lp[best] - road_valley()) * Vector3(1, 0, 1)
		if along.length() < 0.01:
			along = away
		if along.dot(away) < 0.0:
			along = -along
		xf.basis = Basis.looking_at(along.normalized(), Vector3.UP)
	xf.origin.y += 0.6
	_car.freeze = false
	_car.global_transform = road.global_transform * xf
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.reset_physics_interpolation()
	_t = -1.0
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
