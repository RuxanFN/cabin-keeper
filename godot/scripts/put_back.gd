class_name PutBack
extends Node3D
## Where a tool goes back (Christian, 2027-01-02): while you hold it, its own shape glows faintly in its place, and once its work is done the little snowy
## pointer of the first night's list (helper_list.gd) bobs over it. For the broom (wake.gd) and the shovel (tool_spots.gd).

const NEAR := 1.7   ## m: so close its own prompt is enough

var _held: Callable
var _done: Callable
var _point := Sprite3D.new()
var _top := Vector3.ZERO
var _t := 0.0


## `tool`: the one standing there, hidden while you have it. `held`: it is in your hand now. `done`: there is nothing left to do with it.
func _init(tool: Node3D, held: Callable, done: Callable) -> void:
	_held = held
	_done = done
	visible = false
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/put_back.gdshader")
	var shape := tool.duplicate() as Node3D
	shape.visible = true
	add_child(shape)
	for m: MeshInstance3D in shape.find_children("*", "MeshInstance3D", true, false):
		m.material_override = glow
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var box := Hands._rel(m, null) * m.get_aabb()
		if box.end.y > _top.y:
			_top = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	_point.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_point.fixed_size = true
	_point.no_depth_test = true
	_point.shaded = false
	_point.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_point.render_priority = 2
	add_child(_point)


static func in_hand(tool: String) -> bool:
	var p := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player")
	return p != null and p.get("hands") != null and p.hands.held_key_now() == tool


func _process(dt: float) -> void:
	visible = _held.call()
	if not visible:
		return
	_t += dt
	var cam := get_viewport().get_camera_3d()
	_point.visible = cam != null and _done.call() and cam.global_position.distance_to(to_global(_top)) > NEAR
	if not _point.visible:
		return
	if _point.texture == null:
		_point.texture = PixelUi.plain("helper_here")
	_point.pixel_size = PixelUi.px() * 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / get_viewport().get_visible_rect().size.y   # as large as on the list's own layer
	_point.position = _top + Vector3.UP * (0.22 + 0.04 * sin(_t * 4.0))
