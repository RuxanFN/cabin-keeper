extends Node
## Dev helper: `godot --path godot -- --inn --all-up --motion-shots <existing dir> [--of lantern,sign]` stirs each thing that moves on its
## own (Swing and the rest) and saves a strip of four moments of it. Added by mountain_inn.gd.

var dir := ""
var _inn: Node3D
var _p: Node3D
var _cam: Camera3D

## name -> [eye, look at, field of view, what stirs it], inn space
var SPOTS := {
	"sign": [Vector3(4.0, 1.6, 12.6), Vector3(4.3, 1.75, 10.9), 38.0, func(): Swing.knock(get_tree(), _at(4.5, 1.6, 10.9), Vector3(0.4, 0, 1.6), 2.0)],
	"entry": [Vector3(0.3, 1.7, 1.2), Vector3(0.29, 1.95, 2.89), 45.0, func(): Swing.knock(get_tree(), _at(0.29, 1.95, 2.8), Vector3(0.9, 0, -0.5), 1.0)],
	"pantry": [Vector3(-2.6, 1.6, -1.9), Vector3(-3.39, 1.4, -2.89), 45.0, func(): Swing.knock(get_tree(), _at(-3.4, 1.4, -2.8), Vector3(0.9, 0, 0.5), 1.0)],
	"porch": [Vector3(-1.0, 1.5, 8.2), Vector3(-0.6, 2.2, 5.3), 50.0, func(): Swing.knock(get_tree(), _at(-0.6, 2.2, 5.3), Vector3(0, 0, 1.0), 4.0)],
	"chimes": [Vector3(3.0, 1.7, 6.0), Vector3(3.5, 2.2, 4.55), 35.0, func(): Swing.knock(get_tree(), _at(3.5, 2.2, 4.55), Vector3(0.7, 0, 0.3), 1.0)],
	"pot": [Vector3(0.5, 1.25, -0.9), Vector3(0.38, 0.8, -2.5), 45.0, func(): Swing.knock(get_tree(), _at(0.38, 0.6, -2.5), Vector3(0.9, 0, 0.3), 1.0)],
	"tree": [Vector3(2.3, 1.4, 1.5), Vector3(3.2, 1.0, 2.25), 40.0, func(): _brush_tree()],
	"pail": [Vector3(-2.75, 0.75, -1.85), Vector3(-3.25, 0.2, -2.28), 34.0, func(): _flap_pail()],
	"rocker": [Vector3(-0.4, 1.1, 0.5), Vector3(-1.8, 0.45, -0.7), 42.0, func(): _rock(0.75)],
	"porchrocker": [Vector3(1.2, 1.3, 6.2), Vector3(-0.85, 0.6, 4.15), 38.0, func(): _rock(0.75)],
	"yarn": [Vector3(0.0, 0.8, 0.5), Vector3(-0.5, 0.0, -0.55), 42.0, func(): _yarn().roll(Vector3(1.9, 0, 1.3))],
	"mug": [Vector3(-1.6, 1.25, 0.4), Vector3(-2.9, 0.55, 1.4), 48.0, func(): _knock("TableMug0", Vector3(0.7, 0, -1.6))],
	"jars": [Vector3(-2.0, 1.6, -1.6), Vector3(-2.7, 1.3, -2.9), 48.0, func(): _knock("Jars_2", Vector3(0.3, 0, 1.3))],
	"book": [Vector3(-2.9, 1.3, -0.5), Vector3(-3.9, 0.85, -0.95), 45.0, func(): _knock("Books_0", Vector3(0.9, 0, 0.3))],
	"kettle": [Vector3(-0.6, 0.8, -1.0), Vector3(-1.0, 0.2, -2.1), 42.0, func(): _knock("Item_kettle", Vector3(0.4, 0, 1.6))],
	"towel": [Vector3(-2.0, 1.5, -2.1), Vector3(-2.12, 0.7, -2.69), 30.0, func(): Swing.knock(get_tree(), _at(-2.1, 0.65, -2.69), Vector3(1.6, 0, 0), 0.6)],
	"split": [Vector3(2.4, 1.3, 8.4), Vector3(0.9, 0.4, 6.6), 45.0, func(): _chop()._start_split()],
	"pile": [Vector3(-3.0, 1.3, 6.6), Vector3(-3.1, 0.5, 4.6), 42.0, func(): _pile()],
	"quilt": [Vector3(1.5, 1.7, 1.6), Vector3(3.3, 0.8, 0.5), 48.0, func(): _quilt()],
	"icicle": [Vector3(0.6, 1.5, 7.6), Vector3(1.4, 1.7, 5.4), 50.0, func(): Icicles.struck(get_tree(), _at(0.4, 2.5, 5.6), _at(2.5, 2.5, 5.36), _inn.global_basis * Vector3(1.5, 0, -9.0))],
	"dock": [], "lane": [], "board": [], "sauna": []}


