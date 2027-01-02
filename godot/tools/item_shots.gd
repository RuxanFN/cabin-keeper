extends Node
## Dev helper: `godot --path godot -- --inn --item-shots <existing dir> [lanterns] [--hour 12] [--fog]` (lanterns: only those, close up) saves close-ups, without the HUD, of Kevin's Tripo props
## (tripo_items.glb), Ada's fishing rod and a bowl of soup: held indoors and out, and in their places round the inn. Added by mountain_inn.gd.

var dir := ""

const HELD := ["bowl", "axe", "shovel", "lantern", "rod"]
const PLACES := [   # [file, what to look at (cabin coordinates), from where, relative to it]
	["axe_block", ToolSpots.AXE_AT, Vector3(1.1, 0.5, 1.2)], ["axe_block_side", ToolSpots.AXE_AT, Vector3(-1.3, 0.3, 0.6)],
	["shovel_door", ToolSpots.SHOVEL_AT + Vector3(0, 0.6, 0), Vector3(-0.5, 0.4, 1.6)], ["shovel_door_side", ToolSpots.SHOVEL_AT + Vector3(0, 0.6, 0), Vector3(1.5, 0.1, 0.5)],
	["lantern_pantry", Vector3(-3.39, 1.4, -2.89), Vector3(0.55, 0.12, 0.45)],
	["rock", Vector3(3.9, 0.4, 7.7), Vector3(-1.6, 0.9, 1.9)], ["rock_porch", Vector3(3.9, 0.4, 7.7), Vector3(-1.0, 1.1, -2.2)]]


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	for k in ["innsign", "sauna"]:   # bought, for their lanterns
		GameState.g.up[k] = 1
	GameState.n["sauna"] = true
	for d: Node in get_tree().root.find_children("*", "", true, false):
		if d.get_script() == InnDress:
			d.call("refresh")
	GameState.n["fire"] = 95.0
	var args := OS.get_cmdline_user_args()
	var lanterns := "lanterns" in args
	if "--hour" in args:
		NightClock.hold = float(args[args.find("--hour") + 1])
	if "--fog" in args:
		GameState.n["event"] = "fog"
	for where in [["out", Vector3(1.2, 0.1, 5.2), PI], ["in", Vector3(0.6, 0.1, 1.0), 0.0]]:
		for t in (["lantern"] if lanterns else HELD):
			player.global_position = inn.to_global(where[1])
			player.rotation.y = where[2]
			GameState.g["hasAxe"] = t == "axe"
			GameState.g["hasShovel"] = t == "shovel"
			GameState.g["hasRod"] = t == "rod"
			GameState.n["lantern"] = t == "lantern"
			GameState.n["bowl"] = t == "bowl"
			GameState.n["bowlDish"] = "soup" if where[0] == "in" else "chowder"
			GameState.n["sel"] = t
			GameState.n["handsFree"] = false
			await get_tree().create_timer(0.8).timeout
			await _snap("held_%s_%s" % [where[0], t])
	if lanterns:
		await _lanterns(player)
		return
	for p: Pond in get_tree().root.find_children("*", "", true, false).filter(func(d): return d is Pond and not d is LakePond):   # a cast off the dock, the line in the water
		player.global_position = p.to_global(Vector3(Pond.DOCK_X, 0.3, Pond.DOCK1 + 0.4))
		player.rotation.y = p.global_rotation.y
		p.fishing.press_or_cast()
		await get_tree().create_timer(1.6).timeout
		await _snap("held_cast_rod")
		p.fishing.stop()
	GameState.g["hasRod"] = false
	GameState.g["hasShovel"] = true   # a shovelful of snow: biting, carried, tipped off
	GameState.n["sel"] = "shovel"
	GameState.n["lantern"] = false
	await get_tree().create_timer(0.8).timeout
	var snow: Node = null   # PorchSnow clears `scoop` every frame
	for d: Node in get_tree().root.find_children("*", "", true, false):
		if d.get_script() == PorchSnow:
			snow = d
			snow.process_mode = Node.PROCESS_MODE_DISABLED
	for t in [0.12, 0.28, 0.4]:
		for i in 6:
			player.hands.scoop = {"t": t, "load": 0.9}
			await get_tree().process_frame
		await _snap("held_scoop_%d" % int(t * 100))
	player.hands.scoop = {}
	if snow:
		snow.process_mode = Node.PROCESS_MODE_INHERIT
	for k in ["hasAxe", "hasShovel", "hasRod"]:
		GameState.g[k] = false
	GameState.n["lantern"] = false
	GameState.n["handsFree"] = true
	var cam := Camera3D.new()
	cam.fov = 45
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	player.hands.set_shown(false)
	var lamp := OmniLight3D.new()   # a soft studio light by the camera, so a night shot shows the model
	lamp.light_energy = 0.7
	lamp.omni_range = 5.0
	cam.add_child(lamp)
	var places: Array = PLACES.duplicate()
	for n in get_tree().root.find_children("LanternBody", "MeshInstance3D", true, false):
		var at: Vector3 = inn.to_local((n as Node3D).global_position)
		if n.get_viewport() == get_viewport() and (n as Node3D).is_visible_in_tree() and at.distance_to(Vector3(-3.39, 1.26, -2.89)) > 0.5:
			places.append(["lantern_at_%d_%d" % [roundi(at.x), roundi(at.z)], at + Vector3(0, 0.15, 0), Vector3(0.6, 0.15, 0.7)])
	for n in get_tree().root.find_children("RackRod", "Node3D", true, false):   # Ada's rod on its rack by the pond
		var b := (n as Node3D).global_basis
		var o := (n as Node3D).global_position
		for v in [["rack", 0.6, 1.9, 0.5], ["rack_reel", 0.25, 0.55, 0.3], ["rack_side", 0.6, 0.6, 1.3], ["rack_foot", 0.02, 0.6, 0.35]]:   # [file, how far up the rod, back from its reel's side, across]
			var on := o + b.y * float(v[1])
			places.append([v[0], inn.to_local(on), inn.global_basis.inverse() * (-b.z * float(v[2]) + b.x * float(v[3]) + Vector3.UP * 0.25)])
	for p in places:
		cam.global_position = inn.to_global(p[1] + p[2])
		cam.look_at(inn.to_global(p[1]))
		await get_tree().create_timer(0.5).timeout
		await _snap(p[0])
	get_tree().quit()


