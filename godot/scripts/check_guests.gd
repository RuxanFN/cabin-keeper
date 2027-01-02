extends Node
## `--check` for port PR 6: two guests (cot and loft) walk up the path, knock, are let in, walk to their seats and sit, lose
## patience, take a meal and a cocoa through `receive`, finish eating, go to sleep (one on the cot, one up the loft ladder),
## and `settle()` pays their tips. Called by main.gd after the player check; run() returns "" or why it failed.

var _fail := ""


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	GameState.g.up = {"cot": 1, "loft": 1}
	GameState.n = GameState.fresh_night()
	inn.dress.refresh()
	Engine.time_scale = 4.0
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var why := await _run(gs, player)
	Engine.time_scale = 1.0
	gs.clear_guests()
	gs.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	inn.dress.refresh()
	queue_free()
	return why


func _guest(gs: Guests, seat: int, carry) -> Guest:
	var d := gs.generic_guest()
	d.carry = carry
	d.look.scale = 1.0   # the loft is too low for a tall guest
	d.look.h = 1.0
	d.look.w = 1.0
	d.look.backpack = false
	var g := gs.add_guest(d, seat)
	g.avoid = null
	g.needs = {"food": g.needs.food, "cocoa": {"t": 150.0, "max": 150.0, "done": false, "failed": false}}
	g.knock_at = 0.0
	return g


## A whole evening (RestPoses.evening) in every seat, and every pose people rest in: no arm sticks out.
func _rest(gs: Guests) -> String:
	var looks := RestPoses.looks(gs)
	var bad := {}
	for seat in 4:
		var k: String = ["opal", "santa", "crowd10", "chef"][seat]
		RestPoses.evening(gs, looks[k], seat, func(g: Guest) -> void:
			if g.lying or g.state in ["sitting", "fed"] or g.anim == "tobed" and g.climb != null and g.climb.k > 0.48:   # not on their way there
				var o := RestPoses.out(g)
				if (o[0] > RestPoses.ELBOW or o[1] > RestPoses.WIDE) and not bad.has(g.state):
					bad[g.state] = "%s, seat %d, %s %s: elbow %.0f cm out, hand %.0f cm" % [k, seat, g.state, g.anim, o[0] * 100.0, o[1] * 100.0])
		for pose in RestPoses.ALL:
			var g := RestPoses.rest(gs, looks[k], pose, 1 if pose.begins_with("bed") else seat, 3.0)
			var o := RestPoses.out(g)
			if o[0] > RestPoses.ELBOW or o[1] > RestPoses.WIDE:
				bad[pose] = "%s, %s: elbow %.0f cm out, hand %.0f cm" % [k, pose, o[0] * 100.0, o[1] * 100.0]
			g.free_extras()
			g.free()
	gs.clear_guests()
	return "" if bad.is_empty() else "arms stick out: " + "; ".join(bad.values())


## The snowman never takes the cot, even seated on it: he hops out of the front door, shuts it, and sleeps standing in the yard.
func _snowman(gs: Guests) -> String:
	gs.clear_guests()
	gs.inn.get_node("Fire").set_door(false)   # earlier guests left it open; he shuts only a door he opened
	var g := _guest(gs, 1, null)
	g.data.look.costume = "snowman"
	var seat: Dictionary = gs.seat(1)
	g.position = seat.p
	g.rotation.y = seat.ry
	g.visible = true
	g.state = "fed"
	g.go_to_sleep()
	if not await _until(gs, func(): return g.outside, 60.0):
		return "the snowman never got outside to sleep: at %s anim '%s'" % [g.position, g.anim]
	if g.lying or g.position.z < 6.0 or absf(g.position.y) > 0.01 or GameState.n.get("doorOpen", false):
		return "the snowman's bed: lying %s at %s, front door open %s" % [g.lying, g.position, GameState.n.get("doorOpen", false)]
	return ""


## Wait (in game seconds) until cond is true.
func _until(gs: Guests, cond: Callable, secs: float) -> bool:
	var t0 := gs.now
	while not cond.call():
		if gs.now - t0 > secs:
			return false
		await get_tree().process_frame
	return true


