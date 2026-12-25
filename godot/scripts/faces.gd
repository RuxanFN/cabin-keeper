class_name Faces
extends RefCounted
## Faces and body language (1.0 "Faces and body language": EXPR, emote, faceRig, moodOf, liveFace, bodyLanguage).
## One per guest. The face's own parts keep their rest transforms and every expression is an offset from them.

const D := preload("res://data/guests_data.gd")

var g: Guest
var rig = null            ## null when the model has no face to move (a costume with its own)
var blink_t := 1.0
var blink := 0.0
var cur := {}
var emote_kind := ""
var emote_until := -1.0
var hands = null          ## {L: Vector3, R: Vector3, ty0: float} while seated, in torso space (1.0 g.hands)


func _init(guest: Guest) -> void:
	g = guest
	blink_t = 1.0 + randf() * 3.0
	cur = D.EXPR.neutral.duplicate()
	cur.asym = 0.0
	cur.round = 0.0
	rig = _find_rig()


func _part(n: String):
	var o := g.person.find_child(n, true, false) as Node3D
	if o == null or not g.shown(o):
		return null
	return {"o": o, "p": o.position, "s": o.scale, "r": o.rotation.z}


func _find_rig():
	var eyes := []
	for n in ["EyeWL", "EyeWR", "IrisL", "IrisR", "GlintL", "GlintR"]:
		eyes.append(_part(n))
	var smile := [_part("SmileEndL"), _part("SmileEndR"), _part("SmileMid")]
	var coal := []   # a costume's own eyes (the snowman's coal, the Yeti's): they close in sleep too
	for o in g.person.find_children("*", "MeshInstance3D", true, false):
		var s := String(o.name)
		if (s.begins_with("SnowEye") or s.begins_with("YetiEye")) and g.shown(o):
			coal.append({"o": o, "p": o.position, "s": o.scale, "r": o.rotation.z})
	if eyes[0] == null and coal.is_empty() and g.lids.is_empty():
		return null
	return {"lids": g.lids, "brows": [_part("BrowL"), _part("BrowR")], "eyes": eyes, "smile": smile, "cheeks": [_part("CheekL"), _part("CheekR")], "coal": coal}


## Rebuild the rig once a costume has hidden what it replaces (it was found before the costume went on).
func refresh() -> void:
	rig = _find_rig()


## Sleep: the eyes close slowly (k 0 open .. 1 shut) to a thin line, the glints go, and the face eases to calm.
func doze(dt: float, k: float) -> void:
	if rig == null:
		return
	var calm := 1.0 - exp(-dt * 2.0)
	for key in ["brow", "tilt", "smile", "open", "blush"]:
		cur[key] = lerpf(cur[key], float(D.EXPR.neutral[key]), calm)
	var sy := lerpf(maxf(0.06, cur.eye), 0.07, k)
	for i in rig.eyes.size():
		var e = rig.eyes[i]
		if e == null:
			continue
		e.o.scale.y = e.s.y * sy
		if i >= 4:
			e.o.visible = sy > 0.35
	for e in rig.coal:
		e.o.scale.y = e.s.y * lerpf(1.0, 0.18, k)
	_lids(k)


## A Tripo face's lids, `t` 0 open .. 1 shut: how shut this frame's mood or sleep wants them. TripoSkin shows them every
## frame, with its own blink on top, so a Tripo person blinks in every state (walking, knocking, in the town), not only here.
func _lids(t: float) -> void:
	g.lid_want = maxf(g.lid_want, clampf(t, 0.0, 1.0))


func emote(kind: String, dur := 3.5) -> void:
	if D.EXPR.has(kind):
		emote_kind = kind
		emote_until = g.mgr.now + dur


## 1.0 moodOf().
func mood_of() -> String:
	var now: float = g.mgr.now
	if emote_kind != "" and emote_until > now:
		return emote_kind
	if g.convo_mood != "":
		return g.convo_mood
	if g.arguing:
		return "angry"
	for k in g.needs:
		if g.needs[k].failed:
			return "sad"
	if g.state == "knocking":
		return "cold" if g.mgr.storm() > 0.6 else "neutral"
	if (g.state == "sitting" or g.state == "fed") and g.pending().has("cold") and not g.shawl:
		return "cold"
	if g.state == "fed" and g.lap != null:
		return "content"
	if g.state == "sitting" and g.needs.has("food") and not g.needs.food.done and g.needs.food.t < D.NEEDS.food.patience * 0.3:
		return "sad"
	if g.data.get("catLover", false) and g.mgr.cat_near(g, 1.3):
		return "happy"
	return D.TRAIT_MOOD.get(g.data.get("trait", ""), "neutral")


