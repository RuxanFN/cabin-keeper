extends Node
## `--check` for the keeper's car (drive_car.gd) on a flat test pad far below the world: full throttle reaches a good pace
## with the wheels spinning at road speed; full lock at speed leans the body, the tail slides a little at most and it never
## spins or tips; a hard stop dips the nose. Then the car's parts (PR 147): the hood opens and blocks driving, lights
## follow the weather, the wipers clear snow off the glass, crates go in the bed and come out, the name fits the
## plate, the horn sends an animal off the road, a stall and a flat are each fixed with the timing bar, the radio
## cycles to off, and a frozen door gives on the second try. Called by main.gd after the sky check; run() returns "" or
## why it failed.

const CAR := preload("res://scenes/drive_car.tscn")
const PAD := Vector3(0, -600, 0)

var _car: VehicleBody3D
var _max_roll := 0.0
var _max_dive := 0.0
var _max_slip := 0.0
var _min_up := 1.0


func run(host: Node) -> String:
	host.add_child(self)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(600, 2, 600)
	ground.add_child(shape)
	ground.position = PAD + Vector3.DOWN
	add_child(ground)
	_car = CAR.instantiate()
	add_child(_car)
	_car.global_position = PAD + Vector3.UP * 0.3
	var rider := Node3D.new()   # stands in for the keeper: the car only moves it along
	add_child(rider)
	_car.player = rider
	_car.driving = true
	_car._engine_on = 1.0   # already started: the ignition wait is not what this checks
	Engine.time_scale = 4.0
	var why := _engine_voice()
	if why == "":
		Engine.time_scale = 1.0   # four times the step kept it rocking on the block
		why = await _chassis()
		Engine.time_scale = 4.0
	if why == "":
		why = await _drive()
	if why == "":
		why = await _parts(rider)
	if why == "":
		Engine.time_scale = 1.0   # at four times the step she went a metre into the wall
		why = await _dents(rider)
	Engine.time_scale = 1.0
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	queue_free()
	return why


## Crash damage (car_dents.gd): a jolt and a nudge leave the car whole; a knock marks the zone that touched, a harder one
## by two levels; the bumper hangs, then falls off; it survives a save, an old save's list loads, and mending clears it all.
func _dents(rider: Node3D) -> String:
	var d: CarDents = _car.get_children().filter(func(c): return c is CarDents)[0]
	var had: Dictionary = d.levels().duplicate()
	d.mend_all()
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	for w in [[Vector3(0.1, 0.5, -1.9), "front"], [Vector3(-0.8, 0.5, -1.7), "left"], [Vector3(0.8, 0.5, -1.7), "right"], [Vector3(0, 0.5, 2.45), "rear"],
			[Vector3(-0.8, 0.5, 2.3), "rear_left"], [Vector3(0.8, 0.5, 2.3), "rear_right"], [Vector3(-0.85, 0.5, -0.9), "side_left"], [Vector3(0.85, 0.5, 0.4), "side_right"]]:
		if CarDents.zone_at(w[0]) != w[1]:
			return "dents: touched at %s marked %s, want %s" % [w[0], CarDents.zone_at(w[0]), w[1]]
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(20, 4, 1)
	wall.add_child(shape)
	wall.position = PAD + Vector3(0, 1, -40)
	add_child(wall)
	_car.player = rider
	_car.driving = true
	var model := _car.get_node("Model")
	var bumper: MeshInstance3D = model.find_child("BumperF")
	var grille := func() -> Array:   # the grilles showing
		return model.find_children("Grille*", "MeshInstance3D", true, false).filter(func(g): return g.visible).map(func(g): return String(g.name))
	var rest := bumper.transform
	var soft := false
	Sfx.played.clear()
	for run in [[1.5, 0, Basis.IDENTITY, "front"], [4.8, 0, Basis.IDENTITY, "front"], [8.5, 1, Basis.IDENTITY, "front"], [8.5, 2, Basis.IDENTITY, "front"], [15.0, 3, Basis.IDENTITY, "front"], [15.0, 2, Basis(Vector3.UP, PI / 2), "side_right"]]:
		_car.global_transform = Transform3D(run[2], PAD + Vector3(0, 0.3, -38.2 if run[3] == "side_right" else -35.5))   # broadside from close by: sliding further, her tail swings in first
		_car.linear_velocity = Vector3.ZERO
		_car.angular_velocity = Vector3.ZERO
		await _secs(2.2)   # past the cooldown
		_car.linear_velocity = Vector3(0, 8.0 if run[0] < 2.0 else 0.0, 0)   # a hop first, once
		await _secs(1.5 if run[0] < 2.0 else 0.1)
		_car.linear_velocity = Vector3(0, 0, -run[0])
		d._past.clear()   # set by hand: not a knock
		await _secs(3.0 if run[0] < 2.0 else 1.2)
		if run[0] == 4.8:
			soft = d.fx.get_child_count() > 0
			if not Sfx.played.has("crash_light") or Sfx.played.has("crash_glass"):
				return "dents: a soft knock sounded like %s" % [Sfx.played.keys()]
		elif run[0] < 2.0 and d.fx.get_child_count() > 0:
			return "dents: a nudge threw snow about"
		var broken: Material = _car.parts._panes[0].mat.next_pass
		var want := "windshield_crack_%d.png" % d.level("front") if d.level("front") else ""
		if (broken == null) != (want == "") or (broken and not broken.get_shader_parameter("crack_map").resource_path.ends_with(want)):
			return "dents: the windshield does not match the front's level %d" % d.level("front")
		if d.fx._off.length() > 0.005:
			return "dents: the view was still kicked %s a second after a crash" % d.fx._off
		if d.level(run[3]) != run[1]:
			return "dents: into the wall at %.1f m/s, want %s at %d, got %s" % [run[0], run[3], run[1], d.levels()]
		for l in [1, 2, 3]:
			if run[3] == "front" and bumper.get_blend_shape_value(bumper.find_blend_shape_by_name("front_%d" % l)) != float(l == run[1]):
				return "dents: at level %d the bumper does not wear that level's shape" % run[1]
		if run[3] == "front" and grille.call() != ["Grille" if run[1] == 0 else "Grille_front_%d" % run[1]]:
			return "dents: at level %d these grilles show: %s" % [run[1], grille.call()]
		if run[1] == 2 and run[3] == "front" and bumper.transform.is_equal_approx(rest):
			return "dents: the bumper does not hang at level 2"
	for heard in ["crash_medium", "crash_hard", "crash_glass"]:
		if not Sfx.played.has(heard):
			return "dents: %s never sounded" % heard
	if not soft:
		return "dents: a soft knock passed unnoticed"
	if d.levels().size() != 2:
		return "dents: two spots were hit, marked %s" % d.levels()
	if bumper.visible or d._fallen.size() != 1 or _car.parts.hood.rotation.x < 0.1:
		return "dents: a wrecked nose kept its bumper (%s), dropped %d, hood at %.2f rad" % [bumper.visible, d._fallen.size(), _car.parts.hood.rotation.x]
	GameState.save_game()
	GameState.g["dents"] = {}
	if not GameState.load_game() or d.level("front") != 3 or d.level("side_right") != 2:
		return "dents: the damage did not survive a save, got %s" % [d.levels()]
	if d.cost() != 5 * CarDents.COST:
		return "dents: five levels cost %d" % d.cost()
	GameState.g["dents"] = ["front", "left"]   # a save from before levels
	if d.level("front") != 1 or d.level("left") != 1 or d.cost() != 2 * CarDents.COST:
		return "dents: an old save's list loaded as %s" % d.levels()
	for z in CarDents.ZONES:   # each zone at each level: its shape and its own broken parts, nobody else's
		for l in [1, 2, 3]:
			GameState.g["dents"] = {z: l}
			d._show()
			var bent := d._keys.filter(func(k): return k[0].get_blend_shape_value(k[1]) != 0.0)
			if bent.is_empty() or bent.any(func(k): return k[2] != z or k[3] != l):
				return "dents: %s at %d bent %s" % [z, l, bent.map(func(k): return [k[0].name, k[2], k[3]])]
			var out := d._broken.filter(func(b): return b[0].visible).map(func(b): return [b[1], b[2]])
			if out.any(func(b): return b != [z, l]) or (l == 3 and out.is_empty()):
				return "dents: %s at %d shows the broken parts of %s" % [z, l, out]
	d.mend_all()
	if _car.parts._panes[0].mat.next_pass:
		return "dents: mending left the windshield broken"
	if d.cost() != 0 or not bumper.visible or not bumper.transform.is_equal_approx(rest) or bumper.get_blend_shape_value(bumper.find_blend_shape_by_name("front_3")) != 0.0 or grille.call() != ["Grille"] or _car.parts.hood.rotation.x != 0.0:
		return "dents: mending left %s" % [d.levels()]
	GameState.g["dents"] = had
	d._show()
	wall.queue_free()
	return ""


