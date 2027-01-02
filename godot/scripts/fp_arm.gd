class_name FpArm
extends Skeleton3D
## Joints for one of the keeper's first-person arms (Hands): the modelled mitten, cuff and sleeve (keeper_arms.py, a straight
## tube along +Z from the hand) bend at the wrist and the elbow, so the hand can hold a handle, the forearm run to the elbow and
## the upper arm on to the shoulder. Without it an arm was one stiff piece and could only slide and tip.
## `make(arm)` puts it on an arm from Hands._make_arm; `reach` bends it, once the arm (the hand) has been placed.

const WRIST := 0.062      ## along the arm, in its own (unscaled) metres
const ELBOW := 0.245
const END := 0.69        ## where the modelled sleeve stops: past any shoulder, so it is only ever bent, never drawn out (keeper_arms.py sleeve)
const THICK := 0.065     ## m from its middle to the outside of the sleeve there
const UPPER := 0.225     ## the elbow on to the shoulder, where an arm bends by `elbow_at`
## As far as a hand is ever from its shoulder, in the same measure: drawn at 0.92 (bed, car, tunnel) that is the keeper's own arm, 0.62 m. What is
## farther off than that is reached by leaning to it, never by a longer sleeve (Christian, 2027-01-01).
const LONG := 0.674
## The most of an arm drawn in the world (0.92) that is ever seen at once: the forearm and no more, so lean in and look up a little rather than down a
## whole sleeve. On foot, drawn larger, it is always far less.
const SHOWN := 0.45
const SOFT_WRIST := 0.022 ## how far either side of a joint the cloth shares the bend
const SOFT_ELBOW := 0.075
## hand, half the wrist's bend, forearm, half the elbow's, upper arm: a half-way bone at each joint keeps the sleeve round there
const AT := [0.0, WRIST, WRIST, ELBOW, ELBOW]

var far := 0.0           ## how far off the shoulder is it was bent to last, from its hand (0: held straight, to none)

static var _meshes := {}  ## the arm's meshes with weights, by the mesh they were made from


static func make(arm: Node3D) -> FpArm:
	var s := FpArm.new()
	s.name = "Joints"
	var skin := Skin.new()
	for i in AT.size():
		s.add_bone("b%d" % i)
		s.set_bone_rest(i, Transform3D(Basis(), Vector3(0, 0, AT[i])))
		skin.add_bind(i, Transform3D(Basis(), Vector3(0, 0, -AT[i])))
	s.reset_bone_poses()
	arm.add_child(s)
	for mi: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		var own: Array = range(mi.mesh.get_surface_count()).map(func(i): return mi.get_active_material(i))
		mi.mesh = _weighted(mi.mesh)
		for i in own.size():
			mi.set_surface_override_material(i, own[i])
		mi.skin = skin
		mi.skeleton = mi.get_path_to(s)
		mi.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	return s


static func _weighted(from: Mesh) -> ArrayMesh:
	if _meshes.has(from):
		return _meshes[from]
	var m := ArrayMesh.new()
	for s in from.get_surface_count():
		var arr := from.surface_get_arrays(s)
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for p in pts:
			var at := 0.0   # 0..4 along the chain of bones
			if p.z > (WRIST + ELBOW) * 0.5:
				at = 2.0 + clampf((p.z - ELBOW) / SOFT_ELBOW + 1.0, 0.0, 2.0)
			else:
				at = clampf((p.z - WRIST) / SOFT_WRIST + 1.0, 0.0, 2.0)
			var b := mini(int(at), 3)
			var k := smoothstep(0.0, 1.0, at - b)
			bones.append_array([b, b + 1, 0, 0])
			weights.append_array([1.0 - k, k, 0.0, 0.0])
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[from] = m
	return m


## Where the elbow goes for a wrist at `w` and a shoulder at `sh`, bending toward `pole`; `k` is the arm's scale.
static func elbow_at(w: Vector3, sh: Vector3, pole: Vector3, k: float, above := UPPER) -> Vector3:
	var fore := (ELBOW - WRIST) * k
	var upper := above * k
	var d := sh - w
	var l := clampf(d.length(), absf(fore - upper) + 0.02, fore + upper - 0.002)
	var ax := d.normalized()
	var along := (fore * fore - upper * upper + l * l) / (2.0 * l)
	var out := (pole - ax * pole.dot(ax)).normalized()
	return w + ax * along + out * sqrt(maxf(0.0, fore * fore - along * along))


## Bend to the elbow at `elbow` and on toward the shoulder at `sh` (global) and past it. The arm node itself is the hand.
func reach(elbow: Vector3, sh: Vector3) -> void:
	var inv := (get_parent() as Node3D).global_transform.affine_inverse()
	var w := Vector3(0, 0, WRIST)
	var e := inv * elbow
	var fore := Quaternion(Vector3.BACK, (e - w).normalized())
	var up := Quaternion(fore * Vector3.BACK, (inv * sh - e).normalized()) * fore
	var at := w + fore * Vector3(0, 0, ELBOW - WRIST)
	_pose(1, Quaternion.IDENTITY.slerp(fore, 0.5), w)
	_pose(2, fore, w)
	_pose(3, fore.slerp(up, 0.5), at)
	_pose(4, up, at)
	far = w.length() + (inv * sh - w).length()


## You lean in: the shoulder `sh` comes after a wrist at `w` that is farther off than your arm is long; `k` is the arm's scale.
static func lean(w: Vector3, sh: Vector3, k: float) -> Vector3:
	return w + (sh - w).limit_length((LONG - WRIST) * k)


