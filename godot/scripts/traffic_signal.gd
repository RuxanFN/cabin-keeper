extends Node3D
class_name TrafficSignal
## A traffic light at Main Street's junction with Square Street (town_map.py places them, town.gd stands them up): the
## model's LensRed/LensAmber/LensGreen materials light in turn. Every signal runs off the same clock, so the two groups take
## turns: group 0 (Main Street) is green while group 1 (round the square) is red, with an amber and a moment of all red
## between, as at a real junction.

const CYCLE := 28.0                     ## s for both groups' turns
const GREEN := 10.0                     ## s of green in a turn, then AMBER, then red for the rest
const AMBER := 3.0
const COLOURS := {"Red": Color(1.0, 0.16, 0.1), "Amber": Color(1.0, 0.62, 0.12), "Green": Color(0.2, 1.0, 0.45)}

@export var group := 0
var _lenses := {}                       ## colour name -> [MeshInstance3D, surface]
var _lit := ""
static var _mats := {}                  ## "Red_on" / "Red_off" -> the shared material


## Which lens is lit for `g` at time `t` (s): green from the group's turn start, amber after it, red the rest.
static func phase(g: int, t: float) -> String:
	var u := fposmod(t - g * CYCLE * 0.5, CYCLE)
	return "Green" if u < GREEN else "Amber" if u < GREEN + AMBER else "Red"


func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			for k in COLOURS:
				if mi.mesh.surface_get_material(i).resource_name.begins_with("Lens" + k):
					_lenses[k] = [mi, i]
	_show(phase(group, _now()))


func _process(_dt: float) -> void:
	var p := phase(group, _now())
	if p != _lit:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) < 12.0:
			Sfx.play("signal_click", global_position + Vector3.UP * 3.0, 1.0, 1.0, "SFX", 2.0)
		_show(p)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _show(p: String) -> void:
	_lit = p
	for k in _lenses:
		var m := _mat(k, k == p)
		(_lenses[k][0] as MeshInstance3D).set_surface_override_material(_lenses[k][1], m)


static func _mat(k: String, on: bool) -> StandardMaterial3D:
	var key := "%s_%s" % [k, "on" if on else "off"]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		var c: Color = COLOURS[k]
		m.albedo_color = c if on else c.darkened(0.78)
		m.roughness = 0.2
		m.emission_enabled = on
		m.emission = c
		m.emission_energy_multiplier = 3.0
		_mats[key] = m
	return _mats[key]
