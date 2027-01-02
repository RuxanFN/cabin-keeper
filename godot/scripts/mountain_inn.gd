extends Node3D
## The mountain inn: the 1.0 cabin on a snowy yard with a plowed driveway (bending through the pines: Driveway), a parking bay and pines all round. It is also the
## root of the seamless world (world.gd): the driveway runs on into the mountain road and the town, streamed in as zones.
## `-- --inn` starts here, `-- --road` in the car at the road's first bay; with `--check` (or `--world --check`) the autopilot
## drives on to the town's bay and prints CHECK OK.

const BAY := Vector3(7.5, 0, 17.5)        ## the wagon parks here facing the driveway (+Z), outside the yard fence (build_inn_yard.py BAY)
const DRIVE_X := 3.0
var args := OS.get_cmdline_user_args()
var is_built := false
signal built   ## the loading screen waits for it: under one, the build spreads over frames (LoadingScreen.step)
@onready var car: VehicleBody3D = $Car
@onready var player: CharacterBody3D = $Player


var _yard: Node3D


## Run by the loading screen on a worker thread, before this scene is in the tree (a direct launch never calls it).
func prepare() -> void:
	$Inn.prepare(true)
	CarDents.scratches()
	SledRun.prepare()
	_make_yard()
	add_child(_yard)   # in the scene from the start: under a loading screen the build takes many frames, and yard pieces settle onto this ground early


func _make_yard() -> void:
	_yard = Node3D.new()
	_yard.set_script(load("res://scripts/static_collision.gd"))
	_yard.add_child(load("res://assets/models/inn_yard.glb").instantiate())
	CellarTunnel.outside(_yard)   # the frozen falls in the woods, where the cellar's tunnel comes out
	_yard.get_script().build(_yard)
	_yard.set("prebuilt", true)


func _enter_tree() -> void:
	Rank.unhold()   # before the cabin under this builds


