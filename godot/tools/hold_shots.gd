extends Node
## Dev helper: `godot --path godot -- --inn --hold-shots <existing dir> [axe rod ...]` holds each thing the keeper's mittens close round, for both
## keepers: at rest, looking down, and through its swing, each a small picture on one sheet (hold_f.png, hold_m.png), then quits. mountain_inn.gd adds it.

const COLS := 5
const TILE := Vector2i(576, 324)
const HELD := ["axe", "pick", "icepick", "shovel", "rod", "lantern", "wood", "log", "broom", "veg", "board", "cup", "guitar", "corndog", "book", "map",
		"ladle", "skillet", "toastfork", "mill", "sets"]
const KITCHEN := ["ladle", "skillet", "toastfork", "mill", "sets"]   ## sets: the baking and coffee things on the counters

var dir := ""
var only: Array = []
var _tiles: Array[Image] = []
var _names: Array[String] = []
var _huds: Array = []
var player: Node3D
var hands: Hands


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	player = get_tree().get_first_node_in_group("player")
	hands = player.hands
	NightClock.hold = 14.0
	GameState.g["tutDone"] = true   # or the first night keeps the fire out
	GameState.n["fire"] = 95.0
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.layer > 0 and c.visible:
			c.visible = false
			_huds.append(c)
	for d: Node in get_tree().root.find_children("*", "", true, false):   # they pose the axe and the shovel themselves, or take the pick back
		if d is Chopping or d is CrystalMine or d.get_script() == PorchSnow:
			d.process_mode = Node.PROCESS_MODE_DISABLED
	for who in ["f", "m"]:
		GameState.g["keeper"] = who
		hands.held_key = "~"
		for t: String in HELD:
			if only.is_empty() or t in only:
				player.global_position = inn.to_global(Vector3(1.2, 0.1, 5.2) if t in ["axe", "pick", "icepick", "shovel", "rod", "log"] else Vector3(0.6, 0.1, 1.0))
				player.rotation.y = PI if t in ["axe", "pick", "icepick", "shovel", "rod", "log"] else 0.0
				if t in KITCHEN:
					await _kitchen(t, inn)
				else:
					await _hold(t)
		_sheet("hold_%s.png" % who)
	get_tree().quit()


func _give(t: String) -> void:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	g["hasAxe"] = t == "axe"
	g["hasPick"] = t == "pick"
	g["icePick"] = "lent" if t == "icepick" else ""
	g["hasShovel"] = t == "shovel"
	g["hasRod"] = t == "rod"
	g["food"] = [{"id": t, "left": 3}] if t == "corndog" else []
	g.get_or_add("gifts", {})["guitar"] = t == "guitar"
	n["lantern"] = t == "lantern"
	n["wood"] = 3 if t == "wood" else 0
	n["log"] = t == "log"
	n["broom"] = t == "broom"
	n["cup"] = t == "cup"
	n["basket"] = ["carrot", "potato"] if t in ["veg", "board"] else []
	n["cutUp"] = t == "board"
	n["sel"] = {"board": "veg", "corndog": "food"}.get(t, t)
	n["handsFree"] = t in ["book", "map"]


func _hold(t: String) -> void:
	_give(t)
	hands.axe_pose = {}
	hands.scoop = {}
	await _look(t, 0.0, 0.9)
	if t == "book" or t == "map":
		GameState.g["hasMap"] = true
		var it: Node = get_tree().get_first_node_in_group("notebook" if t == "book" else "tourist_map")
		it.call("open_book" if t == "book" else "open_map")
		await _snap(t + " opening", 0.45)
		await _snap(t, 2.0)
		it.call("close_book" if it.has_method("close_book") else "close")
		await get_tree().create_timer(1.2).timeout
		return
	await _snap(t, 0.0)
	await _look(t, -0.6, 0.4)
	await _snap(t + " down", 0.0)
	await _look(t, -1.2, 0.4)
	await _snap(t + " feet", 0.0)
	await _look(t, 0.0, 0.3)
	if t in Hands.SWUNG:
		for k in ["up", "cock", "hit"]:
			hands.axe_pose = Chopping.AXE_POSE[k]
			await _snap("%s %s" % [t, k], 0.3)
	if t == "axe":
		for k in ["cock", "pull", "hit", "over", "down"]:
			var P := Felling._pose(k)
			hands.axe_pose = {"x": P.at.x, "y": P.at.y, "z": P.at.z, "rx": 0.35, "rz": 0.0, "w": 0.5, "q": P.q, "left": P.left, "turn": P.turn, "over": k in ["over", "down"], "glint": 0.0}
			await _snap("fell " + k, 0.3)
	if t == "shovel":
		for s in [0.12, 0.28, 0.4, 0.55]:
			hands.scoop = {"t": s}
			await _snap("scoop %.2f" % s, 0.15)
	hands.axe_pose = {}
	hands.scoop = {}


