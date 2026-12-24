extends Node
## Biscuit's splash performance, keyed by hand: every channel is a curve chased by a spring, so parts overlap and settle.
## To run it: put it in place of godot/tools/cat_shots.gd for one `-- --inn --cat-shots x`, then put that back.
const OUT := "res://../cabin-keeper/blender/splash2/biscuit_pose"
const N := 135
var dir := ""
var cat: Cat
var r: CatRig
var st := {}
var hips := []
var paws := []
# time, value pairs; eased between
var K := {
	"lean": [0, .0, .42, .0, .62, -.020, .86, -.018, 1.07, .040, 1.17, .036, 1.45, -.010, 1.95, .0],
	"drop": [0, .0, .42, .0, .62, .004, 1.07, .006, 1.4, .004, 1.9, .0],
	"pitch": [0, .0, .42, .0, .62, .035, .86, .03, 1.07, -.05, 1.17, -.045, 1.45, .03, 1.95, .0],
	"yaw": [0, .0, 3.5, .0],
	"roll": [0, .0, .50, .0, .72, .035, 1.17, .035, 1.55, .0],
	"hy": [0, .0, 1.2, .0, 1.5, .05, 1.8, -.10, 2.15, .02, 2.6, .0, 3.1, .07, 3.7, -.02],
	"hz": [0, -.08, .40, -.10, .62, -.16, 1.07, -.10, 1.24, .02, 1.60, .15, 1.95, .05, 2.4, -.05, 3.0, .07, 3.7, -.04],
	"hx": [0, .0, .5, -.03, .8, -.08, 1.07, -.03, 1.5, .05, 2.0, -.06, 2.5, -.03, 3.1, .04, 3.7, -.02],
	"hfwd": [0, .0, .5, .0, .8, .008, 1.07, .004, 1.35, -.006, 1.9, .0],
	"eo": [0, -.03, 1.08, -.03, 1.20, .16, 1.45, .02, 2.6, .0, 3.0, .05, 3.6, -.02],
	"eb": [0, .0, 1.08, .0, 1.20, .10, 1.45, .0],
	"wag": [0, .16, .6, .22, 1.07, .10, 1.4, .26, 2.2, .18],
	"tup": [0, .0, 1.1, .0, 1.3, -.08, 1.8, .0],
	"lid": [0, 0, 2.20, 0, 2.27, 1, 2.31, 1, 2.42, 0],
	"px": [0, .0, .50, .0, .70, .010, .88, .004, 1.07, .122, 1.15, .122, 1.32, .045, 1.55, .014, 1.68, .0],
	"py": [0, .0, .48, .0, .66, .070, .88, .140, 1.07, .205, 1.15, .205, 1.32, .125, 1.55, .040, 1.68, .0],
}
var STIFF := {"lean": 190.0, "drop": 190.0, "pitch": 150.0, "yaw": 60.0, "roll": 110.0, "hy": 150.0, "hz": 130.0, "hx": 85.0, "hfwd": 160.0, "eo": 420.0, "eb": 420.0, "wag": 40.0, "tup": 120.0}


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
	var wig := 0.0
	var w := sin(t * TAU * 4.2) * wig
	var b0 := CatRig.xyz(0, 0, .5)
	var br := sin(t * 2.1)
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
	var bones := []
	var ex := {"lid": [], "body": [], "head": []}
	var meshes: Array = []
	for m: MeshInstance3D in cat.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) in ["CatTorso", "Whiskers"]:
			meshes.append(m)
	for fr in range(-40, N):
		var t := maxf(0.0, fr / 30.0)
		var ti := fr / 30.0
		place(t)
		for i in 4:
			var pt: Vector3 = paws[i]
			if i == 1:
				pt += Vector3(key("px", t), key("py", t), 0)
			var v: Vector3 = r.body.basis.transposed() * (pt - r.body.transform * (hips[i] as Vector3))
			r.legs[i].position = hips[i]
			r.set_leg(i, atan2(v.x, -v.y), minf(1.12, Vector2(v.x, v.y).length() / r.leg_len[i]))
		var n := .010 * sin(ti * 1.9 + 1.0) + .006 * sin(ti * 4.3)
		var pit := val("pitch", t)
		r.head.basis = CatRig.xyz(val("hx", t) + n * .6, val("hy", t) + n, -.4 + val("hz", t) - pit * .75 + n * .8)
		r.head.position = r.head_base + Vector3(val("hfwd", t), 0, 0)
		for i in 2:
			var sg: float = signf(r.ears[i].position.z)
			var bs: Vector3 = r.ear_base[i]
			var fl := .30 * maxf(0.0, sin((ti - 1.72) * PI / .16)) if (i == 1 and ti > 1.72 and ti < 1.88) else 0.0
			r.ears[i].rotation = Vector3(bs.x + sg * (val("eo", t) + fl), bs.y, bs.z + val("eb", t))
		var wa := val("wag", t)
		var up := val("tup", t)
		for i in 7:
			var q := i / 6.0
			var ry := .42 * (1.0 if i else .6) + sin(ti * 2.6 - i * .62) * wa * (.2 + .8 * q) + sin(ti * 6.4 - i * .8) * wa * .35 * q * q
			var rz := (.62 + up) if i == 0 else lerpf(-.21, -.16, pow((i - 1) / 5.0, 1.5)) + up * .4
			r.set_tail(i, ry, rz, 1.0 / 30.0)
		r.sync_skin(1.0 + sin(ti * 2.4) * .018)
		await get_tree().process_frame
		if fr < 0:
			continue
		ex.lid.append(smoothstep(0.0, 1.0, key("lid", t)))
		var sk: Skeleton3D = cat.find_children("*", "Skeleton3D", true, false)[0]
		var inv := cat.global_transform.affine_inverse()
		var fb := {}
		for b in sk.get_bone_count():
			var x: Transform3D = inv * sk.global_transform * sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse() 
			fb[sk.get_bone_name(b)] = _flat(x)
		bones.append(fb)
		if fr == 0:
			ex["skel"] = _flat(inv * sk.global_transform)
			for m: MeshInstance3D in cat.find_children("*", "MeshInstance3D", true, false):
				ex["m_" + m.name] = [_flat(inv * m.global_transform), m.visible, m.is_visible_in_tree(), m.skin != null, String(m.get_parent().name)]
	ex["bones"] = bones
	var j := FileAccess.open(OUT + ".json", FileAccess.WRITE)
	j.store_string(JSON.stringify(ex))
	j.close()
	print("CATBAKED")
	get_tree().quit()


func _flat(x: Transform3D) -> Array:
	return [x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z]
