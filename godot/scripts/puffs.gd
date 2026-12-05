class_name Puffs
## Soft grey puffs for chimneys and steam (the sauna's stovepipe, its door, the ice hut's pipe, the cold plunge). 1.0's chunky
## storybook smoke sheet and its snow-wind drift belong to the snow and yard PR (15); until it lands this is one small
## GPUParticles3D per vent: warm white fading to nothing, rising and slowly growing. `local_coords` is off, so puffs that have
## left the vent stay where they are when the vent's building turns.
## shortcut: one soft round sprite, no lumpy cloud sheet, no wind drift; swap `make` for the PR 15 emitter when it exists.


static func make(parent: Node3D, tint: Color, size: float, rise: float, life: float, amount: int, spread := 14.0) -> GPUParticles3D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(tint.r, tint.g, tint.b, 0.0), Color(tint.r, tint.g, tint.b, 0.5), Color(tint.r, tint.g, tint.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	var disc := Gradient.new()
	disc.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = disc
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = rise * 0.7
	pm.initial_velocity_max = rise * 1.2
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.8))
	var ct := CurveTexture.new()
	ct.curve = grow
	pm.scale_curve = ct
	pm.color_ramp = ramp
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = pm
	p.draw_pass_1 = quad
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p
