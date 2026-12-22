extends Node3D
## Dev helper: `godot --path godot res://tools/tripo_motion.tscn -- --people-shots <existing dir> [key ...]` puts each Tripo
## person (assets/models/tripo/*.glb, or just the keys given) through every person animation with the game's
## own pose code (Guest.gait, pose_sit_blend, reach_arm, the knock, the wave, the chair doze) and saves one sheet per
## look and clip: frames across the cycle left to right, front / side / back three-quarter / close-up of the hips top to
## bottom (`<look>_<clip>.png`). For hunting clipping, gaps and snaps, like cat_motion.gd does for Biscuit.
## TripoSkin is ticked once per simulated step, so the skin matches the pose in every frame. TM_ONLY=eat,sit renders only
## those clips; TM_PARTS=1 colours each body part (and dots the measured mouth) to check where one part ends.

const SEAT_HANDS: Dictionary = preload("res://data/guests_data.gd").SEAT_HANDS
var CELL := Vector2i(220, 300) * (2 if OS.get_environment("TM_BIG") != "" else 1)   ## TM_BIG=1: twice the size, for close checks
const FRAMES := 6
const ANGLES := [[0.0, 1.0, 3.1], [PI / 2, 1.0, 3.1], [PI * 0.78, 1.0, 3.1], [PI * 0.3, 0.6, 1.7]]   ## yaw, look-at height, distance

## [clip, seconds across the sheet]
const CLIPS := [["idle", 1.0], ["walk", 0.0], ["brisk", 0.0], ["run", 0.0], ["turn", 1.6], ["stop", 1.4], ["sit", 1.0],
	["eat", 3.4], ["drink", 2.4], ["seated", 1.0], ["doze", 1.0], ["knock", 1.5], ["wave", 0.7], ["lie", 1.0], ["face", 1.0], ["look", 1.0], ["quilt", 2.0], ["talk", 3.0]]

var dir := ""
var vps: Array[SubViewport] = []   ## one per angle, all on the stage's world
var cams: Array[Camera3D] = []
var stage: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args().slice(1)   # after --people-shots (GameState treats "shots" runs as scratch: no real save)
	dir = args[0] if args.size() > 0 else "user://people_motion"
	var only := args.slice(1)
	stage = Node3D.new()
	for a in ANGLES.size():
		var vp := SubViewport.new()
		vp.size = CELL
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		if a == 0:
			vp.add_child(stage)
		else:
			vp.world_3d = vps[0].find_world_3d()
		var cam := Camera3D.new()
		cam.fov = 38
		cam.near = 0.05
		vp.add_child(cam)
		vps.append(vp)
		cams.append(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.82, 0.84, 0.86)
	pm.material = fm
	floor.mesh = pm
	stage.add_child(floor)
	var chair := MeshInstance3D.new()   # a seat block for sit, eat and doze (0.5 m, like the armchair)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.45)
	chair.mesh = bm
	chair.name = "Chair"
	chair.position = Vector3(0, 0.25, -0.12)
	chair.visible = false
	stage.add_child(chair)
	await get_tree().process_frame
	var keys := []
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if f.ends_with(".glb"):
			keys.append(f.get_basename())
	for key in keys:
		if only.size() and not key in only:
			continue
		for clip in CLIPS:
			if OS.get_environment("TM_ONLY") == "" or clip[0] in OS.get_environment("TM_ONLY").split(","):
				await _sheet(key, clip[0], clip[1])
	get_tree().quit()


func _make(key: String) -> Guest:
	var g := Guest.new()   # as Visitors.make_person builds a costumed body
	var look: Dictionary = {"coat": 0x3F5E4A, "tripo": key}
	g.data = {"look": look, "key": key, "name": key}
	stage.add_child(g)
	g.build()
	g.visible = true
	if OS.get_environment("TM_PARTS") != "":
		_paint_parts(g)
	if OS.get_environment("TM_GREEN") != "" and g.face_mat:   # debug: show where the lid paint lands
		var gi := Image.create(4, 4, false, Image.FORMAT_RGB8)
		gi.fill(Color(0, 1, 0))
		g.face_mat.detail_albedo = ImageTexture.create_from_image(gi)
	if OS.get_environment("TM_NONRM") != "":   # debug: the body without its baked normal map
		for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
			var m := mi.get_active_material(0)
			if m is StandardMaterial3D and mi.skin:
				(m as StandardMaterial3D).normal_enabled = false   # the guest's own face material, so blinks still drive it
		var dot := MeshInstance3D.new()   # the measured mouth
		var sp := SphereMesh.new()
		sp.radius = 0.02
		sp.height = 0.04
		dot.mesh = sp
		g.head.add_child(dot)
		dot.position = g.mouth_off
	return g