## Each lantern that hangs, stands or is lit round the cabin: near, nearer, and its flame a moment later.
func _lanterns(player: Node3D) -> void:
	GameState.n["lantern"] = false
	GameState.n["handsFree"] = true
	player.hands.set_shown(false)
	var cam := Camera3D.new()
	cam.fov = 45
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	var seen := {}
	for it in get_tree().root.find_children("LanternBody", "MeshInstance3D", true, false) + get_tree().root.find_children("LampBody", "MeshInstance3D", true, false):
		if not is_instance_valid(it):   # the held one went with its slot
			continue
		var n := it as Node3D
		var at: Vector3 = n.global_position + Vector3.UP * 0.10 if n.name == "LanternBody" else n.get_parent().find_child("LightAt", true, false).global_position
		if n.get_viewport() != get_viewport() or not n.is_visible_in_tree() or at.distance_to(player.global_position) > 60.0 or seen.size() > 11:
			continue
		var id := "%s_%d" % [n.name, seen.size()]
		seen[id] = at
		for d in [["a", Vector3(0.50, 0.18, 0.65)], ["b", Vector3(0.10, 0.06, 0.30)], ["c", Vector3(0.10, 0.06, 0.30)]]:
			cam.global_position = at + d[1] * (2.0 if n.name == "LampBody" else 1.0)
			cam.look_at(at)
			await get_tree().create_timer(0.35).timeout
			await _snap("%s_%s" % [id, d[0]])
		if seen.size() == 1 or n.name == "LampBody" and not "LampBody_film" in seen:   # the flame as it moves, ten pictures
			if n.name == "LampBody":
				seen["LampBody_film"] = at
			for i in 10:
				await get_tree().create_timer(0.1).timeout
				await _snap("film_%s_%d" % [n.name, i])
	print("LANTERNS ", seen)
	get_tree().quit()


func _snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))
