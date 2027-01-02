class_name TripoSkin
extends Node
## A Tripo person (assets/models/tripo/*.glb, built by tools/tripo/stage3.py) is one skinned mesh. Guest still poses the
## plain joint nodes (Torso, Head, ArmL, ElbowL, LegL, KneeL...); this copies them onto the bones
## (b_Torso...) after Guest has moved them each frame.

var skel: Skeleton3D
var person: Node3D
var eyes: Node3D      ## the head's space on the skeleton: the eyes' decals go here, not on the head joint. The joint is drawn a little apart from the bones (physics interpolation), so on it they slid over the face, and jumped after each blink
var _head := []       ## the head's entry in `pairs`
var pairs := []   ## [bone index, joint, joint-to-bone offset at rest], parents before children
var _skel_inv: Transform3D
static var lock := Mutex.new()   ## held for the shared tables below and Guest._bare: the loading screen builds bodies on several threads (TownLife._warm)
static var _cloth := {}   ## original mesh -> its re-weighted copy (built once per model, shared by every body)
static var _bodies := {}  ## original mesh -> its measured body (below)
var drawn := false        ## the joints are posed on physics frames (KeeperBody; a guest's `gaiter.in_physics` says so itself)
var posed := false        ## someone else places the arms and hands (CarCockpit); the face still blinks
var guest: Node = null    ## the Guest wearing this body: its hands are kept out of the body each frame
## Measured from the model at rest, in the torso's space, so poses written for a slim body fit this one:
## `zf`/`zb`: the torso's front and back (z) per GRID cell of x and y, `hand_r`: the mitten's size, `mouth`: the front of
## the face at the mouth, in the head's space.
var body := {}
const GRID := 0.03


func _init(p: Node3D) -> void:
	person = p
	skel = p.find_children("*", "Skeleton3D", true, false)[0]
	process_priority = 100   # after Guests has posed everyone this frame
	_skel_inv = _rel(skel).affine_inverse()
	if not p.find_children("Knee*", "Node3D", true, false).is_empty():
		_add_feet()
		sway = ClothSway.new(self)
	for i in skel.get_bone_count():
		var j := p.find_child(skel.get_bone_name(i).trim_prefix("b_"), true, false) as Node3D
		if j:
			pairs.append([_depth(i), i, j, _rel(j).affine_inverse() * skel.get_bone_global_rest(i)])
	pairs.sort_custom(func(a, b): return a[0] < b[0])   # set_bone_global_pose reads the parent's pose
	assert(pairs.size() >= 10, "a Tripo person needs at least its ten body joints")
	_head = pairs.filter(func(a): return a[2].name == "Head")[0]
	eyes = Node3D.new()
	eyes.name = "Eyes"
	eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed with the bones each frame, like the face itself
	eyes.transform = _skel_inv * _rel(_head[2])
	skel.add_child(eyes)
	for k in ["L", "R"]:
		var f := p.find_child("Fing" + k, true, false) as Node3D
		fingers.append(f)
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			_bind_feet(mi)
			lock.lock()
			var known := _cloth.has(mi.mesh)
			lock.unlock()
			if not known:
				var cloth := _reweight(mi)
				var measured := _measure(mi, cloth)
				lock.lock()
				_cloth[mi.mesh] = cloth
				_bodies[mi.mesh] = measured
				lock.unlock()
			lock.lock()
			body = _bodies[mi.mesh]
			mi.mesh = _cloth[mi.mesh]
			lock.unlock()
			if mi.mesh.has_meta("soles"):
				var hz := _rel(person.find_child("LegL", true, false) as Node3D).origin.z
				foot.heel = mi.mesh.get_meta("soles")[0] - hz
				foot.toe = mi.mesh.get_meta("soles")[1] - hz
				foot.sole = mi.mesh.get_meta("sole")


## stage3 stops at the knee, so a boot stayed square to its shin: tiptoe behind, toes up in front, never flat but once. An
## ankle joint and its bone under each knee; `_reweight` gives them the boot below the ankle, blended up its shaft.
var sway: ClothSway = null   ## coat hems, skirts and hat bobbles that swing (cloth_sway.gd)
var foot := {}   ## Gait's: {nodes, ankle, heel, toe, sole}
func _add_feet() -> void:
	var hip := (person.find_child("LegL", true, false) as Node3D).position.y
	foot = {"nodes": [], "ankle": Gait.ANKLE * hip}
	for s in ["L", "R"]:
		var knee := person.find_child("Knee" + s, true, false) as Node3D
		var f := Node3D.new()
		f.name = "Foot" + s
		knee.add_child(f)
		f.position = Vector3(0, foot.ankle - _rel(knee).origin.y, 0)
		foot.nodes.append(f)
		var kb := skel.find_bone("b_Knee" + s)
		var b := skel.add_bone("b_Foot" + s)
		skel.set_bone_parent(b, kb)
		skel.set_bone_rest(b, skel.get_bone_global_rest(kb).affine_inverse() * (_skel_inv * _rel(f)))


