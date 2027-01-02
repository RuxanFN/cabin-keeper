extends Node
## `--inn --check --only wood`: the firewood and the logs (Christian, 2027-01-01). They stay from night to night and through a save as they were,
## an old save keeps what it started a night with, what shows is what is there, 20 is the most of each, the holder takes what you hold and gives
## it back, a birch piece as a birch, and the log on the block is split by aiming at it from close by.

const COUNTS := {"wood": 7, "birchWood": 2, "pile": 9, "rack": [1, 0, 0, 1], "log": true, "blockLog": true, "logKind": "birch", "chops": 1}

var _player: CharacterBody3D
var _inn: Node3D
var _chop: Chopping
var _rack: LogRack


func run(player: CharacterBody3D, inn: Node3D) -> String:
	_player = player
	_inn = inn
	_chop = inn.get_node("Chopping")
	_rack = inn.find_children("*", "LogRack", true, false)[0]
	inn.add_child(self)
	var g := GameState.g
	var was := [GameState.n, g.night, g.logs, GameState.night, player.global_transform, g.get("hasAxe", false), g.up, g.wake]
	g.up = {}
	g.wake = {"done": true}
	var why := await _all()
	while HandMove.running > 0:
		await get_tree().process_frame
	GameState.n = was[0]
	g = GameState.g
	g.night = was[1]
	g.logs = was[2]
	GameState.night = was[3]
	player.global_transform = was[4]
	g.hasAxe = was[5]
	g.up = was[6]
	g.wake = was[7]
	await _frames(3)
	queue_free()
	return "" if why == "" else "wood: " + why


func _all() -> String:
	for part: Callable in [_keeps, _old, _shows, _holder, _full, _split, _chime, _from_nothing]:
		var why: String = await part.call()
		if why != "":
			return why
	return ""


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _differs() -> String:
	for k in COUNTS:
		if GameState.n.get(k) != COUNTS[k]:
			return "%s is %s, was %s" % [k, GameState.n.get(k), COUNTS[k]]
	return ""


## A night, a save and a load, a new night: all as it was. A pine left lying lies there still, one cut up has grown back.
func _keeps() -> String:
	var g := GameState.g
	GameState.n.merge(COUNTS.duplicate(true), true)
	var n := GameState.n
	n.gLogs = [[3.0, 8.0, 0.4]]
	_chop.felling._sync()
	n.pines[2].lie = 2
	n.treeHp[2] = 0.0
	n.treeHp[3] = 0.0   # cut up and carried off
	n.treeHp[4] = 2.0   # half cut
	GameState.save_game()
	GameState.n = {}
	if not GameState.load_game():
		return "the save did not load"
	GameState.begin_night()
	var why := _differs()
	if why != "":
		return "after a save: " + why
	if GameState.n.gLogs != [[3.0, 8.0, 0.4]] or float(GameState.n.treeHp[3]) != 0.0 or float(GameState.n.treeHp[4]) != 2.0:
		return "after a save the yard has logs %s, pines %s" % [GameState.n.gLogs, GameState.n.treeHp]
	for night in 3:   # as night_flow.gd next_night and start_night do it
		GameState.n.over = true
		GameState.g.night += 1
		GameState.save_game()
		GameState.keep_logs()
		GameState.n = GameState.fresh_night()
		why = _differs()
		if why != "":
			return "after night %d: %s" % [night + 1, why]
	await _frames(3)
	var f := _chop.felling
	if f._trees[2].state != "lie" or f._trees[3].state != "up" or float(GameState.n.treeHp[4]) != Felling.tree_hp() or f._glogs.size() != 1:
		return "the new night's pines are %s, %s, work left %s, %d logs lying" % [f._trees[2].state, f._trees[3].state, GameState.n.treeHp[4], f._glogs.size()]
	return ""


