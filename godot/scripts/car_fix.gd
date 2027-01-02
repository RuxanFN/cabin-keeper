class_name CarFix
extends Node3D
## The stalled engine put right by hand (Kevin, 2027-01-01: 3D, fun, never tedious), on the real engine under the open hood. Your eyes lean in and two
## quick jobs out of three are waiting, then she has to be coaxed alive:
##   lead   a spark plug's lead has shaken off: bring its snapping boot back over the bare plug.
##   clamp  the battery's clamp is loose: pull the wrench round, let it back, pull again.
##   ice    the carburettor is iced up: lift the lid of the air cleaner and crack the lumps out.
##   start  she coughs: give her gas as she does, three times.
## Nothing can go wrong and nothing starts over: walk off and what is done stays done. CarTrip makes one and hears `fixed`.
## Places are the model's own (build_clay_engine.py), written as Blender has them (`at`): x to the passenger's side, y forward, z up.

signal fixed

const ICE := preload("res://shaders/fix_ice.gdshader")
const STEEL := preload("res://shaders/fix_steel.gdshader")
const JOBS := ["lead", "clamp", "ice"]
const VIEWS := {   ## job -> [your eyes, what they look at, field of view]
	"lead": [Vector3(-0.415, 1.35, 1.20), Vector3(-0.175, 1.185, 0.945), 48.0],
	"clamp": [Vector3(0.475, 1.50, 1.37), Vector3(0.48, 1.395, 0.97), 41.0],
	"ice": [Vector3(0.19, 1.20, 1.50), Vector3(0.18, 1.135, 1.00), 40.0],
	"start": [Vector3(0.08, 1.45, 1.42), Vector3(0.08, 1.265, 0.98), 52.0],
	"shut": [Vector3(0.05, 2.45, 1.85), Vector3(0.05, 1.45, 1.90), 62.0]}   # the last thing: back a step, and down with the hood
const SAY := {"lead": "Push the loose lead onto the bare plug", "clamp": "Pull left to tighten the clamp", "ice": "E: crack the ice", "start": "E: rev when she coughs"}
const PLUG := Vector3(-0.1028, 1.165, 0.8896)       ## where the third plug's boot sits, ...
const PLUG_OUT := Vector3(-0.8, 0.0, 0.6)           ## ... the way it points, ...
const TOWER := Vector3(-0.134, 1.045, 0.808)        ## ... and the other end of its lead, in the distributor
const LOOSE := Vector3(-0.30, 1.30, 0.93)           ## where the boot dangles
const SNAP := 0.038            ## m from home the boot goes on by itself
const NUT := Vector3(0.535, 1.331, 0.962)
const PULL := 0.9              ## rad the wrench swings in one pull, ...
const TURNS := 2.3             ## ... and what it takes altogether
const CARB := Vector3(0.19, 1.105, 0.998)
const TAP := 0.055             ## m from the wrench a lump still cracks
const LINK := Vector3(0.100, 1.170, 0.970)       ## the rod that opens the carburettor comes out from under the air cleaner here, ...
const THROTTLE := Vector3(0.150, 1.345, 1.020)   ## ... has its grip here, ...
const PULLED := Vector3(0.014, 0.048, 0.014)     ## ... and is pulled out toward you by this much
const ARM := 0.80              ## how large your arms are drawn: larger hides the work
const KNIFE_CUP := Vector3(0.042 * sin(CutBoard.TURN), -0.0215, 0.040 - 0.042 * cos(CutBoard.TURN))   ## where the handle runs through that fist
const GRIP := Vector3(0, 0, -0.122)   ## where you hold the wrench
const HAND := 0.00075          ## m of hand per pixel of mouse
const BEAT := [1.35, 1.15, 0.95]   ## s between coughs, before each catch
const HEARD := 0.55            ## s after a cough the gas still catches
const PATIENCE := 4            ## coughs missed before any press will do
const LIP := Vector3(-0.17, 1.755, 1.168)   ## where your hand takes the hood, shut
const PULL_AT := 0.7           ## s until your hand is up there, ...
const PULL_T := 1.0            ## ... and the hood takes to come down: slowly off its stay, then it falls
const SHAKES := ["EngineBlock", "EngineBreath", "EngineTray", "AirLid", "LeadOn"]