## A whole meal on several builds: the spoon never moves in the mitten, every spoonful reaches the lips and none of it snaps.
func _meal(gs: Guests) -> String:
	for meal in [["chef", "soup"], ["musician", "soup"], ["santa", "soup"], ["granddaughter", "soup"], ["chef", "pancakes"]]:
		var key: String = meal[0]
		var g := Guest.new()
		g.data = {"look": {"tripo": key}, "key": "meal", "name": key}
		gs.add_child(g)
		g.build()
		g.set_process(false)
		g.pose_sit_blend(1.0, 0.5)
		g.dish_key = meal[1]
		g.course = {"k": "meal", "item": meal[1], "total": 18.0}
		g._bowl_at(0.5, meal[1])
		var held := g.spoon.transform
		var why := ""
		var was := Vector3.INF
		var near := INF
		var bites := 0
		for i in 60 * 60:
			g._eating(1.0 / 60.0, i / 60.0)
			if g.eat.put or (g.plated and g.eat.bite == 5):   # a plate is not drunk from
				break
			var tip: Vector3 = (g.elbows[1] as Node3D).to_global(g.spoon_tip)
			if g.spoon.transform != held or g.spoon.get_parent() != g.elbows[1]:
				why = "the spoon moved in the mitten"
			elif was != Vector3.INF and tip.distance_to(was) > 0.04:
				why = "the spoon jumped %.1f cm in a frame at phase %.2f" % [tip.distance_to(was) * 100.0, g.eat.ph]
			if why != "":
				break
			was = tip
			near = minf(near, tip.distance_to((g.head as Node3D).to_global(g.mouth_off)))
			if g.eat.bite > bites:
				if near > 0.03:
					why = "spoonful %d stopped %.1f cm short of the lips" % [bites, near * 100.0]
				bites = g.eat.bite
				near = INF
		if why == "" and (g.eat.bite != 5 or (not g.plated and (not g.eat.put or g.spoon.get_parent() != g.lap))):
			why = "%d spoonfuls of 5, the spoon left in the bowl %s" % [bites, g.eat.put]
		g.free()
		if why != "":
			return "eating (%s): %s" % [key, why]
	return ""


## A mug and every kind of cookie on several builds: in one hand and never out of it, up to the lips for every sip and bite, nothing snaps, and a cookie is bitten, not shrunk.
func _snack(gs: Guests) -> String:
	for s in [["chef", "mug", "Item_mug"], ["santa", "mug", "Item_mug"], ["girl", "mug", "coffee"], ["wizard", "mug", "cider"], ["girl", "cookie", "Item_cookie_sugar"],
			["santa", "cookie", "Item_cookie_choc"], ["chef", "cookie", "Item_cookie_snick"], ["hiker", "cookie", "Item_cookie_ginger"]]:
		var g := Guest.new()
		g.data = {"look": {"tripo": s[0]}, "key": "snack", "name": s[0]}
		gs.add_child(g)
		g.build()
		g.set_process(false)
		g.pose_sit_blend(1.0, 0.5)
		g.state = "sitting"
		g._serve({"k": s[1], "item": s[2]})
		var why := _have(g, s[1] == "mug", s[2]) if g.having else "no model for it"
		g.free()
		if why != "":
			return "a %s (%s): %s" % [s[2], s[0], why]
	return ""


