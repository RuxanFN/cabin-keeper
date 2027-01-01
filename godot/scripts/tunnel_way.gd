class_name TunnelWay
## Where the cellar's tunnel runs (Kevin, 2026-12-31): the plain facts of cellar_tunnel.gd, for the forest, the snow, the sounds and the cellar. Like
## LostTrail it names no other class, so nothing that asks it can make a cycle. All in the inn's space; the way comes from build_clay_tunnel.py.

const DATA := "res://data/cellar_tunnel.json"
const RIVER := "res://data/tunnel_river.json"
const MOUTH := 57.6          ## m along: past this you are out in the snow
const ROCKS := 41.0          ## and from here on it runs inside the rocks, no longer under the ground

static var pts := PackedVector3Array()   ## the floor's middle, every `step` m
static var step := 0.25
static var _river := {}
static var base: Node3D                  ## the cellar: the inn's space


static func _load() -> void:
	if pts.size():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	step = d.step
	var p := PackedVector3Array()
	for q in d.points:
		p.append(Vector3(q[0], q[1], q[2]))
	pts = p


## The frozen river below the falls: `cuts`, `line` ([x, z, half its width], every metre), `things`.
static func river() -> Dictionary:
	if _river.is_empty():
		_river = JSON.parse_string(FileAccess.get_file_as_string(RIVER))
	return _river


static func length() -> float:
	_load()
	return (pts.size() - 1) * step


static func at(s: float) -> Vector3:
	_load()
	var f := clampf(s / step, 0.0, pts.size() - 1.001)
	return pts[int(f)].lerp(pts[int(f) + 1], f - int(f))


## Which way it runs there, with its slope.
static func dir(s: float) -> Vector3:
	return (at(s + 0.35) - at(s - 0.35)).normalized()


static func right(s: float) -> Vector3:
	return dir(s).cross(Vector3.UP).normalized()


## How far along the spot nearest to `p` is, and how far off it `p` lies: (m, m), flat.
static func near(p: Vector3) -> Vector2:
	_load()
	var best := INF
	var i := 0
	for k in range(0, pts.size(), 6):
		var d := Vector2(pts[k].x - p.x, pts[k].z - p.z).length_squared()
		if d < best:
			best = d
			i = k
	for k in range(maxi(i - 6, 0), mini(i + 7, pts.size())):
		var d := Vector2(pts[k].x - p.x, pts[k].z - p.z).length_squared()
		if d < best:
			best = d
			i = k
	return Vector2(i * step, sqrt(best))


## Is `p` in the tunnel, or in the cave behind the falls?
static func inside(p: Vector3) -> bool:
	if p.x > -3.6 or p.x < -54.0 or p.z < -10.0 or p.z > 6.0 or p.y > 0.35 and p.x > -41.0:
		return false
	var n := near(p)
	var h := p.y - at(n.x).y
	return n.x < MOUTH and n.y < (1.7 if n.x < 50.0 else 2.6) and h > -0.9 and h < (2.5 if n.x < ROCKS else 2.9)   # by the cabin the yard is only 2.7 m over the floor


## The same of a point in the world.
static func deep(p: Vector3) -> bool:
	return base != null and is_instance_valid(base) and base.is_inside_tree() and inside(base.to_local(p))


## Nothing grows where the rocks stand, nor in the hollow before the falls, nor in the river.
static func clear(x: float, z: float) -> bool:
	if absf(x + 53.0) < 10.0 and z > 0.0 and z < 32.0:
		for p in river().line:
			if Vector2(p[0] - x, p[1] - z).length() < p[2] + 1.9:
				return false
	return Vector2((x + 51.3) / 9.3, (z + 0.9) / 8.8).length() > 1.0 and Vector2((x + 45.4) / 7.4, (z + 7.4) / 6.0).length() > 1.0 and Vector2((x + 50.6) / 5.0, (z - 8.5) / 6.5).length() > 1.0
