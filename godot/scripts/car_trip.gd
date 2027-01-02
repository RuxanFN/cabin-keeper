class_name CarTrip
extends Node
## The keeper's car's personality (PR 147), a child of drive_car made in its `_ready`: the horn (H, held for as long as you like, which also stops the
## road's animals in their tracks), F headlights and Z/C indicators (car_lamps.gd), the cabin light (L), the list of keys (K, hud_car_keys.gd), rattles over bumps and at speed, a door that freezes shut now and then at night, the
## radio (R and Shift+R, car_radio.gd), the wipers by hand (Q, car_parts.gd), and breakdowns: a stall, put right by hand under the hood (car_fix.gd), and a
## flat, by holding E at the wheel for FIX_T (letting go starts it over), so a breakdown never leaves you stuck. A night has at most one stall, and the first
## night always has it, before you can drive to town (`Wake` job "engine"). Other breakdowns
## never happen in check, parity or screenshot runs; `-- --car-trouble flat|stall|door` forces one to try it out, and
## the F9 cheat "Break down the car" stalls her on the spot.

const STALL_CHANCE := 0.04      ## on getting in at night (was .12: it came up too often)
const FLAT_CHANCE := 0.10       ## per drive, after FLAT_AFTER seconds of driving
const FLAT_AFTER := Vector2(25, 70)
const DOOR_CHANCE := 0.35       ## once a night, at night
const FLAT_RADIUS := 0.33
const FLAT_SLIP := 0.6
const FLAT_PULL := 0.65
const CRANK_T := 1.9            ## s from one try of the starter to the next: the recording is about as long
const FIX_T := 3.0              ## s of holding E to change a tyre
const HORN_MIN := 0.16          ## s, the shortest toot
const HORN_LOOP := 1.0   ## s: from here to its end the recorded horn repeats while H is held (tools/cut_loops.py)

var car: VehicleBody3D
var stalled := false
var flat := -1                  ## the wheel that is flat, or -1
var radio: CarRadio             ## the stations (car_radio.gd)
var radio_i: int:               ## 0 off, else the station on the dial
	get: return radio.station if radio else 0
var honks := 0
var horn: AudioStreamPlayer3D   ## sounding for as long as H is held
var _horn_end: AudioStreamPlayer3D
var _horn_t := 0.0
var _spare: Usable
var fix: CarFix                 ## the stall put right, under the hood
var fixing := ""                ## "flat" while E is held on it
var _fix_t := 0.0
var _fix_snd := 0.0
var _force := ""
var _flat_in := -1.0            ## s of driving before a tyre goes, -1 for none this drive
var _flat_keep := {}            ## the flat wheel's own radius and slip
var _turn := 0.0
var _crank_t := 0.0
var _cranks := 0
var _rattle_t := 12.0
var _last_v := Vector3.ZERO
var _bump_t := 0.0


func _ready() -> void:
	car = get_parent()
	radio = CarRadio.new()
	add_child(radio)
	fix = CarFix.new()
	add_child(fix)
	fix.setup(car)
	fix.fixed.connect(_stall_over)
	var a := OS.get_cmdline_user_args()
	if "--car-trouble" in a and a.find("--car-trouble") + 1 < a.size():
		_force = a[a.find("--car-trouble") + 1]
	horn = _horn_player("horn")
	_horn_end = _horn_player("horn_end")
	var st := horn.stream.duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = roundi(HORN_LOOP * st.mix_rate)
	st.loop_end = roundi(st.get_length() * st.mix_rate)
	horn.stream = st
	var spare := Usable.new()
	spare.radius = 3.4
	spare.priority = 2
	spare.label = func(): return _fix_label("flat", "Hold E: change tyre") if flat >= 0 and not car.driving and not GameState.ui_open else ""
	spare.used.connect(func(_p): start_fix("flat"))
	car.add_child.call_deferred(spare)
	_spare = spare   # it covers the flat wheel (start_flat)