## Holds E on a breakdown: let go early, it's still broken and nothing is stuck; held through, it's fixed.
func _hold_fix(trip: CarTrip, use: Callable, broken: Callable) -> String:
	for share in [0.5, 1.15]:
		Input.action_press("interact")
		use.call()
		if trip.fixing == "":
			Input.action_release("interact")
			return "holding E did not start the fix"
		var t := 0.0
		while t < CarTrip.FIX_T * share:
			await get_tree().process_frame
			t += get_process_delta_time()
		Input.action_release("interact")
		for _k in 3:
			await get_tree().process_frame
		if trip.fixing != "" or GameState.ui_open or broken.call() != (share < 1.0):
			return "held for %d%% of it: broken %s, fixing '%s'" % [int(share * 100), broken.call(), trip.fixing]
	return ""


## All three jobs under the hood and the start, with the same calls the mouse makes; it walks off once half way.
func _under_hood(trip: CarTrip, parts: CarParts) -> String:
	var fix := trip.fix
	fix.todo = ["lead", "clamp", "ice", "start"]
	fix.left = 5
	for i in 5:
		fix._n["Ice%d" % i].visible = true
	fix._n.LeadOn.visible = false
	fix._n.LeadBoot.visible = true
	var asked := []
	var t := 0.0
	var t_job := 0.0
	var walked := false
	parts.toggle_hood()
	if not fix.on or trip.hood_label() != "":
		return "E on the hood did not start the work"
	while trip.stalled and t < 60.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		t_job += dt
		if not fix.job in asked:
			asked.append(fix.job)
			t_job = 0.0
		if fix.job == "clamp" and fix.tight > 0.4 and not walked:
			walked = true
			fix.stop()
			await _secs(0.8)
			if fix.view.k > 0.0 or not trip.stalled or fix.todo[0] != "clamp" or fix.tight < 0.4 or trip.hood_label() != "E: repair":
				return "walking off lost the work (view %.2f, left %s, clamp %.2f)" % [fix.view.k, fix.todo, fix.tight]
			parts.toggle_hood()
		if fix._n.Wrench.visible and fix.view.seen > 0.9:   # it once hung in the air a move behind your hand
			if not fix._fist.visible:
				return "the wrench is there and your hand is not"
			var off: float = (fix._fist.get_global_transform_interpolated() * (fix._fist.get_meta("cup") as Vector3)).distance_to(fix._n.Wrench.get_global_transform_interpolated() * CarFix.GRIP)
			if off > 0.01:
				return "the wrench floats %.3f m from your hand" % off
			if fix._lid > 0.0 and fix._lid < 1.0:
				return "the lid moves with the wrench still in there"
		match fix.job:
			"lead":
				fix.move(-fix.aim.normalized() * Vector2(1, -1) * 400.0 * dt)
			"clamp":
				fix.move(Vector2(-700.0 * dt if int(t * 2.0) % 2 == 0 else 700.0 * dt, 0))
			"ice":
				for i in 5:
					var q: Node3D = fix._n["Ice%d" % i]
					if q.visible:
						fix.aim = fix._flat(Vector3(q.position.x, -q.position.z, q.position.y) - CarFix.CARB)
						fix.press()
						break
			"start":
				if fix.since < 0.3:
					fix.press()
		if t_job > 15.0:
			return "the job '%s' was never done" % fix.job
	if trip.stalled or asked != ["lead", "clamp", "ice", "start", "shut"]:
		return "the work ended with %s done, stalled %s" % [asked, trip.stalled]
	var steps := 0   # the hood comes down in your hand: it once dropped shut behind your back
	t = 0.0
	while fix.on and t < 8.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if parts.hood.rotation.x > 0.1 and parts.hood.rotation.x < CarParts.HOOD_OPEN - 0.05 and fix._palm.visible:
			steps += 1
	if fix.on or parts.hood_open or absf(parts.hood.rotation.x - parts.hood_rest) > 0.01 or steps < 4:
		return "the hood was not shut by hand (%d frames of it, %.2f rad, still at it %s)" % [steps, parts.hood.rotation.x, fix.on]
	for n in ["Wrench", "LeadBoot", "Ice0"]:
		if fix._n[n].visible:
			return "%s was left in the engine" % n
	trip.start_stall()   # and a stall as it comes: two jobs, then the start
	if fix.todo.size() != 3 or fix.todo[2] != "start":
		return "a stall asks for %s" % [fix.todo]
	trip._stall_over()
	fix.put_back()
	return ""


