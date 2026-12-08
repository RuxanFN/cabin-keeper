class_name CarTrip
extends Node
## The keeper's car's personality (PR 147), a child of drive_car made in its `_ready`: the horn (H, which also stops the
## road's animals in their tracks), rattles over bumps and at speed, a door that freezes shut now and then at night, the
## radio (R and Shift+R, car_radio.gd), the wipers by hand (Q, car_parts.gd), and breakdowns: a stall (fixed under the hood) and a flat (fixed at the spare on the back), each with a
## little timing bar. Breakdowns never happen in check, parity or screenshot runs; `-- --car-trouble flat|stall|door`
## forces one to try it out.

const STALL_CHANCE := 0.12      ## on getting in at night
const FLAT_CHANCE := 0.10       ## per drive, after FLAT_AFTER seconds of driving
const FLAT_AFTER := Vector2(25, 70)
const DOOR_CHANCE := 0.35       ## once a night, at night
const FLAT_RADIUS := 0.33
const FLAT_SLIP := 0.6
const FLAT_PULL := 0.65
const STALL_HITS := 3
const FLAT_HITS := 4
const SPARE_AT := Vector3(0, 0.78, 2.02)   ## car-local, the spare on the back

var car: VehicleBody3D
var stalled := false
var flat := -1                  ## the wheel that is flat, or -1
var radio: CarRadio             ## the stations (car_radio.gd)
var radio_i: int:               ## 0 off, else the station on the dial
	get: return radio.station if radio else 0
var honks := 0
var bar: Control                ## the timing bar while a fix is under way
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
	var a := OS.get_cmdline_user_args()
	if "--car-trouble" in a and a.find("--car-trouble") + 1 < a.size():
		_force = a[a.find("--car-trouble") + 1]
	var spare := Usable.new()
	spare.position = SPARE_AT
	spare.radius = 1.5
	spare.pick_radius = 0.4
	spare.label = func(): return "E: change the flat" if flat >= 0 and not car.driving and bar == null and not GameState.ui_open else ""
	spare.used.connect(func(_p): fix_flat())
	car.add_child.call_deferred(spare)


func _note(t: String) -> void:
	get_tree().call_group("hud", "note", t)


static func _night() -> bool:
	return NightClock.sky_hour() >= 19.4


func _may(chance: float, kind: String) -> bool:
	if _force == kind:
		_force = ""
		return true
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
			_note("The door's frozen to the frame. It won't budge.")
			return true
		"jolted":
			n.carDoor = "fine"
			_note("A hip-check, and it gives with a crack of ice.")
	return false


