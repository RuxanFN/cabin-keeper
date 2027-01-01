extends RefCounted
class Bare extends "res://scripts/yard_fence.gd":   # the fence of the first day: no garland, plain gate posts
	func _add(prop: String, t: Transform3D) -> void:
		if prop != "Prop_fencegarland": super(prop, t)
	func _merge() -> void:
		for x in [1.58, 3.34]: _add("Prop_fencepost", Transform3D(Basis.from_scale(Vector3(1.15, 1.15, 1.15)), Vector3(x, _ground(x, 11.2), 11.2)))
		super()
var s; var w; var cam
func n(p): return w.get_node_or_null(p)
func vis(p, on): 
	var x = n(p)
	if x: x.visible = on
	else: print("MISSING ", p)
func setup(scene):
	s = scene; w = s.get_tree().root.get_node("MountainInn/Inn"); cam = s.get_node("PixCam")
	for g in s.get_tree().root.get_node("MountainInn").find_children("*", "GPUParticles3D", true, false): g.visible = false
	for g in ["Birds", "ChimneySmoke"]: if n(g): vis(g, false)
	for i in [1, 3, 5, 6, 7, 0, 4]:
		vis("Chopping/Felling/Pine%d" % i, i == 2); vis("Chopping/Felling/Top%d" % i, i == 2)
	var o = s.get_tree().root.get_node("MountainInn")
	for c in o.get_node("Driveway").get_children():
		if c is Node3D and not String(c.name).begins_with("DriveSnow"): c.visible = false
	o.get_node("Car").visible = false; o.get_node("Player").visible = false
	if not s.has_node("Moon"):
		var l = DirectionalLight3D.new(); l.name = "Moon"; s.add_child(l)
		l.light_color = Color("#a9c0ff"); l.light_energy = 0.9; l.shadow_enabled = true
		l.look_at_from_position(Vector3(-14, 16, 14), Vector3.ZERO)
	var e = cam.environment
	e.background_color = Color("#ff00ff"); e.ambient_light_color = Color("#7f93e0"); e.ambient_light_energy = 0.35; e.ssao_radius = 0.7
func rank(r):
	for c in n("OutsideProps").get_children():
		if not c is Node3D: continue
		var p = w.to_local(c.global_position); var nm = ""
		for m in c.get_children(): nm += String(m.name) + " "
		if nm.contains("LanternPost"): c.visible = r >= 2
		elif nm.contains("PathStones"): c.visible = r >= 2
		elif nm.contains("Rocker") or String(c.name).contains("chimes") or nm.contains("Planter"): c.visible = r >= 3
		elif String(c.name).contains("swing"): c.visible = r >= 5
		elif String(c.name).contains("gatearch"): c.visible = r >= 6
		elif nm.contains("DogHouse") or String(c.name).contains("doghouse"): c.visible = r >= 7
		elif p.x > 3.0 and p.x < 9.0 and p.z < -3.3: c.visible = r >= 7
		elif c is OmniLight3D: c.visible = r >= (6 if p.z > 9 else 7 if p.z < 0 else 2)
	vis("Model/Item_snowman", r >= 4); vis("YardFence", r >= 6); vis("BareFence", r < 6); vis("Bonfire", r >= 7)
func shot(nm, a, b, f):
	cam.look_at_from_position(a, b); cam.fov = f; cam.make_current()
	await s.get_tree().create_timer(0.6, true, false, true).timeout
	await RenderingServer.frame_post_draw
	s.get_viewport().get_texture().get_image().save_png(s.dir.path_join(nm + ".png"))
func quad(nm, at, size, yaw):
	var q = s.get_node_or_null(nm)
	if q == null:
		q = MeshInstance3D.new(); q.name = nm; q.mesh = QuadMesh.new(); s.add_child(q)
		var m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.mesh.size = size; q.position = at; q.rotation.y = yaw
	return q
func lamp(nm, at, e, rng, col = Color("#ffa650")):
	var l = s.get_node_or_null(nm)
	if l == null: l = OmniLight3D.new(); l.name = nm; s.add_child(l)
	l.position = at; l.light_energy = e; l.omni_range = rng; l.light_color = col; l.shadow_enabled = e > 1.0; l.omni_attenuation = 1.2
