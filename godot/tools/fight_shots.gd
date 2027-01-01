extends Node
## Dev helper: `godot --path godot -- --inn --rank 7 --fight-shots <existing dir>` saves strips of a cast and a whole fight from the keeper's eyes, walks
## over Ada's ice (it prints where each walk ended) and the bonfire and the brazier by day and by night. Added by mountain_inn.gd;
## tools/village_play.gd uses `strips` for the same on the lake.

var dir := ""
var _sheet: Array[Image] = []
var _full: Array[Image] = []


func _ready() -> void:
	if get_parent() is Pond:   # on the lake only `strips` is wanted
		return
	await _wait(4.0)
	var inn: Node3D = get_parent().get_node("Inn")
	var pond: Pond = inn.get_node("Pond")
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	GameState.g["hasRod"] = true
	GameState.g["ice"] = PondIce.HITS
	pond.ice.show_ice()
	_bare()
	NightClock.hold = 22.0
	p.global_position = pond.to_global(Vector3(Pond.DOCK_X, 0.3, Pond.DOCK1 + 0.4))
	p.rotation.y = pond.global_rotation.y
	p.cam.rotation.x = -0.5
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false
	await _wait(1.5)
	await strips(pond.fishing, "pond")
	GameState.n["handsFree"] = true
	GameState.g["lineCatch"] = ""
	for w in [["shore", Vector3(3.0, 0.4, -7.2), Vector3(0.6, 0, -10.4)], ["across", Vector3(0.6, 0.4, -10.4), Vector3(-3.4, 0, -10.6)],
			["hole", Vector3(1.2, 0.4, -9.2), Vector3(-1.05, 0, -8.85)], ["hole_far", Vector3(-1.05, 0.4, -11.0), Vector3(-1.05, 0, -7.0)],
			["dock_right", Vector3(1.4, 0.4, -7.7), Vector3(-1.5, 0, -7.7)], ["dock_left", Vector3(-3.0, 0.4, -7.9), Vector3(0.8, 0, -7.5)],
			["home", Vector3(1.0, 0.4, -10.0), Vector3(3.0, 0, -6.6)], ["off_dock", Vector3(-1.05, 0.5, -7.2), Vector3(1.6, 0, -8.6)]]:
		p.global_position = pond.to_global(w[1])
		p.velocity = Vector3.ZERO
		var d: Vector3 = pond.global_basis * (w[2] - w[1])
		p.rotation.y = atan2(-d.x, -d.z)
		p.cam.rotation.x = -0.45
		await _wait(0.5)
		Input.action_press("forward")
		var t := 0.0
		while t < 2.5 and Vector2(pond.to_local(p.global_position).x - w[2].x, pond.to_local(p.global_position).z - w[2].z).length() > 0.25:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		Input.action_release("forward")
		await _wait(0.3)
		print("ice walk %s: to %s, ended %s, on %s, floor %s" % [w[0], w[2], pond.to_local(p.global_position).snappedf(0.01), Sfx.underfoot(p.global_position), p.is_on_floor()])
		await _snap("ice_" + w[0])
	GameState.n["brazier"] = true
	GameState.n["pit"] = true
	GameState.n["wood"] = 3
	p.hands.set_shown(false)
	var pit := get_tree().root.find_children("*", "Bonfire", true, false)[0] as Node3D
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	for h in [22.0, 12.5]:
		NightClock.hold = h
		await _wait(5.0)
		for v in [["bonfire", pit.global_position + Vector3.UP * 0.5, 2.6], ["brazier", pond.to_global(Vector3(Pond.BRAZIER_AT.x, 0.7, Pond.BRAZIER_AT.y)), 1.7]]:
			for k in 2:
				cam.global_position = v[1] + (pond.global_basis * Vector3(0.7, 0.35, 0.75)).normalized() * float(v[2]) * (1.0 if k == 0 else 2.2)
				cam.look_at(v[1])
				cam.make_current()
				await _wait(1.0)
				await _snap("%s_%s_%d" % [v[0], "night" if h > 20.0 else "day", k])
	get_tree().quit()


func _bare() -> void:
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.layer > 0 and not l.has_method("word") and not l.has_method("_draw_pad"):   # all but the fight's own bar
			l.visible = false


## A cast and a fight: a run, the rod led the wrong way till it is red, and the fish brought in.
func strips(f: Fishing, name_: String) -> void:
	_bare()
	f.find_chance = 0.0
	f.autopilot = false
	f.press_or_cast()
	for s in [0.02, 0.1, 0.2, 0.28, 0.34, 0.4, 0.46, 0.52, 0.56, 0.6, 0.64, 0.7, 0.8, 0.95, 1.1, 1.24]:
		while f.phase == "cast" and f.t < s:
			await get_tree().process_frame
		await _frame()
	await _save(name_ + "_cast")
	while f.phase == "cast":
		await get_tree().process_frame
	f.bite_at = 0.8
	await _wait(0.5)
	await _frame()
	while f.phase != "bite":
		await get_tree().process_frame
	await _wait(0.3)
	await _frame()
	f.fish = "trout"
	f.press()
	f.autopilot = true
	for i in 4:
		await _wait(0.35)
		await _frame()
	f.run = 0.9
	f.ft = 1.1
	f.tx = 92.0 if f.fx < 56.0 else 20.0
	f.ty = 20.0
	f.autopilot = false
	f.force_reel = 0
	for i in 3:
		f.cx = f.fx
		await _wait(0.3)
		await _frame()
	f.force_reel = 1
	f.cx = 6.0 if f.fx > 56.0 else 106.0
	for i in 8:
		await _wait(0.1)
		if f.tension > f.band().y:
			break
	await _frame()
	f.force_reel = -1
	f.autopilot = true
	for i in 30:
		if f.phase != "reel":
			break
		if i % 4 == 0:
			await _frame()
		await _wait(0.25)
	for i in 3:
		await _wait(0.2)
		await _frame()
	await _save(name_ + "_fight")
	f.autopilot = false


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))


func _frame() -> void:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGBA8)
	_full.append(i.duplicate())
	i.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	_sheet.append(i)


func _save(n: String) -> void:
	var out := Image.create(640 * 4, 360 * ceili(_sheet.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in _sheet.size():
		out.blit_rect(_sheet[i], Rect2i(0, 0, 640, 360), Vector2i(i % 4 * 640, i / 4 * 360))
	out.save_png(dir.path_join(n + ".png"))
	for i in _full.size():
		_full[i].save_jpg(dir.path_join("%s_%02d.jpg" % [n, i]), 0.9)
	_full.clear()
	_sheet.clear()
