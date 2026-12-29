extends Node
## `--check` for port PR 11: Biscuit is in the inn and publishes `n.cat_pos`; the floor grid sees furniture; E pets her three
## times (counters, hearts, no huff); she is sent to the window sill (hops up) and back to the rug; hold E lifts her, E on a
## seated guest who wants to meet her sets her down beside them and ticks the "cat" wish; a kitten is petted and named; she reaches every sleeping spot, lays a
## gift at your feet that goes in the dish, and rides on your shoulder with your hands free.
## Called by main.gd before the guests check; run() returns "" or why it failed.

const GUEST_SRC := "extends Node3D\nvar state := \"sitting\"\nvar lying := false\nvar pet_near := false\nvar data := {\"name\": \"Stub\"}\nvar done := []\nvar knock_at := INF\nfunc pending() -> Array:\n\treturn [] if done.has(\"cat\") else [\"cat\"]\nfunc need_done(k, _q := false) -> bool:\n\tdone.append(k)\n\treturn true\n"

var _player: Node3D
var _inn: Node3D
var _cat: Cat


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	_inn = inn
	_cat = inn.get_node_or_null("Cat")
	if _cat == null:
		return "no Cat under the inn"
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	GameState.n.fire = 70.0
	_cat.place_cat()
	Engine.time_scale = 4.0
	var why := await _run(host)
	Engine.time_scale = 1.0
	GameState.g = keep_g
	GameState.n = keep_n
	_cat.carried = false
	_cat.place_cat()
	queue_free()
	return why


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


