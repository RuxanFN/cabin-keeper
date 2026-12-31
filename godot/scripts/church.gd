extends "res://scripts/shop.gd"
## Maplewood Falls Community Church (church.py, shop_church.tscn): walk-in like the shops, its rack of votive candles the
## counter (STOCK "church"), and its bell rings the hours. Each `GameState.hour_struck(count)` (night_clock.gd) swings the bell
## on its headstock (the model's BellPivot) and it strikes `count` times, once at each end of a swing, heard across town.

const SWING := 0.45     ## how far the bell swings each way (radians)
const PERIOD := 2.4     ## one swing there and back (s): a strike every 1.2 s
const BELL := preload("res://assets/sfx/pads/bell_strike_0.wav")
const GLASS := preload("res://shaders/church_glass.gdshader")
const GLASS_LIGHT := preload("res://assets/models/church_glass_light.png")   ## a nave window's colours (build_church_inside.py glass_light)
const WINDOWS := 5                          ## a side; build_church_inside.py WINY, IX, and a window's middle
const WINDOW_AT := Vector3(5.28, 3.61, -6.0)
const WINDOW_STEP := 2.4
const INDOORS := 1 << 15                    ## the layer of what the beams fall on: the rooms, not the walls outside
const BACK := 5.0                           ## the sun's beam through a window starts this far behind it

var _pivot: Node3D
var _rest: Basis
var _left := 0          ## strikes still to ring
var _t := 0.0
var _amp := 0.0
var _vel_sign := 0
var _voice: AudioStreamPlayer3D
var _beams: Array[SpotLight3D] = []   ## the day's light through the sunny side's windows
var struck := 0         ## strikes rung so far (the check reads it)


func _ready() -> void:
	super()
	_pivot = $Model.find_child("BellPivot", true, false) as Node3D
	_rest = _pivot.transform.basis
	_pivot.set_meta("moves", true)   # it swings: StaticBatch leaves it out
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = BELL
	_voice.bus = "SFX"
	_voice.unit_size = 45.0       # carries over the whole town, soft at its far edge
	_voice.max_distance = 420.0
	_voice.volume_db = -4.0
	_voice.max_polyphony = 3      # the strikes overlap their long tails
	_pivot.add_child(_voice)
	GameState.hour_struck.connect(ring)
	_glass()


## The stained glass, lit by the hour (church_glass.gdshader), and the colours the sun throws through it.
func _glass() -> void:
	for mi: MeshInstance3D in $Model/Inside.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= INDOORS
	for mi: MeshInstance3D in $Model.find_children("*Glow*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name.begins_with("ChurchGlass"):
				var m := ShaderMaterial.new()
				m.resource_name = src.resource_name
				m.shader = GLASS
				m.set_shader_parameter("glass", src.albedo_color)
				m.set_shader_parameter("inside", String(mi.name).contains("ChurchIn"))
				mi.set_surface_override_material(i, m)
	for i in WINDOWS:
		var l := SpotLight3D.new()
		l.name = "GlassBeam%d" % i
		l.light_projector = GLASS_LIGHT
		l.spot_range = BACK + 14.0
		l.spot_angle = rad_to_deg(atan(1.31 * 1.08 / BACK))
		l.spot_attenuation = 0.3
		l.spot_angle_attenuation = 0.2
		l.light_specular = 0.2
		l.visible = false
		l.light_cull_mask = INDOORS
		l.shadow_enabled = true   # Godot draws a projector only with shadows on; nothing casts one here
		l.shadow_caster_mask = 0
		add_child(l)
		_beams.append(l)


func _beam_step() -> void:
	var a: Vector4 = NightSky.sun_now
	var sun := (global_basis.inverse() * Vector3(a.x, a.y, a.z)).normalized()
	var side := signf(sun.x)
	# The nave lies along the sun's path, so the sun only grazes the sunny side's windows: its light is turned in through them, and swings with the day
	var from := Vector3(side * 0.8, 0.35 + 0.4 * sun.y, 0.55 * sun.z).normalized()
	var on := smoothstep(-0.02, 0.12, sun.y) * a.w
	for i in _beams.size():
		var l := _beams[i]
		l.visible = on > 0.02
		if l.visible:
			var at := Vector3(WINDOW_AT.x * side, WINDOW_AT.y, WINDOW_AT.z - WINDOW_STEP * i)
			l.look_at_from_position(to_global(at + from * BACK), to_global(at))
			l.light_energy = 5.0 * on
			l.light_color = Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.94, 0.82), smoothstep(0.05, 0.5, sun.y))


## The clock struck: ring that many times (only while the town is here; world.gd stops it when it is hidden).
func ring(count: int) -> void:
	if can_process():
		_left = clampi(_left + count, 0, 12)


func _process(dt: float) -> void:
	_beam_step()
	if _left <= 0 and _amp <= 0.001:
		_t = 0.0
		return
	_amp = move_toward(_amp, SWING if _left > 0 else 0.0, dt * SWING / 1.2)   # it takes a swing or so to get going, and to settle
	_t += dt
	var ph := _t * TAU / PERIOD
	_pivot.transform.basis = _rest * Basis(Vector3.RIGHT, sin(ph) * _amp)
	var vs := signi(int(sign(cos(ph))))
	if vs != _vel_sign:   # the top of a swing: the clapper hits the lip
		_vel_sign = vs
		if _left > 0 and _amp > SWING * 0.6:
			_left -= 1
			struck += 1
			_voice.pitch_scale = randf_range(0.99, 1.01)
			_voice.play()


## --inn --check: walk in through the tower's door to the candles (shop.gd), then strike three and wait for the bell.
func check(player: Node3D) -> String:
	var why := await walk_in_check(player)
	if why != "":
		return why
	var panes := 0
	for mi: MeshInstance3D in $Model.find_children("*Glow*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			panes += int(m != null and m.shader == GLASS)
	if panes != 8:
		return "church: %d of the 8 stained glass colours follow the light" % panes
	var n0 := struck
	GameState.hour_struck.emit(3)
	var swung := 0.0
	for _k in 900:   # 15 s at 60 fps
		await get_tree().process_frame
		swung = maxf(swung, absf(_pivot.rotation.x))
		if struck - n0 >= 3:
			break
	if struck - n0 != 3:
		return "church: three o'clock rang the bell %d times" % (struck - n0)
	if swung < SWING * 0.5:
		return "church: the bell rang but hardly swung (%.2f rad)" % swung
	print("church ok: walked in to the candles, the bell swung %.2f rad and struck three" % swung)
	return ""
