extends Node3D
## The mountain inn: the 1.0 cabin on a snowy yard with a plowed driveway, a parking bay and pines all round.
## F at the foot of the driveway drives down to the mountain road. `-- --inn` starts here; with `--check` it drives the
## whole loop (inn, road, town) and the last scene prints CHECK OK.

const BAY := Vector3(7.5, 0, 17.5)        ## the wagon parks here facing the driveway (+Z), outside the yard fence (build_inn_yard.py BAY)
const EXIT := Vector3(3.0, 0, 34.0)       ## F here goes down to the road
const DRIVE_X := 3.0
var args := OS.get_cmdline_user_args()
@onready var car: VehicleBody3D = $Car
@onready var player: CharacterBody3D = $Player
var _t := 0.0


func _ready() -> void:
	$Inn.add_child(ToolSpots.new())   # the axe and shovel (port PR 3)
	add_child(NightSky.new())   # sky, moon, window light, the clock (port PR 4)
	add_child(NightFlow.new())   # the night's plan and events, the door sign, bed, morning (port PR 9)
	var chopping := Chopping.new()    # port PR 5: woodpile, block, yard pines (none in the wagon's bay); the porch and path snow
	chopping.clear_of = [$Inn.to_local(BAY)]
	for node in [chopping, PorchSnow.new(), Pond.new(), Potties.new(), Sauna.new(), Scope.new(), IceHut.new()]:   # + the pond and fishing (port PR 16)
		node.name = node.get_script().get_global_name()
		$Inn.add_child(node)
	add_child(Guests.new($Inn))   # tonight's guests (port PR 6)
	var notebook := Notebook.new()
	notebook.name = "Notebook"
	$Inn.add_child(notebook)   # J: the keeper's notebook (port PR 18)
	add_child(Visitors.new($Inn))   # the mail carrier and crates, porch animals and the Yeti, NPC footprints (port PR 14)
	add_child(KeeperPrints.new())   # the keeper's own boot prints in the yard snow (port PR 15)
	add_child(Tutorial.new($Inn))   # the tutorial card, marker, lessons and wish walk-throughs (port PR 20)
	var board := UpgradeBoard.new($Inn)   # B: the upgrade board (port PR 10)
	add_child(board)
	$Inn.add_child(Snowfall.new())   # falling snow in three layers (port PR 15)
	$Inn.add_child(Drifts.new())   # the wind-banked drift heaps (port PR 15)
	add_child(SnowLook.new())   # the shared snow shader on the yard, porch and path (port PR 15)
	$Inn.add_child(OutsideProps.new())   # rocker, boot mat, icicles, chimes, shrubs, boulders, signpost, grass (port PR 15)
	$Inn.add_child(Bonfire.new())   # the stone-ring bonfire out back (port PR 15)
	$Inn.add_child(Birds.new())   # chickadees and the hare (port PR 15)
	$Inn.add_child(RoofSnow.new())   # 2.0: clumps of snow slide off the roof now and then (rigid bodies)
	ChimneySmoke.chimney($Inn)   # storybook smoke puffs from the chimney (port PR 15)
	_ground()
	$Inn.add_child(YardFence.new())   # 1.0 fence round the yard (port PR 23)
	$Inn.add_child(Forest.new())   # 1.0's woods, same seed (port PR 15; replaces the spike's random _pines())
	var by_car := GameState.trip_from == "road"
	GameState.trip_from = ""
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), BAY + Vector3.UP * 0.45)
	car.trips = [{"to": "road", "at": EXIT}]
	car.trip.connect(func(_dest): GameState.travel("res://scenes/mountain_road.tscn", "inn"))
	if by_car or "--check" in args:   # back from the road: beside the wagon
		player.global_position = BAY + Vector3(-2.4, 0.3, 0)
		player.look_at_from_position(player.global_position, BAY + Vector3(0, 0.3, 0), Vector3.UP)
	elif GameState.tut_active():   # 1.0 arriveAtCabin: the first night you arrive on the porch, facing Ada's door
		player.global_position = $Inn.to_global(Vector3(1.75, 0.0, 6.2))
		player.rotation.y = 0.04
	else:   # 1.0 startNight: inside by the hearth (night_flow.gd START_AT)
		player.global_position = $Inn.to_global(NightFlow.START_AT)
		player.rotation.y = 0.0
	if "--shots" in args:
		$Inn/Fire.set_fire(70.0)
		GameState.n["blockLog"] = true                  # a log on the block and a pine coming down, for the shots
		for i in 5:
			$Inn/Chopping.hit_tree(0)
		GameState.g["hasAxe"] = true
		GameState.n["sel"] = "axe"
		get_tree().create_timer(7.0).timeout.connect(func():   # the axe raised over the log, for the pad shot
			player.global_position = Vector3(0.9, 0.1, 8.3)
			player.rotation.y = 0.0
			player.cam.rotation.x = -0.45
			$Inn/Chopping.raise_axe(false))
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		shots.shots = [
			["inn_front.png", Vector3(9, 2.2, 17), Vector3(1, 1.5, 4), 1.0],
			["inn_car.png", BAY + Vector3(-4.5, 1.4, 4), BAY + Vector3(0, 0.7, 0), 1.5],
			["inn_porch.png", Vector3(-2.5, 1.7, 9.5), Vector3(2, 1.4, 3.5), 2.0],
			["in_door.png", Vector3(1.0, 1.6, 2.3), Vector3(-1.5, 1.0, -1.0), 2.2],
			["in_hearth.png", Vector3(0.4, 1.6, 0.6), Vector3(0.4, 1.0, -2.5), 2.5],
			["in_bed.png", Vector3(0.6, 1.6, 0.2), Vector3(3.3, 0.7, 0.6), 2.8],
			["in_table.png", Vector3(0.3, 1.7, 2.4), Vector3(-3.0, 0.9, 1.2), 3.1],
			["in_pantry.png", Vector3(-1.0, 1.7, 0.2), Vector3(-3.5, 1.0, -2.4), 3.4],
			["in_loft.png", Vector3(0.2, 1.6, 0.4), Vector3(3.0, 1.6, -1.8), 3.7],
			["in_front_wall.png", Vector3(-0.8, 1.6, -1.6), Vector3(1.0, 1.4, 2.9), 4.0],
			["in_window_left.png", Vector3(0.0, 1.6, 0.3), Vector3(-4.0, 1.5, 0.3), 4.3],
			["in_lights.png", Vector3(2.0, 1.7, 1.0), Vector3(-2.5, 2.2, -2.0), 4.6],
			["out_block.png", Vector3(-0.5, 1.7, 9.5), Vector3(0.9, 0.5, 6.6), 4.9],
			["out_woodpile.png", Vector3(-0.5, 1.6, 7.5), Vector3(-3.1, 0.8, 4.55), 5.2],
			["inn_drive.png", Vector3(10, 4, 4), Vector3(3, 0.5, 30), 5.5],
			["out_pines.png", Vector3(-0.5, 2.0, 13.0), Vector3(-5.5, 1.2, 7.5), 6.0],
			["out_block_log.png", Vector3(-0.5, 1.7, 9.0), Vector3(0.9, 0.8, 6.6), 6.3],
			["out_snow_porch.png", Vector3(-2.5, 1.7, 9.5), Vector3(1.0, 0.1, 4.4), 6.6],
			["out_snow_path.png", Vector3(1.0, 1.7, 12.5), Vector3(2.35, 0.1, 8.0), 6.9],
			["out_axe_pad.png", Vector3(0.9, 1.7, 8.3), Vector3(0.9, 0.8, 6.6), 7.6],
		]
		if "--all-up" in args:   # the bought upgrades' props out in the yard (port PR 10), then the board itself
			shots.shots += [
				["up_feeder.png", Vector3(-0.2, 1.6, 8.8), Vector3(-1.6, 1.2, 6.8), 8.0],
				["up_telescope.png", Vector3(-1.2, 1.6, 9.6), Vector3(-3.1, 1.1, 7.9), 8.3],
				["up_sled.png", Vector3(0.3, 1.5, 9.0), Vector3(-0.35, 0.5, 6.55), 8.6],
				["up_innsign.png", Vector3(1.0, 1.7, 13.2), Vector3(3.6, 1.5, 10.9), 8.9],
				["up_icehut.png", Vector3(-1.5, 1.8, -8.6), Vector3(-1.5, 1.0, -12.3), 9.2],
				["up_sauna.png", Vector3(-2.5, 1.8, -3.6), Vector3(-6.5, 1.0, -6.0), 9.5],
			]
			get_tree().create_timer(9.8).timeout.connect(board.open)
			shots.shots += [["up_board.png", Vector3(0.4, 1.6, 0.6), Vector3(3.3, 1.0, -1.0), 10.4]]
		if "--decorated" in args:   # port PR 19: the decorated cabin
			shots.shots = Decor.shots()
		add_child(shots)
	if "--chop-shots" in args:   # the axe, the pad and the log splitting (tools/chop_shots.gd)
		var cs: Node = load("res://tools/chop_shots.gd").new()
		cs.dir = args[args.find("--chop-shots") + 1]
		add_child(cs)
	if "--outbuilding-shots" in args:   # close-ups of the outbuildings (port PR 17)
		var os_: Node = load("res://tools/outbuilding_shots.gd").new()
		os_.dir = args[args.find("--outbuilding-shots") + 1]
		add_child(os_)
	if "--ui-shots" in args:   # UI parity pass: every screen next to 1.0 (tools/ui_shots.gd)
		var us: Node = load("res://tools/ui_shots.gd").new()
		var ui_i: int = args.find("--ui-shots")
		us.dir = args[ui_i + 1]
		us.only = args.slice(ui_i + 2)
		add_child(us)
	if "--print-shots" in args:   # boot and paw prints close-up (port PR 23)
		var ps_: Node = load("res://tools/print_shots.gd").new()
		ps_.dir = args[args.find("--print-shots") + 1]
		add_child(ps_)
	if "--polish-shots" in args:   # 2.0 polish close-ups: wet prints, light shafts, roof snow
		var pol: Node = load("res://tools/polish_shots.gd").new()
		pol.dir = args[args.find("--polish-shots") + 1]
		add_child(pol)
	if "--parity" in args:   # side-by-side with 1.0 (port PR 23)
		var par: Node = load("res://tools/parity_shots.gd").new()
		var pi_: int = args.find("--parity")
		par.dir = args[pi_ + 1]
		par.only = args.slice(pi_ + 2)
		add_child(par)
	if "--nb-shots" in args:   # the notebook's tabs (port PR 18)
		var ns: Node = load("res://tools/notebook_shots.gd").new()
		ns.dir = args[args.find("--nb-shots") + 1]
		add_child(ns)
	if "--pond-shots" in args:   # close-ups of the pond (port PR 16)
		var ps: Node = load("res://tools/pond_shots.gd").new()
		ps.dir = args[args.find("--pond-shots") + 1]
		add_child(ps)
	add_child(PerfTune.new())
	if "--perf-walk" in args or "--perf-spots" in args or "--perf-bisect" in args or "--perf-cycle" in args:   # drift and hitch numbers for walking (tools/perf_walk.gd)
		add_child(load("res://tools/perf_walk.gd").new())
	if "--qa-bump" in args and not by_car:
		add_child(load("res://tools/qa_bump.gd").new())
	if "--qa-ground" in args and not by_car:
		var qg: Node = load("res://tools/qa_ground.gd").new()
		var gi := args.find("--qa-ground") + 1
		qg.dir = args[gi] if gi < args.size() and not args[gi].begins_with("--") else ""
		add_child(qg)
	if ("--qa-walk" in args or "--qa-walk-in" in args) and not by_car:
		add_child(load("res://tools/qa_walk.gd").new())
	if "--qa-click" in args and not by_car:
		add_child(load("res://tools/qa_click.gd").new())
	if "--qa-pick" in args and not by_car:
		add_child(load("res://tools/qa_pick.gd").new())
	if "--qa-input" in args and not by_car:
		add_child(load("res://tools/qa_input.gd").new())
	if "--qa-soak" in args and not by_car:
		add_child(load("res://tools/qa_soak.gd").new())
	if "--check" in args and not by_car:
		Engine.time_scale = 4.0
		car.interact(player)
		Input.action_press("forward")


## The yard from Blender (build_inn_yard.py): terrain with drifts; past the fence the plowed driveway, bay and berms.
func _ground() -> void:
	var g := Node3D.new()
	g.set_script(load("res://scripts/static_collision.gd"))
	g.add_child(load("res://assets/models/inn_yard.glb").instantiate())   # children first: the script builds colliders when it enters the tree
	add_child(g)
	if "--check" in args:   # the yard inside the fence is 1.0's: the drive, tracks, bay and banks all start past it
		for mi in g.find_children("Yard_*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Yard_terrain"):
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			if box.position.z < YardFence.FZ1 and box.position.x < YardFence.FX and box.end.x > -YardFence.FX:
				push_error("CHECK FAILED: %s reaches into the fenced yard (%s)" % [mi.name, box])
				get_tree().quit(1)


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
