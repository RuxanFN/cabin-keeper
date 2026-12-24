extends Node
## Biscuit's splash performance, keyed by hand: every channel is a curve chased by a spring, so parts overlap and settle.
var OUT := ProjectSettings.globalize_path("res://").path_join("../cabin-keeper/blender/splash/cat_loops")
const N := 180
const W := TAU / 3.0
var base := 0.0
var s := 0.0
var dir := ""
var cat: Cat
var r: CatRig
var st := {}
var hips := []
var paws := []
# time, value pairs; eased between
var K := {
	"lean": [0, .0, .15, -.010, .72, -.022, .92, -.030, 1.13, .050, 1.24, .040, 1.42, -.026, 1.9, -.012, 2.6, .0, 4.2, .0, 4.6, -.010],
	"drop": [0, .0, .15, -.002, .70, -.002, .95, .004, 1.13, .010, 1.42, .022, 2.0, .004, 3.2, -.005, 4.1, .0],
	"pitch": [0, .0, .15, -.05, .72, -.06, .95, .05, 1.13, -.07, 1.42, .055, 2.0, .01, 3.2, -.02, 4.1, .0, 4.6, .05],
	"yaw": [0, .0, 2.2, .0, 2.65, .10, 4.1, .10, 4.6, .02],
	"roll": [0, .0, .8, .0, .95, -.05, 1.3, -.05, 1.8, .0, 2.6, .03, 4.2, .0],
	"hy": [0, .0, .5, .05, 1.1, .0, 1.45, .10, 1.72, -.16, 2.0, .06, 2.2, .06, 2.55, .78, 4.12, .78, 4.55, .05, 6.6, .0],
	"hz": [0, -.10, .15, -.16, .8, -.20, 1.13, -.10, 1.4, .10, 1.72, .26, 2.05, .16, 2.35, .02, 2.65, .05, 3.0, .04, 3.3, -.07, 3.7, -.07, 4.05, .04, 4.6, .24, 5.4, .30],
	"hx": [0, .0, .1, .0, .45, .16, .9, .05, 1.4, .0, 1.75, -.10, 2.2, .0, 2.7, .20, 3.7, .24, 4.15, .10, 4.6, -.06],
	"hfwd": [0, .0, .15, .012, .8, .016, 1.13, .020, 1.4, -.022, 1.9, .0, 3.3, -.004, 4.2, .0],
	"eo": [0, -.04, 1.15, -.04, 1.27, .34, 1.6, .10, 1.95, -.05, 2.6, .02, 3.2, .16, 3.8, .14, 4.2, -.04],
	"eb": [0, .0, 1.15, .0, 1.27, .26, 1.6, .06, 1.95, .0, 3.2, .05, 4.2, .0],
	"wag": [0, .20, .7, .34, 1.15, .10, 1.3, .55, 1.9, .24, 2.6, .30, 4.0, .34],
	"tup": [0, .0, 1.15, .0, 1.3, -.22, 1.8, .0],
	"lid": [0, 0, .28, 0, .34, 1, .40, 1, .50, 0, 2.28, 0, 2.36, 1, 2.44, 1, 2.58, 0, 2.95, .0, 3.12, .30, 3.36, 1, 3.72, 1, 4.02, .16, 4.18, 0, 5.0, 0, 5.06, 1, 5.12, 1, 5.22, 0],
	# her right front paw, from where it rests: forward, up
	"px": [0, .0, .74, .0, .90, .012, 1.02, .004, 1.13, .094, 1.20, .094, 1.36, .035, 1.62, .030, 1.95, .0],
	"py": [0, .0, .72, .0, .86, .080, 1.02, .118, 1.13, .215, 1.20, .215, 1.38, .115, 1.62, .085, 1.80, .035, 1.95, .0],
}
var STIFF := {"lean": 190.0, "drop": 190.0, "pitch": 150.0, "yaw": 60.0, "roll": 110.0, "hy": 150.0, "hz": 130.0, "hx": 85.0, "hfwd": 160.0, "eo": 420.0, "eb": 420.0, "wag": 40.0, "tup": 120.0}


func o(f: float, ph: float) -> float:
	return sin(f * base + ph + W * maxf(1.0, roundf(f / W)) * s)


func key(nm: String, t: float) -> float:
	var a: Array = K[nm]
	if t <= a[0]:
		return a[1]
	for i in range(2, a.size(), 2):
		if t <= a[i]:
			return lerpf(a[i - 1], a[i + 1], smoothstep(0.0, 1.0, (t - a[i - 2]) / (a[i] - a[i - 2])))
	return a[-1]


func val(nm: String, t: float) -> float:
	if not STIFF.has(nm):
		return key(nm, t)
	if not st.has(nm):
		st[nm] = [key(nm, t), 0.0]
	var s: Array = st[nm]
	var k: float = STIFF[nm]
	for j in 6:
		var h := 1.0 / 180.0
		s[1] += ((key(nm, t + .05) - s[0]) * k - s[1] * 2.0 * .62 * sqrt(k)) * h
		s[0] += s[1] * h
	return s[0]


func place(t: float) -> void:
	# haunches wiggle before she commits
	var wig := smoothstep(.12, .3, t) * (1.0 - smoothstep(.62, .78, t))
	var w := sin(t * TAU * 4.2) * wig
	var b0 := CatRig.xyz(0, 0, .5)
	var br := o(2.1, 0.0)
	r.body.basis = CatRig.xyz(val("roll", t) + w * .055, val("yaw", t) + w * .045, 0) * Basis(Vector3.BACK, val("pitch", t)) * b0
	r.body.position = Vector3(val("lean", t), r.pose_y(.21) + val("drop", t) + br * .0016, w * .006)


