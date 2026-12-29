extends Node
## `--check`: the wardrobe (Wardrobe, ui/wardrobe_screen.gd). At home it has only what you own. Trying on pays nothing, buying pays once, and the body, its texture and
## the first-person arms all take it; every hat of both keepers has its model and dye masks. run() returns "" or why it failed.


func run(host: Node, player: Node3D, _inn: Node3D) -> String:
	host.add_child(self)
	var keep := [GameState.g.duplicate(true), GameState.ui_open, Input.mouse_mode]
	var why: String = await _run(player)
	GameState.g = keep[0]
	GameState.ui_open = keep[1]
	Input.mouse_mode = keep[2]
	get_tree().call_group("keeper_wear", "redress")
	Wardrobe.redye()
	queue_free()
	return why


## Every fist, right and left, for both keepers: its handle runs through the middle of its curl, square to the forearm.
func _fists(hands: Hands) -> String:
	var who = GameState.g.get("keeper", "f")
	var why := ""
	for k in ["f", "m"]:
		GameState.g["keeper"] = k
		for n: int in Hands.ROUNDS:
			for left in [false, true]:
				var at := Vector3(0.1, -0.2, 0.3)
				var along := Vector3(0.3, 1.0, -0.4).normalized()
				var a := hands._make_arm({"pose": "grip", "at": at, "along": along, "dir": Vector3(0.4, -0.5, 1.0), "r": n * 0.001 * Hands.ARM_SCALE}, left)
				if a == null:
					return "no mitten closed round %d mm (keeper %s)" % [n, k]
				if (a.transform * (a.get_meta("cup") as Vector3)).distance_to(at) > 0.001 or absf(a.basis.x.normalized().dot(along)) < 0.999:
					why = "the %d mm fist (keeper %s, left %s) misses its handle" % [n, k, left]
				hands.add_child(a)   # freed out of the tree, the headless renderer logs an error for each
				a.queue_free()
	GameState.g["keeper"] = who
	return why


func _run(player: Node3D) -> String:
	var miss := _fists(player.hands)
	if miss != "":
		return miss
	for k in Wardrobe.HATS:
		for h in Wardrobe.HATS[k]:
			var key := Wardrobe.model(k, {"hat": h})
			for part in Wardrobe.PARTS:
				var was := (load("res://assets/models/tripo/%s_BodyTex.webp" % key) as Texture2D).get_image()
				was.decompress()
				var now := Wardrobe.texture(key, {part: "frost"}).get_image()
				var n := 0
				for y in range(0, now.get_height(), 4):
					for x in range(0, now.get_width(), 4):
						var a := was.get_pixel(x, y)
						var b := now.get_pixel(x, y)
						if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.08:
							n += 1
				if n < 600 or n > 16000:
					return "%s: dyeing the %s changed %d of 65536 sampled texels" % [key, part, n]
	var g: Dictionary = GameState.g
	g["wear"] = {}
	g["wardrobe"] = []
	g["coins"] = 30
	var arm: Node3D = player.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK}, false)
	add_child(arm)
	var home := WardrobeScreen.new()   # at the inn: only what is owned, and nothing to pay
	add_child(home)
	await get_tree().process_frame
	if home._picks.size() != 4 or not home._picks.keys().all(func(k): return k[1] == "") or home._go.disabled or home._go.text != "Wear it":
		return "the wardrobe at home offers %s and '%s' with nothing bought" % [home._picks.keys(), home._go.text]
	home.close()
	var ws := WardrobeScreen.new()
	ws.shop = true
	add_child(ws)
	await get_tree().process_frame
	if ws._picks.size() < 20:
		return "the clothing store sells only %d things" % ws._picks.size()
	if ws._picks.has(["hat", "ski"]):
		return "the clothing store sells the ski hat, which is won"
	ws.pick("hat", "muffs")
	ws.pick("coat", "blue")
	ws.pick("mitts", "gold")
	if g.coins != 30 or not g.wear.is_empty():
		return "trying things on already changed the keeper (%s, %d coins)" % [g.wear, g.coins]
	if not ws._go.text.contains("27"):
		return "a coat, a hat and mittens cost '%s', not 27" % ws._go.text
	ws._go.pressed.emit()
	await get_tree().process_frame
	if is_instance_valid(ws) or GameState.ui_open:
		return "the wardrobe stayed open after buying"
	if g.coins != 3 or player.body._key != Wardrobe.model(Wardrobe.who(), g.wear) or not player.body._key.ends_with("_muffs"):
		return "bought: %d coins left, the body is %s" % [g.coins, player.body._key]
	if not player.body.person.face_mat.albedo_texture is ImageTexture:
		return "the body's texture was not dyed"
	var seen := {}
	for mi: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			seen[m.resource_name.left(6)] = m.albedo_color
	if not seen.get("Sleeve", Color.BLACK).is_equal_approx(Guest.c(Wardrobe.DYES.blue[1])) or not seen.get("MittKn", seen.get("MittLe", Color.BLACK)).is_equal_approx(Guest.c(Wardrobe.DYES.gold[1])):
		return "the first-person arm did not take the dyes: %s" % seen
	home = WardrobeScreen.new()
	add_child(home)
	await get_tree().process_frame
	if home._picks.size() != 7 or not home._picks.has(["coat", "blue"]) or not home._picks.has(["hat", "muffs"]) or not home._picks.has(["mitts", "gold"]):
		return "the wardrobe at home does not have what was bought: %s" % [home._picks.keys()]
	home.close()
	if not Wardrobe.put_on({"coat": "", "hat": "", "wool": "", "mitts": ""}, get_tree()) or g.coins != 3 or player.body._key.contains("_"):
		return "going back to the old clothes cost something, or did not happen"
	if not Wardrobe.put_on({"coat": "blue", "hat": "muffs", "wool": "", "mitts": ""}, get_tree()) or g.coins != 3:
		return "clothes already paid for cost again"
	if Wardrobe.put_on({"coat": "plum", "hat": "", "wool": "", "mitts": ""}, get_tree()) or g.wear.coat != "blue":
		return "a coat for 12 was bought with 3 coins"
	arm.queue_free()
	return ""
