extends Node
## Dev helper: `godot --path godot -- --inn --all-up --vinyl-shots <existing dir> [browse|hands|close|deck|drag|near|play|check]` saves the record corner: the shelf, browsing it,
## a record in the hands and one on the player. `deck [from to step]` is the player being used, a picture every `step` of VinylDeck.t.
## `drag` is the mouse dragging a record on and off, a picture at every stop.
## `play` is all of it in real time (film it: `--write-movie out.avi --fixed-fps 30`), `check` only runs check_vinyl.gd. Added by mountain_inn.gd.

var dir := ""
var inn: Node3D
var cam: Camera3D
var p: Node3D
var _shot := 0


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
	if part == "check":
		print("vinyl check: ", await load("res://scripts/check_vinyl.gd").new().run(self, p, inn))
	if part == "near":
		await _near(v)
	if part == "drag":
		await _drag(v)
	if part == "play":
		await _play(v)
	if part in ["", "deck"]:
		await _deck(v, args.slice(i_ + 1))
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


## In real time: one put on, the next in its place, and that one taken off.
func _play(v: Vinyl) -> void:
	GameState.g["platter"] = ""
	for song in ["Paws in the Snow", "Red Sled"]:
		GameState.n["vinyl"] = song
		v.use_player(p)
		if Vinyl.platter() != "":
			await _take_off(v)
		for step in [1.0, 2.0, 3.0]:
			await _until(func(): return v.deck.t == step and v.deck.title == song)
			await get_tree().create_timer(0.4).timeout
			v.deck.press()
		await _until(func(): return Sfx.record_on() and v._view == 0.0)
		await get_tree().create_timer(0.6).timeout
	GameState.n["vinyl"] = ""
	v.use_player(p)
	await _take_off(v)
	await _until(func(): return v._view == 0.0 and not v.deck.open)
	await get_tree().create_timer(0.6).timeout


func _drag(v: Vinyl) -> void:
	var d := v.deck
	GameState.g["platter"] = ""
	GameState.n["vinyl"] = "Paws in the Snow"
	v.use_player(p)
	await _until(func(): return d.t == 1.0 and v._view == 1.0)
	for i in 3:
		if i == 1:
			d.grab()
			d.drop()
		else:
			await _pull(d, i, 1.0, "on_%d" % i)
		await _until(func(): return d.t == [2.0, 3.0, 5.0][i])
	await _until(func(): return v._view == 0.0)
	v.use_player(p)
	await _until(func(): return d.t == 3.0 and v._view == 1.0)
	await _pull(d, 1, -1.0, "off_1")
	await _until(func(): return d.t == 2.0)
	await _pull(d, 0, -1.0, "off_0")
	await _until(func(): return v._view == 0.0)
	print("drag done, in hand: ", Vinyl.in_hand())


## Holds the left button through VinylDeck.DRAWS[i], forward or backward, and says how far the mouse went and the thing with it.
func _pull(d: VinylDeck, i: int, way: float, file: String) -> void:
	var span: Vector2 = VinylDeck.DRAWS[i]
	var by := (d._seen(span.y) - d._seen(span.x)) * way
	d.grab()
	await _snap(file + "_grab")
	await get_tree().create_timer(0.7).timeout
	for k in 2:
		var from := d._seen(d.t)
		for j in 10:
			d.drag(by / 20.0)
			await get_tree().process_frame
		await get_tree().create_timer(0.6).timeout
		await _snap("%s_%d" % [file, k])
		print("%s %d: mouse %s, moved %s, t %.2f" % [file, k, by / 2.0, d._seen(d.t) - from, d.t])
	d.drop()


func _take_off(v: Vinyl) -> void:
	for step in [3.0, 2.0]:
		await _until(func(): return v.deck.t == step)
		await get_tree().create_timer(0.4).timeout
		v.deck.press()