func _at(x: float, y: float, z: float) -> Vector3:
	return _inn.to_global(Vector3(x, y, z))


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	_inn = get_parent().get_node("Inn")
	_p = get_tree().get_first_node_in_group("player")
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	GameState.n["fire"] = 95.0
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	var args := OS.get_cmdline_user_args()
	var want: Array = args[args.find("--of") + 1].split(",") if "--of" in args else ["lantern"] + SPOTS.keys()
	for k: String in want:
		if k == "lantern":
			await _lantern()
		elif k in ["snowman", "bough", "wires", "roofsnow", "trunk"]:
			await call("_" + k)
		elif SPOTS[k].is_empty():
			await _hook(k)
		else:
			var s: Array = SPOTS[k]
			_cam.global_position = _inn.to_global(s[0])
			_cam.look_at(_inn.to_global(s[1]))
			_cam.fov = s[2]
			await _strip(k, s[3])
	get_tree().quit()


## One found by its node, not its place.
func _hook(k: String) -> void:
	var sw: Swing = null
	for of in get_tree().root.find_children({"dock": "Dock", "lane": "Drive_lantern", "board": "Drive_sign", "sauna": "SaunaLamp*"}[k], "Node3D", true, false):
		for s: Swing in get_tree().get_nodes_in_group("swings"):
			if of.is_ancestor_of(s) and (sw == null or k == "dock"):
				sw = s
	if sw == null:
		print("motion %s: no swing" % k)
		return
	var hook := sw.get_parent() as Node3D
	var mid := hook.global_position + Vector3.DOWN * sw.length
	var side := hook.global_basis.orthonormalized() * Vector3(0.25, 0.05, 1.0).normalized() * (-1.0 if k == "sauna" else 1.0)
	_cam.global_position = mid + side * (3.2 if k == "board" else 1.6)
	_cam.look_at(mid)
	_cam.fov = 45.0
	if k == "sauna":
		_cam.global_position = mid + hook.global_basis.orthonormalized() * Vector3(1.2, 0.1, 1.2)
		_cam.look_at(mid)
	await _strip(k, func(): sw.push(side * 0.9 + Vector3(0.4, 0, 0)))


func _strip(k: String, stir: Callable) -> void:
	GameState.n["lantern"] = false
	GameState.n["handsFree"] = true
	_cam.make_current()
	if k == "pile":   # it is black in there at night
		var l := OmniLight3D.new()
		l.omni_range = 6.0
		l.light_energy = 1.5
		add_child(l)
		l.global_position = _cam.global_position
	await get_tree().create_timer(0.4).timeout
	var tiles := []
	tiles.append(await _tile())
	stir.call()
	for i in 3:
		await get_tree().create_timer([0.12, 0.3, 0.45][i]).timeout
		tiles.append(await _tile())
	_save(k, tiles)


func _tile() -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var h := im.get_height()
	im = im.get_region(Rect2i((im.get_width() - h * 4 / 3) / 2, 0, h * 4 / 3, h))
	im.resize(720, 540, Image.INTERPOLATE_LANCZOS)
	return im


func _save(k: String, tiles: Array) -> void:
	var sheet := Image.create(1440, 540 * ceili(tiles.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, 720, 540), Vector2i(i % 2 * 720, i / 2 * 540))
	sheet.save_jpg(dir.path_join("motion_%s.jpg" % k), 0.9)
	print("motion %s: saved" % k)


