class_name CarBrush
extends Node
## The snow brush clipped inside the car's tail door (build_car.py `SnowBrush` on the `Gate`), a child of drive_car. Open
## the trunk and E takes it (a carried thing, `n.brush`: Hands holds a copy of the model by its foam grip). Hold E or left click
## on the car to sweep: the snow on the roof, hood, wings and bumpers (meshes with the material 'Snow') goes where the brush
## passes, through a top-down map in car-local x/z (car_snow.gdshader), and so does the snow on any pane of glass it
## crosses (CarParts.brush_glass). E at the open door clips it back. The swept map is the night's: a new night's snow
## covers the car again.

const BOX := Vector4(-1.0, -2.3, 2.0, 4.6)   ## car-local x0, z0, width, depth the map covers
const RES := Vector2i(80, 184)               ## 2.5 cm cells
const SWEEP := "Hold E: brush the snow off"
const REACH := 2.4                           ## m from the eye
const R := 0.13                              ## m, half the brush head's sweep
const SHADER := preload("res://shaders/car_snow.gdshader")

var car: VehicleBody3D
var map := PackedFloat32Array()   ## 1 deep, 0 swept
var brushing := false
var swept := 0                    ## cells swept, for the check
var _img: Image
var _tex: ImageTexture
var _dirty := false
var _model_brush: Node3D          ## the one on the door
var _held_pivot: Node3D
var _t := 0.0
var _last := Vector3.INF
var _night := -1
var _snow_mats: Array[ShaderMaterial] = []


func _ready() -> void:
	car = get_parent()
	var model: Node3D = car.get_node("Model")
	map.resize(RES.x * RES.y)
	map.fill(1.0)
	_img = Image.create_empty(RES.x, RES.y, false, Image.FORMAT_RF)
	_img.set_data(RES.x, RES.y, false, Image.FORMAT_RF, map.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	var inv := car.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null or src.resource_name != "Snow":
				continue
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("albedo", SnowLook.SNOW)
			m.set_shader_parameter("roughness", src.roughness)
			m.set_shader_parameter("brushed", _tex)
			m.set_shader_parameter("box", BOX)
			m.set_shader_parameter("to_car", Projection(inv * mi.global_transform))
			mi.set_surface_override_material(s, m)
			_snow_mats.append(m)
	_model_brush = model.find_child("SnowBrush")
	if _model_brush:
		var u := Usable.new()
		u.radius = 3.4
		u.priority = 1
		u.label = _label
		u.used.connect(func(_p): _take_or_clip())
		car.add_child.call_deferred(u)   # this is a plain Node: under it the prompt would sit at the world's origin
		u.cover(car, AABB(Vector3(-0.27, 0.52, 1.62), Vector3(0.62, 0.33, 0.14)), _model_brush)
	Hands.carried["brush"] = {"has": func(): return GameState.n.get("brush", false) == true, "build": _build_held, "name": "Snow brush"}


func _label() -> String:
	if car.driving or GameState.ui_open or car.trunk == null or not car.trunk.open:
		return ""
	if GameState.n.get("brush", false):
		return "E: clip the brush back" if _holding() else ""
	return "E: take the snow brush"


## In your hands: the cabin and the hood offer sweeping then, not driving or opening.
static func in_hand() -> bool:
	return GameState.n.get("sel") == "brush" and not GameState.n.get("handsFree", false)


func _holding() -> bool:
	return in_hand()


func _take_or_clip() -> void:
	var n := GameState.n
	if n.get("brush", false):
		if not _holding():
			return
		n["brush"] = false
		n["sel"] = null
		n["handsFree"] = true
		Sfx.play("thock", _model_brush.global_position, 0.4, 1.4)
	else:
		n["brush"] = true
		Sfx.play("pickup", _model_brush.global_position, 0.5)
		get_tree().call_group("hud", "note", "The snow brush. Hold E or left click on the car to sweep the snow off.")


## The held brush: a copy of the door's, gripped at the foam with the head out ahead and a little up.
func _build_held(hands: Hands) -> Node3D:
	if _model_brush == null:
		return null
	var g := Node3D.new()
	var pivot := Node3D.new()
	pivot.name = "pivot"
	g.add_child(pivot)
	var b := _model_brush.duplicate() as Node3D
	b.visible = true   # the door's copy is hidden while you hold it
	b.transform = Transform3D((Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, PI / 2.0)).scaled(Vector3.ONE * 0.8), Vector3(0, -0.12, 0))   # held like the axe: handle up from the fist, the head on top, bristles ahead
	pivot.rotation.x = -0.55   # tipped forward, the bristles out ahead
	pivot.add_child(b)
	var spec := hands._seat_spec(g, pivot, {"part": "BrushGrip", "toward": "BrushHead", "at": 0.5})
	var arm := hands._make_arm(spec, false) if not spec.is_empty() else null
	if arm:
		pivot.add_child(arm)
	_held_pivot = pivot
	return g


