extends Node3D
## Dev helper: `godot --path godot res://tools/tripo_poses.tscn -- <existing dir> [keys,...]` poses every Tripo person
## (assets/models/tripo/*.glb) with Guest's own pose code (stand, walk, sit, eat, knock, climb, lie) beside a people.gltf
## guest, and saves `pose_<key>.png` (three-quarter front) and `pose_<key>_side.png`, then `lineup.png` / `lineup_side.png`:
## everyone standing at their in-game scale, to compare sizes. Clipping and sizing hunt for the Tripo bodies.

const POSES := ["stand", "walk", "sit", "eat", "knock", "climb", "lie"]
const GAP := 1.25
const BASE := {"coat": 5601932, "scarf": 14700634, "pants": 3881546, "hair": 13208139, "skin": 14724229, "hairStyle": "short", "mitt": 14700634, "hat": null}
var dir := ""
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	var keys: Array = []
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if f.ends_with(".glb"):
			keys.append(f.get_basename())
	if args.size() > 1:
		keys = Array(args[1].split(","))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.36, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(80, 20)
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	for k in keys:
		await _sheet(BASE.merged({"tripo": k}), k)
	await _sheet(BASE, "people")
	await _lineup(keys)
	get_tree().quit()


func _guest(look: Dictionary, at: Vector3) -> Guest:
	var g := Guest.new()
	g.data = {"look": look}
	g.position = at
	add_child(g)
	g.build()
	return g


func _seat(at: Vector3, h: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.7, h, 0.45)
	m.mesh = b
	m.position = at + Vector3(0, h / 2.0, -0.05)
	add_child(m)
	return m


func _pose(g: Guest, p: String) -> void:
	g.stand_still()
	match p:
		"walk":
			g.position.z -= 0.9
			for i in 60:   # a second's walk up to the spot
				g.gait({"ph": 0.0}, 1.0 / 60.0, 0.9)
				g.position.z += 0.9 / 60.0
				if g.gaiter:
					g.gaiter.plant()
		"sit":
			g.pose_sit(true, 0.47)
		"eat":
			g.pose_sit(true, 0.47)
			g.reach_arm(1, g.head.global_position + g.global_basis * Vector3(-0.04, -0.12, 0.2))
			g.reach_arm(0, g.global_position + g.global_basis * Vector3(0.1, 0.72, 0.3))
		"knock":
			g.arms[1].rotation = Vector3(-0.95, 0.0, 0.05)
			g.elbows[1].rotation.x = -1.15
		"climb":
			g.legs[0].rotation.x = -1.1
			g.knees[0].rotation.x = 1.5
			g.reach_arm(0, g.global_position + Vector3(0.2, 1.75, 0.3))
			g.reach_arm(1, g.global_position + Vector3(-0.2, 1.5, 0.3))
		"lie":
			g._lie_common()
			g.position.y += 0.43 + 0.16 * g.scale.z
			g.position.z -= 0.6


func _sheet(look: Dictionary, key: String) -> void:
	var made := []
	for i in POSES.size():
		var at := Vector3((i - (POSES.size() - 1) / 2.0) * GAP, 0, 0)
		var g := _guest(look, at)
		made.append(g)
		if POSES[i] in ["sit", "eat"]:
			made.append(_seat(at, 0.47))
		if POSES[i] == "lie":
			made.append(_seat(at + Vector3(0, 0, -0.55), 0.43))
		_pose(g, POSES[i])
	await _snap("pose_" + key, Vector3(2.2, 1.5, 6.6), Vector3(0, 0.8, 0))
	await _snap("pose_%s_side" % key, Vector3(8.6, 1.2, 1.0), Vector3(0, 0.8, 0))
	for n in made:
		n.free()


func _lineup(keys: Array) -> void:
	var looks := []
	for k in keys:
		looks.append(BASE.merged({"tripo": k}))
	looks.append(BASE)   # people.gltf, plain
	var made := []
	for i in looks.size():
		var g := _guest(looks[i], Vector3((i - (looks.size() - 1) / 2.0) * 0.95, 0, 0))
		g.stand_still()
		made.append(g)
		var l := Label3D.new()
		l.text = keys[i] if i < keys.size() else "people"
		l.font_size = 40
		l.position = g.position + Vector3(0, 2.35, 0)
		add_child(l)
		made.append(l)
	var w := looks.size() * 0.95
	await _snap("lineup", Vector3(0, 1.2, w * 0.95), Vector3(0, 1.1, 0))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = w * 0.58
	await _snap("lineup_ortho", Vector3(0, 1.2, 30), Vector3(0, 1.2, 0))
	for n in made:
		n.free()


func _snap(name: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)
