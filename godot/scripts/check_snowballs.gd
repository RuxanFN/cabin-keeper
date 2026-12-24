extends Node
## `--inn --check` (part `inn`): snowballs. The right mouse button packs one only with empty hands on snow; let go it flies, and lands on the wall it
## was thrown at with a mark, in a pine (whose snow falls), on a guest (who says something), and one thrown back meets the
## keeper. Called by world.gd; run() returns "" or why it failed.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var was := player.global_transform
	var pitch: float = player.cam.rotation.x
	var sel = GameState.n.get("sel")
	var had = GameState.g.get("hasShovel", false)
	var free = GameState.n.get("handsFree", false)
	GameState.ui_open = false
	var sb := get_tree().get_first_node_in_group("snowballs") as Snowballs
	var why := "the keeper has no Snowballs" if sb == null else await _run(sb, player, inn)
	if sb:
		sb._drop_it()
	player.global_transform = was
	player.cam.rotation.x = pitch
	GameState.g["hasShovel"] = had
	GameState.n["sel"] = sel
	GameState.n["handsFree"] = free
	queue_free()
	return why


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _fly(sb: Snowballs) -> void:
	var until := Time.get_ticks_msec() + 8000
	while not sb.balls.is_empty() and Time.get_ticks_msec() < until:
		await get_tree().physics_frame


func _run(sb: Snowballs, player: Node3D, inn: Node3D) -> String:
	player.global_position = inn.to_global(Vector3(-3.0, 0.4, 9.5))
	player.rotation.y = 0.0
	await _frames(40)
	if not sb.on_snow():
		return "the yard at %s is no snow to a snowball" % player.global_position
	GameState.g["hasShovel"] = true
	await get_tree().process_frame
	await get_tree().process_frame   # Hands takes up what is new
	if sb.scoop():
		return "a snowball was scooped with the shovel in hand"
	GameState.n["handsFree"] = true
	if not sb.scoop():
		return "empty hands on snow packed no snowball"
	await _frames(20)
	if player.hands.held_key != "snowball" or player.hands.held == null:
		return "the mitten holds '%s', not the snowball" % player.hands.held_key
	sb._let_go = true
	var until := Time.get_ticks_msec() + 4000
	while sb.balls.is_empty() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if sb.balls.is_empty():
		return "letting go threw nothing"
	await _fly(sb)
	await get_tree().create_timer(0.5).timeout
	if sb.hold >= 0.0 or player.hands.extra != "" or player.hands.held_key_now() != "":
		return "the hand is not empty after the throw"
	# a wall: a mark stays on it
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(4, 4, 0.2)
	wall.add_child(cs)
	inn.get_parent().add_child(wall)
	wall.global_position = Vector3(0, 60, 0)
	await _frames(2)
	sb.hit = {}
	sb.launch(Vector3(0, 60, 4), Vector3(0, 1.5, -14), player)
	await _fly(sb)
	var stuck := wall.get_child_count() - 1
	wall.queue_free()
	if sb.hit.get("on") != "wall" or stuck != 1:
		return "a snowball at a wall ended on %s with %d marks" % [sb.hit, stuck]
	# a pine
	var pines := sb._pines()
	if pines.is_empty():
		return "no pines within a throw of the yard"
	var t: Dictionary = pines[0]
	sb.hit = {}
	var mid: Vector3 = t.foot + Vector3.UP * float(t.tall) * 0.45
	sb.launch(mid + Vector3(0, 0.4, float(t.wide) + 0.6), Vector3(0, 0, -9), player)
	await _fly(sb)
	if sb.hit.get("on") != "tree":
		return "a snowball into a pine's boughs ended on %s" % sb.hit
	if sb._snow[0]._all.all(func(l): return l.is_empty()):
		return "the pine dropped no snow"
	# one thrown back at the keeper
	sb.hit = {}
	var feet := player.global_position
	sb.launch(feet + Vector3(0, 1.3, -3), Vector3(0, 0.8, 9), inn)
	await _fly(sb)
	if sb.hit.get("on") != "keeper":
		return "a snowball thrown at the keeper ended on %s" % sb.hit
	# a person, standing in for a guest in the yard
	var got := {"said": ""}
	var p := _Stand.new()
	p.got = got
	p.torso = Node3D.new()
	p.add_child(p.torso)
	inn.get_parent().add_child(p)
	p.mgr = Guests.new()
	p.global_position = feet + Vector3(0, 0, -4)
	sb.hit = {}
	sb.launch(feet + Vector3(0, 1.3, -1), Vector3(0, 1.0, -9), player)
	await _fly(sb)
	var marked := p.torso.get_child_count()
	p.mgr.free()
	p.mgr = null
	p.free()
	if sb.hit.get("on") != "person" or got.said == "" or marked != 1:
		return "a snowball at a guest ended on %s; they said '%s', %d marks" % [sb.hit, got.said, marked]
	return ""


class _Stand extends Guest:
	var got: Dictionary

	func _ready() -> void:
		add_to_group("guests")

	func _process(_dt: float) -> void:
		pass

	func _physics_process(_dt: float) -> void:
		pass

	func say(text: String, _dur := 3.4) -> void:
		got.said = text
