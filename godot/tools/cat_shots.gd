extends Node
## Dev helper: `godot --path godot -- --inn --cat-shots <existing dir>` poses Biscuit (and two kittens) for close-ups and saves
## `screenshots/cat_*.png`-style files, then quits. Added by Cat._ready. Each shot: [file, spot, pose, act, camera offset, look offset].

var dir := ""
var cat: Cat

const SHOTS := [
	["cat_sleep_rug.png", Vector3(-.2, 0, -1.25), "sleep", "", Vector3(.9, .7, .8), Vector3(0, .15, 0)],
	["cat_sit.png", Vector3(.6, 0, .5), "sit", "", Vector3(.9, .45, .7), Vector3(0, .25, 0)],
	["cat_loaf.png", Vector3(.6, 0, .5), "loaf", "", Vector3(.8, .4, .6), Vector3(0, .15, 0)],
	["cat_groom.png", Vector3(.6, 0, .5), "sit", "groom", Vector3(.9, .45, .7), Vector3(0, .25, 0)],
	["cat_stalk.png", Vector3(.6, 0, .5), "crouch", "stalk", Vector3(.9, .35, .6), Vector3(0, .15, 0)],
	["cat_window.png", Vector3(-3.87, 1.01, .35), "sit", "", Vector3(1.2, .35, .6), Vector3(0, .25, 0)],
	["cat_bed.png", Vector3(3.25, .565, .55), "sleep", "", Vector3(-.9, .5, .8), Vector3(0, .12, 0)],
	["cat_bed_side.png", Vector3(3.25, .565, .55), "sleep", "", Vector3(.25, .4, 1.15), Vector3(0, .1, 0)],
	["cat_catbed.png", Vector3(2.535, .222, -2.357), "sleep", "catbed", Vector3(.8, .55, .7), Vector3(0, .1, 0)],
	["cat_catbed_loaf.png", Vector3(2.535, .222, -2.357), "loaf", "catbed", Vector3(.8, .45, .7), Vector3(0, .15, 0)],
	["cat_catbed_top.png", Vector3(2.535, .222, -2.357), "loaf", "catbed", Vector3(-.35, .8, .1), Vector3(0, .1, 0)],
	["cat_catbed_sleep_top.png", Vector3(2.535, .222, -2.357), "sleep", "catbed", Vector3(-.35, .8, .1), Vector3(0, .1, 0)],
	["cat_rocker.png", Vector3(-1.8, .5, -.7), "sleep", "", Vector3(.8, .5, .8), Vector3(0, .12, 0)],
	["cat_kittens.png", Vector3(-.2, 0, -1.25), "sleep", "kittens", Vector3(.9, 1.0, 1.4), Vector3(0, .05, 0)],
	["cat_petted.png", Vector3(.6, 0, .5), "sit", "pet", Vector3(.9, .5, .7), Vector3(0, .25, 0)],
	["cat_meter.png", Vector3(.6, 0, .5), "sit", "meter", Vector3(.9, .5, .7), Vector3(0, .25, 0)],
	["cat_bat.png", Vector3(.6, 0, .5), "crouch", "bat", Vector3(.7, .35, .65), Vector3(.12, .12, -.05)],
	["cat_bat_far.png", Vector3(.6, 0, .5), "crouch", "bat", Vector3(-.1, .4, -.95), Vector3(.12, .12, -.05)],
	["cat_fetch.png", Vector3(.6, 0, .5), "stand", "fetch", Vector3(.8, .35, .3), Vector3(.2, .28, -.1)],
	["cat_scared.png", Vector3(.6, 0, .5), "crouch", "startle", Vector3(.9, .45, .7), Vector3(0, .15, 0)],
	["cat_nook.png", Vector3.INF, "loaf", "", Vector3(.35, 1.9, -.35), Vector3(0, .1, 0)],
	["cat_lick.png", Vector3(.6, 0, .5), "sit", "lick", Vector3(.75, .35, .65), Vector3(.25, .15, -.15)],
	["cat_mantel.png", Vector3(-.5, 0, -1.3), "sit", "mantel", Vector3(-.4, 1.9, -.3), Vector3(-.45, 1.65, -1.1)],
	["cat_nap_chair.png", "chair", "sleep", "", Vector3(-.75, .75, -.75), Vector3(0, .1, 0)],
	["cat_nap_wool.png", "wool", "sleep", "", Vector3(.75, .55, -.25), Vector3(0, .1, 0)],
	["cat_nap_pouf.png", "cot", "sleep", "", Vector3(1.0, .8, .3), Vector3(0, .1, 0)],
	["cat_nap_quilts.png", "quilts", "sleep", "own", Vector3(.3, .75, -1.0), Vector3(0, .1, 0)],
	["cat_nap_cot.png", "cot", "sleep", "own", Vector3(1.1, .9, .2), Vector3(0, .1, 0)],
	["cat_nap_bench.png", "wool", "sleep", "own", Vector3(.9, .65, -.45), Vector3(0, .1, 0)],
	["cat_gift_mouth.png", Vector3(.6, 0, .5), "stand", "gift", Vector3(.62, .32, .12), Vector3(.2, .28, -.1)],
	["cat_gift_floor.png", Vector3(.6, 0, .5), "sit", "gift", Vector3(1.0, .7, .1), Vector3(.2, .1, -.15)],
	["cat_gift_dish.png", Vector3(-1.3, 0, 1.6), "sit", "dish", Vector3(-1.18, 1.36, 1.04), Vector3(-1.22, 1.02, 1.27)],
	["cat_perch.png", Vector3(.6, 0, .5), "loaf", "perch", Vector3(0, 0, 0), Vector3.ZERO],   # x: the pitch you look at
	["cat_perch_down.png", Vector3(.6, 0, .5), "loaf", "perch", Vector3(-.9, 0, 0), Vector3.ZERO],
	["cat_perch_side.png", Vector3(.6, 0, .5), "loaf", "perch", Vector3(.7, .25, .9), Vector3(0, .12, 0)],
	["cat_carried.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(-.75, 0, 0), Vector3.ZERO],   # carried: the pitch you look down at
	["cat_carried_down.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(-1.3, 0, 0), Vector3.ZERO],   # as far down as you can look
	["cat_carried_ahead.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(-.05, 0, 0), Vector3.ZERO],
	["cat_carried_front.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(-.1, .25, .9), Vector3(0, .12, 0)],   # or, in her own space, from outside
	["cat_carried_under.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(.55, -.35, .5), Vector3(0, .1, 0)],
	["cat_carried_over.png", Vector3(.6, 0, .5), "loaf", "carry", Vector3(-.35, .6, -.25), Vector3(0, .1, 0)],
]


func _ready() -> void:
	cat = get_parent()
	var cam := Camera3D.new()
	cam.fov = 60
	cam.near = .03
	get_tree().root.add_child.call_deferred(cam)
	await get_tree().create_timer(4.0).timeout
	var lamp := OmniLight3D.new()   # for the poses whose detail the firelight hides
	lamp.omni_range = 4.0
	cat.get_parent().add_child(lamp)
	var inn: Node3D = cat.get_parent()
	if Wake.inst:   # night 1 starts cold and dark, and sends her to the door
		Wake.inst.all_for_you()
	GameState.g.tutStep = 3
	GameState.n.petted = true
	GameState.n.fire = 80.0
	GameState.n.erase("catFind")
	GameState.n.catFindAt = INF
	var tune := OS.get_environment("PERCH").split_floats(",", false)
	if tune.size() == 5:
		Cat.PERCH_AT = Vector3(tune[0], tune[1], tune[2])
		Cat.PERCH_TURN = tune[3]
		Cat.PERCH_SCALE = tune[4]
	for s in SHOTS:
		if OS.get_environment("CAT_ONLY") != "" and not s[0].contains(OS.get_environment("CAT_ONLY")):   # just some of them: CAT_ONLY=carried
			continue
		cat.carried = false
		cat.top_level = false
		cat.path = []
		cat.hop = {}
		cat.act = ""
		cat.following = false
		cat.timer = 999.0
		cat.dyn = {}
		if s[3] == "own":
			GameState.g["up"] = GameState.g.get("up", {})
			for u in ["quilts", "cot", "bench"]:
				GameState.g.up[u] = 1
			inn.dress.refresh()
		s = s.duplicate()
		var bed: Dictionary = cat.spots()[s[1]] if s[1] is String else {}
		if bed:
			s[1] = bed.p
		cat.position = s[1] if s[1] != Vector3.INF else cat.nook()
		cat.face = Cat.BASKET_YAW if s[3] == "catbed" else .6   # in her basket she faces its opening, as in play (Cat.spots)
		if bed:
			cat.face = bed.face
		cat.rotation.y = cat.face
		cat.spot = "catbed" if s[3] == "catbed" else "floor"
		cat.pose = s[2]
		cat.rig.p = CatRig.POSES[s[2]].duplicate()
		var player: Node3D = get_tree().get_first_node_in_group("player")
		player.global_position = inn.to_global(Vector3(-1.2, 0.05, 1.8))
		if s[3] == "groom" or s[3] == "stalk":
			cat.do_act(s[3], 30.0)
			cat.act_t = 1.0 if s[3] == "groom" else 0.2
		var ahead: Vector3 = cat.position + Vector3(cos(cat.face), 0, -sin(cat.face))
		lamp.visible = s[3] in ["bat", "fetch", "startle", "lick", "gift"] or bed or s[1] == Vector3.INF
		lamp.position = cat.position + s[4] + Vector3(0, .6, 0)
		for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if lamp.visible or s[3] in ["carry", "perch"]:
				layer.visible = false
		cat.toy.home()
		if s[3] in ["bat", "startle", "lick"]:
			cat.do_act(s[3], 30.0)
		if s[3] == "startle":
			cat.mood = "scared"
			cat.mood_t = 30.0
		if s[3] == "bat":
			cat.toy.drop(cat.position.lerp(ahead, .34))
			cat.look_to = cat.toy.at
			cat.look_t = 30.0
		if s[3] == "fetch":
			cat.toy.st = "mouth"
			cat.dyn = {"fetch": true}
		cat.toy._show()
		cat.gift.clear()
		if s[3] == "gift":
			cat.look_to = null
			cat.look_t = 30.0
			cat.idle_t = 30.0
		if s[3] == "gift":
			cat.gift.bring(OS.get_environment("CAT_GIFT") if OS.get_environment("CAT_GIFT") != "" else "mitten")
			if s[2] == "sit":
				cat.gift.drop()
		if s[3] == "dish":
			GameState.g["catGifts"] = CatGift.ALL.keys().filter(func(k): return CatGift.ALL[k].has("at"))
			cat.gift.fill_dish()
		if s[3] == "lick":
			cat._lick = cat.kittens.list[0]
			cat._lick.o.position = cat.position.lerp(ahead, .44)
			cat.look_to = cat._lick.o.position + Vector3(0, .12, 0)
			cat.look_t = 30.0
			cat._lick.goal = null
		if s[3] == "pet":
			cat.pet_t = 3.0
			cat.mood = "happy"
			for i in 6:   # as pet() does
				cat.hearts(cat.position + Vector3((randf() - .5) * .3, .45, (randf() - .5) * .3))
		if s[3] == "catbed":   # her own bed (an upgrade): bought for the shot
			GameState.g["up"] = GameState.g.get("up", {})
			GameState.g.up["catbed"] = 1
			inn.dress.refresh()
		if s[3] == "kittens":
			GameState.g.kittens = 2
			cat.sync_kittens()
		if s[3] == "meter":
			cat._bar.visible = true
			cat._bar.set_fill(.5)
		else:
			cat._bar.visible = false
		if s[3] in ["carry", "perch"]:
			cat.pick_up()
		if s[3] == "perch":
			cat.perch()
			cat._nuzzle = 99.0
		if s[2] == "sleep" and s[3] == "":   # her z's (1.0 spawnZ), three at different ages
			for i in 3:
				SleepZ.spawn(cat, cat.rig.head.global_position + Vector3(0, .12, 0), float(OS.get_environment("QA_ZS")) if OS.get_environment("QA_ZS") != "" else .65)
				await get_tree().create_timer(0.6).timeout
		if s[3] == "kittens":
			await get_tree().create_timer(5.0).timeout
		elif s[2] == "sleep" and s[3] == "":
			pass
		elif s[3] == "pet":
			await get_tree().create_timer(0.45).timeout   # the glows halfway up
		else:
			await get_tree().create_timer(1.3).timeout
		if s[3] in ["carry", "perch"]:
			player.global_position = inn.to_global(Vector3(.6, 0.05, 1.2))
			player.rotation.y = 0.0
			player.cam.rotation.x = minf(s[4].x, 0.0) if s[5] == Vector3.ZERO else 0.0
			player.cam.make_current()
			await get_tree().create_timer(1.5).timeout
			if s[5] != Vector3.ZERO:
				cam.make_current()
				cam.look_at_from_position(cat.to_global(s[4]), cat.to_global(s[5]))
				await get_tree().process_frame
		elif s[3] == "gift":   # from in front of her, whichever way she turned
			lamp.position = cat.to_global(Vector3(1.0, .7, .4)) - inn.global_position
			cam.make_current()
			cam.look_at_from_position(cat.to_global(Vector3(.85, .38, .35)), cat.to_global(Vector3(.2, .2 if s[2] == "stand" else .1, 0)))
			await get_tree().process_frame
		else:
			cam.make_current()
			cam.look_at_from_position(inn.to_global(cat.position + s[4]), inn.to_global(cat.position + s[5]))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[0]))
		print("saved ", s[0])
	get_tree().quit()
