class_name Keyed
## A value moving smoothly through keys [[s, value], ...] (a float or a Vector3), for hand-made first-person moves (car_climb.gd,
## bed_climb.gd). It never stops at a key on the way, never swings past one, and holds still between two that are the same.


static func at(keys: Array, t: float) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	var i := 0
	while i < keys.size() - 1 and float(keys[i + 1][0]) <= t:
		i += 1
	if i == keys.size() - 1:
		return keys[i][1]
	var a = keys[i][1]
	var b = keys[i + 1][1]
	var h := float(keys[i + 1][0]) - float(keys[i][0])
	var u := (t - float(keys[i][0])) / h
	var v := u * u * (3.0 - 2.0 * u)
	return a + (b - a) * v + _pace(keys, i) * (h * u * (1.0 - u) * (1.0 - u)) - _pace(keys, i + 1) * (h * u * u * (1.0 - u))


## How fast it goes through key `i`: nothing at the ends and where it turns round, else between the paces either side.
static func _pace(keys: Array, i: int) -> Variant:
	var zero = keys[0][1] * 0.0
	if i == 0 or i == keys.size() - 1:
		return zero
	var a = (keys[i][1] - keys[i - 1][1]) / (float(keys[i][0]) - float(keys[i - 1][0]))
	var b = (keys[i + 1][1] - keys[i][1]) / (float(keys[i + 1][0]) - float(keys[i][0]))
	if a is Vector3:
		return Vector3(_mean(a.x, b.x), _mean(a.y, b.y), _mean(a.z, b.z))
	return _mean(a, b)


static func _mean(a: float, b: float) -> float:
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)


## An eye at `at` looking (pitch, yaw, roll) in degrees.
static func pose(at: Vector3, look: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(look.x), deg_to_rad(look.y), deg_to_rad(look.z))), at)


## And back: the (pitch, yaw, roll) of a basis, the yaw the short way round to `near`.
static func angles(b: Basis, near: float) -> Vector3:
	var e := b.get_euler()
	return Vector3(rad_to_deg(e.x), near + wrapf(rad_to_deg(e.y) - near, -180.0, 180.0), rad_to_deg(e.z))