## Waits (real time) until cond is true; false after `secs`.
func _until(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _stand_by(offset: Vector3) -> void:
	_player.global_position = _inn.to_global(Vector3(_cat.position.x, 0.05, _cat.position.z) + offset)


## From every open patch of floor to every other and to each of her spots: no leg of the way crosses furniture, nor a guest
## standing in the middle of the room.
func _routes(host: Node) -> String:
	var stops: Array = Cat.WP.filter(func(w): return _cat.is_free(w.x, w.z))
	var ends: Array = stops.duplicate()
	for s in _cat.spots().values():
		ends.append(s.get("approach", s.p))
	var guest := _stub(host, Vector3(.2, 0, .9))
	var legs := 0
	for a in stops:
		for b in ends:
			var at: Vector3 = a
			for p in _cat.route(a, b):
				if not _cat.line_clear(at, p):
					guest.free()
					return "her way from %s to %s cuts through furniture between %s and %s" % [a, b, at, p]
				var g2 := Vector2(.2, .9)
				var near := Geometry2D.get_closest_point_to_segment(g2, Vector2(at.x, at.z), Vector2(p.x, p.z)).distance_to(g2)
				if near < .2 and minf(g2.distance_to(Vector2(a.x, a.z)), g2.distance_to(Vector2(b.x, b.z))) > .4:
					guest.free()
					return "her way from %s to %s walks through a guest (%.2f m)" % [a, b, near]
				at = p
				legs += 1
	guest.free()
	print("cat routes ok: %d legs" % legs)
	return ""


## Bond, opinions and habits: a made-up grump she doubts is won round by carrying her over, and greeted when they come back;
## story guests, children and cat lovers are never doubted; a spot where she is petted grows on her.
func _minds(host: Node) -> String:
	var g: Dictionary = GameState.g
	var doubted := 0
	var fond := 0
	var grump := {}
	for i in 600:
		var d := {"key": "g%d" % i, "name": "Guest %d" % i, "trait": Cat.TRAIT_PULL.keys()[i % Cat.TRAIT_PULL.size()], "catLover": i % 9 < 4}
		var o := Cat.opinion(d)
		if o <= Cat.DOUBT:
			doubted += 1
			grump = d
			for spared in [{"kid": true}, {"catLover": true}, {"key": "gerda"}]:
				if Cat.opinion(d.merged(spared, true)) <= Cat.DOUBT:
					return "she doubts a guest she never should: %s" % spared
		fond += int(o >= Cat.FOND)
	if doubted < 20 or doubted > 150 or fond < 60 or fond > 300:
		return "of 600 guests she doubts %d and favours %d" % [doubted, fond]
	for step in [[.2, 0], [.3, 1], [.6, 2], [.9, 3]]:
		g.trust = step[0]
		if _cat.bond() != step[1]:
			return "at trust %s the bond is %d, not %d" % [step[0], _cat.bond(), step[1]]
	g.trust = .2
	var guest := _stub(host, Vector3(-1.3, 0, 1.9))
	guest.data = grump
	_cat.pick_up()
	_player.global_position = _inn.to_global(Vector3(-1.3, 0.05, 1.3))
	await _frames(3)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	_cat._input(ev)
	if Cat.opinion(grump) <= Cat.DOUBT:
		return "carrying her to a guest she doubts did not win her round (%.2f)" % Cat.opinion(grump)
	guest.free()
	g.journal[grump.key] = {"name": grump.name}   # another night: they are back
	var back := _stub(host, Vector3(-1.3, 0, 1.9))
	back.data = grump
	_cat.position = Vector3(1.0, 0, -.75)
	_cat.helper(true, 60.0)
	if not back.get_meta("cat_greeted", false) or _cat.path.is_empty():
		return "she did not go to greet a guest she remembers"
	back.free()
	_cat.path = []
	_cat.dyn = {}
	_cat.position = _cat.spots().rug.p
	_cat.spot = "rug"
	_cat.pose = "sit"
	_cat.petted()
	if _cat.habit("rug") <= 0.0:
		return "petting her on the rug did not make her like it more"
	g.catMind.spots.rocker = .9
	_cat.place_cat()
	if _cat.spot != "rocker":
		return "with a habit of the rocker she woke on the %s" % _cat.spot
	g.catMind.spots.clear()
	_cat.place_cat()
	_cat.pose = "sit"
	_cat.position = Vector3(.6, 0, .5)
	_cat.spot = "floor"
	print("cat minds ok: of 600 guests she doubts %d, favours %d" % [doubted, fond])
	return ""


## The mouse is tossed, chased, batted and brought back to a friend; a gust in a blizzard sends her to her corner; a fish
## brings her running.
func _games() -> String:
	var g: Dictionary = GameState.g
	g.trust = .7
	g.catMind.bond = 2
	_cat.energy = .9
	_cat.act = ""
	_cat.timer = 99.0
	_player.global_position = _inn.to_global(Vector3(.2, 0.05, .9))
	await _frames(3)
	_cat.toy.toss()
	if _cat.toy.st != "fly":
		return "the mouse was not tossed"
	if not await _until(func(): return _cat.play > 0, 5.0):
		return "she did not chase the mouse"
	if not await _until(func(): return _cat.act == "bat", 20.0):
		return "she never batted the mouse (act '%s', %.2f m from it)" % [_cat.act, _cat.position.distance_to(_cat.toy.at)]
	if not await _until(func(): return _cat.toy.st == "mouth", 40.0):
		return "she never picked the mouse up (play %d, act '%s')" % [_cat.play, _cat.act]
	if not await _until(func(): return _cat.toy.st == "floor", 20.0):
		return "she never dropped the mouse"
	var d: float = _cat.toy.at.distance_to(_cat.player_local())
	if d > 1.5:
		return "she dropped the mouse %.2f m from you" % d
	_cat.toy.home()
	# you stand on the very spot she is walking to: she stops beside you instead of pushing for ever
	_cat.position = Vector3(1.25, 0, 1.55)
	_player.global_position = _inn.to_global(Vector3(-.9, 0.05, 1.2))
	_cat.go_to_point(Vector3(-.9, 0, 1.2), {"pose": "sit", "face": 0.0, "timer": 9.0})
	if not await _until(func(): return _cat.path.is_empty(), 12.0):
		return "she pushed against you for ever (%.2f m off)" % _cat.dist_player()
	g.trust = .2
	_cat.path = []
	_cat.act = ""
	_cat.energy = .9
	_cat.pose = "sit"
	GameState.n.event = "blizzard"
	var c = _cat.nook()
	if c == null:
		return "she has no corner to hide in"
	_cat.gust()
	if _cat.act != "startle":
		return "a gust in a blizzard did not startle her"
	if not await _until(func(): return _cat.path.is_empty() and _cat.act == "" and _cat.position.distance_to(c) < .1, 20.0):
		return "she never reached her corner %s (at %s)" % [c, _cat.position]
	GameState.n.event = ""
	g.fish.total = int(g.fish.total) + 1
	if not await _until(func(): return _cat.following or _cat.path.size() > 0, 3.0):
		return "she did not come for the fish"
	_cat.following = false
	_cat.path = []
	_cat.act = ""
	_cat.pose = "sit"
	_cat.position = Vector3(.6, 0, .5)
	_cat.spot = "floor"
	print("cat games ok: mouse back %.2f m from you, corner at %s" % [d, c])
	return ""


## Every place she sleeps: free floor before it, and she gets up there and lies down.
func _spots() -> String:
	var up: Dictionary = GameState.g.up.duplicate()
	GameState.g.up["catbed"] = 1
	GameState.g.up["quilts"] = 1
	_inn.dress.refresh()
	var off := []   # every spot measured before any fails
	for k in ["catbed", "chest", "pouf", "sill", "quilts"]:
		var p: Vector3 = _cat.spots()[k].p
		var top := _top_under(p)
		if absf(top - p.y) > .05:
			off.append("%s: she lies at %.3f, its top is at %.3f" % [k, p.y, top])
	if not off.is_empty():
		return "; ".join(off)
	_player.global_position = _inn.to_global(Vector3(1.5, 0.05, 1.8))
	await _frames(3)
	for k in ["catbed", "chest", "pouf", "sill", "quilts"]:
		var s: Dictionary = _cat.spots()[k]
		if s.w <= 0.0 or s.pose != "sleep":
			return "she does not want to sleep on the %s" % k
		if s.has("approach") and not _cat.is_free(s.approach.x, s.approach.z, .12):
			return "there is no floor to jump from for the %s" % k
		_cat.act = ""
		_cat.pose = "sit"
		_cat.energy = .1
		_cat.go_to(k)
		if not await _until(func(): return _cat.path.is_empty() and _cat.hop.is_empty() and _cat.pose == "sleep", 30.0):
			return "she never fell asleep on the %s (at %s, %s)" % [k, _cat.position, _cat.pose]
		if _cat.position.distance_to(s.p) > .12:
			return "she sleeps %.2f m off the %s" % [_cat.position.distance_to(s.p), k]
	GameState.g.up["cot"] = 1
	if _cat.spots().pouf.w > 0.0:
		return "she would sleep on a pouf that the cot has replaced"
	GameState.g.up = up
	_inn.dress.refresh()
	_cat.position = Vector3(.6, 0, .5)
	_cat.spot = "floor"
	_cat.pose = "sit"
	_cat.act = ""
	return ""


## How high the drawn furniture reaches under her at `p`, in the inn's space.
func _top_under(p: Vector3) -> float:
	var best := 0.0
	for m: MeshInstance3D in _inn.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree() or _cat.is_ancestor_of(m):
			continue
		var t := _inn.global_transform.affine_inverse() * m.global_transform
		if not (t * m.get_aabb()).grow(.01).intersects(AABB(p + Vector3(-.1, -.4, -.1), Vector3(.2, .6, .2))):
			continue
		var inv := t.affine_inverse()
		var f := m.mesh.get_faces()
		for o: Vector3 in [Vector3.ZERO, Vector3(.09, 0, 0), Vector3(-.09, 0, 0), Vector3(0, 0, .09), Vector3(0, 0, -.09)]:
			var from := inv * (p + o + Vector3(0, .15, 0))
			var dir := (inv.basis * Vector3.DOWN).normalized()
			for i in range(0, f.size(), 3):
				var hit = Geometry3D.ray_intersects_triangle(from, dir, f[i], f[i + 1], f[i + 2])
				if hit != null:
					best = maxf(best, (t * (hit as Vector3)).y)
	return best


## Each thing she brings: in her mouth, at your feet, and with E where it belongs.
func _gifts() -> String:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	g.trust = .6
	g["catGifts"] = {}
	_cat.path = []
	_cat.timer = 99.0
	_player.global_position = _inn.to_global(Vector3(.2, 0.05, .9))
	await _frames(3)
	n.erase("catFind")
	n.erase("catFound")
	n.time = 100.0
	if not _cat.brings_find(100.0) or _cat.gifts.item == null:
		return "she brought nothing"
	if _cat.gifts.item.global_position.distance_to(_cat.global_position) > .8 or _cat.gifts.down:
		return "what she brings is not in her mouth"
	if not await _until(func(): return _cat.gifts.down, 20.0):
		return "she never laid it down"
	var at: Vector3 = _inn.to_local(_cat.gifts.item.global_position)
	if at.distance_to(_cat.player_local()) > 1.8 or at.y > .1 or not _cat.gifts.usable.prompt_for(_player).begins_with("E: pick up"):
		return "her gift lies at %s, and the prompt is '%s'" % [at, _cat.gifts.usable.prompt_for(_player)]
	for f in Cat.FIND_LINES:
		var coins := int(g.coins)
		var body := float(n.get("body", 75.0))
		_cat.gifts.bring(f)
		_cat.gifts.lay_down()
		_cat.gifts.take()
		var ok: bool = {"coin": int(g.coins) > coins, "mitten": float(n.get("body", 0.0)) > body or body >= 100.0, "thyme": n.get("herbs", false), "sock": true}.get(f[2], int(g.catGifts.get(f[2], 0)) == 1)
		if not ok or _cat.gifts.item != null:
			return "picking up %s did nothing" % f[3]
	if _cat.gifts._dish == null or _cat.gifts._dish.get_child_count() < CatGifts.KEPT.size():
		return "the dish on the sill does not hold what she brought"
	_cat.gifts.bring(Cat.FIND_LINES[1])
	_cat.gifts.lay_down()
	_cat.gifts.new_night()   # left lying
	if int(g.catGifts.pinecone) != 2 or _cat.gifts.item != null:
		return "a pinecone left lying did not find its way to the dish"
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g))
	if int(kept.catGifts.pinecone) != 2:
		return "her gifts are not saved"
	return ""


