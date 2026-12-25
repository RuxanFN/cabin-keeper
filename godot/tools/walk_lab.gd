extends Node3D
## Dev helper: walks every person in the game along a real path (Guest.path_walk: set off, a corner, a stop) and measures it.
## `godot_console --headless --path godot res://tools/walk_lab.tscn -- --people-shots <dir> [name ...]` prints, per person:
## slip (how fast a sole on the ground slides, cm/s: mean, worst), float and sink (the lowest sole against the ground, cm),
## snap (the biggest turn of any joint in one 60 Hz frame, degrees, and which) and tear (the most any cloth triangle's
## edge stretches, Tripo bodies only). Without --headless it also saves <name>.png: a stride from the side, front, three-
## quarter back and the boots close up. WL_PART=2/4 does the second quarter of the cast, to run four at once.

const DT := 1.0 / 60.0
var CELL := Vector2i(200, 280) * maxi(1, int(OS.get_environment("WL_ZOOM")))   ## WL_ZOOM=3 for close inspection
const FRAMES := 8
const VIEWS := [[PI / 2, 0.85, 3.0], [0.0, 0.85, 3.0], [PI * 0.8, 0.85, 3.0], [PI / 2, 0.2, 1.2]]   ## yaw, look-at height, distance

var dir := ""
var stage := Node3D.new()
var vps: Array[SubViewport] = []
var cams: Array[Camera3D] = []


static func cast() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if f.ends_with(".glb"):
			out[f.get_basename()] = {"coat": 0x3F5E4A, "tripo": f.get_basename()}
	out.erase("snowman")   # he hops (Visitors.hop_gait)
	var D := preload("res://data/guests_data.gd")
	for t in D.TRAVELERS:
		out[t.key] = t.look
	for f in TownFolk.everyone():
		out[f.key] = f.look
	for i in TownFolk.OUTFITS.size():
		out["crowd%d" % i] = TownFolk.OUTFITS[i]
	out["yeti"] = {"coat": 0x3F5E4A, "costume": "yeti", "scale": 1.18}   # porch_visitors.gd's
	for k in out.keys():   # someone's own look, not their model over again
		var model: String = out.get(k, {}).get("tripo", k)
		if model != k and out.has(model) and out[model].get("tripo", "") == model:
			out.erase(model)
	return out


func _ready() -> void:
	var args := OS.get_cmdline_user_args().slice(1)
	dir = args[0]
	add_child(stage)
	var draw := DisplayServer.get_name() != "headless"
	if draw:
		_studio()
	var all := cast()
	var names := all.keys()
	if args.size() > 1:
		names = names.filter(func(n): return n in args)
	var part := OS.get_environment("WL_PART").split("/")
	for i in names.size():
		if part.size() == 2 and i % int(part[1]) != int(part[0]) - 1:
			continue
		await _walk(names[i], all[names[i]], draw)
	get_tree().quit()


func _studio() -> void:
	for a in VIEWS.size():
		var vp := SubViewport.new()
		vp.size = CELL
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		vp.world_3d = get_world_3d()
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
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)   # a 10 cm check, so a sliding foot shows
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color(0.86, 0.88, 0.9) if (x / 32 + y / 32) % 2 == 0 else Color(0.72, 0.75, 0.8))
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = ImageTexture.create_from_image(img)
	fm.uv1_scale = Vector3(100, 100, 1)
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	pm.material = fm
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	stage.add_child(fl)


## The soles: every vertex within 2 cm of the ground at rest, as [side, [[joint or bone, offset, weight] ...]].
func _soles(g: Guest) -> Array:
	var out := []
	for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
		if not g.shown(mi):
			continue
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var seen := {}
			for v in vs.size():
				var p: Vector3 = g.to_local(mi.global_transform * vs[v])
				if p.y > 0.02 or seen.has(p.snapped(Vector3.ONE * 0.012)):
					continue
				seen[p.snapped(Vector3.ONE * 0.012)] = true
				var side := 0 if signf(p.x) == signf((g.legs[0] as Node3D).position.x) else 1
				var infl := []
				if mi.skin:
					var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
					var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
					var per := bo.size() / vs.size()
					for k in per:
						if we[v * per + k] > 0.01:
							infl.append([g.skin.skel.find_bone(mi.skin.get_bind_name(bo[v * per + k])), mi.skin.get_bind_pose(bo[v * per + k]) * vs[v], we[v * per + k]])
				else:
					infl.append([mi, vs[v], 1.0])
				out.append([side, infl])
	return out


