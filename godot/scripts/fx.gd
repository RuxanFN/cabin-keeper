class_name Fx
## The game's particle effects: smoke, steam and powder snow (`vapor`), wood-fire licks (`flames`), fire sparks (`sparks`)
## and crumbs of snow or water (`crumbs`). Every fire, chimney and puff in the game is one of these four, so they share one look:
## chunky, storybook, lit by the scene's own lights. Snow stays matte: no glitter (Kevin, 2026-12-11).

static var _noise: NoiseTexture2D
static var _bumps: NoiseTexture2D


## Round billows, like cauliflower; `bumps` is the same noise as a normal map.
static func _tex(normal: bool) -> NoiseTexture2D:
	var f := FastNoiseLite.new()
	f.seed = 7
	f.noise_type = FastNoiseLite.TYPE_CELLULAR
	f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	f.frequency = 0.03
	f.fractal_octaves = 2
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.invert = true
	t.noise = f
	t.as_normal_map = normal
	t.bump_strength = 6.0
	return t


static func noise() -> NoiseTexture2D:
	if _noise == null:
		_noise = _tex(false)
	return _noise


static func bumps() -> NoiseTexture2D:
	if _bumps == null:
		_bumps = _tex(true)
	return _bumps


## A soft round dot, for the porch's all-clear shimmer.
static func dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


static func curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in points:
		c.max_value = maxf(c.max_value, p.y)
	for p: Vector2 in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