var car: Node3D
var model: Node3D
var on := false
var job := ""
var todo: Array = []           ## what is left, "start" last
var view := CloseView.new()
var aim := Vector2.ZERO        ## your hand, m from the middle of the job across and up the view
var tight := 0.0               ## the clamp: 0 loose .. 1 done
var left := 0                  ## lumps of ice still in
var catches := 0
var since := 9.0               ## s since she coughed
var _beat := 0.0
var _missed := 0
var _swing := 0.0              ## the wrench on the nut, rad from the start of a pull
var _back := 0.0               ## 1 the wrench is off the nut, on its way back for another pull
var _done := -1.0              ## s left to enjoy a finished job
var _tap := 9.0                ## s since the wrench last came down
var _tap_at := Vector3.ZERO
var _lid := 0.0                ## 0 on, 1 lifted off
var _in := 0.0                 ## your working hand: 0 out of sight below, 1 at the job
var _grip := 0.0               ## your left one on the lid, the same
var _job_t := 0.0              ## s into this job
var _stay := 0.0               ## `_done` at which your hand leaves a finished job
var _spark_in := 0.0
var _kick := 0.0
var _shut := 0.0               ## s into shutting the hood
var _t := 0.0
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 55.0
var _n := {}                   ## node name -> the model's piece
var _rest := {}                ## and where it belongs
var _arms: WorldArms
var _pinch: Node3D
var _gas_hand: Node3D           ## your left one, clear of the engine in that view
var _fist: Node3D
var _hold: Node3D
var _palm: Node3D
var _snow: GPUParticles3D
var _lead: MeshInstance3D
var _rod: MeshInstance3D
var _steel := ShaderMaterial.new()
var _ice := ShaderMaterial.new()
var _flash: OmniLight3D
var _sparks: GPUParticles3D
var _chips: GPUParticles3D
var _rubber := StandardMaterial3D.new()


func _ready() -> void:
	name = "CarFix"
	add_child(view)
	view.moved.connect(_show)
	_rubber.albedo_color = Color("4a4542")
	_rubber.roughness = 0.5
	_steel.shader = STEEL
	_ice.shader = ICE
	set_process_input(false)


func setup(c: Node3D) -> void:
	car = c
	model = car.get_node("Model")
	for n in SHAKES + ["LeadBoot", "BattClamp", "Wrench", "Ice0", "Ice1", "Ice2", "Ice3", "Ice4"]:
		_n[n] = model.find_child(n)
		_rest[n] = (_n[n] as Node3D).transform
	var steel := ShaderMaterial.new()   # polished steel, not clay (Kevin, 2027-01-02)
	steel.shader = STEEL
	steel.set_shader_parameter("cut", -0.150)   # the rest is in your fist: its ring came out under the cuff
	(_n.Wrench as MeshInstance3D).material_override = steel
	for i in 5:
		(_n["Ice%d" % i] as MeshInstance3D).material_override = _ice
	_build()
	put_back()


## Everything where it is on a healthy engine: no ice, no wrench, the lead on its plug.
func put_back() -> void:
	for n in _n:
		_n[n].transform = _rest[n]
		_n[n].visible = n in SHAKES or n == "BattClamp"
		_n[n].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_rod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if _lead:
		_lead.visible = false


static func at(p: Vector3) -> Vector3:
	return Vector3(p.x, p.z, -p.y)


func _world(p: Vector3) -> Vector3:
	return model.global_transform * at(p)


## She stalls: what is wrong this time.
func break_down() -> void:
	todo = JOBS.filter(func(j): return not _shoved({"lead": "LeadBoot", "clamp": "BattClamp", "ice": "Ice0"}[j]))
	todo.shuffle()
	todo = todo.slice(0, 2) + ["start"]
	job = ""
	tight = 0.0
	catches = 0
	left = 0
	put_back()
	if "lead" in todo:
		_n.LeadOn.visible = false
		_n.LeadBoot.visible = true
		_place_lead(LOOSE)
	if "ice" in todo:
		left = 5
		for i in 5:
			_n["Ice%d" % i].visible = true


