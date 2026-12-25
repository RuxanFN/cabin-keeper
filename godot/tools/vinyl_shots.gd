extends Node
## Dev helper: `godot --path godot -- --inn --all-up --vinyl-shots <existing dir> [browse|hands|close]` saves the record corner: the shelf, browsing it,
## a record in the hands and one on the player. Added by mountain_inn.gd.

var dir := ""
var inn: Node3D
var cam: Camera3D
var p: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(4.0).timeout
	inn = get_parent().get_node("Inn")
	p = get_tree().get_first_node_in_group("player") as Node3D
	GameState.n["fire"] = 95.0
	cam = Camera3D.new()
	cam.fov = 60
	cam.near = 0.03
	add_child(cam)
	GameState.g["tutDone"] = true
	GameState.g["platter"] = Vinyl.FIRST
	var v: Vinyl = inn.get_node("Vinyl")
	p.global_position = inn.to_global(Vector3(2.9, 0.1, -1.3))
	var args := OS.get_cmdline_user_args()
	var i_ := args.find("--vinyl-shots") + 2
	var part: String = args[i_] if i_ < args.size() else ""   # browse, hands or close: one of the three, to run them side by side
	if part in ["", "browse"]:
		await _browse(v)
	if part in ["", "hands"]:
		await _in_hands(v)
	if part in ["", "close"]:
		await _close(v)
	get_tree().quit()


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _to(v: Vinyl, i: int) -> void:
	while v.pick != i:
		v.flip(1)
	await _until(func(): return v._view >= 1.0 and v._out[i] >= 1.0)


func _browse(v: Vinyl) -> void:
	await _eyes("seen", Vector3(3.3, 1.45, -2.8))
	v.use_shelf(p)
	for i in [0, 5, 7, 14]:
		await _to(v, i)
		await _snap("browse_%02d" % i)
	v.flip(1)
	for i in 5:   # a flip, caught on the way: slowed down, a picture takes longer than the flip
		await get_tree().create_timer(0.08).timeout
		get_tree().paused = true
		await _snap("flip_%d" % i)
		get_tree().paused = false
	v._close()
	await _until(func(): return v._view == 0.0)


func _in_hands(v: Vinyl) -> void:
	v.use_shelf(p)
	await _to(v, 2)
	v.take()
	await _until(func(): return v._view == 0.0)
	await get_tree().create_timer(0.6).timeout
	await _eyes("hands", Vector3(1.0, 1.4, -2.8))
	await _eyes("hands_player", Vector3(3.55, 0.85, -2.35))
	v.use_player()
	for i in 6:
		await get_tree().create_timer(0.2).timeout
		get_tree().paused = true
		await _snap("change_%d" % i)
		get_tree().paused = false


func _close(v: Vinyl) -> void:
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	GameState.n["handsFree"] = true
	p.hands.set_shown(false)
	cam.make_current()
	v.use_player()
	await _until(func(): return Sfx.record_on())
	for c in [["corner", Vector3(1.9, 1.7, -0.6), Vector3(3.4, 1.4, -2.7)], ["shelf_right", Vector3(3.6, 1.9, -1.9), Vector3(3.15, 1.6, -2.85)], ["shelf_wall", Vector3(2.76, 1.6, -2.45), Vector3(3.0, 1.55, -2.95)],
			["shelf_under", Vector3(3.0, 1.2, -2.5), Vector3(3.2, 1.45, -2.92)], ["disc", Vector3(3.15, 1.15, -1.75), Vector3(3.55, 0.78, -2.33)], ["disc_near", Vector3(3.22, 1.0, -2.42), Vector3(3.56, 0.77, -2.33)]]:
		await _view(c[0], c[1], c[2])
	Sfx.stop_music()
	await get_tree().create_timer(1.0).timeout
	await _view("disc_parked", Vector3(3.22, 1.0, -2.42), Vector3(3.56, 0.77, -2.33))


func _view(file: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(inn.to_global(from), inn.to_global(to))
	await get_tree().create_timer(0.5).timeout
	await _snap(file)


## Through the keeper's own eyes, looking at `to`.
func _eyes(file: String, to: Vector3) -> void:
	var d: Vector3 = inn.to_global(to) - p.cam.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().create_timer(0.8).timeout
	await _snap(file)


func _snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))