## Yours: walking, stopping and turning in the dark yard.
func _lantern() -> void:
	GameState.n["lantern"] = true
	GameState.n["sel"] = "lantern"
	GameState.n["handsFree"] = false
	_p.global_position = _at(1.0, 0.3, 9.5)
	_p.rotation.y = _inn.global_rotation.y
	_p.cam.rotation.x = -0.1
	_p.cam.make_current()
	await get_tree().create_timer(1.2).timeout
	var tiles := [await _tile()]
	Input.action_press("forward")
	await get_tree().create_timer(0.25).timeout
	tiles.append(await _tile())
	await get_tree().create_timer(0.6).timeout
	Input.action_release("forward")
	await get_tree().create_timer(0.18).timeout
	tiles.append(await _tile())
	print("lantern leans %.2f" % _p.hands._lantern.lean.length())
	for i in 12:
		_p.rotation.y += 0.1
		await get_tree().process_frame
	await get_tree().create_timer(0.08).timeout
	tiles.append(await _tile())
	_save("lantern", tiles)


func _brush_tree() -> void:
	var x: XmasTree = _inn.find_child("Item_xmastree", true, false).get_children().filter(func(c): return c is XmasTree)[0]
	for i in 20:
		x.brush(_at(2.5 + i * 0.03, 0, 1.7 + i * 0.02), "shot", 1.8, 1.0 / 60.0)


func _flap_pail() -> void:
	for f in _inn.find_children("*", "Node3D", true, false):
		if f is FishPail:
			if f._fish.is_empty():
				GameState.g["fishBag"] = ["perch", "trout", "whitefish"]
				f.get_parent().get_parent().sync_pail()
			f.flap(f._fish[0])


func _rock(v: float) -> void:
	for r: Rocking in get_tree().get_nodes_in_group("rockers"):
		r.w = v


func _yarn() -> YarnBall:
	return _inn.get_node("Cat").yarn


func _knock(n: String, v: Vector3) -> void:
	for k: KnockOver in get_tree().get_nodes_in_group("knockables"):
		if String(k.piece.name) == n:
			k.hit(_inn.global_basis * v, k.global_position)


func _chop() -> Node:
	return _inn.find_children("*", "", true, false).filter(func(q): return q.has_method("_start_split"))[0]


func _pile() -> void:
	await get_tree().process_frame
	GameState.n["pile"] = int(GameState.n.get("pile", 3)) - 1
	_inn.dress.refresh()


func _quilt() -> void:
	var q := SleeperQuilt.make(0, false)
	_inn.add_child(q)
	q.position = Vector3(3.35, 0.2, 0.55)
	ClothFall.fall(q, SleeperQuilt.billow)


func _light(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.omni_range = 9.0
	l.light_energy = 1.2
	add_child(l)
	l.global_position = at


## Rolled in the yard, one on the other, and the head on.
func _snowman() -> void:
	var r: RollSnow = get_tree().get_first_node_in_group("roll_snow")
	GameState.n["lantern"] = false
	_p.global_position = _at(-6.5, 0.3, 11.0)
	var base := _at(-3.2, 0, 9.2)
	GameState.n["handsFree"] = true
	_cam.global_position = _at(-3.3, 1.25, 11.6)
	_cam.look_at(_at(-4.5, 0.55, 9.4))
	_cam.fov = 46.0
	_light(_at(-2.8, 2.4, 11.6))
	_cam.make_current()
	await get_tree().create_timer(0.5).timeout
	var tiles := []
	var made := []
	for k in 3:
		var at := base + _inn.global_basis * Vector3(-1.9 + k * 0.5, 0, 0.9 + k * 0.45)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at + Vector3.DOWN * 2)
		var b := r.set_down(_p.get_world_3d().direct_space_state.intersect_ray(q).position)
		made.append(b)
		b.r = [0.2, 0.14, 0.11][k]
		for i in [340, 240, 150][k]:
			r.roll(b, _inn.global_basis * Vector3(0.022 * cos(i * 0.02), 0, -0.022 * sin(i * 0.02)))
		if k > 0:
			b.r = minf(b.r, [0.0, 0.27, 0.19][k])
			r._size(b)
			b.body.global_position = made[0].body.global_position + Vector3(0.7, 0, 0.3)
			_p.global_position = _cam.global_position + Vector3(0, -1.2, 0.5)
			r._lift(b)
			await get_tree().create_timer(0.3).timeout
			tiles.append(await _tile())
			await get_tree().create_timer(0.6).timeout
		tiles.append(await _tile())
	print("snowman saved as ", GameState.g.get("snowmen"))
	_save("snowman", tiles.slice(1))