## A save from before any of this was kept starts its night as it always did, and its own night still comes back whole.
func _old() -> String:
	GameState.g.erase("logs")
	GameState.n = GameState.fresh_night()
	var n := GameState.n
	if int(n.wood) != 4 or int(n.pile) != 2 or n.rack != [] or n.log or n.blockLog:
		return "an old save starts with %s firewood, %s logs, %s in the holder" % [n.wood, n.pile, n.rack]
	GameState.night = {"night": int(GameState.g.night), "n": Marshalls.variant_to_base64({"planned": true, "event": "", "saved": {}, "wood": 9, "pile": 1})}
	GameState.begin_night()
	if int(GameState.n.wood) != 9 or int(GameState.n.pile) != 1:
		return "an old save's night came back with %s firewood, %s logs" % [GameState.n.wood, GameState.n.pile]
	GameState.night = {}
	GameState.g.logs = ""
	return ""


func _piled() -> int:
	return _inn.dress._pile.filter(func(l): return l.visible).size()


func _standing() -> int:
	return _rack._pieces.filter(func(l): return is_instance_valid(l) and l.is_visible_in_tree()).size()


## The pile and the holder show their number, whoever changed it.
func _shows() -> String:
	for k in [4, 3, 0, 20]:
		GameState.n.pile = k
		GameState.n.rack = range(k).map(func(i): return i % 2)
		await _frames(2)
		if _piled() != k or _standing() != k:
			return "with %d in each, the pile shows %d and the holder %d" % [k, _piled(), _standing()]
	for i in 20:
		var birch: bool = _has(_rack._pieces[i], "birch")
		if birch != (i % 2 == 1):
			return "piece %d in the holder is %s birch" % [i, "a" if birch else "no"]
	GameState.n.log = true
	_chop.pile_use()
	if int(GameState.n.pile) != 20 or not GameState.n.log or _chop._pile_label().begins_with("E:"):
		return "a full pile took another log"
	GameState.n.log = false
	return ""


func _has(o: Node, word: String) -> bool:
	return ([o] + o.find_children("*", "", true, false)).any(func(c): return word in String(c.name).to_lower())


## Put six in by holding the button, take them out again: the same six.
func _holder() -> String:
	var n := GameState.n
	n.rack = []
	n.wood = 6
	n.birchWood = 2
	n.sel = "wood"
	n.handsFree = false
	_player.global_position = _rack.to_global(Vector3(0, 0.05, 1.1))
	_player.rotation.y = 0.0
	_player.cam.rotation = Vector3(-atan2(1.1, 1.1), 0, 0)
	await _frames(4)
	if not _rack._say().begins_with("Hold E: add"):
		return "holding firewood the holder says '%s'" % _rack._say()
	for way in ["add", "take"]:
		Input.action_press("interact")
		_rack.interact(_player)
		var until := Time.get_ticks_msec() + 60000
		while (_rack._going or HandMove.running > 0) and Time.get_ticks_msec() < until:
			if int(n.wood) + n.rack.size() != 6:
				Input.action_release("interact")
				return "on the way %s in hand and %s in the holder" % [n.wood, n.rack]
			await get_tree().process_frame
		Input.action_release("interact")
		await _frames(2)
		if way == "add" and (n.rack != [1, 1, 0, 0, 0, 0] or int(n.wood) != 0 or int(n.birchWood) != 0 or _standing() != 6):
			return "six put in: %s, %s left, %d show (aimed %s, held %s, you at %s)" % [n.rack, n.wood, _standing(), _rack._aimed(), _rack._hands().held_key_now(), _rack.to_local(_player.global_position)]
		if way == "take" and (n.rack != [] or int(n.wood) != 6 or int(n.birchWood) != 2 or _standing() != 0):
			return "six taken out: %s, %s in hand, %s birch, %d show" % [n.rack, n.wood, n.birchWood, _standing()]
		_rack._taking = false
	Input.action_press("interact")   # held on once it is empty: it does not start the other way
	n.wood = 1
	n.birchWood = 0
	_rack.interact(_player)
	for i in 400:
		await get_tree().process_frame
		if HandMove.running == 0 and not _rack._going:
			break
	await _frames(5)
	Input.action_release("interact")
	if n.rack != [0] or int(n.wood) != 0:
		return "held on after the last piece: %s in it, %s in hand" % [n.rack, n.wood]
	return ""


