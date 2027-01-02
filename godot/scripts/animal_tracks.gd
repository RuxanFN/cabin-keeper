class_name AnimalTracks
extends Node3D
## Animal tracks (Christian, 2027-01-01: "just like one paw", "just a straight line"): every animal that leaves prints has its own four feet,
## left and right, front and back (tools/bake_tracks.py sculpts them), and walks in its own gait (`walk`, `bounds`), swinging about a little.
## The toes of a cat are finer than SnowTrails' texels, so a print is a soft dent there (the hollow) and a decal of slopes and shade over it
## (the toes, the rim). The dent keeps the decal's time: it fades as the snow fills it, and goes when a boot, a tyre or the shovel has been over it.
## Lay one with `press` (or NpcPrints.print_at("cat_f", ...)). A child of SnowTrails.

const FEET := ["cat_f", "cat_h", "fox_f", "fox_h", "hare_f", "hare_h", "deer_f", "deer_h", "reindeer_f", "reindeer_h", "bear_f", "bear_h"]   ## the sheets' columns
const LONG := {"cat_f": 0.060, "cat_h": 0.056, "fox_f": 0.078, "fox_h": 0.070, "hare_f": 0.056, "hare_h": 0.135, "deer_f": 0.090, "deer_h": 0.082,   ## m, toe to heel. The small
	"reindeer_f": 0.115, "reindeer_h": 0.105, "bear_f": 0.23, "bear_h": 0.27}   ## ones are about half as big again as life, or you could not read them from your own height
const WIDE := {"hare_h": 0.55, "deer_f": 0.6, "deer_h": 0.55, "bear_h": 0.7}   ## of its length, for the dent; the rest are about as wide as long
const DEEP := {"cat": 0.02, "fox": 0.024, "hare": 0.022, "deer": 0.04, "reindeer": 0.045, "bear": 0.05}   ## m
const GAIT := {   ## stride: from a foot to the same foot again. half: each side of the middle line. back: how far behind a fore print the hind one of that side lands. rest: m between stops
	"cat": {"stride": 0.44, "half": 0.045, "back": 0.085, "rest": 6.0, "body": 0.22},
	"fox": {"stride": 0.74, "half": 0.050, "back": -0.115, "rest": 11.0, "body": 0.34},   # a trot: the hind foot comes down ahead of the fore print
	"deer": {"stride": 1.05, "half": 0.085, "back": 0.125, "rest": 9.0, "body": 0.75},
}
const SPAN := 1.7              ## how many of its lengths across a print's picture is (bake_tracks.py)
const MOST := 1200              ## a night has about 800: the cat's, the fox's, the hare's and the deer's
const SHEETS := [preload("res://assets/tracks/tracks_a.png"), preload("res://assets/tracks/tracks_n.png")]

static var _pics := {}         ## [foot, left] -> [colour, slopes]
var _all: Array = []           ## {d, foot, x, z, deep}
var _at := {}                  ## the same by place and foot, so a trail laid again does not lie there twice
var _next := 0


static func inst() -> AnimalTracks:
	var tr := SnowTrails.inst
	if tr == null:
		return null
	var t := tr.get_node_or_null("AnimalTracks") as AnimalTracks
	if t == null:
		t = AnimalTracks.new()
		t.name = "AnimalTracks"
		t.top_level = true
		tr.add_child(t)
	return t


static func _pic(foot: String, left: bool) -> Array:
	var key := [foot, left]
	if not _pics.has(key):
		var out := []
		for sheet: Texture2D in SHEETS:
			var img := sheet.get_image()
			var n := img.get_height() / 2
			var one := img.get_region(Rect2i(FEET.find(foot) * n, n if left else 0, n, n))
			one.generate_mipmaps()
			out.append(ImageTexture.create_from_image(one))
		_pics[key] = out
	return _pics[key]


