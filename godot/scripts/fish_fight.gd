class_name FishFight
extends Node3D
## What you see of the fight with a hooked fish (fishing.gd does the sums): its shadow under the line, turning and darting, nearer and
## lighter as it tires, and one small bar that fills up as it comes in and turns red while the line is about to snap. No pad: the rest is the
## rod, the line and the water. Over it stands the one thing to do now (`Hint.word`).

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
	if not on:
		hint.show_it(false)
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


## What to do now, in a word or two over the water, and while a fish is on the line the bar: how much of it is in, red when to let go.
## The steps you need no telling show only while you learn (`Fishing.teach`).
class Hint extends CanvasLayer:
	const W := 76
	const GOOD := Color("#91AE78")
	const TIGHT := Color("#D8644A")
	const GOLD := Color("#E8B96B")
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

	func tight() -> bool:
		return f.reeling() and (f.tension > f.band().y or f.run > 0.0)

	func word() -> String:
		match f.phase:
			"wait", "nibble":
				return "Wait till the bobber goes under" if f.teach else ""
			"bite":
				return "Left click now!"
			"reel":
				if f.run > 0.0 or tight():
					return "Let go, it's pulling!" if f.reeling() else "Good, let it pull"
				if f.lead() > Fishing.NEAR_IT:   # the way the fish has gone
					return "Move the mouse right" if f.fx > f.cx else "Move the mouse left"
				if not f.reeling():
					return "Hold left click to reel"
				return "Keep reeling" if f.teach else ""
		return ""

	func _draw_it() -> void:
		var p := PixelUi.px()
		var at := Vector2(roundf(_c.size.x / 2.0 / p), roundf(_c.size.y / p * 0.2))   # over the water, clear of your hands
		if f.phase == "reel":
			var shake := roundf(sin(Time.get_ticks_msec() * 0.05)) if f.tension > f.band().y else 0.0
			PixelHud.bar(_c, Rect2(Vector2(at.x - W / 2 + shake, at.y) * p, Vector2(W, 7) * p), clampf(f.prog, 0.03, 1.0), TIGHT if tight() else GOOD)
		if word() != "":
			PixelHud.say(_c, at + Vector2(0, 12), word(), GOLD if f.phase == "bite" or tight() else PixelUi.CREAM, 0)
		if f.phase == "wait" and f.teach:
			PixelHud.say(_c, at + Vector2(0, 23), "E: reel in", PixelUi.CREAM, 0)