## 20 in hand is the most: a log that gives more than fits is not split, and the car gives back only what fits.
func _full() -> String:
	var n := GameState.n
	n.wood = 18
	n.blockLog = true
	n.chops = 0
	n.logKind = null
	n.sel = "axe"
	n.handsFree = false
	GameState.g.hasAxe = true
	_chop.raise_axe(false)
	if not _chop._raise.is_empty():
		return "with 18 in hand the axe goes up for more"
	n.rack = range(20).map(func(_i): return 0)
	n.sel = "wood"
	await _frames(3)
	if _rack._can_add():
		return "a full holder takes more"
	n.rack = []
	n.blockLog = false
	return ""


## The view goes down to the log, the mouse moves the blade and not your head, and letting go on the gold splits it.
func _split() -> String:
	var n := GameState.n
	n.wood = 0
	n.birchWood = 0
	n.log = false
	n.blockLog = true
	n.logKind = null
	n.chops = 0
	n.sel = "axe"
	n.handsFree = false
	_player.global_position = _inn.to_global(Chopping.BLOCK + Vector3(0.3, 0.1, 1.3))
	await _frames(20)
	_chop.raise_axe(false)
	var until := Time.get_ticks_msec() + 4000
	while _chop._view.k < 1.0 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if _chop._raise.is_empty() or get_viewport().get_camera_3d() != _chop._view._cam:
		return "the view did not go down to the log"
	var s := _chop.axe_sway(float(_chop._raise.t))
	_chop._raise.x = _chop._target.x - s.x
	_chop._raise.y = _chop._target.y - s.y
	_chop.chop_now()
	if _chop._swing.grade != "perfect":
		return "the blade on the gold spot is a %s blow" % _chop._swing.grade
	until = Time.get_ticks_msec() + 6000
	while (_chop._view.k > 0.0 or _chop._give) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await _frames(2)
	if get_viewport().get_camera_3d() != _player.cam:
		return "the view did not come back from the log"
	if n.blockLog or int(n.wood) != 4 or n.sel != "wood":
		return "the split left %s firewood, %s in hand" % [n.wood, n.sel]
	# walked off with the axe up: it comes down, nothing is struck
	n.blockLog = true
	n.sel = "axe"
	_chop.raise_axe(false)
	_player.global_position += Vector3(1.2, 0, 0)
	await _frames(3)
	if not _chop._raise.is_empty() or not _chop._swing.is_empty() or int(n.chops) != 0:
		return "walking off left the axe up, or struck"
	n.blockLog = false
	return ""


## A perfect blow chimes once, every third in a row with the longer chime; a good one and a miss do not, and start the row again.
func _chime() -> String:
	_chop._perfects = 0
	var heard := []
	for grade in ["perfect", "perfect", "perfect", "good", "perfect", "miss", "perfect", "perfect", "perfect"]:
		GameState.n.merge({"blockLog": true, "logKind": null, "chops": 0, "wood": 0}, true)
		var hit := int(Sfx.played.get("perfect_hit", 0))
		var row := int(Sfx.played.get("perfect_run", 0))
		_chop.do_chop(grade)
		heard.append([int(Sfx.played.get("perfect_hit", 0)) - hit, int(Sfx.played.get("perfect_run", 0)) - row])
	GameState.n.merge({"blockLog": false, "chops": 0, "wood": 0}, true)
	var want := [[1, 0], [1, 0], [0, 1], [0, 0], [1, 0], [0, 0], [1, 0], [1, 0], [0, 1]]
	return "" if heard == want else "the perfect chime came as %s, not %s" % [heard, want]


## With nothing left anywhere a pine still gives logs.
func _from_nothing() -> String:
	GameState.n.merge({"wood": 0, "birchWood": 0, "pile": 0, "rack": [], "log": false, "blockLog": false, "chops": 0, "gLogs": [], "pines": []}, true)
	GameState.n.erase("treeHp")
	GameState.n.over = true
	GameState.keep_logs()
	GameState.g.night += 1
	GameState.n = GameState.fresh_night()
	await _frames(3)
	if int(GameState.n.wood) + int(GameState.n.pile) != 0:
		return "wood was added overnight"
	if not _chop.felling._trees.any(func(T): return not T.has("skip") and T.state == "up"):
		return "no wood and no pine to fell"
	return ""
