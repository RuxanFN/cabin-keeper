class_name TripoSkin
extends Node
## A Tripo person (assets/models/tripo/*.glb, built by tools/tripo/stage3.py) is one skinned mesh. Guest still poses the
## plain joint nodes people.gltf has (Torso, Head, ArmL, ElbowL, LegL, KneeL...); this copies them onto the bones
## (b_Torso...) after Guest has moved them each frame.

var skel: Skeleton3D
var person: Node3D
var pairs := []   ## [bone index, joint, joint-to-bone offset at rest], parents before children
var _skel_inv: Transform3D
static var _cloth := {}   ## original mesh -> its re-weighted copy (built once per model, shared by every body)
static var _bodies := {}  ## original mesh -> its measured body (below)
var guest: Node = null    ## the Guest wearing this body: its hands are kept out of the body each frame
## Measured from the model at rest, in the torso's space, so poses written for people.gltf's slim body fit this one:
## `zf`/`zb`: the torso's front and back (z) per GRID cell of x and y, `hand_r`: the mitten's size, `mouth`: the front of
## the face at the mouth, in the head's space.
var body := {}
const GRID := 0.03


func _init(p: Node3D) -> void:
	person = p
	skel = p.find_children("*", "Skeleton3D", true, false)[0]
	process_priority = 100   # after Guests has posed everyone this frame
	_skel_inv = _rel(skel).affine_inverse()
	for i in skel.get_bone_count():
		var j := p.find_child(skel.get_bone_name(i).trim_prefix("b_"), true, false) as Node3D
		if j:
			pairs.append([_depth(i), i, j, _rel(j).affine_inverse() * skel.get_bone_global_rest(i)])
	pairs.sort_custom(func(a, b): return a[0] < b[0])   # set_bone_global_pose reads the parent's pose
	assert(pairs.size() == 10, "a Tripo person needs all ten joints")
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			if not _cloth.has(mi.mesh):
				_cloth[mi.mesh] = _reweight(mi)
				_bodies[mi.mesh] = _measure(mi, _cloth[mi.mesh])
			body = _bodies[mi.mesh]
			mi.mesh = _cloth[mi.mesh]


## stage3.py splits everything below the hips between the legs at a 6 cm line down the middle, so a long coat, skirt,
## cape or apron tore open between the knees as they parted (walking) and sitting pulled the back of a skirt forward
## through the seat. As Biscuit's hips are weighted across (cat_rig.gd), cloth here is weighted by how far it hangs
## from the legs: on a leg it stays with that leg as before; further out it blends left to right across the full hip
## width, leaves the knee to the thigh (cloth does not fold at the knee) and gives part of its share to the hips, most
## of it behind the legs (so a seat does not pull a skirt's back forward through it; the front still lies on the lap).
## The snowman's ball has no legs in it at all. Only the leg weights change; arms and head stay as stage3 made them.
func _reweight(mi: MeshInstance3D) -> Mesh:
	var src: Mesh = mi.mesh
	var sk: Skin = mi.skin
	var idx := {}
	for i in sk.get_bind_count():
		idx[String(sk.get_bind_name(i)).trim_prefix("b_")] = i
	for j in ["Torso", "LegL", "LegR", "KneeL", "KneeR"]:
		if not idx.has(j):
			return src
	var hipL := _rel(person.find_child("LegL", true, false) as Node3D).origin
	var hipR := _rel(person.find_child("LegR", true, false) as Node3D).origin
	var knee_y := _rel(person.find_child("KneeL", true, false) as Node3D).origin.y
	var xl := absf(hipL.x - hipR.x) / 2.0
	var rl := xl * 0.95                # a leg's own radius: chibi legs touch in the middle
	var no_legs := String(src.resource_path).contains("snowman")
	var xf := _rel(mi)
	var leg_z := _leg_z(src, xf, idx, knee_y, hipL.x, rl)
	var A := _arm_bones(idx)
	for a: Dictionary in A:   # the sleeve's and mitten's radius: where most vertices fully on that bone sit from it
		var du := []
		var dm := []
		for si in src.get_surface_count():
			var ar := src.surface_get_arrays(si)
			var vv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bb: PackedInt32Array = ar[Mesh.ARRAY_BONES]
			var ww: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var pr := bb.size() / maxi(1, vv.size())
			for v in vv.size():
				var q := xf * vv[v]
				if bb[v * pr] == a.a and ww[v * pr] > 0.95:
					du.append(_seg(q, a.s, a.e).x)
				elif bb[v * pr] == a.el and ww[v * pr] > 0.95:
					var f := _seg(q, a.e, a.h)
					if f.y > 0.6:
						dm.append(f.x)
		du.sort()
		dm.sort()
		a.ra = du[int(du.size() * 0.85)] if du.size() > 8 else 0.08
		a.rm = maxf(a.ra, dm[int(dm.size() * 0.85)] if dm.size() > 8 else 0.08)
	var neck_y := (person.find_child("Head", true, false) as Node3D).position.y
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / maxi(1, vs.size())
		for v in vs.size():
			var w := {}
			for k in per:
				var b := bo[v * per + k]
				w[b] = w.get(b, 0.0) + we[v * per + k]
			var p := xf * vs[v]
			var moved := _arm_only(w, p, A, idx, neck_y)
			var lL: float = w.get(idx.LegL, 0.0) + w.get(idx.KneeL, 0.0)
			var lR: float = w.get(idx.LegR, 0.0) + w.get(idx.KneeR, 0.0)
			var legs := lL + lR
			if legs < 0.002:
				if moved:
					_write(w, bo, we, v, per)
				continue
			var kf: float = (w.get(idx.KneeL, 0.0) + w.get(idx.KneeR, 0.0)) / legs
			var toe := 0.14 * (1.0 - smoothstep(0.3 * knee_y, 0.6 * knee_y, p.y))   # a boot's toe reaches this far in front of its leg
			var dz := p.z - leg_z
			dz = maxf(0.0, dz - toe) if dz > 0.0 else dz
			var d := minf(Vector2(p.x - hipL.x, dz).length(), Vector2(p.x - hipR.x, dz).length())
			var on := 1.0 - smoothstep(rl, rl + 0.06, d)      # 1 on a leg, 0 on cloth hanging clear of them
			var hard := lL / legs                             # stage3's own left share
			var soft := smoothstep(-1.4 * xl, 1.4 * xl, p.x * signf(hipL.x))
			var side := on * hard + (1.0 - on) * soft
			var back := 1.0 - smoothstep(-0.04, 0.06, p.z - leg_z)   # cloth behind the legs; in front it rides on the lap
			var keep := legs * (on + (1.0 - on) * (1.0 - (0.15 + 0.4 * back) * smoothstep(rl, rl + 0.16, d)))
			if no_legs:
				keep = 0.0
			var knee := kf * on
			w[idx.Torso] = w.get(idx.Torso, 0.0) + legs - keep
			w[idx.LegL] = keep * side * (1.0 - knee)
			w[idx.KneeL] = keep * side * knee
			w[idx.LegR] = keep * (1.0 - side) * (1.0 - knee)
			w[idx.KneeR] = keep * (1.0 - side) * knee
			_write(w, bo, we, v, per)
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(si, src.surface_get_material(si))
	return out