func run(sc):
	setup(sc)
	vis("Model/StringLights", false); vis("Potties", false)
	for c in n("OutsideProps").get_children():
		if c is Node3D and w.to_local(c.global_position).distance_to(Vector3(9.4, 0, 4.5)) < 0.8: c.position.y = -9.0
		if c is Node3D and w.to_local(c.global_position).x > 8.5: c.position.y = -9.0
	for m in s.get_tree().root.get_node("MountainInn").find_children("*Shed*", "Node3D", true, false): m.visible = false
	n("Cat").process_mode = Node.PROCESS_MODE_DISABLED; n("Cat").top_level = true; n("Cat").global_transform = Transform3D(Basis(Vector3.UP, 0.9).scaled(Vector3.ONE * 1.35), Vector3(5.5, -0.03, 8.6))
	if s.has_node("Folk"): s.get_node("Folk").free()
	if true:
		var folk = Node3D.new(); folk.name = "Folk"; s.add_child(folk)
		var spots = [["mags", 5.0, 6.5, 0.45, 5], ["bram", 2.2, 8.1, 0.75, 5], ["opal", 2.45, 4.5, 0.6, 7], ["barty", 5.0, -3.9, 1.0, 7], ["linnea", 7.2, 7.6, 0.2, 8], ["wren", 7.0, -4.3, 0.2, 8]]
		for sp in spots:
			var who = NbContent.roster().filter(func(r_): return r_.key == sp[0])
			if who.is_empty(): print("NOBODY ", sp[0]); continue
			var g = Guest.new(); var look = who[0].look.duplicate()
			if not look.has("coat"): look["coat"] = 0x3F5E4A
			g.data = {"look": look, "key": sp[0], "name": who[0].name}
			folk.add_child(g); g.build(); g.remove_from_group("guests"); g.stand_still(); g.process_mode = Node.PROCESS_MODE_DISABLED
			for k_ in g.get_children(): k_.process_mode = Node.PROCESS_MODE_ALWAYS
			g.position = Vector3(sp[1], 0.07 if sp[0] == "opal" else -0.05, sp[2]); g.rotation.y = sp[3]; g.set_meta("r", sp[4])
			for a_ in [["ArmL", 1.0], ["ArmR", -1.0]]:
				var an = g.find_child(a_[0], true, false); if sp[0] == "bram": print("ARM ", a_[0], an.rotation, an.position)
				an.rotation.z = an.rotation.z * 0.25; an.rotation.x = 0.12 * a_[1]
	var cat = n("Cat")
	print("CAT ", cat, " ", cat.get_class(), " ", cat.global_position, " ", cat.get_children().slice(0, 6))
	if n("BareFence") == null:
		var bf = Bare.new(); w.add_child(bf); bf.name = "BareFence"
		await s.get_tree().create_timer(3.0, true, false, true).timeout
		bf.name = "BareFence"; print("BARE ", bf.get_child_count())
	cam.far = 52.0
	var moon = s.get_node("Moon"); moon.look_at_from_position(Vector3(-7, 15, 16), Vector3.ZERO); moon.shadow_enabled = false; moon.light_energy = 0.42; moon.light_color = Color("#9fb6ff")
	cam.environment.ambient_light_energy = 0.22; cam.environment.ambient_light_color = Color("#6f86e0")
	for l in w.find_children("*", "OmniLight3D", true, false): l.visible = false
	var A = Vector3(13.2, 5.0, 19.0); var B = Vector3(0.95, 2.0, 1.5); var F = 27.0
	for r in range(1, 9):
		rank(r)
		for l in w.find_children("*", "OmniLight3D", true, false): l.visible = false
		var on = r >= 2
		n("Cat").visible = on
		for g in s.get_node("Folk").get_children(): g.visible = r >= g.get_meta("r")
		quad("QWin", Vector3(-2.05, 1.55, 2.72), Vector2(2.1, 1.3), 0).material_override.albedo_color = Color("#ffb84d") if on else Color("#141a33")
		quad("QWin2", Vector3(3.72, 1.6, -1.9), Vector2(1.5, 1.3), PI / 2).material_override.albedo_color = Color("#ffb84d") if on else Color("#141a33")
		lamp("LPorch", Vector3(2.3, 2.1, 4.7), 2.0 if on else 0.0, 6.5)
		lamp("LWin", Vector3(-2.0, 1.4, 4.3), 1.5 if on else 0.0, 5.0)
		lamp("LSide", Vector3(5.0, 1.5, -1.9), 1.3 if on else 0.0, 4.0)
		var i = 0
		for p in w.get_node("OutsideProps").LANTERNS:
			lamp("LP%d" % i, Vector3(p.x, 0.75, p.y), 0.5 if on else 0.0, 2.6); i += 1
		lamp("LCool", Vector3(11, 4, 5), 0.9, 10.0, Color("#7f9cff")); lamp("LFolk", Vector3(7.2, 1.9, 9.2), 0.7 if r >= 7 else 0.0, 4.5)
		lamp("LSwing", Vector3(-2.3, 1.8, 9.8), 0.9 if r >= 5 else 0.0, 4.0)
		lamp("LArch", Vector3(2.46, 2.0, 11.6), 0.9 if r >= 6 else 0.0, 4.5)
		lamp("LFire", Vector3(5.9, 0.8, -5.9), 3.0 if r >= 7 else 0.0, 7.0, Color("#ff8a3c"))
		await shot("r%d" % r, A, B, F)
	var P = {}
	var pr = func(v): var q = cam.unproject_position(v); return [q.x, q.y]
	P.win = [Vector3(-2.95,1.0,2.9),Vector3(-1.15,1.0,2.9),Vector3(-1.15,2.1,2.9),Vector3(-2.95,2.1,2.9)].map(pr)
	P.win2 = [Vector3(3.95,1.15,-1.3),Vector3(3.95,1.15,-2.5),Vector3(3.95,2.05,-2.5),Vector3(3.95,2.05,-1.3)].map(pr)
	P.door = [pr.call(Vector3(2.35, 1.75, 2.97))]
	P.lan = w.get_node("OutsideProps").LANTERNS.map(func(p): return pr.call(Vector3(p.x + (0.2 if p.x < 2 else -0.2), 0.72, p.y)))
	P.eyes = []
	for g in s.get_node("Folk").get_children():
		var L = []; 
		for d_ in g.find_children("*", "Decal", true, false): L.append(pr.call(d_.global_position))
		P.eyes.append([g.get_meta("r"), L, g.data.key])
	P.chim = []
	for m in w.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).to_lower().contains("chim") and m.is_visible_in_tree(): print("CH ", m.name, (m.global_transform * m.get_aabb()))
	P.chim = [pr.call(Vector3(0, 6.3, -3.2))]
	P.fire = [pr.call(Vector3(5.9, 0.35, -5.9))]; P.star = [pr.call(Vector3(-2.3, 4.62, 0))]; P.peak = [pr.call(Vector3(1.9, 3.5, 5.3))]
	P.arch = [pr.call(Vector3(2.46, 2.3, 11.6))]; P.swl = [pr.call(Vector3(-1.5, 1.85, 9.1))]
	var sag = func(a, b, d, st): 
		var n_ = roundi(a.distance_to(b) / st); var o = []
		for i in n_ + 1: o.append(pr.call(a.lerp(b, float(i) / n_) - Vector3(0, sin(float(i) / n_ * PI) * d, 0)))
		return o
	P.porch = [sag.call(Vector3(-4.1, 2.38, 5.3), Vector3(0.0, 2.38, 5.3), 0.3, 0.4), sag.call(Vector3(0.0, 2.38, 5.3), Vector3(4.1, 2.38, 5.3), 0.34, 0.4)]
	P.path = [sag.call(Vector3(1.35, 2.42, 5.2), Vector3(1.62, 2.28, 10.85), 0.3, 0.4), sag.call(Vector3(3.57, 2.42, 5.2), Vector3(3.3, 2.28, 10.85), 0.3, 0.4)]
	P.swing = [sag.call(Vector3(-3.6, 2.03, 10.35), Vector3(-1.1, 2.03, 10.35), 0.1, 0.35)]
	P.fence = [sag.call(Vector3(-8.1, 0.72, 11.35), Vector3(1.5, 0.72, 11.35), 0.0, 0.45), sag.call(Vector3(3.4, 0.72, 11.35), Vector3(8.1, 0.72, 11.35), 0.0, 0.45)]
	var hang = [Vector3(4.3, 2.42, -3.45), Vector3(7.75, 2.14, -4.0), Vector3(7.75, 2.14, -7.9), Vector3(3.95, 2.14, -7.3)]
	P.firel = [sag.call(hang[0], hang[1], 0.26, 0.5), sag.call(hang[1], hang[2], 0.26, 0.5)]
	P.eave = [sag.call(Vector3(-4.6, 2.62, 5.75), Vector3(-0.9, 2.62, 5.75), 0.0, 0.4)]
	P.ground = [Vector3(0.2,0,8.4), Vector3(4.9,0,8.0), Vector3(-0.6,0,7.4), Vector3(5.6,0,9.3), Vector3(2.3,0,9.2), Vector3(6.4,0,7.4), Vector3(2.4,0,6.9)].map(pr)
	FileAccess.open(s.dir.path_join("P.json"), FileAccess.WRITE).store_string(JSON.stringify(P))