func _bough() -> void:
	GameState.n["handsFree"] = true
	var sb := get_tree().get_first_node_in_group("snowballs") as Snowballs
	_p.global_position = _at(-3.0, 0.4, 9.5)
	await get_tree().create_timer(0.3).timeout
	var t: Dictionary = {}
	for q in sb._pines():
		if q.tall > 3.0 and (t.is_empty() or q.foot.distance_to(_at(0, 0, 8)) < t.foot.distance_to(_at(0, 0, 8))):
			t = q
	var out: Vector3 = (_at(0, 0, 8) - t.foot).normalized() * Vector3(1, 0, 1)
	var side := out.cross(Vector3.UP)
	var in_: Vector3 = t.foot + out * t.wide * 0.55 + Vector3.UP * 1.25
	_cam.global_position = in_ + out * 1.6 + side * 1.3 + Vector3.UP * 0.35
	_cam.look_at(in_ - Vector3.UP * 0.1)
	_cam.fov = 55.0
	_light(_cam.global_position + Vector3.UP * 0.6)
	_cam.make_current()
	await get_tree().create_timer(0.5).timeout
	var tiles := [await _tile()]
	sb.brush.set_physics_process(false)
	sb.brush._at = in_
	sb.brush._in = true
	sb.loosen(t, in_ + Vector3.UP * 0.3, Vector3.ZERO, 11)
	for i in 14:
		sb.brush.step(1.0 / 60.0)
		await get_tree().process_frame
	tiles.append(await _tile())
	for i in 30:
		sb.brush.step(1.0 / 60.0)
		await get_tree().process_frame
	tiles.append(await _tile())
	sb.brush._in = false
	for i in 18:
		sb.brush.step(1.0 / 60.0)
		await get_tree().process_frame
	tiles.append(await _tile())
	_save("bough", tiles)


func _wires() -> void:
	var w := get_tree().root.find_child("Look_wires", true, false) as MeshInstance3D
	if w == null:
		print("motion wires: no wires here")
		return
	var P: PackedVector3Array = w.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var mid := w.global_transform * P[Wires.SPAN * 4 + Wires.SPAN / 2]
	_p.global_position = mid + Vector3(3, -4, 0)
	_cam.global_position = mid + Vector3(9, -4.5, 6)
	_cam.look_at(mid)
	_cam.fov = 50.0
	_light(mid + Vector3(2, -1, 2))
	_cam.make_current()
	var tiles := []
	for i in 4:
		RenderingServer.global_shader_parameter_set("ck_wind", Vector4(5, 0, 2, 0))
		await get_tree().create_timer(0.7).timeout
		tiles.append(await _tile())
	_save("wires", tiles)


func _car_view(from: Vector3, at: Vector3, fov: float) -> Node3D:
	var car: Node3D = get_tree().get_first_node_in_group("player_car")
	_p.global_position = car.to_global(Vector3(3.5, 0.3, -3.0))
	_cam.global_position = car.to_global(from)
	_cam.look_at(car.to_global(at))
	_cam.fov = fov
	_light(car.to_global(from + Vector3(0, 0.8, 0)))
	_cam.make_current()
	return car


func _roofsnow() -> void:
	var car := _car_view(Vector3(2.3, 2.1, -3.3), Vector3(0, 1.15, -0.4), 44.0)
	await get_tree().create_timer(0.5).timeout
	var tiles := [await _tile()]
	car.slide.go()
	car.slide._dec = 3.6
	for t in [0.35, 0.45, 1.6]:
		await get_tree().create_timer(t).timeout
		tiles.append(await _tile())
	_save("roofsnow", tiles)


## Tools in the trunk and crates on the roof, before and through a hard bend.
func _trunk() -> void:
	GameState.g["carTrunk"] = ["axe", "shovel", "rod"]
	GameState.g["carCargo"] = 2
	var car := _car_view(Vector3(0.5, 2.0, 4.6), Vector3(0, 1.0, 1.4), 40.0)
	car.trunk._show()
	car.parts.place_roof()
	car.trunk.toggle()
	await get_tree().create_timer(1.3).timeout
	var tiles := []
	for push in [0.0, 6.0, -6.0]:
		for lo: Loose in [car.trunk._loose, car.parts._loose]:
			lo.set_process(false)
			for i in 14:
				for p in lo.pieces:
					lo.move(p, Vector2(push, 0), 0.0, 0.02, 1.0)
		tiles.append(await _tile())
	tiles.append(await _tile())
	_save("trunk", tiles)
