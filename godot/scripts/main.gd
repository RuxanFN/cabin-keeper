extends Node3D
## The spike's street: bakes the navmesh, then a car brings a guest who parks and walks into the inn.
## Run with `-- --check` (see README.md) to quit with exit code 0 once the guest is inside, or 1 if they never get there.

const CAR := preload("res://scenes/car.tscn")
const DRIVE_CAR := preload("res://scenes/drive_car.tscn")
const PERSON := preload("res://scenes/person.tscn")
const CHECK_TIMEOUT := 90.0
const OUTFITS := [
	{"coat": Color("#3D5A80"), "scarf": Color("#C0392B"), "hat": "Hat_beanie", "hat_color": Color("#8E3B35"),
		"hair": "Hair_short", "hair_color": Color("#5A3720"), "skin": Color("#E0AC85"), "pants": Color("#3B3A4A")},
	{"coat": Color("#7A4E2D"), "scarf": Color("#E2C28A"), "hat": "Hat_earflap", "hat_color": Color("#4F6B5A"),
		"hair": "Hair_long", "hair_color": Color("#2B1D1A"), "skin": Color("#A8724F"), "pants": Color("#2E2A28")},
]

var _check := "--check" in OS.get_cmdline_user_args()
@onready var nav: NavigationRegion3D = $Nav
@onready var inn: Node3D = $Nav/Inn


func _ready() -> void:
	if GameState.trip_from == "" and ("--road" in OS.get_cmdline_user_args() or "--inn" in OS.get_cmdline_user_args()):   # `-- --road` / `-- --inn` start there instead
		get_tree().change_scene_to_file.call_deferred("res://scenes/mountain_road.tscn" if "--road" in OS.get_cmdline_user_args() else "res://scenes/mountain_inn.tscn")
		return
	nav.bake_navigation_mesh(false)
	if nav.navigation_mesh.get_polygon_count() == 0:
		push_error("The navmesh baked empty: guests cannot walk")
	var by_car := GameState.trip_from == "road"
	GameState.trip_from = ""
	if by_car:
		_arrive_by_car()
		return
	if _check:
		_check_shop()
		_check_player_walks_in()
		get_tree().create_timer(CHECK_TIMEOUT).timeout.connect(func():
			push_error("CHECK FAILED: the guest never got inside the inn")
			get_tree().quit(1))
	var args := OS.get_cmdline_user_args()
	if "--shots" in args:
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		add_child(shots)
	await get_tree().create_timer(1.5).timeout
	send_guest()


func send_guest() -> void:
	var car := CAR.instantiate()
	add_child(car)
	car.parked.connect(_on_parked)


func _on_parked(car: Node3D) -> void:
	print("car parked at %.1f s" % (Time.get_ticks_msec() / 1000.0))
	var p := PERSON.instantiate()
	add_child(p)
	p.global_position = car.driver_out()
	p.dress(OUTFITS.pick_random())
	p.walk_to(inn.inside())
	p.arrived.connect(_on_arrived.bind(p))


func _on_arrived(p: Node3D) -> void:
	var miss := p.global_position.distance_to(inn.inside())
	print("guest arrived at %.1f s, %.2f m from the spot inside the inn" % [Time.get_ticks_msec() / 1000.0, miss])
	if _check:
		if miss < 1.0:
			print("CHECK OK")
			get_tree().quit(0)
		else:
			push_error("CHECK FAILED: the guest stopped %.2f m short" % miss)
			get_tree().quit(1)


## --check: buying in the shop takes the coins and is saved (to a scratch file, so a real save is never touched).
func _check_shop() -> void:
	GameState.save_path = "user://check-save.json"
	GameState.coins = 10
	GameState.bought = []
	var hud := get_tree().get_first_node_in_group("hud")
	var items: Array = $Nav/Shop.ITEMS
	hud.open_shop("General Store", items)
	hud._buy("General Store", items[0])    # 5 coins: bought
	hud._buy("General Store", items[2])    # 15 coins: too dear
	await get_tree().process_frame
	var focus_ok: bool = get_viewport().gui_get_focus_owner() == hud._shop.get_child(1)   # the rebuilt list keeps keyboard focus
	hud.close_shop()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	if GameState.coins != 5 or GameState.bought != ["firewood"] or saved == null or int(saved.coins) != 5 or not focus_ok:
		push_error("CHECK FAILED: shop purchase came out as %d coins, %s, focus kept: %s" % [GameState.coins, GameState.bought, focus_ok])
		get_tree().quit(1)
	else:
		print("shop check ok")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## --check: the keeper can walk from the sidewalk up the porch and through the inn's door (step-up, door swing, colliders).
func _check_player_walks_in() -> void:
	var player: Node3D = $Player
	player.global_position = Vector3(-11, 0.4, 4.6)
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


## Driven in from the mountain road: the wagon parks in the bay by the curb facing the way home, the keeper stands at its door.
## F at the west end of the street drives back up (the road scene parks the car at its far bay).
func _arrive_by_car() -> void:
	var car: VehicleBody3D = DRIVE_CAR.instantiate()
	add_child(car)
	car.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.45, 2.25))   # nose toward -X, the road home
	car.trips = [{"to": "road", "at": Vector3(-17, 0, 2.0)}]
	car.trip.connect(func(_dest): GameState.travel("res://scenes/mountain_road.tscn", "town"))
	$Player.global_position = Vector3(0, 0.3, 4.4)
	$Player.look_at_from_position($Player.global_position, Vector3(0, 0.3, 2.25), Vector3.UP)
	if _check:
		await get_tree().create_timer(2.5).timeout
		var ok: bool = car.global_position.distance_to(Vector3(0, 0.1, 2.25)) < 1.5 and car.global_position.y > -0.2 and not car.driving
		if ok:
			print("CHECK OK: drove from the mountain road into town, the wagon is parked in the bay")
			get_tree().quit(0)
		else:
			push_error("CHECK FAILED: the wagon is at %s after the drive into town" % car.global_position)
			get_tree().quit(1)
