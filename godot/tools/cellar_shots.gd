extends Node
## Dev helper: `python godot/tools/quiet_run.py godot_console --path godot -- --inn --mute --cellar-shots <existing dir>`: the secret cellar
## (cellar.gd) step by step: the bookcase, the way down at the times in QA_CELLAR ("down@1.0,down@4.6,up@1.2,room", all of them without it),
## and the cellar from a few places.

const ALL := "case,floor,down@0.9,down@1.2,down@2.6,down@4.35,down@4.9,down@5.6,down@6.4,down@7.2,down@8.0,down@9.2,up@1.2,up@2.2,up@3.0,up@4.6,room,casks,desk,larder,stairs,drink"
const VIEWS := {"case": [Vector3(-0.45, 1.65, 0.4), Vector3(-0.5, 1.15, 2.9), 60.0], "floor": [Vector3(-0.6, 1.5, 0.5), Vector3(-0.6, 0.0, 1.75), 60.0], "room": [Vector3(0.1, -1.15, 0.9), Vector3(-3.6, -1.9, -0.7), 78.0],
	"casks": [Vector3(-2.4, -1.35, 0.5), Vector3(-2.4, -2.05, -1.2), 62.0], "desk": [Vector3(-1.0, -1.25, 0.35), Vector3(0.2, -2.0, -0.6), 55.0], "larder": [Vector3(-1.9, -1.3, 0.8), Vector3(-3.8, -1.8, 0.75), 62.0],
	"stairs": [Vector3(-3.1, -1.2, 0.1), Vector3(-0.7, -1.5, 1.8), 70.0]}

var dir := ""


func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var inn := get_parent().get_node("Inn") as Node3D
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	GameState.g["tutDone"] = true
	GameState.g["night"] = 9
	GameState.g["coins"] = 100
	GameState.g["cellar"] = [[int(GameState.g.night) - 6, 6], [int(GameState.g.night) - 1, 6], null]
	GameState.n["fire"] = 95.0
	var args := OS.get_cmdline_user_args()
	if "--hour" in args:
		NightClock.hold = float(args[args.find("--hour") + 1])
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		h.visible = false
	var c := Cellar.inst
	var cam := Camera3D.new()
	cam.near = 0.03
	add_child(cam)
	player.global_position = inn.to_global(Vector3(-0.5, 0.05, 0.6))
	player.rotation.y = inn.global_rotation.y + PI
	player.cam.rotation = Vector3.ZERO
	await get_tree().create_timer(2.5).timeout
	for s in (OS.get_environment("QA_CELLAR") if OS.has_environment("QA_CELLAR") else ALL).split(","):
		if s == "probe":   # what lies in the way of the hole
			var hole := inn.global_transform * AABB(Vector3(-1.3, -0.9, 1.28), Vector3(1.4, 0.88, 0.85))
			for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				if m.mesh and m.is_visible_in_tree() and not c.is_ancestor_of(m) and (m.global_transform * m.get_aabb()).intersects(hole):
					var f := m.mesh.get_faces() if not m.mesh is PlaneMesh else PackedVector3Array()
					var hits := 0
					var top := -9.0
					for k in range(0, f.size(), 3):
						var tri := AABB(m.global_transform * f[k], Vector3.ZERO).expand(m.global_transform * f[k + 1]).expand(m.global_transform * f[k + 2])
						if tri.intersects(hole):
							hits += 1
							top = maxf(top, inn.to_local(tri.end).y)
					if hits:
						print("PROBE %s  %s  tris %d of %d, top %.2f, surfaces %d, over %s" % [m.get_path(), m.mesh.get_class(), hits, f.size() / 3, top, m.mesh.get_surface_count(), m.material_override])
			continue
		if s.begins_with("film"):   # as it plays, a picture every 0.4 s
			c.set_process(true)
			player.global_position = inn.to_global(Cellar.FOOT if s == "film_up" else Vector3(-0.5, 0.05, 0.6))
			c.down = s == "film_up"
			player.cam.make_current()
			await get_tree().process_frame
			(c.go_up if c.down else c.go_down).call(player)
			var next := 0.0
			while c.state != "":
				await RenderingServer.frame_post_draw
				if c._t >= next:
					var im := get_viewport().get_texture().get_image()
					im.resize(960, 540)
					im.save_jpg(dir.path_join("%s_%04.1f.jpg" % [s, c._t]), 0.88)
					next += 0.4
			continue
		if "@" in s:
			c.set_process(false)
			c.down = s.begins_with("up")
			if c.down:
				player.global_position = inn.to_global(Cellar.FOOT)
				c.go_up(player)
			else:
				player.global_position = inn.to_global(Vector3(-0.5, 0.05, 0.6))
				player.cam.make_current()
				GameState.g["cellarFound"] = false
				GameState.n["cat_pos"] = null
				c.go_down(player)
			if c.state == "":
				print("CELLAR SHOT %s: would not start (%s)" % [s, c.why_not()])
				continue
			c.pose(float(s.get_slice("@", 1)))
			c._cam.make_current()
			await _snap(s.replace("@", "_"))
			c.state = ""
			c.hinge.rotation.x = 0.0
			c.hinge.position.y = 0.0
			c._book.rotation.x = 0.0
			c._arm.visible = false
			c.down = false
			GameState.ui_open = false
			continue
		if s == "drink":
			c._show_room(true)
			player.global_position = inn.to_global(Vector3(-2.3, Cellar.FLOOR + 0.02, 0.6))
			player.rotation.y = inn.global_rotation.y
			player.cam.rotation.x = -0.35
			player.hands.set_shown(true, true)
			player.set_physics_process(true)
			GameState.n["treat"] = {"k": "cider", "left": 2, "q": "perfect"}
			player.cam.make_current()
			await get_tree().create_timer(1.2).timeout
			print("CELLAR stands at %s in the inn, on the floor %s" % [inn.to_local(player.global_position), player.is_on_floor()])
			await _snap(s)
			continue
		var v: Array = VIEWS[s]
		c._show_room(s != "case" and s != "floor")
		cam.fov = v[2]
		cam.look_at_from_position(inn.to_global(v[0]), inn.to_global(v[1]))
		cam.make_current()
		await _snap(s)
	get_tree().quit()


func _snap(called: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	im.save_jpg(dir.path_join(called + ".jpg"), 0.88)