## One print: `foot` of FEET, in the world on the snow at `at`, its toes along `yaw` (NpcPrints'), `side` -1 a left foot.
static func press(foot: String, at: Vector3, yaw: float, side := 1.0, size := 1.0) -> void:
	var me := inst()
	if me == null:
		return
	var tr := SnowTrails.inst
	var long: float = LONG[foot] * size
	var deep: float = DEEP[foot.get_slice("_", 0)]
	tr._dent(at.x, at.z, maxf(long * WIDE.get(foot, 0.85) * 0.5, 0.03), maxf(long * 0.5, 0.03), cos(yaw), sin(yaw), deep)
	var key := [foot, roundi(at.x * 100.0), roundi(at.z * 100.0)]
	if me._at.has(key):
		return
	var d := Decal.new()
	var pic := _pic(foot, side < 0.0)
	d.texture_albedo = pic[0]
	d.texture_normal = pic[1]
	d.size = Vector3(long * SPAN, 0.24, long * SPAN)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.normal_fade = 0.4
	d.cull_mask = Fire.SNOW_LAYER   # not the boots that go over it
	d.distance_fade_enabled = true
	d.distance_fade_begin = 9.0   # further off the dent is all you see of it, and only so many decals fit in a picture
	d.distance_fade_length = 4.0
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	d.position = at
	d.rotation.y = yaw
	me.add_child(d)
	var e := {"d": d, "foot": foot, "x": at.x, "z": at.z, "deep": maxf(-tr.depth_at(at.x, at.z), 0.001), "key": key}
	me._all.append(e)
	me._at[key] = e
	if me._all.size() > MOST:
		me._drop(0)


func _drop(i: int) -> void:
	var e: Dictionary = _all[i]
	e.d.queue_free()
	_at.erase(e.key)
	_all.remove_at(i)


## A few a frame: as faint as its dent has filled in, and gone once that is swept, filled or trodden over.
func _process(_dt: float) -> void:
	for n in mini(12, _all.size()):
		if _all.is_empty():
			return
		_next = (_next - 1 + _all.size()) % _all.size()   # backwards, so one that goes moves nothing that is still to come
		var e: Dictionary = _all[_next]
		var now: float = -SnowTrails.inst.depth_at(e.x, e.z) / e.deep
		if now < 0.06 or now > 1.5:
			_drop(_next)
		else:
			e.d.modulate.a = smoothstep(0.06, 0.55, now)


static func count(animal: String) -> int:
	var me := inst()
	return 0 if me == null else me._all.filter(func(e): return String(e.foot).begins_with(animal + "_")).size()


# ---------------------------------------------------------------- where an animal puts its feet

## A way through `points` with no corners, and the animal's own weaving: `sway` m to either side.
static func way(points: Array, sway: float, rng: RandomNumberGenerator) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 0.05
	for i in points.size():
		var lean: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.17
		c.add_point(points[i], -lean, lean)
	if sway <= 0.0:
		return c
	var out := Curve2D.new()
	out.bake_interval = 0.05
	var long := c.get_baked_length()
	var ph := rng.randf() * TAU
	var n := maxi(2, roundi(long / 0.5))
	var list := []
	for i in n + 1:
		var d := long * i / n
		var ease_ := smoothstep(0.0, 1.5, d) * smoothstep(0.0, 1.5, long - d)   # it starts and ends where it was told to
		var at := c.sample_baked(d)
		var dir := (c.sample_baked(minf(d + 0.1, long)) - c.sample_baked(maxf(d - 0.1, 0.0))).normalized()
		list.append(at + dir.orthogonal() * sway * ease_ * (sin(d * 1.15 + ph) * 0.65 + sin(d * 2.7 + ph * 2.0) * 0.35))
	return way(list, 0.0, rng)


## Every print of a walking or trotting animal along `c`: [x, z, yaw, side, foot]. Yaw is NpcPrints', for a way in the world's own x and z.
static func walk(animal: String, c: Curve2D, rng: RandomNumberGenerator) -> Array:
	var G: Dictionary = GAIT[animal]
	var long := c.get_baked_length()
	var out := []
	var put := func(d: float, side: float, foot: String, loose := 1.0) -> void:
		if d < 0.0 or d > long:
			return
		var at := c.sample_baked(d)
		var dir := (c.sample_baked(minf(d + 0.06, long)) - c.sample_baked(maxf(d - 0.06, 0.0))).normalized()
		var fore := foot == "f"
		at += Vector2(-dir.y, dir.x) * side * G.half * (1.0 if fore else 0.8) * rng.randf_range(0.75, 1.25) * loose
		at += dir * G.stride * rng.randf_range(-0.035, 0.035)
		out.append([at.x, at.y, atan2(-dir.x, -dir.y) - side * rng.randf_range(0.02, 0.14 if fore else 0.09) + rng.randf_range(-0.06, 0.06), side, animal + "_" + foot])
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var d := 0.0
	var stop: float = G.rest * rng.randf_range(0.5, 1.0)
	while d < long:
		if d > stop:   # it stood and looked about: all four feet down, the fore ones side by side
			stop = d + G.rest * rng.randf_range(0.7, 1.4)
			for s in [1.0, -1.0]:
				put.call(d + 0.02 * s, s, "f", 1.25)
				put.call(d - G.body + 0.03 * s, s, "h", 1.25)
			d += G.stride * 0.35
			continue
		put.call(d - G.back + G.stride * rng.randf_range(-0.03, 0.03), side, "h")
		put.call(d, side, "f")
		side = -side
		d += G.stride * 0.5 * rng.randf_range(0.93, 1.07)
	return out