func _have(g: Guest, mug: bool, what: String) -> String:
	var was := Vector3.INF
	var arms := []
	var near := INF
	var had := 0
	var size := g.snack.global_basis.get_scale()
	var full := _tris(g.snack)
	for i in 60 * 60:
		var shown := g.snack.get_child(0).name if not mug else &""
		g._snacking(1.0 / 60.0)
		var h := g.having
		if h == null:
			if had != (GuestSnack.SIPS if mug else GuestSnack.BITES) or g.eating() or g.course != null:
				return "%d sips or bites, still eating %s" % [had, g.eating()]
			return ""
		var at := "%s, %.1f s in" % [h.step_, i / 60.0]
		var now := g._arm_pose()
		for j in arms.size():
			if (arms[j] as Quaternion).angle_to(now[j]) > 0.22:
				return "an arm jerked %.2f rad in a frame (joint %d, %s)" % [(arms[j] as Quaternion).angle_to(now[j]), j, at]
		arms = now
		var lips := (g.head as Node3D).to_global(g.mouth_off)
		var mitt: Vector3 = (g.elbows[1] as Node3D).to_global(h._palm())
		if (g.elbows[0] as Node3D).to_global(g.hand_offs[0]).distance_to(h._rest(0)) > 0.12 and h._in >= 1.0:
			return "the other hand is not at rest (%s)" % at
		if h._gone:   # the last piece is eaten
			if not mug and g.snack.visible:
				return "the last piece is still there (%s)" % at
		else:
			if not g.snack.global_basis.get_scale().is_equal_approx(size):
				return "it changed size (%s)" % at
			var o := g.snack.global_position
			if was != Vector3.INF and o.distance_to(was) > 0.035:
				return "it jumped %.1f cm in a frame (%s)" % [o.distance_to(was) * 100.0, at]
			was = o
			var off := (g.snack.global_transform * (h._grip() / GuestSnack.SIZE)).distance_to(mitt)
			if not h.step_ in ["take", "rest"] and off > 0.004:
				return "the hand is %.1f cm off it (%s)" % [off * 100.0, at]
			if mug:
				near = minf(near, (g.snack.global_transform * Vector3(0, h._rim.y, 0)).distance_to(lips) - h._rim.x * GuestSnack.SIZE)
			else:
				near = minf(near, (g.snack.global_transform * h._bite).distance_to(lips))
		if h.n > had:
			if absf(near) > 0.05:
				return "sip or bite %d stopped %.1f cm from the lips" % [h.n, near * 100.0]
			had = h.n
			near = INF
			if not mug and had < GuestSnack.BITES:
				var left := _tris(g.snack)
				if left > full * 0.93:   # each bite is a good piece of the cookie
					return "no piece is missing after bite %d of the %s (%.0f%% of its outline left)" % [had, what, left / full * 100.0]
				full = left
		elif not mug and g.snack.get_child(0).name != shown:
			return "the cookie changed without a bite (%s)" % at
	return "still at it after a minute"


## How much of a cookie there is, seen from above (m2), at its own size.
func _tris(it: Node3D) -> float:
	var out := 0.0
	for m: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
		for v in _flat(m.mesh):
			out += v
	return out


func _flat(mesh: Mesh) -> Array:
	var f := mesh.get_faces()
	var out := []
	for i in range(0, f.size(), 3):
		out.append(absf((f[i + 1] - f[i]).cross(f[i + 2] - f[i]).y) * 0.25)
	return out


