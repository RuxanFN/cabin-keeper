extends Node
## Dev helper: `godot --path godot -- --inn --cat-motion <existing dir>` plays each of Biscuit's animations (and a kitten's) with
## her brain paused and saves a strip of frames per clip (`motion_<clip>_<n>.png`), side and front, then quits. Added by Cat._ready.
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
	["wake", "sit", "wake", false, 0.0, false, ""],
	["groom", "sit", "groom", false, 0.0, false, ""],
	["knead", "stand", "knead", false, 0.0, false, ""],
	["stalk", "crouch", "stalk", false, 0.0, false, ""],
	["yawn", "sit", "yawn", false, 0.0, false, ""],
	["loaf", "loaf", "", false, 0.0, false, ""],
	["sleep", "sleep", "", false, 0.0, false, ""],
	["kitwalk", "", "", true, 0.0, false, "walk"],
	["kitsit", "", "", false, 0.0, false, "sit"],
	["kitsleep", "", "", false, 0.0, false, "sleep"],
	["kitgroom", "", "", false, 0.0, false, "groom"],
]
const FRAMES := 8
const LEN := 1.6   ## seconds per clip


func _ready() -> void:
	cat = get_parent()
	var cam := Camera3D.new()
	cam.fov = 40
	cam.near = .03
	get_tree().root.add_child.call_deferred(cam)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 4.0
	lamp.light_energy = 1.0
	cat.get_parent().add_child.call_deferred(lamp)
	await get_tree().create_timer(4.0).timeout
	var inn: Node3D = cat.get_parent()
	cat.set_process(false)
	cat.set_physics_process(false)
	cat.kittens.visible = false
	cat.position = Vector3(-.2, 0, -1.0)
	cat.rotation.y = 0.0
	cat.face = 0.0
	kit = CatRig.new("res://assets/models/kitten_tripo.glb")
	kit_o = Node3D.new()
	kit_o.scale = Vector3.ONE * .48
	kit_o.add_child(kit.root)
	inn.add_child(kit_o)
	kit_o.position = cat.position
	lamp.position = cat.position + Vector3(.8, 1.2, 1.0)
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = inn.to_global(Vector3(-1.2, 0.05, 2.5))
	cam.make_current()
	for c in CLIPS:
		var kitten: bool = c[6] != ""
		cat.visible = not kitten
		kit_o.visible = kitten
		cat.pose = c[1] if not kitten else "stand"
		if not kitten:
			cat.rig.p = CatRig.POSES[c[1]].duplicate()
			cat.rig.gait_w = 1.0 if c[3] else 0.0
		cat.act = c[2]
		cat.act_t = 0.0
		cat.act_d = LEN
		cat.speed = c[4]
		cat.mood = "calm"
		var kp := {}
		var t := 0.0
		var dt := 1.0 / 60.0
		var shot := 0
		var size: float = .48 if kitten else 1.0
		for f in int(LEN * 60) + 1:
			t += dt
			cat.act_t = t
			if kitten:
				kit.animate_kitten(kp, t * CatRig.stride_hz(.6), t, 0, c[6] == "walk", c[6] == "sleep", c[6] == "groom", 1.0, dt, .6)
			else:
				var hop_k: float = t / LEN if c[5] else -1.0
				cat.rig.animate(cat, dt, t, c[3], hop_k, 0.0, true)
				if c[5]:
					cat.position.y = sin(t / LEN * PI) * .35
			var every: int = maxi(2, roundi(60.0 / CatRig.stride_hz(c[4]) / (FRAMES - 1))) if c[3] else int(LEN * 60 / (FRAMES - 1))   # gaits: one stride
			if f % every == 0 and shot < FRAMES:
				for view in ["side", "back"]:
					var tgt: Vector3 = inn.to_global(cat.position + Vector3(0, .25 * size, 0))
					var off := Vector3(0, .25, 2.0) if view == "side" else Vector3(-1.3, .8, 1.3)
					cam.look_at_from_position(tgt + off * size, tgt)
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(dir.path_join("motion_%s_%s_%d.png" % [c[0], view, shot]))
				shot += 1
			else:
				await get_tree().process_frame
		cat.position.y = 0.0
	print("cat motion saved")
	get_tree().quit()
