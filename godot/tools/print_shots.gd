extends Node
## Dev helper: `godot --path godot -- --inn --print-shots <dir>` saves every animal's tracks where the game itself lays them (AnimalTracks): the fox's
## and the hare's in the yard, the deer's over the lane, Biscuit's of night 7, the polar bear's and the reindeer's as they walk in. Each from your
## own height, from close by and straight down; on a clear night, in fog and by day. Then quits.

var dir := ""
var cam := Camera3D.new()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	GameState.n["day"] = 20.0
	NightClock.hold = 23.0
	await get_tree().create_timer(4.0).timeout
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		l.visible = l.layer <= 0
	(get_tree().get_first_node_in_group("player").hands as Hands).set_shown(false)
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()
	var lamp := OmniLight3D.new()   # the lantern in your hand
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 1.2
	lamp.omni_range = 7.0
	lamp.position = Vector3(0.35, -0.5, -0.5)
	lamp.shadow_enabled = true
	cam.add_child(lamp)
	var tr := SnowTrails.inst
	while not (tr._gather.is_empty() and tr._jobs.is_empty() and tr._task == -1):   # till it is known where the snow lies
		await get_tree().process_frame
	var t := AnimalTracks.inst()
	t.lay(LostCat.inst.steps())
	for v in get_parent().get_children():
		if v is Visitors:
			for who in ["polarbear", "reindeer"]:
				v.porch.spawn(who)
				Engine.time_scale = 4.0
				var t0 := Time.get_ticks_msec()
				while v.porch.v != null and v.porch.v.ph != "wait" and Time.get_ticks_msec() - t0 < 40000:
					await get_tree().process_frame
				Engine.time_scale = 1.0
				var k := "bear_" if who == "polarbear" else "reindeer_"
				print("WALK %s: %s" % [who, t._all.filter(func(e): return String(e.foot).begins_with(k)).map(func(e): return "%s %.2f,%.2f" % [e.foot.right(1), e.x, e.z])])
	for w in [["clear", "", 23.0], ["fog", "fog", 23.0], ["day", "", 12.0]]:
		GameState.n["event"] = w[1]
		NightClock.hold = w[2]
		lamp.visible = w[2] > 20.0
		await get_tree().create_timer(3.0).timeout
		for k in ["cat", "fox", "hare", "deer", "reindeer", "bear"]:
			var list := t._all.filter(func(e): return String(e.foot).begins_with(k + "_"))
			print("TRACKS %s %s: %d prints" % [w[0], k, list.size()])
			if list.size() < 12:
				continue
			var a: Vector3 = list[list.size() / 2].d.global_position
			var b: Vector3 = list[mini(list.size() / 2 + 7, list.size() - 1)].d.global_position
			var go := (b - a).normalized()
			var side := go.cross(Vector3.UP)
			await _snap("%s_%s_1_walk" % [k, w[0]], a - go * 1.4 + Vector3.UP * 1.62, a + go * 1.6)
			await _snap("%s_%s_2_near" % [k, w[0]], a + side * 0.55 + Vector3.UP * 0.55, a + go * 0.15)
			if k == "cat":   # what the decals cost where there are most of them
				var vp := get_viewport().get_viewport_rid()
				RenderingServer.viewport_set_measure_render_time(vp, true)
				for shown in [true, false, true, false]:
					t.visible = shown
					await get_tree().create_timer(0.5).timeout
					var ms := 0.0
					for i in 60:
						await RenderingServer.frame_post_draw
						ms += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 60.0
					print("TRACKS cost %s: %.2f ms with the prints %s" % [w[0], ms, "shown" if shown else "hidden"])
				t.visible = true
			if w[0] != "fog":
				await _snap("%s_%s_3_down" % [k, w[0]], a + go * 0.3 + Vector3.UP * 1.3 + side * 0.05, a + go * 0.3)
	get_tree().quit()


func _snap(name_: String, at: Vector3, look: Vector3) -> void:
	cam.look_at_from_position(at, look)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(name_ + ".jpg"), 0.92)