## A wrecked nose has pushed this piece off its place (build_car.py's dents): that job is left out.
func _shoved(n: String) -> bool:
	var mi := _n[n] as MeshInstance3D
	return range(mi.get_blend_shape_count()).any(func(i): return mi.get_blend_shape_value(i) > 0.0)


func start(p: Node3D) -> void:
	if on or todo.is_empty():
		return
	on = true
	_drop_arms()
	_arms = WorldArms.new(p.hands, Vector3.ZERO)
	_arms.size = ARM
	_arms.shoulder = Vector3(0.10, -0.36, 0.10)
	add_child(_arms)
	_arms.glow.light_cull_mask = 0xFFFFF   # a lamp held over the work
	_arms.glow.omni_range = 2.2
	_arms.glow.light_specular = 0.15
	_arms.glow.light_energy = 0.0
	_pinch = _arms.arm("pinch", false)
	_gas_hand = _arms.arm("knife", true)
	_fist = _arms.arm("knife", false)   # the cutting board's own grip: the handle across the palm, the fingers closed round it
	for a in [_fist, _gas_hand]:
		if a:
			a.set_meta("cup", KNIFE_CUP)
	_hold = _arms.arm("clamp", true)
	_palm = _arms.arm("clamp", false)
	for n in _n:   # moved every frame, and she stands still: smoothed between ticks they trailed behind your hand
		_n[n].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_next_job()
	_eye = at(VIEWS[job][0])
	_look = at(VIEWS[job][1])
	_fov = VIEWS[job][2]
	view.begin(p)
	set_process_input(true)


func stop() -> void:
	on = false
	if job == "shut":   # always left shut, whatever broke it off
		car.parts.set_hood(false, true)
		car.parts.hood.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	view.on = false
	set_process_input(false)
	if view._p:
		view._p.hands.job = ""


func _build() -> void:
	_lead = MeshInstance3D.new()
	_lead.mesh = ArrayMesh.new()
	_lead.layers = (_n.LeadOn as MeshInstance3D).layers
	model.add_child(_lead)
	_rod = MeshInstance3D.new()   # always there: it is part of the engine
	_rod.layers = _lead.layers
	var way := (THROTTLE - LINK).normalized()
	_rod.mesh = Fx.tube(PackedVector3Array([at(LINK), at(THROTTLE)]), 0.0045, _steel)
	model.add_child(_rod)
	var hold := MeshInstance3D.new()
	hold.layers = _lead.layers
	hold.mesh = Fx.tube(PackedVector3Array([at(THROTTLE - way * 0.050), at(THROTTLE - way * 0.047), at(THROTTLE + way * 0.040), at(THROTTLE + way * 0.043)]), 0.009, _rubber)
	_rod.add_child(hold)
	var knob := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.012
	ball.height = 0.024
	ball.material = _steel
	knob.mesh = ball
	knob.layers = _lead.layers
	knob.position = at(THROTTLE + way * 0.046)
	_rod.add_child(knob)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.62, 0.8, 1.0)
	_flash.omni_range = 0.7
	_flash.light_energy = 0.0
	_flash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model.add_child(_flash)
	_sparks = Fx.sparks(14, 0.35, Vector2(0.004, 0.004), 0.5, true)
	_sparks.one_shot = true
	_sparks.emitting = false
	model.add_child(_sparks)
	_chips = Fx.crumbs(26, 0.7, 0.006, _ice)
	var shard := PrismMesh.new()
	shard.size = Vector3(0.011, 0.014, 0.006)
	shard.material = _ice
	_chips.draw_pass_1 = shard
	var pm := _chips.process_material as ParticleProcessMaterial
	pm.spread = 55.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	model.add_child(_chips)
	_snow = Fx.crumbs(40, 0.6, 0.007, Fx.snow_crumb())   # shaken off the hood as it lands
	var sm := _snow.process_material as ParticleProcessMaterial
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm.emission_box_extents = Vector3(0.6, 0.02, 0.05)
	_snow.position = at(LIP * Vector3(0, 1, 1))
	model.add_child(_snow)


