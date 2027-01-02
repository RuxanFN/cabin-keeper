extends Node3D
## The spike's street: bakes the navmesh, then a car brings a guest who parks and walks into the inn.
## Run with `-- --check` (see README.md) to quit with exit code 0 once the guest is inside, or 1 if they never get there.

const CAR := preload("res://scenes/car.tscn")
const PERSON := preload("res://scenes/person.tscn")
const CHECK_TIMEOUT := 900.0   # the whole inn chain, one more check each port PR, and about a second per Tripo person
const BAYS := [-11.0, -5.5, 0.0, 5.5, 11.0]   ## bay centres along the street (x)
const MAX_GUEST_CARS := 3

var _taken := {}            ## bay x -> the guest car parked (or arriving) there
var _arrivals: Array = []   ## bays where a guest got inside, for --check
var _departed := 0
var _inn_done := false   ## the inn checks (use, rooms, player, guests) have all passed
var _check := "--check" in OS.get_cmdline_user_args()
var zone := false   ## set by world.gd when the street is streamed in at the end of the mountain road: just the town, no checks or guests yet
@onready var nav: NavigationRegion3D = get_node_or_null("Nav")   ## (streamed in as a zone, the street's pieces come after this)
@onready var inn: Node3D = get_node_or_null("Nav/Inn")


## world.gd calls this on its worker thread, before the town enters the tree: the street's inn becomes the cabin's shell
## only (porch, walls, door, with colliders), not a second playable inn with its own fire, cat and kitchen.
## shortcut: the town's inn is the spike's stand-in; Christian's town inn (phase 4) replaces it.
func prepare_zone() -> void:
	var stand_in := $Nav/Inn
	stand_in.set_script(preload("res://scripts/static_collision.gd"))
	for c in stand_in.get_node("Model").get_children():
		if String(c.name) not in ["Cabin_shell", "Cabin_porch", "Item_door"]:
			stand_in.get_node("Model").remove_child(c)
			c.free()
	(stand_in.get_node("Model/Cabin_shell") as Node).set_meta("solid_box", true)   # its trimesh took Jolt 63 ms to build; nobody goes in yet


func _ready() -> void:
	if zone:
		return   # shortcut: the streamed-in town has no guest cars yet (car.gd and the bays assume the street at the origin); the town PRs add them
	var a := OS.get_cmdline_user_args()
	if "--drive-lab" in a:   # tools/drive_lab.gd: the car's handling in numbers
		get_tree().get_first_node_in_group("player").process_mode = Node.PROCESS_MODE_DISABLED
		load("res://tools/drive_lab.gd").new().run(self)
		return
	if "--road" in a or "--inn" in a or "--world" in a:   # these start in the seamless world, whose root is the mountain inn
		get_tree().change_scene_to_file.call_deferred("res://scenes/mountain_inn.tscn")
		return
	inn.add_child(ToolSpots.new())   # the axe and shovel (port PR 3)
	var chopping := Chopping.new()   # woodpile and block (port PR 5); the yard pines stand on the street here, so none
	chopping.yard = false
	chopping.name = "Chopping"
	inn.add_child(chopping)
	nav.navigation_mesh.geometry_collision_mask = 0xFFFFFFFF & ~Fire.DOOR_BLOCK   # the shut front door stops the keeper only, never the paths guests plan
	nav.bake_navigation_mesh(false)
	if nav.navigation_mesh.get_polygon_count() == 0:
		push_error("The navmesh baked empty: guests cannot walk")
	if _check:
		_check_shop()
		_check_player_walks_in()
		get_tree().create_timer(CHECK_TIMEOUT, true, false, true).timeout.connect(func():   # real seconds: the sky check runs at time_scale 120
			push_error("CHECK FAILED: the guest never got inside the inn")
			get_tree().quit(1))
	var args := OS.get_cmdline_user_args()
	if "--shots" in args:
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		add_child(shots)
	_guest_loop()


## Guests keep coming: a car every 10-16 s (4 s in --check) into a free bay, up to three at once.
func _guest_loop() -> void:
	await get_tree().create_timer(1.5).timeout
	while is_inside_tree():
		if get_tree().get_nodes_in_group("guest_cars").size() < MAX_GUEST_CARS:
			send_guest()
		await get_tree().create_timer(4.0 if _check else randf_range(10.0, 16.0)).timeout


func _free_bay() -> float:
	var free: Array = BAYS.filter(func(x):
		return not _taken.has(x) and not get_tree().get_nodes_in_group("player_car").any(func(c): return absf(c.global_position.x - x) < 3.5 and c.global_position.z > 0.5 and c.global_position.z < 4.5))
	return NAN if free.is_empty() else free.pick_random()


