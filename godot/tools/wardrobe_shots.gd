extends Node
## Dev helper: `godot --path godot -- --inn --wardrobe-shots <dir> [--grandson]`: the wardrobe as it opens and with things tried on, the
## keeper outside in several outfits, and the first-person arms.

var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(5.0).timeout.connect(_go)


func _snap(name: String, wait := 0.5) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _go() -> void:
	var p: Node3D = get_tree().get_first_node_in_group("player")
	var inn: Node3D = get_parent().get_node("Inn")
	GameState.g["tutDone"] = true
	GameState.g["coins"] = 60
	p.global_position = inn.to_global(Vector3(0.7, 0.3, 1.5))
	p.rotation.y = PI
	await _snap("a_rail")
	var home := WardrobeScreen.new()   # at home: what you own
	add_child(home)
	await _snap("b_home", 1.0)
	home.close()
	var ws := WardrobeScreen.new()
	ws.shop = true
	add_child(ws)
	await _snap("b_open", 1.0)
	var hats: Array = Wardrobe.HATS[Wardrobe.who()].keys()
	var t0 := Time.get_ticks_msec()
	ws.pick("hat", hats[1])
	print("SCRIPT a new hat took %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	ws.pick("coat", "gold")
	print("SCRIPT a dye took %d ms" % (Time.get_ticks_msec() - t0))
	ws.pick("mitts", "blue")
	await _snap("c_tried")
	ws._go.pressed.emit()
	var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
	hud.hide()
	p.global_position = inn.to_global(Vector3(2.4, 0.3, 3.9))
	p.rotation.y = PI
	GameState.g["hasShovel"] = true
	p.hands.select_slot("shovel")
	await _snap("d_hands", 1.0)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.global_position = inn.to_global(Vector3(2.4, 1.5, 7.0))
	cam.look_at(inn.to_global(Vector3(2.4, 1.05, 3.9)))
	cam.make_current()
	p.hands.set_shown(false)
	p.body.qa_whole = true
	var fits := [{"coat": "gold", "hat": hats[1], "wool": "", "mitts": "blue"}, {"coat": "plum", "hat": hats[2], "wool": "oat", "mitts": "oat"},
		{"coat": "blue", "hat": "", "wool": "gold", "mitts": "gold"}, {"coat": "oat", "hat": hats[1], "wool": "red", "mitts": "red"},
		{"coat": "coal", "hat": hats[2], "wool": "red", "mitts": "coal"}, {"coat": "frost", "hat": "", "wool": "frost", "mitts": "coal"}]
	GameState.g["coins"] = 999
	for i in fits.size():
		Wardrobe.put_on(fits[i], get_tree())
		await _snap("e_fit%d" % i, 0.8)
	get_tree().quit(0)