## The engines (engine_synth.gd): every rev loop loads, the blend between them keeps its power at any revs, and the car plays
## the wagon's loops, not the boat's.
func _engine_voice() -> String:
	for r in EngineSynth.BOAT:
		var st := load(EngineSynth.SND + "boat_%s.wav" % r) as AudioStreamWAV
		if st == null or st.get_length() < 1.0:
			return "engine: loop boat_%s missing" % r
	for r in EngineSynth.WAGON:
		var st := load(EngineSynth.SND + "wagon_%s.wav" % r) as AudioStreamWAV
		if st == null or st.get_length() < 0.8:
			return "engine: loop wagon_%s missing" % r
	for revs in [EngineSynth.BOAT_AT, EngineSynth.WAGON_AT]:
		for real in [700.0, 1000.0, 2500.0, 4800.0, 5200.0, 6000.0]:
			var p := 0.0
			for w in EngineSynth.weights(real, revs):
				p += w * w
			if absf(p - 1.0) > 0.01:
				return "engine: blend at %d rpm has power %.2f" % [int(real), p]
	var e: EngineSynth = _car._engine
	if not e.wagon or e._on.size() != EngineSynth.WAGON.size():
		return "engine: the car does not have the wagon's loops"
	var was := e.inside
	e.inside = true
	var ear: float = _car.cockpit.eye.length()
	var hiss := minf(linear_to_db(EngineSynth.CAB_NOISE / ear) - 4.0, 3.0)   # the tyres flat out, as drive_car.gd _roll_sound has them
	var idle := minf(linear_to_db(e._on[0].unit_size / ear) + EngineSynth.WAGON_DB[0][0], 3.0)
	e.inside = was
	if idle < hiss:
		return "engine: from the seat the tyres (%.1f dB) drown it (%.1f dB)" % [hiss, idle]
	return ""


## By the physics' clock and by the frames' both: on a busy PC they drift apart, and the lamps, the horn and the lids go by the second.
func _secs(s: float, track := false) -> void:
	var t := 0.0
	var drawn := get_tree().create_timer(s)
	while t < s or drawn.time_left > 0.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if track:
			var b := _car.global_basis
			_max_roll = maxf(_max_roll, absf(rad_to_deg(asin(b.x.y))))
			_max_dive = maxf(_max_dive, rad_to_deg(asin(b.z.y)))   # the nose (-Z) going down lifts +Z
			_min_up = minf(_min_up, b.y.dot(Vector3.UP))
			var v := _car.linear_velocity
			if v.length() > 3.0:
				_max_slip = maxf(_max_slip, rad_to_deg(absf(atan2(b.x.dot(v), -b.z.dot(v)))))


## The suspension under the car (car_chassis.gd): standing on the flat it sits as modelled; with a block under one front
## wheel that axle tilts, the spring there bends and its coil is shorter than the far one's, and every part still reaches
## what it is bolted to.
func _chassis() -> String:
	await _secs(2.0)
	var ch: CarChassis = _car.chassis
	if absf(ch.axles[0].position.y - _car.HUB_REST) > 0.03 or absf(ch.axles[1].position.y - _car.HUB_REST) > 0.03:
		return "chassis: standing, the axles sit %.3f and %.3f up, modelled at %.2f" % [ch.axles[0].position.y, ch.axles[1].position.y, _car.HUB_REST]
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.5, 0.12, 0.9)
	block.add_child(shape)
	block.position = _car.to_global(Vector3(-0.8, 0, -1.2)) * Vector3(1, 0, 1) + PAD * Vector3.UP + Vector3.UP * 0.06
	add_child(block)
	_car.global_position.y += 0.2
	await _secs(5.0)   # until it has stopped rocking
	var coil := func(c: String) -> float: return _car.get_node("Model").find_child("Shock%sCoil" % c).basis.y.length()
	var why := ""
	if ch.axles[0].rotation.z > -0.02 or absf(ch.axles[1].rotation.z) > absf(ch.axles[0].rotation.z) + 0.01:   # the body leans halfway: the axles share the twist
		why = "chassis: a block under the front left wheel tilts the axles %.3f and %.3f rad" % [ch.axles[0].rotation.z, ch.axles[1].rotation.z]
	elif coil.call("FL") > coil.call("FR") - 0.05 or ch.springs[0].get_blend_shape_value(0) < ch.springs[1].get_blend_shape_value(0) + 0.1:
		why = "chassis: over the block the front coils are %.2f and %.2f long, the leaves bent %.2f and %.2f" % [coil.call("FL"), coil.call("FR"), ch.springs[0].get_blend_shape_value(0), ch.springs[1].get_blend_shape_value(0)]
	for l in ch.links:
		var gap: float = (ch._local(l[0]) * Vector3(0, l[4], 0) if l[5] else ch._at(l[1])).distance_to(ch._at(l[1]))
		if gap > 0.002:
			why = "chassis: %s ends %.3f m from %s" % [l[0].name, gap, l[1].name]
	for i in 4:
		var hub: Vector3 = _car._pivots[i].position
		if absf(ch.axles[i / 2].basis.y.dot(hub - ch.axles[i / 2].position)) > 0.01:
			why = "chassis: wheel %d came off its axle" % i
		if _car._pivots[i].basis.determinant() < 0.0:
			why = "chassis: wheel %d is drawn mirrored" % i
	block.queue_free()
	await _secs(1.0)
	return why


