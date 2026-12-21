extends Node3D
## Dev helper: `godot --path godot res://tools/tripo_underarm.tscn -- --people-shots <existing dir> [key ...]` seats every Tripo
## person with the hands in the lap, holding a bowl and reaching out, and saves one row each of close-ups of the underarm and the
## whole pose (`arms_<n>.png`, ROWS to a sheet). It prints how much cloth is smeared: the area (cm2) by the arms and trunk whose
## texture is pulled STRETCH times longer than the body's usual, at rest and at worst over the poses.

const STRETCH := 3.0
const CELL := Vector2i(300, 300)
const ROWS := 7
## [yaw, height, distance, pose]
const VIEWS := [[1.35, 0.95, 1.15, "lap"], [2.0, 0.95, 1.15, "lap"], [0.0, 0.95, 2.1, "lap"], [1.35, 0.95, 1.15, "bowl"], [1.9, 1.05, 1.15, "reach"], [0.5, 0.95, 2.1, "bowl"]]

var dir := ""
var vp: SubViewport
var cam: Camera3D
var stage: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args().slice(1)
	dir = args[0]
	var only := args.slice(1)
	vp = SubViewport.new()
	vp.size = CELL
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	cam = Camera3D.new()
	cam.fov = 38
	cam.near = 0.05
	stage.add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.7
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 1.2, 0)
	stage.add_child(sun)
	await get_tree().process_frame
	var keys := []
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if f.ends_with(".glb") and (only.is_empty() or f.get_basename() in only):
			keys.append(f.get_basename())
	var img: Image
	for n in keys.size():
		if n % ROWS == 0:
			img = Image.create(CELL.x * VIEWS.size(), CELL.y * mini(ROWS, keys.size() - n), false, Image.FORMAT_RGBA8)
		await _row(keys[n], img, n % ROWS)
		if n % ROWS == ROWS - 1 or n == keys.size() - 1:
			img.save_png(dir.path_join("arms_%d.png" % (n / ROWS)))
	get_tree().quit()


func _row(key: String, img: Image, row: int) -> void:
	var g := Guest.new()
	g.data = {"look": {"coat": 0x3F5E4A, "tripo": key}, "key": key, "name": key}
	stage.add_child(g)
	g.build()
	var skin: TripoSkin = g.skin
	skin.set_process(false)
	g.stand_still()
	skin._process(1.0 / 60.0)
	var rest := _smeared(skin)
	var worst := 0.0
	var which := ""
	var last := ""
	for i in VIEWS.size():
		var V: Array = VIEWS[i]
		if V[3] != last:
			last = V[3]
			for _k in 60:   # settled, as the arms ease in the game
				g.pose_sit_blend(1.0, 0.5)
				g.elbow_side = 0.45 if last == "lap" else 0.75
				for j in 2:
					var s := 1.0 - 2.0 * j
					match last:
						"lap": g.reach_arm(j, g.torso.to_global(g.face._want([0.13 * s, 0.72, 0.24], 0.0)))
						"bowl": g.reach_arm(j, g.torso.to_global(Vector3(0.1 * s, 0.98, 0.34)))
						"reach": g.reach_arm(j, g.torso.to_global(Vector3(0.3 * s, 1.25, 0.6)))
				skin._process(1.0 / 60.0)
			if last == "lap":
				for j in 2:
					var sh: Vector3 = g.torso.to_local((g.arms[j] as Node3D).global_position)
					var el: Vector3 = g.torso.to_local((g.elbows[j] as Node3D).global_position) - sh
					var ha: Vector3 = g.torso.to_local((g.elbows[j] as Node3D).to_global(g.hand_offs[j])) - sh
					var up := el.normalized()
					var fo := (ha - el).normalized()
					print("LAP %-11s %s elbow out %5.2f down %5.2f fwd %5.2f | hand in %5.2f down %5.2f fwd %5.2f | bend %3.0f turn %5.2f" % [key, "LR"[j], el.x * signf(sh.x), -el.y, el.z, -ha.x * signf(sh.x), -ha.y, ha.z, rad_to_deg(up.angle_to(fo)), g._sw[j]])
			var sm := _smeared(skin)
			if sm > worst:
				worst = sm
				which = last
		var at := Vector3(0.0, float(V[1]) * g.scale.y, 0.0) + Vector3(sin(V[0]), 0, cos(V[0])) * 0.1
		cam.look_at_from_position(at + Vector3(sin(V[0]), 0.12, cos(V[0])) * float(V[2]) * g.scale.y, at)
		for _k in 2:
			await RenderingServer.frame_post_draw
		var shot := vp.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		img.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
	print("%-12s smeared at rest %5.0f cm2, at worst %5.0f cm2 (%s)" % [key, rest, worst, which])
	g.queue_free()
	await get_tree().process_frame


## cm2 of cloth near the arms whose texture is stretched STRETCH times longer one way than the body's median.
func _smeared(skin: TripoSkin) -> float:
	var total := 0.0
	for mi: MeshInstance3D in skin.person.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin:
			continue
		var arms := {}
		var B: Array[Transform3D] = []
		for i in mi.skin.get_bind_count():
			var nm := String(mi.skin.get_bind_name(i))
			var b := skin.skel.find_bone(nm) if nm != "" else mi.skin.get_bind_bone(i)
			B.append(skin.skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
			if nm.contains("Arm") or nm.contains("Elbow"):
				arms[i] = true
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / vs.size()
			var out := PackedVector3Array()
			var arm := PackedByteArray()
			out.resize(vs.size())
			arm.resize(vs.size())
			for v in vs.size():
				var p := Vector3.ZERO
				for k in per:
					var w := we[v * per + k]
					if w > 0.0:
						p += (B[bo[v * per + k]] * vs[v]) * w
						if arms.has(bo[v * per + k]) and w > 0.02:
							arm[v] = 1
				out[v] = p
			var st := []
			var ar := []
			for t in range(0, ix.size(), 3):
				var a := ix[t]
				var b := ix[t + 1]
				var c := ix[t + 2]
				var e1 := out[b] - out[a]
				var e2 := out[c] - out[a]
				var u1 := uv[b] - uv[a]
				var u2 := uv[c] - uv[a]
				var det := u1.cross(u2)
				if absf(det) < 1e-12:
					continue
				var du := (e1 * u2.y - e2 * u1.y) / det
				var dv := (e2 * u1.x - e1 * u2.x) / det
				var m := du.length_squared() + dv.length_squared()
				var d := du.dot(dv)
				var q := sqrt(maxf(0.0, (du.length_squared() - dv.length_squared()) ** 2 + 4.0 * d * d))
				st.append(sqrt((m + q) / 2.0))
				ar.append(e1.cross(e2).length() / 2.0 if arm[a] or arm[b] or arm[c] else 0.0)
			if st.is_empty():
				continue   # a lid or mouth piece without a texture
			var sorted := st.duplicate()
			sorted.sort()
			var med: float = sorted[sorted.size() / 2]
			for t in st.size():
				if st[t] > med * STRETCH:
					total += ar[t]
	return total * 1e4
