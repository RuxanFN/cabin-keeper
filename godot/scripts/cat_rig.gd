class_name CatRig
extends RefCounted
## Biscuit's body (1.0 makeCatGLB and the pose blend in updateCat): `cat_tripo.glb` (Tripo models cut into parts by `blender/build_cat_tripo.py`; Body, Head, four legs, Tail0..6, ears, eyes,
## jaw) driven every frame from the brain's state: a pose blended from POSES, a diagonal walk or gallop, hops,
## head look, blinks, ears, breathing and tail wag. The same rig dresses a kitten (a smaller copy with a simpler pose).
## Rotations are applied in Three.js's XYZ order, so the 1.0 numbers carry over unchanged.

## rz body pitch (+ nose up) · hz/hy head pitch/yaw · fl/bl front/back leg swing (the hip-to-paw line) · legS that line over the leg's length (the elbows and hocks bend to fit) · hdx/hdy/hdz head offset (small: the head is skinned to the neck, so a big drop crushes it into her shoulders) ·
## tb/tz/tc tail pitch (base / middle / tip, - is up) · ty tail curl to the side, ta its root's own · sy/sz how far each of her two spine joints bends (to the side / + chest up)
const POSES := {
	"stand": {"y": .27, "rz": 0.0, "hz": .08, "hy": 0.0, "fl": 0.0, "bl": 0.0, "legS": 1.0, "hdx": 0.0, "hdy": 0.0, "hdz": 0.0, "tb": -.95, "tz": .12, "tc": -.38, "ty": 0.0, "ta": 0.0, "sy": 0.0, "sz": 0.0, "eyes": 0.0},
	"sit": {"y": .21, "rz": .5, "hz": -.4, "hy": 0.0, "fl": -.5, "bl": .80, "legS": 1.0, "hdx": 0.0, "hdy": 0.0, "hdz": 0.0, "tb": .62, "tz": -.21, "tc": -.16, "ty": .42, "ta": .5, "sy": 0.0, "sz": 0.0, "eyes": 0.0},
	"loaf": {"y": 0.108, "rz": 0.0, "hz": -.02, "hy": 0.0, "fl": -.22, "bl": .98, "legS": .40, "hdx": -.005, "hdy": -.012, "hdz": 0.0, "tb": 1.12, "tz": -.15, "tc": -.12, "ty": .38, "ta": .6, "sy": 0.0, "sz": 0.0, "eyes": 0.0},
	"held": {"y": 0.13, "rz": .26, "hz": -.2, "hy": 0.0, "fl": .3, "bl": .45, "legS": .7, "hdx": 0.0, "hdy": 0.0, "hdz": 0.0, "tb": .75, "tz": -.12, "tc": -.10, "ty": -.25, "ta": -.5, "sy": 0.0, "sz": 0.0, "eyes": 0.0},   # in your arms
	"perch": {"y": 0.112, "rz": .10, "hz": -.04, "hy": 0.0, "fl": -.10, "bl": .90, "legS": .46, "hdx": 0.0, "hdy": 0.0, "hdz": 0.0, "tb": 1.0, "tz": -.12, "tc": -.10, "ty": -.35, "ta": -.5, "sy": 0.0, "sz": 0.0, "eyes": 0.0},   # on your shoulder
	"sleep": {"y": 0.112, "rz": 0.0, "hz": -0.22, "hy": 0.42, "fl": -.22, "bl": .98, "legS": .40, "hdx": .003, "hdy": -0.06, "hdz": 0.0, "tb": 0.86, "tz": -.10, "tc": -.06, "ty": -0.33, "ta": -0.6, "sy": 0.82, "sz": -0.21, "eyes": 1.0},
	"crouch": {"y": 0.14, "rz": -.06, "hz": .16, "hy": 0.0, "fl": -.12, "bl": 0.05, "legS": 0.55, "hdx": .005, "hdy": -.01, "hdz": 0.0, "tb": .32, "tz": .02, "tc": -.12, "ty": 0.0, "ta": 0.0, "sy": 0.0, "sz": 0.0, "eyes": 0.0},
	"knead": {"y": .235, "rz": -.05, "hz": .06, "hy": 0.0, "fl": .22, "bl": -.08, "legS": .9, "hdx": 0.0, "hdy": -.005, "hdz": 0.0, "tb": -.7, "tz": .1, "tc": -.3, "ty": 0.0, "ta": 0.0, "sy": 0.0, "sz": -.05, "eyes": 0.0},
	"stretch": {"y": .235, "rz": -.16, "hz": .5, "hy": 0.0, "fl": 1.25, "bl": -.12, "legS": .92, "hdx": 0.0, "hdy": -.01, "hdz": 0.0, "tb": -1.15, "tz": .1, "tc": -.2, "ty": 0.0, "ta": 0.0, "sy": 0.0, "sz": -.17, "eyes": 0.0},
}