## From your arms a held E puts her on your shoulder, once she is a friend; your hands are free there; crouch and she is down.
func _shoulder() -> String:
	GameState.g.trust = .2
	_cat.pick_up()
	await _frames(3)
	if _cat.arms_prompt().contains("shoulder"):
		return "a cat who hardly knows you offers to ride on your shoulder"
	GameState.g.trust = .7
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.action_press("interact")
	_cat._input(ev)
	if not await _until(func(): return _cat.perched, 4.0):
		Input.action_release("interact")
		return "holding E did not put her on your shoulder"
	Input.action_release("interact")
	await _frames(5)
	if _cat.carried or Hands.cat_in_arms() != null or not _cat._arms.is_empty() or not _cat.perched:
		return "on your shoulder she still has your hands full"
	var off: Vector3 = _player.cam.global_transform.affine_inverse() * _cat.global_position
	if off.x > -.1 or off.length() > .8:
		return "on your shoulder she is at %s from your eyes" % off
	_cat.timer = 0.0
	for i in 40:
		await get_tree().process_frame
		if not _cat.path.is_empty() or _cat.act != "":
			return "she wanders off your shoulder"
	_player.crouching = true
	var hopped := await _until(func(): return not _cat.perched, 3.0)
	_player.crouching = false
	await _frames(3)
	if not hopped or _cat.top_level or _cat.position.y > .1 or _cat.dist_player() > 1.2:
		return "crouching did not bring her down (at %s)" % _cat.position
	_cat.pick_up()
	_cat._input(ev)   # a tap: E is not held
	if not await _until(func(): return not _cat.carried, 3.0) or _cat.perched:
		return "a tap of E did not set her down"
	return ""


