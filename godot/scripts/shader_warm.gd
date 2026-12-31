class_name ShaderWarm
extends RefCounted
## Every kind of thing in the world drawn once, behind the loading screen, as it is drawn from the car. Godot makes a shader ready for the picture
## with reflections as its mesh loads, but the car's picture has none (sky.gd `_shade_step`), and the mirror's is not smoothed: those it
## made as each thing first came into view, and the first drive on a new PC froze for about a second at a time, some ten times over.
## The graphics driver keeps them on the disk, so it only takes long once.

const EACH := 60   ## things a frame


static var seen := {}   ## what has been drawn


## The first of each mix of shader, kind of material and mesh layout among `things` that has not been `seen`: [mesh or multimesh, {surface: material}, overlay, mirrored]
static func kinds(things: Array) -> Array:
	var made := {}   # material -> what sort it is
	var out := []
	var sort := func(m: Material) -> String:
		if m == null:
			return "-"
		if not made.has(m):
			if m is ShaderMaterial:
				made[m] = str(m.shader.get_instance_id()) if m.shader else "-"
			else:
				var s := m.get_class()
				for p in m.get_property_list():
					if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT]:   # the switches make the shader, the numbers and pictures don't
						s += ",%s" % m.get(p.name)
					elif p.type == TYPE_OBJECT and p.name.ends_with("_texture"):
						s += ",%s" % (m.get(p.name) != null)
				made[m] = s
		return made[m]
	for g in things:
		if g is SpriteBase3D or g is Label3D:   # these make their own mesh and material
			var k := "%s|%s|%s|%s|%s|%s|%s|%s" % [g.get_class(), g.shaded, g.double_sided, g.no_depth_test, g.fixed_size, g.alpha_cut, g.texture_filter, g.billboard]
			if not seen.has(k):
				seen[k] = true
				out.append([g])
			continue
		var meshes := []
		if g is MeshInstance3D:
			meshes = [g.mesh]
		elif g is MultiMeshInstance3D:
			meshes = [g.multimesh.mesh if g.multimesh else null]
		elif g is GPUParticles3D:
			meshes = range(g.draw_passes).map(func(i): return g.get_draw_pass_mesh(i))
		elif g is CPUParticles3D:
			meshes = [g.mesh]
		var turned: bool = g.global_basis.determinant() < 0.0   # a mirrored copy shows its other side
		for mesh: Mesh in meshes:
			if mesh == null:
				continue
			var fresh := false
			var mats := {}
			for i in mesh.get_surface_count():
				var own: Material = g.get_active_material(i) if g is MeshInstance3D else g.material_override if g.material_override else mesh.surface_get_material(i)
				mats[i] = own
				var layout: int = mesh.surface_get_format(i) if mesh is ArrayMesh else -1
				while own:
					var k := "%s|%d|%s|%s" % [sort.call(own), layout, g is MultiMeshInstance3D or g is GPUParticles3D, turned]
					if not seen.has(k):
						seen[k] = true
						fresh = true
					own = own.next_pass
			if fresh and g is GPUParticles3D:
				out.append([g])
			elif fresh:
				out.append([g.multimesh if g is MultiMeshInstance3D else mesh, mats, g.material_overlay, turned])
	return out


## Under `host`, while something covers the picture.
static func run(root: Node, host: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var t0 := Time.get_ticks_msec()
	var all := kinds(root.find_children("*", "GeometryInstance3D", true, false))
	var world := World3D.new()
	world.environment = Environment.new()
	var views: Array[SubViewport] = []
	for aa in [host.get_viewport().msaa_3d, Viewport.MSAA_DISABLED]:   # the driver's view, the mirror's
		var vp := SubViewport.new()
		vp.size = Vector2i(64, 64)
		vp.world_3d = world
		vp.msaa_3d = aa
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.add_child(Camera3D.new())
		host.add_child(vp)
		views.append(vp)
	var here: Array[Node] = []
	while not all.is_empty():
		for i in mini(EACH, all.size()):
			var k: Array = all.pop_back()
			var g: GeometryInstance3D
			if k[0] is Node:
				if not is_instance_valid(k[0]):
					continue
				g = k[0].duplicate(0)
				g.visible = true
			elif k[0] is MultiMesh:
				g = MultiMeshInstance3D.new()
				g.multimesh = k[0]
				g.material_override = k[1].get(0)
			else:
				g = MeshInstance3D.new()
				g.mesh = k[0]
				for s: int in k[1]:
					g.set_surface_override_material(s, k[1][s])
			if k.size() > 1:
				g.material_overlay = k[2]
				g.scale.x = -1.0 if k[3] else 1.0
			g.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)   # in view, wherever it lies
			views[0].add_child(g)
			here.append(g)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		for g in here:
			g.free()
		here.clear()
		if not is_instance_valid(host) or not host.is_inside_tree():
			break
	for vp in views:
		if is_instance_valid(vp):
			vp.queue_free()
	print("shaders: warmed in %d ms" % (Time.get_ticks_msec() - t0))
