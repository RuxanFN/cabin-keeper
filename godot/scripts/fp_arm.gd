class_name FpArm
extends Skeleton3D
## Joints for one of the keeper's first-person arms (Hands): the modelled mitten, cuff and sleeve (keeper_arms.py, a straight
## tube along +Z from the hand) bend at the wrist and the elbow, so the hand can hold a handle, the forearm run to the elbow and
## the upper arm on to the shoulder. Without it an arm was one stiff piece and could only slide and tip.
## `make(arm)` puts it on an arm from Hands._make_arm; `reach` bends it, once the arm (the hand) has been placed.

const WRIST := 0.062      ## along the arm, in its own (unscaled) metres
const ELBOW := 0.245
const END := 0.47
## As long as an arm is ever drawn, hand to shoulder, in the same measure: drawn at 0.92 (bed, car, tunnel) that is the keeper's own arm, 0.62 m. What is
## farther off than that is reached by leaning to it, never by a longer sleeve (Christian, 2027-01-01).
const LONG := 0.674
const SOFT_WRIST := 0.022 ## how far either side of a joint the cloth shares the bend
const SOFT_ELBOW := 0.075
## hand, half the wrist's bend, forearm, half the elbow's, upper arm: a half-way bone at each joint keeps the sleeve round there
const AT := [0.0, WRIST, WRIST, ELBOW, ELBOW]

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
static func elbow_at(w: Vector3, sh: Vector3, pole: Vector3, k: float) -> Vector3:
	var fore := (ELBOW - WRIST) * k
	var upper := (END - ELBOW) * k
	var d := sh - w
	var l := clampf(d.length(), absf(fore - upper) + 0.02, fore + upper - 0.002)
	var ax := d.normalized()
	var along := (fore * fore - upper * upper + l * l) / (2.0 * l)
	var out := (pole - ax * pole.dot(ax)).normalized()
	return w + ax * along + out * sqrt(maxf(0.0, fore * fore - along * along))


## Bend to the elbow at `elbow` and on toward the shoulder at `sh` (global). The arm node itself is the hand. `draw_out`: a shoulder farther
## than the modelled sleeve is long draws it out to there, so its end never shows, but never past LONG.
func reach(elbow: Vector3, sh: Vector3, draw_out := false) -> void:
	var inv := (get_parent() as Node3D).global_transform.affine_inverse()
	var w := Vector3(0, 0, WRIST)
	var e := inv * elbow
	var fore := Quaternion(Vector3.BACK, (e - w).normalized())
	var up := Quaternion(fore * Vector3.BACK, (inv * sh - e).normalized()) * fore
	var k := clampf((inv * sh - w).length() / (END - WRIST), 1.0, (LONG - WRIST) / (END - WRIST)) if draw_out else 1.0
	var at := w + fore * Vector3(0, 0, (ELBOW - WRIST) * k)
	_pose(1, Quaternion.IDENTITY.slerp(fore, 0.5), w)
	_pose(2, fore, w)
	_pose(3, fore.slerp(up, 0.5), at)
	_pose(4, up, at)
	for i in [2, 3, 4]:
		set_bone_pose_scale(i, Vector3(1, 1, k))


## Arm `a` (made with Hands._make_arm, a fist) with its hand round what is at `at`, the thumb toward `thumb`, and its sleeve drawn back to the shoulder
## at `sh` (global), out of sight behind your eyes. For the back of the hand to be up, a thumb points inward, toward the other hand.
static func hold(a: Node3D, at: Vector3, thumb: Vector3, sh: Vector3, k: float) -> void:
	var side := -1.0 if a.name == &"armL" else 1.0
	var b := Hands._grip_frame(thumb * side, sh - at, 1.0) * Basis.from_scale(Vector3(side, 1, 1) * k)
	a.global_transform = Transform3D(b, at - b * (a.get_meta("cup") as Vector3))
	(a.get_node(^"Joints") as FpArm).reach(a.global_transform * Vector3(0, 0, WRIST) * 0.5 + sh * 0.5, sh, true)


## Held straight, the sleeve drawn out until it ends `to` along the arm. The hand and its cuff stay as they are.
func stretch(to: float) -> void:
	var k := (to - WRIST) / (END - WRIST)
	for i in range(1, AT.size()):
		_pose(i, Quaternion.IDENTITY, Vector3(0, 0, WRIST + (AT[i] - WRIST) * k))
		set_bone_pose_scale(i, Vector3(1, 1, 1.0 if i == 1 else k))


func _pose(i: int, q: Quaternion, at: Vector3) -> void:
	set_bone_pose_rotation(i, q)
	set_bone_pose_position(i, at)


## How long arm `a` is drawn now, in metres: from the middle of its hand by the wrist and the elbow to the sleeve's end.
static func long(a: Node3D) -> float:
	var s := a.get_node(^"Joints") as FpArm
	var at := [Vector3.ZERO, s.get_bone_global_pose(2).origin, s.get_bone_global_pose(4).origin, s.end()]
	var sum := 0.0
	for i in 3:
		sum += (at[i] as Vector3).distance_to(at[i + 1])
	return sum * a.global_basis.z.length()


## Where its sleeve ends now, in the arm's own space.
func end() -> Vector3:
	return get_bone_global_pose(AT.size() - 1) * Vector3(0, 0, END - ELBOW)


## The checks: what is wrong with an arm you see ("" if nothing): it is longer than a real one, or its sleeve is seen to end in the air.
static func wrong(a: Node3D) -> String:
	if a == null or not a.is_visible_in_tree() or not a.has_node(^"Joints"):
		return ""
	var most := LONG * a.global_basis.z.length()
	if LONG * a.get_global_transform_interpolated().basis.z.length() < 0.05:   # drawn in to nothing, as what you hold is while you change it
		return ""
	if long(a) > most + 0.005:
		return "an arm is drawn %.2f m long, and a real one is %.2f" % [long(a), most]
	var cam := a.get_viewport().get_camera_3d()
	if cam == null:
		return ""
	# both where they are drawn: on a sled at speed a physics step's place is 20 cm from the picture's
	var at := cam.get_global_transform_interpolated().affine_inverse() * a.get_global_transform_interpolated() * (a.get_node(^"Joints") as FpArm).end()
	var up := tan(deg_to_rad(cam.fov * 0.5)) * -at.z
	if -at.z > cam.near and absf(at.y) < up and absf(at.x) < up * a.get_viewport().get_visible_rect().size.aspect():
		return "a sleeve ends in the picture, at %s from your eyes" % at
	return ""


## The checks: a hand you see from its palm's side, as nobody holds their own.
static func palm_up(a: Node3D) -> bool:
	if a == null or not a.is_visible_in_tree() or a.global_basis.orthonormalized().y.y > -0.35:
		return false
	var cam := a.get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(a.global_position)