func _process(dt: float) -> void:
	if _model_brush:
		_model_brush.visible = not GameState.n.get("brush", false)
	var night := int(GameState.g.get("night", 0))
	if night != _night:   # a new night's snow covers the car again
		_night = night
		map.fill(1.0)
		_dirty = true
	brushing = false
	if _holding() and not car.driving and not GameState.ui_open and Usable.tool_held(get_tree()):
		_sweep()
	if not brushing:
		_last = Vector3.INF
	if is_instance_valid(_held_pivot):   # strokes back and forth while sweeping, still otherwise
		_t += dt * (11.0 if brushing else 0.0)
		var k := sin(_t) if brushing else 0.0
		_held_pivot.position = _held_pivot.position.lerp(Vector3(k * 0.07, 0, -absf(k) * 0.03), 1.0 - exp(-14.0 * dt))
		_held_pivot.rotation = _held_pivot.rotation.lerp(Vector3(-0.25 if brushing else 0.0, 0, k * 0.35), 1.0 - exp(-14.0 * dt))
	if _dirty:
		_dirty = false
		_img.set_data(RES.x, RES.y, false, Image.FORMAT_RF, map.to_byte_array())
		_tex.update(_img)


func _sweep() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * REACH)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider != car:
		return
	brushing = true
	GameState.n["clickUsed"] = true   # this press swept: the door or the hood under the crosshair is not used as well
	var p: Vector3 = hit.position
	if _last.distance_to(p) > 0.03:
		Sfx.play("wipe_loop" if randf() < 0.5 else "shovel_rec", p, 0.18, randf_range(1.6, 1.9))
	# the stroke from the last point to this one, so a fast sweep leaves no gaps
	var a := p if _last == Vector3.INF or _last.distance_to(p) > 0.6 else _last
	var steps := maxi(1, int(a.distance_to(p) / (R * 0.5)))
	for i in steps + 1:
		var w := a.lerp(p, float(i) / steps)
		_paint(car.global_transform.affine_inverse() * w)
		car.parts.brush_glass(w, R * 0.8)
	_last = p


func _paint(l: Vector3) -> void:
	var cx := (l.x - BOX.x) / BOX.z * RES.x
	var cy := (l.z - BOX.y) / BOX.w * RES.y
	var rc := R / BOX.z * RES.x
	for y in range(maxi(0, int(cy - rc)), mini(RES.y, int(cy + rc) + 1)):
		for x in range(maxi(0, int(cx - rc)), mini(RES.x, int(cx + rc) + 1)):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / rc
			if d < 1.0:
				var i := y * RES.x + x
				var was := map[i]
				map[i] = maxf(0.0, was - 0.55 * (1.0 - d * d))
				if was > 0.4 and map[i] <= 0.4:
					swept += 1
	_dirty = true


## How much of the car's snow is still on it, 0..1 (the check).
func left() -> float:
	var s := 0.0
	for v in map:
		s += v
	return s / map.size()


func _exit_tree() -> void:
	if Hands.carried.get("brush", {}).get("build") == Callable(self, "_build_held"):
		Hands.carried.erase("brush")   # a static entry bound to a freed node crashed the engine on quit
