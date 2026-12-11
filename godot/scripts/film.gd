class_name Film
extends CanvasLayer
## 1.0's film pass over the whole 3D view (shaders/film.gdshader): grain, vignette, amber shadows, cold tint, a black lift.
## Under the HUD (layer -1 draws above the 3D, below layer 0). uWarm and uCold follow 1.0's frame loop: warmer by the fire,
## colder as the keeper's body temperature drops, a little cold and less amber outdoors. NightSky adds one (port PR 23).
## The css `#vignette` over the canvas in 1.0 is the second, softer ring in the same shader's vignette amount.

var _mat := ShaderMaterial.new()
var _warm := 0.6
var _cold := 0.0
var _frost := 0.0
var _dof := 0.0
var _attr: CameraAttributesPractical   ## the world's depth of field: the far scene softens while a panel is up


func _ready() -> void:
	layer = -1
	process_mode = Node.PROCESS_MODE_ALWAYS   # the pause menu stops the tree; its blur still eases in
	_mat.shader = load("res://shaders/film.gdshader")
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = _mat
	add_child(r)


func _process(dt: float) -> void:
	var n: Dictionary = GameState.n
	var cam := get_viewport().get_camera_3d()
	var outside := cam != null and Fire.outside_at(cam.global_position.x, cam.global_position.z)
	var cold := clampf((45.0 - float(n.get("body", 75.0))) / 45.0, 0.0, 1.0) if not n.is_empty() else 0.0
	var k := 1.0 - pow(0.1, dt)
	_cold = lerpf(_cold, cold * 0.8 + (0.22 if outside else 0.0), k)
	_warm = lerpf(_warm, 0.25 if outside else 0.45 + float(n.get("fire", 70.0)) / 100.0 * 0.35, k)
	# frost creeps in from the edges outside on a cold night and as the keeper chills; it melts quicker than it grows
	var sky := get_parent() as NightSky
	var night := 1.0 - smoothstep(-0.15, 0.12, sky.sun_dir.y) if sky else 1.0
	var frost := (0.3 * night + 0.1 if outside else 0.0) + cold * 0.5 if not (sky and sky.on_title) else 0.0
	_frost = move_toward(_frost, clampf(frost, 0.0, 1.0), dt * (0.04 if frost > _frost else 0.25))
	_mat.set_shader_parameter("uFrost", _frost)
	_mat.set_shader_parameter("uNight", night)
	_mat.set_shader_parameter("uDusk", maxf(sky.gold, clampf(1.0 - absf(sky.sun_dir.y - 0.02) * 6.0, 0.0, 1.0)) if sky else 0.0)
	_depth_of_field(dt, sky != null and sky.on_title)
	_mat.set_shader_parameter("uCold", _cold)
	_mat.set_shader_parameter("uWarm", _warm)
	_mat.set_shader_parameter("uTime", Time.get_ticks_msec() / 1000.0)
	_mat.set_shader_parameter("uRes", Vector2(get_viewport().get_visible_rect().size))


## While a panel is up (notebook, shop, pause, a talk), the world past a few metres softens so the cream UI reads.
func _depth_of_field(dt: float, title: bool) -> void:
	if _attr == null:
		var we := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		if we.is_empty():
			return
		var w := we[0] as WorldEnvironment
		if w.camera_attributes == null:
			w.camera_attributes = CameraAttributesPractical.new()
		_attr = w.camera_attributes as CameraAttributesPractical
		if _attr == null:
			return
		_attr.dof_blur_far_distance = 3.5
		_attr.dof_blur_far_transition = 5.0
	_dof = move_toward(_dof, 1.0 if GameState.ui_open and not title else 0.0, dt * 3.0)
	_attr.dof_blur_far_enabled = _dof > 0.001
	_attr.dof_blur_amount = 0.09 * _dof