func _ready() -> void:
	cat = get_parent()
	await get_tree().create_timer(3.0).timeout
	r = cat.rig
	cat.set_process(false)
	cat.set_physics_process(false)
	cat.position = Vector3(.6, 0, .5)
	cat.rotation = Vector3.ZERO
	# where the paws rest
	r.body.position = Vector3(0, r.pose_y(.21), 0)
	r.body.basis = CatRig.xyz(0, 0, .5)
	for i in 4:
		var front := i < 2
		r.legs[i].position.y = r.leg_y[i]
		r.legs[i].position.z = r.leg_z[i]
		var rot := -.5 if front else .80
		r.set_leg(i, rot, 1.0)
		r.legs[i].position.y += clampf(-r.paw_height(i), -.05, .08) / r.body.basis.y.y
		hips.append(r.legs[i].position)
		paws.append(r.body.transform * (r.legs[i].position + Basis(Vector3.BACK, rot) * Vector3.DOWN * r.leg_len[i]))
	print("PAWS ", paws, " LEN ", r.leg_len)
	var f := FileAccess.open(OUT + ".bin", FileAccess.WRITE)
	var ex := {"lid": [], "body": [], "head": []}
	var meta := []
	var meshes: Array = []
	for m: MeshInstance3D in cat.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) in ["CatTorso", "Whiskers"]:
			meshes.append(m)
	# loop 1: at rest before the story (0..89); loop 2: as she is at frame 122, looking at you (90..179)
	var plan := []
	for q in 180:
		plan.append([0.0, (q - 90) / 30.0, q - 90 if q >= 90 else -1])
	for q in 122:
		plan.append([q / 30.0, 0.0, -1])
	for q in 180:
		plan.append([122 / 30.0, (q - 90) / 30.0, q if q >= 90 else -1])
	for pl in plan:
		var fr: int = pl[2]
		var t: float = pl[0]
		var ti := t
		base = t
		s = pl[1]
		place(t)
		for i in 4:
			var pt: Vector3 = paws[i]
			if i == 0:
				pt += Vector3(key("px", t), key("py", t), 0)
			var v: Vector3 = r.body.basis.transposed() * (pt - r.body.transform * (hips[i] as Vector3))
			r.legs[i].position = hips[i]
			r.set_leg(i, atan2(v.x, -v.y), minf(1.12, Vector2(v.x, v.y).length() / r.leg_len[i]))
		var n := .010 * o(1.9, 1.0) + .006 * o(4.3, 0.0)
		var pit := val("pitch", t)
		r.head.basis = CatRig.xyz(val("hx", t) + n * .6, val("hy", t) + n, -.4 + val("hz", t) - pit * .75 + n * .8)
		r.head.position = r.head_base + Vector3(val("hfwd", t), 0, 0)
		for i in 2:
			var sg: float = signf(r.ears[i].position.z)
			var bs: Vector3 = r.ear_base[i]
			var fl := .30 * maxf(0.0, sin((ti - 2.86) * PI / .16)) if (i == 1 and ti > 2.86 and ti < 3.02) else 0.0
			r.ears[i].rotation = Vector3(bs.x + sg * (val("eo", t) + fl), bs.y, bs.z + val("eb", t))
		var wa := val("wag", t)
		var up := val("tup", t)
		for i in 7:
			var q := i / 6.0
			var ry := .42 * (1.0 if i else .6) + o(2.6, -i * .62) * wa * (.2 + .8 * q) + o(6.4, -i * .8) * wa * .35 * q * q
			var rz := (.62 + up) if i == 0 else lerpf(-.21, -.16, pow((i - 1) / 5.0, 1.5)) + up * .4
			r.set_tail(i, ry, rz, 1.0 / 30.0)
		r.sync_skin(1.0 + o(2.4, 0.0) * .018)
		await get_tree().process_frame
		if fr < 0:
			continue
		var lk := key("lid", t)
		if fr >= 90:
			var bl := absf(s - 1.5)
			lk = maxf(lk, 1.0 - smoothstep(.05, .15, bl))
		ex.lid.append(smoothstep(0.0, 1.0, lk))
		var inv := cat.global_transform.affine_inverse()
		for nm in ["body", "head"]:
			var x: Transform3D = inv * (r.body if nm == "body" else r.head).global_transform
			ex[nm].append([x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z])
		for m: MeshInstance3D in meshes:
			var am: ArrayMesh = m.bake_mesh_from_current_skeleton_pose() if m.skin else m.mesh
			var a := am.surface_get_arrays(0)
			var v: PackedVector3Array = inv * m.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			f.store_buffer(v.to_byte_array())
			if fr == 0:
				var o: Array = m.mesh.surface_get_arrays(0)
				meta.append({"name": String(m.name), "n": v.size(), "idx": Array(o[Mesh.ARRAY_INDEX]), "uv": Array((o[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array().to_float32_array()) if o[Mesh.ARRAY_TEX_UV] else []})
	f.close()
	var j := FileAccess.open(OUT + ".json", FileAccess.WRITE)
	j.store_string(JSON.stringify(meta))
	j.close()
	j = FileAccess.open(OUT + "_x.json", FileAccess.WRITE)
	j.store_string(JSON.stringify(ex))
	j.close()
	print("CATBAKED")
	get_tree().quit()