func _horn_player(n: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sfx/car/%s.wav" % n)
	p.bus = "SFX"
	p.unit_size = 14.0
	p.max_db = 0.0
	p.position = Vector3(0, 0.88, -1.8)   # behind the grille
	car.add_child.call_deferred(p)
	return p


func _note(t: String) -> void:
	get_tree().call_group("hud", "note", t)


static func _night() -> bool:
	return NightClock.sky_hour() >= 19.4 or NightClock.sky_hour() < 7.0


func _may(chance: float, kind: String) -> bool:
	if _force == kind:
		_force = ""
		return true
	if Wake.on():   # no trouble on your very first drive
		return false
	return not GameState._scratch and randf() < chance


# --- getting in ---------------------------------------------------------------------------------------------------

## The driver's door, once a night after dark: true while it holds (the first E only rocks it).
func door_stuck() -> bool:
	var n := GameState.n
	if not n.has("carDoor"):
		if not (_night() or _force == "door"):
			return false
		n["carDoor"] = "stuck" if _may(DOOR_CHANCE, "door") else "fine"
	match n.carDoor:
		"stuck":
			n.carDoor = "jolted"
			_jolt()
			_note("The door's frozen shut.")
			return true
		"jolted":
			Sfx.play("door_frost", car.global_position + Vector3.UP, 0.75)
			n.carDoor = "fine"
			_note("The door's free.")
	return false


func _jolt() -> void:
	var d: Node3D = car._door
	Sfx.play("thud", car.global_position, 0.8, 0.8)
	if d:
		var tw := create_tween()
		tw.tween_property(d, "rotation:y", -0.05, 0.06)
		tw.tween_property(d, "rotation:y", 0.0, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


var _from_town := false   ## she was last got into in town


## Called as the keeper gets in: a stall at night, maybe, and maybe a flat somewhere down the road.
func on_get_in() -> void:
	_from_town = _from_town or TaxiCall.in_town(car.get_parent().get_node_or_null("World"), car.global_position)
	if Wake.on() and not Wake.did("engine"):   # the first night she has stood too long: town waits until you have put her right (tutorial_steps.gd)
		if not stalled:
			start_stall()
	elif not stalled and not GameState.n.get("carStalled", false) and (_night() or _force == "stall") and _may(STALL_CHANCE, "stall"):
		start_stall()
	if flat < 0 and _flat_in < 0.0:
		if _force == "flat":
			_force = ""
			_flat_in = 4.0
		elif _may(FLAT_CHANCE, "flat"):
			_flat_in = randf_range(FLAT_AFTER.x, FLAT_AFTER.y)
	if radio.station > 0:   # the station you left it on, live again
		Sfx.radio(-1)
		radio.tune(radio.station)
	_refresh()


## Out of the car: the radio goes quiet and the night's music comes back.
func on_get_out() -> void:
	var inn := car.get_parent().get_node_or_null("Inn") as Node3D
	if _from_town and inn and inn.global_position.distance_to(car.global_position) < 70.0:
		_from_town = false
		GameState.g.droveHome = true   # the taxi home can be called from now on (taxi_home.gd)
	radio.off()
	Sfx.radio_off = false


func _refresh() -> void:
	car.drive_k = 0.0 if stalled else (FLAT_PULL if flat >= 0 else 1.0)


# --- the stall ----------------------------------------------------------------------------------------------------

func start_stall() -> void:
	stalled = true
	GameState.n["carStalled"] = true   # once a night
	fix.break_down()
	_cranks = 0
	_refresh()
	_crank_t = 0.0
	if car.driving:   # you hear it try, and give up, before you touch anything
		_crank()
	_note("Engine won't catch. Hold W to crank.")


## What the hood says while the engine needs help (CarParts asks before its own open and shut).
func hood_label() -> String:
	return "E: repair" if stalled and not fix.on else ""


## E on the hood while she's stalled: up it goes and the fix begins (true: CarParts does nothing else).
func hood_use() -> bool:
	if fix.on:
		return true
	if not stalled:
		return false
	var p: Node3D = get_tree().get_first_node_in_group("player")
	if p:
		car.parts.set_hood(true)
		fix.start(p)
	return true


func _stall_over() -> void:
	stalled = false
	Wake.finish("engine")
	car._engine_on = 0.01   # the engine bed starts with it
	if not fix.on:   # CarFix shuts it by hand
		car.parts.set_hood(false)
	_note("She's running. Hop in.")
	_refresh()


func _crank() -> void:
	_crank_t = CRANK_T
	Sfx.play("stall_crank", car.global_position + Vector3.UP, 1.0, randf_range(0.97, 1.03))
	car.rpm = 0.25


func _cranking(dt: float) -> void:
	_crank_t -= dt
	if Input.is_action_pressed("forward") and _crank_t <= 0.0:
		_cranks += 1
		_crank()
		if _cranks == 3:
			_note("No luck. Check under the hood.")


# --- the flat -----------------------------------------------------------------------------------------------------

func start_flat(i := -1) -> void:
	if flat >= 0:
		return
	flat = randi() % 4 if i < 0 else i
	_flat_in = -1.0
	var w: VehicleWheel3D = car._wheels[flat]
	_flat_keep = {"r": w.wheel_radius}
	_spare.cover(car, AABB(car._mounts[flat] - Vector3(0.22, 0.45, 0.45), Vector3(0.44, 0.9, 0.9)))
	w.wheel_radius = FLAT_RADIUS   # its grip: drive_car's _surfaces takes FLAT_SLIP off it while flat
	_refresh()
	Sfx.play("thud", w.global_position, 1.0, 0.7)
	_note("Flat tyre. The spare's under the bed.")


func _thump(dt: float) -> void:
	var w: VehicleWheel3D = car._wheels[flat]
	_turn += absf(w.get_rpm()) / 60.0 * dt
	if _turn >= 1.0:
		_turn = 0.0
		Sfx.play("thud", w.global_position, 0.35, randf_range(0.85, 1.0))


# --- fixing: hold E ------------------------------------------------------------------------------------------------

func _fix_label(kind: String, t: String) -> String:
	return "Hold E: keep going (%d%%)" % int(100.0 * _fix_t / FIX_T) if fixing == kind else t


func start_fix(kind: String) -> void:
	if fixing != "" or car.driving or flat < 0:
		return
	if not Usable.held():
		_note("Hold E or left click to fix it.")
		return
	fixing = kind
	_fix_t = 0.0
	_fix_snd = 0.0


func _fix(dt: float) -> void:
	var p: Node3D = car.player if car.player else get_tree().get_first_node_in_group("player")   # whoever last drove her
	if not Usable.held() or car.driving or GameState.ui_open or p == null or p.global_position.distance_to(car.global_position) > 4.5:
		fixing = ""
		return
	_fix_snd -= dt
	if _fix_snd <= 0.0:
		_fix_snd = 0.8
		Sfx.play("wrench", car.global_position, 0.7, randf_range(0.9, 1.15))
	_fix_t += dt
	if _fix_t < FIX_T:
		return
	var w: VehicleWheel3D = car._wheels[flat]
	w.wheel_radius = _flat_keep.r
	_spare.boxes.clear()
	flat = -1
	Sfx.play("thud", w.global_position, 0.6, 1.1)
	_note("Spare's on.")
	fixing = ""
	_refresh()


# --- horn, radio, rattles -----------------------------------------------------------------------------------------

## H went down: the horn sounds until it comes up again (_process), a short toot at the least.
func honk() -> void:
	honks += 1
	_horn_t = 0.0
	_horn_end.stop()
	horn.play()
	get_tree().call_group("road_wildlife", "scare", car.global_position)
	get_tree().call_group("road_traffic", "scare", car.global_position)   # an oncoming car toots back
	get_tree().call_group("townfolk_life", "honked", car.global_position)   # heads turn in town


## R or the wheel in the car: the next station (Shift+R or the wheel back the one before), through off, with a crackle of static between them. Any
## station, or off, takes over from the night's music until you get out.
func next_station(step := 1) -> String:
	Sfx.play("static", car.global_position, 0.6)
	Sfx.radio(-1)
	radio.tune(radio.station + step)
	return "Radio off" if radio.station == 0 else ("Tape: " + CarRadio.TAPE.name if radio.is_tape() else "Radio: " + CarRadio.STATIONS[radio.station - 1].name)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:   # hold: a mitten off the wheel to wipe the mist
		car.cockpit.wiping = e.pressed and car.driving and not car._blend and not GameState.ui_open
		return
	if car.driving and not GameState.ui_open and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		next_station(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if not car.driving or GameState.ui_open or not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.physical_keycode == KEY_H:
		get_viewport().set_input_as_handled()
		honk()
	elif e.physical_keycode == KEY_K:
		get_viewport().set_input_as_handled()
		HudCarKeys.toggle()
	elif e.physical_keycode == KEY_Q:
		get_viewport().set_input_as_handled()
		car.parts.toggle_wipers()
	elif e.physical_keycode == KEY_R:
		get_viewport().set_input_as_handled()
		next_station(-1 if e.shift_pressed else 1)
	elif e.physical_keycode == KEY_F:
		get_viewport().set_input_as_handled()
		car.lamps.toggle_headlights()
	elif e.physical_keycode == KEY_Z or e.physical_keycode == KEY_C:
		get_viewport().set_input_as_handled()
		car.lamps.indicate(-1 if e.physical_keycode == KEY_Z else 1)
	elif e.physical_keycode == KEY_G and not car._blend:
		get_viewport().set_input_as_handled()
		car.window.toggle()
	elif e.physical_keycode == KEY_L:   # the cabin light, as in a real car: stays on until switched off
		get_viewport().set_input_as_handled()
		car.cockpit.dome_on = not car.cockpit.dome_on
		Sfx.play("dash_switch", null, 0.8, 1.12)


var _rub_in := 0.0


func _process(dt: float) -> void:
	if car.driving and car.cockpit.wiping:
		_rub_in -= dt
		if _rub_in <= 0.0:
			_rub_in = 0.9
			Sfx.play("mitten_wipe", null, 0.8, randf_range(0.95, 1.05))
	else:
		_rub_in = 0.0
	if fixing != "":
		_fix(dt)
	if not horn.playing:
		return
	_horn_t += dt
	if _horn_t >= HORN_MIN and not (Keys.held(KEY_H) and car.driving and not GameState.ui_open):
		horn.stop()
		_horn_end.play()


func _physics_process(dt: float) -> void:
	if dt <= 0.0:
		return
	var v := car.linear_velocity
	var acc := car.global_basis.inverse() * ((v - _last_v) / dt)
	_last_v = v
	_bump_t -= dt
	if not car.driving:
		return
	if stalled:
		_cranking(dt)
	if _flat_in > 0.0 and absf(car.forward_speed()) > 2.0:
		_flat_in -= dt
		if _flat_in <= 0.0:
			start_flat()
	if flat >= 0:
		_thump(dt)
	var spd := absf(car.forward_speed())
	if absf(acc.y) > 9.0 and _bump_t <= 0.0 and spd > 2.0:   # a jolt through the springs
		_bump_t = 1.2
		Sfx.play("dash_bump", null, clampf(absf(acc.y) / 20.0, 0.4, 0.95), randf_range(0.9, 1.1))
	_rattle_t -= dt if spd > 7.0 and _bump_t <= 0.0 else 0.0
	if _rattle_t <= 0.0 and _bump_t <= 0.0:
		_rattle_t = randf_range(8.0, 20.0)
		Sfx.play("rattle", car.global_position, 0.45, randf_range(0.9, 1.1))