## The whole of it, from the sleeve coming up to the needle in the groove, stopped at each picture.
func _deck(v: Vinyl, span: Array) -> void:
	var from := float(span[0]) if span.size() > 2 else 0.2
	var to := float(span[1]) if span.size() > 2 else 4.4
	var step := float(span[2]) if span.size() > 2 else 0.2
	GameState.g["platter"] = ""
	GameState.n["vinyl"] = "Paws in the Snow"
	v.use_player(p)
	await _until(func(): return v._view >= 1.0)
	v.deck.set_process(false)
	var t := from
	while t <= to + 0.001:
		v.deck.t = t
		v.deck.goal = maxf(ceilf(t), 1.0)
		v.deck._swing = clampf((t - 3.24) / 0.76, 0.0, 1.0)
		v.deck.place()
		await get_tree().process_frame
		await _snap("deck_%03d" % roundi(t * 100))
		t += step
	v.deck.set_process(true)
	v._close()
	GameState.n["vinyl"] = ""
	GameState.g["platter"] = Vinyl.FIRST
	await _until(func(): return v._view == 0.0)


func _close(v: Vinyl) -> void:
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	GameState.n["handsFree"] = true
	p.hands.set_shown(false)
	cam.make_current()
	Sfx.play_record(Vinyl.FIRST)
	for c in [["corner", Vector3(1.9, 1.7, -0.6), Vector3(3.4, 1.4, -2.7)], ["shelf_right", Vector3(3.6, 1.9, -1.9), Vector3(3.15, 1.6, -2.85)], ["shelf_wall", Vector3(2.76, 1.6, -2.45), Vector3(3.0, 1.55, -2.95)],
			["shelf_under", Vector3(3.0, 1.2, -2.5), Vector3(3.2, 1.45, -2.92)], ["disc", Vector3(3.15, 1.15, -1.75), Vector3(3.55, 0.78, -2.33)], ["disc_near", Vector3(3.22, 1.0, -2.42), Vector3(3.56, 0.77, -2.33)]]:
		await _view(c[0], c[1], c[2])
	Sfx.stop_music()
	await get_tree().create_timer(1.0).timeout
	await _view("disc_parked", Vector3(3.22, 1.0, -2.42), Vector3(3.56, 0.77, -2.33))


## The hands at work, from close by: [t, from, to] in the gramophone's space.
func _near(v: Vinyl) -> void:
	GameState.g["platter"] = ""
	GameState.n["vinyl"] = "Red Sled"
	v.use_player(p)
	v.deck.set_process(false)
	await _until(func(): return v._view >= 1.0)
	cam.make_current()
	cam.fov = 40
	for c in [[1.0, Vector3(-0.45, 1.2, 0.6), Vector3(-0.2, 1.05, 0.42)], [1.45, Vector3(0.4, 1.25, 0.7), Vector3(0.08, 1.05, 0.40)], [1.45, Vector3(0.25, 1.15, 0.0), Vector3(0.05, 1.05, 0.42)], [2.0, Vector3(0.45, 1.2, 0.35), Vector3(0.18, 1.02, 0.42)],
			[2.85, Vector3(0.05, 0.86, 0.5), Vector3(0.08, 0.79, 0.03)], [2.85, Vector3(0.45, 0.9, 0.15), Vector3(0.1, 0.79, 0.03)], [3.0, Vector3(0.32, 0.86, 0.3), Vector3(0.14, 0.78, 0.02)], [3.3, Vector3(0.1, 0.88, 0.45), Vector3(0.17, 0.79, 0.03)], [3.3, Vector3(0.62, 0.95, 0.10), Vector3(0.2, 0.84, 0.05)],
			[3.5, Vector3(0.05, 0.84, 0.55), Vector3(0.14, 0.82, 0.08)], [3.74, Vector3(-0.15, 0.85, 0.3), Vector3(0.05, 0.78, 0.08)], [3.74, Vector3(0.15, 0.82, 0.5), Vector3(0.1, 0.80, 0.09)], [4.0, Vector3(0.0, 0.80, 0.36), Vector3(0.05, 0.775, 0.09)]]:
		v.deck.t = c[0]
		v.deck._swing = clampf((c[0] - 3.24) / 0.76, 0.0, 1.0)
		v.deck.place()
		cam.look_at_from_position(v.deck.to_global(c[1]), v.deck.to_global(c[2]))
		await get_tree().process_frame
		await _snap("near_%02d" % _shot)
		_shot += 1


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