## Every Tripo person (assets/models/tripo/*.glb) builds as one, has all twelve joints (with the curling mittens), and its skin follows a
## raised arm (TripoSkin).
func _tripo(gs: Guests) -> String:
	for d in ["", "tripo", "animals"]:   # every map compressed in video memory (tools/tripo/vram.sh), but people's lid masks and sync_assets.mjs's copies
		for f in DirAccess.get_files_at("res://assets/models/" + d):
			var own: bool = d == "" and f.get_slice("_", 0) not in ["items", "cabin", "decor", "extras", "furniture"] and f.get_extension() == "import" \
				and f.get_basename().get_extension() in ["png", "jpg", "webp"] and FileAccess.file_exists("res://assets/models/" + f.get_basename())
			if own or (d != "" and (f.ends_with(".webp.import") or f.ends_with("_facecol.png.import"))):
				var cf := ConfigFile.new()
				if cf.load("res://assets/models/".path_join(d).path_join(f)) != OK or cf.get_value("params", "compress/mode", 0) != 2:
					return "%s: not compressed in video memory, run tools/tripo/vram.sh" % f
	var n := 0
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if not f.ends_with(".glb"):
			continue
		var g := Guest.new()
		g.data = {"look": {"tripo": f.get_basename(), "coat": 0x3F5E4A}}
		gs.add_child(g)
		g.build()
		var why := ""
		var skin := g.person.find_children("*", "TripoSkin", true, false)
		if skin.is_empty() or (skin[0] as TripoSkin).pairs.size() != 14 or (skin[0] as TripoSkin).fingers.has(null):
			why = "%s: not a skinned Tripo person" % f
		elif g.hand_offs[0].y > -0.1 or g.hand_offs[0].x <= 0.0:
			why = "%s: left mitten at %s, wanted below and outside the elbow" % [f, g.hand_offs[0]]
		else:
			var ts: TripoSkin = skin[0]
			var sk := ts.skel
			var eb := sk.find_bone("b_ElbowL")
			ts._process(0.0)   # the copy itself; at run time it follows Guests by process priority
			var b0 := sk.get_bone_global_pose(eb).origin
			var j0 := g.person.to_local(g.elbows[0].global_position)
			g.mgr = gs   # sat down, before anything else moves the hands: they are on the thighs
			g.pose_sit(true)
			var o := RestPoses.out(g)
			if o[0] > RestPoses.ELBOW or o[1] > RestPoses.WIDE:
				why = "%s: sat down, elbow %.0f cm out, hand %.0f cm" % [f, o[0] * 100.0, o[1] * 100.0]
			g.pose_sit(false)
			ts._process(1.0)
			j0 = g.person.to_local(g.elbows[0].global_position)
			b0 = sk.get_bone_global_pose(eb).origin
			g.arms[0].rotation = Vector3(-1.2, 0, 0)
			ts._process(1.0)   # a second passes: Guest.smooth_arms caps how fast an arm turns
			var moved_b := sk.get_bone_global_pose(eb).origin - b0
			var moved_j := g.person.to_local(g.elbows[0].global_position) - j0
			if moved_j.length() < 0.1 or moved_b.distance_to(moved_j) > 0.04:
				why = "%s: raising the arm moved the elbow joint %s but its bone %s" % [f, moved_j, moved_b]
			if why == "":
				why = _tripo_eyes(f, g, ts)
			var half: Vector2 = ts.foot.get("sole", NpcPrints.SOLE).half   # their prints are their own feet's size (TripoSkin._outline)
			if why == "" and ts.foot.get("sole", NpcPrints.SOLE) == NpcPrints.SOLE:
				why = "%s: its feet were not measured, so its prints are the stand-in size" % f
			elif why == "" and f == "gus.glb" and (absf(half.x - 0.112) > 0.02 or absf(half.y - 0.197) > 0.03):
				why = "%s: a boot print %.0f x %.0f cm, wanted about 22 x 39" % [f, half.x * 200.0, half.y * 200.0]
		g.queue_free()
		if why != "":
			return why
		n += 1
	print("tripo people ok: ", n)
	return ""


## Everyone who can turn up has a model: the old dressed-up body is gone, so a look without one would be a stranger.
func _bodies(gs: Guests) -> String:
	for r in NbContent.roster():
		if r.animal == "" and not Guest.has_body(r.look):
			return "%s is in the logbook without a model" % r.name
	for r: Dictionary in Rank.LIST:   # the page shows each one's face, and then they come
		var u: Array = preload("res://data/quests_data.gd").UNIQUES.filter(func(q: Dictionary) -> bool: return q.key == r.get("guest", ""))
		if r.get("guest", "") != "" and (u.is_empty() or not Guest.has_body(u[0].look)):
			return "the rank %s announces somebody without a model" % r.name
	for look in TownFolk.OUTFITS:
		if not Guest.has_body(look):
			return "a crowd outfit has no model: %s" % look
	var keep: Array = [GameState.g, GameState.n]
	GameState.g = keep[0].duplicate(true)
	GameState.n = keep[1].duplicate(true)
	var why := ""
	for i in 30:   # nobody without one is ever sent up the road
		GameState.g.night = 9 + i
		gs.reset_guests()
		for g: Guest in gs.guests:
			if not Guest.has_body(g.data.look):
				why = "%s came to the inn without a model" % g.data.name
	gs.clear_guests()
	GameState.g = keep[0]
	GameState.n = keep[1]
	return why


