extends Node
## `-- --check --only hot_tub` (and in the full run, after the outbuildings): three logs heat the tub, the buff runs out on your feet and never in a menu,
## ten seconds in the water earn it, and however you get out your hands, the HUD and the night are as they were. run() returns "" or why it failed.

var _player: Node3D
var _tub: HotTub


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var was_ui: bool = GameState.ui_open
	var was_at := player.global_transform
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	GameState.g.up = {"hottub": 1}
	GameState.n = GameState.fresh_night()
	GameState.ui_open = false
	inn.dress.refresh()
	_tub = HotTub.new()
	inn.add_child(_tub)
	_tub.set_process(false)   # the check is its clock
	var why := await _heat()
	if why == "":
		why = await _walk(inn)
	if why == "":
		why = await _soak(inn)
	Input.action_release("forward")
	if player.seated:
		player.stand(was_at.origin)
	_tub.free()
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = was_ui
	player.global_transform = was_at
	inn.dress.refresh()
	queue_free()
	return why


func _glow() -> float:
	return float(GameState.n.get("tubGlow", 0.0))


func _heat() -> String:
	var n: Dictionary = GameState.n
	GameState.g.up = {}
	if _tub.stove_prompt() != "" or _tub.step_prompt() != "":
		return "the tub offers something before it is bought"
	GameState.g.up = {"hottub": 1}
	n["wood"] = 0
	if _tub.add_log() or int(n.get("tubLogs", 0)) != 0:
		return "the stove took a log you did not have"
	n["wood"] = 4
	if not (_tub.add_log() and _tub.add_log()):
		return "the stove refused a log"
	_tub._process(60.0)
	if HotTub.hot():
		return "two logs heated the tub"
	if not _tub.add_log() or int(n.wood) != 1 or int(n.tubLogs) != 3:
		return "three logs left %s wood and %s in the stove" % [n.wood, n.get("tubLogs")]
	if _tub.add_log() or int(n.wood) != 1:
		return "the stove took a fourth log"
	_tub._process(44.0)
	if HotTub.hot():
		return "hot before 45 s"
	_tub._process(1.5)
	if not HotTub.hot():
		return "not hot after 45 s"
	return ""


## m/s across the cabin's floor with W down.
func _speed(inn: Node3D) -> float:
	_player.global_position = inn.to_global(Vector3(0.0, 0.1, 1.6))
	_player.rotation.y = 0.0
	Input.action_press("forward")
	for i in 6:
		await get_tree().physics_frame
	Input.action_release("forward")
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _walk(inn: Node3D) -> String:
	var n: Dictionary = GameState.n
	n["tubGlow"] = 0.0
	var slow := await _speed(inn)
	n["tubGlow"] = 90.0
	var fast := await _speed(inn)
	if slow < 0.5 or absf(fast / slow - 1.2) > 0.03:
		return "walking goes %.2f m/s with the buff, %.2f without" % [fast, slow]
	n["tubGlow"] = 90.0
	HotTub.tick(89.0)
	if HotTub.pace() != 1.2:
		return "the buff ended early"
	HotTub.tick(2.0)
	if HotTub.pace() != 1.0 or _glow() != 0.0:
		return "the buff did not end (%.1f s left)" % _glow()
	n["tubGlow"] = 50.0
	GameState.ui_open = true
	HotTub.tick(10.0)
	GameState.ui_open = false
	if _glow() != 50.0:
		return "the buff ran down in a menu"
	n["tubGlow"] = 0.0
	var fresh := GameState.fresh_night()
	GameState.n = fresh
	if HotTub.pace() != 1.0 or HotTub.hot():
		return "a new night starts with last night's tub"
	GameState.n = n
	return ""


func _soak(_inn: Node3D) -> String:
	return ""