func _drive() -> String:
	await _secs(1.0)   # settle on the springs
	var fuel0 := float(GameState.g.get("carFuel", 1.0))
	GameState.g["carFuel"] = 0.5
	Input.action_press("forward")
	await _secs(7.0)
	var v: float = _car.forward_speed()
	var used: float = 0.5 - _car.fuel()
	GameState.g["carFuel"] = fuel0
	if used <= 0.0 or used > 0.02:   # about 60 m in 7 s: a sliver of the tank, never none
		return "driving 7 s used %.4f of the tank" % used
	if v < 10.0:
		return "the car only reached %.1f m/s on the flat in 7 s" % v
	var w: VehicleWheel3D = _car.get_node("BL")
	var spin := absf(w.get_rpm()) * TAU / 60.0 * w.wheel_radius
	if absf(spin - v) > v * 0.2:
		return "the rear wheel turns at %.1f m/s of road speed, the car goes %.1f" % [spin, v]
	var ck: CarCockpit = _car.cockpit
	var pl := get_tree().get_first_node_in_group("player")   # the bare rider has no mittens: sit the real keeper's at the wheel
	if pl:
		ck.build_arms(pl)
		ck.set_shown(true)
	Input.action_press("left")
	await _secs(3.5, true)
	var turned := ck.wheel.basis.get_rotation_quaternion().angle_to(ck._wheel_rest.get_rotation_quaternion())
	if turned < 0.3 or ck._speed_k < 0.3:
		return "from the driver's seat, full lock turned the wheel %.2f rad and the speedometer read %.2f" % [turned, ck._speed_k]
	var why := _driver_ok(ck)
	if why != "":
		return why
	Input.action_release("left")
	if _car._puffs == null or not _car._puffs.emitting:
		return "the tailpipe gave no exhaust puffs with the engine running"
	if (ck._mirror_vp == null and DisplayServer.get_name() != "headless") or (ck._mirror_vp and ck.cam.current and ck._mirror_vp.render_target_update_mode != SubViewport.UPDATE_ONCE):
		return "the rear-view mirror is missing or not rendering from the driver's seat"
	if _max_roll < 2.0:
		return "the body leaned only %.1f degrees on full lock at speed" % _max_roll
	if _max_slip < 0.2 or _max_slip > 35.0:   # the stability assist (drive_car._catch_slide) keeps it planted: a degree or so, never a spin
		return "the tail slip on full lock was %.1f degrees (wanted a little, never a spin)" % _max_slip
	await _secs(3.0)
	get_tree().paused = true   # the pause menu at speed: the camera stays at the driver's head
	for i in 10:
		await get_tree().process_frame
	var behind := ck.cam.global_position.distance_to(ck.head(_car.get_global_transform_interpolated(), Vector2.ZERO).origin)
	get_tree().paused = false
	if _car.view_fp and behind > 0.1:
		return "paused at %.1f m/s, the camera was %.2f m from the driver's head" % [_car.forward_speed(), behind]
	Input.action_release("forward")
	_max_dive = 0.0
	Input.action_press("back")
	await _secs(2.5, true)
	Input.action_release("back")
	if _max_dive < 1.0:
		return "the nose dipped only %.1f degrees under hard braking" % _max_dive
	if _min_up < 0.85:
		return "the car tipped (up %.2f)" % _min_up
	var xf := _car.global_transform
	var off := ck.head(xf, Vector2.ZERO).origin.distance_to(xf * ck.eye)
	if off > CarCockpit.HEAD_MAX + 0.001:
		return "the driver's head sat %.3f m off the seat after the stop" % off
	ck.dome_on = true   # L: the cabin light
	await _secs(0.6)
	var lit := ck.dome
	ck.dome_on = false
	if lit < 0.9:
		return "the cabin light only came up to %.2f when switched on" % lit
	var dials: Array = ck._mats.get("GaugeFace", [])
	if dials.is_empty() or dials[0].albedo_texture == null or dials[0].emission_texture == null:
		return "the dials have no printed face"
	var trim := _trim_ok(ck)
	if trim != "":
		return trim
	print("car check ok: %.1f m/s, lean %.1f, tail slip %.1f, brake dive %.1f degrees, wheel %.2f rad at lock" % [v, _max_roll, _max_slip, _max_dive, turned])
	return ""


## The cabin's trim: no bare body paint on the floor (a cut into the body in build_car.py mixes up its materials), the
## leather and wool textured, and the cabin lit by day on its own layer.
func _trim_ok(ck: CarCockpit) -> String:
	var body: MeshInstance3D = ck.model.find_child("Body")
	var to_car := _car.global_transform.affine_inverse() * body.global_transform
	for s in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(s).resource_name != "CarPaintBlue":
			continue
		var arr := body.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var c := to_car * ((vs[ix[i]] + vs[ix[i + 1]] + vs[ix[i + 2]]) / 3.0)
			if absf(c.x) < 0.6 and absf(c.y - 0.63) < 0.01 and c.z > -0.5 and c.z < 0.7:
				return "bare body paint on the cabin floor at %s" % c
	var cabin: MeshInstance3D = ck.model.find_child("Cabin")
	var want := ["CarSeat", "CarSeatWool", "CarWalnut", "CarFloor"]
	for s in cabin.mesh.get_surface_count():
		var m := cabin.mesh.surface_get_material(s) as StandardMaterial3D
		if m and m.resource_name in want and m.albedo_texture and m.normal_texture:
			want.erase(m.resource_name)
	if not want.is_empty():
		return "cabin materials missing or untextured: %s" % [want]
	if not cabin.layers & CarCockpit.CABIN_LAYER or ck._day.light_energy < CarCockpit.DAY_FILL.x - 0.001:
		return "no daylight fill in the cabin"
	if body.layers & 1 or not body.layers & CarShine.LAYER or cabin.layers & CarShine.LAYER or not ck.car.has_node("CarShine"):
		return "the car's paint has nothing to mirror, or its cabin mirrors the sky (car_shine.gd)"
	return ""


## The seated keeper at full lock: both mittens closed round the rim, each parka upper arm meeting its sleeve at the
## elbow, the soles on the floor and the knees under the wheel.
func _driver_ok(ck: CarCockpit) -> String:
	if ck.driver == null or not ck.driver.visible or ck.arms.size() != 2:
		return "no keeper sat at the wheel"
	if ck.cam.current and ck.driver.head.scale.x > 0.1:
		return "the driver's own head shows in the first-person view"
	for i in 2:
		var a := ck.arms[i]
		var g := a.position + a.basis * CarCockpit.FIST
		if absf(Vector2(g.x, g.z).length() - CarCockpit.RIM_R) > 0.004 or absf(g.y) > 0.004:
			return "mitten %d is off the rim (%.3f m from its centre line)" % [i, absf(Vector2(g.x, g.z).length() - CarCockpit.RIM_R) + absf(g.y)]
		if a.visible != ck._own():
			return "arm %d: the first-person sleeve is %s with the driver's own eyes %s" % [i, "shown" if a.visible else "hidden", "looking" if ck._own() else "not looking"]
		if ck._own():
			var sleeve := a.global_transform * Vector3(0, 0, CarCockpit.FORE)
			var gap := sleeve.distance_to(ck.driver.elbows[i].global_position)
			if gap > 0.02:
				return "arm %d: the upper arm misses the sleeve by %.3f m at the elbow" % [i, gap]
		else:
			var off: float = (ck.driver.elbows[i] as Node3D).to_global(ck.driver.person.hand_offs[i]).distance_to(a.global_transform * CarCockpit.FIST)
			if off > 0.03:
				return "arm %d: seen from outside, the keeper's own hand is %.3f m off the wheel" % [i, off]
		var sole := _car.to_local(ck.driver.knees[i].global_transform * Vector3(0, -CarCockpit.SHIN, 0))
		var knee := _car.to_local(ck.driver.knees[i].global_position)
		if sole.y < 0.63 or sole.y > 0.71 or knee.y > 0.97:
			return "leg %d: sole at %.2f m, knee at %.2f m (floor .63, the rim's bottom 1.06)" % [i, sole.y, knee.y]
	return ""


