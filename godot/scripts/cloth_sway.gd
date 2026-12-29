class_name ClothSway
extends RefCounted
## What hangs loose on a person: coat hems, skirts and aprons, the end of a scarf, and the bobble, floppy tip or ponytail on top. Each gets a bone that copies
## the one it hung from (a leg, the head) exactly, then lags behind on a spring as the body sets off, turns, stops and bobs; so
## anyone standing or sitting still looks as they did without it. TripoSkin makes one per person and steps it after the pose.

## model -> [how far down from the very top it is loose, how gradually, or a ponytail's front edge (z)]
const TIPS := {"crowd6": [0.085, 0.02], "crowd13": [0.085, 0.02], "granddaughter": [0.085, 0.02], "grandson_bobble": [0.085, 0.02],
	"hollis": [0.075, 0.02], "linnea": [0.085, 0.02], "pip": [0.085, 0.02], "santa": [0.14, 0.12], "elf": [0.14, 0.12],
	"wizard": [0.36, 0.34], "skier": [0.10, 0.45, -0.17]}
## model -> [left edge, right edge, lowest point] of the scarf's end down the chest (m, the person's own x and y)
const TAILS := {"antlers": [0.015, 0.13, 0.88], "bergstrom": [-0.16, -0.06, 0.90], "crowd10": [-0.126, -0.02, 0.88], "crowd11": [-0.126, -0.02, 0.89],
	"crowd2": [-0.126, -0.02, 0.88], "crowd5": [-0.126, -0.02, 0.89], "crowd6": [-0.126, -0.02, 0.88], "crowd7": [-0.126, -0.02, 0.89],
	"girl": [0.026, 0.144, 0.88], "granddaughter": [0.016, 0.124, 0.885], "granddaughter_muffs": [0.016, 0.124, 0.885], "granddaughter_ski": [0.016, 0.124, 0.885],
	"granddaughter_trapper": [0.016, 0.124, 0.885], "grandson": [-0.126, -0.016, 0.90], "grandson_bobble": [-0.126, -0.016, 0.90],
	"grandson_muffs": [-0.126, -0.016, 0.90], "grandson_ski": [-0.126, -0.016, 0.90], "haverly": [-0.126, -0.02, 0.91], "hazel": [-0.15, -0.01, 0.80], "hiker": [-0.05, 0.114, 0.80],
	"inge": [-0.13, -0.006, 0.85], "linnea": [-0.13, -0.02, 0.86], "mara": [0.016, 0.14, 0.83], "pip": [0.006, 0.114, 0.87],
	"tobin": [0.064, 0.166, 0.85], "traveler": [0.03, 0.134, 0.87], "wren": [-0.13, -0.02, 0.90], "gentleman": [-0.074, 0.086, 0.78]}
const KNOT := 1.22         ## how high a scarf's end starts to hang
const TAIL := {"k": 70.0, "c": 4.0, "gain": 0.022, "drag": 0.03, "most": 0.13}
const HEM := {"k": 55.0, "c": 5.5, "gain": 0.022, "drag": 0.055, "most": 0.16}   ## a spring: stiffness, damping, rad per m/s2, rad per m/s, rad
const TIP := {"k": 190.0, "c": 5.0, "gain": 0.75, "drag": 0.0, "most": 0.5}
const NEAR := 14.0         ## m: farther off nobody sees a hem

var hem := Vector2.ZERO    ## how far it hangs out of true: x to the side, y forward, the person's own way round (rad)
var tip := Vector2.ZERO
var tail := Vector2.ZERO   ## the scarf: y is only ever off the chest
var _sk: TripoSkin
var _hems := []            ## [bone, the leg's bone]
var _tip := -1
var _head := -1
var _tip_rel := Transform3D.IDENTITY   ## the tip's bone at rest, in the head's
var _tail := false         ## the tip is a ponytail
var _scarf := -1
var _torso := -1
var _scarf_rel := Transform3D.IDENTITY
var _box := []
var _hv := Vector2.ZERO
var _tv := Vector2.ZERO
var _sv := Vector2.ZERO
var _p := Vector3.INF
var _v := Vector3.ZERO
var _q := Vector3.INF
var _qv := Vector3.ZERO
var _yaw := 0.0
var _spec := []
var _top := 0.0


