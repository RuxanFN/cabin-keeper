extends Node
## Dev helper: `godot --path godot -- --inn --cat-film <existing dir> [clip...]` films Biscuit's animations with her brain paused, at 60
## frames a second whatever the PC manages: `<clip>_<frame>.jpg`, for ffmpeg to join (`ffmpeg -framerate 60 -i walk_%04d.jpg walk.mp4`).
## Added by Cat._ready. cat_motion.gd makes stills of the same.

var dir := ""
var cat: Cat

## [name, seconds, pose, act, when it starts, its length, speed (m/s), camera]
const CLIPS := [
	["walk", 3.2, "stand", "", 0.0, 0.0, .6, Vector3(.7, .4, 1.8)],
	["trot", 1.8, "stand", "", 0.0, 0.0, 1.2, Vector3(.7, .4, 1.8)],
	["gallop", 1.1, "stand", "", 0.0, 0.0, 2.2, Vector3(.5, .4, 2.0)],
	["hop", 1.6, "stand", "", 0.0, 0.0, 0.0, Vector3(.5, .4, 2.1)],
	["sit", 3.0, "sit", "", 0.0, 0.0, 0.0, Vector3(1.4, .4, 1.0)],
	["twitch", 3.0, "sit", "", 0.0, 0.0, 0.0, Vector3(1.0, .32, .45)],
	["groom", 4.6, "sit", "groom", .3, 4.0, 0.0, Vector3(1.4, .4, .8)],
	["lick", 3.4, "sit", "lick", .3, 2.8, 0.0, Vector3(.7, .4, 1.6)],
	["yawn", 2.4, "sit", "yawn", .4, 1.5, 0.0, Vector3(1.2, .35, .7)],
	["loaf", 3.0, "loaf", "", 0.0, 0.0, 0.0, Vector3(1.3, .4, 1.1)],
	["sleep", 3.5, "sleep", "", 0.0, 0.0, 0.0, Vector3(.45, .75, -1.4)],
	["wake", 4.4, "sleep", "wake", .8, 3.0, 0.0, Vector3(1.4, .5, .9)],
	["knead", 4.0, "stand", "knead", .2, 3.6, 0.0, Vector3(1.4, .4, 1.0)],
	["stalk", 1.9, "crouch", "stalk", .2, 1.6, 0.0, Vector3(1.1, .4, 1.3)],
	["bat", 2.0, "crouch", "bat", .3, 1.3, 0.0, Vector3(1.0, .4, 1.4)],
	["startle", 1.8, "crouch", "startle", .4, 1.1, 0.0, Vector3(1.0, .4, 1.4)],
]


func _ready() -> void:
	cat = get_parent()
	var cam := Camera3D.new()
	cam.fov = 31
	cam.near = .03
	get_tree().root.add_child.call_deferred(cam)
	await get_tree().create_timer(4.0).timeout
	var inn: Node3D = cat.get_parent()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var slot := int(OS.get_environment("QA_SLOT"))   # several runs at once: windows side by side, as Windows slows a covered one to a crawl
	get_window().position = DisplayServer.screen_get_position(get_window().current_screen) + Vector2i(20 + slot * 1000, 60)
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	cat.set_process(false)
	cat.set_physics_process(false)
	cat.kittens.visible = false
	(get_tree().get_first_node_in_group("player") as Node3D).global_position = inn.to_global(Vector3(-1.2, .05, 2.5))
	var kit := CatRig.new("res://assets/models/kitten_tripo.glb")
	var kit_o := Node3D.new()
	kit_o.scale = Vector3.ONE * .48
	kit_o.add_child(kit.root)
	inn.add_child(kit_o)
	kit_o.position = Vector3(1.02, 0, .5)
	kit_o.rotation.y = PI
	var kp := {}
	var lamps := []
	for l in [[4.0, 1.1, Vector3(.4, 1.0, .9)], [2.5, .42, Vector3(.9, .25, -.55)]]:
		var o := OmniLight3D.new()
		o.omni_range = l[0]
		o.light_energy = l[1]
		inn.add_child(o)
		lamps.append([o, l[2]])
	cam.make_current()
	var args := OS.get_cmdline_user_args()
	var only := args.slice(args.find("--cat-film") + 2)
	const DT := 1.0 / 60.0
	for c in CLIPS:
		if not only.is_empty() and not only.has(c[0]):
			continue
		var hop: bool = c[0] == "hop"
		var x0: float = (-.3 if c[6] > 2.0 else -.7) if c[6] > 0.0 else (.2 if hop else .6)
		cat.position = Vector3(x0, 0, .5)
		cat.rotation.y = 0.0
		cat.face = 0.0
		cat.mood = "scared" if c[0] == "startle" else "calm"
		cat.pose = c[2]
		cat.speed = c[6]
		cat.look_to = Vector3(1.02, .12, .5) if c[0] == "lick" else null
		kit_o.visible = c[0] == "lick"
		cat.rig.p = CatRig.POSES[c[2]].duplicate()
		cat.rig.gait_w = 1.0 if c[6] > 0.0 else 0.0
		cat.rig.ear_t = 60.0
		cat.act = ""
		for i in 60:   # the tail settles first
			cat.rig.animate(cat, DT, (i - 60) * DT, c[6] > 0.0, -1.0, 0.0, true)
		await get_tree().process_frame   # a frame for the new camera place
		for f in roundi(c[1] * 60.0):
			var t := f * DT
			var on: bool = c[3] != "" and t >= c[4] and t < c[4] + c[5]
			cat.act = c[3] if on else ""
			cat.act_t = t - c[4] if on else 0.0
			cat.act_d = maxf(c[5], .01)
			if c[0] == "wake" and t >= c[4] + c[5]:
				cat.pose = "sit"
			if c[0] == "twitch" and f in [30, 80, 130]:
				cat.rig.twitch(f / 50 % 2, f != 30)
			var hop_k := -1.0
			var land_k := 0.0
			if hop:
				hop_k = (t - .4) / .45 if t >= .4 and t < .85 else -1.0
				land_k = maxf(0.0, 1.0 - (t - .85) / .22) if t >= .85 else 0.0
				var k := clampf((t - .4) / .45, 0.0, 1.0)
				cat.position = Vector3(x0 + .7 * k, sin(k * PI) * .3, .5)
			else:
				cat.position.x = x0 + c[6] * t
			cat.rig.animate(cat, DT, t, c[6] > 0.0, hop_k, land_k, true)
			kit.animate_kitten(kp, 0.0, t, 0, false, false, false, 1.0, DT)
			for l in lamps:
				l[0].position = Vector3(cat.position.x, 0, .5) + l[1]
			var tgt: Vector3 = inn.to_global(Vector3(cat.position.x if c[6] > 0.0 else (.55 if hop else .6), .36 if c[0] == "twitch" else .24, .5))
			cam.look_at_from_position(tgt + c[7], tgt)
			if f == 0:
				await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(dir.path_join("%s_%04d.jpg" % [c[0], f]), .92)
	print("cat film saved")
	get_tree().quit()
