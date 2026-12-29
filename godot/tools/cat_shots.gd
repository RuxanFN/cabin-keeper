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
	["cat_catbed.png", Vector3(2.61, .125, -2.45), "sleep", "catbed", Vector3(.8, .55, .7), Vector3(0, .1, 0)],
	["cat_catbed_loaf.png", Vector3(2.61, .125, -2.45), "loaf", "catbed", Vector3(.8, .45, .7), Vector3(0, .15, 0)],
	["cat_catbed_top.png", Vector3(2.61, .125, -2.45), "loaf", "catbed", Vector3(-.35, .8, .1), Vector3(0, .1, 0)],
	["cat_catbed_sleep_top.png", Vector3(2.61, .125, -2.45), "sleep", "catbed", Vector3(-.35, .8, .1), Vector3(0, .1, 0)],
	["cat_spot_chest.png", "chest", "sleep", "", Vector3(-.35, .7, -1.2), Vector3(0, .05, 0)],   # a name: that sleeping spot of hers (Cat.spots)
	["cat_spot_chest_side.png", "chest", "sleep", "", Vector3(.9, .25, -.55), Vector3(0, .05, 0)],
	["cat_spot_pouf.png", "pouf", "sleep", "", Vector3(1.1, .6, .5), Vector3(0, .05, 0)],
	["cat_spot_pouf_side.png", "pouf", "sleep", "", Vector3(.8, .15, -.5), Vector3(0, .05, 0)],
	["cat_spot_sill.png", "sill", "sleep", "", Vector3(.5, .5, -1.1), Vector3(0, .05, 0)],
	["cat_spot_sill_side.png", "sill", "sleep", "", Vector3(.75, .15, -.6), Vector3(0, .05, 0)],
	["cat_spot_quilts.png", "quilts", "sleep", "", Vector3(-.5, .6, -1.0), Vector3(0, .05, 0)],
	["cat_spot_quilts_side.png", "quilts", "sleep", "", Vector3(-.8, .15, -.6), Vector3(0, .05, 0)],
	["cat_gift_mouth.png", Vector3(.6, 0, .5), "stand", "gift", Vector3(.75, .34, .40), Vector3(.15, .28, 0)],
	["cat_gift_down.png", Vector3(.6, 0, .5), "sit", "laid", Vector3(1.05, .5, .5), Vector3(.22, .12, 0)],
	["cat_dish.png", Vector3(-3.87, 1.01, .35), "sit", "dish", Vector3(.75, .5, .75), Vector3(.05, .08, .4)],
	["cat_dish_top.png", Vector3(-3.87, 1.01, .35), "sit", "dish", Vector3(.3, .42, .5), Vector3(.01, .02, .45)],
	["cat_shoulder.png", Vector3(.6, 0, .5), "loaf", "shoulder", Vector3(-.02, 0, 0), Vector3.ZERO],   # as carried: the pitch you look at
	["cat_shoulder_down.png", Vector3(.6, 0, .5), "loaf", "shoulder", Vector3(-.5, 0, 0), Vector3.ZERO],
	["cat_shoulder_front.png", Vector3(.6, 0, .5), "loaf", "shoulder", Vector3(1.1, .3, .5), Vector3(0, .15, 0)],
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
	for s in SHOTS:
		if OS.get_environment("CAT_ONLY") != "" and not s[0].contains(OS.get_environment("CAT_ONLY")):   # just some of them: CAT_ONLY=carried
			continue
		cat.carried = false
		cat.perched = false
		cat.set_process(true)
		cat.gifts.clear()
		cat.top_level = false
		cat.path = []
		cat.hop = {}
		cat.act = ""
		cat.following = false
		cat.timer = 999.0
		cat.dyn = {}
		if s[1] is String and s[1] == "quilts":
			GameState.g.up["quilts"] = 1
			inn.dress.refresh()
		cat.position = cat.spots()[s[1]].p if s[1] is String else s[1] if s[1] != Vector3.INF else cat.nook()
		cat.face = cat.spots()[s[1]].face if s[1] is String else Cat.BASKET_YAW if s[3] == "catbed" else .6   # in her basket she faces its opening, as in play (Cat.spots)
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
		lamp.visible = s[3] in ["bat", "fetch", "startle", "lick"] or not s[1] is String and s[1] == Vector3.INF
		lamp.position = cat.position + s[4] + Vector3(0, .6, 0)
		for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if lamp.visible or s[3] in ["carry", "shoulder"]:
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
		if s[3] in ["carry", "shoulder"]:
			player.cam.make_current()
			cat.pick_up()
		if s[3] == "shoulder":
			cat.perch()
		if s[3] in ["gift", "laid"]:
			cat.gifts.bring(Cat.FIND_LINES[1 if s[3] == "laid" else 7])
			cat.dyn = {"gift": true}
		if s[3] == "laid":
			cat.gifts.lay_down()
		if s[3] == "dish":
			GameState.g["catGifts"] = {}
			for k in CatGifts.KEPT:
				GameState.g.catGifts[k] = 1
			cat.gifts.show_dish()
		if s[2] == "sleep" and s[3] == "" and not s[1] is String:   # her z's (1.0 spawnZ), three at different ages
			for i in 3:
				SleepZ.spawn(cat, cat.rig.head.global_position + Vector3(0, .12, 0), float(OS.get_environment("QA_ZS")) if OS.get_environment("QA_ZS") != "" else .65)
				await get_tree().create_timer(0.6).timeout
		if s[3] == "kittens":
			await get_tree().create_timer(5.0).timeout
		elif s[2] == "sleep" and s[3] == "" and not s[1] is String:
			pass
		elif s[3] == "pet":
			await get_tree().create_timer(0.45).timeout   # the glows halfway up
		else:
			await get_tree().create_timer(1.3).timeout
		if s[3] in ["carry", "shoulder"]:
			player.global_position = inn.to_global(Vector3(.6, 0.05, 1.2))
			player.rotation.y = 0.0
			player.cam.rotation.x = minf(s[4].x, 0.0) if s[5] == Vector3.ZERO else 0.0
			player.cam.make_current()
			await get_tree().create_timer(1.5).timeout
			if s[5] != Vector3.ZERO:
				cat.set_process(cat.carried)   # off your shoulder with another camera in use
				cam.make_current()
				cam.look_at_from_position(cat.to_global(s[4]), cat.to_global(s[5]))
				await get_tree().process_frame
		else:
			cam.make_current()
			if s[3] in ["gift", "laid"]:   # in her own space, whichever way she has turned
				cam.look_at_from_position(cat.to_global(s[4]), cat.to_global(s[5]))
			else:
				cam.look_at_from_position(inn.to_global(cat.position + s[4]), inn.to_global(cat.position + s[5]))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[0]))
		print("saved ", s[0])
	get_tree().quit()