static var _skins := {}   ## each model's skin, with the ankle bones bound too
func _bind_feet(mi: MeshInstance3D) -> void:
	if foot.is_empty():
		return
	lock.lock()
	if not _skins.has(mi.skin):
		var sk: Skin = mi.skin.duplicate()
		for i in mi.skin.get_bind_count():
			var n := String(sk.get_bind_name(i))
			if n.begins_with("b_Knee"):
				var f := "b_Foot" + n.right(1)
				sk.add_named_bind(f, skel.get_bone_global_rest(skel.find_bone(f)).affine_inverse() * skel.get_bone_global_rest(skel.find_bone(n)) * sk.get_bind_pose(i))
			var loose: String = {"b_LegL": "b_HemL", "b_LegR": "b_HemR", "b_Head": "b_Tip", "b_Torso": "b_Scarf"}.get(n, "")
			if loose != "" and skel.find_bone(loose) >= 0:
				sk.add_named_bind(loose, skel.get_bone_global_rest(skel.find_bone(loose)).affine_inverse() * skel.get_bone_global_rest(skel.find_bone(n)) * sk.get_bind_pose(i))
		_skins[mi.skin] = sk
	mi.skin = _skins[mi.skin]
	lock.unlock()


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
	var big_feet := ["yeti", "bergstrom"].any(func(k): return String(src.resource_path).contains(k))   # broader than a boot, and no cloth below the knee
	var xf := _rel(mi)
	var leg_z := _leg_z(src, xf, idx, knee_y, hipL.x, rl)
	var A := _arm_bones(idx)
	for a: Dictionary in A:   # the arm's real depth: stage3 puts its joints at the body's median depth, which a pack pulls back
		var zs := []
		for si in src.get_surface_count():
			var ar := src.surface_get_arrays(si)
			var vv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bb: PackedInt32Array = ar[Mesh.ARRAY_BONES]
			var ww: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var pr := bb.size() / maxi(1, vv.size())
			for v in vv.size():
				var q := xf * vv[v]
				if bb[v * pr] == a.el and ww[v * pr] > 0.95 and _seg(q, a.e, a.h).y > 0.2 and _seg(q, a.e, a.h).y < 0.7:
					zs.append(q.z)
		if zs.size() > 16:
			zs.sort()
			var dz: float = (zs[int(zs.size() * 0.05)] + zs[int(zs.size() * 0.95)]) / 2.0 - a.s.z
			if dz < 0.04 and dz > -0.09:
				continue   # a pack or cape behind pulls the line back, a big belly and beard (Santa's) forward; small offsets keep stage3's line
			for k in ["s", "e", "h"]:
				a[k] = a[k] + Vector3(0, 0, dz)
			a.side = signf(dz)   # and the sleeve is measured on the side away from the pack or belly, which stage3 put on the arm too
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
				if bb[v * pr] == a.a and ww[v * pr] > 0.95 and (q.z - a.s.z) * a.get("side", 0.0) >= 0.0:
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
	var ankle: float = foot.ankle
	var soles := []
	var flat := PackedVector2Array()   # the same points from the ankle: x outward, y forward, both feet on one
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var per := bo.size() / maxi(1, vs.size())
		var hang := PackedFloat32Array()   # how freely each point hangs from the hips
		hang.resize(vs.size())
		for v in vs.size():
			var w := {}
			for k in per:
				var b := bo[v * per + k]
				w[b] = w.get(b, 0.0) + we[v * per + k]
			var p := xf * vs[v]
			var moved := _arm_only(w, p, (xf.basis * ns[v]).normalized().y, A, idx, neck_y)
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
			on = maxf(on, 1.0 - smoothstep(ankle * 0.7, ankle * 1.1, p.y))   # down at the ground it is all boot: a wide heel read as cloth and tore off the sole
			if big_feet:
				on = maxf(on, 1.0 - smoothstep(0.8 * knee_y, knee_y, p.y))
			var hard := lL / legs                             # stage3's own left share
			var soft := smoothstep(-1.4 * xl, 1.4 * xl, p.x * signf(hipL.x))
			var side := on * hard + (1.0 - on) * soft
			var back := 1.0 - smoothstep(-0.04, 0.06, p.z - leg_z)   # cloth behind the legs; in front it rides on the lap
			var keep := legs * (on + (1.0 - on) * (1.0 - (0.15 + 0.4 * back) * smoothstep(rl, rl + 0.16, d)))
			if no_legs:
				keep = 0.0
			hang[v] = 0.0 if no_legs or big_feet else 1.0 - on
			var knee := kf * on
			var ft := 1.0 - smoothstep(ankle - 0.03, ankle + 0.06, p.y)   # the boot, below the ankle
			if ft > 0.5 and p.y < 0.025 and on > 0.9:
				soles.append(p.z)
				var h := hipL if p.x * hipL.x > 0.0 else hipR
				flat.append(Vector2((p.x - h.x) * signf(h.x), p.z - h.z))
			w[idx.Torso] = w.get(idx.Torso, 0.0) + legs - keep
			w[idx.LegL] = keep * side * (1.0 - knee)
			w[idx.KneeL] = keep * side * knee * (1.0 - ft)
			w[idx.FootL] = keep * side * knee * ft
			w[idx.LegR] = keep * (1.0 - side) * (1.0 - knee)
			w[idx.KneeR] = keep * (1.0 - side) * knee * (1.0 - ft)
			w[idx.FootR] = keep * (1.0 - side) * knee * ft
			_write(w, bo, we, v, per)
		for a: Dictionary in A:
			if a.a >= 0 and a.el >= 0:
				_soften(vs, arr[Mesh.ARRAY_INDEX], bo, we, per, xf, a.s, a.ra, [a.a, a.el], idx.Torso)
		_ease(vs, arr[Mesh.ARRAY_INDEX], bo, we, per)
		if sway:
			sway.loosen(vs, xf, bo, we, per, hang, idx)
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
		if OS.get_environment("ARMDBG") != "":
			var cols := PackedColorArray()
			cols.resize(vs.size())
			for v in vs.size():
				var c := Color(0.9, 0.9, 0.9)
				for k in per:
					var b2 := bo[v * per + k]
					if b2 == idx.get("ArmR", -1) or b2 == idx.get("ElbowR", -1) or b2 == idx.get("FingR", -1):
						c = c.lerp(Color(1, 0, 0), we[v * per + k])
					elif b2 == idx.get("ArmL", -1) or b2 == idx.get("ElbowL", -1) or b2 == idx.get("FingL", -1):
						c = c.lerp(Color(0, 0.8, 0), we[v * per + k])
				cols[v] = c
			arr[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(si, src.surface_get_material(si))
	soles.sort()
	out.set_meta("soles", [soles[int(soles.size() * 0.02)], soles[int(soles.size() * 0.98)]] if soles.size() > 8 else [-0.08, 0.14])
	out.set_meta("sole", _outline(flat))
	return out


## The smallest box round a sole's points: {at: its middle from the ankle, turn: how far it points outward, half: half its width and length}.
static func _outline(pts: PackedVector2Array) -> Dictionary:
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() < 4:
		return NpcPrints.SOLE
	var best := {}
	var least := INF
	for i in hull.size() - 1:
		var turn := wrapf((hull[i + 1] - hull[i]).angle_to(Vector2.DOWN), -PI / 4.0, PI / 4.0)   # the box's side nearest straight ahead
		for t: float in [turn, turn - signf(turn) * PI / 2.0]:
			var r := Rect2(hull[0].rotated(t), Vector2.ZERO)
			for p in hull:
				r = r.expand(p.rotated(t))
			if r.size.y >= r.size.x * 0.95 and r.get_area() < least - 1e-6:   # a foot is longer than it is wide
				least = r.get_area()
				best = {"at": r.get_center().rotated(-t), "turn": t, "half": r.size / 2.0}
	return best if least < INF else NpcPrints.SOLE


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


## Hair that hangs past the shoulders: stage3 gave it to the head above the neck and to the body below, so a turned head wrung
## all of it within a hand's breadth, and it opened into holes. It turns less and less from the cheeks down to where it meets the
## coat instead, by height alone: two sides of a fold must turn alike or the fold tears.
## The coat (green, as every keeper with long hair is built), the face and the hats stay as they are.
const HAIR_FROM := 0.12   ## m under the neck joint, where the hair lies on the coat and stays put
const HAIR_TO := 0.14     ## m over it, from where the hair is all the head's
static func _long_hair(arr: Array, xf: Transform3D, sk: Skin, im: Image, neck_y: float) -> void:
	var idx := {}
	for i in sk.get_bind_count():
		idx[String(sk.get_bind_name(i))] = i
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bo.size() / vs.size()
	for v in vs.size():
		var p := xf * vs[v]
		if p.y < neck_y - 0.3 or p.y > neck_y + HAIR_TO or p.z > 0.0 and absf(p.x) < 0.12 and p.y > neck_y - 0.03:
			continue
		var c := im.get_pixel(posmod(int(uv[v].x * im.get_width()), im.get_width()), posmod(int(uv[v].y * im.get_height()), im.get_height()))
		if (c.h < 0.2 or c.h > 0.9) and not (c.s < 0.5 and c.v > 0.6):   # nor skin, nor a hat's white fur
			var on := smoothstep(neck_y - HAIR_FROM, neck_y + HAIR_TO, p.y)
			_write({idx.b_Head: on, idx.b_Torso: 1.0 - on}, bo, we, v, per)
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we


## stage3 weights the arm by its span across the T-pose, so hair, a collar or a pack strap sitting by the shoulder moved
## with the arm (the skier's ponytail swung with her elbow). An arm vertex is the arm's only when it lies on the arm: near
## the bones from shoulder to mitten, no further out than the sleeve (or, along the forearm, the mitten) is thick. The rest
## of its arm share goes back to the body (or the head above the neck). Returns whether `w` changed.
func _arm_only(w: Dictionary, p: Vector3, up_n: float, A: Array, idx: Dictionary, neck_y: float) -> bool:
	var moved := false
	for a: Dictionary in A:
		if a.a < 0 or a.el < 0:
			continue
		var share: float = w.get(a.a, 0.0) + w.get(a.el, 0.0)
		if a.ra > 0.0 and share < 0.5:   # the armpit's cloth left on the torso: the arm brought down swung into it and it stood out as a fin
			var su := _seg(p, a.s, a.e)
			var outside := absf(p.x) - absf(a.s.x)
			if su.y < 0.9 and outside > 0.0 and p.y < a.s.y and su.x < a.ra:   # under the arm and inside the sleeve's radius
				var take := (1.0 - smoothstep(a.ra * 0.75, a.ra, su.x)) * smoothstep(0.0, 0.025, outside) * (1.0 - smoothstep(a.ra * 0.4, a.ra * 0.8, a.s.y - p.y))   # only up in the armpit: further down, what lies by the hanging sleeve is the body's side, and an arm brought forward dragged it along as a web
				if up_n < -0.3 and p.y > a.e.y + 0.02:   # the sleeve's underside, folded up inside the arm as stage3 brought it down: left on the chest it stood out as a fin whenever the arm swung
					take = maxf(take, smoothstep(0.0, 0.09, outside) * (1.0 - smoothstep(a.ra * 0.75, a.ra, su.x)))
				var tor: float = w.get(idx.Torso, 0.0)
				var add := minf(tor, take - share)
				if add > 0.002:
					w[idx.Torso] = tor - add
					w[a.a] = w.get(a.a, 0.0) + add
					share += add
					moved = true
		if share < 0.002:
			continue
		if a.ra == 0.0:
			return false   # radii not measured yet (the first pass)
		var up := _seg(p, a.s, a.e)
		var fo := _seg(p, a.e, a.h)
		var d: float = minf(up.x, fo.x)
		var lim: float = a.ra if up.x < fo.x else a.rm * 1.5   # a flared cuff stands well out from the arm: cut off, its edge stayed behind as a spike
		var keep := 1.0 - smoothstep(lim * 1.3, lim * 1.8, d)
		if up.x < fo.x:   # by the shoulder: what lies inside its line and behind it is the back (hair, a hood, a pack), not arm
			var inside := smoothstep(0.0, a.ra, absf(a.s.x) - absf(p.x))
			keep *= 1.0 - inside * smoothstep(a.ra * 0.5, a.ra * 1.1, a.s.z - p.z)
			keep *= 1.0 - inside * smoothstep(neck_y - 0.02, neck_y + 0.03, p.y)   # and above the neck it is the head's (a hat's tip)
			keep *= 1.0 - smoothstep(a.ra * 1.05, a.ra * 1.45, a.s.z - p.z)   # further behind than the sleeve is thick: a pack's roll beside the shoulder
		if keep > 0.999:
			continue
		var gone := share * (1.0 - keep)
		w[a.a] = w.get(a.a, 0.0) * keep
		w[a.el] = w.get(a.el, 0.0) * keep
		var to: int = idx.get("Head", idx.Torso) if p.y > neck_y else idx.Torso
		w[to] = w.get(to, 0.0) + gone
		moved = true
	return moved


## The rules above cut some cloth off the arm between one vertex and the next, and behind the shoulder it tore into jagged
## holes as the arm came forward. Within reach of `joint` the share the `limb` bones have (the rest is the `rest` bone's) is
## averaged with its neighbours' along the cloth.
static func _soften(vs: PackedVector3Array, ix: PackedInt32Array, bo: PackedInt32Array, we: PackedFloat32Array, per: int, xf: Transform3D, joint: Vector3, ra: float, limb: Array, rest: int) -> void:
	var at := {}          # position -> node: the vertices either side of a texture seam move as one
	var node := {}        # vertex -> node
	var share := PackedFloat32Array()
	for v in vs.size():
		if (xf * vs[v]).distance_to(joint) > ra * 2.5:
			continue
		var key := vs[v].snapped(Vector3.ONE * 0.0005)
		if not at.has(key):
			at[key] = share.size()
			var s := 0.0
			for k in per:
				if bo[v * per + k] in limb:
					s += we[v * per + k]
			share.append(s)
		node[v] = at[key]
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var deg := PackedFloat32Array()
	deg.resize(share.size())
	for t in range(0, ix.size(), 3):
		for e in 3:
			var i: int = node.get(ix[t + e], -1)
			var j: int = node.get(ix[t + (e + 1) % 3], -1)
			if i >= 0 and j >= 0 and i != j:
				ea.append(i)
				eb.append(j)
				deg[i] += 1.0
				deg[j] += 1.0
	for _r in 16:
		var sum := PackedFloat32Array()
		sum.resize(share.size())
		for e in ea.size():
			sum[ea[e]] += share[eb[e]]
			sum[eb[e]] += share[ea[e]]
		for i in share.size():
			if deg[i] > 0.0:
				share[i] = lerpf(share[i], sum[i] / deg[i], 0.6)
	for v: int in node:
		var w := {}
		var was := 0.0
		for k in per:
			var b := bo[v * per + k]
			w[b] = w.get(b, 0.0) + we[v * per + k]
			if b in limb:
				was += we[v * per + k]
		var fade := 1.0 - smoothstep(ra * 1.8, ra * 2.5, (xf * vs[v]).distance_to(joint))
		var now := lerpf(was, share[node[v]], fade)
		if absf(now - was) < 0.002:
			continue
		for b: int in w:
			if b in limb:
				w[b] = w[b] * now / was if was > 0.0 else 0.0
			else:
				w[b] *= (1.0 - now) / maxf(1e-6, 1.0 - was)
		if was <= 0.0:
			w[limb[0]] = now
		elif was >= 0.999:
			w[rest] = 1.0 - now
		_write(w, bo, we, v, per)


## Whatever still jumps from one bone to another between two neighbouring vertices (behind a sleeve, a wide cuff, a boot's
## heel) opened into spikes and shreds as the limb swung. Round each such edge the weights are averaged along the cloth.
const JUMP := 0.4      ## the share that may change hands along one edge
const NEAR := 0.025    ## m: this far round a jump the cloth is eased (one or two of these; only there, it costs time on loading)
static func _ease(vs: PackedVector3Array, ix: PackedInt32Array, bo: PackedInt32Array, we: PackedFloat32Array, per: int) -> void:
	var cells := {}       # the space round every jump
	for t in range(0, ix.size(), 3):
		for e in 3:
			var a := ix[t + e]
			var b := ix[t + (e + 1) % 3]
			if a > b or bo[a * per] == bo[b * per]:   # each edge once; the heaviest bone comes first (_write)
				continue
			var d := 0.0
			for k in per:
				var other := 0.0
				for q in per:
					if bo[b * per + q] == bo[a * per + k]:
						other += we[b * per + q]
				d += maxf(0.0, we[a * per + k] - other)
			if d > JUMP:
				var c := Vector3i((vs[a] / NEAR).floor())
				if not cells.has(c) or cells[c] < 1.0:
					for x in range(-3, 4):
						for y in range(-3, 4):
							for z in range(-3, 4):
								var o := Vector3i(x, y, z)
								var much: float = [1.0, 0.95, 0.7, 0.35][maxi(absi(x), maxi(absi(y), absi(z)))]
								cells[c + o] = maxf(cells.get(c + o, 0.0), much)
	if cells.is_empty():
		return
	var at := {}          # position -> node: the vertices either side of a texture seam move as one
	var node := PackedInt32Array()    # vertex -> node, or -1
	node.resize(vs.size())
	node.fill(-1)
	var hot := PackedFloat32Array()   # how much of a node is averaged: most at the jump, less further off
	var top := 0
	for b in bo:
		top = maxi(top, b)
	var W: Array[PackedVector4Array] = []   # W[g][node]: its weights on bones 4g .. 4g+3
	for _g in top / 4 + 1:
		W.append(PackedVector4Array())
	for v in vs.size():
		var much: float = cells.get(Vector3i((vs[v] / NEAR).floor()), 0.0)
		if much == 0.0:
			continue
		var key := vs[v].snapped(Vector3.ONE * 0.0005)
		if not at.has(key):
			at[key] = hot.size()
			for g in W.size():
				var w := Vector4.ZERO
				for k in per:
					if bo[v * per + k] >> 2 == g:
						w[bo[v * per + k] & 3] += we[v * per + k]
				W[g].append(w)
			hot.append(much)
		node[v] = at[key]
	var nb: Array[Dictionary] = []
	for _i in hot.size():
		nb.append({})
	for t in range(0, ix.size(), 3):
		var i := node[ix[t]]
		var j := node[ix[t + 1]]
		var l := node[ix[t + 2]]
		if i < 0 or j < 0 or l < 0:   # the region's rim stays as it is, so it joins the cloth outside
			for q: int in [i, j, l]:
				if q >= 0:
					hot[q] = 0.0
			continue
		for e: Vector2i in [Vector2i(i, j), Vector2i(j, l), Vector2i(l, i)]:
			if e.x != e.y:
				nb[e.x][e.y] = true
				nb[e.y][e.x] = true
	var near: Array[PackedInt32Array] = []
	for d in nb:
		near.append(PackedInt32Array(d.keys()))
	for g in W.size():
		var G := W[g]
		if G.count(Vector4.ZERO) == G.size():
			continue
		for _r in 10:   # in place, so each round already uses the round's own new values
			for i in G.size():
				if hot[i] == 0.0 or near[i].is_empty():
					continue
				var sum := Vector4.ZERO
				for j in near[i]:
					sum += G[j]
				G[i] = G[i].lerp(sum / near[i].size(), 0.7 * hot[i])
		W[g] = G
	for v in vs.size():
		var i := node[v]
		if i < 0 or hot[i] == 0.0:
			continue
		var w := {}
		for g in W.size():
			for k in 4:
				if W[g][i][k] > 0.0:
					w[g * 4 + k] = W[g][i][k]
		_write(w, bo, we, v, per)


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


## The lids: a blink every few seconds (now and then a double), or as shut as the mood or sleep wants (Guest.lid_want).
func _lids(dt: float) -> void:
	_blink_t -= dt
	if _blink_t <= 0.0:
		_blink = 0.15
		_blink_t = 0.3 if randf() < 0.15 else 2.2 + randf() * 3.8
	var shut := 0.0
	if _blink > 0.0:
		_blink -= dt
		shut = sin(clampf(1.0 - _blink / 0.15, 0.0, 1.0) * PI)
	var t := maxf(shut, guest.lid_want)
	guest.lid_want = 0.0
	var shut_now := t > 0.5
	for l: Dictionary in guest.lids:
		(l.lash as Decal).visible = shut_now
		if l.has("eye"):
			(l.eye as Decal).visible = not shut_now
	if guest.face_mat:
		var want: Texture2D = guest.face_masks[1 if shut_now else 0]
		if guest.face_mat.detail_mask != want:
			guest.face_mat.detail_mask = want


var fingers: Array = []   ## each mitten's far half (stage3's FingL / FingR), or null on an older model
var _grip := [0.0, 0.0]


## A mitten holding something (a carried thing on its elbow, the bowl, the spoon) curls its far half round it.
func _curl(dt: float) -> void:
	for i in 2:
		var f: Node3D = fingers[i]
		if f == null:
			continue
		var held := false
		for ch in (guest.elbows[i] as Node3D).get_children():
			if ch is Node3D and (ch as Node3D).visible and not ch.name.begins_with("Hand") and not ch.name.begins_with("Fing"):
				held = true
		if guest.eat != null and guest.lap != null:
			held = i == 1 or guest.eat.put   # the bowl rides on an open mitten
		var k := 1.0 if held else 0.15
		if guest.having != null and i == 1 and guest.eat != null:   # a mug's handle, a cookie's edge
			k = guest.eat.get("curl", 0.15)
		_grip[i] = move_toward(_grip[i], k, dt * 5.0)   # a little curl at rest: a relaxed hand
		var z: float = (-1.0 if i == 0 else 1.0) * 1.25 * _grip[i]   # toward the palm, which faces the leg
		if absf(f.rotation.z - z) > 0.001:
			f.rotation = Vector3(0, 0, z)


var _open := 0.0
var _full := 0.0
var _sad := 0.0


## Talking, eating and drinking open the model's own painted mouth: the "open" blend shape (smooth_eyes) drops the lower
## lip and chin, so the painted smile stretches open. Guest.mouth's visibility and scale.y say how far (faces.gd, guest.gd).
func _open_mouth(dt: float) -> void:
	var m: MeshInstance3D = guest.mouth
	var want := clampf((m.scale.y - 0.2) / 1.3, 0.0, 1.0) if m != null and m.visible else 0.0
	var low := clampf(-float(guest.face.cur.smile), 0.0, 1.0) if guest.face else 0.0
	if _open == want and _sad == low and _full == guest.cheek:
		return
	_full = guest.cheek
	_open = move_toward(_open, want, dt * 12.0)
	_sad = move_toward(_sad, low, dt * 2.5)
	for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mi.skin and mi.get_blend_shape_count() > 0:
			mi.set_blend_shape_value(0, _open)
			var ck := mi.find_blend_shape_by_name("cheek")
			if ck >= 0:
				mi.set_blend_shape_value(ck, _full)
			if mi.get_blend_shape_count() > 1 and ck != 1:
				mi.set_blend_shape_value(1, _sad)


static var _hide: StandardMaterial3D = null
var _pipe_on := true


## The pipe (a surface of its own, _pipe_cut) is set aside while they eat.
func _pipe_shown(on: bool) -> void:
	if on == _pipe_on:
		return
	_pipe_on = on
	if _hide == null:
		_hide = StandardMaterial3D.new()
		_hide.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hide.albedo_color = Color(0, 0, 0, 0)
	for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.mesh == null:
			continue
		var si := (mi.mesh as ArrayMesh).surface_find_by_name("Pipe") if mi.mesh is ArrayMesh else -1
		if si >= 0:
			mi.set_surface_override_material(si, null if on else _hide)
			if on and guest.face_mat:
				mi.set_surface_override_material(si, guest.face_mat)


## The simpler versions of a surface for further off, as the import makes them: a mesh put together again in script has none, and everybody in
## town was drawn with all their 20,000 to 60,000 triangles at any distance, in every shadow map too.
static func lods_of(arr: Array) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for i in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	return out


static var _smoothed := {}   ## each mesh already smoothed and cut -> whether it has a beard
var bearded := false   ## a beard over the chest: the head turns less (it twists the beard against the coat)


## Tripo sculpts each painted eye a little into the head, so a lid painted over it still showed the dent's rim. Under each
## eye ([x, y, w, h], person space) the surface is eased onto the curve of the face around it (a quadratic fitted to a
## ring outside the eye), once per model, in this body's mesh copy. The paint stays; only the dent goes.
func smooth_eyes(eyes: Array, mouth := [], skin_col := Color(0, 0, 0, 0), pipe := false, beard_drop := 0.4, long_hair := false, frown := false) -> void:   # beard_drop: how far under the chin a beard may reach
	for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		lock.lock()
		var done = _smoothed.get(mi.mesh)
		if done == null:
			_smoothed[mi.mesh] = false
		lock.unlock()
		if done != null:
			bearded = bearded or done
			continue
		var am := mi.mesh as ArrayMesh
		var xf := _rel(mi)
		var xi := xf.affine_inverse()
		var arrs := []
		var mats := []
		var fmts := []
		for si in am.get_surface_count():
			arrs.append(am.surface_get_arrays(si))
			mats.append(am.surface_get_material(si))
			fmts.append(am.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var fits := []   # each eye's fit first: one can latch onto a strap or hair behind the face
		for e: Array in eyes:
			var c := Vector2(e[0], e[1])
			var rad := Vector2(maxf(e[2], 0.03) * 0.5, maxf(e[3], 0.03) * 0.5)   # at least the smallest Sparkle eye (Guest._tripo_face)
			var ring := []
			var face: float = surf(c.x, c.y)[0]
			for arr in arrs:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for v in vs.size():
					var p := xf * vs[v]
					var r := ((Vector2(p.x, p.y) - c) / rad).length()
					if r > 1.45 and r < 2.3 and (xf.basis * ns[v]).z > 0.3 and p.z > face - 0.1:
						ring.append(p)
			if ring.size() < 12:
				fits.append([])
				continue
			var fit := _quad_fit(ring, c)
			for it in 2:   # drop what is not the face itself (a brim, a raised brow, hair) and fit again
				if fit.is_empty():
					break
				var keep := []
				for q: Vector3 in ring:
					var ddx := q.x - c.x
					var ddy := q.y - c.y
					if absf(q.z - (fit[0] + fit[1] * ddx + fit[2] * ddy + fit[3] * ddx * ddx + fit[4] * ddy * ddy)) < 0.006:
						keep.append(q)
				if keep.size() < 12:
					fit = []
					break
				fit = _quad_fit(keep, c)
			fits.append(fit)
		if fits.size() == 2:   # a face is symmetric: if the two disagree, the one with the wilder curve takes the other's mirror
			var bad := func(f: Array) -> float: return INF if f.is_empty() else absf(f[3]) + absf(f[4])
			if fits[0].is_empty() or fits[1].is_empty() or absf(float(fits[0][0]) - float(fits[1][0])) > 0.015:
				var good: int = 0 if bad.call(fits[0]) <= bad.call(fits[1]) else 1
				var f: Array = fits[good]
				if not f.is_empty():
					fits[1 - good] = [f[0], -float(f[1]), f[2], f[3], f[4]]
		for ei in eyes.size():
			var e: Array = eyes[ei]
			var c := Vector2(e[0], e[1])
			var rad := Vector2(maxf(e[2], 0.03) * 0.5, maxf(e[3], 0.03) * 0.5)   # at least the smallest Sparkle eye (Guest._tripo_face)
			var fit: Array = fits[ei]
			if fit.is_empty():
				continue
			for arr in arrs:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for v in vs.size():
					var p := xf * vs[v]
					var r := ((Vector2(p.x, p.y) - c) / rad).length()
					if r >= 1.45:
						continue
					var dx := p.x - c.x
					var dy := p.y - c.y
					var z: float = fit[0] + fit[1] * dx + fit[2] * dy + fit[3] * dx * dx + fit[4] * dy * dy
					var nz := (xf.basis * ns[v]).z
					if p.z - z > (0.07 if r < 1.2 else 0.035 if r < 1.3 else 0.012) or p.z - z < -0.04 or nz < -0.3 or (nz < 0.35 and z > p.z and r >= 1.0):   # inside the painted eye a socket is lifted too
						continue   # the eye's bulge or socket only (not hair or a brim in front, nor the back of the head)
					var k := 1.0 - smoothstep(1.1, 1.45, r)
					var fn := Vector3(-(fit[1] + 2.0 * fit[3] * dx), -(fit[2] + 2.0 * fit[4] * dy), 1.0).normalized()
					var n := (xf.basis * ns[v]).normalized().lerp(fn, k).normalized()
					vs[v] = xi * Vector3(p.x, p.y, lerpf(p.z, clampf(z, p.z - 0.04, p.z + (0.03 if r < 1.0 else 0.006)), k))   # never pulled out of the face (the fit overshoots where it curves away)
					ns[v] = (xi.basis * n).normalized()
				arr[Mesh.ARRAY_VERTEX] = vs
				arr[Mesh.ARRAY_NORMAL] = ns
		var tex: Texture2D = (mats[0] as StandardMaterial3D).albedo_texture if mats[0] is StandardMaterial3D else null
		var im: Image = tex.get_image() if tex else null
		if im and im.is_compressed():
			im.decompress()
		var bearded_m := false   # a beard over the mouth
		if not mouth.is_empty() and eyes.size() == 2:
			var ey: float = (float(eyes[0][1]) + float(eyes[1][1])) * 0.5
			var chin: float = float(mouth[1]) - 0.6 * (ey - float(mouth[1]))
			var half: float = maxf(absf(float(eyes[0][0])), absf(float(eyes[1][0]))) * 2.6 + 0.04
			for arr in arrs:
				_rigid_head(arr, xf, mi.skin, chin, half)
				if im and _beard(arr, xf, mi.skin, chin, half, im, skin_col, float(mouth[1]), beard_drop):
					bearded_m = true
				if long_hair:   # after _rigid_head, which takes the hair beside the chin with the face
					_long_hair(arr, xf, mi.skin, im, (person.find_child("Head", true, false) as Node3D).position.y)
		var pipes := []   # the pipe's triangles, per surface, moved onto a surface of their own
		for arr in arrs:
			pipes.append(_pipe_cut(arr, xf, mouth, im, skin_col) if pipe and im and not mouth.is_empty() else [])
		var shapes := []
		var pockets := []   # [arrays, blend shape] of each mouth pocket, added as surfaces of their own
		for arr in arrs:
			var cut: Array = _mouth_cut(arr, xf, xi, mi.skin, mouth, im, (float(eyes[0][1]) + float(eyes[1][1])) * 0.5, skin_col, bearded_m) if not mouth.is_empty() and im else []
			shapes.append(cut[0] if cut.size() else [])
			if cut.size():
				pockets.append([cut[1], cut[2], fmts[arrs.find(arr)]])
		am.clear_surfaces()
		if shapes.any(func(x): return not x.is_empty()):
			am.add_blend_shape("open")
			if frown:
				am.add_blend_shape("sad")
				for si in arrs.size():
					if not shapes[si].is_empty():
						shapes[si].append(_frown(arrs[si], xf, xi, mouth))
				for pk in pockets:
					pk[1].append(_frown(pk[0], xf, xi, mouth))
			am.add_blend_shape("cheek")
			for si in arrs.size():
				if not shapes[si].is_empty():
					shapes[si].append(_cheeks(arrs[si], xf, xi, mouth))
			for pk in pockets:
				pk[1].append(_shape(pk[0], []))
			am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED   # _shape
		for si in arrs.size():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs[si], shapes[si], lods_of(arrs[si]), fmts[si])
			am.surface_set_material(si, mats[si])
		for pi in pipes.size():
			if pipes[pi].is_empty():
				continue
			var nb := []
			if shapes.any(func(x): return not x.is_empty()):
				for bi in am.get_blend_shape_count():
					nb.append(_shape(pipes[pi], []))
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pipes[pi], nb, {}, fmts[pi])
			am.surface_set_material(am.get_surface_count() - 1, mats[pi])
			am.surface_set_name(am.get_surface_count() - 1, "Pipe")
		for pk in pockets:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pk[0], pk[1], {}, pk[2])
			var dm := StandardMaterial3D.new()
			dm.albedo_texture = _mouth_tex
			dm.metallic_specular = 0.0   # a dark mouth seen edge-on caught white glints that read as skin
			dm.roughness = 1.0
			dm.resource_name = "MouthPocket"
			am.surface_set_material(am.get_surface_count() - 1, dm)
		mi.mesh = null   # the instance only picks up a blend shape added to its mesh when the mesh is set again
		mi.mesh = am
		lock.lock()
		_smoothed[am] = bearded_m
		lock.unlock()
		bearded = bearded or bearded_m