func _jolt() -> void:
	var d: Node3D = car._door
	Sfx.play("thud", car.global_position, 0.8, 0.8)
	if d:
		var tw := create_tween()
		tw.tween_property(d, "rotation:y", -0.05, 0.06)
		tw.tween_property(d, "rotation:y", 0.0, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Called as the keeper gets in: a stall at night, maybe, and maybe a flat somewhere down the road.
func on_get_in() -> void:
	if not stalled and (_night() or _force == "stall") and _may(STALL_CHANCE, "stall"):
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
	radio.stop()
	Sfx.radio_off = false


func _refresh() -> void:
	car.drive_k = 0.0 if stalled else (FLAT_PULL if flat >= 0 else 1.0)


# --- the stall ----------------------------------------------------------------------------------------------------

func start_stall() -> void:
	stalled = true
	_cranks = 0
	_refresh()
	_note("The engine coughs and won't catch. Hold W to crank it.")


## What the hood says while the engine needs help (CarParts asks before its own open and shut).
func hood_label() -> String:
	if stalled and car.parts.hood_open and bar == null:
		return "E: coax the engine"
	return ""


## E on the hood: true when it started the fix instead of shutting the hood.
func hood_use() -> bool:
	if not (stalled and car.parts.hood_open) or bar != null:
		return false
	_open_bar("CRANK", STALL_HITS, "crank", func():
		stalled = false
		_refresh()
		Sfx.play("catch", car.global_position, 1.0)
		car._engine_on = 0.01   # the engine bed starts with it
		_note("It catches! The engine purrs again. Shut the hood and off you go."))
	return true


func _cranking(dt: float) -> void:
	_crank_t -= dt
	if Input.is_action_pressed("forward") and _crank_t <= 0.0:
		_crank_t = 1.1
		_cranks += 1
		Sfx.play("crank", car.global_position, 0.9, randf_range(0.92, 1.05))
		car.rpm = 0.25
		if _cranks == 3:
			_note("Nothing. Get out and have a look under the hood.")


# --- the flat -----------------------------------------------------------------------------------------------------

func start_flat(i := -1) -> void:
	if flat >= 0:
		return
	flat = randi() % 4 if i < 0 else i
	_flat_in = -1.0
	var w: VehicleWheel3D = car._wheels[flat]
	_flat_keep = {"r": w.wheel_radius, "slip": w.wheel_friction_slip}
	w.wheel_radius = FLAT_RADIUS
	w.wheel_friction_slip *= FLAT_SLIP
	_refresh()
	Sfx.play("thud", w.global_position, 1.0, 0.7)
	_note("Thump, thump, thump... a flat tyre. The spare's on the back.")


func fix_flat() -> void:
	if flat < 0 or bar != null or car.driving:
		return
	_open_bar("LUG NUT", FLAT_HITS, "wrench", func():
		var w: VehicleWheel3D = car._wheels[flat]
		w.wheel_radius = _flat_keep.r
		w.wheel_friction_slip = _flat_keep.slip
		flat = -1
		_refresh()
		Sfx.play("thud", w.global_position, 0.6, 1.1)
		_note("Spare's on. Good as new, nearly."))


func _thump(dt: float) -> void:
	var w: VehicleWheel3D = car._wheels[flat]
	_turn += absf(w.get_rpm()) / 60.0 * dt
	if _turn >= 1.0:
		_turn = 0.0
		Sfx.play("thud", w.global_position, 0.35, randf_range(0.85, 1.0))


# --- the timing bar -----------------------------------------------------------------------------------------------

func _open_bar(what: String, hits: int, sound: String, done: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var b := FixBar.new()
	b.what = what
	b.hits = hits
	b.sound = sound
	b.at = car.global_position
	b.done.connect(func():
		layer.queue_free()
		bar = null
		GameState.ui_open = false
		done.call())
	b.cancelled.connect(func():
		layer.queue_free()
		bar = null
		GameState.ui_open = false)
	layer.add_child(b)
	bar = b
	GameState.ui_open = true


## A small cream and gold bar at the bottom centre: a marker slides to and fro, E inside the gold notch counts.
class FixBar extends Control:
	signal done
	signal cancelled
	const W := 280.0
	const H := 14.0
	var what := ""
	var hits := 3
	var sound := ""
	var at := Vector3.ZERO
	var got := 0
	var t := 0.0
	var speed := 0.9
	var zone := Vector2(0.4, 0.58)
	var flash := 0.0
	var _label: Label

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		custom_minimum_size = Vector2(W, 60)
		position = Vector2(-W / 2.0, -150)
		_label = UiStyle.label(UiStyle.PIXEL, 13, UiStyle.CREAM, 0.1)
		_label.position = Vector2(0, 0)
		_label.size = Vector2(W, 18)
		add_child(_label)
		var k := UiStyle.kbd("E")
		k.position = Vector2(W + 10, 22)
		add_child(k)
		_new_zone()

	func _new_zone() -> void:
		var c := randf_range(0.2, 0.8)
		var hw := 0.09 - 0.008 * got
		zone = Vector2(c - hw, c + hw)
		_label.text = "%s  %d/%d" % [what, got, hits]

	func pos() -> float:
		return 1.0 - absf(1.0 - fposmod(t * speed, 2.0))   # ping-pong 0..1

	func _process(dt: float) -> void:
		t += dt
		flash = maxf(0.0, flash - dt * 3.0)
		queue_redraw()

	func press() -> bool:
		var p := pos()
		var ok := p >= zone.x and p <= zone.y
		if ok:
			got += 1
			flash = 1.0
			Sfx.play(sound, at, 0.9, randf_range(0.95, 1.05))
			speed += 0.12
		else:
			Sfx.play("knock", at, 0.5, 0.7)
		if got >= hits:
			done.emit()
		else:
			_new_zone()
		return ok

	func _input(e: InputEvent) -> void:
		if e.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			press()
		elif e.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			cancelled.emit()

	func _draw() -> void:
		var r := Rect2(0, 26, W, H)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiStyle.BAR, 0.82)
		sb.border_color = Color(UiStyle.CREAM, 0.35)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(7)
		sb.shadow_color = Color(0.08, 0.04, 0.02, 0.4)
		sb.shadow_size = 6
		draw_style_box(sb, r)
		var z := Rect2(r.position.x + zone.x * W, r.position.y + 2, (zone.y - zone.x) * W, H - 4)
		draw_rect(z, Color(UiStyle.GOLD, 0.75 + 0.25 * flash))
		var x := r.position.x + pos() * W
		draw_rect(Rect2(x - 2, r.position.y - 5, 4, H + 10), Color(UiStyle.BAR, 0.9))
		draw_rect(Rect2(x - 1, r.position.y - 4, 2, H + 8), UiStyle.CREAM)


# --- horn, radio, rattles -----------------------------------------------------------------------------------------

func honk() -> void:
	honks += 1
	Sfx.play("honk", car.global_position, 1.0, randf_range(0.97, 1.03), "SFX", 14.0)
	get_tree().call_group("road_wildlife", "scare", car.global_position)


## R in the car: the next station (Shift+R the one before), through off, with a crackle of static between them. Any
## station, or off, takes over from the night's music until you get out.
func next_station(step := 1) -> String:
	Sfx.play("static", car.global_position, 0.6)
	Sfx.radio(-1)
	radio.tune(radio.station + step)
	return "Radio off" if radio.station == 0 else "Radio: " + CarRadio.STATIONS[radio.station - 1].name


func _unhandled_input(e: InputEvent) -> void:
	if not car.driving or GameState.ui_open or not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.physical_keycode == KEY_H:
		get_viewport().set_input_as_handled()
		honk()
	elif e.physical_keycode == KEY_Q:
		get_viewport().set_input_as_handled()
		car.parts.toggle_wipers()
	elif e.physical_keycode == KEY_R:
		get_viewport().set_input_as_handled()
		next_station(-1 if e.shift_pressed else 1)
	elif e.physical_keycode == KEY_L:   # the cabin light, as in a real car: stays on until switched off
		get_viewport().set_input_as_handled()
		car.cockpit.dome_on = not car.cockpit.dome_on
		Sfx.play("tick", car.global_position, 0.5, 1.4)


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
		Sfx.play("rattle", car.global_position, clampf(absf(acc.y) / 20.0, 0.4, 1.0), randf_range(0.9, 1.1))
	_rattle_t -= dt if spd > 7.0 else 0.0
	if _rattle_t <= 0.0:
		_rattle_t = randf_range(8.0, 20.0)
		Sfx.play("rattle", car.global_position, 0.45, randf_range(0.9, 1.1))
