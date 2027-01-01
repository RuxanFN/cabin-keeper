class_name TyreTracks
extends RefCounted
## What a car's four tyres leave in the snow, the keeper's (drive_car.gd) and the taxi's (taxi.gd): each presses a treaded groove from where it pressed last, every
## STEP it rolls (SnowTrails.press_tyre; the snow fills it back in). On asphalt, boards or ice it presses nothing.

const STEP := 0.2         ## m a tyre rolls between presses (each presses the whole way from the last)

var _at: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]   ## each tyre's last press
var _s: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## how far each has rolled on snow (its tread bars run on from there)


## Tyre `i` stands at `p` (world), `down`: on something.
func roll(i: int, p: Vector3, down := true) -> void:
	if not down or not SnowTrails.inst.is_snow(p):
		_at[i] = Vector2.INF
		return
	var q := Vector2(p.x, p.z)
	if _at[i] == Vector2.INF:
		_at[i] = q
		return
	var d := q.distance_to(_at[i])
	if d < STEP:
		return
	if d < 2.0:   # (a jump is a teleport, not a skid)
		SnowTrails.inst.press_tyre(_at[i], q, _s[i], SnowTrails.inst.over(p))
	_s[i] += d
	_at[i] = q