func live_face(dt: float, talking: bool, busy_mouth: bool) -> void:
	if rig == null:
		return
	var want: Dictionary = D.EXPR.get(mood_of(), D.EXPR.neutral)
	var k := 1.0 - exp(-dt * 7.0)
	for key in ["brow", "tilt", "eye", "smile", "open", "blush"]:
		cur[key] = lerpf(cur[key], float(want[key]), k)
	cur.asym = lerpf(cur.asym, float(want.get("asym", 0.0)), k)
	cur.round = lerpf(cur.round, float(want.get("round", 0.0)), k)
	blink_t -= dt
	if blink_t <= 0.0:
		blink = 0.15
		blink_t = 0.3 if randf() < 0.15 else 2.2 + randf() * 3.8
	var shut := 0.0
	if blink > 0.0:
		blink -= dt
		shut = sin(clampf(1.0 - blink / 0.15, 0.0, 1.0) * PI)
	var bl = rig.brows[0]
	var br = rig.brows[1]
	if bl:
		bl.o.position.y = bl.p.y + cur.brow + cur.asym
		bl.o.rotation.z = bl.r - cur.tilt * 0.5
	if br:
		br.o.position.y = br.p.y + cur.brow
		br.o.rotation.z = br.r + cur.tilt * 0.5
	var sy := maxf(0.06, cur.eye * (1.0 - shut * 0.94))
	for i in rig.eyes.size():
		var e = rig.eyes[i]
		if e == null:
			continue
		e.o.scale.y = e.s.y * sy
		if i >= 4:
			e.o.visible = sy > 0.35
	for e in rig.coal:
		e.o.scale.y = e.s.y * lerpf(1.0, 0.18, shut)
	_lids(1.0 - sy)
	# the eyes follow you a little when you are close
	var pl := g.mgr.player_local()
	var dx: float = pl.x - g.position.x
	var dz: float = pl.z - g.position.z
	var look := clampf(atan2(dx, dz) - g.rotation.y - g.head.rotation.y, -1.0, 1.0)
	for i in [2, 3]:
		var e = rig.eyes[i]
		if e:
			e.o.position.x = e.p.x + clampf(sin(look), -1.0, 1.0) * 0.006 * (1.0 if Vector2(dx, dz).length() < 5.0 else 0.0)
	var sl = rig.smile[0]
	var sr = rig.smile[1]
	var sm = rig.smile[2]
	if sl:
		sl.o.position.y = sl.p.y + cur.smile * 0.0065
	if sr:
		sr.o.position.y = sr.p.y + cur.smile * 0.0065
	if sm:
		sm.o.position.y = sm.p.y - cur.smile * 0.0018
	for ch in rig.cheeks:
		if ch:
			ch.o.scale = ch.s * cur.blush
	# an open mouth for surprise, delight and disgust, unless talking or eating drives it already
	if g.mouth and not talking and not busy_mouth:
		var open: bool = cur.open > 0.12
		g.mouth.visible = open
		for m in g.smile:
			m.visible = not open
		if open:
			g.mouth.scale = Vector3(lerpf(0.95, 0.55, cur.round), 0.25 + cur.open * 0.9, 0.4)