func _at(g: Guest, s: Array) -> Vector3:
	var p := Vector3.ZERO
	for i in s[1]:
		p += (i[0].global_transform * i[1] if i[0] is Node3D else g.skin.skel.global_transform * (g.skin.skel.get_bone_global_pose(i[0]) * i[1])) * i[2]
	return p


## The most any triangle edge of the skinned body is stretched just now (rest edges over 4 mm).
func _tear(g: Guest, T: Dictionary) -> float:
	var worst := 0.0
	for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin:
			continue
		if not T.has("e"):
			var arr := mi.mesh.surface_get_arrays(0)
			T.v = arr[Mesh.ARRAY_VERTEX]
			T.b = arr[Mesh.ARRAY_BONES]
			T.w = arr[Mesh.ARRAY_WEIGHTS]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			T.e = []
			for t in range(0, ix.size(), 3):
				var a: Vector3 = T.v[ix[t]]
				var b: Vector3 = T.v[ix[t + 1]]
				if a.distance_to(b) > 0.004 and (T.b[ix[t] * 4] != T.b[ix[t + 1] * 4] or absf(T.w[ix[t] * 4] - T.w[ix[t + 1] * 4]) > 0.02):
					T.e.append([ix[t], ix[t + 1], a.distance_to(b)])
		var per: int = T.b.size() / T.v.size()
		var bones := []
		for i in mi.skin.get_bind_count():
			bones.append(g.skin.skel.get_bone_global_pose(g.skin.skel.find_bone(mi.skin.get_bind_name(i))) * mi.skin.get_bind_pose(i))
		var at := func(v: int) -> Vector3:
			var p := Vector3.ZERO
			for k in per:
				if T.w[v * per + k] > 0.0:
					p += (bones[T.b[v * per + k]] * T.v[v]) * T.w[v * per + k]
			return p
		for e in T.e:
			var l: float = at.call(e[0]).distance_to(at.call(e[1]))
			if l - e[2] > worst:
				worst = l - e[2]
			if OS.get_environment("WL_TEAR") != "" and l - e[2] > 0.03:   # where: rest place, weights, both ends
				var say := func(v: int) -> String:
					var o := str(((g.person.global_transform.affine_inverse() * mi.global_transform) * T.v[v] as Vector3).snapped(Vector3.ONE * 0.001))
					for k in per:
						if T.w[v * per + k] > 0.01:
							o += " %s %.2f" % [String(mi.skin.get_bind_name(T.b[v * per + k])).trim_prefix("b_"), T.w[v * per + k]]
					return o
				print("TEAR %.3f | %s | %s" % [l - e[2], say.call(e[0]), say.call(e[1])])
	return worst