func _ready() -> void:
	if not $Inn.is_built:
		await $Inn.built
	$Inn.add_child(ToolSpots.new())   # the axe and shovel (port PR 3)
	await LoadingScreen.step(0.52)
	add_child(NightSky.new())   # sky, moon, window light, the clock (port PR 4)
	add_child(ShootingStars.new())   # 2.0: shooting stars on clear nights, and Linnea's wishes
	add_child(Planes.new())   # little planes over on clear days, some with an advertisement
	await LoadingScreen.step(0.55)
	add_child(NightFlow.new())   # the night's plan and events, the door sign, bed, morning (port PR 9)
	await LoadingScreen.step(0.57)
	var chopping := Chopping.new()    # port PR 5: woodpile, block, yard pines (none in the wagon's bay); the porch and path snow
	chopping.clear_of = [$Inn.to_local(BAY)]
	for node in [chopping, PorchSnow.new(), Pond.new(), Potties.new(), Sauna.new(), HotTub.new(), Scope.new()]:   # + the pond and fishing (port PR 16)
		node.name = node.get_script().get_global_name()
		$Inn.add_child(node)
		await LoadingScreen.step(0.58)
	add_child(Guests.new($Inn))   # tonight's guests (port PR 6)
	await LoadingScreen.step(0.59)
	var notebook := Notebook.new()
	notebook.name = "Notebook"
	$Inn.add_child(notebook)   # J: the keeper's notebook (port PR 18)
	var tourist_map := TouristMap.new()
	tourist_map.name = "TouristMap"
	$Inn.add_child(tourist_map)   # M: the fold-out map; after the notebook, whose _process also sets hands.drop
	await LoadingScreen.step(0.62)
	add_child(Visitors.new($Inn))   # the mail carrier and crates, porch animals and the Yeti, NPC footprints (port PR 14)
	add_child(TownFood.new())   # food bought in town, in your hands
	await LoadingScreen.step(0.64)
	add_child(KeeperPrints.new())   # the keeper's own boot prints in the yard snow (port PR 15)
	await LoadingScreen.step(0.66)
	if OS.get_environment("QA_WARM") != "":   # dev: pictures past the dark first night, the fire lit
		GameState.g["tutDone"] = true
		$Inn/Fire.set_fire(70.0)
	$Inn.add_child(StoryNights.new($Inn))   # baking night and the power cut
	$Inn.add_child(StormLost.new($Inn))   # a blizzard's lost traveler
	$Inn.add_child(LanternDown.new())   # Ada's lantern, set down
	$Inn.add_child(StoryPhone.new($Inn))   # the phone by the door, and the inspector's call on night 5
	$Inn.add_child(LostCat.new($Inn))   # night 7, and the old shed in the woods
	$Inn.add_child(Wake.new($Inn))   # the first night's cold, dusty inn
	add_child(Tutorial.new($Inn))   # the tutorial card, marker, lessons and wish walk-throughs (port PR 20)
	await LoadingScreen.step(0.69)
	var board := UpgradeBoard.new($Inn)   # B: the upgrade board (port PR 10)
	add_child(board)
	await LoadingScreen.step(0.71)
	$Inn.add_child(Snowfall.new())   # falling snow in three layers (port PR 15)
	await LoadingScreen.step(0.74)
	$Inn.add_child(Drifts.new())   # the wind-banked drift heaps (port PR 15)
	await LoadingScreen.step(0.76)
	$Inn.add_child(OutsideProps.new())   # rocker, boot mat, icicles, chimes, shrubs, boulders, signpost, grass (port PR 15)
	await LoadingScreen.step(0.81)
	$Inn.add_child(Fireworks.new())
	$Inn.add_child(Bonfire.new())   # the stone-ring bonfire out back (port PR 15)
	await LoadingScreen.step(0.83)
	$Inn.add_child(Birds.new())   # chickadees and the hare (port PR 15)
	add_child(AmbientLife.new())   # the small sounds of the world around you, here, on the road and in the town
	await LoadingScreen.step(0.85)
	$Inn.add_child(RoofSnow.new())   # 2.0: clumps of snow slide off the roof now and then (rigid bodies)
	await LoadingScreen.step(0.88)
	ChimneySmoke.chimney($Inn)   # storybook smoke puffs from the chimney (port PR 15)
	await LoadingScreen.step(0.90)
	_ground()
	await LoadingScreen.step(0.95)
	var trails := SnowTrails.new()   # 2.0: the yard snow dents under every foot and fills back in (80.lv Frost Kin snow)
	add_child(trails)
	if "--pass2-shots" in args:   # tools/pass2_shots.gd: the graphics pass 2 pieces, one shot each
		var p2: Node = load("res://tools/pass2_shots.gd").new()
		p2.dir = args[args.find("--pass2-shots") + 1]
		add_child(p2)
	if "--star-shots" in args:   # tools/star_shots.gd: shooting stars held mid-fall
		var sts: Node = load("res://tools/star_shots.gd").new()
		sts.dir = args[args.find("--star-shots") + 1]
		add_child(sts)
	if "--window-shots" in args:   # tools/window_shots.gd: the curtains, wiping the frost by hand, pouring cocoa
		var ws: Node = load("res://tools/window_shots.gd").new()
		ws.dir = args[args.find("--window-shots") + 1]
		add_child(ws)
	if "--music-shots" in args:   # tools/music_shots.gd: the guitar held and played, the planes overhead
		var mus: Node = load("res://tools/music_shots.gd").new()
		mus.dir = args[args.find("--music-shots") + 1]
		add_child(mus)
	if "--payoff-shots" in args:   # tools/payoff_shots.gd: the tip jar, the golden guest, the fireworks
		var pay: Node = load("res://tools/payoff_shots.gd").new()
		pay.dir = args[args.find("--payoff-shots") + 1]
		add_child(pay)
	if "--fx-shots" in args:   # tools/fx_shots.gd: smoke, fire, sparks, steam and snow puffs
		var fxs: Node = load("res://tools/fx_shots.gd").new()
		fxs.dir = args[args.find("--fx-shots") + 1]
		add_child(fxs)
	var own_checks := "--check" in args and "--title" not in args and CheckRun.wants("inn")   # `--title --check` checks the way in (title_check.gd), not the inn
	if own_checks:
		CheckRun.yard_left = 5
		_check_trails.call_deferred(trails)
		_check_pass2.call_deferred()
		_check_dress.call_deferred()
		_check_stars.call_deferred()
	await LoadingScreen.step(0.96)   # the yard's pieces one a frame: all in the frame after the last step was a 400-500 ms frame
	$Inn.add_child(YardFence.new())   # 1.0 fence round the yard (port PR 23)
	for f in 3:   # its posts go down a physics tick or two later: each piece's ground rays get their own frame
		await LoadingScreen.step(0.97)
	$Inn.add_child(Forest.new())   # 1.0's woods, same seed (port PR 15; replaces the spike's random _pines())
	await LoadingScreen.step(0.98)   # one a frame: together they held it for 700-970 ms
	$Inn.add_child(Winter.new($Inn))   # 2.0: deeper snow, longer icicles and the solstice's things as the nights go by
	await LoadingScreen.step(0.98)
	var sled := SledRun.new()
	$Inn.add_child(sled)   # 2.0: the run down the High Pass mountain to the main road (in the inn's space, like the road)
	await LoadingScreen.step(0.98)
	while LoadingScreen.active and not sled.built:   # a slice of its hill a frame
		await LoadingScreen.step(0.98)
	var snow_dress := SnowDress.new()   # 2.0: dunes, tree wells, banks against the fence and walls, dawn animal tracks
	$Inn.add_child(snow_dress)
	while LoadingScreen.active and not snow_dress.built:   # a few pieces a frame
		await LoadingScreen.step(0.99)
	var drive := Driveway.new()   # 2.0: the lane's bend, lanterns, markers, sign, the mailbox by the gate, woodshed, its snow (driveway.gd)
	add_child(drive)
	if own_checks:
		_check_drive.call_deferred(drive)
	if "--drive-shots" in args:   # the driveway, night and day (tools/drive_shots.gd)
		var dsh: Node = load("res://tools/drive_shots.gd").new()
		dsh.dir = args[args.find("--drive-shots") + 1]
		dsh.drive = drive
		add_child(dsh)
	if "--arrival-shots" in args:   # guests driving up, parking and walking to the door (tools/arrival_shots.gd)
		var ash: Node = load("res://tools/arrival_shots.gd").new()
		ash.dir = args[args.find("--arrival-shots") + 1]
		ash.drive = drive
		add_child(ash)
	for f in 4:
		await LoadingScreen.step(1.0)
	add_child(SnowLook.new())   # the shared snow shader on the yard, porch and path (port PR 15); after every snow mesh exists, or the ones added later keep their plain material
	var by_car := "--road" in args or "--world" in args   # the checks and --road start at the wagon, not in the inn
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), BAY + Vector3.UP * 0.45)
	if by_car or "--check" in args:   # beside the wagon
		player.global_position = BAY + Vector3(-2.4, 0.3, 0)
		player.look_at_from_position(player.global_position, BAY + Vector3(0, 0.3, 0), Vector3.UP)
	elif GameState.tut_active():   # 1.0 arriveAtCabin: the first night you arrive on the porch, facing Ada's door
		player.global_position = $Inn.to_global(Vector3(1.75, 0.0, 6.2))
		player.rotation.y = 0.04
	elif GameState.n.get("at") is Array:   # a loaded night: where you stood (night_save.gd)
		player.global_position = GameState.n.at[0]
		player.rotation.y = GameState.n.at[1]
		GameState.n.erase("at")
	else:   # 1.0 startNight: inside by the hearth (night_flow.gd START_AT)
		player.global_position = $Inn.to_global(NightFlow.START_AT)
		player.rotation.y = 0.0
	if "--shots" in args and "--road" not in args:   # --road --shots: world.gd drives and shoots the road
		$Inn/Fire.set_fire(70.0)
		GameState.n["blockLog"] = true                  # a log on the block and a pine coming down, for the shots
		for i in 5:
			$Inn/Chopping.felling.hit_tree(0)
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
			["out_woodpile.png", Vector3(-0.9, 1.6, 6.4), Vector3(-3.7, 0.7, 4.0), 5.2],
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
				["up_innsign.png", Vector3(1.0, 1.7, 13.4), Vector3(0.2, 1.5, 10.9), 8.9],
				["up_sauna.png", Vector3(-2.5, 1.8, -3.6), Vector3(-6.5, 1.0, -6.0), 9.5],
			]
			if "--finishes" not in args:
				get_tree().create_timer(9.8).timeout.connect(board.open)
			shots.shots += [["up_board.png", Vector3(0.4, 1.6, 0.6), Vector3(3.3, 1.0, -1.0), 10.4]]
		if "--decorated" in args:   # port PR 19: the decorated cabin
			shots.shots = Decor.shots()
		add_child(shots)
	if "--cabin-shots" in args:   # the cabin's outside (blender/build_cabin_clay.py), from the path, close up and from the road; --event fog, --hour 15, --night 21
		$Inn/Fire.set_fire(70.0)
		GameState.g["tutDone"] = true   # past the first night's cold, dark start: the lamps are on
		if Wake.inst:
			Wake.inst._power = 1.0
		if "--hour" in args:
			NightClock.hold = float(args[args.find("--hour") + 1])
		if "--night" in args:
			GameState.g["night"] = int(args[args.find("--night") + 1])
		var cbs: Node = load("res://tools/shots.gd").new()
		cbs.dir = args[args.find("--cabin-shots") + 1]
		cbs.shots = [
			["cabin_path.png", Vector3(5.6, 1.65, 13.0), Vector3(0.3, 2.0, 3.6), 6.0],
			["cabin_front.png", Vector3(0.6, 1.65, 12.0), Vector3(0.2, 2.2, 4.0), 7.0],
			["cabin_left.png", Vector3(-7.0, 1.65, 9.5), Vector3(-1.5, 1.8, 3.0), 8.0],
			["cabin_porch.png", Vector3(3.6, 1.65, 6.6), Vector3(0.6, 1.8, 3.4), 9.0],
			["cabin_along.png", Vector3(3.9, 1.6, 4.4), Vector3(-3.5, 1.3, 4.1), 10.0],
			["cabin_pile.png", Vector3(-1.7, 1.6, 4.4), Vector3(-3.7, 0.7, 3.9), 11.0],
			["cabin_gable.png", Vector3(1.4, 1.65, 7.6), Vector3(2.0, 2.75, 5.0), 12.0],
			["cabin_door.png", Vector3(1.6, 1.65, 5.0), Vector3(2.0, 1.35, 3.1), 13.0],
			["cabin_window.png", Vector3(-1.6, 1.6, 5.6), Vector3(-2.05, 1.5, 3.1), 14.0],
			["cabin_inside.png", Vector3(0.3, 1.6, -0.6), Vector3(-1.6, 1.5, 3.0), 15.0],
			["cabin_ceiling.png", Vector3(-1.0, 1.6, 4.3), Vector3(1.6, 2.7, 4.9), 16.0],
			["cabin_roof.png", Vector3(-5.5, 7.0, 11.0), Vector3(-0.4, 3.0, 2.0), 17.0],
			["cabin_back.png", Vector3(-8.0, 2.0, -9.0), Vector3(0, 2.6, -2.0), 18.0],
			["cabin_road.png", Vector3(9, 2.2, 25), Vector3(0.5, 2.0, 4), 19.0],
		]
		add_child(cbs)
	if "--yard-shots" in args:   # the yard's clay pieces (blender/build_clay_outside.py); --hour 13 or --night 21, --all-up for the sauna
		$Inn/Fire.set_fire(70.0)
		GameState.g["tutDone"] = true
		if Wake.inst:
			Wake.inst._power = 1.0
		if "--hour" in args:
			NightClock.hold = float(args[args.find("--hour") + 1])
		var ys: Node = load("res://tools/shots.gd").new()
		ys.dir = args[args.find("--yard-shots") + 1]
		ys.shots = [
			["yard_gate.png", Vector3(4.2, 1.6, 14.6), Vector3(2.3, 0.6, 11.2), 5.0],
			["yard_fence.png", Vector3(-4.6, 1.5, 8.6), Vector3(-7.6, 0.5, 11.0), 6.0],
			["yard_rocker.png", Vector3(-1.9, 1.5, 6.0), Vector3(-0.85, 0.65, 4.1), 7.0],
			["yard_mat.png", Vector3(2.5, 1.6, 5.0), Vector3(2.0, 0.05, 3.5), 8.0],
			["yard_chimes.png", Vector3(3.0, 1.95, 5.3), Vector3(3.5, 2.22, 4.55), 9.0],
			["yard_doghouse.png", Vector3(7.4, 1.4, 3.0), Vector3(6.3, 0.5, 0.7), 10.0],
			["yard_arch.png", Vector3(0.6, 1.6, 15.2), Vector3(2.0, 1.7, 11.2), 11.0],
			["yard_path.png", Vector3(3.4, 1.6, 11.0), Vector3(2.3, 0.0, 8.0), 12.0],
			["yard_planters.png", Vector3(2.3, 1.6, 6.3), Vector3(2.35, 0.6, 3.4), 13.0],
			["yard_bench.png", Vector3(5.6, 1.5, -4.4), Vector3(7.6, 0.5, -5.9), 14.0],
			["yard_shrub.png", Vector3(5.9, 1.5, -2.0), Vector3(4.9, 0.3, -3.8), 15.0],
			["yard_lights.png", Vector3(1.9, 1.6, -5.2), Vector3(6.4, 1.5, -5.9), 16.0],
			["yard_sauna.png", Vector3(-2.9, 1.7, -5.1), Vector3(-6.0, 1.5, -6.2), 17.0],
			["yard_sauna_side.png", Vector3(-3.6, 1.7, -9.6), Vector3(-6.4, 1.2, -6.4), 18.0],
			["yard_firepit.png", Vector3(3.6, 1.7, -3.7), Vector3(5.9, 0.3, -5.9), 19.0],
			["yard_sled.png", Vector3(0.9, 1.4, 8.1), Vector3(-0.35, 0.2, 6.5), 20.0],
			["yard_wide.png", Vector3(7.6, 3.2, 16.0), Vector3(0.0, 0.8, 4.0), 21.0],
			["yard_path_clear.png", Vector3(3.3, 1.6, 11.6), Vector3(2.3, 0.0, 8.4), 22.0, func(): $Inn/PorchSnow.clear_all()],
			["yard_gate_open.png", Vector3(2.4, 1.7, 14.8), Vector3(2.4, 0.4, 11.0), 24.0, func():
				$Inn/YardFence.set_process(false)
				$Inn/YardFence.gate.rotation.y = 1.45],
			["yard_sauna_lit.png", Vector3(-3.0, 1.7, -5.2), Vector3(-6.0, 1.5, -6.2), 26.0, func():
				GameState.g.up["sauna"] = 1
				GameState.n["sauna"] = true
				GameState.n["pit"] = true
				$Inn/Sauna.booth.want = 1.0
				await get_tree().create_timer(3.0).timeout],
			["yard_firepit_lit.png", Vector3(4.2, 1.5, -4.2), Vector3(5.9, 0.3, -5.9), 28.0],
		]
		add_child(ys)
	if "--yard-views" in args:   # the whole yard inside the fence, from above and at eye level; --hour 13 or --night 21, --event fog, --all-up
		$Inn/Fire.set_fire(70.0)
		GameState.g["tutDone"] = true
		if Wake.inst:
			Wake.inst._power = 1.0
		if "--lit" in args:   # the fire pit burning
			GameState.n["pit"] = true
		if "--hour" in args:
			NightClock.hold = float(args[args.find("--hour") + 1])
		var yv: Node = load("res://tools/shots.gd").new()
		yv.dir = args[args.find("--yard-views") + 1]
		yv.shots = [
			["view_above_front.png", Vector3(0.0, 13.0, 19.0), Vector3(0.0, 0.0, 6.0), 5.0],
			["view_above_back.png", Vector3(0.0, 13.0, -21.0), Vector3(0.0, 0.0, -7.0), 6.0],
			["view_gate.png", Vector3(2.5, 1.65, 13.6), Vector3(1.0, 1.1, 4.0), 7.0],
			["view_from_door.png", Vector3(2.0, 1.75, 4.6), Vector3(0.6, 0.4, 11.0), 8.0],
			["view_front_left.png", Vector3(1.6, 1.65, 9.6), Vector3(-6.0, 0.4, 6.6), 9.0],
			["view_front_right.png", Vector3(1.6, 1.65, 9.4), Vector3(7.0, 0.5, 5.0), 10.0],
			["view_east_side.png", Vector3(6.4, 1.65, 8.6), Vector3(6.0, 0.4, -2.0), 11.0],
			["view_west_side.png", Vector3(-6.6, 1.65, 8.0), Vector3(-6.2, 0.6, -4.0), 12.0],
			["view_back_pit.png", Vector3(1.6, 1.65, -5.6), Vector3(6.4, 0.3, -6.6), 13.0],
			["view_back_pond.png", Vector3(5.6, 1.65, -4.0), Vector3(-2.5, 0.2, -9.5), 14.0],
			["view_back_corner.png", Vector3(7.2, 1.65, -11.8), Vector3(-1.0, 0.8, -4.0), 15.0],
			["view_wall_snow.png", Vector3(6.9, 1.5, 3.2), Vector3(4.2, 0.4, -1.0), 16.0],
			["view_swing.png", Vector3(-1.0, 1.6, 6.6), Vector3(-2.4, 1.1, 9.6), 17.0],
			["view_on_swing.png", Vector3(-2.35, 1.22, 9.5), Vector3(0.0, 1.35, 4.0), 18.0],
			["view_nook.png", Vector3(3.5, 1.65, -5.4), Vector3(6.2, 0.35, -5.9), 19.0],
			["view_table.png", Vector3(5.9, 1.45, -4.7), Vector3(6.8, 0.45, -4.2), 20.0],
			["view_fir.png", Vector3(4.7, 1.65, 8.4), Vector3(5.5, 1.1, 5.3), 21.0],
			["view_garland.png", Vector3(-0.2, 1.5, 13.0), Vector3(-1.4, 0.7, 11.2), 22.0],
			["view_path.png", Vector3(2.45, 1.65, 10.7), Vector3(2.45, 1.0, 4.0), 23.0],
			["view_chairs_back.png", Vector3(7.0, 1.6, -8.3), Vector3(5.2, 0.4, -5.0), 24.0],
		]
		add_child(yv)
	if "--bits-shots" in args:   # the last cabin pieces in clay (blender/build_clay_cabinbits.py); --hour 13 or --night 21, --all-up for the garland and the plaque
		$Inn/Fire.set_fire(70.0)
		GameState.g["tutDone"] = true
		GameState.g["crates"] = 3
		if Wake.inst:
			Wake.inst._power = 1.0
		if "--hour" in args:
			NightClock.hold = float(args[args.find("--hour") + 1])
		var bs: Node = load("res://tools/shots.gd").new()
		bs.dir = args[args.find("--bits-shots") + 1]
		var table: Vector3 = ($Inn.find_child("TableCandle", true, false) as Node3D).position
		var stack: Array = Visitors.CRATE_SPOTS[0]
		bs.shots = [
			["bits_shelf.png", Vector3(2.75, 1.75, -1.9), Vector3(2.92, 1.52, -2.93), 5.0],
			["bits_shelf_side.png", Vector3(2.2, 1.9, -2.2), Vector3(2.95, 1.5, -2.85), 6.0],
			["bits_pot.png", Vector3(0.1, 1.45, -1.3), Vector3(0.38, 0.55, -2.5), 7.0],
			["bits_pot_close.png", Vector3(0.75, 1.05, -1.75), Vector3(0.42, 0.6, -2.5), 8.0],
			["bits_garland.png", Vector3(0.2, 1.6, -0.6), Vector3(0.0, 1.4, -2.13), 9.0],
			["bits_garland_close.png", Vector3(-0.5, 1.55, -1.45), Vector3(-0.35, 1.42, -2.13), 10.0],
			["bits_candle.png", table + Vector3(-0.45, 0.35, 0.45), table + Vector3(0, 0.08, 0), 11.0],
			["bits_sign.png", Vector3(1.95, 1.4, 4.0), Vector3(2.0, 1.12, 3.1), 12.0],
			["bits_plaque.png", Vector3(2.95, 1.5, 3.95), Vector3(2.9, 1.45, 3.22), 13.0],
			["bits_crates.png", Vector3(stack[0], stack[1], stack[2]) + Vector3(0.7, 0.9, 1.2), Vector3(stack[0], stack[1] + 0.2, stack[2]), 14.0],
			["bits_room.png", Vector3(-1.2, 1.7, 1.6), Vector3(1.4, 1.0, -2.6), 15.0],
			["bits_sign_open.png", Vector3(1.95, 1.4, 4.0), Vector3(2.0, 1.12, 3.1), 16.0, func():
				GameState.n["open"] = true
				await get_tree().create_timer(2.0).timeout],
		]
		add_child(bs)
	if "--tree-shots" in args:   # the pines (blender/build_trees.py): the woods from the yard, the gate, behind the cabin, above, close
		var ts: Node = load("res://tools/shots.gd").new()
		ts.dir = args[args.find("--tree-shots") + 1]
		ts.shots = [
			["tree_east.png", Vector3(6, 1.7, 0), Vector3(20, 2.6, -3), 4.0],
			["tree_gate.png", Vector3(0, 1.7, 12), Vector3(-9, 2.6, 24), 5.0],
			["tree_back.png", Vector3(0, 1.8, -11), Vector3(6, 3.0, -26), 6.0],
			["tree_high.png", Vector3(0, 10, 18), Vector3(0, 1, -6), 7.0],
			["tree_close.png", Vector3(8.6, 1.6, -9), Vector3(14, 2.2, -14), 8.0],
		]
		var fo := $Inn.get_node("Forest") as Forest   # close-ups at ground level: the nearest birch and the nearest juniper clump
		var near := func(list: Array) -> Vector3:
			list.sort_custom(func(p: Vector3, q: Vector3): return Vector2(p.x, p.z).length() < Vector2(q.x, q.z).length())
			return $Inn.to_global(list[0])
		var bp: Vector3 = near.call(fo.decor.filter(func(t): return String(t.kind).contains("birch") and absf(t.x) > 10.0).map(func(t): return Vector3(t.x, 0, t.z)))
		var sp: Vector3 = near.call(fo.shrubs.map(func(x: Transform3D): return x.origin))
		ts.shots += [["tree_birch.png", bp + Vector3(-2.2, 1.2, -2.6), bp + Vector3(0, 1.4, 0), 9.0],
			["tree_birch_foot.png", bp + Vector3(-1.2, 1.1, -1.4), bp + Vector3(0, 0.5, 0), 10.0],
			["tree_shrub.png", sp + Vector3(-1.4, 1.4, -1.6), sp + Vector3(0, 0.6, 0), 11.0],
			["tree_pine_foot.png", Vector3(10.0, 1.0, -2.0), Vector3(13, 0.6, -5), 12.0]]
		add_child(ts)
	if "--snow-shots" in args:   # the falling snow: lamplight, streaks, eddies, wisps (`--event blizzard` for the storm)
		if "--event" in args:   # after the night has set up its own
			var ev: String = args[args.find("--event") + 1]
			get_tree().create_timer(0.5).timeout.connect(func(): GameState.n["event"] = ev)
		var ss: Node = load("res://tools/shots.gd").new()
		ss.dir = args[args.find("--snow-shots") + 1]
		ss.shots = [
			["snow_yard.png", Vector3(9, 1.7, 17), Vector3(1, 2.0, 4), 4.0],
			["snow_lamp.png", Vector3(4.5, 1.7, 7.5), Vector3(2.85, 1.9, 4.4), 5.0],
			["snow_porch.png", Vector3(-2.5, 1.7, 9.5), Vector3(2, 1.4, 3.5), 6.0],
			["snow_corner.png", Vector3(8.5, 1.8, 7.0), Vector3(4.6, 2.5, 2.0), 7.0],
			["snow_ground.png", Vector3(-6, 0.9, 12), Vector3(0, 0.2, 6), 8.0],
			["snow_car.png", BAY + Vector3(-4.5, 1.4, 4), BAY + Vector3(0, 0.7, 0), 9.0],
		]
		add_child(ss)
	if "--prints-walk" in args and "--snow-look-shots" not in args:   # the walk on the real save (tools/snow_shots.gd; back the save up first)
		var pw: Node = load("res://tools/snow_shots.gd").new()
		pw.dir = args[args.find("--prints-walk") + 1]
		add_child(pw)
	if "--snow-look-shots" in args:   # the ground snow: drifts, hills, wells, banks, tracks, wading (tools/snow_shots.gd)
		var sl: Node = load("res://tools/snow_shots.gd").new()
		sl.dir = args[args.find("--snow-look-shots") + 1]
		add_child(sl)
	if "--yard-fix-shots" in args:   # the outhouses' snow, wading by the drive, the back fence, the mailbox, the rowans, and wading timed (tools/yard_fix_shots.gd)
		var yf: Node = load("res://tools/yard_fix_shots.gd").new()
		yf.dir = args[args.find("--yard-fix-shots") + 1]
		add_child(yf)
	if "--snow-weather" in args:   # the snow in every weather (tools/snow_weather_shots.gd)
		var sw: Node = load("res://tools/snow_weather_shots.gd").new()
		sw.dir = args[args.find("--snow-weather") + 1]
		add_child(sw)
	if "--pine-shots" in args:   # the pines in a row, and the woods (tools/pine_shots.gd)
		var tr: Node = load("res://tools/pine_shots.gd").new()
		tr.dir = args[args.find("--pine-shots") + 1]
		add_child(tr)
	if "--snow-melt" in args:   # the bonfire's bowl, the chimney, the lanterns (tools/snow_melt_shots.gd)
		var sm: Node = load("res://tools/snow_melt_shots.gd").new()
		sm.dir = args[args.find("--snow-melt") + 1]
		add_child(sm)
	if "--snow-heap" in args:   # the snow lying on things as the night goes on (tools/snow_heap_shots.gd)
		var hs: Node = load("res://tools/snow_heap_shots.gd").new()
		hs.dir = args[args.find("--snow-heap") + 1]
		add_child(hs)
	if "--chop-shots" in args:   # the axe, the pad and the log splitting (tools/chop_shots.gd)
		var cs: Node = load("res://tools/chop_shots.gd").new()
		cs.dir = args[args.find("--chop-shots") + 1]
		add_child(cs)
	if "--hold-shots" in args:   # both keepers' mittens round everything they hold (tools/hold_shots.gd)
		var hos: Node = load("res://tools/hold_shots.gd").new()
		hos.dir = args[args.find("--hold-shots") + 1]
		hos.only = Array(args.slice(args.find("--hold-shots") + 2)).filter(func(a: String) -> bool: return not a.begins_with("--"))
		add_child(hos)
	if "--item-shots" in args:   # Kevin's Tripo props in the hand and in their places (tools/item_shots.gd)
		var its: Node = load("res://tools/item_shots.gd").new()
		its.dir = args[args.find("--item-shots") + 1]
		add_child(its)
	if "--liquid-shots" in args:   # drinks and soup sloshing in the hand (tools/liquid_shots.gd)
		var lqs: Node = load("res://tools/liquid_shots.gd").new()
		lqs.dir = args[args.find("--liquid-shots") + 1]
		add_child(lqs)
	if "--motion-shots" in args:   # what swings, tumbles and slides (tools/motion_shots.gd)
		var mos: Node = load("res://tools/motion_shots.gd").new()
		mos.dir = args[args.find("--motion-shots") + 1]
		add_child(mos)
	if "--upgrade-shots" in args:   # the remodelled furniture, tree and props in their places (tools/upgrade_shots.gd)
		var ups: Node = load("res://tools/upgrade_shots.gd").new()
		ups.dir = args[args.find("--upgrade-shots") + 1]
		add_child(ups)
	if "--cellar-shots" in args:   # the secret cellar, step by step (tools/cellar_shots.gd)
		var cls: Node = load("res://tools/cellar_shots.gd").new()
		cls.dir = args[args.find("--cellar-shots") + 1]
		add_child(cls)
	if "--tunnel-shots" in args:   # the tunnel out of it, the cart and the frozen falls (tools/tunnel_shots.gd)
		var tus: Node = load("res://tools/tunnel_shots.gd").new()
		tus.dir = args[args.find("--tunnel-shots") + 1]
		add_child(tus)
	if "--room-shots" in args:   # the cabin from above and from standing height (tools/room_shots.gd)
		var rms: Node = load("res://tools/room_shots.gd").new()
		rms.dir = args[args.find("--room-shots") + 1]
		add_child(rms)
	if "--trailer-shots" in args:   # the Steam trailer's footage (tools/trailer_shots.gd)
		var trs: Node = load("res://tools/trailer_shots.gd").new()
		trs.dir = args[args.find("--trailer-shots") + 1]
		add_child(trs)
	if "--vinyl-shots" in args:   # the record shelf and the player (tools/vinyl_shots.gd)
		var vs: Node = load("res://tools/vinyl_shots.gd").new()
		vs.dir = args[args.find("--vinyl-shots") + 1]
		add_child(vs)
	if "--fell-shots" in args:   # felling a yard pine, from the keeper's eyes (tools/fell_shots.gd)
		var fs: Node = load("res://tools/fell_shots.gd").new()
		fs.dir = args[args.find("--fell-shots") + 1]
		add_child(fs)
	if "--tub-shots" in args:   # one go at the hot tub (tools/hot_tub_shots.gd)
		if "--hour" in args:
			NightClock.hold = float(args[args.find("--hour") + 1])
		var tubs: Node = load("res://tools/hot_tub_shots.gd").new()
		tubs.dir = args[args.find("--tub-shots") + 1]
		add_child(tubs)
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
	if "--polish-shots" in args:   # 2.0 polish close-ups: light shafts, roof snow
		var pol: Node = load("res://tools/polish_shots.gd").new()
		pol.dir = args[args.find("--polish-shots") + 1]
		add_child(pol)
	if "--cockpit-shots" in args and not "--road" in args:   # getting in at the inn and pulling away, from the driver's seat
		var ck: Node = load("res://tools/cockpit_shots.gd").new()
		ck.dir = args[args.find("--cockpit-shots") + 1]
		add_child(ck)
	if "--ground-dump" in args:   # the valley's ground and rock as triangles, for tools/bake_minimap_land.py
		var gd: Node = load("res://tools/dump_ground.gd").new()
		gd.dir = args[args.find("--ground-dump") + 1]
		add_child(gd)
	if "--qa-trunk" in args:   # the trunk and the snow brush through real keys (tools/qa_trunk.gd)
		add_child(load("res://tools/qa_trunk.gd").new())
	if "--car-inspect" in args:   # the car's cabin from every seat and corner, for hunting clipping and odd shapes
		var ci: Node = load("res://tools/car_inspect.gd").new()
		ci.dir = args[args.find("--car-inspect") + 1]
		add_child(ci)
	if "--npc-car-shots" in args:   # the four other-people's cars parked at the inn, each from every side (tools/npc_car_shots.gd)
		var ns: Node = load("res://tools/npc_car_shots.gd").new()
		ns.dir = args[args.find("--npc-car-shots") + 1]
		add_child(ns)
	if "--dent-shots" in args:   # every crash zone at each level (tools/dent_shots.gd)
		var ds: Node = load("res://tools/dent_shots.gd").new()
		ds.dir = args[args.find("--dent-shots") + 1]
		add_child(ds)
	if "--car-light-shots" in args:   # its reflections and shade by the hour
		var cl: Node = load("res://tools/car_light_shots.gd").new()
		cl.dir = args[args.find("--car-light-shots") + 1]
		add_child(cl)
	if "--car-shots" in args:   # the keeper's car parked at the inn: turnaround, wheels, door, headlights
		var cs: Node = load("res://tools/car_shots.gd").new()
		cs.dir = args[args.find("--car-shots") + 1]
		add_child(cs)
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
	if "--keeper-shots" in args:   # the keeper's own body: legs, walk, blink and in the car (tools/keeper_shots.gd)
		var ks: Node = load("res://tools/keeper_shots.gd").new()
		ks.dir = args[args.find("--keeper-shots") + 1]
		add_child(ks)
	if "--map-shots" in args:   # the tourist map unfolding (tools/map_shots.gd)
		var ms: Node = load("res://tools/map_shots.gd").new()
		ms.dir = args[args.find("--map-shots") + 1]
		add_child(ms)
	if "--photo-shots" in args:   # photo mode's panel, frames and the album (tools/photo_shots.gd)
		var phs: Node = load("res://tools/photo_shots.gd").new()
		phs.dir = args[args.find("--photo-shots") + 1]
		add_child(phs)
	if "--zip-shots" in args:   # the zipline, its two ends and the ride (tools/zip_shots.gd)
		var zsh: Node = load("res://tools/zip_shots.gd").new()
		zsh.dir = args[args.find("--zip-shots") + 1]
		add_child(zsh)
	if "--sled-shots" in args:   # the sled run from outside and from the sled (tools/sled_shots.gd)
		var srs: Node = load("res://tools/sled_shots.gd").new()
		srs.dir = args[args.find("--sled-shots") + 1]
		add_child(srs)
	if "--wardrobe-shots" in args:   # the wardrobe and what it does to the keeper (tools/wardrobe_shots.gd)
		var was: Node = load("res://tools/wardrobe_shots.gd").new()
		was.dir = args[args.find("--wardrobe-shots") + 1]
		add_child(was)
	if "--winter-shots" in args:   # the inn on night 1, 11 and 21, and each of the solstice's things (tools/winter_shots.gd)
		var wis: Node = load("res://tools/winter_shots.gd").new()
		wis.dir = args[args.find("--winter-shots") + 1]
		add_child(wis)
	if "--snowball-shots" in args:   # a snowball in the hand, in the air and on things (tools/snowball_shots.gd)
		var sbs: Node = load("res://tools/snowball_shots.gd").new()
		sbs.dir = args[args.find("--snowball-shots") + 1]
		add_child(sbs)
	if "--rod-shots" in args:   # the clay rod in the hands, step by step (tools/rod_shots.gd)
		var rs: Node = load("res://tools/rod_shots.gd").new()
		rs.dir = args[args.find("--rod-shots") + 1]
		add_child(rs)
	if "--fight-shots" in args:   # a cast and a fight, the ice underfoot, the two fires (tools/fight_shots.gd)
		var fs: Node = load("res://tools/fight_shots.gd").new()
		fs.dir = args[args.find("--fight-shots") + 1]
		add_child(fs)
	if "--pond-shots" in args:   # close-ups of the pond (port PR 16)
		var ps: Node = load("res://tools/pond_shots.gd").new()
		ps.dir = args[args.find("--pond-shots") + 1]
		add_child(ps)
	add_child(PerfTune.new())
	if "--qa-light" in args:   # the light by the fire, round the yard and in the car, from the keeper's eyes (tools/qa_light.gd)
		var ql: Node = load("res://tools/qa_light.gd").new()
		ql.dir = args[args.find("--qa-light") + 1]
		add_child(ql)
	if "--qa-blizzard" in args:   # a blizzard in the lulls and the squalls (tools/qa_blizzard.gd)
		var qbz: Node = load("res://tools/qa_blizzard.gd").new()
		qbz.dir = args[args.find("--qa-blizzard") + 1]
		add_child(qbz)
	if "--perf-tris" in args:
		add_child(load("res://tools/perf_tris.gd").new())
	if "--perf-walk" in args or "--perf-draw" in args or "--perf-spots" in args or "--perf-bisect" in args or "--perf-cycle" in args or "--perf-ablate" in args:   # drift and hitch numbers for walking (tools/perf_walk.gd)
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
	if "--qa-town" in args or "--qa-town-life" in args:   # views of Maplewood Falls (tools/qa_town.gd)
		var qt: Node = load("res://tools/qa_town.gd").new()
		var flag := "--qa-town" if "--qa-town" in args else "--qa-town-life"
		qt.dir = args[args.find(flag) + 1]
		add_child(qt)
	if "--wake-shots" in args:   # the first night's jobs, one after another (tools/wake_shots.gd)
		var wk: Node = load("res://tools/wake_shots.gd").new()
		wk.dir = args[args.find("--wake-shots") + 1]
		add_child(wk)
	if "--keeper-film-shots" in args:   # the keeper's own body and hands, filmed (tools/keeper_films.gd)
		var kf: Node = load("res://tools/keeper_films.gd").new()
		kf.dir = args[args.find("--keeper-film-shots") + 1]
		add_child(kf)
	if "--home-film-shots" in args:   # the windows wiped, the sign, the door, the lantern and the mail, filmed (tools/home_films.gd)
		var hf: Node = load("res://tools/home_films.gd").new()
		hf.dir = args[args.find("--home-film-shots") + 1]
		add_child(hf)
	if "--qa-food" in args:   # the town's food in the hands, and its menus (tools/qa_food.gd)
		var qd: Node = load("res://tools/qa_food.gd").new()
		qd.dir = args[args.find("--qa-food") + 1]
		add_child(qd)
	if "--qa-holes" in args:   # where the world has no ground under you (tools/qa_holes.gd)
		var qh: Node = load("res://tools/qa_holes.gd").new()
		qh.out = args[args.find("--qa-holes") + 1]
		add_child(qh)
	if "--qa-edge-shots" in args:   # the far terrain up close (tools/qa_edge_shots.gd)
		var qe: Node = load("res://tools/qa_edge_shots.gd").new()
		qe.dir = args[args.find("--qa-edge-shots") + 1]
		add_child(qe)
	if "--qa-click" in args and not by_car:
		add_child(load("res://tools/qa_click.gd").new())
	if "--qa-keys" in args and not by_car:
		add_child(load("res://tools/qa_keys.gd").new())
	if "--qa-pick" in args and not by_car:
		add_child(load("res://tools/qa_pick.gd").new())
	if "--qa-walls" in args and not by_car:   # what can be used through a wall, or not from its own room
		add_child(load("res://tools/qa_walls.gd").new())
	if "--qa-voices" in args and not by_car:   # sit people down and hear them talk (tools/qa_voices.gd)
		add_child(load("res://tools/qa_voices.gd").new())
	if "--qa-input" in args and not by_car:
		add_child(load("res://tools/qa_input.gd").new())
	if "--qa-night" in args and not by_car:   # plays whole nights unattended (tools/qa_night.gd)
		add_child(load("res://tools/qa_night.gd").new())
	if "--qa-soak" in args and not by_car:
		add_child(load("res://tools/qa_soak.gd").new())
	var world := World.new(car, player)
	add_child(world)   # the road and the town, streamed in (world.gd)
	if GameState.arriving or "--arrival" in args:   # a new game: the train into Maplewood Falls first
		add_child(Arrival.new(world))
	if "--opening-shots" in args:   # pictures all through it (tools/opening_shots.gd)
		var cut: Node = load("res://tools/opening_shots.gd").new()
		cut.dir = args[args.find("--opening-shots") + 1]
		add_child(cut)
	if "--taxi-shots" in args:   # and of the map stand and the taxi after it (tools/taxi_shots.gd)
		var ride: Node = load("res://tools/taxi_shots.gd").new()
		ride.dir = args[args.find("--taxi-shots") + 1]
		add_child(ride)
	is_built = true
	built.emit()
	if "--bake-colliders" in args:
		var w := get_node("World") as World
		while w._resident == null:   # the road and the town go in the file too, with what their places add as they come into the game
			await get_tree().process_frame
		var err: Error = load("res://scripts/static_collision.gd").bake()
		print("colliders baked: %s" % error_string(err))
		get_tree().quit(1 if err else 0)
	if "--bake-town-nav" in args:   # the town's navmesh (town_nav.gd): stream the town in, bake, quit
		var w := get_node("World") as World
		while w.road == null:
			await get_tree().process_frame
		w.keep_town = true
		w._stream(World.TOWN)
		while w.town == null:
			await get_tree().process_frame
		for _k in 10:   # the shop doors swung open (DoorSwing) and every collider is in
			await get_tree().physics_frame
		var err := TownNav.bake(w.town, [w.road])
		print("town nav baked: %s" % error_string(err))
		get_tree().quit(1 if err else 0)


