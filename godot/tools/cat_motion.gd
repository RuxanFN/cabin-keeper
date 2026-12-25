extends Node
## Dev helper: `godot --path godot -- --inn --cat-motion <existing dir>` plays each of Biscuit's animations (and a kitten's) with
## her brain paused and saves a strip of frames per clip (`motion_<clip>_<view>_<n>.png`), side, rear, front three-quarter and face, then quits. Added by Cat._ready.
## Clip names after the directory play only those.
## For checking a new model in motion: joint gaps, clipping, legs through the floor.

var dir := ""
var cat: Node3D
var kit: CatRig
var kit_o: Node3D

## [name, pose, act, walking, speed, hop (true: hop_k runs 0..1), kitten mode ("" = Biscuit; walk, sleep, sit, groom)]
const CLIPS := [
	["walk", "stand", "", true, .6, false, ""],
	["trot", "stand", "", true, 1.2, false, ""],
	["gallop", "stand", "", true, 2.2, false, ""],
	["hop", "stand", "", false, 0.0, true, ""],
	["wake", "sleep", "wake", false, 0.0, false, ""],
	["groom", "sit", "groom", false, 0.0, false, ""],
	["knead", "stand", "knead", false, 0.0, false, ""],
	["stalk", "crouch", "stalk", false, 0.0, false, ""],
	["sit", "sit", "", false, 0.0, false, ""],
	["meow", "sit", "", false, 0.0, false, ""],
	["yawn", "sit", "yawn", false, 0.0, false, ""],
	["slowblink", "sit", "slowblink", false, 0.0, false, ""],
	["twitch", "sit", "", false, 0.0, false, ""],
	["startle", "crouch", "startle", false, 0.0, false, ""],
	["bat", "crouch", "bat", false, 0.0, false, ""],
	["loaf", "loaf", "", false, 0.0, false, ""],
	["sleep", "sleep", "", false, 0.0, false, ""],
	["kitwalk", "", "", true, 0.0, false, "walk"],
	["kitsit", "", "", false, 0.0, false, "sit"],
	["kitsleep", "", "", false, 0.0, false, "sleep"],
	["kitgroom", "", "", false, 0.0, false, "groom"],
]
const FRAMES := 8
const DURATIONS := {"wake": 3.0, "knead": 3.6, "groom": 4.0, "hop": .45, "twitch": .42}


func _ready() -> void:
	cat = get_parent()
	# The scratch settings may override the command line frame cap.
	var args := OS.get_cmdline_args()
	var cap := args.find("--max-fps")
	if cap >= 0 and cap + 1 < args.size():
		Engine.max_fps = maxi(1, args[cap + 1].to_int())
	var cam := Camera3D.new()
	cam.fov = 31
	cam.near = .03
	get_tree().root.add_child.call_deferred(cam)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 4.0
	lamp.light_energy = 1.1
	cat.get_parent().add_child.call_deferred(lamp)
	await get_tree().create_timer(4.0).timeout
	var inn: Node3D = cat.get_parent()
	# Keep the tutorial and HUD out of both views, including at low resolution.
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	cat.set_process(false)
	cat.set_physics_process(false)
	cat.kittens.visible = false
	cat.position = Vector3(.6, 0, .5)
	cat.rotation.y = 0.0
	cat.face = 0.0
	kit = CatRig.new("res://assets/models/kitten_tripo.glb")
	kit_o = Node3D.new()
	kit_o.scale = Vector3.ONE * .48
	kit_o.add_child(kit.root)
	inn.add_child(kit_o)
	kit_o.position = cat.position
	lamp.position = cat.position + Vector3(.4, 1.0, .9)
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = inn.to_global(Vector3(-1.2, 0.05, 2.5))
	var fill := OmniLight3D.new()
	fill.omni_range = 2.5
	fill.light_energy = .42
	inn.add_child(fill)
	fill.position = cat.position + Vector3(.9, .25, -.55)
	cam.make_current()
	var only := OS.get_cmdline_user_args().slice(OS.get_cmdline_user_args().find("--cat-motion") + 2)
	for c in CLIPS:
		if not only.is_empty() and not only.has(c[0]):
			continue
		var kitten: bool = c[6] != ""
		cat.visible = not kitten
		kit_o.visible = kitten
		cat.pose = c[1] if not kitten else "stand"
		if not kitten:
			cat.rig.p = CatRig.POSES[c[1]].duplicate()
			cat.rig.gait_w = 1.0 if c[3] else 0.0
		cat.act = c[2]
		cat.act_t = 0.0
		var duration: float = DURATIONS.get(c[0], 1.6)
		cat.act_d = duration
		cat.speed = c[4]
		cat.mood = "calm"
		var kp := {}
		var t := 0.0
		var dt := 1.0 / 60.0
		var shot := 0
		var size: float = .48 if kitten else 1.0
		var steps := roundi(duration * 60)
		var speed: float = .6 if kitten else c[4]
		var stride := roundi(60.0 / CatRig.stride_hz(speed)) if c[3] else steps
		# Settle the spring-driven tail before recording the first frame of a new pose.
		if not kitten:
			cat.act = ""
			cat.rig.ear_t = 60.0   # no chance flicks in the pictures
			for warmup in 45:
				cat.rig.animate(cat, dt, (warmup - 45) * dt, c[3], -1.0, 0.0, true)
			cat.act = c[2]
		for f in stride + 1:
			t = f * dt
			cat.act_t = t
			if c[0] == "twitch" and f == 0:
				cat.rig.twitch(1, true)
			cat.mouth_t = .6 - t if c[0] == "meow" else 0.0
			if kitten:
				kit.animate_kitten(kp, t * CatRig.stride_hz(.6), t, 0, c[6] == "walk", c[6] == "sleep", c[6] == "groom", 1.0, dt, .6)
			else:
				var hop_k: float = t / duration if c[5] else -1.0
				cat.rig.animate(cat, dt, t, c[3], hop_k, 0.0, true)
				if c[5]:
					cat.position.y = sin(t / duration * PI) * .35
			# Advance the rig at 60 Hz but only render the sampled frames.
			if f == roundi(float(shot * stride) / (FRAMES - 1)) and shot < FRAMES:
				for view in ["side", "back", "front", "face", "far"]:
					var tgt: Vector3 = inn.to_global(cat.position + Vector3(0, .25 * size, 0))
					var off := Vector3(0, .25, 2.0) if view == "side" else Vector3(-1.3, .8, 1.3)
					if view == "front":
						off = Vector3(1.66, .48, 1.0)
					if view == "far":
						off = Vector3(.5, .75, -1.6)
					if view == "face":   # her mouth, close up
						var h: Transform3D = (kit if kitten else cat.rig).head.global_transform
						tgt = h * Vector3(.12, .02, 0)
						off = h.basis * Vector3(.72, .04, .3)
						size = 1.0
					cam.look_at_from_position(tgt + off * size, tgt)
					size = .48 if kitten else 1.0
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(dir.path_join("motion_%s_%s_%d.png" % [c[0], view, shot]))
				shot += 1
		cat.position.y = 0.0
	print("cat motion saved")
	get_tree().quit()