## What is in a mouth, all on the pocket's one surface: four colours side by side (the lining's rim and depth, the tongue,
## the teeth), and the unit shapes of clay_mouth.glb (cabin-keeper/blender/build_clay_mouth.py) as [verts, normals, indices].
const MOUTH_RIM := Vector2(0.125, 0.5)
const MOUTH_DEEP := Vector2(0.375, 0.5)
const MOUTH_TONGUE := Vector2(0.625, 0.5)
const MOUTH_TEETH := Vector2(0.875, 0.5)
static var _mouth_tex := _make_mouth_tex()
static var _mouth_bits := _load_mouth_bits()


static func _make_mouth_tex() -> ImageTexture:
	var im := Image.create(8, 2, false, Image.FORMAT_RGB8)
	var cols := [Color(0.42, 0.15, 0.17), Color(0.17, 0.05, 0.07), Color(0.88, 0.43, 0.45), Color(0.96, 0.93, 0.87)]
	for x in 8:
		for y in 2:
			im.set_pixel(x, y, cols[x / 2])
	return ImageTexture.create_from_image(im)


static func _load_mouth_bits() -> Dictionary:
	var o := (load("res://assets/models/clay_mouth.glb") as PackedScene).instantiate()
	var out := {}
	for n in ["Teeth", "Tongue"]:
		var a: Array = (o.find_child(n, true, false) as MeshInstance3D).mesh.surface_get_arrays(0)
		out[n] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]
	o.free()
	return out