## The yard from Blender (build_inn_yard.py): terrain with drifts; past the fence the plowed driveway, bay and berms.
func _ground() -> void:
	if _yard == null:
		_make_yard()
		add_child(_yard)
	var g := _yard
	if "--check" in args:   # the yard inside the fence is 1.0's: the drive, tracks, bay and banks all start past it
		for mi in g.find_children("Yard_*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Yard_terrain"):
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			if box.position.z < YardFence.FZ1 and box.position.x < YardFence.FX and box.end.x > -YardFence.FX:
				CheckRun.fail("%s reaches into the fenced yard (%s)" % [mi.name, box])
				if "--title" in args:   # title_check.gd ends that run, not CheckRun
					get_tree().quit(1)


func _check_drive(drive: Driveway) -> void:
	var bad: String = await drive.check()
	if bad != "":
		CheckRun.fail("driveway: " + bad)
	var fence: String = await ($Inn/YardFence as YardFence).check()
	if fence != "":
		CheckRun.fail("yard fence: " + fence)
	if bad == "" and fence == "":
		print("driveway: ok (%d lamps, %d markers, %d hoof prints)" % [drive.lamps.size(), drive.markers, drive.hoof_prints])
	CheckRun.yard_left -= 1


func _check_trails(trails: SnowTrails) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame   # the yard's colliders are in
	var bad := trails.check($Inn.to_global(Vector3(-6.0, 0.0, 8.0)))
	if bad == "":
		bad = AnimalTracks.check($Inn.to_global(Vector3(-6.0, 0.0, 8.0)))
	if bad != "":
		CheckRun.fail("snow trails: " + bad)
	CheckRun.yard_left -= 1