## TM_PARTS=1: each vertex coloured by the bone that moves it most (torso grey, head yellow, upper arms red/blue, forearms
## and mittens orange/cyan, thighs green/purple, shins lime/pink), to see where one body part ends and the next begins.
func _paint_parts(g: Guest) -> void:
	const COL := {"Torso": Color(0.6, 0.6, 0.6), "Head": Color(1, 0.85, 0.1), "ArmL": Color(0.85, 0.1, 0.1), "ElbowL": Color(1, 0.55, 0.1),
		"ArmR": Color(0.1, 0.2, 0.9), "ElbowR": Color(0.1, 0.85, 0.95), "LegL": Color(0.1, 0.6, 0.2), "KneeL": Color(0.6, 0.95, 0.2),
		"LegR": Color(0.5, 0.15, 0.7), "KneeR": Color(1, 0.4, 0.75)}
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin:
			continue
		var names := []
		for i in mi.skin.get_bind_count():
			names.append(String(mi.skin.get_bind_name(i)).trim_prefix("b_"))
		var out := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var per := bo.size() / n
			var cs := PackedColorArray()
			cs.resize(n)
			for v in n:
				var c := Color(0, 0, 0)
				for j in per:   # blended, so the soft joins show as a gradient
					c += (COL.get(names[bo[v * per + j]], Color.BLACK) as Color) * we[v * per + j]
				cs[v] = c
			arr[Mesh.ARRAY_COLOR] = cs
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mi.mesh.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			out.surface_set_material(si, mat)
		mi.mesh = out
		mi.material_override = mat


func _sheet(key: String, clip: String, secs: float) -> void:
	var g := _make(key)
	var chair: Node3D = stage.get_node("Chair")
	chair.visible = clip in ["sit", "eat", "drink", "seated", "doze", "quilt", "talk"]
	var W := {"ph": 0.0}
	var v: float = {"walk": 0.5, "brisk": 0.9, "run": 1.3, "turn": 0.6, "stop": 0.9}.get(clip, 0.0)
	if v > 0.0 and secs == 0.0:
		var gt: Gait = g._gaiter()
		secs = 2.0 * gt.step_len(v / g.scale.z) * g.scale.z / v   # one whole stride cycle across the sheet
	var img := Image.create(CELL.x * FRAMES, CELL.y * ANGLES.size(), false, Image.FORMAT_RGBA8)
	# run the clip in from rest for a second first, so the sheet shows the settled motion (and any snap at its start)
	var dt := 1.0 / 60.0
	var lead := 1.0
	var t := 0.0
	var f := 0
	var next_f := lead
	var skin := g.person.find_children("*", "TripoSkin", true, false)
	var drape: Node = skin[0] if skin.size() else null
	if drape:
		drape.set_process(false)   # ticked here, once per simulated step
	var jump := 0.0   # the largest elbow step between two 60 Hz steps (a glitch is a jump, smooth motion is small)
	var jt := 0.0
	var el := [Vector3.ZERO, Vector3.ZERO]
	while f < FRAMES:
		_pose(g, clip, W, t, dt, v, lead, secs)
		if is_instance_valid(drape):
			drape._process(dt)
		for i in 2:
			var e: Vector3 = (g.elbows[i] as Node3D).global_position
			if OS.get_environment("TM_LOG") != "" and t > lead * 0.5 and e.distance_to(el[i]) > 0.03:
				print("JUMP t%.3f arm%d %.1fcm b%.2f rot%s sw%.2f" % [t, i, e.distance_to(el[i]) * 100, (g.elbows[i] as Node3D).rotation.x, (g.arms[i] as Node3D).rotation, g._sw[i]])
			if t > lead * 0.5 and e.distance_to(el[i]) > jump:
				jump = e.distance_to(el[i])
				jt = t
			el[i] = e
		if t >= next_f - 0.0001:
			await _shot(g, clip)
			for a in ANGLES.size():
				var shot := vps[a].get_texture().get_image()
				shot.convert(Image.FORMAT_RGBA8)
				img.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(f * CELL.x, a * CELL.y))
			f += 1
			next_f += secs / FRAMES
		t += dt
	img.save_png(dir.path_join("%s_%s.png" % [key, clip]))
	print("saved %s_%s  elbow jump %.1f cm at %.2f s" % [key, clip, jump * 100.0, jt])
	g.queue_free()
	await get_tree().process_frame