var root: Node3D
var body: Node3D
var head: Node3D
var torso: MeshInstance3D
var skel: Skeleton3D          ## torso, head and legs are one skinned mesh: bones `head`, `LegFL`... copy their nodes, `torso` breathes
var skel_t: Transform3D       ## the skeleton in Body space
var skin_bones: Array = []    ## per bone: [index, its node (null: torso), the node's rest in Body space, the bone's rest]
var coat: ShaderMaterial      ## her fur, with lids that slide (biscuit_fur.gdshader)
var lid := 0.0                ## how far her lids are closed, 0..1
var legs: Array = []
var lows: Array = []         ## per leg: the elbow (front) / hock (back) node, LegFLLow...
var waist: Node3D             ## grown-up Biscuit only: her two spine joints; the chest carries her head and front legs
var chest: Node3D
var paws: Array = []         ## per leg: the wrist or ankle, LegFLPaw... (grown-up Biscuit only)
var ankle := 0.0             ## its height over the floor, metres
var seg_a: Array = []        ## per leg: hip to that joint, metres
var leg_y: Array = []
var leg_z: Array = []
var leg_len: Array = []      ## hip to wrist or ankle (a kitten: to paw), metres
var upper_points: Array[PackedVector3Array] = []
var low_points: Array[PackedVector3Array] = []
var paw_points: Array[PackedVector3Array] = []
var gait_w := 0.0            ## how much of the gait is in the legs (eases in and out as she starts and stops)
var body_h := .27            ## Body's rest height; the POSES heights are 1.0's, for its .27
var leg_k := 1.0             ## how far this model's body drops per 1.0 metre of pose drop (its leg length over 1.0's)
var head_base := Vector3(.27, .11, 0)
var tail: Array = []
var ears: Array = []
var ear_base: Array = []
var jaw: Node3D               ## grown-up Biscuit only: her lower jaw, with the tongue on it
var tongue: MeshInstance3D
var pocket: MeshInstance3D    ## the lining of her mouth
var teeth: Array = []         ## little fangs: the upper two on her head, the lower two on the jaw
var whiskers: MeshInstance3D  ## grown-up Biscuit only
var whisk := []               ## per whisker: its tip's place at rest (head space), how far the tip is from there, and how fast that changes (cat's parent's space)
var whisk_at := []            ## per whisker: where its rest tip was, and how fast it went, last frame
var fan := 0.0                ## how far her whiskers reach forward (-: laid back), metres at the tip
var lick := 0.0               ## how far her tongue is out, 0..1
var p: Dictionary = POSES.sleep.duplicate()
var look := Vector2.ZERO     ## yaw, pitch of the head
var ear_s := [Vector2.ZERO, Vector2.ZERO]   ## per ear: x out, y back
var ear_tips: Array = []      ## the upper halves of her ears (grown-up Biscuit only)
var ear_fl := [9.0, 9.0]      ## per ear: seconds since its last flick began
var ear_two := [false, false] ## and whether that one is a double
var blink_t := 3.0
var blink_d := 0.0
var wag_a := .1
var wag_f := 1.5
var wag_ph := 0.0
var walk_ph := 0.0          ## strides walked (the fraction is where she is in this one)
var tail_r: Array = []       ## per tail bead: sprung Vector2(yaw, pitch), so the tail follows through instead of snapping
var tail_v: Array = []
var lift_v := 0.0            ## the body's smoothed up/down speed; the tail lags it
var last_wy := NAN
var mouth := 0.0
var dream := 0.0
var dream_t := 6.0
var ear_t := 4.0
var _rng := RandomNumberGenerator.new()


func _init(model := "res://assets/models/cat_tripo.glb") -> void:
	root = (load(model) as PackedScene).instantiate()
	var n := func(nm: String) -> Node3D: return root.find_child(nm, true, false)
	body = n.call("Body")
	head = n.call("Head")
	torso = n.call("CatTorso")
	body_h = body.position.y
	head_base = head.position
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	skel_t = to_root(body).affine_inverse() * to_root(skel)   # not in the tree yet: no global_transform
	var names := ["torso", "Head", "EarL", "EarR", "LegFL", "LegFR", "LegBL", "LegBR"]
	for i in 7:
		names.append("Tail%d" % i)
	names.append_array(["LegFLLow", "LegFRLow", "LegBLLow", "LegBRLow"])   # after the tail: the tail code indexes skin_bones from 8
	if n.call("Jaw"):
		names.append("Jaw")
	waist = n.call("Waist")
	chest = n.call("Chest")
	if chest:
		names.append_array(["Waist", "Chest", "LegFLPaw", "LegFRPaw", "LegBLPaw", "LegBRPaw", "EarLTip", "EarRTip"])
	for b in names:
		var nd: Node3D = null if b == "torso" else n.call(b)
		var i := skel.find_bone(b[0].to_lower() + b.substr(1))   # bones are lower-case: Godot renames ones that clash with a node
		assert(i >= 0, "cat skin: no bone for " + b)
		skin_bones.append([i, nd, body_of(nd) if nd else Transform3D(), skel.get_bone_rest(i)])
	# the tail's mesh rests as Tripo made it, not on the level chain: each link's rest is where its bone lies along it
	for k in 7:
		var sb: Array = skin_bones[8 + k]
		var at: Vector3 = skel_t * (sb[3] as Transform3D).origin
		var nxt: Vector3 = skel_t * (skin_bones[9 + k][3] as Transform3D).origin if k < 6 else at + (at - (skel_t * (skin_bones[7 + k][3] as Transform3D).origin))
		sb[2] = Transform3D(Basis(Quaternion(Vector3.LEFT, (nxt - at).normalized())), at)
	var ss: MeshInstance3D = n.call("ShutSkin")
	ss.visible = false
	var fur: BaseMaterial3D = torso.mesh.surface_get_material(0)
	coat = ShaderMaterial.new()
	coat.shader = preload("res://shaders/biscuit_fur.gdshader")
	coat.set_shader_parameter("coat", fur.albedo_texture)
	coat.set_shader_parameter("bumps", fur.normal_texture)
	coat.set_shader_parameter("rough_metal", fur.roughness_texture)
	coat.set_shader_parameter("lids", (ss.get_active_material(0) as BaseMaterial3D).albedo_texture)
	torso.material_override = coat
	var belly: Node3D = n.call("Belly")
	if belly:   # Tripo models: their belly height over 1.0's (.14) scales the pose drops
		leg_k = (body_h + belly.position.y) / .14
	for nm in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		legs.append(n.call(nm))
		leg_y.append(legs[-1].position.y)
		leg_z.append(legs[-1].position.z)
		lows.append(n.call(nm + "Low"))
		if chest:
			paws.append(n.call(nm + "Paw"))
			ankle = (n.call(nm + "Low") as Node3D).position.y + paws[-1].position.y - (n.call(nm + "Foot") as Node3D).position.y
		leg_len.append(-(n.call(nm + "Foot") as Node3D).position.y - ankle)
		seg_a.append(-(lows[-1] as Node3D).position.y)
	if model == "res://assets/models/cat_tripo.glb":
		cache_paws()
	for i in 7:
		tail.append(n.call("Tail%d" % i))
		tail_r.append(Vector2.ZERO)
		tail_v.append(Vector2.ZERO)
	for nm in ["EarL", "EarR"]:
		ears.append(n.call(nm))
		ear_base.append(ears[-1].rotation)
		if chest:
			ear_tips.append(n.call(nm + "Tip"))
	jaw = n.call("Jaw")
	if jaw:
		tongue = n.call("Tongue")
		pocket = n.call("MouthPocket")
		teeth = [n.call("TeethUp"), n.call("TeethLow")]
		for m in [tongue, pocket] + teeth:
			m.visible = false
	elif n.call("MouthOpen"):   # the kitten's old bead of a mouth: she never opens it
		n.call("MouthOpen").visible = false
	# Only the big parts cast shadows: the fire's omni light renders six shadow passes, so each small part (eyes, lids,
	# ears, tail beads) costing a draw call in all of them adds up across Biscuit and the kittens for a shadow nobody sees.
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var big: bool = m.name == "CatTorso" or m.name.begins_with("Leg")
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whiskers = n.call("Whiskers")
	if whiskers:
		_find_whiskers()
	_rng.randomize()