func _next_job() -> void:
	job = todo[0]
	_done = -1.0
	_beat = 0.9
	_missed = 0
	since = 9.0
	_tap = 9.0
	_swing = 0.0
	_back = 0.0
	aim = Vector2.ZERO
	if job == "lead":
		aim = _flat(LOOSE - PLUG)
	_job_t = 0.0
	_in = 0.0


func _finish_job(sound: String, pitch := 1.0) -> void:
	_done = 0.8
	_stay = 0.55
	Sfx.play(sound, _world(VIEWS[job][1]), 1.0, pitch)


# --- your hand ----------------------------------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if not on or GameState.ui_open:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		move(e.relative * float(GameState.settings.get("sens", 1.0)))
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("interact") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		press()
		get_viewport().set_input_as_handled()


## The mouse, in pixels.
func move(rel: Vector2) -> void:
	if _done >= 0.0 or view.seen < 0.6 or _in < 0.8:
		return
	if job == "clamp":
		_wrench(-rel.x * 0.0042)
	elif job in ["lead", "ice"]:
		aim = (aim + Vector2(rel.x, -rel.y) * HAND).limit_length(0.30 if job == "lead" else 0.07)


func press() -> void:
	if _done >= 0.0 or view.seen < 0.6 or _in < 0.8:
		return
	if job == "ice" and _tap > 0.32:
		_tap = 0.0
		_strike()
	elif job == "start":
		_gas()


## Right and up of the view of this job, in Blender's axes.
func _axes() -> Array:
	var d: Vector3 = (VIEWS[job][1] - VIEWS[job][0]).normalized()
	var r := d.cross(Vector3(0, 0, 1)).normalized()
	return [r, r.cross(d), d]


func _flat(v: Vector3) -> Vector2:
	var x := _axes()
	return Vector2(v.dot(x[0]), v.dot(x[1]))


func _across(v: Vector2) -> Vector3:
	var x := _axes()
	return x[0] * v.x + x[1] * v.y


func _boot_at() -> Vector3:   # it comes down onto the plug from outside as it nears it
	return PLUG + _across(aim) + PLUG_OUT * minf(0.035, aim.length() * 0.4)


## Pulled one way the nut turns, stiffer as it tightens; the other way the wrench lifts off and goes back for more.
func _wrench(d: float) -> void:
	if d > 0.0:
		var was := _swing
		_swing = minf(_swing + d * lerpf(1.0, 0.65, tight), PULL)
		var by := _swing - was
		if by <= 0.0:
			return
		_back = 0.0
		if was == 0.0:
			Sfx.play("hood_work", _world(NUT), 0.9, lerpf(0.95, 1.15, tight))
		elif int(was / 0.3) != int(_swing / 0.3):
			Sfx.play("wrench", _world(NUT), 0.6, lerpf(0.85, 1.2, tight))
		tight = minf(1.0, tight + by / TURNS)
		if tight >= 1.0:
			_finish_job("perfect_hit")
			_spark(NUT, 0.5)
	elif d < 0.0:
		_swing = maxf(0.0, _swing + d * 1.6)
		_back = 1.0


func _strike() -> void:
	var best := -1
	var near := TAP
	for i in 5:
		var q: Node3D = _n["Ice%d" % i]
		if q.visible:
			var o: Vector3 = q.position
			var far := _flat(Vector3(o.x, -o.z, o.y) - CARB).distance_to(aim)
			if far < near:
				near = far
				best = i
	_tap_at = CARB + _across(aim)
	if best < 0:
		Sfx.play("pick_metal", _world(_tap_at), 0.35, 1.5)
		return
	var hit: Node3D = _n["Ice%d" % best]
	_tap_at = Vector3(hit.position.x, -hit.position.z, hit.position.y)
	hit.visible = false
	left -= 1
	_chips.position = hit.position
	_chips.restart()
	_kick = 0.25
	Sfx.play("ice_burst", _world(_tap_at), 0.9, 1.0 + 0.09 * (5 - left))
	if left == 0:
		_finish_job("perfect_hit")