## Where the elbow hangs for arm `a`'s wrist at `w` and its shoulder at `sh`: below the line between them and a little outward, as your own does, so the
## forearm drops away out of the picture instead of a whole straight arm lying across it.
static func hang(a: Node3D, w: Vector3, sh: Vector3, k: float) -> Vector3:
	var out := (w - sh).cross(Vector3.UP).normalized() * (-1.0 if a.name == &"armL" else 1.0)
	return elbow_at(w, sh, Vector3.DOWN + out * 0.4, k, LONG - ELBOW)


## Arm `a` (made with Hands._make_arm, a fist) with its hand round what is at `at`, the thumb toward `thumb`, and its sleeve drawn back to the shoulder
## at `sh` (global), out of sight behind your eyes; `hangs`: the elbow drops, where there is nothing under it to go through. For the back of the hand to be up, a thumb points inward, toward the other hand.
static func hold(a: Node3D, at: Vector3, thumb: Vector3, sh: Vector3, k: float, hangs := false) -> void:
	var side := -1.0 if a.name == &"armL" else 1.0
	var b := Hands._grip_frame(thumb * side, (hang(a, at, sh, k) if hangs else sh) - at, 1.0) * Basis.from_scale(Vector3(side, 1, 1) * k)
	a.global_transform = Transform3D(b, at - b * (a.get_meta("cup") as Vector3))
	var w := a.global_transform * Vector3(0, 0, WRIST)
	(a.get_node(^"Joints") as FpArm).reach(hang(a, w, sh, k) if hangs else (w + sh) * 0.5, sh)


## Held straight, hand to shoulder.
func straight() -> void:
	far = 0.0
	for i in range(1, AT.size()):
		_pose(i, Quaternion.IDENTITY, Vector3(0, 0, AT[i]))


func _pose(i: int, q: Quaternion, at: Vector3) -> void:
	set_bone_pose_rotation(i, q)
	set_bone_pose_position(i, at)


## How far arm `a`'s hand is from its shoulder now, in metres.
static func long(a: Node3D) -> float:
	return (a.get_node(^"Joints") as FpArm).far * a.global_basis.z.length()


## How much of arm `a` is in the picture, from the middle of its hand on toward the shoulder, in the model's own measure (its drawn size divided out).
static func seen(a: Node3D) -> float:
	var cam := a.get_viewport().get_camera_3d()
	var s := a.get_node(^"Joints") as FpArm
	var to := cam.get_global_transform_interpolated().affine_inverse() * a.get_global_transform_interpolated()
	var at := [Vector3.ZERO, s.get_bone_global_pose(2).origin, s.get_bone_global_pose(4).origin, s.end()]
	var tall := tan(deg_to_rad(cam.fov * 0.5))
	var wide := tall * a.get_viewport().get_visible_rect().size.aspect()
	var sum := 0.0
	for i in 3:
		for k in 24:
			var p: Vector3 = to * (at[i] as Vector3).lerp(at[i + 1], (k + 0.5) / 24.0)
			if -p.z > cam.near and absf(p.x) < wide * -p.z and absf(p.y) < tall * -p.z:
				sum += (at[i] as Vector3).distance_to(at[i + 1]) / 24.0
	return sum


## Where its sleeve ends now, in the arm's own space.
func end() -> Vector3:
	return get_bone_global_pose(AT.size() - 1) * Vector3(0, 0, END - ELBOW)


## The checks: what is wrong with an arm you see ("" if nothing): its hand is farther from its shoulder than a real one, its cloth is pulled out of
## shape, or its sleeve is seen to end in the air.
static func wrong(a: Node3D) -> String:
	if a == null or not a.is_visible_in_tree() or not a.has_node(^"Joints"):
		return ""
	var most := LONG * a.global_basis.z.length()
	if LONG * a.get_global_transform_interpolated().basis.z.length() < 0.05:   # drawn in to nothing, as what you hold is while you change it
		return ""
	if long(a) > most + 0.005:
		return "a hand is %.2f m from its shoulder, and a real arm is %.2f" % [long(a), most]
	var j := a.get_node(^"Joints") as FpArm
	for i in AT.size():
		if not j.get_bone_pose_scale(i).is_equal_approx(Vector3.ONE):
			return "its sleeve is stretched %s" % j.get_bone_pose_scale(i)
	var cam := a.get_viewport().get_camera_3d()
	if cam == null:
		return ""
	if seen(a) > SHOWN:
		return "you look down a whole sleeve, %.2f of it" % seen(a)
	# both where they are drawn: on a sled at speed a physics step's place is 20 cm from the picture's
	var at := cam.get_global_transform_interpolated().affine_inverse() * a.get_global_transform_interpolated() * (a.get_node(^"Joints") as FpArm).end()
	var up := tan(deg_to_rad(cam.fov * 0.5)) * -at.z
	var wide := THICK * a.global_basis.z.length()   # the whole of its round end, not only its middle
	if -at.z > cam.near and absf(at.y) < up + wide and absf(at.x) < up * a.get_viewport().get_visible_rect().size.aspect() + wide:
		return "a sleeve ends in the picture, at %s from your eyes" % at
	return ""


## The checks: a hand you see from its palm's side, as nobody holds their own.
static func palm_up(a: Node3D) -> bool:
	if a == null or not a.is_visible_in_tree() or a.global_basis.orthonormalized().y.y > -0.35:
		return false
	var cam := a.get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(a.global_position)