static func ramp(at: Array, colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.use_hdr = true
	return t


static func _emitter(amount: int, life: float, pm: ParticleProcessMaterial, mesh: Mesh) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Smoke, steam or powder: lumps `size` m across that swell to `grow` times that. The caller sets the way they move on
## `process_material` and the look (`lumps`, `erode`, `warmth`...) on `vapor_mat(p)`.
static func vapor(amount: int, life: float, size: float, tint: Color, grow := 2.0) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.gravity = Vector3.ZERO
	pm.anim_offset_max = 1.0   # the shader's seed
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -20.0
	pm.angular_velocity_max = 20.0
	pm.scale_min = 0.75
	pm.scale_max = 1.2
	pm.scale_curve = curve([Vector2(0, 0.35), Vector2(0.2, 0.35 + (grow - 0.35) * 0.45), Vector2(0.5, 0.35 + (grow - 0.35) * 0.72), Vector2(1, grow)])
	pm.color_ramp = ramp([0.0, 0.08, 0.55, 1.0], [Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/vapor.gdshader")
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("bumps", bumps())
	m.set_shader_parameter("tint", tint)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	var p := _emitter(amount, life, pm, q)
	p.local_coords = false
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	return p


static func vapor_mat(p: GPUParticles3D) -> ShaderMaterial:
	return p.draw_pass_1.surface_get_material(0)


## Steam off something hot: thin, smooth, curling.
static func steam(amount: int, life: float, size: float, rise: float, opacity: float) -> GPUParticles3D:
	var p := vapor(amount, life, size, Color(0.96, 0.95, 0.93, opacity), 1.8)
	var pm := p.process_material as ParticleProcessMaterial
	pm.spread = 14.0
	pm.initial_velocity_min = rise * 0.7
	pm.initial_velocity_max = rise * 1.2
	var m := vapor_mat(p)
	m.set_shader_parameter("lumps", 0.3)
	m.set_shader_parameter("fill", Color(0.38, 0.38, 0.42))
	return p


## A one-shot puff of powder snow.
static func powder(amount: int, life: float, size: float, opacity := 0.55) -> GPUParticles3D:
	var p := vapor(amount, life, size, Color(0.9, 0.93, 0.98, opacity), 2.2)
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	vapor_mat(p).set_shader_parameter("lumps", 0.7)
	vapor_mat(p).set_shader_parameter("fill", Color(0.39, 0.38, 0.46))   # as bright as the snow it came off
	vapor_mat(p).set_shader_parameter("soft", 0.15)
	return p


## Little crumbs of snow or drops of water, thrown up and falling back (one shot). `stretch` draws a drop out along its flight.
static func crumbs(amount: int, life: float, radius: float, mat: Material, stretch := 1.0) -> GPUParticles3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0 * stretch
	s.radial_segments = 10   # round: with 5 the plow's clods read as hexagons
	s.rings = 5
	s.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.35
	pm.scale_max = 1.2
	pm.scale_curve = curve([Vector2(0, 1), Vector2(0.7, 0.85), Vector2(1, 0)])
	pm.particle_flag_align_y = stretch != 1.0
	var p := _emitter(amount, life, pm, s)
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.local_coords = false
	return p


static func snow_crumb() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.95, 0.99)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.emission_enabled = true   # snow lets light through: without it the crumbs are darker than the snow they fly from
	m.emission = Color(0.33, 0.31, 0.37)
	return m


static func water_drop() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.9, 0.95)
	m.roughness = 0.1
	m.emission_enabled = true   # catches the dock lantern even at night
	m.emission = Color(0.35, 0.45, 0.5)
	m.emission_energy_multiplier = 0.35
	return m


## A wood fire standing `tall` m over a bed `half` m (half its width and depth). Scale the node to raise or lower it.
static func flames(amount: int, half: Vector2, tall: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(half.x, 0.01, half.y)
	pm.direction = Vector3.UP
	pm.spread = 4.0
	pm.initial_velocity_min = tall * 0.25
	pm.initial_velocity_max = tall * 0.75
	pm.gravity = Vector3.ZERO
	pm.anim_offset_max = 1.0   # the shader's seed
	pm.radial_accel_min = -half.x * 3.0   # the draught draws them together toward the tip
	pm.radial_accel_max = -half.x * 1.0
	pm.scale_min = 0.6
	pm.scale_max = 1.15
	pm.scale_curve = curve([Vector2(0, 0.55), Vector2(0.3, 1), Vector2(1, 0.7)])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flame.gdshader")
	m.set_shader_parameter("noise", noise())
	var q := QuadMesh.new()
	q.size = Vector2(tall * 0.62, tall * 0.8)
	q.center_offset = Vector3(0, tall * 0.4, 0)
	q.material = m
	var p := _emitter(amount, 0.8, pm, q)
	p.local_coords = true   # so the node's scale raises and lowers the fire
	p.randomness = 0.4
	p.visibility_aabb = AABB(Vector3(-half.x - tall, -0.1, -half.y - tall), Vector3(2.0 * (half.x + tall), tall * 2.2, 2.0 * (half.y + tall)))
	return p


## Sparks swirling up on the draught, each drawing a short curved trail. `rise` m/s; `burst` is a one-shot crackle that arcs back down.
static func sparks(amount: int, life: float, half: Vector2, rise: float, burst := false) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(half.x, 0.03, half.y)
	pm.direction = Vector3.UP
	pm.spread = 38.0 if burst else 16.0
	pm.initial_velocity_min = rise * 0.4
	pm.initial_velocity_max = rise * 1.25
	pm.gravity = Vector3(0, -1.6 if burst else 0.25, 0)
	pm.damping_min = 0.1
	pm.damping_max = 0.5
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6
	pm.turbulence_noise_scale = 1.4
	pm.turbulence_noise_speed = Vector3(0, 0.6, 0)
	pm.turbulence_influence_min = 0.005
	pm.turbulence_influence_max = 0.012 if burst else 0.04
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.lifetime_randomness = 0.6
	pm.color_ramp = ramp([0.0, 0.35, 0.75, 1.0], [Color(5.0, 2.4, 0.6), Color(3.6, 1.2, 0.18), Color(1.7, 0.35, 0.04), Color(0.4, 0.03, 0.0, 0.0)])
	pm.particle_flag_align_y = true
	var tube := TubeTrailMesh.new()
	tube.radius = 0.0055
	tube.radial_steps = 4
	tube.sections = 4
	tube.section_length = 0.03
	tube.section_rings = 2
	var taper := Curve.new()
	taper.add_point(Vector2(0, 1))
	taper.add_point(Vector2(1, 0.15))
	tube.curve = taper
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spark.gdshader")
	tube.material = m
	var p := _emitter(amount, life, pm, tube)
	p.trail_enabled = true
	p.trail_lifetime = 0.1
	p.fixed_fps = 60   # at 30 the trails were three straight kinks
	p.local_coords = false
	p.one_shot = burst
	p.emitting = false
	p.explosiveness = 0.92 if burst else 0.0
	p.randomness = 0.8
	return p


## A round hose or wire `r` thick along `pts`.
static func tube(pts: PackedVector3Array, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 8
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := t.cross(Vector3.UP)
		n = (n if n.length() > 0.01 else t.cross(Vector3.RIGHT)).normalized()
		var bn := t.cross(n)
		for k in SEG:
			var a := TAU * k / SEG
			var d := n * cos(a) + bn * sin(a)
			st.set_normal(d)
			st.add_vertex(pts[i] + d * r)
	for i in pts.size() - 1:
		for k in SEG:
			var a := i * SEG + k
			var b := i * SEG + (k + 1) % SEG
			for v in [a, a + SEG, b, b, a + SEG, b + SEG]:   # clockwise from outside: the other way round it showed its dark inside
				st.add_index(v)
	var m := st.commit()
	if mat:
		m.surface_set_material(0, mat)
	return m