func _gas() -> void:
	_tap = 0.0
	if since > HEARD and _missed < PATIENCE:
		Sfx.play("dash_relay", _world(THROTTLE), 0.5, 0.8)
		return
	since = 9.0
	_missed = 0
	catches += 1
	_kick = 1.0 + 0.3 * catches
	car.parts.fan_v = 9.0 * catches
	_beat = BEAT[mini(catches, 2)]
	if catches < 3:
		Sfx.play("stall_crank", _world(CARB), 1.0, 1.0 + 0.12 * catches)
		_cough(0.6 + 0.3 * catches)
		return
	_cough(1.5)
	_done = 1.5
	_stay = 0.9
	car.parts.fan_v = 42.0
	todo.clear()
	Sfx.play("stall_start", _world(CARB), 1.0)


# --- the engine ---------------------------------------------------------------------------------------------------

func _cough(k: float) -> void:
	_kick = maxf(_kick, k)
	_flash.position = at(CARB) + Vector3(0, 0.05, 0)
	_flash.light_color = Color(1.0, 0.62, 0.3)
	_flash.light_energy = 0.45 * k


func _spark(p: Vector3, k := 1.0) -> void:
	_sparks.position = at(p)
	_sparks.restart()
	_flash.position = at(p) + Vector3(0, 0.03, 0)
	_flash.light_color = Color(0.62, 0.8, 1.0)
	_flash.light_energy = 0.9 * k
	Sfx.play("static", _world(p), 0.35 * k, randf_range(1.5, 1.8))


func _place_lead(boot: Vector3) -> void:
	var out := PLUG_OUT.lerp(Vector3(-0.35, 0.25, 0.9), clampf(boot.distance_to(PLUG) * 6.0, 0.0, 1.0)).normalized()
	var y := at(out)
	var x := y.cross(Vector3.BACK).normalized()
	_n.LeadBoot.transform = Transform3D(Basis(x, y, x.cross(y)), at(boot))
	var end := boot + out * 0.038
	var pts := PackedVector3Array()
	for i in 21:
		pts.append(at(TOWER.bezier_interpolate(TOWER + Vector3(-0.03, 0, 0.11), end + out * 0.10, end, i / 20.0)))
	_lead.mesh = Fx.tube(pts, 0.005, _rubber)
	_lead.visible = true


## Runs from CloseView, after it has moved your eyes.
func _show(dt: float) -> void:
	if not VIEWS.has(job) or not on and view.k == 0.0:   # no job: she stalled again while your eyes were still on their way back
		_drop_arms()
		return
	_t += dt
	if on and not view.on:   # someone else took the view
		stop()
	if on and not GameState.ui_open:
		_step(dt)
	var v: Array = VIEWS[job].duplicate()
	if job == "shut":   # your eyes stay by your hand, and go down with it
		var up := clampf(_hood_at(_shut) / CarParts.HOOD_OPEN, 0.0, 1.0)
		var lip := _lip(_hood_at(_shut)) * Vector3(0, 1, 1)
		v[0] = lip + Vector3(0.02, 0.72, lerpf(0.60, -0.10, up))
		v[1] = lip + Vector3(0.02, -0.50, lerpf(0.05, -0.20, up))
	var ease_to := 1.0 - exp(-dt * 5.0)
	_eye = _eye.lerp(at(v[0]), ease_to)
	_look = _look.lerp(at(v[1]), ease_to)
	_fov = lerpf(_fov, v[2], ease_to)
	view.aim(model.global_transform * _eye, model.global_transform * _look, _fov)
	_kick = move_toward(_kick, 0.0, dt * 2.2)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, dt * 14.0)
	var roll := Transform3D(Basis(Vector3.BACK, sin(_t * 47.0) * 0.011 * _kick), Vector3(0, absf(sin(_t * 39.0)) * 0.003 * _kick, 0))
	var mid := Transform3D(Basis.IDENTITY, at(Vector3(0, 1.1, 0.64)))
	for n in SHAKES:
		_n[n].transform = mid * roll * mid.affine_inverse() * _rest[n]
	_reach(dt)
	var l := smoothstep(0.0, 1.0, _lid)
	if l > 0.0:
		_n.AirLid.transform = Transform3D(Basis.from_euler(Vector3(0.35, 0, -0.45) * l), _rest.AirLid.origin + at(Vector3(0.46, -0.02, 0.0)) * l + Vector3(0, 0.15 * sin(minf(l * 1.2, 1.0) * PI * 0.5), 0))
	var loose := (1.0 - tight) if "clamp" in todo else 0.0
	_n.BattClamp.transform = (_rest.BattClamp as Transform3D).translated(Vector3(0, 0.007 * loose, 0)) \
			* Transform3D(Basis.from_euler(Vector3(0.10 + 0.03 * sin(_t * 9.0), 0.0, 0.12) * loose), Vector3.ZERO)
	_work_hands(l)


