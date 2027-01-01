class_name FishFight
extends Node3D
## What you see of the fight with a hooked fish (fishing.gd does the sums): its shadow under the line, turning and darting, nearer and
## lighter as it tires, and one small bar for how tight the line is. No pad: the rest is the rod, the line and the water.

const LIFT := 0.012        ## m the shadow lies over the water, under the ice's top
const LAKE_LIFT := 0.035   ## the same on the lake, over its swell

var f: Fishing
var hint := Hint.new()
var dir := Vector2(0, -1)   ## the way it swims, cabin x and z
var _quad := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _was := Vector3.ZERO
var _beat := 0.0


func _init(fishing: Fishing) -> void:
	f = fishing
	hint.f = f


func _ready() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 0.5)
	_mat.shader = preload("res://shaders/fish_shadow.gdshader")
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_quad.visible = false
	add_child(_quad)
	add_child(hint)


func start() -> void:
	_was = f.at
	dir = Vector2(f.away.x, f.away.z)


func step(dt: float, on: bool) -> void:
	_quad.visible = on
	hint.show_it(on)
	if not on:
		return
	var v := Vector2(f.at.x - _was.x, f.at.z - _was.z) / maxf(dt, 0.001)
	_was = f.at
	if v.length() > 0.02:
		dir = dir.slerp(v.normalized(), 1.0 - exp(-dt * 7.0)) if dir.dot(v.normalized()) > -0.99 else dir.rotated(0.2)
	dir = dir.normalized()
	_beat += dt * (18.0 if f.run > 0.0 else 7.0)
	var lake := f.pond is LakePond
	var long := clampf(float(FishData.TYPES[f.fish].len) * 1.5, 0.3, 0.8) * (1.4 if lake else 1.0)   # farther off, in wider water
	var mid := Vector2(f.at.x, f.at.z) - dir * long * 0.45   # the line is in its mouth
	_quad.transform = Transform3D(Basis(Vector3.UP, -dir.angle()) * Basis.from_scale(Vector3.ONE * long),
			Vector3(mid.x, LAKE_LIFT if lake else -0.015 + LIFT, mid.y))
	_mat.set_shader_parameter("beat", _beat)
	_mat.set_shader_parameter("light", 1.8 if lake else 1.0)
	_mat.set_shader_parameter("near", f.prog)
	_mat.set_shader_parameter("gold", 1.0 if f.fish == "golden" else 0.0)


## The bar: green is good, red is about to snap. Under it a word only while there is something to do.
class Hint extends CanvasLayer:
	const W := 60
	const GOOD := Color("#91AE78")
	const LOOSE := Color("#EFE0C4")
	const TIGHT := Color("#D8644A")
	var f: Fishing
	var _c := Control.new()

	func _init() -> void:
		layer = 3
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.visible = false
		_c.draw.connect(_draw_it)
		add_child(_c)

	func show_it(on: bool) -> void:
		_c.visible = on and not GameState.ui_open
		if _c.visible:
			PixelHud.fill(_c)
			_c.queue_redraw()

	func word() -> String:
		if f.lead() > Fishing.NEAR_IT * 1.8:
			return "Follow the fish"
		if f.tension > f.band().y or f.run > 0.0 and f.reeling():
			return "Let it run!"
		return "" if f.reeling() or f.run > 0.0 else "Hold to reel"

	func _draw_it() -> void:
		var p := PixelUi.px()
		var at := Vector2(roundf(_c.size.x / 2.0 / p), roundf(_c.size.y / p * 0.2))   # over the water, clear of your hands
		var b := f.band()
		var tight := f.tension > b.y
		var shake := roundf(sin(Time.get_ticks_msec() * 0.05)) if tight else 0.0
		var r := Rect2(Vector2(at.x - W / 2 + shake, at.y) * p, Vector2(W, 6) * p)
		PixelHud.bar(_c, r, clampf(f.tension, 0.0, 1.0), TIGHT if tight else GOOD if f.tension >= b.x else LOOSE)
		_c.draw_rect(Rect2(r.position + Vector2(1 + roundf((W - 2) * b.y), 0) * p, Vector2(1, 6) * p), PixelUi.CREAM)   # past here it snaps
		if word() != "":
			PixelHud.say(_c, at + Vector2(0, 11), word(), PixelUi.CREAM, 0)