func _parts(rider: Node3D) -> String:
	var g := GameState.g
	var n := GameState.n
	var was := {"carCargo": g.get("carCargo", 0), "carName": g.get("carName", ""), "crate": n.get("crate", false), "event": n.get("event", "")}
	var why := await _parts_run(rider)
	for k in ["carCargo", "carName"]:
		g[k] = was[k]
	n.crate = was.crate
	n.event = was.event
	n.erase("carDoor")
	Sfx.radio_off = false
	return why


func _parts_run(rider: Node3D) -> String:
	var parts: CarParts = _car.parts
	var trip: CarTrip = _car.trip
	await _secs(2.0)   # come to a stop
	# lights: fog turns them on whatever the hour
	GameState.n.event = "fog"
	if not CarParts.want_lights():
		return "fog did not ask for the headlights"
	await _secs(1.2)
	if not _car.lights_on:
		return "the headlights stayed off in fog while driving"
	GameState.n.event = ""
	# wipers: snow on the glass, the blades sweep and the fans come clear
	parts.dust(0.8)
	var s0 := parts.strokes
	var clods0 := parts.clods_thrown
	var pane: CarParts.Pane = parts._panes[0]
	var scraped := false
	var banked := 0.0
	var wl: Node3D = _car.get_node("Model").find_child("WiperL")
	var rest := wl.basis
	var moved := false
	for i in 20:
		await _secs(0.1)
		moved = moved or not wl.basis.is_equal_approx(rest)
		scraped = scraped or parts._scrape.playing
		if pane.at > 0.1:   # snow ahead of the blade stands deeper than what fell
			for d in pane.depth:
				banked = maxf(banked, d)
	if parts.strokes <= s0 or not moved:
		return "the wipers did not run with snow on the glass (%d strokes)" % (parts.strokes - s0)
	if parts.fresh > 0.05 or parts.glass_snow < 0.5:   # the rubber scrapes the fans clean
		return "after a stroke the wiped fan holds %.2f snow and the rest of the glass %.2f" % [parts.fresh, parts.glass_snow]
	if not scraped:
		return "the wipers made no sound"
	if banked < 1.4 or parts.clods_thrown <= clods0:
		return "the blades pushed no bank of snow (deepest %.2f) or threw none (%d clods)" % [banked, parts.clods_thrown - clods0]
	for m in [Vector2(0.35, 0.3), Vector2(0.62, 0.35), Vector2(0.7, 0.3), Vector2(1.0, 0.3)]:   # the driver's view, the middle between the hubs, the passenger's
		if pane.depth[pane.idx(m)] > 0.3:
			return "snow left on the windshield at %s (%.2f)" % [m, pane.depth[pane.idx(m)]]
	var mat := (_car.get_node("Model").find_child("Windshield") as MeshInstance3D).material_override as ShaderMaterial
	if mat == null or mat.get_shader_parameter("snow_map") == null:
		return "the windshield's glass shader has no snow map"
	# once the fans are clear the wipers stop, and wait for the snow to build up again
	for i in 30:
		if not parts.wiping:
			break
		await _secs(0.1)
	if parts.wiping:
		return "the wipers kept running on clear glass (fan snow %.2f)" % parts.fresh
	# falling snow alone builds up until they come on by themselves: 40 s of an ordinary night, run through at once
	parts.dust(0.0)
	var amt := Snowfall.amt
	Snowfall.amt = 0.4
	var s2 := parts.strokes
	var deepest := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 1200:
		parts._wipe(1.0 / 30.0)
		deepest = maxf(deepest, parts.fresh)
	print("wipers: 40 s of snow, %d strokes, %.2f deep at most, %.2f ms a frame" % [parts.strokes - s2, deepest, (Time.get_ticks_usec() - t0) / 1200000.0])
	Snowfall.amt = amt
	if parts.strokes == s2 or deepest < CarParts.WIPE_AT:
		return "snow never built up enough for the wipers (%.2f deep, %d strokes)" % [deepest, parts.strokes - s2]
	for i in 30:
		if not parts.wiping:
			break
		await _secs(0.1)
	# Q: the wipers on by hand, on clear glass, and off again
	var s1 := parts.strokes
	parts.toggle_wipers()
	await _secs(2.0)
	if parts.strokes <= s1:
		return "Q did not start the wipers"
	parts.toggle_wipers()
	await _secs(CarParts.STROKE + 0.3)
	if parts.wiping:
		return "the wipers ran on after Q turned them off"
	# K: the list of the car's keys, at the top in either view
	var keys: HudCarKeys = get_tree().get_first_node_in_group("hud")._car_keys
	var had_keys: bool = GameState.settings.car_keys
	keys._t = 0.0   # the checks before this took longer than the line stays
	await _secs(0.1)
	var closed := keys.get_child_count()
	for i in 2:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_K
		k.pressed = true
		_car.trip._unhandled_input(k)
		await _secs(0.1)
		if not keys.visible or keys.modulate.a < 1.0 or GameState.settings.car_keys != (had_keys if i else not had_keys) or i == 0 and keys.get_child_count() == closed:
			return "K in the car did not open and shut the list of keys (press %d, shown %s, %d parts)" % [i + 1, keys.visible, keys.get_child_count()]
	if not had_keys:
		keys._t = HudCarKeys.STAY + HudCarKeys.FADE
		await _secs(0.1)
		if keys.visible:
			return "the line about the car's keys did not fade after %d s" % HudCarKeys.STAY
	# first person driving shows no HUD
	if _car.view_fp:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and not hud.drive_fp:
			return "the HUD still shows while driving in first person"
	# the chase view swaps the keeper's HUD for the car's: fuel and speed
	var was_fp: bool = _car.view_fp
	var was_sun := NightSky.sun_now   # it throws a shadow by day, and from outside none under the low moon
	var was_in: bool = _car._shade_in
	var gate := _car.get_node("Model").find_child("GateMesh") as MeshInstance3D
	var threw := []
	for y in [0.6, -0.5]:
		NightSky.sun_now.y = y
		_car._shade_cabin(false)
		threw.append(_car._bulk.visible and gate.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	NightSky.sun_now = was_sun
	_car._shade_cabin(was_in)
	if threw != [true, false]:
		return "the car should throw a shadow by day and none by night (day, night: %s)" % [threw]
	_car._set_view(false)
	await _secs(0.8)
	var hud2 := get_tree().get_first_node_in_group("hud")
	if hud2:
		var dials: HudDials = hud2._car_dials
		var fuel_word: String = dials.fuel_word.text
		if not hud2.drive_chase or dials.modulate.a < 0.9 or hud2._foot[0].modulate.a > 0.1 or fuel_word == "" or not dials.speed_word.text.ends_with("mph"):
			return "the chase view did not show the car HUD (fuel '%s', alpha %.2f)" % [fuel_word, dials.modulate.a]
		var args := OS.get_cmdline_user_args()
		if "--car-hud-shot" in args:   # dev: `--road --check --car-hud-shot <png>` (not headless) saves the chase view with its HUD
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args[args.find("--car-hud-shot") + 1])
	# turned round and round outside, V puts you in the seat looking ahead, and the mouse turns your head back from its limit at once
	_car._look = Vector2(12.0, 0.5)
	_car._set_view(true)
	if _car._look != Vector2.ZERO:
		return "the seat kept the chase view's turn (%s)" % _car._look
	_car._turn_look(Vector2(-4000, 0))
	var side: Basis = _car.cockpit.head(_car.global_transform, _car._look).basis
	_car._turn_look(Vector2(100, 0))
	if side.is_equal_approx(_car.cockpit.head(_car.global_transform, _car._look).basis):
		return "the head stuck at its limit in the seat"
	_car._look = Vector2.ZERO
	_car._set_view(was_fp)
	# the hood: out of the car it opens, and an open hood keeps you from driving off
	_car.driving = false
	await _secs(0.5)
	parts.toggle_hood()
	await _secs(1.6)
	var hood: Node3D = _car.get_node("Model").find_child("Hood")
	if not parts.hood_open or absf(hood.rotation.x - CarParts.HOOD_OPEN) > 0.05:
		return "the hood did not open (%.2f rad)" % hood.rotation.x
	rider.global_position = _car.global_position + _car.global_basis.x * -1.5
	if _car.seat.prompt_for(rider) != "":
		return "the car offered '%s' with the hood up" % _car.seat.prompt_for(rider)
	if _offer(rider, Vector3(0, 1.6, -3.0), Vector3(0, 1.7, -0.9)) != "E: close hood":
		return "looking at the raised hood offers '%s'" % _offer(rider, Vector3(0, 1.6, -3.0), Vector3(0, 1.7, -0.9))
	# a stall: no pull; the jobs under the hood, done by mouse and click, get her going and shut it, and walking off loses nothing
	trip.start_stall()
	if _car.drive_k != 0.0:
		return "a stalled engine still pulls (%.2f)" % _car.drive_k
	if trip.hood_label() != "E: repair":
		return "the hood offered '%s' for the stall" % trip.hood_label()
	var why_f := await _under_hood(trip, parts)
	if why_f != "":
		return "the stall: " + why_f
	await _secs(1.0)
	if parts.hood_open:
		return "the hood did not shut after the fix"
	for s in ["stall_crank", "ice_burst", "static", "hood_work", "stall_start"]:   # a missing recording plays nothing, and says nothing
		if not Sfx.index.has(s) or s != "stall_crank" and not Sfx.played.has(s):
			return "the stall's sound '%s' is missing or never played" % s
	# a flat: smaller wheel, less pull, the same at the wheel
	trip.start_flat(2)
	var at_flat := _offer(rider, Vector3(-2.2, 1.6, 1.7), Vector3(-0.9, 0.4, 1.7))
	if at_flat != "Hold E: change tyre":
		return "looking at the flat tyre offers '%s'" % at_flat
	var w: VehicleWheel3D = _car.get_node("BL")
	if absf(w.wheel_radius - CarTrip.FLAT_RADIUS) > 0.001 or _car.drive_k > 0.7:
		return "a flat left the wheel at %.2f m and the pull at %.2f" % [w.wheel_radius, _car.drive_k]
	why_f = await _hold_fix(trip, func(): trip.start_fix("flat"), func(): return trip.flat >= 0)
	if why_f != "":
		return "the flat: " + why_f
	if absf(w.wheel_radius - 0.38) > 0.01 or _car.drive_k != 1.0:
		return "the spare did not go on (wheel %.2f m, pull %.2f)" % [w.wheel_radius, _car.drive_k]
	var why_l := _looks(rider)
	if why_l != "":
		return why_l
	# the bed: a crate in your arms goes in, then comes back out
	GameState.n.crate = true
	GameState.g.carCargo = 0
	if not parts.crate_use() or parts.cargo() != 1 or GameState.n.crate or parts._crates.size() != 1:
		return "loading a crate in the bed left %d in there (in arms: %s)" % [parts.cargo(), GameState.n.crate]
	if not parts.crate_use() or parts.cargo() != 0 or not GameState.n.crate:
		return "a crate did not come back out of the bed"
	GameState.n.crate = false
	# the name fits the plates
	parts.name_car("Marmalade")
	for l in parts._plates:
		var wpx := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
		if l.text != "MARMALADE" or wpx > CarParts.PLATE_W + 0.001:
			return "the plate reads '%s', %.2f m wide" % [l.text, wpx]
	if parts._plates.size() != 2:
		return "%d number plates carry the name" % parts._plates.size()
	# the horn: one animal waiting at the verge stays and watches, one in the road trots off
	var wild := RoadWildlife.new()
	add_child(wild)
	wild.add_to_group("road_wildlife")
	for st in ["wait", "walk"]:
		var a := Node3D.new()
		wild.add_child(a)
		a.global_position = _car.global_position + Vector3(0, 0, -15)
		wild.events.append({"s": 0.0, "kind": "deer", "side": 1.0, "state": st, "node": a, "lat": 0.0, "ph": 0.0, "frozen": true})
	trip.honk()
	if wild.events[0].state != "watch" or wild.events[1].state != "away":
		return "after the horn the animals were '%s' and '%s'" % [wild.events[0].state, wild.events[1].state]
	wild.queue_free()
	# tapped it toots and stops; held it sounds on past the end of its recording, until H comes up
	await _secs(1.0)
	if trip.horn.playing:
		return "the horn stuck on after a toot"
	_car.driving = true
	_press_h(true)
	var until := Time.get_ticks_msec() + 3600   # real time: the horn's loop doesn't follow Engine.time_scale
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if not trip.horn.playing:
		return "the horn stopped while H was held"
	_press_h(false)
	await _secs(0.3)
	_car.driving = false
	if trip.horn.playing:
		return "the horn sounds on after H was let go"
	# the radio: every station plays its music from where it is on the air (car_radio.gd), then off; Shift+R goes back
	var n_st := CarRadio.STATIONS.size()
	for i in n_st + 1:
		var was: Array = trip.radio.on_air(CarRadio.STATIONS[i], Time.get_unix_time_from_system()) if i < n_st else []   # a song may end while it tunes in
		trip.next_station()
		if i < n_st and (not Sfx.radio_off or trip.radio_i != i + 1 or not trip.radio.playing):
			return "the radio's station %d (%s) did not play" % [i + 1, CarRadio.STATIONS[i].name]
		if i < n_st and trip.radio.join.track not in [was[0], trip.radio.on_air(CarRadio.STATIONS[i], Time.get_unix_time_from_system())[0]]:
			return "the radio's station %d did not tune in to the song on the air" % (i + 1)
	if trip.radio_i != 0 or trip.radio.playing or not Sfx.radio_off:
		return "the radio did not click off after the last station"
	trip.next_station(-1)
	if trip.radio_i != n_st:
		return "Shift+R did not go back to the last station"
	_car.driving = true   # the wheel turns the dial, and leaves what you hold alone
	var held = GameState.n.get("sel")
	for b in [[MOUSE_BUTTON_WHEEL_DOWN, 0], [MOUSE_BUTTON_WHEEL_UP, n_st]]:
		var turn := InputEventMouseButton.new()
		turn.button_index = b[0]
		turn.pressed = true
		get_viewport().push_input(turn)
		if trip.radio_i != b[1] or GameState.n.get("sel") != held:
			_car.driving = false
			return "the wheel left the radio on %d, not %d, and %s in hand" % [trip.radio_i, b[1], GameState.n.get("sel")]
	_car.driving = false
	var song := load(CarRadio.TAPE.tracks[0]) as AudioStreamMP3   # SongJoin: cut a minute in, a minute less is left
	var left := SongJoin.cut(song.data, 60.0).get_length()
	if absf(song.get_length() - 60.0 - left) > 0.2:
		return "a song of %.1f s cut at 60 s has %.1f s left" % [song.get_length(), left]
	for i in CarRadio.STATIONS.size() + 2:
		if not ResourceLoader.exists(PixelUi.ART % CarRadio.logo(i)):
			return "stop %d on the dial has no logo" % i
	var st: Dictionary = CarRadio.STATIONS[1]   # the clock: a minute later the same station is a minute further on
	var a0: Array = trip.radio.on_air(st, 1000000.0)
	var a1: Array = trip.radio.on_air(st, 1000060.0)
	if a0[0] == a1[0] and absf(a1[1] - a0[1] - 60.0) > 0.01:
		return "the station did not keep time (%s then %s)" % [a0, a1]
	trip.on_get_out()
	if trip.radio.playing or Sfx.radio_off:
		return "getting out did not hand the music back to the night"
	# a frozen door: the first try only rocks it
	GameState.n.carDoor = "stuck"
	if not trip.door_stuck() or trip.door_stuck():
		return "the frozen door did not hold once and give on the second try"
	# the indicators blink and cancel; F switches the headlights by hand
	var lamps: CarLamps = _car.lamps
	var lit0: bool = _car.lights_on
	lamps.toggle_headlights()
	if _car.lights_on == lit0 or not lamps.manual:
		return "F did not switch the headlights"
	lamps.indicate(-1)
	var give_up := Time.get_ticks_msec() + 8000   # the radio's songs load just now: on a busy PC that takes most of a second
	while lamps.flashes < 3 and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	if lamps.flashes < 3:
		return "the left indicator did not blink (%d flashes)" % lamps.flashes
	lamps.indicate(-1)
	if lamps.signal_dir != 0:
		return "pressing Z again did not cancel the indicator"
	# the trunk takes the axe and gives it back; the brush sweeps the car's snow
	var tk: CarTrunk = _car.trunk
	tk.toggle()
	await _secs(1.0)
	if _offer(rider, Vector3(0, 1.0, 4.6), Vector3(0, 0.47, 2.52)) != "E: name":
		return "looking at the plate offers '%s'" % _offer(rider, Vector3(0, 1.0, 4.6), Vector3(0, 0.47, 2.52))
	var at_gate := _offer(rider, Vector3(0, 1.6, 4.0), _car.to_local(tk.gate.to_global(Vector3(0.55, 0.45, 0.0))))
	if at_gate != "E: close":
		return "looking at the open tailgate offers '%s'" % at_gate
	var br_n: Node3D = _car.get_node("Model").find_child("SnowBrush")
	var at_brush := _offer(rider, Vector3(0, 1.6, 4.0), _car.to_local(br_n.global_position))
	if at_brush != "E: take brush":
		return "looking at the snow brush offers '%s'" % at_brush
	GameState.g["carTrunk"] = []
	GameState.g["hasAxe"] = true
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	if _offer(rider, Vector3(0, 1.6, 3.6), Vector3(0, 0.75, 1.9)) != "E: load axe":
		return "looking into the trunk with the axe offers '%s'" % _offer(rider, Vector3(0, 1.6, 3.6), Vector3(0, 0.75, 1.9))
	tk.bay_use()
	if not CarTrunk.away("axe") or GameState.g.hasAxe:
		return "the axe did not go into the trunk"
	tk.bay_use()
	if CarTrunk.away("axe") or not GameState.g.hasAxe:
		return "the axe did not come back out of the trunk"
	tk.toggle()
	var slam := false   # watched, not looked at once: the sound runs in real time, and on a busy PC it was over, or still to come
	var by := Time.get_ticks_msec() + 5000
	while not slam and Time.get_ticks_msec() < by:
		await get_tree().process_frame
		slam = tk._snd.playing and tk._snd.stream.resource_path.ends_with("trunk_close.wav")
	if not slam:
		return "the trunk shut without its slam"
	await _secs(1.0)
	var br: CarBrush = _car.brush
	var left0 := br.left()
	for x in range(-6, 7):
		br._paint(Vector3(x * 0.05, 1.6, 0.3))
	if br.left() >= left0:
		return "the snow brush swept nothing off the roof"
	var why_x := await _extras(trip)
	if why_x != "":
		return why_x
	print("car parts ok: hood, lights, wipers (%d strokes), stall and flat fixed, crates, plate, horn, radio, door, F and Z/C lamps, trunk, brush" % parts.strokes)
	return ""


