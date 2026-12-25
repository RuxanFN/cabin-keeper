extends "res://scripts/shop.gd"
## The Falls Picture House (blender/build_cinema.py, build_cinema_inside.py; shop_cinema.tscn): walk-in like the shops. The bulbs round its marquee
## chase (three sets lit in turn, the models' CinemaBulb0..2), its light falls on the walk, and Snowed In plays on the screen (cinema_film.gdshader).

const FILM := preload("res://shaders/cinema_film.gdshader")
const STEP := 0.16                              ## how long one set of bulbs is the bright one (s)
const BRIGHT := 4.0
const DIM := 0.25
const SCREEN := Vector2(6.6, 3.0)               ## build_cinema_inside.py SW, SZ0, SZ1 and its face
const SCREEN_AT := Vector3(0, 2.6, -15.50)

var _bulbs: Array[StandardMaterial3D] = []      ## this cinema's own copies, in chase order
var _t := 0.0


func _ready() -> void:
	super()
	_bulbs.resize(3)
	for mi: MeshInstance3D in $Model.find_children("*Glow*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var at := src.resource_name.find("CinemaBulb")
			if at < 0:
				continue
			var k := int(src.resource_name.substr(at + 10, 1))
			if _bulbs[k] == null:
				_bulbs[k] = src.duplicate()
			mi.set_surface_override_material(i, _bulbs[k])
	var film := MeshInstance3D.new()
	film.name = "Film"
	var quad := QuadMesh.new()
	quad.size = SCREEN
	film.mesh = quad
	film.position = SCREEN_AT
	var m := ShaderMaterial.new()
	m.shader = FILM
	film.material_override = m
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(film)


func _process(dt: float) -> void:
	_t += dt
	var lit := int(_t / STEP) % 3
	for k in 3:
		_bulbs[k].emission_energy_multiplier = BRIGHT if k == lit else DIM


## For the `east` part of `--inn --check`: three sets of bulbs, one bright at a time, each in its turn, and the film on the screen.
func check() -> String:
	if _bulbs.has(null):
		return "cinema: the marquee has lost a set of bulbs"
	var seen := {}
	for _k in 9:
		_process(STEP)
		var on := range(3).filter(func(k): return _bulbs[k].emission_energy_multiplier == BRIGHT)
		if on.size() != 1:
			return "cinema: %d sets of bulbs bright at once, not 1" % on.size()
		seen[on[0]] = true
	if seen.size() != 3:
		return "cinema: the marquee's bulbs don't chase"
	return "" if has_node("Film") else "cinema: no film on the screen"