## The mouth as its own piece: the lower lip (the face below the painted smile [x, y, w, h], person space, in a half
## ellipse) is cut out of the face onto vertices of its own, and a pocket (a recessed floor and walls, with a tongue and
## upper teeth) is built behind the hole. Opening folds the lip down onto the chin, where its lower edge stays put (the
## "open" blend shape); nothing around it moves. Returns the blend shape for this surface (none if no lip was found on it).
static func _mouth_cut(arr: Array, xf: Transform3D, xi: Transform3D, sk: Skin, m: Array, im: Image, eye_y: float, skin_c: Color, beard: bool) -> Array:
	var head := -1
	for i in sk.get_bind_count():
		if String(sk.get_bind_name(i)) == "b_Head":
			head = i
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	if head < 0 or ix.is_empty() or uv.is_empty():
		return []
	var nv := vs.size()
	var per := bo.size() / maxi(1, nv)
	var mx := float(m[0])
	var my := float(m[1])
	var hw := float(m[2]) * 0.5 * 1.05 + 0.003   # the painted corners
	var mh := float(m[3])
	var small := maxf(mh * 0.5 + 0.012, 0.02)
	var D := small if beard else maxf(small, minf(0.4 * (eye_y - my), 0.62 * float(m[2])))   # how deep the lip is at the middle: most of the way to the chin, or just the lip inside a beard (its lumps tear)
	# over the painted smile, all of it (data/tripo_mouths.gd): cut through the paint, half of it stayed up as a second mouth over the open one
	var line := Vector2(m[4], m[5]) if m.size() > 5 else Vector2(my - 0.05 * mh, 0.6 * mh)
	var top := func(x: float) -> float:   # the smile: low in the middle, up at the corners
		return line.x + line.y * pow((x - mx) / hw, 2)
	var bot := func(x: float) -> float:   # the lip's lower edge: a lens that meets the smile at the corners
		return top.call(x) - D * (1.0 - pow((x - mx) / hw, 2))
	var lists := {}   # every per-vertex array, to copy or blend vertices onto new ones
	for ai in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arr[ai] != null and arr[ai].size() > 0:
			lists[ai] = arr[ai]
	var P := PackedVector3Array()
	P.resize(nv)
	for v in nv:
		P[v] = xf * vs[v]
	var mix := func(a: int, b: int, t: float) -> int:   # a new vertex part way along a-b (bones and weights from the nearer end)
		var src := a if t < 0.5 else b
		var n0: int = (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()   # before any array grows
		for ai in lists:
			var L = lists[ai]
			var st: int = L.size() / n0
			var base: int = L.size()
			for k in st:
				L.append(L[src * st + k])
			if ai in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				continue
			if ai == Mesh.ARRAY_TANGENT:
				for k in st:
					L[base + k] = lerpf(L[a * st + k], L[b * st + k], t)
			else:
				L[base] = L[a].lerp(L[b], t)
		var n: int = (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() - 1
		P.append(xf * (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array)[n])
		return n
	var flesh := _hue(skin_c)
	var hue_off := func(v: int) -> float:   # how far its paint is from the skin's
		var q: Vector2 = lists[Mesh.ARRAY_TEX_UV][v]   # (not uv: a lambda keeps the array it was made with, and splitting adds corners)
		return _hue(im.get_pixel(clampi(int(q.x * im.get_width()), 0, im.get_width() - 1), clampi(int(q.y * im.get_height()), 0, im.get_height() - 1))).distance_to(flesh)
	var zs := []
	var zany := []
	for v in nv:
		if absf(P[v].x - mx) < hw * 0.7 and absf(P[v].y - my) < mh * 0.5 + 0.006 and P[v].z > 0.0 and (xf.basis * ns[v]).z > 0.2:
			zany.append(P[v].z)
			if hue_off.call(v) < 0.17:
				zs.append(P[v].z)
	if zs.size() < 8:
		zs = zany
	if zs.is_empty():
		return []
	zs.sort()
	var zfront: float = zs[int(zs.size() * 0.7)]   # the face's front at the mouth itself (the frontmost point was the nose's, or a scarf's, and the lip behind it was left uncut)
	for v in nv:   # no deeper than the skin goes: a scarf or a collar under the chin is no lip
		var under: float = line.x - P[v].y
		if absf(P[v].x - mx) < hw * 0.5 and under > small and under < D + 0.004 and P[v].z > zfront - 0.04 and (xf.basis * ns[v]).z > 0.0:
			if hue_off.call(v) > 0.17:
				D = maxf(small, under - 0.004)
	var front := func(a: int, b: int, c: int) -> bool:   # a face-front triangle near the mouth (not a beard or collar below)
		var q := (P[a] + P[b] + P[c]) / 3.0
		# by depth, not by facing: the sculpted crease's walls face up, down or back and, left behind, showed as skin in the opening
		return absf(q.x - mx) < hw + 0.02 and q.y < my + mh + 0.02 and q.y > my - D - mh - 0.03 and q.z > zfront - 0.04 and q.z < zfront + 0.035   # further out: a face cage, a visor's rim
	# split the triangles near the mouth along both curves, so the lip's outline is smooth, not the mesh's edges
	for fn in [func(p: Vector3) -> float: return p.y - top.call(p.x), func(p: Vector3) -> float: return p.y - bot.call(p.x)]:
		var cut := {}
		var nix := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			if not front.call(ix[t], ix[t + 1], ix[t + 2]):
				nix.append_array(PackedInt32Array([ix[t], ix[t + 1], ix[t + 2]]))
				continue
			var tri := [ix[t], ix[t + 1], ix[t + 2]]
			var f := [fn.call(P[tri[0]]), fn.call(P[tri[1]]), fn.call(P[tri[2]])]
			var lone := -1   # the vertex alone on its side of the curve
			for e in 3:
				if (f[e] < 0.0) != (f[(e + 1) % 3] < 0.0) and (f[e] < 0.0) != (f[(e + 2) % 3] < 0.0):
					lone = e
			if lone < 0:
				nix.append_array(PackedInt32Array(tri))
				continue
			var A: int = tri[lone]
			var B: int = tri[(lone + 1) % 3]
			var C: int = tri[(lone + 2) % 3]
			var cuts := []
			for o in [B, C]:
				var ek := Vector2i(mini(A, o), maxi(A, o))
				if not cut.has(ek):
					var fa: float = fn.call(P[A])
					var fo: float = fn.call(P[o])
					var tt := fa / (fa - fo)
					cut[ek] = mix.call(ek.x, ek.y, tt if ek.x == A else 1.0 - tt)
				cuts.append(cut[ek])
			nix.append_array(PackedInt32Array([A, cuts[0], cuts[1]]))
			nix.append_array(PackedInt32Array([cuts[0], B, C]))
			nix.append_array(PackedInt32Array([cuts[0], C, cuts[1]]))
		ix = nix
	vs = lists[Mesh.ARRAY_VERTEX]
	nv = vs.size()
	var hd := func(v: int) -> float:
		var w := 0.0
		for k in per:
			if bo[v * per + k] == head:
				w += we[v * per + k]
		return w
	var sel := []   # first index of each lip triangle: between the two curves
	for t in range(0, ix.size(), 3):
		var c := (P[ix[t]] + P[ix[t + 1]] + P[ix[t + 2]]) / 3.0
		if absf(c.x - mx) >= hw or c.y >= top.call(c.x) or c.y <= bot.call(c.x):
			continue
		if not front.call(ix[t], ix[t + 1], ix[t + 2]) or hd.call(ix[t]) < 0.5:
			continue
		sel.append(t)
	var key := func(v: int) -> Vector3i:
		return Vector3i(roundi(P[v].x * 4000.0), roundi(P[v].y * 4000.0), roundi(P[v].z * 4000.0))
	var weld := {}   # welded corner -> the piece it belongs to (union-find)
	var root := func(k: Vector3i) -> Vector3i:
		while weld.get(k, k) != k:
			k = weld[k]
		return k
	for t: int in sel:
		for e in [1, 2]:
			weld[root.call(key.call(ix[t + e]))] = root.call(key.call(ix[t]))
	var pieces := {}   # piece -> its triangles
	for t: int in sel:
		pieces.get_or_add(root.call(key.call(ix[t])), []).append(t)
	var most: Array = []
	for k in pieces:
		if pieces[k].size() > most.size():
			most = pieces[k]
	for k in pieces:   # apart from the lip and not skin: a visor's rim or a collar just under the chin
		if pieces[k] != most and pieces[k].any(func(t: int) -> bool: return hue_off.call(ix[t]) > 0.17):
			sel = sel.filter(func(t: int) -> bool: return not t in pieces[k])
	if sel.size() < 4:
		return []
	var add := func(src: int, pos: Vector3, tuv) -> int:
		var n0: int = (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for ai in lists:
			var L = lists[ai]
			var st: int = L.size() / n0
			for k in st:
				L.append(L[src * st + k])
		var n: int = (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() - 1
		lists[Mesh.ARRAY_VERTEX][n] = pos
		if tuv != null:
			lists[Mesh.ARRAY_TEX_UV][n] = tuv
		return n
	var pts := []   # the face here without its sculpted crease: the lining, tongue and teeth follow this
	for t: int in sel:
		for e in 3:
			pts.append(P[ix[t + e]])
	var fit := _quad_fit(pts, Vector2(mx, my))
	var face := func(x: float, y: float) -> float:
		if fit.is_empty():
			return zfront
		return fit[0] + fit[1] * (x - mx) + fit[2] * (y - my) + fit[3] * (x - mx) * (x - mx) + fit[4] * (y - my) * (y - my)
	var floor_at := func(v: int) -> Vector3:
		return xi * Vector3(P[v].x, P[v].y, face.call(P[v].x, P[v].y) - 0.034)
	var lip := {}   # old vertex -> its copy on the lip piece
	var deep := {}   # old vertex -> its copy on the pocket's floor
	var rim := {}   # old vertex -> its copy at the pocket's mouth (dark)
	var edges := {}   # boundary edges, by welded position: the lip triangles' edges used once
	for t: int in sel:
		for e in 3:
			var a: int = ix[t + e]
			var b: int = ix[t + (e + 1) % 3]
			var ka: Vector3i = key.call(a)
			var kb: Vector3i = key.call(b)
			var ek := [ka, kb] if str(ka) < str(kb) else [kb, ka]
			if edges.has(ek):
				edges.erase(ek)
			else:
				edges[ek] = [a, b]
	var floor_ix := PackedInt32Array()
	for t: int in sel:
		for e in 3:
			var v: int = ix[t + e]
			if not lip.has(v):
				lip[v] = add.call(v, vs[v], null)
				deep[v] = add.call(v, floor_at.call(v), MOUTH_DEEP)
			ix[t + e] = lip[v]
			floor_ix.append(deep[v])
	for ek in edges:
		var a: int = edges[ek][0]
		var b: int = edges[ek][1]
		for v in [a, b]:
			if not rim.has(v):
				rim[v] = add.call(v, vs[v], MOUTH_RIM)
			if not deep.has(v):
				deep[v] = add.call(v, floor_at.call(v), MOUTH_DEEP)
		for q in [[rim[a], rim[b], deep[b]], [rim[a], deep[b], deep[a]]]:
			floor_ix.append_array(PackedInt32Array(q))
			floor_ix.append_array(PackedInt32Array([q[0], q[2], q[1]]))   # both sides: seen through the gap from any angle
	for ai in lists:
		arr[ai] = lists[ai]
	arr[Mesh.ARRAY_INDEX] = ix
	# the pocket on a surface of its own (a texel of the face's texture showed specks of lighter paint)
	var pocket := []
	pocket.resize(Mesh.ARRAY_MAX)
	var remap := {}
	var pix := PackedInt32Array()
	for v in floor_ix:
		if not remap.has(v):
			remap[v] = remap.size()
		pix.append(remap[v])
	for ai in lists:
		var L = lists[ai]
		var st: int = L.size() / (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var C = L.duplicate()
		C.resize(remap.size() * st)
		for v in remap:
			for k in st:
				C[remap[v] * st + k] = L[v * st + k]
		pocket[ai] = C
	# the teeth along the upper lip and the tongue on the mouth's floor, bent to this face
	var host: int = lip.keys()[0]   # a vertex wholly the head's, for their bones
	for v in lip:
		if P[v].y > P[host].y:
			host = v
	var drop := D * 0.74
	var bits := []   # [index in the pocket, person-space way it comes forward and down as the mouth opens]
	for nm in ["Teeth", "Tongue"]:
		var up: bool = nm == "Teeth"
		var bit: Array = _mouth_bits[nm]
		var at0: int = (pocket[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for i in (bit[0] as PackedVector3Array).size():
			var q: Vector3 = bit[0][i]
			var nn: Vector3 = bit[1][i]
			var x := mx + q.x * hw
			var y: float = top.call(x) + 0.001 + q.y * clampf(0.36 * drop, 0.007, 0.012) if up else top.call(mx) - drop - 0.004 + q.y * 0.42 * drop
			var z: float = face.call(x, y) + (q.z * 0.006 - 0.004 if up else q.z * 0.016 - 0.005)
			for ai in lists:
				var st: int = lists[ai].size() / (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				for k in st:
					pocket[ai].append(lists[ai][host * st + k])
			var n: int = at0 + i
			pocket[Mesh.ARRAY_VERTEX][n] = xi * Vector3(x, y, z - 0.012)   # shut, it all sits back, clear of the lips
			pocket[Mesh.ARRAY_NORMAL][n] = (xi.basis * nn).normalized()
			pocket[Mesh.ARRAY_TEX_UV][n] = MOUTH_TEETH if up else MOUTH_TONGUE
			bits.append(n)
		for i: int in bit[2]:
			pix.append(at0 + i)
	pocket[Mesh.ARRAY_INDEX] = pix
	var total := (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := PackedVector3Array()
	out.resize(total)
	for v in lip:
		var k := 1.0 - pow(clampf((P[v].x - mx) / hw, -1.0, 1.0), 2)   # the corners stay shut: the gap opens as a lens
		var h := clampf((P[v].y - bot.call(P[v].x)) / maxf(0.0001, D * k), 0.0, 1.0)   # 0 at the chin, 1 at the lip's edge
		out[lip[v]] = xi.basis * Vector3(0, -drop * k * h, 0.005 * k * sin(h * PI * 0.8))   # rolled forward into a soft lower lip
	var pz := PackedVector3Array()
	pz.resize(remap.size() + bits.size())
	for n: int in bits:
		pz[n] = xi.basis * Vector3(0, 0, 0.012)
	return [[_shape(arr, out)], pocket, [_shape(pocket, pz)]]


## The pipe in a smoker's mouth, found by its colour: the frontmost thing by the mouth that is not the face's skin,
## grown over the mesh by colour. Its triangles come out of `arr`; returned as arrays of their own (empty if none).
static func _pipe_cut(arr: Array, xf: Transform3D, m: Array, im: Image, skin_c: Color) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if uv.is_empty() or ix.is_empty():
		return []
	var W := im.get_width()
	var H := im.get_height()
	var col := func(v: int) -> Color:
		return im.get_pixel(clampi(int(uv[v].x * W), 0, W - 1), clampi(int(uv[v].y * H), 0, H - 1))
	var cd := func(a: Color, b: Color) -> float:
		return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	var P := PackedVector3Array()
	P.resize(vs.size())
	var seed := -1
	for v in vs.size():
		P[v] = xf * vs[v]
		var p := P[v]
		if absf(p.x - float(m[0])) < 0.12 and p.y > float(m[1]) - 0.08 and p.y < float(m[1]) + 0.03 and cd.call(col.call(v), skin_c) > 0.25:
			if seed < 0 or p.z > P[seed].z:
				seed = v
	if seed < 0:
		return []
	var pc: Color = col.call(seed)
	var wid := {}   # vertices split at a UV seam are one point: weld them by position
	var key := {}
	for v in vs.size():
		var kk := Vector3i(roundi(P[v].x * 2000.0), roundi(P[v].y * 2000.0), roundi(P[v].z * 2000.0))
		if not key.has(kk):
			key[kk] = v
		wid[v] = key[kk]
	var nb := {}
	for t in range(0, ix.size(), 3):
		for e in 3:
			var a: int = wid[ix[t + e]]
			if not nb.has(a):
				nb[a] = []
			nb[a].append(t)
	var tri_in := {}
	var q := [wid[seed]]
	var seen := {wid[seed]: true}
	while not q.is_empty():
		var v: int = q.pop_back()
		for t: int in nb.get(v, []):
			if tri_in.has(t):
				continue
			var ok := true
			for e in 3:
				var w := ix[t + e]
				var c: Color = col.call(w)
				# the pipe's colour or its darker stem (not the skin, nor a grey beard's shadows)
				var pipeish: bool = _hue(c).distance_to(_hue(pc)) < 0.5 and (cd.call(c, pc) < 0.3 or c.get_luminance() < pc.get_luminance()) and cd.call(c, skin_c) > 0.25
				if P[w].distance_to(P[seed]) > 0.22 or not pipeish:
					ok = false
			if not ok:
				continue
			tri_in[t] = true
			for e in 3:
				var w: int = wid[ix[t + e]]
				if not seen.has(w):
					seen[w] = true
					q.append(w)
	if tri_in.size() < 20:
		return []
	var keep := PackedInt32Array()
	var out_ix := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		var dst := out_ix if tri_in.has(t) else keep
		dst.append_array(PackedInt32Array([ix[t], ix[t + 1], ix[t + 2]]))
	arr[Mesh.ARRAY_INDEX] = keep
	return _sub_arrays(arr, out_ix)


## The vertices `tris` uses, copied out of `arr` into arrays of their own (indices remapped).
static func _sub_arrays(arr: Array, tris: PackedInt32Array) -> Array:
	var nv: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := {}
	var pix := PackedInt32Array()
	for v in tris:
		if not remap.has(v):
			remap[v] = remap.size()
		pix.append(remap[v])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for ai in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arr[ai] == null or arr[ai].size() == 0:
			continue
		var L = arr[ai]
		var st: int = L.size() / nv
		var C = L.duplicate()
		C.resize(remap.size() * st)
		for v in remap:
			for k in st:
				C[remap[v] * st + k] = L[v * st + k]
		out[ai] = C
	out[Mesh.ARRAY_INDEX] = pix
	return out


## A blend shape that moves nothing, for a surface added to a mesh that has one.
## The "sad" blend shape (Guest.FROWNERS): the painted smile [x, y, w, h] bent the other way, its middle up and its corners down, and the
## face round it along with it, over the face's own curve.
static func _frown(arr: Array, xf: Transform3D, xi: Transform3D, m: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	out.resize(vs.size())
	var c := Vector2(m[0], m[1])
	var hw := float(m[2]) * 0.5
	var mh := float(m[3])
	var near := []
	var zf := -INF
	for v in vs:
		var p := xf * v
		if absf(p.x - c.x) < hw * 2.1 and absf(p.y - c.y) < mh * 1.2 + 0.035:
			near.append(p)
			if absf(p.x - c.x) < hw * 0.7 and absf(p.y - c.y) < mh:
				zf = maxf(zf, p.z)
	near = near.filter(func(p): return p.z > zf - 0.05)
	if near.size() < 12:
		return _shape(arr, out)
	var fit := _quad_fit(near, c)
	var face := func(x: float, y: float) -> float: return fit[1] * x + fit[2] * y + fit[3] * x * x + fit[4] * y * y
	for i in vs.size():
		var p := xf * vs[i]
		var x := p.x - c.x
		var y := p.y - c.y
		var u := absf(x) / hw
		var k := (1.0 - smoothstep(0.95, 2.1, u)) * (1.0 - smoothstep(mh * 1.2, mh * 1.2 + 0.035, absf(y)))
		k *= smoothstep(zf - 0.06, zf - 0.03, p.z)   # eased out round the cheeks and under the chin: cut off there, it left a crease
		if k <= 0.0:
			continue
		var dy := mh * (0.55 - 1.15 * minf(u * u, 1.0)) * k
		out[i] = xi.basis * Vector3(0.0, dy, 0.0 if fit.is_empty() else face.call(x, y + dy) - face.call(x, y))
	return _shape(arr, out)


## Both cheeks filled out from inside, beside the mouth: a mouthful (GuestSnack).
static func _cheeks(arr: Array, xf: Transform3D, xi: Transform3D, m: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var out := PackedVector3Array()
	out.resize(vs.size())
	var hw := maxf(float(m[2]) * 0.5, 0.025)
	for i in vs.size():
		var p := xf * vs[i]
		var q := Vector2(absf(p.x - float(m[0])) - hw - 0.03, p.y - float(m[1]) - 0.008).length() / 0.045
		if q >= 1.0 or p.z < 0.02:
			continue
		var nn := (xf.basis * ns[i]).normalized()
		if nn.z > 0.0:
			out[i] = xi.basis * (nn * 0.013 * (1.0 - smoothstep(0.0, 1.0, q)))
	return _shape(arr, out)


## A blend shape that moves each of `arr`'s points by `by`. Whole, not as differences (the mesh's mode is NORMALIZED): a normal that changes by
## nothing can't be stored as one, and every face got other light as its mouth opened.
static func _shape(arr: Array, by: PackedVector3Array) -> Array:
	var bs := []
	bs.resize(Mesh.ARRAY_MAX)
	var at: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for i in by.size():
		at[i] += by[i]
	bs[Mesh.ARRAY_VERTEX] = at
	bs[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
	bs[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
	return bs


## stage3 weights the head from a fixed neck height, which on a big-headed child is above the chin: the lower face then
## stayed with the body and smeared when the head turned. Whatever already turns with the head at all, from the chin
## (from the face's eyes and mouth) up and within the head's width, turns with it fully; below the chin it eases back.
static func _rigid_head(arr: Array, xf: Transform3D, sk: Skin, chin: float, half: float) -> void:
	var head := -1
	var limbs := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "b_Head":
			head = i
		elif nm.begins_with("b_Arm") or nm.begins_with("b_Elbow") or nm.begins_with("b_Fing") or nm == "b_Tip":
			limbs[i] = true
	if head < 0:
		return
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bo.size() / maxi(1, vs.size())
	for v in vs.size():
		var p := xf * vs[v]
		if absf(p.x) > half or p.y < chin - 0.025:
			continue
		var slot := -1
		var low := 0
		var wh := 0.0
		var wl := 0.0
		for k in per:
			var bi := bo[v * per + k]
			var w := we[v * per + k]
			if bi == head:
				slot = k
				wh = w
			elif limbs.has(bi):
				wl += w
			if w < we[v * per + low]:
				low = k
		if wh >= 0.999 or wl > 0.1:
			continue   # already the head's, or a raised mitten
		var want := lerpf(wh, 1.0, smoothstep(chin - 0.025, chin, p.y))
		if slot < 0:   # the head takes the least-used slot
			slot = low
			wh = we[v * per + slot]
			bo[v * per + slot] = head
		var rest := 1.0 - wh
		for k in per:
			if k != slot:
				we[v * per + k] = we[v * per + k] * (1.0 - want) / rest if rest > 0.0001 else 0.0
		we[v * per + slot] = want
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we


static func _hue(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b) / maxf(0.01, maxf(c.r, maxf(c.g, c.b)))


## A beard hangs below the chin over the chest: below _rigid_head's line it stayed with the body and tore away from the
## face as the head turned. The beard is found by its colour (what is just under the mouth, when that is not skin) and
## grown over the mesh from there, below the chin and within the head's width; all of it turns with the head.
static func _beard(arr: Array, xf: Transform3D, sk: Skin, chin: float, half: float, im: Image, skin_c: Color, mouth_y: float, drop: float) -> bool:
	var head := -1
	for i in sk.get_bind_count():
		if String(sk.get_bind_name(i)) == "b_Head":
			head = i
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	if head < 0 or uv.is_empty() or ix.is_empty():
		return false
	var per := bo.size() / maxi(1, vs.size())
	var W := im.get_width()
	var H := im.get_height()
	var col := func(v: int) -> Color:
		return im.get_pixel(clampi(int(uv[v].x * W), 0, W - 1), clampi(int(uv[v].y * H), 0, H - 1))
	var P := PackedVector3Array()
	P.resize(vs.size())
	var seed := -1
	var best := INF
	for v in vs.size():
		P[v] = xf * vs[v]
		var d := Vector2(P[v].x, P[v].y - (chin - 0.02)).length() - P[v].z * 0.5   # under the chin, frontmost
		if absf(P[v].y - (chin - 0.02)) < 0.02 and absf(P[v].x) < 0.03 and d < best:
			best = d
			seed = v
	if seed < 0:
		return false
	var bc: Color = col.call(seed)
	if skin_c.a == 0.0 or Vector3(bc.r - skin_c.r, bc.g - skin_c.g, bc.b - skin_c.b).length() < 0.2:
		return false   # no beard: skin (or a scarf the same colour as the face) under the mouth
	var under := []   # the front of the chin just under the mouth: a beard covers it, a jumper or scarf below it does not
	var front := -INF
	for v in vs.size():
		if absf(P[v].x) < 0.03 and P[v].y > lerpf(chin, mouth_y, 0.45) and P[v].y < mouth_y - 0.02:
			under.append(v)
			front = maxf(front, P[v].z)
	under = under.filter(func(v: int) -> bool: return P[v].z > front - 0.03)
	var hairy := under.filter(func(v: int) -> bool:
		var c: Color = col.call(v)
		return Vector3(c.r - bc.r, c.g - bc.g, c.b - bc.b).length() < Vector3(c.r - skin_c.r, c.g - skin_c.g, c.b - skin_c.b).length())
	if hairy.size() < 7 or hairy.size() <= 0.4 * under.size():   # a scarf wound high touches a point or two of it
		return false
	var wid := PackedInt32Array()   # vertices split at a UV seam are one point: weld them by position
	wid.resize(vs.size())
	var key := {}
	var dup := {}
	for v in vs.size():
		var kk := Vector3i(roundi(P[v].x * 2000.0), roundi(P[v].y * 2000.0), roundi(P[v].z * 2000.0))
		if not key.has(kk):
			key[kk] = v
			dup[v] = []
		wid[v] = key[kk]
		dup[wid[v]].append(v)
	seed = wid[seed]
	var nb := {}
	for t in range(0, ix.size(), 3):
		for e in 3:
			var a := wid[ix[t + e]]
			var b := wid[ix[t + (e + 1) % 3]]
			if not nb.has(a):
				nb[a] = []
			nb[a].append(b)
			if not nb.has(b):
				nb[b] = []
			nb[b].append(a)
	var seen := {seed: true}
	var q := [seed]
	var members := []
	while not q.is_empty():
		var w0: int = q.pop_back()
		members.append(w0)
		for n: int in nb.get(w0, []):
			if seen.has(n):
				continue
			seen[n] = true
			var p := P[n]
			if p.y > chin + 0.01 or p.y < chin - drop or absf(p.x) > half:
				continue
			var c: Color = col.call(n)
			if Vector3(c.r - bc.r, c.g - bc.g, c.b - bc.b).length() < 0.25 and _hue(c).distance_to(_hue(bc)) < 0.15:   # baked shading darkens the beard in its folds but keeps its hue; a fleece collar in shade is as dark, not as grey
				q.append(n)
	# all of it turns with the head at the chin, less toward the tip: a long beard turned rigidly swung through the chest
	# and tore where it met the coat; this way it twists a little instead. The ring round it eases from it to the body.
	var ymin := chin
	for w0: int in members:
		ymin = minf(ymin, P[w0].y)
	var set_head := func(v: int, wh: float) -> void:
		var slot := -1
		var low := 0
		var other := 0.0
		for k in per:
			if bo[v * per + k] == head:
				slot = k
			elif we[v * per + k] > 0.0:
				other += we[v * per + k]
			if we[v * per + k] < we[v * per + low]:
				low = k
		if slot < 0:
			slot = low
			other -= we[v * per + low]
			bo[v * per + slot] = head
		for k in per:
			if k == slot:
				we[v * per + k] = wh if other > 0.001 else 1.0
			elif other > 0.001:
				we[v * per + k] *= (1.0 - wh) / other
			else:
				we[v * per + k] = 0.0
	var wh_of := {}
	for w0: int in members:
		var t := clampf((chin - P[w0].y) / maxf(0.01, chin - ymin), 0.0, 1.0)
		wh_of[w0] = 1.0 - 0.5 * smoothstep(0.2, 1.0, t)
		for v: int in dup[w0]:
			set_head.call(v, wh_of[w0])
	for w0: int in members:
		for n: int in nb.get(w0, []):
			if wh_of.has(n):
				continue
			var cur := 0.0
			for k in per:
				if bo[n * per + k] == head:
					cur += we[n * per + k]
			var ring: float = maxf(cur, float(wh_of[w0]) * 0.5)
			wh_of[n] = ring
			for v: int in dup[n]:
				set_head.call(v, ring)
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we
	return true


## z = a + b dx + c dy + d dx^2 + e dy^2 about `c`, least squares (5x5 normal equations, Gaussian elimination).
static func _quad_fit(pts: Array, c: Vector2) -> Array:
	var A := []
	for i in 5:
		A.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for p: Vector3 in pts:
		var dx := p.x - c.x
		var dy := p.y - c.y
		var f := [1.0, dx, dy, dx * dx, dy * dy]
		for i in 5:
			for j in 5:
				A[i][j] += f[i] * f[j]
			A[i][5] += f[i] * p.z
	for i in 5:
		var piv := i
		for r in range(i + 1, 5):
			if absf(A[r][i]) > absf(A[piv][i]):
				piv = r
		var t = A[i]
		A[i] = A[piv]
		A[piv] = t
		if absf(A[i][i]) < 1e-12:
			return []
		for r in 5:
			if r != i:
				var m: float = A[r][i] / A[i][i]
				for j in range(i, 6):
					A[r][j] -= m * A[i][j]
	var out := []
	for i in 5:
		out.append(A[i][5] / A[i][i])
	return out


## Where the face's surface is at (x, y) in person space: [z, normal] of the head's front there (for the lids and mouth).
func surf(x: float, y: float) -> Array:
	var z := -INF
	var n := Vector3.ZERO
	var face := -INF   # a sparse face can have no point right here while the back of the head does
	for q in body.front:
		if absf(q[0].x - x) < 0.03 and absf(q[0].y - y) < 0.03:
			face = maxf(face, q[0].z)
	for r in [0.008, 0.016, 0.03]:
		for q in body.front:
			if absf(q[0].x - x) < r and absf(q[0].y - y) < r and q[0].z > face - 0.1:
				z = maxf(z, q[0].z)
		if z > -INF:
			for q in body.front:   # the face and its glasses, not a ponytail behind the head
				if absf(q[0].x - x) < r and absf(q[0].y - y) < r and q[0].z > z - 0.15:
					n += q[1]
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


## How far `p` (torso space) with radius `r` is sunk into the body's front (0 when clear, beside it or behind the back).
func sink(p: Vector3, r: float) -> float:
	if body.is_empty():
		return 0.0
	var c := Vector2i(floori(p.x / GRID), floori(p.y / GRID))
	if not body.zf.has(c):
		return 0.0
	var front: float = body.zf[c]
	if p.z < float(body.zb[c]) or p.z >= front + r:
		return 0.0
	var out := 1 if p.x > 0.0 else -1
	if not (body.zf.has(c + Vector2i(out, 0)) and body.zf.has(c + Vector2i(out * 2, 0))):
		return 0.0   # just inside the body's side: a sleeve resting against it, not sunk in (counted as buried its whole depth, the elbow swung round to the front)
	return front + r - p.z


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


var _blink_t := 1.0 + randf() * 3.0
var _blink := 0.0


const FULL := 8.0        ## m: always posed every frame
const FAR := 20.0        ## m: posed 60 times a second at most
const AFAR := 40.0       ## m: 30 times a second. A walker's step between two poses is under a pixel there
const MARGIN := 4.0      ## m outside the view that still counts as in it: a shadow or a dog's lead reaches in

## Someone last posed `since` s ago can go without it this frame: far off, they also wait for a frame with time to spare.
static func waits(n: Node3D, since: float) -> bool:
	return _waits(rest(n), since)


static func _waits(r: float, since: float) -> bool:
	if r == 0.0:
		return false
	if since + 0.002 < r or not Paced.spare and since < r * 2.0:
		return true
	if _turns_at != Engine.get_process_frames():
		_turns_at = Engine.get_process_frames()
		turns = 0
	if turns >= TURNS and since < r * 2.0 and not _headless:   # enough for this frame: twenty of them due at once was 2 ms more on it
		return true
	turns += 1
	return false


const TURNS := 7   ## people far off or out of view moved or posed in one frame
static var turns := 0
static var _turns_at := -1
static var _headless := DisplayServer.get_name() == "headless"


static var _seen_at := -1          ## the frame these are of, looked up once for everyone
static var _cam: Camera3D = null
static var _eye := Vector3.ZERO
static var _way := Vector3.FORWARD
static var _far_k := 1.0


## Seconds someone at `n` can go between poses: 0 (every frame) near by, 1/60 and then 1/30 far off, 1/20 out of view.
static func rest(n: Node3D) -> float:
	if not n.is_inside_tree():
		return 0.0
	if _seen_at != Engine.get_process_frames() or not is_instance_valid(_cam):
		_seen_at = Engine.get_process_frames()
		_cam = n.get_viewport().get_camera_3d()
		if _cam == null:
			return 0.0
		_eye = _cam.global_position
		_way = -_cam.global_basis.z.normalized()
		_far_k = _cam.fov / 75.0   # through the telescope far is near
	var p := n.global_position + Vector3.UP
	var d := _eye.distance_to(p)
	if d < FULL:
		return 0.0
	if not _cam.is_position_in_frustum(p.move_toward(_eye + _way * (p - _eye).dot(_way), MARGIN)):
		return 0.05
	d *= _far_k
	return 1.0 / 30.0 if d > AFAR else 1.0 / 60.0 if d > FAR else 0.0


var _posed_once := false
var _curled := false
var _since := randf() * 0.05   ## s since the last pose, so a crowd doesn't all take the same frame


func _process(dt: float) -> void:
	_since += dt
	var r := 0.0
	if guest:
		r = rest(person)
		if _waits(r, _since):
			return
	var _dt := _since
	_since = 0.0
	if guest:
		if guest.eat == null and not posed:   # eating clears its own hands before it puts the bowl and spoon in them
			if r < 0.03 or not _posed_once:   # past AFAR or out of view, a hand a little into a coat can't be seen
				guest.clear_hands()
				_posed_once = true
		if not posed:
			guest.smooth_arms(_dt)
			if r == 0.0 or not _curled:   # nor fingers and blinks past FAR
				_curl(_dt)
				_curled = true
		if r == 0.0 and not guest.lids.is_empty():
			_lids(_dt)
		_open_mouth(_dt)
		_pipe_shown(guest.eat == null)
	if drawn or (guest and guest.gaiter and guest.gaiter.in_physics):   # walked on physics frames: the joints as they are drawn, between two of them, or a planted boot shivers
		var inv := person.get_global_transform_interpolated().affine_inverse()
		for p in pairs:
			skel.set_bone_global_pose(p[1], _skel_inv * inv * p[2].get_global_transform_interpolated() * p[3])
	else:
		for p in pairs:
			skel.set_bone_global_pose(p[1], _skel_inv * _rel(p[2]) * p[3])
	if sway:
		sway.step(_dt)
	if eyes:
		eyes.transform = skel.get_bone_global_pose(_head[1]) * (_head[3] as Transform3D).affine_inverse()