## Where the legs really are front to back: the middle of the shins, by depth. stage3 puts the hip joints at the body's
## median depth, which a big pack pulls back behind the legs (the hiker's), and then his boots read as hanging cloth.
static func _leg_z(src: Mesh, xf: Transform3D, idx: Dictionary, knee_y: float, hx: float, rl: float) -> float:
	var zs := []
	for si in src.get_surface_count():
		var ar := src.surface_get_arrays(si)
		var vv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var bb: PackedInt32Array = ar[Mesh.ARRAY_BONES]
		var ww: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
		var pr := bb.size() / maxi(1, vv.size())
		for v in vv.size():
			var q := xf * vv[v]
			if q.y > 0.35 * knee_y and q.y < knee_y and absf(absf(q.x) - absf(hx)) < rl and ww[v * pr] > 0.9 \
					and bb[v * pr] in [idx.KneeL, idx.KneeR]:
				zs.append(q.z)
	if zs.size() < 8:
		return 0.0
	zs.sort()
	return (zs[int(zs.size() * 0.1)] + zs[int(zs.size() * 0.9)]) / 2.0   # the middle of the shin's front and back


## The top `per` influences of `w` (bone -> weight), renormalised, into vertex `v`.
static func _write(w: Dictionary, bo: PackedInt32Array, we: PackedFloat32Array, v: int, per: int) -> void:
	var top := w.keys()
	top.sort_custom(func(a, b): return w[a] > w[b])
	var sum := 0.0
	for k in mini(per, top.size()):
		sum += w[top[k]]
	for k in per:
		var has := k < top.size()
		bo[v * per + k] = top[k] if has else 0
		we[v * per + k] = (w[top[k]] / sum) if has and sum > 0.0 else 0.0


## Each arm's shoulder, elbow and mitten at rest (stage3 builds them unturned), its bone indices, and the sleeve's and the
## mitten's radius: the distances most of the vertices fully on that arm sit from its two bones.
func _arm_bones(idx: Dictionary) -> Array:
	var out := []
	for k in ["L", "R"]:
		var sh := (person.find_child("Arm" + k, true, false) as Node3D).position
		var el := sh + (person.find_child("Elbow" + k, true, false) as Node3D).position
		var hd := el + (person.find_child("Hand" + k, true, false) as Node3D).position
		out.append({"s": sh, "e": el, "h": hd, "a": idx.get("Arm" + k, -1), "el": idx.get("Elbow" + k, -1), "ra": 0.0, "rm": 0.0})
	return out


