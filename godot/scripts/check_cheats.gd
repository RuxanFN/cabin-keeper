extends Node
## `--check` for the cheat screen: every upgrade and every gift show their props in the inn (and go again), the frost cheat frosts
## the panes, the pot comes out hot, and the free camera takes over the view, flies, and hands it back. Called by main.gd;
## run() returns "" or why it failed. It puts the keeper's game and night back as it found them.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g.duplicate(true)
	var keep_n: Dictionary = GameState.n.duplicate(true)
	var ch := Cheats.new()
	host.add_child(ch)
	await get_tree().process_frame
	var why := await _run(ch, player, inn)
	if ch._fly != null:
		ch._land()
	ch.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	inn.dress.refresh()
	queue_free()
	return why


func _shown(inn: Node3D) -> int:
	return inn.dress._gated.filter(func(x): return x.node.visible).size()


func _run(ch: Cheats, player: Node3D, inn: Node3D) -> String:
	ch._press("none")
	var bare := _shown(inn)
	ch._press("all")
	if _shown(inn) <= bare:
		return "unlocking every upgrade showed no new props (%d before, %d after)" % [bare, _shown(inn)]
	ch._press("none")
	if _shown(inn) != bare:
		return "removing upgrades left %d props up (%d before)" % [_shown(inn), bare]
	ch._press("gifts")
	if GameState.g.gifts.size() != 8 or _shown(inn) <= bare:
		return "every gift gave %d gifts and %d props (%d bare)" % [GameState.g.gifts.size(), _shown(inn), bare]
	GameState.n["readyT"] = 500.0
	ch._press("soup")
	if GameState.n.pot != "ready" or float(GameState.n.readyT) != 0.0:
		return "the cheat pot is %s, readyT %s" % [GameState.n.pot, GameState.n.readyT]
	var fr = get_tree().get_first_node_in_group("frost")
	if fr == null:
		return "no frost node in the inn"
	ch._press("frost")
	if fr.panes.any(func(F): return F.level < 0.9):
		return "the frost cheat left panes at %s" % str(fr.panes.map(func(F): return snappedf(F.level, 0.01)))
	var eye: Camera3D = get_viewport().get_camera_3d()
	ch._press("fly")
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.name != "FreeCamera" or not GameState.ui_open:
		return "the free camera did not take over (camera %s, ui_open %s)" % [cam.name if cam else "none", GameState.ui_open]
	var at := cam.global_position
	var me := player.global_position
	Input.action_press("forward")
	for i in 20:
		await get_tree().process_frame
	Input.action_release("forward")
	if cam.global_position.distance_to(at) < 0.05 or player.global_position.distance_to(me) > 0.05:
		return "the free camera moved %.2f m and the keeper %.2f m" % [cam.global_position.distance_to(at), player.global_position.distance_to(me)]
	var k := InputEventKey.new()
	k.keycode = KEY_F9
	k.pressed = true
	ch._input(k)
	await get_tree().process_frame
	if get_viewport().get_camera_3d() != eye or GameState.ui_open:
		return "F9 did not land the free camera back in the keeper's eyes"
	return ""
