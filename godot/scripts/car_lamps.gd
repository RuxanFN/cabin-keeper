class_name CarLamps
extends Node3D
## The keeper's car's switchable lamps, a child of drive_car made in its `_ready`:
##   F       the headlights on and off. They still come on by themselves at dusk, until you switch them yourself;
##           getting out resets that. The blue beam tell-tale between the dials shows they're on.
##   Z / C   the left / right indicator. Press again to cancel; like a real stalk it cancels itself once the wheel has
##           turned that way and come back. The amber lenses front and back (materials IndicatorL/R) blink with a
##           relay's tick-tock, a green arrow either side of the dials (TurnTellL/R) blinks with them, a little amber
##           light flashes on the snow at each corner, and the stalk on the column (TurnStalk) clicks down for left,
##           up for right.

const PERIOD := 0.72             ## s, one on and off (about 83 flashes a minute)
const STALK_TILT := 0.13         ## rad the stalk clicks over
const ARM := 0.25                ## share of full lock the wheel must reach before the stalk can cancel itself
const CANCEL := 0.07             ## ... and how near the middle it comes back to cancel
const AMBER := Color(1.0, 0.58, 0.16)
const CORNERS := [Vector3(-0.73, 0.74, -1.98), Vector3(0.73, 0.74, -1.98), Vector3(-0.86, 0.8, 2.52), Vector3(0.86, 0.8, 2.52)]   ## car-local, front then back

var car: VehicleBody3D
var signal_dir := 0              ## -1 left, 0 off, 1 right
var manual := false              ## the headlights were switched by hand this drive: dusk no longer decides
var blink_on := false
var flashes := 0                 ## for the check
var _t := 0.0
var _armed := false
var _lens := {-1: [], 1: []}     ## the indicator lens materials per side
var _tell := {-1: [], 1: []}     ## the dash arrows
var _beam: Array = []
var _lights: Array[OmniLight3D] = []
var _stalk: Node3D
var _stalk_rest: Basis
var _stalk_a := 0.0


func _ready() -> void:
	car = get_parent()
	var model: Node3D = car.get_node("Model")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null:
				continue
			var key := m.resource_name
			if key in ["IndicatorL", "IndicatorR", "TurnTellL", "TurnTellR", "BeamTell"]:
				m = m.duplicate()
				m.emission_enabled = true
				m.emission_energy_multiplier = 0.0
				mi.set_surface_override_material(s, m)
				var side := -1 if key.ends_with("L") else 1
				if key.begins_with("Indicator"):
					m.emission = AMBER
					_lens[side].append(m)
				elif key.begins_with("TurnTell"):
					m.emission = Color(0.35, 1.0, 0.45)
					_tell[side].append(m)
				else:
					m.emission = Color(0.35, 0.6, 1.0)
					_beam.append(m)
	for c in CORNERS:
		var l := OmniLight3D.new()
		l.light_color = AMBER
		l.omni_range = 1.6
		l.light_energy = 0.0
		l.visible = false   # a lamp at 0 is still worked out for every pixel in its reach, and in the car that is most of the screen (0.4 ms with the other four)
		l.shadow_enabled = false
		l.position = c
		add_child(l)
		_lights.append(l)
	_stalk = model.find_child("TurnStalk")
	if _stalk:
		_stalk_rest = _stalk.basis


## F: the headlights the other way from how they are now, and dusk stops deciding for this drive.
func toggle_headlights() -> void:
	manual = true
	car._set_lights(not car.lights_on)
	Sfx.play("dash_switch", null, 0.86, 0.9)   # the pull switch


## Z or C: that indicator, or off if it was already on.
func indicate(dir: int) -> void:
	signal_dir = 0 if signal_dir == dir else dir
	_armed = false
	_t = 0.0
	blink_on = false
	Sfx.play("dash_switch", null, 0.92)   # the stalk's detent
	if signal_dir != 0:
		_flash(true)
	else:
		_show(false)


func off() -> void:
	signal_dir = 0
	manual = false
	_show(false)


func beam(on: bool) -> void:
	for m in _beam:
		m.emission_energy_multiplier = 2.2 if on else 0.0


func _flash(on: bool) -> void:
	blink_on = on
	if on:
		flashes += 1
	Sfx.play("dash_relay", null, 0.9, 1.08 if on else 0.92)   # tick... tock
	_show(on)


func _show(on: bool) -> void:
	for side in [-1, 1]:
		var lit: bool = on and side == signal_dir
		for m in _lens[side]:
			m.emission_energy_multiplier = 3.2 if lit else 0.0
		for m in _tell[side]:
			m.emission_energy_multiplier = 2.6 if lit else 0.0
	for i in _lights.size():
		_lights[i].light_energy = 0.55 if on and (1 if CORNERS[i].x > 0.0 else -1) == signal_dir else 0.0
		_lights[i].visible = _lights[i].light_energy > 0.0


func _process(dt: float) -> void:
	if _stalk:   # +Z turns the stalk's tip (out to the left of the column) down
		_stalk_a = lerpf(_stalk_a, -signal_dir * STALK_TILT, 1.0 - exp(-30.0 * dt))
		_stalk.basis = _stalk_rest * Basis(Vector3.BACK, _stalk_a)
	if signal_dir == 0:
		return
	_t += dt
	if _t >= PERIOD * 0.5:
		_t -= PERIOD * 0.5
		_flash(not blink_on)
	# the stalk cancels itself: the wheel went round the way you signalled, then came back
	var s: float = car.wheel * -signal_dir   # the wheel, + is left
	if s > ARM:
		_armed = true
	elif _armed and s < CANCEL:
		indicate(signal_dir)