func _press_h(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_H
	e.keycode = KEY_H
	e.pressed = down
	Input.parse_input_event(e)


## The prompt with the keeper's eye at `eye` looking at `at` (both car-local), as player._pick_target gets it.
func _offer(rider: Node3D, eye: Vector3, at: Vector3) -> String:
	rider.global_position = _car.to_global(Vector3(eye.x, 0, eye.z))
	var from := _car.to_global(eye)
	return Usable.under(get_tree(), rider, from, (_car.to_global(at) - from).normalized())[1]


## Shut up and parked: whatever part of the car you look at from beside it offers its own thing.
func _looks(rider: Node3D) -> String:
	for q in [[Vector3(0, 1.6, -3.1), Vector3(0, 1.15, -1.2), "E: open hood"], [Vector3(0.5, 1.6, -3.1), Vector3(0.6, 0.9, -2.0), "E: open hood"],
			[Vector3(-2.0, 1.6, -1.4), Vector3(-0.6, 1.15, -1.3), "E: open hood"], [Vector3(0, 1.6, -3.1), Vector3(0, 0.48, -2.05), "E: name"],
			[Vector3(-2.1, 1.6, 0.0), Vector3(-0.8, 0.9, 0.2), "E: drive"], [Vector3(-2.1, 1.6, 0.6), Vector3(-0.7, 1.25, 0.0), "E: drive"],
			[Vector3(2.1, 1.6, 0.6), Vector3(0.9, 0.8, 0.5), "E: drive"],
			[Vector3(0, 1.6, 3.8), Vector3(0, 0.9, 2.45), "E: open"], [Vector3(0.4, 1.6, 3.8), Vector3(0.4, 1.1, 2.4), "E: open"],
			[Vector3(-0.9, 1.6, 3.8), Vector3(-0.7, 0.8, 2.45), "E: open"], [Vector3(0, 1.6, 3.8), Vector3(0, 0.47, 2.52), "E: name"],
			[Vector3(-2.1, 1.6, 0.0), Vector3(-4.0, 1.6, 0.0), ""]]:
		var got := _offer(rider, q[0], q[1])
		if got != q[2]:
			return "from %s looking at %s the car offers '%s', not '%s'" % [q[0], q[1], got, q[2]]
	return ""


## The cockpit extras (Kevin, 2026-12-13): the cocoa thermos, Biscuit riding along and the tape deck.
func _extras(trip: CarTrip) -> String:
	var g := GameState.g
	var n := GameState.n
	var was := {"thermos": g.get("thermos", 0), "carCat": g.get("carCat", false), "tapes": g.gifts.get("tapes", false),
		"tapePos": g.get("tapePos", {}), "cup": n.get("cup", false), "body": n.get("body", 75.0)}
	var drove: bool = _car.driving
	_car.driving = true   # back in the seat (the parts' checks end with the keeper out at the trunk)
	var why := await _extras_run(trip)
	_car.driving = drove
	g.thermos = was.thermos
	g.carCat = was.carCat
	g.gifts.tapes = was.tapes
	g.tapePos = was.tapePos
	n.cup = was.cup
	n.body = was.body
	trip.radio.tune(0)
	Sfx.radio_off = false
	return why


func _extras_run(trip: CarTrip) -> String:
	var g := GameState.g
	var n := GameState.n
	# the thermos: a mug of cocoa goes in as you get in; a click lifts the cup to your face, a sip warms you
	var th: CarThermos = _car.thermos
	g.thermos = 0
	n.cup = true
	th.on_get_in()
	if CarThermos.sips() != CarThermos.SIPS_PER_MUG or n.get("cup"):
		return "a mug of cocoa did not go into the thermos (%d sips)" % CarThermos.sips()
	n.body = 50.0
	if not th.sip():
		return "a click did not start a sip of cocoa"
	var lifted := 0.0
	var reached := 0.0
	var warmed := 0.0   # at its best: the cold takes some back while the cup goes down
	for i in 14:
		await _secs(0.25)
		warmed = maxf(warmed, float(n.body))
		lifted = maxf(lifted, th.cup.position.y - th._rest.y)
		reached = maxf(reached, th.k)
	if CarThermos.sips() != CarThermos.SIPS_PER_MUG - 1 or warmed <= 50.0:
		return "the sip did not drink from the thermos (%d left) or warm the keeper (%.0f)" % [CarThermos.sips(), warmed]
	if lifted < 0.3 or reached < 0.95:
		return "the thermos cup rose only %.2f m (the arm reached %.2f of the way)" % [lifted, reached]
	if th.t >= 0.0 or th.k > 0.05 or th.cup.position.distance_to(th._rest) > 0.01:
		return "the sip did not finish, set the cup back and hand the mitten back to the wheel"
	# Biscuit on the passenger seat, petted with P
	var cc: CarCat = _car.cat
	g.carCat = true
	await _secs(0.2)
	for i in 2:   # a stall runs all those ticks in one frame, before she has been put there
		await get_tree().process_frame
	if not cc.visible or cc.position.distance_to(cc._seat) > 0.01:
		return "Biscuit is not on the passenger seat while she rides along"
	if cc.pet() == "" or cc.pet_t <= 0.0:
		return "P did not pet Biscuit in the car"
	g.carCat = false
	await _secs(0.1)
	if cc.visible:
		return "Biscuit still shows in the car after she went home"
	# the tape deck: one more stop on the dial once you own the mixtape, playing on from where it stopped
	g.gifts.tapes = false
	if CarRadio.dials() != CarRadio.STATIONS.size():
		return "the tape is on the dial before the keeper owns one"
	g.gifts.tapes = true
	g.tapePos = {"i": 1, "t": 12.0}
	trip.radio.tune(CarRadio.STATIONS.size() + 1)
	if not trip.radio.is_tape() or not trip.radio.playing or trip.radio.join.track != CarRadio.TAPE.tracks[1]:
		return "the tape did not play its second song from where it was left"
	await _secs(0.5)
	if trip.radio._cassette == null or not trip.radio._cassette.visible:
		return "no cassette shows in the deck once the keeper owns the mixtape"
	if trip.radio._lamp_mats.is_empty() or trip.radio._lamp_mats[0].emission_energy_multiplier <= 0.0:
		return "the tape deck's PLAY lamp is not lit while the tape plays"
	trip.radio.off()
	if float(g.tapePos.t) <= 12.0 or int(g.tapePos.i) != 1:
		return "the tape did not remember where it stopped (%s)" % [g.tapePos]
	print("car extras ok: the thermos (the cup rose %.2f m, a sip warmed the keeper), Biscuit rode and purred, the tape deck played on" % lifted)
	return ""