func _init(sk: TripoSkin) -> void:
	_sk = sk
	var sl := sk.skel
	for s in ["L", "R"]:
		var leg := sl.find_bone("b_Leg" + s)
		if leg < 0:
			return
		_hems.append([_bone(sl, "b_Hem" + s, leg, sl.get_bone_global_rest(leg)), leg])
	_head = sl.find_bone("b_Head")
	var mi: MeshInstance3D = null
	for m in sk.person.find_children("*", "MeshInstance3D", true, false):
		if m.skin:
			mi = m
	if mi == null or _head < 0:
		return
	var who := String(mi.mesh.resource_path).get_file().get_slice(".", 0)
	if who == "":
		who = String(sk.person.scene_file_path).get_file().get_basename()
	_box = TAILS.get(who, [])
	_torso = sl.find_bone("b_Torso")
	if not _box.is_empty() and _torso >= 0:
		_scarf = _bone(sl, "b_Scarf", _torso, sk._skel_inv * Transform3D(Basis.IDENTITY, Vector3((_box[0] + _box[1]) * 0.5, KNOT, 0.16)))
		_scarf_rel = sl.get_bone_global_rest(_torso).affine_inverse() * sl.get_bone_global_rest(_scarf)
	_spec = TIPS.get(who, [])
	if _spec.is_empty():
		return
	_top = (sk._rel(mi) * mi.mesh.get_aabb()).end.y
	_tail = _spec.size() > 2
	var at := Vector3(0, _top - _spec[0], _spec[2] if _tail else -0.05)
	_tip = _bone(sl, "b_Tip", _head, sk._skel_inv * Transform3D(Basis.IDENTITY, at))
	_tip_rel = sl.get_bone_global_rest(_head).affine_inverse() * sl.get_bone_global_rest(_tip)


static func _bone(sl: Skeleton3D, nm: String, like: int, rest: Transform3D) -> int:
	var b := sl.add_bone(nm)
	var up := sl.get_bone_parent(like)
	sl.set_bone_parent(b, up)
	sl.set_bone_rest(b, sl.get_bone_global_rest(up).affine_inverse() * rest if up >= 0 else rest)
	return b


## The weights of what hangs go from the leg to its hem bone, and of the bobble from the head to the tip.
func loosen(vs: PackedVector3Array, xf: Transform3D, bo: PackedInt32Array, we: PackedFloat32Array, per: int, hang: PackedFloat32Array, idx: Dictionary) -> void:
	for v in vs.size():
		if _scarf >= 0 and idx.has("Scarf"):
			var q := xf * vs[v]
			if q.z > 0.0 and q.y < KNOT and q.y > _box[2] - 0.05:
				var k := smoothstep(KNOT, _box[2] + 0.06, q.y) * smoothstep(_box[2] - 0.05, _box[2] - 0.01, q.y) \
					* smoothstep(0.03, 0.006, maxf(_box[0] - q.x, q.x - _box[1]))
				if k > 0.02:
					_give(bo, we, v, per, idx.Torso, idx.Scarf, k)
					continue
		if hang[v] > 0.02:
			for s in ["L", "R"]:
				if idx.has("Hem" + s):
					_give(bo, we, v, per, idx["Leg" + s], idx["Hem" + s], hang[v])
		elif _tip >= 0 and idx.has("Tip"):
			var p := xf * vs[v]
			var k := smoothstep(_top - _spec[0], _top - _spec[0] + _spec[1], p.y)
			if _tail:   # behind the head, the more the farther down
				k = (1.0 - smoothstep(_spec[2] - 0.04, _spec[2], p.z)) * smoothstep(_top - _spec[0], _top - _spec[0] - _spec[1], p.y)
			if k > 0.02:
				_give(bo, we, v, per, idx.Head, idx.Tip, k)


## `k` of the share bone `a` has in `v` goes to `b`: all but a sliver by renaming, else into the smallest slot.
static func _give(bo: PackedInt32Array, we: PackedFloat32Array, v: int, per: int, a: int, b: int, k: float) -> void:
	var from := -1
	var low := 0
	for i in per:
		if bo[v * per + i] == a and we[v * per + i] > 0.0:
			from = i
		if we[v * per + i] < we[v * per + low]:
			low = i
	if from < 0:
		return
	if k > 0.97 or low == from:
		if k > 0.5:
			bo[v * per + from] = b
		return
	var had := we[v * per + from]
	var lost := we[v * per + low]
	bo[v * per + low] = b
	we[v * per + low] = had * k + lost   # a slot that was in use was the least of them
	we[v * per + from] = had * (1.0 - k)