func _shot(g: Guest, clip: String) -> void:
	for a in ANGLES.size():
		var ang: Array = ANGLES[a]
		var at := Vector3(g.position.x, ang[1] * g.scale.y, g.position.z)
		if a == 3 and OS.get_environment("TM_BIG") != "" and clip in ["idle", "brisk"]:
			at = g.head.global_position + Vector3(0, -0.12, 0)   # the head, shoulders and chest
		elif a == 3 and clip in ["wave", "knock", "eat", "drink", "seated", "doze", "quilt"]:
			at = Vector3(-0.22, 1.05, 0) * g.scale.y   # the close-up on the working shoulder
			if clip in ["eat", "drink"]:
				at = g.head.global_position + Vector3(-0.12, 0.02, 0)   # the face, the spoon and the bowl's rim
			elif clip in ["seated", "doze"]:
				at.y -= 0.2
		elif a == 3 and clip == "lie":
			at = g.global_position
		var d: float = ang[2] * maxf(0.75, g.scale.y)
		if clip == "face":   # the face only: open, lids shut, mouth open
			at = g.head.global_position + Vector3(0, 0.12, 0)
			d = 0.75
		elif clip == "look":   # the head and neck
			at = g.head.global_position + Vector3(0, 0.05, 0)
			d = 1.0
		cams[a].look_at_from_position(at + Vector3(sin(ang[0]) * d, 0.25, cos(ang[0]) * d), at)
	for i in 2:   # the viewports draw what the cameras now see on the next frame
		await RenderingServer.frame_post_draw


## A frame of walking: the body has to go somewhere for the feet to stay put (Gait).
func _step(g: Guest, W: Dictionary, dt: float, v: float) -> void:
	g.gait(W, dt, v)
	g.position += g.basis.z.normalized() * v * dt
	if g.gaiter:
		g.gaiter.plant()