## Your hands come up from below for a job and go down again after it. The lid is carried off and back by your left one, never with the wrench in there.
func _reach(dt: float) -> void:
	_job_t += dt
	var at_it := on and (_done < 0.0 or _done > _stay)
	var lid_was := _lid
	if job == "ice" and at_it:
		_grip = move_toward(_grip, 1.0, dt * 3.5) if _job_t > 0.15 else 0.0
		if _grip >= 1.0:
			_lid = move_toward(_lid, 1.0, dt * 2.2)
			if lid_was == 0.0 and _lid > 0.0:
				Sfx.play("kettle_lid", _world(CARB), 0.7, 0.8)
	elif _in == 0.0 or not on:
		_lid = move_toward(_lid, 0.0, dt * 2.2)
		if _lid == 0.0:
			if lid_was > 0.0:
				Sfx.play("kettle_lid", _world(CARB), 0.5, 1.0)
			_grip = move_toward(_grip, 0.0, dt * 2.2)
	var ready := _job_t > 0.3 and (job != "ice" or _lid >= 1.0)
	_in = move_toward(_in, 1.0 if at_it and ready else 0.0, dt * 2.6)
	_n.Wrench.visible = _arms != null and job in ["clamp", "ice"] and _in > 0.0


func _step(dt: float) -> void:
	var p := view._p as Node3D
	if CloseView.stepped() and _done < 0.0 or car.driving or p == null:
		stop()
		return
	if job == "shut":
		p.hands.job = ""
		_shutting(dt)
		return
	p.hands.job = SAY[job] if _done < 0.0 else ""
	_tap += dt
	since += dt
	if _done >= 0.0:
		_done = maxf(0.0, _done - dt)
		if todo.is_empty():
			_kick = maxf(_kick, 0.35)
		if _done == 0.0 and _in == 0.0 and _lid == 0.0 and _grip == 0.0:   # your hands are out, and the lid is back on
			if todo.is_empty():
				put_back()
				job = "shut"
				_shut = 0.0
				car.parts.hood.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				fixed.emit()
				return
			todo.pop_front()
			_next_job()
		return
	match job:
		"lead":
			_spark_in -= dt
			if _spark_in <= 0.0:   # it snaps at anything near it, oftener the closer it is
				_spark_in = randf_range(0.5, 1.0) * clampf(aim.length() * 5.0, 0.35, 1.0)
				_spark(_boot_at(), 0.6)
			if aim.length() < SNAP and view.seen > 0.9 and _in >= 1.0:
				aim = Vector2.ZERO
				_n.LeadOn.visible = true
				_n.LeadBoot.visible = false
				_lead.visible = false
				_kick = 0.35
				_spark(PLUG + PLUG_OUT * 0.02, 1.2)
				_finish_job("perfect_hit")
		"start":
			_beat -= dt
			if _beat <= 0.0 and view.seen > 0.9 and _in >= 1.0:
				if since < 8.0:
					_missed += 1
				since = 0.0
				_beat = BEAT[catches]
				_cough(0.7)
				car.parts.fan_v = maxf(car.parts.fan_v, 5.0)
				Sfx.play("stall_crank", _world(CARB), 0.8, 0.9 + 0.08 * catches)