func _check_dress() -> void:
	var dress := $Inn.get_node_or_null("SnowDress") as SnowDress
	var bad: String = "no SnowDress under the inn" if dress == null else await dress.check()
	if bad != "":
		CheckRun.fail("snow dress: " + bad)
	for l in get_children():
		if l is SnowLook:
			bad = l.check()
			if bad != "":
				CheckRun.fail("snow weather: " + bad)
	bad = ($Inn/Bonfire as Bonfire).check()
	if bad != "":
		CheckRun.fail("bonfire snow: " + bad)
	bad = (car.brush as CarBrush).check()
	if bad != "":
		CheckRun.fail("car snow: " + bad)
	bad = $Inn.dress.check_inside()
	if bad != "":
		CheckRun.fail("cabin inside: " + bad)
	bad = InnDress.check_outside($Inn/Model)
	if bad == "":
		bad = Birds.check_perches($Inn)
	if bad != "":
		CheckRun.fail("cabin outside: " + bad)
	bad = ($Inn/Winter as Winter).check()
	if bad != "":
		CheckRun.fail("winter: " + bad)
	else:
		print("snow dress: ok (%d dunes, %d wells, %d banks, %d track prints)" % [dress.dunes.size(), dress.wells.size(), dress.banks.size(), dress.tracks])
	CheckRun.yard_left -= 1