## A stand-in guest at `at` in the cabin, who wants to meet her.
func _stub(host: Node, at: Vector3) -> Node3D:
	var gs := GDScript.new()
	gs.source_code = GUEST_SRC
	gs.reload()
	var guest := Node3D.new()
	guest.set_script(gs)
	guest.add_to_group("guests")
	host.add_child(guest)
	guest.global_position = _inn.to_global(at)
	return guest


## Shut, nothing of her mouth's inside shows; open, the jaw drops and the tongue comes out.
func _mouth() -> String:
	var rig := CatRig.new()
	_cat.add_child(rig.root)
	var why := ""
	for step in [[0.0, 1.0, false], [1.0, 0.0, true], [.42, 1.0, true], [0.0, 0.0, false]]:
		rig.pose_mouth(step[0], step[1])
		if rig.teeth.any(func(m): return m.visible != step[2]):
			why = "Biscuit's teeth are wrong with her mouth opened %s" % step[0]
		var out := rig.tongue.get_blend_shape_value(0)
		if rig.tongue.visible != step[2] or rig.pocket.visible != step[2] or (rig.jaw.rotation.z < 0.0) != step[2] or (rig.torso.get_blend_shape_value(0) > 0.0) != step[2]:
			why = "Biscuit's mouth opened %s: tongue shown %s, jaw %s" % [step[0], rig.tongue.visible, rig.jaw.rotation.z]
		elif not is_equal_approx(out, step[1] if step[2] else 0.0):
			why = "Biscuit's tongue is %s out, not %s" % [out, step[1]]
	var steps := [rig.lid]   # petted: her lids slide shut over a few frames, not in one
	_cat.pet_t = 1.0
	for i in 40:
		rig.animate(_cat, 1.0 / 60.0, i / 60.0, false, -1.0, 0.0, true)
		steps.append(rig.lid)
	_cat.pet_t = 0.0
	if rig.lid != 1.0 or not steps.any(func(k): return k > .2 and k < .8) or rig.coat.get_shader_parameter("lid") != 1.0 \
			or rig.coat.get_shader_parameter("lids") == null:
		why = "Biscuit's lids do not close smoothly when petted: %s" % [steps]
	# her new joints: a flick swings the ear and settles, her whiskers lag a turn of the head and settle, lying down her paws stay level on the floor
	rig.ear_t = 60.0
	for i in 60:
		rig.animate(_cat, 1.0 / 60.0, 1.0 + i / 60.0, false, -1.0, 0.0, true)
	var ear: Vector3 = rig.ear_tips[0].rotation
	var still: Vector3 = rig.whisk[0][1]
	rig.twitch(0)
	rig.head.position.x += .03   # knocked
	rig.whisk_step(1.0 / 60.0, rig.fan)
	var moved: float = (rig.whisk[0][1] as Vector3).distance_to(still)
	var most := 0.0
	for i in 90:
		rig.animate(_cat, 1.0 / 60.0, 2.0 + i / 60.0, false, -1.0, 0.0, true)
		most = maxf(most, (rig.ear_tips[0].rotation as Vector3).distance_to(ear))
	var over: float = (rig.ear_tips[0].rotation as Vector3).distance_to(ear)
	var rest: float = (rig.whisk[0][1] as Vector3).distance_to(still)
	if most < .2 or over > .05 or moved < .01 or rest > .006:
		why = "Biscuit's ear flick swung %.2f and ended %.2f off, her whiskers moved %.3f and ended %.3f off" % [most, over, moved, rest]
	var was := _cat.pose
	for pose in ["loaf", "crouch", "stand"]:
		rig.p = CatRig.POSES[pose].duplicate()
		_cat.pose = pose
		for i in 30:
			rig.animate(_cat, 1.0 / 60.0, 4.0 + i / 60.0, false, -1.0, 0.0, true)
		for i in 4:
			var up: float = (rig.leg_frame(i) * rig.legs[i].transform * rig.lows[i].transform * rig.paws[i].transform).basis.y.normalized().y
			if up < .97 or absf(rig.paw_height(i)) > .02:
				why = "Biscuit's paw %d in a %s: level %.2f, %.3f over the floor" % [i, pose, up, rig.paw_height(i)]
	_cat.pose = was
	rig.root.free()
	return why