## At the stove, with the pad up as you play it.
func _kitchen(t: String, inn: Node3D) -> void:
	_give("")
	for c: CanvasLayer in _huds:
		c.visible = true
	var cook: Cooking = inn.find_children("*", "Cooking", true, false)[0]
	var tr: Treats = inn.find_children("*", "Treats", true, false)[0]
	if t == "ladle":
		GameState.n.merge({"pot": "cooking", "potDish": "soup", "potCount": 3, "cook": 0.2}, true)
		player.global_position = inn.to_global(Vector3(0.38, 0.1, -1.4))
		player.rotation.y = 0.0
		cook.stir.grab(true)
		var a := 0.0
		for i in 5:
			var secs := 0.0
			while secs < (1.6 if i == 0 else 0.35):
				await get_tree().process_frame
				secs += get_process_delta_time()
				a += get_process_delta_time() * TAU * 0.8
				cook.stir.stir.cx = 22.0 * cos(a)
				cook.stir.stir.cy = 22.0 * sin(a)
			await _snap("ladle %d" % i, 0.0)
		cook.stir.stir = {}
		return
	if t == "sets":
		for u in ["bread", "pie", "cookies", "coffee"]:
			GameState.g["up"][u] = true
		inn.dress.refresh()
		GameState.n.merge({"bread": "rising", "breadT": 0.5}, true)
		for at: Vector3 in [Treats.BREAD_AT, Treats.PIE_AT, Cocoa.KIT_AT, Treats.COFFEE_AT]:
			var cam := Camera3D.new()
			add_child(cam)
			cam.fov = 40.0
			cam.look_at_from_position(inn.to_global(at + Vector3(0.25, 0.4, 0.6)), inn.to_global(at + Vector3(0, 0.04, 0)))
			cam.current = true
			await _snap("set %.1f" % at.x, 0.6)
			cam.queue_free()
		player.cam.current = true
		return
	var at: Vector3 = {"skillet": Treats.SKILLET_AT, "toastfork": Treats.FORK_AT, "mill": Treats.COFFEE_AT}[t]
	player.global_position = inn.to_global(Vector3(at.x, 0.1, at.z + 1.0))
	player.rotation.y = 0.0
	player.cam.rotation.x = -0.5
	var p: CozyTreat = CozySkillet.new("pancakes") if t == "skillet" else CozyToast.new("sausage") if t == "toastfork" else CozyCoffee.new()
	tr.pads.open(p, at, func(_p): pass)
	await _snap(t, 1.0)
	for i in 2:
		if p is CozySkillet:
			p.tip = Vector2(1.0 - 2.0 * i, 0.5)
			p.pan = Vector2(CozySkillet.REACH * (1.0 - 2.0 * i), 0)
		elif p is CozyToast:
			p.hold_ = 0.8 * i
			p.ang += 1.5
		else:
			p.ang += 2.1
		await _snap("%s %d" % [t, i], 0.05)
	tr.pads.close()
	await get_tree().create_timer(0.4).timeout
	for c: CanvasLayer in _huds:
		c.visible = false


func _look(_t: String, pitch: float, secs: float) -> void:
	player.cam.rotation.x = pitch
	await get_tree().create_timer(secs).timeout


func _snap(name_: String, secs: float) -> void:
	await get_tree().create_timer(maxf(secs, 0.05)).timeout
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGB8)
	_tiles.append(im)
	_names.append(name_)


func _sheet(file: String) -> void:
	var sheet := Image.create(TILE.x * COLS, TILE.y * ceili(_tiles.size() / float(COLS)), false, Image.FORMAT_RGB8)
	for i in _tiles.size():
		sheet.blit_rect(_tiles[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLS, i / COLS) * TILE)
	sheet.save_png(dir.path_join(file))
	print("HOLDS ", file, " ", _names)
	_tiles.clear()
	_names.clear()
