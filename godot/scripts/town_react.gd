class_name TownReact
## The town's people and the keeper's car (TownLife.react): who waits at the kerb for it and who steps out of its way. The
## looks, words and waves themselves are TownIdle's. People have no physics body, so this is all that keeps the car off them.

const MOVING := 1.0       ## m/s: slower than this and people walk on as if it were parked
const KERB_S := 4.0       ## s: nobody steps out if the car would be at their crossing within this
const DANGER := 1.9       ## m either side of the car's line, on the asphalt
const DANGER_WALK := 1.2  ## and on the sidewalk: a lane is narrow, and the kerb is a safe place to wait
const ROAD_S := 2.5       ## s ahead people on the asphalt get out of its way
const WALK_S := 1.2       ## and on the sidewalk, where a bend points the car at everyone for a moment
const STEP := 2.2         ## m/s stepping aside

var life: TownLife
var car: Node3D           ## the keeper's, or a check's stand-in
var pos := Vector3.ZERO
var dir := Vector3.ZERO   ## the way it's going, flat
var speed := 0.0
var others: Array = []    ## a TownReact for each of the town's own cars out driving (town_traffic.gd): kerbs only, they stop for people
var honk_at := -1e9       ## s, the last horn


func _init(l: TownLife) -> void:
	life = l


## Where the car is, once a physics frame.
func look() -> void:
	speed = 0.0
	if car == null or not is_instance_valid(car):
		car = life.get_tree().get_first_node_in_group("player_car") as Node3D
	if car == null:
		return
	pos = car.global_position
	var v: Vector3 = car.get("linear_velocity")
	v.y = 0.0
	speed = v.length()
	if speed > 0.01:
		dir = v / speed


## Off the sidewalks by more than the kerb's own edge, which the two halves of the navmesh share.
func _on_road(p: Vector3) -> bool:
	var q := life._nav().walk_point(p, true)
	return Vector2(q.x - p.x, q.z - p.z).length() > 0.2


## Seconds until the car is level with `p` (negative: past it), and how far off its line `p` is: [s, m to the side].
func _meet(p: Vector3) -> Array:
	var d := p - pos
	d.y = 0.0
	return [d.dot(dir) / speed, d.dot(Vector3(-dir.z, 0, dir.x))]


## At the kerb with a car coming: true while `b`, on its path, should wait.
func kerb(b: Guest, st: Dictionary, dt: float) -> bool:
	st.kerb = maxf(0.0, st.get("kerb", 0.0) - dt)
	var moving := ([self] + others).filter(func(r): return r.speed >= MOVING)
	if moving.is_empty() or b.walk == null or b.walk.rise < 1.0:
		st.kerb = 0.0
		return false
	for r: TownReact in moving:
		if r._coming(b):
			st.kerb = 0.6   # a moment after it has gone by
			st.idle.eye = r.pos + Vector3.UP
			st.idle.eye_t = 0.3
			break
	if st.kerb <= 0.0:
		return false
	b.walk.v = 0.0
	return true


## This car is about to pass just where `b`, still off the road, would step onto it.
func _coming(b: Guest) -> bool:
	if pos.distance_to(b.global_position) >= speed * KERB_S + 6.0:
		return false
	var home := b.get_parent() as Node3D
	var m := _meet(home.to_global(b._along(b.walk, minf(b.walk.total, b.walk.s + 2.5))))
	return m[0] > -0.3 and m[0] < KERB_S and absf(m[1]) < 4.0 \
			and _on_road(home.to_global(b._along(b.walk, minf(b.walk.total, b.walk.s + 0.8)))) and not _on_road(b.global_position)


## In the car's way: step aside, square to its line. 0 not, 1 stepping, 2 clear again (the caller finds them a new path).
func dodge(b: Guest, st: Dictionary, dt: float) -> int:
	if speed >= MOVING and pos.distance_to(b.global_position) < speed * ROAD_S + 3.0:
		var m := _meet(b.global_position)
		var road := st.has("dodge") or _on_road(b.global_position)   # once moving, all the way clear
		if m[0] > -0.4 and absf(m[1]) < (DANGER if road else DANGER_WALK) and m[0] < (ROAD_S if road else WALK_S):
			var side := Vector3(-dir.z, 0, dir.x) * (1.0 if m[1] >= 0.0 else -1.0)
			var to := b.global_position + side * STEP * dt
			var q := NavigationServer3D.map_get_closest_point(life.get_world_3d().navigation_map, to)
			var free := Vector2(q.x - to.x, q.z - to.z).length() < 0.3   # else a wall or a rail: as far as they can go
			if free:
				b.global_position = Vector3(to.x, b.global_position.y, to.z)
				b.position.y = life._ground(b)
			if not st.has("dodge"):
				st.dodge = {"ph": 0.0}
			b.rotation.y += b._ang_diff(atan2(side.x, side.z) - life.global_rotation.y, b.rotation.y) * minf(1.0, dt * 8.0)
			b.gait(st.dodge, dt, STEP if free else 0.0)
			st.idle.eye = pos + Vector3.UP
			st.idle.eye_t = 0.6
			return 1
	if not st.has("dodge"):
		return 0
	st.erase("dodge")
	st.off = Vector3.ZERO   # TownLife.steer's sidestep belongs to the old path
	st.ap = Vector3.ZERO
	return 2
