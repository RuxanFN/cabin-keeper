class_name LakeHull
extends RefCounted
## Something afloat on the lake (lake.gd): it heaves, pitches and rolls on springs after the water under its bow, stern and sides, so it
## rises to a wave late, overshoots and settles, and it pushes the water about in turn. The launch, the trawler and the skiff.

const POINTS := 4                ## heights it asks LakeSim for, under the bow, stern and sides

var slot := -1                   ## its place in Lake.hulls, set there
var half := Vector2.ONE          ## half beam, half length at the waterline
var draught := 0.2
var y := Lake.Y
var pitch := 0.0                 ## bow up
var roll := 0.0                  ## +X side up
var vy := 0.0
var vp := 0.0
var vr := 0.0
var at := Vector4.ZERO           ## x, z, the bow's direction, for the simulation
var was := Vector4.ZERO
var deep := 0.0
var was_deep := 0.0
var probes := PackedVector4Array()
var _wy := Lake.Y


func _init(half_: Vector2, draught_: float) -> void:
	half = half_
	draught = draught_
	probes.resize(POINTS)


## One tick at `rest` (its place and heading; its height is the water's). `trim` and `heel` are where power and helm would lean it.
func ride(dt: float, rest: Transform3D, lake: Lake, trim := 0.0, heel := 0.0) -> Transform3D:
	var f := (rest.basis.z * Vector3(1, 0, 1)).normalized()
	var r := (rest.basis.x * Vector3(1, 0, 1)).normalized()
	var o := rest.origin
	var h := PackedFloat32Array()
	for i in POINTS:
		var q: Vector3 = o + [f * half.y * 0.8, f * half.y * -0.8, r * half.x, r * -half.x][i]
		probes[i] = Vector4(q.x, q.z, 1.0, 0.0)
		h.append(lake.height(q.x, q.z) + lake.felt(slot, i) * 0.6)
	var wy := (h[0] + h[1] + h[2] + h[3]) * 0.25
	var k := 4.4 / sqrt(half.y)   # a longer hull is a slower one
	vy += (k * k * (wy - y) - 1.1 * k * (vy - clampf((wy - _wy) / dt, -0.6, 0.6))) * dt
	vp += (k * k * (atan2(h[0] - h[1], half.y * 1.6) + trim - pitch) - 0.55 * k * vp) * dt
	vr += (k * k * 0.7 * (atan2(h[2] - h[3], half.x * 2.0) * 0.8 + heel - roll) - 0.28 * k * vr) * dt
	_wy = wy
	y = clampf(y + vy * dt, wy - 0.12, wy + 0.12)
	pitch = clampf(pitch + vp * dt, -0.12, 0.12)
	roll = clampf(roll + vr * dt, -0.14, 0.14)
	was = at if at != Vector4.ZERO and Vector2(at.x - o.x, at.y - o.z).length() < 1.0 else Vector4(o.x, o.z, f.x, f.z)
	at = Vector4(o.x, o.z, f.x, f.z)
	was_deep = deep if deep > 0.0 else draught
	deep = maxf(draught + (wy - y) * 0.15, 0.02)   # only a little of her heave goes back in the water, or the two feed each other
	var up := (f + Vector3.UP * tan(pitch)).cross(r + Vector3.UP * tan(roll)).normalized()
	var z := (f - up * f.dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), Vector3(o.x, y, o.z))