func _check_stars() -> void:
	var bad: String = ($ShootingStars as ShootingStars).check()
	if bad != "":
		CheckRun.fail("shooting stars: " + bad)
	else:
		print("shooting stars: ok (three wishes, none in fog, by day or without the chart)")
	bad = ($Planes as Planes).check()
	if bad != "":
		CheckRun.fail("planes: " + bad)
	else:
		print("planes: ok (%d banners, all readable from the ground)" % Planes.ADS.size())
	CheckRun.yard_left -= 1


## The Blender models (blender/upgrades.py) still carry the nodes and materials the game takes hold of by name.
func _models_missing() -> String:
	for w in [["cabin", "Item_kettle", "KettleBody", "Enamel"], ["beds", "Item_bed", "NoColCurtains", "Curtain"], ["beds", "Prop_loft", "LoftLadder", ""], ["beds", "Decor_curtains", "CurtL", "Curtain"], ["beds", "Decor_curtains", "TieL", "Valance"],
			["cabin", "Decor_clock", "ClockHour", ""], ["cabin", "Decor_clock", "ClockMin", ""], ["cabin", "Decor_clock", "ClockPendulum", ""], ["clay_parlour", "Decor_gramophone", "Record", ""],
			["clay_plant", "Item_bigplant", "NoColLeaves", ""], ["clay_fence", "Prop_fencerail", "FenceRailSnow", "FenceSnow"], ["clay_porch", "Prop_chimes", "Chime4", ""], ["clay_porch", "Decor_woodsled", "WoodSled", "PorchClay"],
			["clay_sauna", "Prop_barrelsauna", "SaunaDoor", ""], ["clay_sauna", "Prop_barrelsauna", "DoorPane", "SaunaWindowClay"], ["clay_sauna", "Prop_barrelsauna", "BackPane", "SaunaWindowClay"], ["clay_sauna", "Prop_barrelsauna", "SaunaLamp", ""], ["clay_sauna", "Prop_barrelsauna", "SaunaSmoke", ""], ["clay_sauna", "Prop_barrelsauna", "SaunaSteam", ""],
			["clay_hottub", "Prop_hottub", "TubDoor", ""], ["clay_hottub", "Prop_hottub", "TubFire", "TubFireClay"], ["clay_hottub", "Prop_hottub", "TubWater", ""], ["clay_hottub", "Prop_hottub", "TubSeat", ""], ["clay_hottub", "Prop_hottub", "TubStep", ""],
			["bits", "Item_cauldron", "Cauldron", "CabinbitsClay"], ["bits", "VinylShelf", "Shelf", "CabinbitsClay"], ["bits", "Item_opensign", "OpenSign", "CabinbitsClay"],
			["clay_rod", "Item_rod", "RodTipBend", ""], ["clay_rod", "Item_rod", "ReelKnob", ""], ["clay_rod", "Item_rod", "RodCork", "RodClay"], ["clay_fish", "Fish_perch", "Fish_perchBody", "FishClay"], ["clay_fish", "Fish_sturgeon", "Fish_sturgeonMouth", ""], ["clay_soup", "Item_bowl", "SoupTop", "Soup"], ["clay_soup", "Item_bowl", "Spoon", ""], ["clay_soup", "Item_spoon", "Spoonful", "Soup"], ["furniture", "Item_loveseat", "LSBody", "Fabric"], ["cabin", "Decor_washstand", "WashDrawer", ""], ["cabin", "Decor_checkIn", "CheckInPlunger", ""]]:
		var lib: Node = (load("res://assets/models/" + (w[0] + ".glb" if w[0].begins_with("clay_") else InnDress.CLAY.get(w[0], w[0] + ".gltf"))) as PackedScene).instantiate()
		var item := lib.find_child(w[1], true, false)
		var part := item.find_child(w[2], true, false) if item else null
		var ok: bool = part != null and (w[3] == "" or part is MeshInstance3D and range((part as MeshInstance3D).mesh.get_surface_count()).any(func(i): return InnDress.mat_name(part, i) == w[3]))
		lib.free()
		if not ok:
			return "%s lost its %s %s" % [w[1], w[2], w[3]]
	return ""