## A hare's: bounds, the two long hind feet side by side ahead of the small fore ones, which land one after the other.
static func bounds(c: Curve2D, rng: RandomNumberGenerator) -> Array:
	var out := []
	var long := c.get_baked_length()
	var d := 0.4
	var lead := 1.0
	while d < long:
		var far := rng.randf_range(0.7, 1.25)
		var at := c.sample_baked(d)
		var dir := (c.sample_baked(minf(d + 0.1, long)) - c.sample_baked(maxf(d - 0.1, 0.0))).normalized()
		var n := Vector2(-dir.y, dir.x)
		if rng.randf() < 0.3:
			lead = -lead
		var gap := 0.75 + 0.25 * far   # a longer bound is strung out more
		for f in [["hare_h", 0.15, 0.062, 1.0], ["hare_h", 0.15 + 0.03 * lead, -0.062, -1.0], ["hare_f", -0.09, 0.018 * lead, lead], ["hare_f", -0.23, -0.020 * lead, -lead]]:
			var q: Vector2 = at + dir * f[1] * gap + n * (f[2] + rng.randf_range(-0.01, 0.01))
			var out_ := 0.10 if f[0] == "hare_h" else 0.04
			out.append([q.x, q.y, atan2(-dir.x, -dir.y) - f[3] * out_ + rng.randf_range(-0.06, 0.06), f[3], f[0]])
		d += far
	return out


## Prints laid at once, on the snow under them (the yard's, or a drift's on it): what `walk` and `bounds` give, in the world. Returns how many.
func lay(prints: Array) -> int:
	var n := 0
	var space := get_world_3d().direct_space_state
	for p in prints:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p[0], 6.0, p[1]), Vector3(p[0], -3.0, p[1]), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not (String(hit.collider.name).begins_with("Yard_") or String(hit.collider.get_parent().name).begins_with("DeepSnow")):
			continue   # a roof, a rock, a fence rail
		press(p[4], hit.position, p[2], p[3])
		n += 1
	return n


## --inn --check: every animal has its four feet, left and right, its way turns, and a trodden or swept print goes.
static func check(at: Vector3) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c := way([Vector2(at.x, at.z), Vector2(at.x + 3.0, at.z + 1.0), Vector2(at.x + 7.0, at.z - 1.0)], 0.12, rng)
	for k in ["cat", "fox", "deer", "hare"]:
		var list := bounds(c, rng) if k == "hare" else walk(k, c, rng)
		var kinds := {}
		var yaws := {}
		for p in list:
			kinds[[p[4], p[3]]] = kinds.get([p[4], p[3]], 0) + 1
			yaws[snappedf(p[2], 0.02)] = true
		if kinds.size() != 4 or yaws.size() < 6:
			return "a %s leaves %s, in %d directions: want left and right, front and back, and turns" % [k, kinds, yaws.size()]
	var tr := SnowTrails.inst
	var was := count("cat")
	press("cat_f", at, 0.3)
	press("cat_f", at, 0.3)   # laid again: still one
	press("cat_h", at + Vector3(0.5, 0, 0), 0.3, -1.0)
	if count("cat") != was + 2 or tr.depth_at(at.x, at.z) > -0.01:
		return "two paw prints came out as %d, %.3f deep" % [count("cat") - was, tr.depth_at(at.x, at.z)]
	tr.stamp("boot", NpcPrints.PADS.boot, at.x, at.z, 0.0)
	tr.clear_rect(at.x + 0.3, at.x + 0.7, at.z - 0.2, at.z + 0.2)
	for i in ceili(MOST / 12.0) + 2:
		inst()._process(0.0)
	tr.clear_rect(at.x - 0.4, at.x + 0.4, at.z - 0.4, at.z + 0.4)
	return "" if count("cat") == was else "a boot and the shovel left %d of two paw prints" % (count("cat") - was)