func send_guest() -> void:
	var x := _free_bay()
	if is_nan(x):
		return
	var car := CAR.instantiate()
	car.bay = Vector3(x, 0, 2.25)
	car.add_to_group("guest_cars")
	_taken[x] = car
	add_child(car)
	car.parked.connect(_on_parked.bind(x))
	car.departed.connect(func(_c):
		_taken.erase(x)
		_departed += 1
		_try_finish())


func _on_parked(car: Node3D, x: float) -> void:
	print("car parked in bay %.1f at %.1f s" % [x, Time.get_ticks_msec() / 1000.0])
	if _check:   # a guest car is solid: a ray from above must hit it
		await get_tree().physics_frame
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(car.global_position + Vector3(0, 5, 0), car.global_position + Vector3(0, 0.3, 0)))
		if hit.is_empty() or hit.collider != car:
			push_error("CHECK FAILED: the parked guest car has no collider (hit %s, car %s at %s)" % [hit, car, car.global_position])
			get_tree().quit(1)
			return
	var p := PERSON.instantiate()
	add_child(p)
	p.global_position = car.driver_out()
	p.walk_to(inn.inside())
	p.arrived.connect(_on_arrived.bind(p, car, x))


func _on_arrived(p: Node3D, car: Node3D, x: float) -> void:
	var miss := p.global_position.distance_to(inn.inside())
	print("guest arrived at %.1f s, %.2f m from the spot inside the inn" % [Time.get_ticks_msec() / 1000.0, miss])
	if _check and miss >= 1.0:
		push_error("CHECK FAILED: the guest stopped %.2f m short" % miss)
		get_tree().quit(1)
		return
	_arrivals.append(x)
	p.queue_free()   # inside now; the inn has no interior yet
	await get_tree().create_timer(2.0 if _check else 20.0).timeout
	if is_instance_valid(car):
		car.depart()
	_try_finish()


## --check passes once two guests have got inside from different bays and a car has driven away again.
func _try_finish() -> void:
	if _check and _inn_done and _arrivals.size() >= 2 and _arrivals[0] != _arrivals[1] and _departed >= 1:
		if not CheckRun.failures.is_empty():   # what watched along meanwhile (ArmWatch)
			return _use_fail("\n  - ".join(CheckRun.failures))
		print("CHECK OK")
		get_tree().quit(0)


## --check: the save and settings files (GameState.self_check), then buying in the shop takes the coins and is saved
## (to a scratch file: under --check GameState never touches a real save).
func _check_shop() -> void:
	var fail := GameState.self_check()
	if fail != "":
		push_error("CHECK FAILED: " + fail)
		get_tree().quit(1)
		return
	print("save, version and settings check ok")
	var ck := CheckKeys.new()
	add_child(ck)
	fail = ck.base()
	ck.queue_free()
	if fail != "":
		push_error("CHECK FAILED: keys: " + fail)
		get_tree().quit(1)
		return
	print("keys and controller check ok")
	GameState.g = GameState.fresh_game()
	GameState.g.coins = 10
	var hud := get_tree().get_first_node_in_group("hud")
	var items: Array = $Nav/Shop.ITEMS
	hud.open_shop("General Store", items)
	hud._buy("General Store", items[0])    # 5 coins: bought
	hud._buy("General Store", items[2])    # 15 coins: too dear
	await get_tree().process_frame
	var on := get_viewport().gui_get_focus_owner()
	var focus_ok: bool = on is BuyBtn and hud._shop.is_ancestor_of(on)   # the rebuilt list keeps keyboard focus
	hud.close_shop()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	if GameState.g.coins != 5 or GameState.g.up != {"firewood": 1} or saved == null or int(saved.g.coins) != 5 or not focus_ok:
		push_error("CHECK FAILED: shop purchase came out as %d coins, %s, focus kept: %s" % [GameState.g.coins, GameState.g.up, focus_ok])
		get_tree().quit(1)
	else:
		print("shop check ok")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## --check: the keeper can walk from the sidewalk up the porch and through the inn's door (step-up, door swing, colliders).
func _check_player_walks_in() -> void:
	var player: Node3D = $Player
	inn.get_node("Fire").set_door(true)   # the door is shut by default now (port PR 5): open it for the walk
	player.global_position = Vector3(-11, 0.4, 9.8)   # on the sidewalk, past the parking lane (build_town.py PK: kerb at 8.4)
	player.rotation.y = PI   # facing +Z, at the inn's front door
	Input.action_press("forward")
	await get_tree().create_timer(7.0).timeout
	Input.action_release("forward")
	var door_z := inn.to_global(Vector3(2, 0, 3.08)).z
	if player.global_position.z < door_z + 0.6:
		push_error("CHECK FAILED: the keeper got stuck at %s (door at z %.2f)" % [player.global_position, door_z])
		get_tree().quit(1)
	else:
		print("walk-in check ok, keeper at %s" % player.global_position)
		await _check_inn_use()