## stage3 weights the arm by its span across the T-pose, so hair, a collar or a pack strap sitting by the shoulder moved
## with the arm (the skier's ponytail swung with her elbow). An arm vertex is the arm's only when it lies on the arm: near
## the bones from shoulder to mitten, no further out than the sleeve (or, along the forearm, the mitten) is thick. The rest
## of its arm share goes back to the body (or the head above the neck). Returns whether `w` changed.
func _arm_only(w: Dictionary, p: Vector3, A: Array, idx: Dictionary, neck_y: float) -> bool:
	var moved := false
	for a: Dictionary in A:
		if a.a < 0 or a.el < 0:
			continue
		var share: float = w.get(a.a, 0.0) + w.get(a.el, 0.0)
		if share < 0.002:
			continue
		if a.ra == 0.0:
			return false   # radii not measured yet (the first pass)
		var up := _seg(p, a.s, a.e)
		var fo := _seg(p, a.e, a.h)
		var d: float = minf(up.x, fo.x)
		var lim: float = a.ra if up.x < fo.x else lerpf(a.ra, a.rm, fo.y)
		var keep := 1.0 - smoothstep(lim * 1.3, lim * 1.8, d)
		if up.x < fo.x:   # by the shoulder: what lies inside its line and behind it is the back (hair, a hood, a pack), not arm
			var inside := smoothstep(0.0, a.ra, absf(a.s.x) - absf(p.x))
			keep *= 1.0 - inside * smoothstep(a.ra * 0.5, a.ra * 1.1, a.s.z - p.z)
			keep *= 1.0 - inside * smoothstep(neck_y - 0.02, neck_y + 0.03, p.y)   # and above the neck it is the head's (a hat's tip)
		if keep > 0.999:
			continue
		var gone := share * (1.0 - keep)
		w[a.a] = w.get(a.a, 0.0) * keep
		w[a.el] = w.get(a.el, 0.0) * keep
		var to: int = idx.get("Head", idx.Torso) if p.y > neck_y else idx.Torso
		w[to] = w.get(to, 0.0) + gone
		moved = true
	return moved


## (distance from `p` to the segment a-b, how far along it the nearest point is 0..1)
static func _seg(p: Vector3, a: Vector3, b: Vector3) -> Vector2:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(1e-6, ab.length_squared()), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t), t)


## The body measured at rest from the re-weighted mesh `m`: see `body`.
func _measure(mi: MeshInstance3D, m: Mesh) -> Dictionary:
	var sk: Skin = mi.skin
	var names := {}
	for i in sk.get_bind_count():
		names[i] = String(sk.get_bind_name(i)).trim_prefix("b_")
	var xf := _rel(mi)
	var head_y := (person.find_child("Head", true, false) as Node3D).position.y
	var zf := {}
	var zb := {}
	var xw := {}
	var face := []   # [y, z] of the head's front strip
	var front := []  # [p, normal] across the head's front (for surf)
	var hand_d := []
	var hl := (person.find_child("ArmL", true, false) as Node3D).position + (person.find_child("ElbowL", true, false) as Node3D).position \
		+ (person.find_child("HandL", true, false) as Node3D).position
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var per := bo.size() / maxi(1, vs.size())
		for v in vs.size():
			var p := xf * vs[v]
			var top: String = names.get(bo[v * per], "")
			var tw := we[v * per]
			if top == "Torso" and tw > 0.6:
				var c := Vector2i(floori(p.x / GRID), floori(p.y / GRID))
				zf[c] = maxf(zf.get(c, -INF), p.z)
				zb[c] = minf(zb.get(c, INF), p.z)
			if top in ["Torso", "LegL", "LegR", "KneeL", "KneeR"] and tw > 0.5:   # the standing body, for the arms to hang beside
				var sc := Vector2i(floori(p.x / GRID), floori(p.y / GRID))
				var zr: Vector2 = xw.get(sc, Vector2(INF, -INF))
				xw[sc] = Vector2(minf(zr.x, p.z), maxf(zr.y, p.z))
			elif top == "Head" and tw > 0.6:
				if absf(p.x) < 0.04:
					face.append(Vector2(p.y, p.z))
				var nn := (xf.basis * ns[v]).normalized()
				if nn.z > 0.3 and absf(p.x) < 0.2:
					front.append([p, nn])
			elif top == "ElbowL" and tw > 0.9 and p.distance_to(hl) < 0.2:
				hand_d.append(p.distance_to(hl))
	hand_d.sort()
	var hand_r: float = hand_d[int(hand_d.size() * 0.8)] if hand_d.size() > 8 else 0.07
	# the mouth: a tenth of a metre above the neck joint (the heads are chibi big), at the front of the face there
	var my := head_y + MOUTH_UP
	var mz := -INF
	for f: Vector2 in face:
		if absf(f.x - my) < 0.03:
			mz = maxf(mz, f.y)
	if mz == -INF:
		mz = 0.15
	var out := {"zf": zf, "zb": zb, "xw": xw, "hand_r": hand_r, "mouth": Vector3(0, MOUTH_UP, mz + 0.015)}
	out.front = front
	return out