func step(dt: float) -> void:
	if _hems.is_empty() or dt <= 0.0:
		return
	var sl := _sk.skel
	var body := _sk.person.get_global_transform_interpolated()
	var cam := sl.get_viewport().get_camera_3d() if sl.is_inside_tree() else null
	if cam == null or dt > 0.1 or cam.global_position.distance_squared_to(body.origin) > NEAR * NEAR:
		hem = Vector2.ZERO
		tip = Vector2.ZERO
		tail = Vector2.ZERO
		_p = Vector3.INF
	else:
		_swing(body, dt)
	var turn := Basis(Vector3.RIGHT, -hem.y) * Basis(Vector3.BACK, hem.x)
	for h in _hems:
		var x := sl.get_bone_global_pose(h[1])
		sl.set_bone_global_pose(h[0], Transform3D(turn * x.basis, x.origin))
	if _scarf >= 0:
		var s := sl.get_bone_global_pose(_torso) * _scarf_rel
		sl.set_bone_global_pose(_scarf, Transform3D(Basis(Vector3.RIGHT, -maxf(0.0, tail.y)) * Basis(Vector3.BACK, tail.x) * s.basis, s.origin))
	if _tip >= 0:
		var t := sl.get_bone_global_pose(_head) * _tip_rel
		var down := -1.0 if _tail else 1.0   # a ponytail hangs, a bobble stands
		sl.set_bone_global_pose(_tip, Transform3D(Basis(Vector3.RIGHT, tip.y * down) * Basis(Vector3.BACK, -tip.x * down) * t.basis, t.origin))


func _swing(body: Transform3D, dt: float) -> void:
	var turn := body.basis.orthonormalized()
	var yaw := atan2(turn.z.x, turn.z.z)
	var head := body * (_sk.skel.get_bone_global_pose(_head).origin if _head >= 0 else Vector3.UP)
	if _p == Vector3.INF or _p.distance_to(body.origin) > 1.0:
		_p = body.origin
		_q = head
		_v = Vector3.ZERO
		_qv = Vector3.ZERO
		_yaw = yaw
	var ease := 1.0 - exp(-dt * 18.0)
	var v0 := _v
	_v = _v.lerp((body.origin - _p) / dt, ease)
	_p = body.origin
	var spin := wrapf(yaw - _yaw, -PI, PI) / dt
	_yaw = yaw
	var v := turn.inverse() * _v
	var a := turn.inverse() * ((_v - v0) / dt)
	hem = _spring(hem, dt, HEM, Vector2(a.x, a.z), Vector2(v.x + clampf(spin, -4.0, 4.0) * 0.5, v.z), 0)
	hem.y = minf(hem.y, 0.07)   # a raised knee is already pushing the front of it out
	if _tip >= 0 or _scarf >= 0:
		var q0 := _qv
		_qv = _qv.lerp((head - _q) / dt, ease)
		_q = head
		var ta := turn.inverse() * ((_qv - q0) / dt)
		tip = _spring(tip, dt, TIP, Vector2(ta.x, ta.z - ta.y * 0.35), Vector2.ZERO, 1)
		tail = _spring(tail, dt, TAIL, Vector2(ta.x, ta.z + ta.y * 0.6), Vector2(v.x + clampf(spin, -4.0, 4.0) * 0.5, -absf(v.z) * 0.5), 2)


func _spring(x: Vector2, dt: float, S: Dictionary, acc: Vector2, vel: Vector2, which: int) -> Vector2:
	var w: Vector2 = [_hv, _tv, _sv][which]
	var n := ceili(dt * 120.0)
	var h := dt / n
	for i in n:
		w += (-(x + vel * S.drag) * S.k - w * S.c - acc.limit_length(14.0) * S.gain * (6.0 if which == 1 else S.k)) * h
		x = (x + w * h).limit_length(S.most)
	if which == 0:
		_hv = w
	elif which == 1:
		_tv = w
	else:
		_sv = w
	return x