## The prompt the player would see at `at` (what _pick_target would offer), and the node offering it.
func _offer(player: Node3D, at: Vector3) -> Array:
	player.global_position = at
	for n in get_tree().get_nodes_in_group("interactables"):
		var t: String = n.prompt_for(player)
		if t != "":
			return [t, n]
	return ["", null]


## --check: E at a dining chair sits the keeper down and again stands them up; the hearth is check_fire.gd.
func _check_inn_use() -> void:
	var player: Node = $Player
	if CheckRun.only() in [PackedStringArray(["treats"]), PackedStringArray(["cocoa"]), PackedStringArray(["player"]), PackedStringArray(["guests"]),
			PackedStringArray(["cat"]), PackedStringArray(["upgrades"]), PackedStringArray(["hot_tub"]), PackedStringArray(["decor"]), PackedStringArray(["fire"]), PackedStringArray(["notebook"]), PackedStringArray(["tutorial"]), PackedStringArray(["car"]), PackedStringArray(["sky"]), PackedStringArray(["keys"]), PackedStringArray(["wardrobe"]), PackedStringArray(["audio"]), PackedStringArray(["photo"]), PackedStringArray(["story_nights"]), PackedStringArray(["blizzard"]), PackedStringArray(["nightflow"]), PackedStringArray(["outbuildings"]), PackedStringArray(["paper"]), PackedStringArray(["pond"]), PackedStringArray(["vinyl"]), PackedStringArray(["snow"]), PackedStringArray(["cheats"]), PackedStringArray(["cellar"]), PackedStringArray(["tip_jar"]), PackedStringArray(["golden_guest"]), PackedStringArray(["fireworks"]), PackedStringArray(["yard"]), PackedStringArray(["cooking"]), PackedStringArray(["story"]), PackedStringArray(["quests"]), PackedStringArray(["visitors"])]:   # quick retries: only one, not the whole chain
		var one: Node = load("res://scripts/check_%s.gd" % CheckRun.only()[0]).new()
		var car := CheckRun.only()[0] == "car"
		if car:
			player.process_mode = Node.PROCESS_MODE_DISABLED   # it presses W/A/S
		var why: String = await one.run(self) if car or CheckRun.only()[0] == "sky" else await one.run(self, player) if CheckRun.only()[0] in ["audio", "snow"] else await one.run(self, player, inn)
		if why != "":
			return _use_fail(why)
		if not CheckRun.failures.is_empty():   # what watched along meanwhile (ArmWatch)
			return _use_fail("\n  - ".join(CheckRun.failures))
		print("CHECK OK (only %s)" % CheckRun.only()[0])
		return get_tree().quit(0)
	var chair := inn.to_global(Vector3(-2.5, 0.0, 0.93))
	var o := _offer(player, chair + Vector3(0, 0.1, -0.4))
	if o[0] != "E: sit down":
		return _use_fail("no sit prompt at the chair (got '%s')" % o[0])
	o[1].interact(player)
	await get_tree().physics_frame
	if not player.seated or player.eye_now > 1.3 or player.global_position.distance_to(chair) > 0.3:
		return _use_fail("sitting put the keeper at %s, eye %.2f" % [player.global_position, player.eye_now])
	if _offer(player, player.global_position)[0] != "E: stand up":
		return _use_fail("no stand-up prompt while seated")
	o[1].interact(player)
	if player.seated or player.global_position.distance_to(chair + Vector3(0, 0.1, -0.4)) > 0.1 or player.eye_now < 1.5:
		return _use_fail("standing up left the keeper at %s" % player.global_position)
	print("inn use check ok")
	var rooms := InnRooms.check(inn, nav.get_navigation_map())
	if rooms != "":
		return _use_fail(rooms)
	print("inn rooms check ok")
	var bad: String = await load("res://scripts/check_player.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("player check ok")
	bad = await load("res://scripts/check_keys.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("controller play check ok")
	bad = load("res://scripts/check_liquids.gd").new().run()
	if bad != "":
		return _use_fail(bad)
	print("liquids check ok")
	bad = load("res://scripts/check_swing.gd").new().run(get_tree())
	if bad != "":
		return _use_fail(bad)
	print("swings check ok")
	bad = await load("res://scripts/check_cooking.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("cooking check ok")
	bad = await load("res://scripts/check_cocoa.gd").new().run(self, player, inn)   # port PR 8
	if bad != "":
		return _use_fail(bad)
	print("cocoa check ok")
	bad = await load("res://scripts/check_treats.gd").new().run(self, player, inn)   # skillet, bread, toast, pie, coffee
	if bad != "":
		return _use_fail(bad)
	print("treats check ok")
	bad = await load("res://scripts/check_cellar.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("cellar check ok")
	bad = await load("res://scripts/check_tip_jar.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("tip jar check ok")
	bad = await load("res://scripts/check_golden_guest.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("golden guest check ok")
	bad = await load("res://scripts/check_fireworks.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("fireworks check ok")
	bad = await load("res://scripts/check_upgrades.gd").new().run(self, player, inn)   # port PR 10
	if bad != "":
		return _use_fail(bad)
	print("upgrades check ok")
	bad = await load("res://scripts/check_paper.gd").new().run(self, player, inn)   # the pixel UI's paper panels (PR 3)
	if bad != "":
		return _use_fail(bad)
	print("paper panels check ok")
	bad = await load("res://scripts/check_cheats.gd").new().run(self, player, inn)   # the F9 cheats and the free camera
	if bad != "":
		return _use_fail(bad)
	print("cheats check ok")
	bad = await load("res://scripts/check_outbuildings.gd").new().run(self, player, inn)   # port PR 17
	if bad != "":
		return _use_fail(bad)
	print("outbuildings check ok")
	bad = await load("res://scripts/check_hot_tub.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	print("hot tub check ok")
	bad = await load("res://scripts/check_decor.gd").new().run(self, player, inn)   # port PR 19
	if bad != "":
		return _use_fail(bad)
	print("decor check ok")
	bad = await load("res://scripts/check_cat.gd").new().run(self, player, inn)   # port PR 11
	if bad != "":
		return _use_fail(bad)
	print("cat check ok")
	bad = await load("res://scripts/check_guests.gd").new().run(self, player, inn)   # port PR 6
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_visitors.gd").new().run(self, player, inn)   # port PR 14
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_quests.gd").new().run(self, player, inn)   # port PR 12
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_story.gd").new().run(self, player, inn)   # port PR 13
	if bad != "":
		return _use_fail(bad)
	print("story check ok")
	bad = await load("res://scripts/check_notebook.gd").new().run(self, player, inn)   # port PR 18
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_wardrobe.gd").new().run(self, player, inn)   # 2.0: the wardrobe
	if bad != "":
		return _use_fail(bad)
	print("wardrobe check ok")
	bad = await load("res://scripts/check_photo.gd").new().run(self, player, inn)   # 2.0: photo mode and the album
	if bad != "":
		return _use_fail(bad)
	print("photo check ok")
	bad = await load("res://scripts/check_fire.gd").new().run(self, player, inn)
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_pond.gd").new().run(self, player, inn)   # port PR 16
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_yard.gd").new().run(self, player, inn)   # port PR 15
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_snow.gd").new().run(self, player)
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_tutorial.gd").new().run(self, player, inn)   # port PR 20
	if bad != "":
		return _use_fail(bad)
	print("tutorial check ok")
	bad = await load("res://scripts/check_nightflow.gd").new().run(self, player, inn)   # port PR 9
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_story_nights.gd").new().run(self, player, inn)   # baking night and the power cut
	if bad != "":
		return _use_fail(bad)
	print("story nights check ok")
	bad = await load("res://scripts/check_blizzard.gd").new().run(self, player, inn)   # the harsh blizzard and its lost traveler
	if bad != "":
		return _use_fail(bad)
	print("blizzard check ok")
	bad = await load("res://scripts/check_audio.gd").new().run(self, player)   # port PR 22
	if bad != "":
		return _use_fail(bad)
	bad = await load("res://scripts/check_vinyl.gd").new().run(self, player, inn)   # the record shelf
	if bad != "":
		return _use_fail(bad)
	print("vinyl check ok")
	bad = await load("res://scripts/check_sky.gd").new().run(self)
	if bad != "":
		return _use_fail(bad)
	player.process_mode = Node.PROCESS_MODE_DISABLED   # the car check presses W/A/S
	bad = await load("res://scripts/check_car.gd").new().run(self)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	if bad != "":
		return _use_fail(bad)
	_inn_done = true   # all inn checks passed (the sky check runs last: it speeds time up)
	_try_finish()


func _use_fail(why: String) -> void:
	push_error("CHECK FAILED: " + why)
	get_tree().quit(1)