## Your hand on the hood's lip, and down she comes.
func _shutting(dt: float) -> void:
	var was := _shut
	_shut += dt
	var parts: CarParts = car.parts
	var lands := PULL_AT + PULL_T
	parts.hood.rotation.x = _hood_at(_shut)
	if was < lands and _shut >= lands:
		parts.hood_sound(false)
		_eye.y -= 0.02
		if (parts.hood.find_child("HoodSnow*") as Node3D).is_visible_in_tree():
			_snow.restart()
	if _shut > lands + 0.5:
		stop()


## Where your hand has the lip (Blender's axes, as the rest) with the hood `a` rad up.
func _lip(a: float) -> Vector3:
	var hinge: Vector3 = car.parts.hood.position
	var p := hinge + Basis(Vector3.RIGHT, a) * (at(LIP) - hinge)
	return Vector3(p.x, -p.z, p.y)


func _hood_at(t: float) -> float:
	var rest: float = car.parts.hood_rest
	var s := t - PULL_AT - PULL_T
	if s >= 0.0:   # one small bounce on the latch
		return rest + 0.03 * sin(PI * minf(s / 0.15, 1.0))
	return lerpf(CarParts.HOOD_OPEN, rest, pow(clampf((t - PULL_AT) / PULL_T, 0.0, 1.0), 1.9))


# --- your mittens -------------------------------------------------------------------------------------------------

func _drop_arms() -> void:
	if _arms:
		_arms.queue_free()
	_arms = null
	_n.Wrench.visible = false
	_in = 0.0
	_grip = 0.0
	_lid = 0.0
	_n.AirLid.transform = _rest.AirLid
	_rod.position = Vector3.ZERO


func _work_hands(lid: float) -> void:
	if job == "lead" and _n.LeadBoot.visible:
		_place_lead(_boot_at() if on else LOOSE)
	if _arms == null:
		return
	_arms.glow.light_energy = lerpf(0.28, 0.11, smoothstep(-0.05, 0.2, NightSky.sun_now.y)) * view.seen
	_arms.glow.global_position = model.global_transform * (_eye.lerp(_look, 0.35) + Vector3(0, 0.10, -0.12))
	for a in [_pinch, _gas_hand, _fist, _hold, _palm]:
		if a:
			a.visible = false
	var away := Vector3(0, -0.34, 0.1) * (1.0 - view.seen * smoothstep(0.0, 1.0, _in))
	var cam := view.global_basis
	_rod.position = Vector3.ZERO
	if job == "shut" and on:
		var t := minf(_shut, PULL_AT + PULL_T * 0.9)   # you let go just before it lands
		var there := smoothstep(0.25, PULL_AT - 0.05, _shut) * (1.0 - smoothstep(0.0, 0.4, _shut - t))
		if there > 0.0:
			var up := sin(maxf(_hood_at(t), 0.0))   # the higher the lip, the more your wrist bends to hook your fingers over it
			_hand(_palm, _world(_lip(_hood_at(t)) + Vector3(0, 0.085 * minf(up * 2.5, 1.0), 0.065 * (1.0 - up * up) + 0.04 * sin(PI * up))) + cam * Vector3(0.05, -0.8, 0.3) * (1.0 - there), model.global_basis * Vector3(0, 0.8, -0.6),
					MatchStrike.CLAMP + Vector3(0, 0, -0.030), 1.25, Vector3.DOWN * 1.6 * up)   # only the fingertips past the edge
	elif _in == 0.0:
		pass
	elif job == "lead":
		_hand(_pinch, _world(_boot_at() + PLUG_OUT * 0.040) + cam * away, cam * Vector3(0.55, 0.75, 0.35), MatchStrike.PINCH)
	elif job == "start":
		var push := smoothstep(0.0, 0.09, _tap) * (1.0 - smoothstep(0.16, 0.5, _tap))
		_rod.position = at(PULLED * push)
		if _gas_hand:
			_grasp(_gas_hand, _world(THROTTLE + PULLED * push) + cam * away, model.global_basis * at(THROTTLE - LINK))
	elif job == "clamp":
		var turn := 2.2 - _swing
		_hold_wrench(NUT + Vector3(0, 0, 0.010 * _back), Vector3(cos(turn), sin(turn), 0.24), Vector3(0, 0, 1), away)
	elif job == "ice":
		var down := 1.0 - smoothstep(0.0, 0.07, _tap) * (1.0 - smoothstep(0.12, 0.34, _tap))   # 1 drawn back, 0 in the ice
		var handle := Vector3(-0.24, 0.88, 0.52 + 0.12 * down)
		var tip := (CARB + _across(aim)).lerp(_tap_at, 1.0 - down) + Vector3(0, 0, 0.008 + 0.045 * down) + handle * 0.045 * down
		_hold_wrench(tip, handle, _across(Vector2(0.1, 0.9)) + Vector3(0, 0, 0.5), away)
	if _hold and _grip > 0.0 and lid < 1.0:   # by the near rim
		_hand(_hold, _n.AirLid.global_transform * Vector3(-0.070, 0.004, -0.108) + cam * Vector3(-0.08, -0.34, 0.1) * (1.0 - smoothstep(0.0, 1.0, _grip) * view.seen), cam * Vector3(-0.35, 0.9, 0.3), MatchStrike.CLAMP * Vector3(-1, 1, 1))