func _walk(key: String, look: Dictionary, draw: bool) -> void:
	var g := Guest.new()
	g.data = {"look": look, "key": key, "name": key}
	stage.add_child(g)
	g.build()
	g.visible = true
	if look.has("costume"):
		Visitors.apply_costume(g, look.costume)
	g.set_process(false)
	if g.skin:
		g.skin.set_process(false)
	g.path = [Vector3.ZERO, Vector3(0, 0, 3.0), Vector3(2.0, 0, 4.0)]
	g.walk = null
	var soles := _soles(g)
	var joints: Array = [g.torso, g.head] + g.legs + g.knees + g.arms + g.elbows
	for n in ["FootL", "FootR"]:
		if g.person.find_child(n, true, false):
			joints.append(g.person.find_child(n, true, false))
	var was := []
	var wasq := []
	var slip := 0.0
	var slip_n := 0
	var slip_max := 0.0
	var hi := -INF
	var lo := INF
	var hi_sum := 0.0
	var n := 0
	var snap := 0.0
	var snap_at := ""
	var tear := 0.0
	var T := {}
	var img := Image.create(CELL.x * FRAMES, CELL.y * VIEWS.size(), false, Image.FORMAT_RGBA8)
	var shot := 0
	var shot_t := 2.0
	var t := 0.0
	var ended := -1.0
	var tops := Vector2(INF, -INF)
	while t < 14.0 and (ended < 0.0 or t < ended + 0.6):
		if ended < 0.0 and g.path_walk(DT, 0.9):
			ended = t
		if g.gaiter and OS.get_environment("WL_LEAN") != "":   # the wind's lean (TownIdle), radians
			g.gaiter.lean = float(OS.get_environment("WL_LEAN"))
		if g.gaiter and g.gaiter.fresh:   # Guest's own end of frame
			g.gaiter.plant()
		if g.skin:
			g.skin._process(DT)
		t += DT
		var now := []
		for s in soles:
			now.append(_at(g, s))
		var low := INF
		for p: Vector3 in now:
			low = minf(low, p.y)
		hi = maxf(hi, low)
		lo = minf(lo, low)
		hi_sum += absf(low)
		n += 1
		if was.size():
			for side in 2:   # the sole's own lowest points: does what touches the ground stay put?
				var best := INF
				for i in soles.size():
					if soles[i][0] == side and now[i].y < 0.005 and was[i].y < 0.005:
						best = minf(best, Vector2(now[i].x - was[i].x, now[i].z - was[i].z).length())
				if best < INF:
					slip += best / DT * 100.0
					slip_n += 1
					slip_max = maxf(slip_max, best / DT * 100.0)
		was = now
		var q := []
		for j: Node3D in joints:
			q.append(j.quaternion.normalized())
		if OS.get_environment("WL_LOG") != "":   # every frame's joints, for finding a snap
			print("t%.3f v%.2f k%.2f ph%.3f sw%s hips%s tilt%s knee %.2f %.2f low %.3f" % [t, g.gaiter.v, g.gaiter.k, g.gaiter.ph, g.gaiter._sw, g.gaiter.hips, g.gaiter._tilt, g.knees[0].rotation.x, g.knees[1].rotation.x, low])
		if wasq.size():
			for i in q.size():
				var a := rad_to_deg((q[i] as Quaternion).angle_to(wasq[i]))
				if a > snap:
					snap = a
					snap_at = "%s at %.2f s" % [joints[i].name, t]
		wasq = q
		if t > 1.5 and t < 3.0:
			tops = Vector2(minf(tops.x, g.head.global_position.y), maxf(tops.y, g.head.global_position.y))
		if g.skin and int(t * 60.0) % 12 == 0 and t > 1.5 and t < 2.8:
			tear = maxf(tear, _tear(g, T))
		if draw and t >= shot_t and shot < FRAMES:
			for a in VIEWS.size():
				var V: Array = VIEWS[a]
				var at := g.global_position + Vector3(0, V[1] * g.scale.y, 0)
				cams[a].look_at_from_position(at + Vector3(sin(V[0]) * V[2], 0.15, cos(V[0]) * V[2]), at)
			for i in 2:
				await RenderingServer.frame_post_draw
			for a in VIEWS.size():
				var im := vps[a].get_texture().get_image()
				im.convert(Image.FORMAT_RGBA8)
				img.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(shot * CELL.x, a * CELL.y))
			shot += 1
			shot_t += 0.125
	if draw:
		img.save_png(dir.path_join(key + ".png"))
	print("%-13s slip %5.1f (max %5.1f) cm/s  float %4.1f sink %4.1f cm  bob %.1f cm  snap %5.1f deg %-22s tear %.1f cm" % [key, slip / maxi(1, slip_n), slip_max,
		hi * 100.0, -lo * 100.0, (tops.y - tops.x) * 100.0, snap, snap_at, tear * 100.0])
	g.queue_free()
	await get_tree().process_frame
