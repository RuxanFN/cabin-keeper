class_name LakeSink
extends Node
## Drive into the valley lake (Kevin, 2026-12-11): past the shelf ice the car sinks nose first with a splash while the
## screen fades to black, then it is back on the village lane, stopped and facing away from the water. The water itself
## has no collider (the lakebed is flat ground 7 cm under it), so this watches the car's position instead.
## Hooks: mountain_road._ready adds it. Check: the end of `-- --road --village --check` (world._lake_sink_wrong).

const SHELF := 2.2    ## m inside the shore (lake_r) where the shelf ice ends and the car goes in (the water starts at lake_r - 1.6)
const SINK := 2.6     ## s from going in to back on the lane
const DEPTH := 2.4    ## m the car sinks
const BACK := 12.0    ## m beyond the shore the respawn spot on the lane must be

var road: Node3D
var _car: VehicleBody3D
var _t := -1.0        ## s since the car went in; -1 while it is on land
var _from: Transform3D
var _fade: ColorRect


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


## The lake's shore round its centre (build_road.py and lake_water.gdshader lake_r), a = atan2(dx, dz).
static func lake_r(a: float) -> float:
	return 23.0 + 2.5 * sin(a * 3.0 + 1.0) + 1.5 * sin(a * 5.0)


## How far inside the shore a zone-space point is (negative outside).
static func inside(p: Vector3) -> float:
	var d := Vector2(p.x - road_valley().x, p.z - road_valley().z)
	return lake_r(atan2(d.x, d.y)) - d.length()


static func road_valley() -> Vector3:
	return preload("res://scripts/mountain_road.gd").VALLEY


func _physics_process(dt: float) -> void:
	if _car == null or not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as VehicleBody3D
		if _car == null:
			return
	if _t < 0.0:
		var p := road.to_local(_car.global_position)
		if p.y < road_valley().y + 1.5 and inside(p) > SHELF:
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


func _go_in() -> void:
	_t = 0.0
	_from = _car.global_transform
	_car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_car.freeze = true
	Sfx.play("plop", _car.global_position, 1.0, 0.45, "SFX", 12.0)


## Back on the village lane: the lane point nearest where it sank that is well clear of the shore, facing away from the water.
func _respawn() -> void:
	var at := road.to_local(_from.origin)
	var lp: Array[Vector3] = road.lane_path
	var best := -1
	for i in lp.size():
		if inside(lp[i]) < -BACK and (best < 0 or lp[i].distance_to(at) < lp[best].distance_to(at)):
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
