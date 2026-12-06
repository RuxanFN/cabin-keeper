extends Node3D
## A street lamp (lamp.tscn, streetlight.tscn: the model plus its light): dark by day, it comes on as the sun goes down and its glass glows.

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
	return NightSky.sun_direction(NightClock.sky_hour()).y < ON_BELOW


func _process(_dt: float) -> void:
	var on := int(lit())
	if on == _on:
		return
	_on = on
	_light.visible = on == 1
	for m in _glass:
		m.emission_enabled = on == 1
		m.emission_energy_multiplier = 2.5