## Mitten `a` with what it holds (`held`, its own space) at `p`, its forearm straight back to your shoulder (`bend`: the wrist turned that way).
func _hand(a: Node3D, p: Vector3, back: Vector3, held: Vector3, size := ARM, bend := Vector3.ZERO) -> void:
	if a == null:
		return
	var fore := ((_arms._shoulder(a) - p).normalized() + bend).normalized()
	back = (back - fore * back.dot(fore)).normalized()
	var turn := Basis(back.cross(fore), back, fore)
	a.global_transform = Transform3D(turn * Basis.from_scale(Vector3(-size if a.name.begins_with("armL") else size, size, size)), p - turn * held * size)
	_arms.straight(a)


func _hold_wrench(jaw: Vector3, handle: Vector3, face: Vector3, away: Vector3) -> void:
	var w: Node3D = _n.Wrench
	w.transform = _wrench_at(jaw, handle, face)
	var k := smoothstep(0.0, 1.0, _in) * view.seen
	if k < 1.0:   # it comes and goes lying across the view: straight out ahead of you its jaw hung there before your hand was to be seen
		var palm := w.global_transform * GRIP + view.global_basis * away
		w.transform = _wrench_at(jaw, handle.normalized().slerp(_across(Vector2(0.86, 0.50)).normalized(), 1.0 - smoothstep(0.55, 1.0, k)), face)
		w.global_position += palm - w.global_transform * GRIP
	if _fist:
		_grasp(_fist, w.global_transform * GRIP, -w.global_basis.z)
		if not view.is_position_in_frustum(w.global_transform * GRIP):   # never the jaw or the sleeve on its own: both show once your fist does
			w.visible = false
			_fist.visible = false


func _wrench_at(jaw: Vector3, handle: Vector3, face: Vector3) -> Transform3D:
	var z := -at(handle).normalized()
	var x := at(face).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at(jaw))


## Mitten `a` closed round a handle at `p` whose butt points along `butt`, held as the knife is (CutBoard._fist): thumb toward the working end, your
## forearm running on past the butt and up toward you, the back of the hand out to its own side.
func _grasp(a: Node3D, p: Vector3, butt: Vector3) -> void:
	butt = butt.normalized()
	var up := view.global_basis * Vector3(0, 0.15, 1.0)
	up = (up - butt * up.dot(butt)).normalized()
	var back := up.cross(butt)
	var b := Basis(back, CutBoard.TURN + CutBoard.SLANT) * Basis(butt, back, butt.cross(back))
	if a.name.begins_with("armL"):   # the right hand's mirror image, across the plane its handle and forearm lie in
		b = Basis(b.x - back * 2.0 * back.dot(b.x), b.y - back * 2.0 * back.dot(b.y), b.z - back * 2.0 * back.dot(b.z))
	b = b * Basis.from_scale(Vector3.ONE * ARM)
	a.global_transform = Transform3D(b, p - b * (a.get_meta("cup") as Vector3))
	_arms.straight(a, p + b.z.normalized() * 0.9)