func _run(host: Node) -> String:
	var mouth := _mouth()
	if mouth != "":
		return mouth
	await _frames(8)
	if not (GameState.n.get("cat_pos") is Vector3) or GameState.n.cat_pos.distance_to(_cat.global_position) > 0.01:
		return "n.cat_pos is %s, she is at %s" % [GameState.n.get("cat_pos"), _cat.global_position]
	if _cat._blk.is_empty():
		_cat.is_free(0.0, 0.0)
	var blocked := 0
	for c in _cat._blk:
		blocked += c
	if blocked < 40 or blocked > _cat._blk.size() / 2:
		return "the floor grid has %d of %d cells blocked" % [blocked, _cat._blk.size()]
	if not _cat.is_free(Cat.HUB.x, Cat.HUB.z, .2):
		return "the hub is not free floor"
	var lost := _routes(host)
	if lost != "":
		return lost
	# ---- petting: three E presses, each a tap
	_cat.pose = "sit"
	_cat.timer = 99.0
	_stand_by(Vector3(1.0, 0, 0.4))
	await _frames(3)
	var p := _cat.usable.prompt_for(_player)
	if not p.begins_with("E: pet"):
		return "pet prompt was '%s'" % p
	for i in 3:
		_cat.usable.interact(_player)
		await _frames(4)
		if int(GameState.g.petted) != i + 1:
			return "pet %d did not count (g.petted %s)" % [i + 1, GameState.g.petted]
	if int(GameState.n.petCount) != 3 or not GameState.n.petted:
		return "n.petCount %s after three pets" % GameState.n.petCount
	if _cat.mood != "happy" or float(GameState.g.trust) <= .2:
		return "petting left her %s with trust %s" % [_cat.mood, GameState.g.trust]
	# ---- getting around: up to the window sill, then down to the rug
	_cat.pet_t = 0.0
	_cat.timer = 99.0
	_player.global_position = _inn.to_global(Vector3(1.5, 0.05, 1.8))
	_cat.go_to("window")
	if not await _until(func(): return _cat.path.is_empty() and _cat.hop.is_empty() and _cat.position.y > .9, 30.0):
		return "she never reached the window sill (at %s, path %d)" % [_cat.position, _cat.path.size()]
	_cat.go_to("rug")
	if not await _until(func(): return _cat.path.is_empty() and _cat.hop.is_empty() and _cat.position.y < .05 and _cat.position.distance_to(Vector3(-.2, 0, -1.25)) < .2, 30.0):
		return "she never got back to the rug (at %s)" % _cat.position
	# ---- picking her up: hold E, then introduce her to a guest who wants to meet her
	var guest := _stub(host, Vector3(-1.3, 0, 1.9))
	_cat.pet_t = 0.0
	_cat.timer = 99.0
	_cat.act = ""
	_stand_by(Vector3(0.8, 0, 0.3))
	await _frames(3)
	_cat.usable.interact(_player)   # a guest wants to meet her: E picks her up at once
	await _frames(3)
	if not _cat.carried:
		return "E did not pick her up for a guest who wants the cat"
	_player.global_position = _inn.to_global(Vector3(-1.3, 0.05, 1.3))
	await _frames(3)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	_cat._input(ev)
	await _frames(3)
	if _cat.carried or not guest.done.has("cat") or not guest.pet_near:
		return "introducing her to the guest did not work (carried %s, wishes %s)" % [_cat.carried, guest.done]
	if _cat.position.distance_to(Vector3(-1.3, 0, 1.9)) > 1.2:
		return "she was set down %.2f m from the guest" % _cat.position.distance_to(Vector3(-1.3, 0, 1.9))
	guest.remove_from_group("guests")
	guest.queue_free()
	var minds := await _minds(host)
	if minds != "":
		return minds
	var games := await _games()
	if games != "":
		return games
	# ---- the timing bar: hold E on her until she lifts
	_cat.timer = 99.0
	_stand_by(Vector3(0.8, 0, 0.3))
	await _frames(3)
	_cat.usable.interact(_player)
	Input.action_press("interact")
	var bar := await _until(func(): return _cat._bar.visible, 3.0)
	if not bar:
		Input.action_release("interact")
		return "the pick-up bar never showed while E was held"
	if not await _until(func(): return _cat.carried, 3.0):
		Input.action_release("interact")
		return "holding E did not pick her up"
	Input.action_release("interact")
	await _frames(3)
	if _cat.global_position.distance_to(_player.cam.global_position) > 1.0:
		return "carried, she is %.2f m from your eyes" % _cat.global_position.distance_to(_player.cam.global_position)
	if _cat._bar.visible or not _cat.carried:
		return "the bar stayed up or she dropped when E was let go"
	# she stays put in your arms, whatever would send her off, with both mittens on her and their arms reaching back to you
	_cat.timer = 0.0
	_cat.idle_t = 0.0
	_cat.energy = .9
	_cat.follow_t = 9.0
	var held_at: Vector3 = _cat.global_position - _player.cam.global_position
	for i in 90:
		await get_tree().process_frame
		if not _cat.path.is_empty() or not _cat.hop.is_empty() or _cat.act != "" or _cat.following or _cat.pose != "held" or _cat.speed > 0.0:
			return "she tries to get out of your arms (pose %s, act '%s', path %d)" % [_cat.pose, _cat.act, _cat.path.size()]
	if (_cat.global_position - _player.cam.global_position).distance_to(held_at) > .05:
		return "she slid %.2f m in your arms" % (_cat.global_position - _player.cam.global_position).distance_to(held_at)
	if _cat._arms.size() != 2 or _cat._arms.any(func(a): return not a[0].is_visible_in_tree() or a[0].position.length() > .4):
		return "your two mittens are not on her"
	# both hands are full of her: no tool comes out, whatever is pressed or handed over, and it is back once she is down
	var hands: Hands = _player.hands
	var had = [GameState.g.get("hasAxe", false), GameState.n.get("sel"), _cat._hands_were_free]
	GameState.g["hasAxe"] = true   # "handed over": _sync_sel would put it in your hands
	await _frames(3)
	hands.select_slot("axe")
	hands.cycle_item(1)
	hands.toggle_hands()
	await _frames(3)
	if hands.held_key != "" or Chopping.holding_axe():
		return "the axe came out with Biscuit in your arms (holding '%s')" % hands.held_key
	if _player._target != null or not _cat.arms_prompt().begins_with("E: set "):
		return "carrying her, the prompt is '%s' and the crosshair is on %s" % [_cat.arms_prompt(), _player._target]
	_cat._hands_were_free = false
	_cat.use_arms()
	if _cat.carried:
		return "setting her down left her carried"
	await _frames(3)
	if not _cat._arms.is_empty():
		return "she is down, and your arms still hold her shape"
	GameState.n["sel"] = "axe"
	await _frames(3)
	if hands.held_key != "axe":
		return "with Biscuit down the axe did not come back (holding '%s')" % hands.held_key
	GameState.g["hasAxe"] = had[0]
	GameState.n["sel"] = had[1]
	GameState.n["handsFree"] = had[2]
	await _frames(3)
	var more := await _spots()
	if more == "":
		more = await _gifts()
	if more == "":
		more = await _shoulder()
	if more != "":
		return more
	# ---- a kitten
	GameState.g.kittens = 1
	_cat.sync_kittens()
	await _frames(5)
	if _cat.kittens.list.size() != 1:
		return "no kitten after g.kittens = 1"
	var k: Dictionary = _cat.kittens.list[0]
	_player.global_position = _inn.to_global(k.o.position + Vector3(.7, 0.05, 0))
	await _frames(3)
	var kp := _cat.kittens.usable.prompt_for(_player)
	if not kp.begins_with("E: pet"):
		return "kitten prompt was '%s'" % kp
	_cat.kittens.usable.interact(_player)
	if k.name == "" or GameState.g.kittenNames[0] != k.name:
		return "petting the kitten did not name it"
	# ---- a wash
	_player.global_position = _inn.to_global(Vector3(1.5, 0.05, 1.8))
	_cat.path = []
	_cat.hop = {}
	_cat.following = false
	_cat._lick = k
	_cat.follow_route = true   # as if she was called away from following you: she must still notice she has arrived
	var by = _cat.spot_near(k.o.position.x, k.o.position.z, [.44, .5])
	if by == null:
		return "no room beside the kitten"
	_cat.go_to_point(by, {"pose": "sit", "face_at": k.o.position, "timer": 6.0, "lick": true})
	var was: Vector3 = k.o.position
	if not await _until(func(): return _cat.act == "lick", 15.0):
		return "she never washed the kitten (act '%s', spot %s, fire %.0f, knocking %s, seated %d, trust %.2f, at %s for %s)" % [_cat.act, _cat.spot,
			float(GameState.n.fire), _cat.any_knocking(), _cat.seated_guests().size(), float(GameState.g.trust), _cat.position, by]
	if k.o.position.distance_to(was) > .25:
		return "the kitten wandered %.2f m off from its wash" % k.o.position.distance_to(was)
	print("cat ok: petted x3, window and back, lifted, introduced, kitten %s" % k.name)
	return ""
