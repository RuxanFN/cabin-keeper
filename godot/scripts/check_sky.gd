extends Node
## `--check` for port PR 4: the afternoon runs into dusk, then a night runs from 20 to 30 at a raised time_scale through
## GameState's own clock, the wall clock strikes each hour, the sky goes from dusk to dawn colours, and dawn comes.
## Called by main.gd (the street scene has the same WorldEnvironment/Sun/Inn as the inn); run() returns "" or why it failed.

const SCALE := 120.0


func run(host: Node) -> String:
	host.add_child(self)
	var sky := NightSky.new()
	host.add_child(sky)
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	# the afternoon: closed it takes DAY_HOUR s per hour, open dusk falls in DUSK_HOUR s per hour
	GameState.n = GameState.fresh_night()
	GameState.n.live = true
	var start: float = GameState.n.day
	if start != NightClock.WAKE:
		return "day 2 should start at 5 AM (got %.2f)" % start
	NightClock.tick(NightClock.DAY_HOUR)
	if absf(float(GameState.n.day) - (start + 1.0)) > 0.01:
		return "closed: DAY_HOUR s should be one hour of day (%.2f -> %.2f)" % [start, GameState.n.day]
	GameState.n.over = true   # in bed early (night_flow sleep): the afternoon stops with the night
	NightClock.tick(NightClock.DAY_HOUR)
	if absf(float(GameState.n.day) - (start + 1.0)) > 0.01:
		return "the afternoon kept running after the night ended (%.2f)" % GameState.n.day
	GameState.n.over = false
	GameState.n.open = true
	GameState.n.day = NightClock.OPEN_HOUR   # what NightFlow's open time-lapse leaves
	NightClock.tick(NightClock.DUSK_HOUR * 10.0)
	if float(GameState.n.day) != 20.0 or float(GameState.n.time) != 0.0:
		return "open: dusk should have fallen and the night not yet started (day %s, time %s)" % [GameState.n.day, GameState.n.time]
	var hold := NightClock.hold
	for at: Array in [[12.0, 0.0], [21.0, 1.0]]:   # the lamps along the way: out at noon, lit at nine in the evening
		NightClock.hold = at[0]
		var lit := NightSky.lamp_dark()
		NightClock.hold = hold
		if not is_equal_approx(lit, at[1]):
			return "at %d h the road's lamps are %.2f lit, not %.0f" % [at[0], lit, at[1]]
	# sky colours and lights by the hour
	var dusk := NightSky.sky_colors(18.6)
	var mid := NightSky.sky_colors(25.5)
	var dawn := NightSky.sky_colors(29.0)   # 5 AM
	# 2.0: a morning hour (the day going by after the ledger) blends from 9 AM's keys into 2 PM's, with no jump at either end
	if not NightSky.sky_colors(7.0)[1].is_equal_approx(NightSky.sky_colors(31.0)[1]) or not NightSky.sky_colors(13.999)[0].is_equal_approx(NightSky.sky_colors(14.0)[0]):
		return "morning sky colours should wrap onto the dawn and the 2 PM keys"
	if mid[0].get_luminance() > 0.01 or dawn[1].r < dawn[1].b or dusk[1].get_luminance() < mid[1].get_luminance():
		return "sky colours by the hour look wrong (dusk %s, midnight %s, dawn %s)" % [dusk, mid, dawn]
	# the daylight (2026-12-28): a stronger sun out of doors, the rooms left as they were; the fog comes with the foggy event and goes again
	var hold := NightClock.hold
	var event = GameState.n.get("event", "")
	NightClock.hold = 13.0
	GameState.n.event = "clear"
	var suns := []
	for yard in [0.0, 1.0]:
		sky._yard = yard
		sky.update_sky(0.0)
		suns.append([sky.day_k, sky.sun.light_energy])
	var mists := []
	for ev in ["clear", "fog", "clear"]:
		GameState.n.event = ev
		for i in 60:
			sky._fog_step(0.2)
		mists.append(sky._mist)
	NightClock.hold = hold
	GameState.n.event = event
	if suns[0][0] != 0.0 or suns[1][0] < 0.5 or suns[1][1] < suns[0][1] * 1.2:
		return "the daylight should be stronger out of doors and leave the rooms alone (day_k, sun: %s)" % [suns]
	if mists[0] > 0.01 or mists[1] < 0.9 or mists[2] > 0.01:
		return "the fog should come on a foggy night only (clear, fog, clear: %s)" % [mists]
	# 2.0 render look on top of 1.0's light: contact shade, bounce, lamp haze and split moon shadows are on; pines get the needle shader
	var e := sky.env
	if not (e.ssao_enabled and e.sdfgi_enabled and e.volumetric_fog_enabled and e.glow_enabled) or sky.sun.directional_shadow_mode != DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS:
		return "NightSky.grade did not set up SSAO, SDFGI, volumetric fog, glow and 2-split shadows"
	var keep_q = GameState.settings.get("gfx", 2)   # the Quality setting: Low drops GI, haze and contact shade, High brings them back
	var qe := Environment.new()
	GameState.settings.gfx = 0
	Quality.env(qe)
	if e.ssao_light_affect < 0.5:
		return "contact shade should show in sunlight too (ssao_light_affect %.2f)" % e.ssao_light_affect
	var low_ok := not (qe.sdfgi_enabled or qe.ssao_enabled or qe.ssil_enabled or qe.volumetric_fog_enabled)
	GameState.settings.gfx = 2
	var keep_b = GameState.settings.get("bright", 1.0)   # the Brightness slider turns the environment's adjustment on, and off again at 100%
	GameState.settings.bright = 1.2
	Quality.env(qe)
	var bright_ok := qe.adjustment_enabled and is_equal_approx(qe.adjustment_brightness, 1.2)
	GameState.settings.bright = 1.0
	Quality.env(qe)
	bright_ok = bright_ok and not qe.adjustment_enabled
	GameState.settings.bright = keep_b
	GameState.settings.q_ssr = 0   # one effect changed by hand shows as Custom; picking a preset again drops it
	Quality.env(qe)
	var own_ok := not qe.ssr_enabled and Quality.custom()
	Quality.follow_preset()
	Quality.env(qe)
	own_ok = own_ok and qe.ssr_enabled and not Quality.custom()
	for q in [0, 1, 2]:   # FSR and DLSS are choices: no preset turns them on
		GameState.settings.gfx = q
		own_ok = own_ok and Quality.pick("q_up") == 0
	GameState.settings.gfx = 2
	own_ok = own_ok and GameState.SETTINGS_DEF.q_up == -1
	var up_vp := SubViewport.new()   # Upscaling: FSR 2 at two thirds, without MSAA on top; off again, the whole picture
	GameState.settings.q_up = 1
	Quality.renderer(up_vp)
	own_ok = own_ok and up_vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and up_vp.scaling_3d_scale < 0.7 and up_vp.msaa_3d == Viewport.MSAA_DISABLED
	Quality.follow_preset()
	Quality.renderer(up_vp)
	own_ok = own_ok and up_vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and up_vp.msaa_3d == Viewport.MSAA_4X
	up_vp.free()
	var made := []   # each preset's shadows and crowd: [the sun's reach, what the lamp's shadow map draws, crowd, resolution]
	var qs := DirectionalLight3D.new()
	var ql := OmniLight3D.new()
	ql.shadow_enabled = true
	for q in [0, 1, 2]:
		GameState.settings.gfx = q
		Quality.sun(qs)
		Quality.lamp(ql)
		made.append([qs.directional_shadow_max_distance, ql.shadow_caster_mask, Quality.crowd(), Quality.scale()])
	var sides := []   # the Textures setting: a 4096 clay map whole on High, half on Med, a quarter on Low
	for q in [2, 1, 0]:
		GameState.settings.gfx = q
		SmallTextures.use(2 - Quality.pick("q_tex"))
		sides.append((ResourceLoader.load("res://assets/models/clay_grocery_GroceryClay.webp", "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D).get_width())
	qs.free()
	ql.free()
	GameState.settings.gfx = keep_q
	SmallTextures.use(2 - Quality.pick("q_tex"))
	if sides != [4096, 2048, 1024]:
		return "the Textures setting should load a 4096 map at 4096, 2048 and 1024 on High, Med and Low: %s" % [sides]
	for i in [0, 2, 3]:
		if not (made[0][i] < made[1][i] and made[1][i] < made[2][i]):
			return "the Low, Medium and High presets do not each cut more than the next: %s" % [made]
	if made[0][1] != Fire.LAMP_LAYER or made[2][1] & Fire.LAMP_LAYER == 0 or made[2][1] == Fire.LAMP_LAYER:
		return "Low should leave a lamp's shadow to the box in the walls, and High bring its casters back: %s" % [made]
	if not bright_ok:
		return "Quality.env did not apply the Brightness setting"
	if not own_ok:
		return "a per-effect graphics choice did not override the preset, or the preset did not reset it"
	if not low_ok or not (qe.sdfgi_enabled and qe.ssao_enabled and qe.ssr_enabled and qe.sdfgi_cascades == 4):
		return "Quality.env did not switch the effects for Low and back for High"
	var tree_src := (load("res://assets/models/trees.gltf") as PackedScene).instantiate()
	var pine := Pines.dress((tree_src.find_child("Tree_pine1Mesh", true, false) as MeshInstance3D).mesh)
	tree_src.free()
	var pines_src := Pines.TRIPO.instantiate()
	for k in ["Tree_pine1", "Tree_pine2", "Tree_pine3", "Tree_pine4", "Tree_pine5", "Tree_pine6", "Tree_pine7", "Tree_pine8", "Tree_young", "Tree_far"]:
		if k.begins_with("Tree_pine") and Pines._tripo_mesh(k) and Pines._tripo_mesh(k).surface_get_array_len(0) < 14000:
			return "%s has no far version in it (Pines._with_far)" % k
		if k.begins_with("Tree_pine"):
			var near_box := Pines._tripo_mesh(k).get_aabb().size
			var far_box := Pines._far_of(pines_src, k).get_aabb().size
			if ((near_box - far_box) / near_box).abs()[((near_box - far_box) / near_box).abs().max_axis_index()] > 0.15:
				return "%s changes shape far off: %s near by, %s far" % [k, near_box, far_box]
		var own := Pines._tripo_mesh(k)   # a kind missing from pines_tripo.glb would quietly fall back to the old card pine
		if own == null or not (own.surface_get_material(0) as ShaderMaterial).get_shader_parameter("tex"):
			return "pines_tripo.glb has no painted %s" % k
	pines_src.free()
	var on := []
	for i in pine.get_surface_count():
		var m := pine.surface_get_material(i)
		if m is ShaderMaterial:
			on.append("%s:%s" % [m.resource_name, (m as ShaderMaterial).shader.resource_path.get_file()])
	on.sort()
	if on != ["Bark:tree_part.gdshader", "Needles:pine.gdshader", "TreeSnow:tree_snow.gdshader"]:   # all three sway the same, so the snow never parts from its boughs in the wind
		return "Pines.dress left a tree part off the swaying shaders: %s" % [on]
	for sp in ["res://shaders/pine.gdshader", "res://shaders/tree_part.gdshader", "res://shaders/tree_snow.gdshader", "res://shaders/pine_tripo.gdshader"]:
		if not (load(sp) as Shader).code.contains("tree_sway("):
			return "%s does not sway with tree_sway.gdshaderinc" % sp
	# graphics pass (2026-12-11): the snow is matte (no glints anywhere on it), the pines sway with the wind, the film pass
	# grades by the hour (screen frost only when a blizzard has frozen you), dust motes wait in the room
	for sp in ["res://shaders/snow.gdshader", "res://shaders/snowfall.gdshader", "res://shaders/road_patch.gdshader"]:
		var code := (load(sp) as Shader).code
		if code.contains("v_glint") or code.contains("s_spark") or code.contains("float spark"):
			return "%s still has glints or sparkles (the snow must be matte)" % sp
	if not (load("res://shaders/tree_sway.gdshaderinc") as ShaderInclude).code.contains("ck_wind"):
		return "the pines no longer read the wind (ck_wind)"
	var film_code := (load("res://shaders/film.gdshader") as Shader).code
	if not (film_code.contains("uNight") and film_code.contains("uDusk")):
		return "the film pass lost its hour grade"
	var was := [GameState.n.get("event", ""), GameState.n.get("body", 75.0)]
	GameState.n["event"] = "fog"
	GameState.n["body"] = 0.0
	var frost := Fire.frozen()
	GameState.n["event"] = was[0]
	GameState.n["body"] = was[1]
	if frost > 0.0:
		return "screen frost outside a blizzard"
	var mitt := StandardMaterial3D.new()
	mitt.resource_name = "MittKnitRed"
	Hands.cloth(mitt)
	if not mitt.rim_enabled or mitt.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		return "Hands.cloth did not give the knit its sheen and sharp filtering"
	# graphics pass 2 (2026-12-11): wool sheen, footprint contact shade, curtain draught, pine snow puffs, window snow, drip bead
	var sky_code := (load("res://shaders/sky.gdshader") as Shader).code
	if not (sky_code.contains("vec4 clouds(") and sky_code.contains("uCover")) or sky_code.contains("spark"):
		return "sky.gdshader lost its volumetric clouds (or grew sparkle)"
	if not sky_code.contains("aurora_foot(") or sky_code.contains("fract(sin("):
		return "sky.gdshader lost its aurora curtains, or hashes with sin() again (hard vertical seams in the lights)"
	var room := host.get_node("Nav/Inn").find_children("*", "MeshInstance3D", true, false)
	if room.is_empty():
		return "the inn has no meshes to look for a rim light on"
	for mi: MeshInstance3D in room:   # Godot's rim takes every lamp in range at full strength, through shadow and distance: the bed glowed
		for i in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.rim_enabled and m.roughness > 0.8:
				return "%s has a rim light again: it shines however dark its corner is" % mi.name
	var snow_code := (load("res://shaders/snow.gdshader") as Shader).code + (load("res://shaders/snow_core.gdshaderinc") as ShaderInclude).code
	if not snow_code.contains("contact shade") or snow_code.contains("SPECULAR"):
		return "snow.gdshader lost its footprint contact shade, or grew a specular term"
	if not snow_code.contains("max(COLOR.rgb"):
		return "snow.gdshader can pow() a negative vertex colour: NaN pixels bloom into white blobs"
	if not (load("res://shaders/curtain.gdshader") as Shader).code.contains("draught"):
		return "the curtain shader has no draught"
	var stir := CurtainStir.new()
	stir._v = 3.0
	var peak := 0.0
	for i in 60:
		stir._process(0.016)
		peak = maxf(peak, absf(stir.draught))
	for i in 600:
		stir._process(0.016)
	var rest := stir.draught
	stir.free()
	if peak < 0.05 or absf(rest) > 0.01:
		return "the curtain draught peaked at %.3f and rested at %.3f (it should swing and ease back to still)" % [peak, rest]
	var pp := PinePuffs.new()
	var calm_ok := not pp.gusting()
	pp._avg = 1.0
	var keep_wind := Snowfall.wind
	Snowfall.wind = Vector2(3.0, 0.0)
	var gust_ok := pp.gusting()
	Snowfall.wind = Vector2(1.0, 0.0)
	var still_ok := not pp.gusting()
	Snowfall.wind = keep_wind
	pp.free()
	var pf := PinePuffs._puff()
	var soft: bool = pf.one_shot and Fx.vapor_mat(pf).shader.resource_path.ends_with("vapor.gdshader")
	pf.free()
	var lp := PinePuffs.new()   # a light slip of snow between gusts is a few flakes, a gust's shake a full puff
	lp.trees = [[Vector3.ZERO, 1.0]]
	lp._pool.append(PinePuffs._puff())
	lp.shake(0, true)
	var slip: float = lp._pool[0].amount_ratio
	lp._next = 0   # the check gave it a pool of one
	lp.shake(0)
	soft = soft and slip < 0.5 and lp._pool[0].amount_ratio == 1.0 and lp.fired == 2
	lp._pool[0].free()
	lp.free()
	if not (calm_ok and gust_ok and still_ok and soft):
		return "pine puffs: calm %s, gust %s, steady %s, soft one-shot %s" % [calm_ok, gust_ok, still_ok, soft]
	var ws := (load("res://assets/models/window_snow.glb") as PackedScene).instantiate()
	var found := 0
	for nm in ["Sill_w130", "Sill_w100", "Head_w130", "Head_w100"]:
		var mi := ws.find_child(nm, true, false) as MeshInstance3D
		if mi and SnowLook.PROP_SNOW.has(InnDress.mat_name(mi, 0)):
			found += 1
	var has_bead := ws.find_child("Drip_bead", true, false) != null
	ws.free()
	if found != 4 or not has_bead:
		return "window_snow.glb: %d of 4 snow caps on a SnowLook material, bead %s" % [found, has_bead]
	if NightSky.moon_direction(24.0).y < 0.5 or NightSky.moon_direction(19.0).y > 0.1 or NightSky.sun_direction(30.0).y < 0.0:
		return "moon and sun are not where the hour says"
	# the night, at a raised time_scale
	GameState.n = GameState.fresh_night()
	GameState.n.day = 20.0
	GameState.n.open = true
	GameState.n.live = true
	var strikes: Array = []
	var on_strike := func(c: int): strikes.append(c)
	GameState.hour_struck.connect(on_strike)
	var dawned := [false]
	GameState.dawn.connect(func(): dawned[0] = true)
	var seen := {}
	var t0 := Time.get_ticks_msec()
	Engine.time_scale = SCALE
	while not dawned[0] and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
		var h := NightClock.sky_hour()
		if h > 24.0 and not seen.has("mid"):
			seen.mid = [sky.sun.light_energy, sky.sun.light_color, sky.top]
		if h > 20.2 and not seen.has("dusk"):
			seen.dusk = sky.hor
	Engine.time_scale = 1.0
	GameState.hour_struck.disconnect(on_strike)
	if not dawned[0]:
		return "the night never ended (hour %.2f after 30 s)" % NightClock.sky_hour()
	await get_tree().process_frame
	if strikes != [9, 10, 11, 12, 1, 2, 3, 4, 5]:   # the night ends at 5 AM
		return "the clock struck %s (want 9 to 5, once an hour)" % [strikes]
	if absf(NightClock.sky_hour() - (20.0 + NightClock.NIGHT_HOURS)) > 0.01 or float(GameState.n.time) != GameState.NIGHT_LEN:
		return "dawn did not stop the clock at 5 AM (%.2f)" % NightClock.sky_hour()
	if sky.hor.r < sky.hor.b or sky.hor.get_luminance() < 0.1 or sky.hor.get_luminance() < seen.dusk.get_luminance() * 2.0:
		return "the horizon at dawn is %s (was %s at 8 PM): not dawn" % [sky.hor, seen.dusk]
	if seen.mid[0] <= 0.1 or seen.mid[0] > 2.0:
		return "no moonlight at midnight (energy %.2f)" % seen.mid[0]
	if sky._min_hand and (absf(sky._hour_hand.rotation.z + PI * 5.0 / 6.0) > 0.05 or absf(sky._min_hand.rotation.z) > 0.05):
		return "the wall clock reads %s at 5 AM (hour hand %.2f, minute hand %.2f)" % [NightClock.clock_text(), sky._hour_hand.rotation.z, sky._min_hand.rotation.z]
	# the clock only runs where a scene has set it going (not at the title)
	GameState.n = GameState.fresh_night()
	GameState.n.open = true
	GameState.n.day = 20.0
	NightClock.tick(50.0)
	if float(GameState.n.time) != 0.0:
		return "the clock ran before a scene started it"
	sky.queue_free()
	GameState.n = GameState.fresh_night()
	print("sky check ok: afternoon, dusk, night to dawn with %d strikes in %.1f s" % [strikes.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	queue_free()
	return ""