## The walk (Gait): round a corner and to a stop, a flat foot never slides, the legs reach the ground, the last step ends in a stand,
## and everyone has a style that exists.
func _walks(gs: Guests) -> String:
	for w in Gait.WHO:
		if not Gait.STYLES.has(Gait.WHO[w]):
			return "%s walks like '%s', which is no style" % [w, Gait.WHO[w]]
	for who in ["farmer", "crowd1"]:
		var look := {"tripo": who}
		var g := Guest.new()
		g.data = {"look": look, "key": who}
		gs.add_child(g)
		g.build()
		g.position = Vector3(20, 0, 20)
		g.path = [g.position, g.position + Vector3(0, 0, 2), g.position + Vector3(2, 0, 3)]
		var was := [null, null]
		var why := ""
		var steps := 0
		var done := false
		for f in 60 * 12:
			done = g.path_walk(1.0 / 60.0, 0.9)
			g.gaiter.plant()
			for i in 2:
				var a: Vector3 = (g.gaiter.feet[i] as Node3D).global_position
				var flat: bool = g.gaiter._sw[i] < 0.0 and absf(g.gaiter._tilt[i]) < 0.01
				if flat and was[i] != null and Vector2(a.x - was[i].x, a.z - was[i].z).length() > 0.004:
					why = "%s: a foot on the ground slid %.1f cm in a frame, %.1f s in" % [who, a.distance_to(was[i]) * 100.0, f / 60.0]
				if flat and absf(a.y - g.gaiter.ankle * g.scale.y - g.global_position.y) > 0.02:
					why = "%s: a flat foot is %.1f cm off the ground, %.1f s in" % [who, (a.y - g.gaiter.ankle * g.scale.y - g.global_position.y) * 100.0, f / 60.0]
				steps += 1 if flat and was[i] == null else 0
				was[i] = a if flat else null
			if done or why != "":
				break
		if why == "" and (not done or steps < 6 or absf(g.legs[0].rotation.x) > 0.1):
			why = "%s: the walk ended %s after %d steps, the leg at %.2f" % [who, "standing" if done else "still going", steps, g.legs[0].rotation.x]
		g.queue_free()
		if why != "":
			return "walk: " + why
		print("walk ok: ", who, ", ", steps, " steps, no foot slid")
	return ""


## The Sparkle eyes: one per lid, open while the lids are open, hidden with the lash showing while they are shut.
func _tripo_eyes(f: String, g: Guest, ts: TripoSkin) -> String:
	for l: Dictionary in g.lids:
		if not l.has("eye"):
			return "%s: a lid with no Sparkle eye" % f
		if (l.eye as Node).get_parent() != ts.eyes or ts.eyes.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
			return "%s: an eye is not on the skeleton: it slides over the face as they walk" % f
	if g.lids.is_empty():
		return ""
	ts._blink_t = 99.0
	ts._blink = 0.0
	for shut in [1.0, 0.0]:
		g.lid_want = shut
		ts._lids(0.0)
		for l: Dictionary in g.lids:
			if (l.eye as Decal).visible == (shut > 0.5) or (l.lash as Decal).visible != (shut > 0.5):
				return "%s: lids %s but eye shown %s, lash shown %s" % [f, shut, (l.eye as Decal).visible, (l.lash as Decal).visible]
	return ""


