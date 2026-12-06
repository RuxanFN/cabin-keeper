class_name ChimneySmoke
extends GPUParticles3D
## 1.0's chimney smoke (Particles section: SMOKE_TEX, `smoke`): chunky storybook cloud puffs, not a soft blur. Four lumpy
## cloud shapes in a 2x2 sheet, each with a lit crown and a shaded underside; each puff turns slowly as it climbs, starts
## small and warm from the fire below, then swells, cools to moonlit grey-blue and thins away. They drift with
## `Snowfall.wind`. The ice hut and the sauna reuse `make_puffs()` for their stovepipes. Add under the Inn node.

const CHIMNEY := Vector3(0, 5.72, -3.45)   ## 1.0 emit() spot, in the inn's coordinates
static var _sheet: ImageTexture


## The 2x2 cloud sheet: baked colour (shade to light by where the paint is lit) with the puff's shape in alpha.
static func sheet() -> ImageTexture:
	if _sheet:
		return _sheet
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lit := Image.create(256, 256, false, Image.FORMAT_RF)
	var alpha := Image.create(256, 256, false, Image.FORMAT_RF)
	var disc := func(img: Image, cx: float, cy: float, r: float, v: float, x0: int, y0: int):
		for py in range(maxi(y0, int(cy - r)), mini(y0 + 128, int(cy + r) + 1)):
			for px in range(maxi(x0, int(cx - r)), mini(x0 + 128, int(cx + r) + 1)):
				var d := Vector2(px - cx, py - cy).length() / r
				if d < 1.0:
					var f := clampf((1.0 - d) * 3.0, 0.0, 1.0)   # a soft edge, like the 1.0 blur
					var c := img.get_pixel(px, py).r
					img.set_pixel(px, py, Color(maxf(c, v * f + c * (1.0 - f)), 0, 0))
	for c in 4:
		var ox := (c % 2) * 128 + 64
		var oy := (c >> 1) * 128 + 66
		var n := 5 + (c % 3)
		var bumps: Array = []
		for k in n:
			var a := float(k) / n * TAU + rng.randf() * 0.6
			var d := 14.0 + rng.randf() * 12.0
			bumps.append([ox + cos(a) * d, oy + sin(a) * d * 0.8, 17.0 + rng.randf() * 11.0])
		bumps.append([ox, oy, 26.0 + rng.randf() * 6.0])
		var x0 := (c % 2) * 128
		var y0 := (c >> 1) * 128
		for b in bumps:
			disc.call(alpha, b[0], b[1], b[2], 1.0, x0, y0)
			disc.call(lit, b[0], b[1], b[2], 0.24, x0, y0)       # the whole puff, in shadow
		for b in bumps:
			disc.call(lit, b[0] - 3, b[1] - 5, b[2] * 0.8, 0.59, x0, y0)   # each bump catches the light on its upper side
		for b in bumps:
			disc.call(lit, b[0] - 5, b[1] - 8, b[2] * 0.5, 1.0, x0, y0)    # a bright crown
	var out := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var shade := Color(.26, .28, .4)
	var light := Color(.72, .75, .88)
	for y in 256:
		for x in 256:
			var col := shade.lerp(light, lit.get_pixel(x, y).r)
			col.a = minf(1.0, alpha.get_pixel(x, y).r * 1.15)
			out.set_pixel(x, y, col)
	_sheet = ImageTexture.create_from_image(out)
	return _sheet


## One emitter of puffs: `life` seconds aloft, `rate` per second, `rise` m/s, quad `size`.
static func make_puffs(life := 7.5, rate := 6.0, rise := .77, size := 1.0, opacity := .62) -> ChimneySmoke:
	var p := ChimneySmoke.new()
	p.name = "Smoke"
	p.amount = maxi(4, int(life * rate))
	p.lifetime = life
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 30, 40))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = sheet()
	mat.particles_anim_h_frames = 2
	mat.particles_anim_v_frames = 2
	mat.particles_anim_loop = false
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = rise - 0.15
	pm.initial_velocity_max = rise + 0.15
	pm.gravity = Vector3.ZERO
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -35.0
	pm.angular_velocity_max = 35.0
	pm.anim_offset_min = 0.0
	pm.anim_offset_max = 0.75
	var grow := Curve.new()   # starts small and dense, swells (1.0: .3 + sqrt(age) * 1.9)
	for i in 6:
		var k := i / 5.0
		grow.add_point(Vector2(k, 0.3 + sqrt(k) * 1.9))
	grow.max_value = 2.5
	var ct := CurveTexture.new()
	ct.curve = grow
	pm.scale_curve = ct
	var ramp := Gradient.new()   # warm from the fire as it leaves, then plain; thins away
	ramp.offsets = PackedFloat32Array([0.0, 0.07, 0.22, 0.35, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, .8, .6, 0.0), Color(1.0, .85, .7, opacity), Color(1, 1, 1, opacity * 0.95),
		Color(1, 1, 1, opacity * 0.85), Color(1, 1, 1, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	p.draw_pass_1 = quad
	p.randomness = 1.0
	return p


func _ready() -> void:
	pass


## The chimney: smoke while the hearth is going, leaning with the wind.
static func chimney(inn: Node3D) -> ChimneySmoke:
	var p := make_puffs()
	p.name = "ChimneySmoke"
	p.position = CHIMNEY
	p.add_to_group("chimney_smoke")
	inn.add_child(p)
	return p


func _process(_dt: float) -> void:
	if not is_in_group("chimney_smoke"):
		return
	emitting = float(GameState.n.get("fire", 0.0)) > 4.0
	var pm := process_material as ParticleProcessMaterial
	var s := Fire.storm()
	var w := Snowfall.wind * (0.12 + s * 0.7) / 0.77
	pm.direction = Vector3(w.x, 1.0, w.y).normalized()
