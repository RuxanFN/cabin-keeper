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
		_hud.show_prompt("")
		_hud.toggle_ui(true)
		await _snap(at + "hidden")
		_hud.toggle_ui(false)
	get_tree().quit()