func _run(gs: Guests, player: Node3D) -> String:
	var tw := _bodies(gs)
	if tw != "":
		return tw
	tw = _tripo(gs)
	if tw != "":
		return tw
	for k in Guest.TF.FACES:   # cut anywhere but over the painted smile, half of it stays put and there are two mouths
		if k != "hockey" and not Guest.TM.TOP.has(k):
			return "%s: no line for the mouth, run tools/tripo/mouth_lines.py" % k
	tw = _walks(gs)
	if tw != "":
		return tw
	if gs.available_seats() != [0, 1, 3]:
		return "seats %s, wanted [0, 1, 3] with the cot and loft bought" % [gs.available_seats()]
	var a := _guest(gs, 1, "suitcase")
	var b := _guest(gs, 3, null)
	b.knock_at = 6.0
	var ua: Usable = a.find_children("*", "Usable", false, false)[0]
	if a.receive("soup", {"dish": "soup"}):
		return "a guest still on the road took a bowl"
	# they come up the path and knock
	if not await _until(gs, func(): return a.state == "knocking" and b.state == "knocking", 60.0):
		return "the guests never reached the door (%s, %s)" % [a.state, b.state]
	if a.position.z > 5.0 or a.position.z < 3.5 or absf(a.position.y - 0.07) > 0.01:
		return "the knocking guest stands at %s, not on the porch by the door" % a.position
	if a.carry == null or not a.carry_held or a.carry.get_parent() != a.elbows[0]:
		return "the suitcase is not in the guest's hand"
	if ua.label.call() != "E: let %s in" % a.data.name:
		return "the door prompt was '%s'" % ua.label.call()
	a.knock_anim = 1.0   # the door opens mid-knock: their hands must still come to rest once they sit
	var seats_heard := int(Sfx.played.get("chair_settle", 0))
	ua.interact(player)
	if a.state != "arriving" or b.state != "arriving":
		return "letting them in left %s and %s" % [a.state, b.state]
	if not await _until(gs, func(): return a.state == "sitting" and b.state == "sitting", 60.0):
		return "the guests never sat down (%s, %s)" % [a.state, b.state]
	if Sfx.played.get("chair_settle", 0) != seats_heard + 2:
		return "expected one seat sound for each arriving guest"
	for g: Guest in [a, b]:
		var s: Dictionary = gs.seat(g.seat)
		if g.position.distance_to(Vector3(s.p.x, 0.02, s.p.z)) > 0.05:
			return "%s sits at %s, not the seat %s" % [g.data.name, g.position, s.p]
		if g.legs[0].rotation.x > -1.4 or g.knees[0].rotation.x < 1.4:
			return "%s is not sat (thigh %.2f, knee %.2f)" % [g.data.name, g.legs[0].rotation.x, g.knees[0].rotation.x]
		if absf(angle_difference(g.rotation.y, s.ry)) > 0.05:
			return "%s faces %.2f, the seat faces %.2f" % [g.data.name, g.rotation.y, s.ry]
	if a.carry.get_parent() != gs or a.carry.position.distance_to(Vector3(gs.seat(1).p.x, 0, gs.seat(1).p.z)) > 1.2:
		return "the suitcase was not set down by the seat (at %s)" % a.carry.position
	if a.mouth == null or a.lids.is_empty():
		return "the guest has no face to move"
	# patience runs down; the wish bubble is up
	var t0: float = a.needs.food.t
	await get_tree().create_timer(1.0).timeout
	if a.needs.food.t >= t0:
		return "patience did not run down (%.2f)" % a.needs.food.t
	t0 = a.needs.food.t
	a.update_needs(1.0, 0.0)
	var full: float = t0 - a.needs.food.t
	GameState.settings["gentle"] = true
	t0 = a.needs.food.t
	a.update_needs(1.0, 0.0)
	GameState.settings["gentle"] = false
	if absf((t0 - a.needs.food.t) - full * Guest.GENTLE) > 0.01:
		return "gentle mode took %.2f of patience, not a quarter of %.2f" % [t0 - a.needs.food.t, full]
	# half the wait gone and no bowl: their tummy growls, and not before
	Sfx.played.erase("tummy")
	a._rumble(100.0, 0.6)
	if Sfx.played.has("tummy"):
		return "a tummy growled with patience to spare"
	if not await _until(gs, func(): return a.face.hands != null, 20.0):
		return "the guest's hands never rested"
	a._rumble(100.0, 0.4)
	if not Sfx.played.has("tummy") or int(Sfx.index.get("tummy", 0)) < 1 or a.growl_t <= 0.0 or a.growl_in < 6.0:
		return "no tummy growl at 40%% patience (left %.1f, next %.1f)" % [a.growl_t, a.growl_in]
	if not a.bubble._sp.visible:
		return "no wish bubble over a seated guest"
	if ua.label.call() != "E: talk to %s" % a.data.name:
		return "the talk prompt was '%s'" % ua.label.call()
	var sips := int(Sfx.played.get("soup_finish", 0))
	# serving: a bowl, a bad second bowl, the cocoa
	if not a.receive("soup", {"dish": "soup", "tier": "good", "ings": []}):
		return "a seated guest refused a bowl"
	if a.receive("soup", {"dish": "soup", "tier": "good", "ings": []}):
		return "a fed guest took a second bowl"
	if a.state != "fed" or not a.needs.food.done or a.lap == null:
		return "after a bowl: state %s, food done %s, bowl in lap %s" % [a.state, a.needs.food.done, a.lap]
	var mugs := int(Sfx.played.get("cup_set", 0))
	if not a.receive("cocoa") or not a.needs.cocoa.done:
		return "the cocoa was not taken"
	if a.receive("cocoa") or int(Sfx.played.get("cup_set", 0)) != mugs + 1:
		return "cocoa should sound once, only when accepted"
	b.avoid = {"key": "onion", "word": "onions", "dishes": ["soup"]}
	if not b.receive("stew", {"dish": "stew", "tier": "plain", "ings": ["onion", "turnip"]}) or not b.allergic or b.liked:
		return "the allergic guest: allergic %s liked %s" % [b.allergic, b.liked]
	b.receive("cocoa")
	# what you give them they eat in the order you gave it: the cookie after the cocoa after the soup
	a.receive("cookie", {"tip": 1, "type": "choc"})
	if a.course.k != "meal" or a.queue.map(func(c): return c.k) != ["mug", "cookie"]:
		return "after soup, cocoa and a cookie they eat %s, then %s" % [a.course, a.queue]
	var kept: Dictionary = NightSave._guest(a, gs.now, 0.0)
	if kept.queue.map(func(c): return c.k) != ["meal", "mug", "cookie"]:
		return "a saved night keeps %s of what they still have to eat" % [kept.queue]
	for k in ["mug", "cookie"]:
		if not await _until(gs, func(): return a.course != null and a.course.k == k and a.snack != null, 60.0):
			return "the %s was never had (state %s, now %s)" % [k, a.state, a.course]
		if a.state != "fed":
			return "they went to sleep before the %s" % k
	# they finish, and go to sleep: the first on the cot, the second up the ladder
	if not await _until(gs, func(): return a.state == "asleep" and a.lying and b.state == "asleep" and b.in_loft, 120.0):
		return "sleep: a %s lying %s anim '%s', b %s loft %s anim '%s' phase %s" % [a.state, a.lying, a.anim, b.state, b.in_loft, b.anim, b.loft.ph if b.loft else "-"]
	if Sfx.played.get("soup_finish", 0) != sips + 2:
		return "expected one finishing sip per bowl"
	if a.position.distance_to(Vector3(-3.55, 0.43 + 0.16, 1.21)) > 0.1 or absf(a.rotation.x + PI / 2.0) > 0.01:
		return "the cot sleeper is at %s turned %s" % [a.position, a.rotation]
	if b.position.y < 2.4 or absf(b.position.x - 3.52) > 0.1:
		return "the loft sleeper is at %s" % b.position
	if a.blanket == null or not a.blanket.visible or b.blanket == null:
		return "no quilt over the sleepers"
	# the morning: stars and tips
	var coins: int = GameState.g.coins
	var r := gs.settle()
	if r.served != 2 or r.earned <= 0 or GameState.g.coins != coins + r.earned or GameState.g.ratings != 2:
		return "settle gave %s, coins %d -> %d, ratings %d" % [r, coins, GameState.g.coins, GameState.g.ratings]
	if a.stars < 3.0 or b.stars >= a.stars or not GameState.g.journal.has(a.data.key):
		return "ratings: a %.1f (served well), b %.1f (allergic), journal %s" % [a.stars, b.stars, GameState.g.journal.keys()]
	var meal := _meal(gs)
	if meal != "":
		return meal
	meal = _snack(gs)
	if meal != "":
		return meal
	if Guests.D.NEEDS.has("company"):
		return "the lonely wish is back"
	meal = _rest(gs)
	if meal != "":
		return meal
	print("guests check ok: tips %d, stars %.1f and %.1f" % [r.earned, a.stars, b.stars])
	return await _snowman(gs)