func _pose(g: Guest, clip: String, W: Dictionary, t: float, dt: float, v: float, lead: float, secs: float) -> void:
	var u := clampf((t - lead) / secs, 0.0, 1.0)   # 0..1 across the sheet
	match clip:
		"idle":
			g.stand_still()
		"face":
			g.stand_still()
			if g.face.rig:
				g.face._lids(1.0 if u > 0.3 and u < 0.65 else 0.0)
			if g.mouth:
				g.mouth.visible = u >= 0.65
				g.mouth.scale = Vector3(0.85, 0.9, 0.4)
		"walk", "brisk", "run":
			_step(g, W, dt, minf(v, v * t / 0.6))
		"turn":
			_step(g, W, dt, v)
			g.rotation.y = maxf(0.0, t - lead * 0.5) * 2.4   # a tight corner, as path_walk turns
		"stop":
			var vv := v * clampf(1.0 - (t - lead) / (secs * 0.6), 0.0, 1.0)
			_step(g, W, dt, vv if vv > 0.08 else 0.0)
		"sit":
			g.pose_sit_blend(g._smooth01(clampf((t - lead + 0.3) / (secs * 0.8), 0.0, 1.0)), 0.5)
		"eat", "drink":   # the game's own meal: the bowl in the left mitten, the loose spoon, the last of it drunk from the rim
			if g.lap == null:   # seated once, as the game does: the meal eases the arms from where they are
				g.pose_sit_blend(1.0, 0.5)
				g.lap = Hands.clone_item("Item_bowl")
				g.person.add_child(g.lap)
				g.lap.scale = Vector3.ONE / g.scale
				g.lap.position = Vector3(0, 0.7, 0.3)
				for mi: MeshInstance3D in g.lap.find_children("*", "MeshInstance3D", true, false):
					for i in mi.mesh.get_surface_count():
						var m := mi.get_active_material(i)
						if m and m.resource_name == "Soup":
							g.lap_soup = mi
				var own := g.lap.find_child("Spoon", true, false) as Node3D
				if own:
					own.visible = false
				g._make_spoon()
				g.eat_total = 60.0
				g.lukewarm = true
			g._eating(dt, t)
			if clip == "drink":
				g.eat.bite = g.eat.bites
		"quilt":   # seated in the quilt: Faces.body_language's quilt plan (both hands in the lap) every frame (it needs a manager for the mood)
			if not g.shawl:
				g.pose_sit_blend(1.0, 0.5)
				g.state = "sitting"
				g.shawl = true
				GuestQuilt.wrap(g)
			for i in 2:
				g.reach_arm(i, g.torso.to_global(g.face._want([0.13 * (1 - 2 * i), 0.72, 0.24], t)))
		"talk":   # seated, talking, each mood's hands in turn (Faces.body_language's own easing and talking beat, without the manager)
			if not W.has("h"):
				g.pose_sit_blend(1.0, 0.5)
				W.h = [Vector3(0.13, 0.72, 0.24), Vector3(-0.13, 0.72, 0.24)]
			var moods: Array = SEAT_HANDS.keys()
			var plan: Array = SEAT_HANDS[moods[int(t / 0.5) % moods.size()]]
			var k := 1.0 - exp(-dt * 4.5)
			W.h[0] = (W.h[0] as Vector3).lerp(g.face._want(plan[0], t), k)
			var beat := maxf(0.0, sin(t * 4.2 + sin(t * 1.3) * 1.5))
			W.h[1] = (W.h[1] as Vector3).lerp(Vector3(-0.2, 0.92 + beat * 0.13, 0.3 + beat * 0.04), 1.0 - exp(-dt * 6.0))
			for i in 2:
				g.reach_arm(i, g.torso.to_global(W.h[i]))
		"seated":   # the seated hand moods (Faces.body_language), one per frame: rest, cold rub, clap, chin, ...
			g.pose_sit_blend(1.0, 0.5)
			var moods: Array = SEAT_HANDS.keys()
			var plan: Array = SEAT_HANDS[moods[mini(int(u * FRAMES), moods.size() - 1)]]
			g.reach_arm(0, g.torso.to_global(g.face._want(plan[0], t)))
			g.reach_arm(1, g.torso.to_global(g.face._want(plan[1], t)))
		"doze":
			g.pose_sit_blend(1.0, 0.5)
			g.head.rotation = Vector3(0.39, 0, 0.15 + 0.22 * (u * 2.0 - 1.0))
			g.torso.rotation.z = 0.22 * (u * 2.0 - 1.0) * 0.25
			g.reach_arm(0, g.torso.to_global(g.face._want([0.11, 0.69, 0.23], t)))
			g.reach_arm(1, g.torso.to_global(g.face._want([-0.11, 0.69, 0.23], t)))
		"knock":
			g.stand_still()
			var kt := u * 1.6
			var raise := g._smooth01(kt / 0.28) * (1.0 - g._smooth01((kt - 1.0) / 0.28))
			var rap := 0.0
			for i in 3:
				rap = maxf(rap, 1.0 - absf(kt - (0.3 + 0.2 * i)) / 0.07)
			g.arms[1].rotation = Vector3(-0.95 * raise, 0.0, -0.07 + 0.12 * raise)
			g.elbows[1].rotation.x = lerpf(-0.15, -1.3, raise) + rap * 0.45 * raise
		"wave":
			g.stand_still()
			g.arms[1].rotation = Vector3(-0.2, 0.0, -(2.55 + 0.25 * sin(t * 9.0)))
			g.elbows[1].rotation = Vector3(-0.35, 0.0, -0.25 * sin(t * 9.0 + 0.6))
		"look":   # the head alone, as far as guests turn it (a chat, a look round the room): the neck must not stretch
			g.stand_still()
			var y: float = [-0.6, -0.3, 0.0, 0.3, 0.6, 0.0][mini(5, int(u * 6.0))]
			g.head.rotation = Vector3(0.25 if u > 0.83 else 0.0, y, 0)
		"lie":   # the game's own sleeper, under its own quilt (TM_NOQUILT: without it, to see the body)
			if not g.lying:
				g.stand_still()
				g._lie_common()
				g.state = "asleep"   # as in the game: its own _process then runs _sleeping alone, no awake gestures
				g.position = Vector3(0, 0.43 + 0.16 * g.scale.z - g._sink_in(), 0.6)
				g.bed_at = [0.0, 0.0, -0.09]
				if OS.get_environment("TM_NOQUILT") == "":
					for n in g.get_parent().get_children():   # the last sleeper's quilt
						if n.has_meta("tm_quilt"):
							n.queue_free()
					g.blanket = SleeperQuilt.make(2, true)
					g.blanket.set_meta("tm_quilt", true)
					g.add_sibling(g.blanket)
					g.blanket.position = Vector3(0, 0, -0.09)
					var qf: Vector2 = g._quilt_fit()
					g.blanket.scale = Vector3(qf.x, qf.y, 1.12)
			g.pose = 0.24 * (1.0 if u > 0.5 else -1.0) if u > 0.2 else 0.0
			g.toss_t = 99.0
			g._sleeping(dt, t)
