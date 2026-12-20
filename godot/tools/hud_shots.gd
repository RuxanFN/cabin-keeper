extends Node
## Dev helper: `godot --path godot --resolution 2560x1440 -- --inn --hud-shots <dir>` saves every HUD state over the dim
## cabin and over bright snow. Added by Hud when the flag is given.

var dir := ""
var _hud: Node
var _player: Node3D
var _inn: Node3D


func _snap(name: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)
	run.call_deferred()


## Stand the keeper in the dim cabin by night, or out on the snow by day.
func _go(snowy: bool) -> void:
	NightClock.hold = 13.0 if snowy else 22.0
	_player.global_position = _inn.to_global(Vector3(1.2, 0.1, 5.6) if snowy else Vector3(0.6, 0.1, 1.4))
	_player.rotation.y = PI if snowy else 0.0
	_player.cam.rotation.x = -0.32 if snowy else -0.12
	for i in 90:
		await get_tree().process_frame


func run() -> void:
	await get_tree().create_timer(3.0).timeout
	_hud = get_parent()
	_player = get_tree().get_first_node_in_group("player")
	_inn = get_tree().current_scene.get_node_or_null("Inn")
	var args := OS.get_cmdline_user_args()
	if "--text" in args:   # 0 Normal, 1 Large, 2 Largest
		GameState.settings["text"] = int(args[args.find("--text") + 1])
		PixelUi.refresh()
	if "--car" in args:   # the chase view's HUD on the road (the bars are fed by hand: no car is driven)
		await _car()
		return
	GameState.g["tutDone"] = true
	GameState.g["coins"] = 120
	GameState.g["night"] = 1
	for t in get_tree().get_nodes_in_group("tutorial"):
		t.set_process(false)
		if t.get("_card"):
			t._card.visible = false
	_player.set_physics_process(false)
	GameState.g["hasAxe"] = true
	GameState.g["hasShovel"] = true
	GameState.g["hasRod"] = true
	GameState.n["lantern"] = true
	GameState.n["wood"] = 3
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	for snowy in [false, true]:
		var at := "snow_" if snowy else "dark_"
		await _go(snowy)
		GameState.n["fire"] = 70.0
		GameState.n["cabin"] = 70.0
		GameState.n["body"] = 80.0
		_hud.set_process(true)
		_player.set_process(false)   # no usable under the crosshair to fight the prompt set here
		_hud.show_prompt("E: feed the fire  (1 firewood)")
		await _snap(at + "normal")
		GameState.n["fire"] = 15.0
		GameState.n["body"] = 20.0
		GameState.n["cabin"] = 25.0
		_hud.show_prompt("Your hands are full")
		await _snap(at + "low", 50)
		await _states(at)
		_hud.show_prompt("")
		_hud.toggle_ui(true)
		await _snap(at + "hidden")
		_hud.toggle_ui(false)
	get_tree().quit()


## Warnings, the HOLD prompt with the shovel bar, the cat's bar, a guest's card.
func _states(at: String) -> void:
	GameState.n["fire"] = 15.0
	GameState.n["drift"] = 1.0
	GameState.n["doorOpen"] = true
	_hud.show_prompt("E: Hold")
	var bar := get_tree().get_first_node_in_group("shovel_bar") as ShovelBar
	if bar:
		bar.want = true
		bar.set_state("porch", 0.62, true)
		bar.bump(0.08, "")
	await _snap(at + "warn_hold", 20)
	if bar:
		bar.want = false
	GameState.n["drift"] = 0.0
	GameState.n["doorOpen"] = false
	_hud.show_prompt("")
	var cat := get_tree().get_nodes_in_group("player")[0].get_tree().root.find_children("*", "CatMeter", true, false)
	if cat.size() > 0:
		cat[0].visible = true
		cat[0].set_fill(0.6)
	await _snap(at + "cat", 10)
	if cat.size() > 0:
		cat[0].visible = false
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var card: HudGuestCard = null
	for c in _hud._parts.get_children():
		if c is HudGuestCard:
			card = c
	if mgr and not mgr.guests.is_empty() and card:
		var g: Guest = mgr.guests[0]
		g.state = "sitting"
		card.set_process(false)
		card._build(g)
		card.visible = true
		await get_tree().process_frame
		card.reset_size()
		var p := PixelUi.px()
		var vp := get_viewport().get_visible_rect().size
		card.position = Vector2(vp.x - card.size.x - 6 * p, roundf((vp.y - card.size.y) * 0.4 / p) * p)
		await _snap(at + "guest", 5)
		card.visible = false
		card.set_process(true)


func _car() -> void:
	GameState.g["tutDone"] = true
	_hud = get_parent()
	for low in [false, true]:
		_hud.drive_chase = true
		var bars: HudBars = _hud._car_bars
		bars.set_process(false)
		for i in 40:
			await get_tree().process_frame
			bars._paint(HudBars.CAR_ROWS[0], 12.0 if low else 70.0, "Low" if low else "¾", low, 0.5)
			bars._paint(HudBars.CAR_ROWS[1], 62.0, "50 mph", false, 0.5)
		await _snap("car_low" if low else "car", 1)
	get_tree().quit()
