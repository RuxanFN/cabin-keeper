class_name ChimneySmoke
extends GPUParticles3D
## Smoke from a chimney, a stovepipe, a tailpipe or a wrecked hood: Fx.vapor's lumps, small and warm from the fire below as they
## leave, swelling and thinning as they climb, curling on a little turbulence. With `windy` the whole column leans with
## `Snowfall.wind` and answers each gust.

const CHIMNEY := Vector3(0.15, 6.45, -3.45)   ## the leaning chimney's mouth (build_cabin_clay.py), in the inn's coordinates

var windy := false


## One emitter of puffs: `life` seconds aloft, `rate` per second, `rise` m/s, quad `size`.
static func make_puffs(life := 7.5, rate := 6.0, rise := .77, size := 1.0, opacity := .62) -> ChimneySmoke:
	var src := Fx.vapor(maxi(4, int(life * rate)), life, size, Color(0.86, 0.87, 0.92, opacity), 2.0)
	var p := ChimneySmoke.new()
	p.name = "Smoke"
	p.amount = src.amount
	p.lifetime = life
	p.local_coords = false
	p.draw_order = src.draw_order
	p.cast_shadow = src.cast_shadow
	p.process_material = src.process_material
	p.draw_pass_1 = src.draw_pass_1
	src.free()
	p.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 30, 40))
	p.randomness = 0.6
	var pm := p.process_material as ParticleProcessMaterial
	pm.spread = 8.0
	pm.initial_velocity_min = maxf(0.0, rise - 0.15)
	pm.initial_velocity_max = rise + 0.15
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = size * 0.08
	pm.turbulence_enabled = true   # eddies: the column curls instead of climbing straight
	pm.turbulence_noise_strength = rise * 0.8
	pm.turbulence_noise_scale = 1.4
	pm.turbulence_noise_speed = Vector3(0, 0.3, 0)
	pm.turbulence_influence_min = 0.002
	pm.turbulence_influence_max = 0.008   # a nudge: more, and the eddies hold the smoke down
	return p


## The chimney: smoke while the hearth is going, leaning with the wind.
static func chimney(inn: Node3D) -> ChimneySmoke:
	var p := make_puffs(8.0, 4.5, 0.9, 1.0, 0.85)
	p.name = "ChimneySmoke"
	p.position = CHIMNEY
	p.windy = true
	p.layers = SkyLook.SNOW_LAYER   # the hearth's light skips it: it came through the roof and turned the whole column brown
	Fx.vapor_mat(p).set_shader_parameter("warmth", 0.5)
	p.add_to_group("chimney_smoke")
	inn.add_child(p)
	return p


func _process(_dt: float) -> void:
	if windy:   # as a steady push on every puff in the air, not only the new ones
		var w := SkyLook.wind * (0.12 + SkyLook.storm() * 0.7) * 2.0 / lifetime
		var pm := process_material as ParticleProcessMaterial
		var g := Vector3(w.x, 0.0, w.y)
		if pm.gravity.distance_squared_to(g) > 0.000025:
			pm.gravity = g
	if is_in_group("chimney_smoke"):
		var lit := float(GameState.n.get("fire", 0.0)) > 4.0
		if emitting != lit:
			emitting = lit
