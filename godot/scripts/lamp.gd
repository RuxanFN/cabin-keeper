extends Node3D
## A street lamp (lamp.tscn, streetlight.tscn: the model plus its light): dark by day, it comes on as the sun goes down and its glass glows.

var late := 0.0   ## game hours after the first: Main Street's come on, and go out, one after another (town.gd)
var by_day := 0.0   ## how much of its light it gives by day too (the covered bridge's)
var _t := 9.0     ## s since it came on: it flickers to life
const ON_BELOW := 0.12   ## the sun's height (NightSky.sun_direction(h).y) under which the lamps are lit: about 5:30 PM

@onready var _light: Light3D = $Light
var _energy := 0.0
var _glass: Array[StandardMaterial3D] = []
var _on := -1   ## -1 until the first check, then 0 or 1


func _ready() -> void:
	_energy = _light.light_energy
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name == "LampGlass":
				m = m.duplicate()
				m.emission = Color(1.0, 0.8, 0.55)
				mi.set_surface_override_material(s, m)
				_glass.append(m)
	_process(0.0)


func lit() -> bool:
	return NightSky.sun_direction(NightClock.sky_hour() - late).y < ON_BELOW


## Lit or dark for good, it looks at the hour again in a while: there are about 90 lamps.
func _doze() -> void:
	set_process(false)
	get_tree().create_timer(randf_range(0.2, 0.3)).timeout.connect(set_process.bind(true))


func _process(dt: float) -> void:
	var on := int(lit())
	if _t < 1.1:
		_t += dt
		var k := 1.0 if _t >= 1.1 else (0.15 + 0.85 * float(sin(_t * 31.0) + sin(_t * 47.0) > lerpf(0.9, -1.6, _t / 1.1)))
		_light.light_energy = _energy * k
		for m in _glass:
			m.emission_energy_multiplier = 2.5 * k
	if on == _on:
		if _t >= 1.1:
			_doze()
		return
	_t = 0.0 if on == 1 and _on == 0 else 9.0
	_on = on
	_light.light_energy = _energy * (1.0 if on == 1 else by_day)
	_light.visible = on == 1 or by_day > 0.0
	for m in _glass:
		m.emission_enabled = on == 1
		m.emission_energy_multiplier = 2.5