## Seated body language: each hand eases toward where the mood puts it (torso space) and the arm follows by IK.
func body_language(dt: float, t: float, talking: bool) -> void:
	if not (g.state == "sitting" or g.state == "fed") or g.lap != null or (g.shawl and g.skin == null) or g.hearth or g.anim != "" or g.knock_anim > 0.0:
		hands = null
		return
	var mood := mood_of()
	var plan: Array = D.SEAT_HANDS.get(mood, D.SEAT_HANDS.neutral)
	if g.shawl:   # a Tripo guest in the quilt rests both hands in the lap (left alone, the arms froze in their last pose and the hand clearing nudged them every frame)
		plan = [[0.13, 0.72, 0.24], [-0.13, 0.72, 0.24]]
		talking = false
	if g.carry_at == "lap":
		plan = ["basket", (D.SEAT_HANDS.get(mood, D.SEAT_HANDS.neutral) as Array)[1]]
	if g.growl_t > 0.0:   # a growling tummy: a hand on it, and a little shiver
		g.growl_t -= dt
		plan = [[0.03, 0.92 + sin(t * 11.0) * 0.012, 0.3], plan[1]]
	if hands == null:
		hands = {"L": Vector3(0.13, 0.72, 0.24), "R": Vector3(-0.13, 0.72, 0.24), "ty0": g.torso.position.y}
	var k := 1.0 - exp(-dt * (14.0 if mood == "excited" else 4.5))
	hands.L = hands.L.lerp(_want(plan[0], t), k)
	if talking and not (plan[1] is String and plan[1] == "clapR"):
		var beat := maxf(0.0, sin(t * 4.2 + sin(t * 1.3) * 1.5))
		hands.R = hands.R.lerp(Vector3(-0.2, 0.92 + beat * 0.13, 0.3 + beat * 0.04), 1.0 - exp(-dt * 6.0))
	else:
		hands.R = hands.R.lerp(_want(plan[1], t), k)
	var br := sin(t * 1.6 + g.seat) * 0.006
	var dr := sin(t * 0.37 + g.seat * 2) * 0.008
	g.elbow_side = 0.45   # at ease, not akimbo
	g.reach_arm(0, g.torso.to_global(hands.L + Vector3(dr, br, 0)))
	g.reach_arm(1, g.torso.to_global(hands.R + Vector3(-dr, br, 0)))
	g.elbow_side = 0.75
	# the head and shoulders: hung low when sad, cocked when curious, bouncing when excited, nodding off when sleepy
	var hx := 0.0
	match mood:
		"sad": hx = 0.22
		"shy": hx = 0.14
		"sleepy": hx = 0.18 + pow(maxf(0.0, sin(t * 0.9)), 8.0) * 0.25
		"excited": hx = -0.08
		"proud": hx = -0.1
	var hz := 0.0
	match mood:
		"curious": hz = 0.14
		"shy": hz = -0.08
		"happy": hz = sin(t * 1.3) * 0.05
	g.head.rotation.x = lerpf(g.head.rotation.x, hx + g.gaze_tilt + (sin(t * 6.5) * 0.035 if talking else 0.0), 1.0 - exp(-dt * 4.0))
	g.head.rotation.z = lerpf(g.head.rotation.z, hz, 1.0 - exp(-dt * 4.0))
	var lean := 0.0
	match mood:
		"sad": lean = 0.1
		"curious": lean = 0.07
		"proud": lean = -0.05
	g.torso.rotation.x = lerpf(g.torso.rotation.x, lean, 1.0 - exp(-dt * 3.0))
	g.torso.position.y = hands.ty0 + (absf(sin(t * 7.0)) * 0.012 if mood == "excited" else 0.0)


func _want(spec, t: float) -> Vector3:
	if spec is Array:
		if g.skin and spec[1] < 0.8 and not g.shawl:   # a hand in the lap rests on its own thigh: these points, made for people.gltf, sat between a Tripo body's legs with the arms pressed in
			var i := 0 if spec[0] > 0.0 else 1
			return g.torso.to_local(g._on_thigh(i)) + Vector3(spec[0] - (0.13 if i == 0 else -0.13), spec[1] - 0.72, spec[2] - 0.24) * 0.5
		return Vector3(spec[0], spec[1], spec[2] + (g.lap_fwd if spec[1] < 0.8 else 0.0))
	match String(spec):
		"chin":   # the right hand raised thoughtfully in front of the chest. 1.0's point under the chin sat inside the neck, and the
			# arm IK (no elbow pole) can only reach that high by swinging the elbow back through the chest: here the elbow stays in front
			var s := g.torso.to_local(g.arms[1].global_position)
			return s + Vector3(0.02, -0.08, 0.31)
		"basket":   # the left hand rests on the basket's outer rim
			return g.torso.to_local(g.carry.to_global(Vector3(0.03, -0.08, 0.1)))
		"clapL", "clapR":
			var s := 1.0 if spec == "clapL" else -1.0
			return Vector3(s * (0.025 + absf(sin(t * 7.0)) * 0.07), 1.12, 0.3)
		"rubL", "rubR":
			var s := 1.0 if spec == "rubL" else -1.0
			return Vector3(s * 0.06, 0.98 + s * sin(t * 9.0 + g.seat) * 0.03, 0.4)
	return Vector3(0.13, 0.72, 0.24)