## Where the face's surface is at (x, y) in person space: [z, normal] of the head's front there (for the lids and mouth).
func surf(x: float, y: float) -> Array:
	var z := -INF
	var n := Vector3.ZERO
	for r in [0.008, 0.016, 0.03]:
		for q in body.front:
			if absf(q[0].x - x) < r and absf(q[0].y - y) < r:
				z = maxf(z, q[0].z)
				n += q[1]
		if z > -INF:
			break
	return [z if z > -INF else 0.15, n.normalized() if n != Vector3.ZERO else Vector3.BACK]


const MOUTH_UP := 0.1


## How far (rotation about z, outward +) the left arm hangs from its rest at a stand: stage3 swings the arms down only until
## they clear the chest, which left wide arms (the queen's 29 degrees). Brought in until the forearm or mitten would touch the
## body beside it (`xw`: the standing body's depth range per x, y cell) (or 8 degrees from straight down), less a hair of air. The right arm mirrors it.
func arm_hang() -> float:
	if body.is_empty():
		return 0.07
	var sh := (person.find_child("ArmL", true, false) as Node3D).position
	var el := sh + (person.find_child("ElbowL", true, false) as Node3D).position
	var hd := el + (person.find_child("HandL", true, false) as Node3D).position
	var r: float = body.hand_r
	var xw: Dictionary = body.xw
	var a0 := atan2(hd.x - sh.x, sh.y - hd.y)   # the rest angle from straight down
	var best := 0.0
	var rz := 0.0
	while a0 + rz > 0.14:
		rz -= 0.02
		var b := Basis(Vector3.BACK, rz)
		var hit := false
		for f in [0.5, 0.75, 1.0]:   # along the forearm to the mitten's centre
			var q: Vector3 = sh + b * (el.lerp(hd, f) - sh)
			var rr: float = r * (0.6 + 0.4 * f) * 0.85
			for cx in range(floori((q.x - rr) / GRID), floori((q.x + rr) / GRID) + 1):
				for cy in range(floori((q.y - rr) / GRID), floori((q.y + rr) / GRID) + 1):
					var zr: Vector2 = xw.get(Vector2i(cx, cy), Vector2(INF, -INF))
					if q.z > zr.x - rr * 0.5 and q.z < zr.y + rr * 0.5:   # body at this spot, level with the arm (a pack behind it is not)
						hit = true
		if hit:
			break
		best = rz
	return best + 0.02 if best < 0.0 else 0.07


## Where a mitten centred at `p` (torso space) has to be not to sink into the body: pushed straight out in front of the
## torso when it is inside it (cells of the body within the mitten's reach, at the mitten's own x). Unchanged if clear.
func clear(p: Vector3) -> Vector3:
	if body.is_empty():
		return p
	var r: float = body.hand_r
	var zf: Dictionary = body.zf
	var zb: Dictionary = body.zb
	var cx := floori(p.x / GRID)
	var front := -INF
	var back := INF
	for dy in range(floori((p.y - r * 0.6) / GRID), floori((p.y + r * 0.6) / GRID) + 1):
		for dx in [cx - 1, cx, cx + 1]:
			var c := Vector2i(dx, dy)
			if zf.has(c):
				front = maxf(front, zf[c])
				back = minf(back, zb[c])
	if front == -INF or not zf.has(Vector2i(cx, floori(p.y / GRID))):
		return p   # beside the body, not in front of it
	if p.z >= front + r * 0.75 or p.z < back:
		return p   # clear in front, or behind the back
	return Vector3(p.x, p.y, front + r * 0.75)


func _depth(i: int) -> int:
	var d := 0
	while skel.get_bone_parent(i) >= 0:
		i = skel.get_bone_parent(i)
		d += 1
	return d


## `n`'s transform in the person's space (works off the tree too, unlike global_transform).
func _rel(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != person:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _process(_dt: float) -> void:
	if guest:
		guest.clear_hands()
	for p in pairs:
		skel.set_bone_global_pose(p[1], _skel_inv * _rel(p[2]) * p[3])
