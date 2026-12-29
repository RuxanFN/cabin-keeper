extends RefCounted
## `--check` for liquids.gd: a mug of cocoa and a bowl of soup carried, stopped, turned and tipped, without the inn. run() returns "" or why it failed.

const DT := 1.0 / 60.0


func run() -> String:
	for k in ["CocoaTop", "SoupTop"]:
		var mi := MeshInstance3D.new()
		mi.position.y = Liquids.KINDS[k].get("y", 0.0)
		var bad := _carry(k, mi)
		if bad == "":
			bad = _keys(k, mi)
		mi.free()
		if bad != "":
			return "%s: %s" % [k, bad]
	return ""


func _cup(k: String, mi: MeshInstance3D) -> Liquids.Cup:
	var c := Liquids.Cup.new()
	c.mi = mi
	c.K = Liquids.KINDS[k]
	for i in 3 if k == "CocoaTop" else 18:
		c.p.append(Vector2.from_angle(i * 2.4) * float(c.K.r) * 0.75 * sqrt((i + 0.5) / 18.0))
		c.v.append(Vector2.ZERO)
		c.a.append(0.0)
		c.rad.append(0.0112 if k == "CocoaTop" else 0.008)
	return c


## Runs `secs`, the cup going where `at` (seconds) has it. The highest and mean slosh at the wall, mm; `over`: the most it stood over the rim, m.
func _go(c: Liquids.Cup, secs: float, at: Callable) -> Dictionary:
	var most := 0.0
	var sum := 0.0
	var over := -1.0
	var n := int(secs / DT)
	for i in n:
		c.step(at.call(i * DT), Vector3.UP, 1.0, DT)
		var h := c.show.length() * float(c.K.r) * 1000.0
		most = maxf(most, h)
		sum += h
		for j in 24:
			over = maxf(over, c.height(Vector2.from_angle(TAU * j / 24.0) * float(c.K.r)) - float(c.K.free))
	return {"most": most, "mean": sum / n, "over": over}


func _carry(k: String, mi: MeshInstance3D) -> String:
	var c := _cup(k, mi)
	var still := _go(c, 1.0, func(_t): return Transform3D.IDENTITY)
	if still.most > 0.01:
		return "it sloshes standing still (%.2f mm)" % still.most
	var walk := func(t: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(cos(t * 5.9) * 0.02, sin(t * 11.7) * 0.035, -2.5 * t))
	var off := _go(c, 1.0, walk)
	var on := _go(c, 4.0, func(t): return walk.call(t + 1.0))
	var stop := _go(c, 0.5, func(_t): return walk.call(5.0))
	var after := _go(c, 6.0, func(_t): return walk.call(5.0))
	var end := _go(c, 0.5, func(_t): return walk.call(5.0))
	print("liquid %s: setting off %.1f mm, walking %.1f mm (mean %.1f), stopping %.1f mm, 6 s later %.2f mm" % [k, off.most, on.most, on.mean, stop.most, end.most])
	if off.most < 2.0 or stop.most < 2.0 or on.mean < 0.3:
		return "walking hardly moves it"
	if end.most > 0.3:
		return "it does not settle"
	for r in [off, on, stop, after]:
		if r.over > 0.0:
			return "it stood %.1f mm over the rim" % (r.over * 1000.0)
	var at := walk.call(5.0) as Transform3D
	var was := c.p.duplicate()
	var turn := _go(c, 0.5, func(t): return Transform3D(Basis(Vector3.UP, t * 4.0), at.origin))
	if absf(c.swirl) < 0.8 or c.p[0].distance_to(was[0]) < 0.004:
		return "it turned with the cup (%.2f rad behind)" % c.swirl
	var tip := _go(c, 1.0, func(t): return Transform3D(Basis(Vector3.UP, 2.0) * Basis(Vector3.RIGHT, minf(t * 1.5, 0.75)), at.origin))
	if turn.over > 0.0 or tip.over > 0.0:
		return "it ran over the rim, turned or tipped (%.1f, %.1f mm)" % [turn.over * 1000.0, tip.over * 1000.0]
	if absf(c.level.length() - tan(0.75)) > 0.02:
		return "it is not level in a tipped cup (%.2f)" % c.level.length()
	_go(c, 3.0, func(_t): return Transform3D(Basis(Vector3.UP, 2.0), at.origin))
	for i in c.p.size():
		if c.p[i].length() + c.rad[i] > float(c.K.r):
			return "something floats in the wall"
		for j in i:
			if c.p[i].distance_to(c.p[j]) < (c.rad[i] + c.rad[j]) * 0.85:
				return "two things float in each other"
	return ""


## Setting off with W, at full speed from the first frame, is no harder on it than a quick turn of the mouse.
func _keys(k: String, mi: MeshInstance3D) -> String:
	var hand := Vector3(0.19, -0.21, -0.55)
	var arm := Liquids.Arm.new()
	var walk := _rush(_cup(k, mi), func(t):
		var eye := Vector3(0, 0, -2.4 * t)
		return Transform3D(Basis.IDENTITY, eye + arm.follow(eye, DT) + hand))
	var turn := _rush(_cup(k, mi), func(t):
		var b := Basis(Vector3.UP, 1.57 * smoothstep(0.0, 0.5, t))
		return Transform3D(b, b * hand))
	print("liquid %s: setting off %.0f mm/s, %d frames stuck at the rim; turning %.0f mm/s, %d frames" % [k, walk.x, walk.y, turn.x, turn.y])
	if walk.x > turn.x or walk.y > 0:
		return "setting off throws it at the rim"
	return "" if walk.x > turn.x * 0.1 else "setting off hardly moves it"


## The first half second: x: the fastest the wave runs up the wall, mm/s, y: the frames it is stuck as high as it goes.
func _rush(c: Liquids.Cup, at: Callable) -> Vector2:
	var most := 0.0
	var stuck := 0
	for i in 30:
		var was := c.show
		c.step(at.call(i * DT), Vector3.UP, 1.0, DT)
		most = maxf(most, (c.show - was).length() * float(c.K.r) * 1000.0 / DT)
		if c.dev.length() * float(c.K.r) > 1.7 * float(c.K.free):
			stuck += 1
	return Vector2(most, stuck)