## Graphics pass 2: sill and lintel snow on all three windows, the curtains' draught, icicle drips, snow puffs off the pines.
func _check_pass2() -> void:
	for i in 4:
		await get_tree().physics_frame
	var bad := ""
	var inn := $Inn as Node3D
	var sills := inn.find_children("WinSnowSill", "Node3D", true, false).size()
	var heads := inn.find_children("WinSnowHead", "Node3D", true, false).size()
	if sills != 3 or heads != 3:
		bad = "window snow: %d sills, %d lintels (want 3 and 3)" % [sills, heads]
	if bad == "":
		bad = inn.dress.window_blocked()
	if bad == "":
		bad = _models_missing()
	if bad == "":
		bad = _yard.get_script().check_slices()
	var stir: CurtainStir = inn.dress.stir
	if bad == "" and (stir == null or stir.mats.size() != 2 or stir.door == null):   # the cloth and its darker hem, shared by the windows and the bed
		bad = "the curtains have no draught shader or no door to watch"
	if bad == "":
		var open := stir.door.hinge.rotation.y
		stir.door.hinge.rotation.y = open + 1.0   # the door swings wide in one frame
		stir._process(0.016)
		if absf(stir._v) < 0.1:
			bad = "opening the door did not stir the curtains"
		stir.door.hinge.rotation.y = open
		stir._last = open
		stir._v = 0.0
		stir.draught = 0.0
	var drips := inn.find_child("IcicleDrips", true, false) as IcicleDrips
	if bad == "" and (drips == null or drips.drippers.is_empty()):
		bad = "no icicle near a warm spot is dripping"
	if bad == "":
		var d: Dictionary = drips.drippers[0]
		d.state = 2
		d.v = 3.0
		d.bead.visible = true
		d.bead.global_position = d.tip
		for k in 400:
			drips._process(0.02)
		if drips.landed < 1 or d.floor_y > d.tip.y - 0.3:
			bad = "an icicle drop never landed (landed %d, floor %.2f, tip %.2f)" % [drips.landed, d.floor_y, d.tip.y]
	var pp := inn.find_child("PinePuffs", true, false) as PinePuffs
	if bad == "" and (pp == null or pp.trees.is_empty()):
		bad = "the forest has no snow puffs"
	if bad == "":
		pp.shake(0)
		if pp.fired != 1 or not (pp._pool[0].emitting or pp._pool[pp.POOL - 1].emitting):
			bad = "a gust did not shake snow off a pine"
	var fo := inn.find_child("Forest", true, false) as Forest
	if bad == "" and fo and fo.settled < fo.decor.size():   # the woods stand on the yard's terrain, not at y 0 under it
		bad = "the forest set %d of %d trees and shrubs on the ground" % [fo.settled, fo.decor.size() + fo.shrubs.size()]
	if bad == "" and fo and not fo.decor.any(func(t): return t.y > 0.2):
		bad = "no tree in the woods was lifted onto rising ground (all still at y 0)"
	if bad == "":
		for tune: PerfTune in get_children().filter(func(n): return n is PerfTune):
			while tune.batched == null or not tune.batched._done:
				await get_tree().process_frame
			bad = tune.batched.check()
	if bad != "":
		CheckRun.fail("graphics pass 2: " + bad)
	CheckRun.yard_left -= 1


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

