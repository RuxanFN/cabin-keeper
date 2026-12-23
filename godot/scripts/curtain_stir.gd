class_name CurtainStir
extends Node
## The inn's curtains stir in the draught when the front door opens (and a little when it shuts): a damped spring pushed by the
## door's swing, written to shaders/curtain.gdshader's `draught`. Swaps Curtain/CurtainD under `root` for that shader.

var door: DoorSwing
var mats: Array[ShaderMaterial] = []
var draught := 0.0   ## the spring's position (-1..1) and speed
var _v := 0.0
var _last := 0.0


func _init(root: Node3D = null, d: DoorSwing = null) -> void:
	door = d
	if root == null:
		return
	var by := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null or not mat.resource_name in ["Curtain", "CurtainD"]:
				continue
			if not by.has(mat):
				var s := ShaderMaterial.new()
				s.shader = load("res://shaders/curtain.gdshader")
				s.set_shader_parameter("base_color", mat.albedo_color)
				s.set_shader_parameter("tone", mat.albedo_texture)
				s.set_shader_parameter("relief", mat.normal_texture)
				by[mat] = s
				mats.append(s)
			m.set_surface_override_material(i, by[mat])


func _ready() -> void:
	if door:
		_last = door.hinge.rotation.y


func _process(dt: float) -> void:
	if door:
		var o := door.hinge.rotation.y
		_v += (o - _last) * 9.0   # opening pushes air in, closing pulls a little back
		_last = o
	_v += (-draught * 38.0 - _v * 3.2) * dt
	draught = clampf(draught + _v * dt, -1.0, 1.0)
	for m in mats:
		m.set_shader_parameter("draught", draught)
		m.set_shader_parameter("flutter", clampf(absf(draught) * 3.0 + absf(_v) * .2, 0.0, 1.0))
