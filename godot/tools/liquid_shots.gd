extends Node
## Dev helper: `godot --path godot -- --inn --liquid-shots <existing dir> [--of bowl,cup,stew]` holds each drink and the soup while the keeper walks, stops, turns, lands
## and looks down, and saves a strip of close-ups of each, with how high the wave ran in the log. `--trace` instead logs the wave (mm, x,z)
## of the mug and the bowl walking, stopping and turning. Added by mountain_inn.gd.

var dir := ""
var _inn: Node3D
var _p: Node3D
var _tiles: Array[Image] = []

const HELD := [["bowl", "bowl"], ["cup", "cup"], ["treat", "coffee"], ["food", "dinercoffee"], ["food", "cappuccino"], ["food", "cocoa"], ["food", "chili"], ["treat", "pancakes"], ["cookies", "cookies"], ["dough", "dough"], ["veg", "veg"]]   ## the last four: what rides loose (loose.gd)


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	_inn = get_parent().get_node("Inn")
	_p = get_tree().get_first_node_in_group("player")
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	GameState.n["fire"] = 95.0
	var args := OS.get_cmdline_user_args()
	if "--trace" in args:
		await _trace()
		get_tree().quit()
		return
	for w in (HELD + Recipes.RECIPES.keys().map(func(k): return ["bowl", k])).filter(func(h): return "--of" not in args or h[1] in args[args.find("--of") + 1].split(",")):
		await _strip(w[0], w[1])
	get_tree().quit()


func _strip(key: String, id: String) -> void:
	GameState.n["bowl"] = key == "bowl"
	GameState.n["bowlDish"] = id if Recipes.RECIPES.has(id) else "soup"
	GameState.n["cup"] = key == "cup"
	GameState.g["food"] = [{"id": id, "left": 3, "line": ""}] if key == "food" else []
	GameState.n["treat"] = {"k": id, "left": 2, "q": "good"} if key == "treat" else null
	GameState.n["cookies"] = 6 if key == "cookies" else 0
	GameState.n["dough"] = key == "dough"
	if key == "veg":
		_inn.get_node("Cooking")._basket().assign(["potato", "carrot", "onion"])
	GameState.n["sel"] = key
	GameState.n["handsFree"] = false
	_p.hands.held_key = "~"
	_p.global_position = _inn.to_global(Vector3(0.6, 0.1, 1.9))
	_p.rotation.y = _inn.global_rotation.y
	_p.cam.rotation.x = -0.35
	_tiles = []
	await _run(id, "still", 1.2, 1, func(_t): pass)
	Input.action_press("forward")
	await _run(id, "walk", 0.9, 3, func(_t): pass)
	Input.action_release("forward")
	await _run(id, "stop", 0.7, 4, func(_t): pass)
	await _run(id, "turn", 0.8, 4, func(t): _p.rotation.y = _inn.global_rotation.y + 2.4 * smoothstep(0.0, 0.5, t))
	await _run(id, "settle", 2.5, 1, func(_t): pass)
	await _run(id, "look_down", 0.8, 2, func(t): _p.cam.rotation.x = -0.35 - 0.8 * smoothstep(0.0, 0.6, t))
	if key == "food":
		TownFood.inst.eat()
		await _run(id, "sip", 0.9, 4, func(_t): pass)
	var cols := 5
	var s := _tiles[0].get_size()
	var sheet := Image.create(cols * s.x, ceili(_tiles.size() / float(cols)) * s.y, false, Image.FORMAT_RGB8)
	for i in _tiles.size():
		_tiles[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(_tiles[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
	get_viewport().get_texture().get_image().save_png(dir.path_join("last_%s.png" % id))
	sheet.save_jpg(dir.path_join("liquid_%s.jpg" % id), 0.9)


## `each` runs every frame for `secs`; `n` pictures are taken over it.
func _run(id: String, what: String, secs: float, n: int, each: Callable) -> void:
	var t := 0.0
	var taken := 0
	var most := 0.0
	var tw := 0.0
	var late := 0.0
	while t < secs:
		each.call(t)
		await RenderingServer.frame_post_draw
		t += get_process_delta_time()
		for c in Liquids.cups:
			if is_instance_valid(c.mi) and c.mi.get_viewport() != get_viewport():
				most = maxf(most, c.show.length() * float(c.K.r) * 1000.0)
				tw = c.swirl
				if t > secs * 0.7:
					late = maxf(late, c.show.length() * float(c.K.r) * 1000.0)
		if t >= secs * (taken + 1) / n and taken < n:
			taken += 1
			var img := get_viewport().get_texture().get_image()
			var h := img.get_height()
			img = img.get_region(Rect2i(int(img.get_width() * (0.08 if id == "veg" else 0.42)), int(h * 0.45), int(h * 0.55), int(h * 0.55)))
			img.resize(380, 380, Image.INTERPOLATE_LANCZOS)
			_tiles.append(img)
	print("liquid %s %s: the wave ran %.1f mm up the side (%.1f by the end), swirl %.2f" % [id, what, most, late, tw])


func _trace() -> void:
	for id in ["cup", "bowl"]:
		GameState.n["cup"] = id == "cup"
		GameState.n["bowl"] = id == "bowl"
		GameState.n["bowlDish"] = "soup"
		GameState.n["sel"] = id
		GameState.n["handsFree"] = false
		_p.hands.held_key = "~"
		_p.global_position = _inn.to_global(Vector3(0.6, 0.1, 1.9))
		_p.rotation.y = _inn.global_rotation.y
		_p.cam.rotation.x = -0.35
		await _log(id, "still", 1.5, "", func(_t): pass)
		for key in ["forward", "left"]:
			await _log(id, "walk " + key, 0.7, key, func(_t): pass)
			await _log(id, "stop " + key, 1.2, "", func(_t): pass)
		await _log(id, "mouse 90deg", 1.2, "", func(t): _p.rotation.y = _inn.global_rotation.y + 1.57 * smoothstep(0.0, 0.5, t))
		await _log(id, "mouse to and fro", 1.5, "", func(t): _p.rotation.y = _inn.global_rotation.y + 1.57 + 0.4 * sin(t * 8.0))


func _log(id: String, what: String, secs: float, key: String, each: Callable) -> void:
	if key != "":
		Input.action_press(key)
	var t := 0.0
	var line := ""
	var most := 0.0
	var jump := 0.0
	var was := Vector2.INF
	var next := 0.0
	while t < secs:
		each.call(t)
		await RenderingServer.frame_post_draw
		var dt := get_process_delta_time()
		t += dt
		for c in Liquids.cups:
			if is_instance_valid(c.mi) and c.mi.is_visible_in_tree() and c.mi.get_viewport() != get_viewport():
				var h: Vector2 = c.show * float(c.K.r) * 1000.0
				most = maxf(most, h.length())
				if was != Vector2.INF:
					jump = maxf(jump, (h - was).length() / dt)
				was = h
				if t >= next:
					next += 0.025
					line += " %.1f,%.1f" % [h.x, h.y]
	if key != "":
		Input.action_release(key)
	print("trace %s %s: most %.1f mm, fastest %.0f mm/s |%s" % [id, what, most, jump, line])