func _find_whiskers() -> void:
	var a := whiskers.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in 6:
		whisk.append([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		whisk_at.append([Vector3.INF, Vector3.ZERO])
	for v in vs.size():
		if uvs[v].y > .99:
			whisk[int(uvs[v].x * 6.0)][0] = whiskers.transform * vs[v]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/biscuit_whiskers.gdshader")
	m.set_shader_parameter("color", (whiskers.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color)
	whiskers.material_override = m


## Her whiskers are springs: the tips lag when her head moves, swing past and settle, hang a little, and slide along the floor
## instead of through it. Worked out in the space her Cat stands in, so a moving car does not blow them back.
## `forward`: how far she fans them ahead (curious) or lays them back (cross, scared), metres.
func whisk_step(dt: float, forward: float) -> void:
	if whiskers == null or dt <= 0.0:
		return
	fan = lerpf_(fan, forward, 1.0 - exp(-dt * 7.0))
	var c := root.get_parent_node_3d()
	var h := (c.transform if c else Transform3D()) * to_root(head)
	var floor_y := (c.position.y if c else 0.0) + .004
	var bends := PackedVector3Array()
	for i in 6:
		var w: Array = whisk[i]
		var at: Vector3 = h * (w[0] + Vector3(fan, 0, 0))
		var was: Array = whisk_at[i]
		var vel: Vector3 = (at - was[0]) / dt if was[0] != Vector3.INF else Vector3.ZERO
		if was[0] == Vector3.INF or vel.length() > 12.0:   # put somewhere else, not moved there
			w[1] = Vector3.ZERO
			w[2] = Vector3.ZERO
			vel = Vector3.ZERO
			was[1] = Vector3.ZERO
		w[2] -= (vel - was[1]) * .8   # the tip stays behind when the root speeds up
		whisk_at[i] = [at, vel]
		var om := 27.0 + 2.5 * (i % 3) + 1.3 * (i / 3)   # rad/s: no two alike
		var left := minf(dt, .1)
		while left > 0.0:
			var s := minf(left, 1.0 / 120.0)
			w[2] += (-w[1] * om * om - w[2] * om * .44 + Vector3(0, -3.0, 0)) * s
			w[1] += w[2] * s
			left -= s
		w[1] = (w[1] as Vector3).limit_length(.055)
		var low: float = floor_y - (at.y + w[1].y)
		if low > 0.0:
			w[1].y += low
			w[2].y = maxf(0.0, w[2].y)
		bends.append(h.basis.inverse() * w[1] + Vector3(fan, 0, 0))
	(whiskers.material_override as ShaderMaterial).set_shader_parameter("bend", bends)


## Cache the rigid vertices of each leg segment. A planted ankle
## alone is not enough: as the leg swings, the toe can still cut into the rug.
func cache_paws() -> void:
	var arrays := torso.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var skin := torso.skin
	var slots := {}
	var leg_of := {}
	for j in skin.get_bind_count():
		var bone := skel.find_bone(skin.get_bind_name(j))
		for i in 4:
			if bone == skin_bones[15 + i][0]:
				slots[j] = low_points
				leg_of[j] = i
			elif bone == skin_bones[4 + i][0]:
				slots[j] = upper_points
				leg_of[j] = i
			elif bone == skel.find_bone(["legFLPaw", "legFRPaw", "legBLPaw", "legBRPaw"][i]):
				slots[j] = paw_points
				leg_of[j] = i
	for i in 4:
		paw_points.append(PackedVector3Array())
		low_points.append(PackedVector3Array())
		upper_points.append(PackedVector3Array())
	for v in points.size():
		var bind := indices[4 * v]
		if slots.has(bind) and weights[4 * v] > .99:
			var pt := skin.get_bind_pose(bind) * points[v]
			slots[bind][leg_of[bind]].append(pt)


func paw_height(i: int) -> float:
	var t: Transform3D = leg_frame(i) * legs[i].transform
	var low := _lowest(upper_points[i], t)
	t *= lows[i].transform
	low = minf(low, _lowest(low_points[i], t))
	return minf(low, _lowest(paw_points[i], t * paws[i].transform))


func _lowest(points: PackedVector3Array, t: Transform3D) -> float:
	var axis := t.basis.transposed() * Vector3.UP
	var y := INF
	for pt in points:
		y = minf(y, axis.dot(pt))
	return t.origin.y + y


## What leg i hangs from: her hips (Body), or for the front legs her chest.
func leg_frame(i: int) -> Transform3D:
	return body.transform * waist.transform * chest.transform if chest and i < 2 else body.transform


## Turn paw i at the wrist: `flat` 1 keeps its sole level however the leg stands, 0 leaves it in line with the leg; `droop` lets the toes hang.
func set_paw(i: int, flat: float, droop: float) -> void:
	var b := leg_frame(i).basis
	var pitch: float = atan2(b.x.y, b.y.y) + legs[i].rotation.z + lows[i].rotation.z   # lying down, the shin folds right back: up to half a turn
	paws[i].rotation.z = clampf(-pitch * flat, -PI, PI) - droop


## A 1.0 pose height (for a body at .27) on this model's legs.
func pose_y(y: float) -> float:
	return body_h - (.27 - y) * leg_k


static func lerpf_(a: float, b: float, k: float) -> float:
	return a + (b - a) * k


## Gait by speed (model metres a second): a lateral walk (back paw, then the front paw on that side), a trot, then a
## bounding gallop for the zoomies, blended so nothing pops. [phase offset per leg FL, FR, BL, BR (in strides),
## duty (the share of a stride a paw is down), gallop blend]
static func gait(sp: float) -> Array:
	var tr := clampf((sp - .8) / .35, 0.0, 1.0)
	var ga := clampf((sp - 1.4) / .3, 0.0, 1.0)
	var off := [lerpf_(lerpf_(.25, .5, tr), .5, ga), lerpf_(lerpf_(.75, 1.0, tr), .6, ga), 0.0, lerpf_(.5, .12, ga)]
	return [off, lerpf_(lerpf_(.62, .5, tr), .38, ga), ga]


## Strides a second: quicker little steps as she speeds up, then fewer, longer bounds in a gallop.
static func stride_hz(sp: float) -> float:
	return lerpf_(1.35 + sp * 1.0, 2.9, clampf((sp - 1.4) / .3, 0.0, 1.0))


## One leg at stride phase u: down and sweeping back for `duty` of the stride, then lifted and swung forward.
## The swing is a Hermite curve that leaves and lands still moving back (half the planted paw's speed), so the paw
## never stops dead at either end; it lifts quickly and sets down gently. Vector2(swing, lift 0..1).
static func leg_cycle(u: float, amp: float, duty: float) -> Vector2:
	u = fposmod(u, 1.0)
	if u < duty:
		return Vector2(lerpf_(amp, -amp, u / duty), 0.0)
	var s := (u - duty) / (1.0 - duty)
	var m := -amp * (1.0 - duty) / duty
	var s2 := s * s
	var s3 := s2 * s
	var x := (2.0 * s3 - 3.0 * s2 + 1.0) * -amp + (s3 - 2.0 * s2 + s) * m + (3.0 * s2 - 2.0 * s3) * amp + (s3 - s2) * m
	return Vector2(x, sin(PI * pow(s, .75)))


## The swing that moves a planted paw back exactly as fast as the body goes forward (no skating).
func stride_amp(sp: float, duty: float) -> float:
	return minf(.75, atan(sp * duty / stride_hz(sp) * .5 / leg_len[0]))


## Leg length (as scale) that puts leg i's paw on the floor at swing rot, from where the body is now.
func plant(i: int, rot: float) -> float:
	var f := leg_frame(i)
	var hip := f * Vector3(legs[i].position.x, leg_y[i], legs[i].position.z)
	var down: float = -(f.basis * Basis(Vector3.BACK, rot) * Vector3.DOWN).y
	return clampf((hip.y - ankle) / maxf(.2, down) / leg_len[i], .6, 1.15)


## Leg i with its hip-to-paw line at swing `rot` and that line `ls` of the leg's full length: two-bone IK. Elbows and
## hocks both point back (the joint sits behind the line); past full length the leg stretches a little instead.
func set_leg(i: int, rot: float, ls: float) -> void:
	var a: float = seg_a[i]
	var b: float = leg_len[i] - a
	var d: float = clampf(ls, .08, 1.0) * leg_len[i]
	var al := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var gm := acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	legs[i].rotation = Vector3(0, 0, rot - al)
	legs[i].scale = Vector3(1, maxf(1.0, ls), 1)
	lows[i].rotation = Vector3(0, 0, PI - gm)


## Walking legs: swing from the gait, length to keep the standing paws on the floor, a shorter (bent) leg in the air.
func gait_leg(i: int, rot: float, ls: float, lc: Vector2) -> Vector2:
	if gait_w < .01:
		return Vector2(rot, ls)
	rot += lc.x * gait_w
	return Vector2(rot, lerpf_(ls, plant(i, rot) * (1.0 - .35 * lc.y), gait_w))


## Tail bead i towards (yaw, pitch) on a spring, stiffer at the root, and lagging the body's bounce.
func set_tail(i: int, ry: float, rz: float, dt: float) -> void:
	dt = minf(dt, .05)
	var f := float(i) / (tail.size() - 1)
	var k := 260.0 - 170.0 * f
	var tgt := Vector2(ry, rz + clampf(lift_v * .25, -.15, .15) * (.3 + .7 * f))
	tail_v[i] += ((tgt - tail_r[i]) * k - tail_v[i] * sqrt(k)) * dt
	tail_r[i] += tail_v[i] * dt
	tail[i].rotation = Vector3(0, tail_r[i].x, tail_r[i].y)


## Tracks how fast the body rises or falls (for the tail's lag).
func track_lift(dt: float) -> void:
	var wy := body.global_position.y
	if dt > 0.0 and not is_nan(last_wy):
		lift_v = lerpf_(lift_v, clampf((wy - last_wy) / dt, -2.0, 2.0), 1.0 - exp(-dt * 12.0))
	last_wy = wy


func body_of(n: Node3D) -> Transform3D:
	return to_root(body).affine_inverse() * to_root(n)


func to_root(n: Node3D) -> Transform3D:
	var t := Transform3D()
	while n != root:
		t = n.transform * t
		n = n.get_parent()
	return t


## The skin's bones follow the rig: each moves as its node (Head, LegFL...) has from its rest, `torso` breathes (scales about Body).
func sync_skin(breath: float) -> void:
	var inv := skel_t.affine_inverse()
	for sb in skin_bones:
		var d: Transform3D = body_of(sb[1]) * sb[2].affine_inverse() if sb[1] else Transform3D(Basis.from_scale(Vector3(1, breath, breath)))
		if chest and (sb[1] == waist or sb[1] == chest):   # they breathe with her
			d = body_of(sb[1]) * Transform3D(Basis.from_scale(Vector3(1, breath, breath))) * sb[2].affine_inverse()
		skel.set_bone_pose(sb[0], inv * d * skel_t * sb[3])
	coat.set_shader_parameter("head_turn", (inv * body_of(head) * (skin_bones[1][2] as Transform3D).affine_inverse() * skel_t).basis.orthonormalized())


static func xyz(x: float, y: float, z: float) -> Basis:
	return Basis(Vector3.RIGHT, x) * Basis(Vector3.UP, y) * Basis(Vector3.BACK, z)


## Ease her lids to `close` (slowly when `gentle`), blinking at her own pace: now and then twice in a row, long and heavy when `drowsy`.
func eyes(dt: float, close: float, gentle: bool, drowsy := false) -> void:
	blink_t -= dt
	if blink_t <= 0.0:
		blink_t = .3 if _rng.randf() < .2 else 2.2 + _rng.randf() * 4.5
		blink_d = .7 if drowsy else .11
	blink_d -= dt
	if blink_d > 0.0:
		close = 1.0
	pose_lids(move_toward(lid, close, dt * (3.2 if gentle else (15.0 if close > lid else 8.0))))


func twitch(ear: int, twice := false) -> void:
	ear_fl[ear] = 0.0
	ear_two[ear] = twice


## An ear flick `t` seconds in: snaps out in three frames, falls back slower and settles past rest once. `twice` adds a lighter one.
static func flick(t: float, twice: bool) -> float:
	var k := 0.0
	if t > 0.0:
		k = smoothstep(0.0, .05, t) if t < .05 else exp((.05 - t) / .075) * cos((t - .05) * 17.0)
	return k + .65 * flick(t - .17, false) if twice else k


## Close her lids by `k`: 0 wide open, 1 shut.
func pose_lids(k: float) -> void:
	lid = k
	coat.set_shader_parameter("lid", smoothstep(0.0, 1.0, k))


## Swing her jaw `open` (0 shut, 1 a full yawn) with her tongue `out` over the lower lip. Shut, nothing of it shows.
func pose_mouth(open: float, out: float) -> void:
	if jaw == null:
		return
	var shows := open > .02
	pocket.visible = shows
	tongue.visible = open > .12
	for m in teeth:
		m.visible = open > .12
	jaw.rotation.z = -.42 * open if shows else 0.0
	for m in [torso, pocket]:   # the lower lip levels out as it leaves the notch under her nose
		m.set_blend_shape_value(0, smoothstep(.02, .3, open))
	tongue.set_blend_shape_value(0, clampf(out, 0.0, 1.0) * smoothstep(.12, .3, open))


## One frame of Biscuit. c: the Cat (reads its pose, act, mood, speed...). walking, hop_k (-1 off the ground path), land_k.
func animate(c: Cat, dt: float, t: float, walking: bool, hop_k: float, land_k: float, sleeping_ok: bool) -> void:
	var act: String = c.act
	var a_t: float = c.act_t
	var a_k: float = a_t / c.act_d if act != "" else 0.0
	var pose_name: String = c.pose
	if act == "wake":
		pose_name = "stretch" if a_t < 1.7 else "sit"
	if act == "stalk":
		pose_name = "crouch"
	if act == "knead":
		pose_name = "knead" if a_t < 2.3 else "stand"
	# Blend into, between and out of gestures instead of switching in a single frame.
	var gesture := smoothstep(0.0, .22, a_t) * smoothstep(0.0, .22, c.act_d - a_t)
	var wash := smoothstep(.49, .61, a_k)
	var knead := smoothstep(0.0, .2, a_t) * (1.0 - smoothstep(2.05, 2.3, a_t))
	var target: Dictionary = POSES[pose_name]
	var k := 1.0 - exp(-dt * (3.0 if act == "wake" else 6.0))
	for key in target:
		p[key] = lerpf_(p[key], target[key], k)
	var sleeping: bool = p.eyes > .5 and c.pose == "sleep"
	# gait: a lateral walk, a trot, and a bounding gallop for the zoomies; paws stay planted while they are down
	var sp: float = c.speed
	var gallop := sp > 1.5
	var g := gait(sp)
	walk_ph += dt * stride_hz(sp) if walking else 0.0
	gait_w = lerpf_(gait_w, 1.0 if walking else 0.0, 1.0 - exp(-dt * 8.0))
	var u := walk_ph
	var ga: float = g[2]
	var amp := stride_amp(sp, g[1])
	# a soft dip at each footfall when walking, one big bound a stride when galloping
	land_k *= 1.0 - smoothstep(.68, 1.0, land_k)
	var by: float = pose_y(p.y) + lerpf_(-.005 * cos(TAU * 2.0 * u), .024 * maxf(0.0, sin(TAU * (u - .3))), ga) * gait_w - land_k * .045
	if act == "stalk":
		by += sin(t * 15.0) * .006
	body.position.y = by
	body.position.z = sin(TAU * u) * .005 * (1.0 - ga) * gait_w   # the body sways over each planted side in turn
	var gait_rz := lerpf_(.012 * sin(TAU * 2.0 * u), .11 * sin(TAU * (u - .15)), ga) * gait_w
	# Keep the takeoff and landing frames continuous with the grounded poses.
	var airborne := smoothstep(0.0, .24, hop_k) * (1.0 - smoothstep(.75, 1.0, hop_k))
	var hop_rz := airborne * lerpf_(.3, -.2, smoothstep(.05, .9, hop_k))
	var rz: float = p.rz + gait_rz + hop_rz
	var rx := sin(TAU * u) * .03 * (1.0 - ga) * gait_w   # weight rolls onto each side in turn
	if act == "stalk":
		rx = sin(t * 15.0) * .07
	elif act == "rub":
		rx = -.12 * c.rub_dir
	# Her spine: it sways with each step, gathers and opens in a gallop, reaches and tucks over a hop, arches at a fright.
	var ry := 0.0
	var sway: float = p.sy + sin(TAU * u + .6) * .055 * (1.0 - ga) * gait_w
	var arch := -.17 * cos(TAU * (u - .2)) * ga * gait_w + airborne * lerpf_(.13, -.17, smoothstep(.1, .9, hop_k))
	if act == "startle":
		arch -= .15 * gesture
	var roll := 0.0
	if act == "stalk":   # the wiggle is all hips
		ry = sin(t * 15.0) * .09 * gesture
		sway -= ry * .5
	elif act == "knead":
		roll = sin(t * 7.0) * .05 * knead
	elif act == "yawn":
		arch += sin(a_k * PI) * .05
	elif act == "rub":
		sway -= .16 * c.rub_dir
	rz -= arch   # half the bend goes to the hips, so the whole of her stays level
	body.basis = xyz(rx, ry, rz)
	var bend: float = p.sz + arch
	if chest:
		waist.basis = xyz(roll, sway, bend)
		chest.basis = xyz(roll, sway, bend)
	for i in 4:
		var front := i < 2
		var lc := leg_cycle(u + g[0][i], amp, g[1])
		var ly: float = leg_y[i] + .015 * lc.y * gait_w
		var lz := 0.0
		var gl := gait_leg(i, p.fl if front else p.bl, p.legS * (1.0 - land_k * .045 / leg_len[i]), lc)
		var rot: float = gl.x - (2.0 * bend - arch if front else -arch) * (1.0 - gait_w)   # a planted walking leg already allows for the spine
		var ls: float = gl.y
		# Fold the hind paws forward alongside the belly instead of doubling
		# the hocks back on themselves when she settles into a loaf.
		if not front:
			ls = lerpf(ls, .75, 1.0 - smoothstep(.4, .62, float(p.legS)))
		if hop_k >= 0.0:   # push off with the back legs, front paws tucked; then reach forward to land, back legs tucked
			var hk := smoothstep(.1, .85, hop_k)
			rot += airborne * (lerpf_(-.7, .55, hk) if front else lerpf_(-.95, .45, hk))
			ls *= lerpf(1.0, lerpf_(.72, 1.0, hk) if front else lerpf_(1.05, .78, hk), airborne)
		if act == "knead" and front and a_t < 2.3:
			var kk := knead * maxf(0.0, sin(t * 7.0 + i * PI))
			rot += kk * .35
			ls *= 1.0 - .22 * kk
			ly += kk * .012
		if act == "bat" and i == 0:   # a paw at the mouse, or at the snow
			rot += gesture * (1.0 + sin(t * 11.0) * .5)
			ls = lerpf(ls, .9, gesture)
		if act == "groom" and i == 0:
			# licking, the paw is held up to her mouth; then it rubs her cheek
			rot += gesture * lerpf(2.3, 2.2 + sin(t * 9.0) * .22, wash)
			ls = lerpf(ls, lerpf(.88, .84, wash), gesture)
			ly += lerpf(-.016, .03, wash) * gesture
			lz = -signf(leg_z[0]) * .024 * gesture * (1.0 - wash)
		if sleeping and front and dream > 0.0:
			rot += sin(t * 22.0 + i) * .12 * dream
		set_leg(i, rot, ls)
		legs[i].position.y = ly
		legs[i].position.z = leg_z[i] + lz
		if chest:
			var up := 1.0 if c.carried or c.aloft else maxf(airborne, gesture if i == 0 and act in ["groom", "bat"] else 0.0)   # off the floor: the paw follows its leg
			set_paw(i, 1.0 - up, .8 * lc.y * gait_w + .45 * airborne + (gesture * lerpf(.5, .9, wash) if i == 0 and act == "groom" else 0.0) + (.5 * knead * maxf(0.0, sin(t * 7.0 + i * PI)) if act == "knead" and front else 0.0))
		if not paw_points.is_empty() and airborne < 1.0 and not c.carried and not c.aloft:
			var clearance := paw_height(i)
			var adjust := clampf(-clearance, -.05, .08)
			if adjust < 0.0:
				adjust *= 1.0 - gait_w
				if i == 0 and act in ["groom", "bat"]:
					adjust *= 1.0 - gesture
				elif front and act == "knead":
					adjust *= 1.0 - knead
			legs[i].position.y += adjust * (1.0 - airborne) / leg_frame(i).basis.y.y
	# where she looks
	var lyaw := 0.0
	var lpit := 0.0
	var look_pt = c.look_point()
	if look_pt != null and not sleeping and not walking and act not in ["groom", "knead", "wake"]:
		var hp: Vector3 = head.global_position
		var d: Vector3 = look_pt - hp
		var yaw_to := atan2(-d.z, d.x)
		lyaw = clampf(angle_difference(c.rotation.y, yaw_to), -1.15, 1.15)
		lpit = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -.45, .75)
		if absf(angle_difference(c.rotation.y, yaw_to)) > 1.6 and not c.busy() and c.pose not in ["loaf", "held", "perch"]:
			c.face = yaw_to   # turn the body round to see
	var lk := 1.0 - exp(-dt * 5.0)
	look.x = lerpf_(look.x, lyaw, lk)
	look.y = lerpf_(look.y, lpit, lk)
	# head
	var hz: float = p.hz + look.y * .8
	var hy: float = p.hy + look.x
	var hx := 0.0
	hz -= 2.0 * bend - arch
	hy -= 2.0 * (sway - p.sy) + ry
	hz += -(gait_rz + hop_rz) * .7 + .02 * sin(TAU * 2.0 * u - .8) * gait_w   # the head stays steady while the body rocks
	if c.pet_t > 0.0:
		hz += .18 + sin(t * 5.0) * .06
		hx = sin(t * 2.5) * .18
	if act == "groom":
		var side := signf(legs[0].position.z)
		hz += gesture * lerpf(-.14 + sin(t * 9.0) * .05, -.15, wash)
		hy -= gesture * .42 * side * (1.0 - wash)   # towards the paw
		hx = gesture * wash * (.35 * side + sin(t * 9.0) * .1)
	if act == "yawn" or (act == "wake" and a_t > 1.6):
		hz += sin(minf(1.0, a_k if act == "yawn" else (a_t - 1.6) / 1.4) * PI) * .45
	if act == "sniff" or (act == "knead" and a_t < 2.3):
		hz += (-.35 + sin(t * 13.0) * .03) * (knead if act == "knead" else gesture)
	if act == "stalk":
		hz += -.08
	if act == "lick":   # washing a kitten
		hz += gesture * (-.3 + sin(t * 9.0) * .09)
	if act == "huff":
		hy += sin(t * 6.0) * .1
	head.basis = xyz(hx - rx * .8, hy, hz)
	head.position = head_base + Vector3(p.hdx, p.hdy, p.hdz)
	# eyes: blinks at their own pace (now and then two in a row, long heavy ones when she loafs), closed when content
	var drowsy: bool = c.pose in ["loaf", "held"] and act == ""
	var slow := act == "slowblink" and a_k > .15 and a_k < .65
	var content: bool = sleeping or c.pet_t > 0.0 or slow or (act == "groom" and a_k < .55) or act == "yawn" \
		or (act == "wake" and a_t > 1.6) or act == "knead"
	var rest := 0.0
	if drowsy:   # nodding off: the lids sink, then she catches herself
		rest = .3 + .25 * smoothstep(.2, 1.0, sin(t * .5))
	elif act == "slowblink" or c.mood == "happy":   # a contented squint
		rest = .26
	elif c.mood == "annoyed":
		rest = .34
	eyes(dt, 1.0 if content else rest, content or drowsy or act in ["slowblink", "wake", "yawn"], drowsy)
	# mouth: meows, yawns, and licking her paw
	var mt := .9 if c.mouth_t > 0.0 else (sin(a_k * PI) if act == "yawn" else (sin(minf(1.0, (a_t - 1.6) / 1.4) * PI) if act == "wake" and a_t > 1.6 else 0.0))
	mouth = lerpf_(mouth, mt, 1.0 - exp(-dt * 14.0))
	var licking := gesture * (1.0 - wash) if act == "groom" else (gesture if act == "lick" else 0.0)   # her paw, or a kitten
	var stroke := .5 - .5 * sin(t * 9.0)   # out as her head dips, in as it lifts
	lick = maxf(licking * lerpf(.25, 1.0, stroke), .3 * mouth if act == "yawn" else 0.0)
	pose_mouth(maxf(mouth, .42 * licking), lick)
	# ears: perked, relaxed, flattened, flicking
	ear_t -= dt
	if ear_t <= 0.0:
		ear_t = (4.0 if sleeping else 2.5) + _rng.randf() * 6.0
		twitch(_rng.randi() % 2, _rng.randf() < .4)
	var ear_out := .45 if c.mood in ["annoyed", "scared"] else (.08 if sleeping else (.2 if act == "yawn" else (.14 if (c.mood == "happy" or c.pet_t > 0.0) else (-.05 if (act == "stalk" or c.mood == "play") else .06))))
	var ear_back := .3 if c.mood in ["annoyed", "scared"] else (.15 if act == "yawn" else 0.0)
	for i in 2:
		ear_s[i].x = lerpf_(ear_s[i].x, ear_out, 1.0 - exp(-dt * 12.0))
		ear_s[i].y = lerpf_(ear_s[i].y, ear_back, 1.0 - exp(-dt * 8.0))
		ear_fl[i] += dt
		var fl := flick(ear_fl[i], ear_two[i])
		var sg: float = signf(ears[i].position.z) if ears[i].position.z != 0.0 else (-1.0 if i else 1.0)
		var b: Vector3 = ear_base[i]
		# a flick turns the ear out and back round its own height more than it tips it over
		ears[i].rotation = Vector3(b.x + sg * (ear_s[i].x + .16 * fl), b.y + look.x * .25 - sg * .24 * fl, b.z + ear_s[i].y + .1 * fl)
		if chest:   # the thin tip stays behind at the snap, then whips past
			var whip := .6 * flick(ear_fl[i] - .03, ear_two[i]) - .15 * fl
			ear_tips[i].rotation = Vector3(sg * whip, -sg * .5 * whip, .5 * whip + .3 * ear_s[i].y)
	# sleep: breathing, the odd dream
	if sleeping and sleeping_ok:
		dream_t -= dt
		if dream_t <= 0.0:
			dream_t = 8.0 + _rng.randf() * 14.0
			dream = 1.0
	dream = maxf(0.0, dream - dt * .7)
	var breath := 1.0 + sin(t * (1.6 if sleeping else (4.0 if act == "stalk" else 2.6))) * (.035 if sleeping else .02)
	# tail: carried high when she walks, wrapped round her paws when she sits, and it wags with her mood
	var wa: float
	var wf: float
	if sleeping:
		wa = .04 + dream * .15
		wf = 1.2
	elif c.mood == "annoyed" or act == "huff":
		wa = .6
		wf = 4.2
	elif act == "stalk":
		wa = .45
		wf = 7.0
	elif sp > 1.5:
		wa = .22
		wf = 4.5
	elif c.pet_t > 0.0 or act == "rub" or (c.mood == "happy" and walking):
		wa = .2
		wf = 7.5
	elif walking:
		wa = .14
		wf = 2.4
	elif c.carried:   # at ease in your arms: only the tip stirs
		wa = .08
		wf = 1.2
	elif c.inside() and c.dist_player() < 1.8:
		wa = .4
		wf = 2.3
	else:
		wa = .28
		wf = 1.3
	if c.wag_boost > 0.0:
		c.wag_boost -= dt
		wa = maxf(wa, .55)
		wf = maxf(wf, 2.6)
	wag_a = lerpf_(wag_a, wa, 1.0 - exp(-dt * 3.0))
	wag_f = lerpf_(wag_f, wf, 1.0 - exp(-dt * 3.0))
	wag_ph += dt * wag_f
	var tip_only := act == "stalk"
	var nest: bool = c.spot == "catbed" and not walking and hop_k < 0.0 and p.y < .17 and p.sy < .3   # lying in her basket: the tail wraps round inside the wicker
	track_lift(dt)
	for i in tail.size():
		var f := float(i) / (tail.size() - 1)
		var a: float = wag_a * ((f * f * 1.6) if tip_only else (.25 + .75 * f))
		ry = (p.ty if i else p.ta) + sin(wag_ph - i * .6) * a
		# one smooth curve from the middle's bend to the tip's curl, and a lazy ripple down it as she walks
		var rzt: float = (p.tb + (.25 * airborne)) if i == 0 else lerpf_(p.tz, p.tc, pow((i - 1) / 5.0, 1.5))
		rzt += sin(TAU * 2.0 * u - i * .7) * .04 * f * gait_w
		if i == 0:
			rzt += .55 * ga * gait_w   # streams out behind her in a gallop
		if nest:
			ry = (-.25 if i else -1.05) + sin(wag_ph - i * .6) * a * .12
			rzt = lerpf_(-.15, .06, pow((i - 1) / 5.0, 1.5)) if i else .65
		set_tail(i, ry, rzt, dt)
	sync_skin(breath)
	var reach := 0.0
	if c.mood in ["annoyed", "scared"]:
		reach = -.03
	elif act in ["stalk", "bat", "sniff"]:
		reach = .03 + (sin(t * 26.0) * .006 if act == "sniff" else 0.0)
	elif act == "yawn":
		reach = .035 * sin(a_k * PI)
	elif c.pet_t > 0.0 or c.mood == "happy":
		reach = .012
	whisk_step(dt, reach)


## A kitten: the same model at .48 with a short, simple pose (1.0 updateKittens). `walking`, `asleep`, `groom` from its brain;
## phase in strides (from stride_hz), sp its speed in model metres a second.
func animate_kitten(kp: Dictionary, phase: float, t: float, i: int, walking: bool, asleep: bool, groom: bool, side: float, dt: float, sp := .6) -> void:
	var tgt: Dictionary = {"y": .27, "rz": 0.0, "fl": 0.0, "bl": 0.0, "ls": 1.0} if walking else ({"y": .12, "rz": 0.0, "fl": .35, "bl": .26, "ls": .3} if asleep else {"y": .21, "rz": .5, "fl": -.5, "bl": 1.25, "ls": 1.0})
	var kk := 1.0 - exp(-dt * 6.0)
	for key in tgt:
		kp[key] = lerpf_(kp.get(key, tgt[key]), tgt[key], kk)
	gait_w = lerpf_(gait_w, 1.0 if walking else 0.0, 1.0 - exp(-dt * 8.0))
	var g := gait(sp)
	var amp := stride_amp(sp, g[1])
	var rx := sin(TAU * phase) * .03 * gait_w
	body.position.y = pose_y(kp.y) - .004 * cos(TAU * 2.0 * phase) * gait_w
	body.basis = xyz(rx, 0, kp.rz + .015 * sin(TAU * 2.0 * phase) * gait_w)
	for j in 4:
		var front := j < 2
		var lc := leg_cycle(phase + g[0][j], amp, g[1])
		var gl := gait_leg(j, kp.fl if front else kp.bl, kp.ls, lc)
		set_leg(j, gl.x + (1.7 if (groom and j == 0) else 0.0), gl.y * (.75 if (groom and j == 0) else 1.0))
		legs[j].position.y = leg_y[j] + .015 * lc.y * gait_w
	track_lift(dt)
	for j in tail.size():
		var rzt: float = (-1.0 if walking else (.1 if asleep else .5)) if j == 0 else (.1 if walking else -.08)
		var ry: float = (.4 if asleep else (.35 if not walking else 0.0)) + sin(t * (7.0 if walking else 2.5) + i + j * .6) * (.03 if asleep else .22) * (j / 6.0)
		set_tail(j, ry, rzt, dt)
	var hy: float = .35 if asleep else (.3 * side if groom else sin(t * .6 + i * 2.0) * .35)
	var hz: float = -.3 if asleep else (-.3 + sin(t * 10.0) * .06 if groom else .08)
	head.basis = xyz(.3 * side if groom else 0.0, hy, hz)
	eyes(dt, 1.0 if asleep or groom else 0.0, asleep or groom)
	sync_skin(1.0)
