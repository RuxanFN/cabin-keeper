class_name BoughBrush
extends Node
## The snowy boughs give when the keeper pushes in among them: they are pressed aside and down (`ck_brush` in
## tree_sway.gdshaderinc), let their snow go, and spring back once you are past. A snowball into a crown shakes them the same way.

const REST := 45.0         ## s before the same tree has snow to drop again
const PULL := 85.0
const DAMP := 4.2

var push := 0.0            ## 1: pressed all the way aside
var _w := 0.0
var _at := Vector3.ZERO
var _balls: Snowballs
var _bare := {}            ## foot of a tree -> when it last dropped its snow
var _t := 0.0
var _look := 0.0
var _near: Array = []
var _in := false


func _init(b: Snowballs) -> void:
	_balls = b
	name = "BoughBrush"


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("ck_brush", Vector4.ZERO)


## Something strikes the boughs at `at`.
func knock(at: Vector3, k: float) -> void:
	if not _in:
		_at = at
		_w += k


func _physics_process(dt: float) -> void:
	_t += dt
	var p := _balls._keeper
	_look -= dt
	if _look <= 0.0:
		_look = 0.5
		_near = _balls._pines().filter(func(t): return Vector2(t.foot.x - p.global_position.x, t.foot.z - p.global_position.z).length() < float(t.wide) + 3.0)
	var chest := p.global_position + Vector3.UP * 1.25
	var tree := {}
	if p.visible and not p.seated:
		for t in _near:
			if Snowballs._in_boughs(t, chest):
				tree = t
				break
	_in = not tree.is_empty()
	if _in:
		_at = _at.lerp(chest, 1.0 - exp(-dt * 14.0)) if _at.distance_to(chest) < 2.0 else chest
		var go := p.velocity.length()
		if go > 0.6 and _t - float(_bare.get(tree.foot, -99.0)) > REST:
			_bare[tree.foot] = _t
			_balls.loosen(tree, chest + p.velocity.normalized() * 0.25 + Vector3.UP * 0.35, p.velocity * 0.25, 11)
			Sfx.play("snow_thump", chest, 0.45, randf_range(0.95, 1.1))
			Sfx.play("fell_needles", chest, 0.35, randf_range(1.05, 1.2))
	step(dt)


func step(dt: float) -> void:
	_w += ((1.0 if _in else 0.0) - push) * PULL * dt
	_w *= exp(-DAMP * dt)
	push = clampf(push + _w * dt, -0.7, 1.35)
	if not _in and absf(push) < 0.003 and absf(_w) < 0.02:
		if push != 0.0:
			push = 0.0
			_w = 0.0
			RenderingServer.global_shader_parameter_set("ck_brush", Vector4.ZERO)
		return
	RenderingServer.global_shader_parameter_set("ck_brush", Vector4(_at.x, _at.y, _at.z, push))
