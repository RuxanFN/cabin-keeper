extends Node3D
## The mountain inn: the 1.0 cabin on a snowy yard with a plowed driveway, a parking bay and pines all round.
## F at the foot of the driveway drives down to the mountain road. `-- --inn` starts here; with `--check` it drives the
## whole loop (inn, road, town) and the last scene prints CHECK OK.

const BAY := Vector3(7.5, 0, 10.0)        ## the wagon parks here facing the driveway (+Z)
const EXIT := Vector3(3.0, 0, 34.0)       ## F here goes down to the road
const DRIVE_X := 3.0
var args := OS.get_cmdline_user_args()
@onready var car: VehicleBody3D = $Car
@onready var player: CharacterBody3D = $Player
var _t := 0.0


func _ready() -> void:
	_ground()
	_pines()
	var by_car := GameState.trip_from == "road"
	GameState.trip_from = ""
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), BAY + Vector3.UP * 0.45)
	car.trips = [{"to": "road", "at": EXIT}]
	car.trip.connect(func(_dest): GameState.travel("res://scenes/mountain_road.tscn", "inn"))
	player.global_position = BAY + Vector3(-2.4, 0.3, 0)
	player.look_at_from_position(player.global_position, BAY + Vector3(0, 0.3, 0), Vector3.UP)
	if "--shots" in args:
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		shots.shots = [
			["inn_front.png", Vector3(9, 2.2, 17), Vector3(1, 1.5, 4), 1.0],
			["inn_car.png", BAY + Vector3(-4.5, 1.4, 4), BAY + Vector3(0, 0.7, 0), 1.5],
			["inn_porch.png", Vector3(-2.5, 1.7, 9.5), Vector3(2, 1.4, 3.5), 2.0],
			["inn_drive.png", Vector3(10, 4, 4), Vector3(3, 0.5, 30), 2.5],
		]
		add_child(shots)
	if "--check" in args and not by_car:
		Engine.time_scale = 4.0
		car.interact(player)
		Input.action_press("forward")


## Flat snow yard with the driveway plowed down to the road. Collision is one box under it.
func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(220, 2, 220)
	shape.shape = box
	shape.position = Vector3(0, -1, 20)
	body.add_child(shape)
	add_child(body)
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("#E6EBF3")
	snow.roughness = 0.95
	var yard := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(220, 220)
	yard.mesh = plane
	yard.material_override = snow
	yard.position = Vector3(0, -0.02, 20)
	add_child(yard)
	var slush := StandardMaterial3D.new()
	slush.albedo_color = Color("#B7BCC6")
	slush.roughness = 0.95
	var drive := MeshInstance3D.new()
	var strip := PlaneMesh.new()
	strip.size = Vector2(5.5, 46)
	drive.mesh = strip
	drive.material_override = slush
	drive.position = Vector3(DRIVE_X, 0.0, 28)
	add_child(drive)
	var pad := MeshInstance3D.new()   # the bay beside it
	var padm := PlaneMesh.new()
	padm.size = Vector2(4.0, 6.5)
	pad.mesh = padm
	pad.material_override = slush
	pad.position = Vector3(BAY.x - 0.5, 0.0, BAY.z)
	add_child(pad)


func _pines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots := {1: [], 2: [], 3: [], 4: []}
	var placed: Array[Vector2] = []
	for i in 600:
		if placed.size() >= 150:
			break
		var p := Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 70))
		if absf(p.x) < 15 and p.y > -12 and p.y < 14:
			continue                                   # the inn and its yard
		if absf(p.x - DRIVE_X) < 6.5 and p.y > 4:
			continue                                   # the driveway
		if p.distance_to(Vector2(BAY.x, BAY.z)) < 7:
			continue
		if placed.any(func(q): return q.distance_to(p) < 4.0):
			continue
		placed.append(p)
		var sc := rng.randf_range(0.8, 1.3)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, -0.05, p.y))
		spots[rng.randi_range(1, 4)].append(xf)
	Pines.plant($Trees, spots, func(xf): return xf.origin.distance_to(Vector3(DRIVE_X, 0, 20)) < 22.0)


func _physics_process(dt: float) -> void:
	if "--check" not in args or not car.driving:
		return
	_t += dt
	# straight down the driveway: aim at a point ahead on its centreline
	var aim := Vector3(DRIVE_X, 0, minf(EXIT.z, car.global_position.z + 8.0))
	var local := car.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	Input.action_release("left")
	Input.action_release("right")
	Input.action_press("right" if ang > 0.0 else "left", clampf(absf(ang) / 0.5, 0.0, 1.0))
	var v: float = car.forward_speed()
	var to_exit := car.global_position.distance_to(EXIT)
	Input.action_release("forward")
	Input.action_release("back")
	if to_exit < 6.0:
		if v > 0.6:
			Input.action_press("back")
		elif car.trip_dest() == "road":
			print("inn ok: drove down the driveway in %.1f s" % _t)
			car.driving = false   # hand over: the trip itself
			car.trip.emit("road")
	elif to_exit < 25.0 and v > 3.0:
		Input.action_press("back")
	elif v < 6.0:
		Input.action_press("forward")
	if _t > 40.0:
		push_error("CHECK FAILED: the wagon did not get down the driveway in 40 s (at %s)" % car.global_position)
		get_tree().quit(1)
