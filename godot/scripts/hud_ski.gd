class_name HudSki
extends HudSled
## The sled's HUD for the ski run (ski_run.gd): a flag for each gate, the hill's own map, and what the run paid and won.
## Art: `gate_*`, `map_ski*` (tools/bake_ski_map.py). The map has the top of the hill at its top: it is turned half round, like the trail map.

const SKI_MAP := Vector2i(121, 127)      ## art pixels
const SKI_K := 0.62                      ## of them a metre
const SKI_AT := Vector2(-65.0, 311.0)    ## the world x, z of its corner MAP_IN


func _init(run: Node3D) -> void:
	super(run)
	_card_map = SKI_MAP


func _many() -> int:
	return SkiRun.GATES.size()


func _got() -> Dictionary:
	return _run.passed


func _icon(i: int) -> String:
	return "gate_off" if not i in _got() else "gate_red" if i % 2 == 0 else "gate_blue"


func _all() -> String:
	return "All gates!"


func _missed() -> String:
	return "ski through every gate"


func _par() -> float:
	return SkiRun.PAR


func _best() -> float:
	return float(SkiHill.book().get("best", 0.0))


func _extra() -> Array:
	var out := ["+%d coins" % _run.coins if _run.coins > 0 else "Coins for these stars again tomorrow."]
	for p in _run.prizes:
		out.append(SkiRun.TAKES[p])
	return out


func _after() -> Array:
	return ([["E", "Ski again"]] if _run.hill.running() else []) + [["W", "Skis off"]]


func _ways(at_top: bool) -> Array:
	return [["W", "push off"], ["E", "skis off"]] if at_top else [["A D", "turn"], ["W", "tuck"], ["S", "brake"]]


func _on_map(x: float, z: float) -> Vector2:
	return (Vector2(MAP_IN) + (SKI_AT - Vector2(x, z)) * SKI_K).round()


func _draw_map() -> void:
	var p := PixelUi.px()
	_map.draw_texture(PixelUi.icon("map_ski"), Vector2.ZERO)
	var was := Vector2(-9, -9)
	for w: Vector2 in _run.trail:
		var q := _on_map(w.x, w.y)
		if q.distance_to(was) >= 3.0:
			_map.draw_rect(Rect2((q - Vector2(1, 1)) * p, Vector2(3, 3) * p), Color(PixelUi.BERRY, 0.35))
			_map.draw_rect(Rect2(q * p, Vector2(2, 2) * p), PixelUi.BERRY)
			was = q
	for i in _many():
		if not i in _got():
			var g := SkiRun.along(SkiRun.GATES[i][0], SkiRun.GATES[i][1])
			_map.draw_texture(PixelUi.icon("map_gate_red" if i % 2 == 0 else "map_gate_blue"), (_on_map(g.x, g.y) - Vector2(1, 5)) * p)
	_map.draw_texture(PixelUi.icon("map_skier"), (_on_map(_run.at.x, _run.at.z) - Vector2(4, 4)) * p)
