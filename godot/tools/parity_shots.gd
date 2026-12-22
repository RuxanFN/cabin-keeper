extends Node
## Dev helper: `godot --path godot --resolution 1280x720 -- --inn --parity <dir> [view names...]` renders tools/parity_views.json
## (the same views tools/parity_ref.mjs renders in 1.0) from a free camera at 1.0's 68 degree fov, then quits. Port PR 23.

var dir := ""
var only: Array = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var views: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/parity_views.json"))
	var cam := Camera3D.new()
	cam.fov = 68.0
	get_parent().add_child.call_deferred(cam)
	NightSky.cloud_hold = 0.3
	GameState.g["tutDone"] = true
	await get_tree().create_timer(25.0 if "--settled" in OS.get_cmdline_user_args() else 1.0).timeout   # `--settled`: with the road and town loaded in
	cam.make_current()
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.get("hands"):
		for c in pl.hands.get_children():   # 1.0 shots hide the mittens too
			if c is CanvasLayer:
				c.visible = false
	for v in views:
		if not only.is_empty() and not only.has(v.name):
			continue
		if v.has("upgrades"):   # a view of an upgrade prop (D: the sauna)
			for u in v.upgrades:
				GameState.g.up[u] = 1
			get_parent().get_node("Inn").dress.refresh()
		NightClock.hold = v.hour
		GameState.n["fire"] = 70.0
		GameState.n["doorOpen"] = bool(v.get("door", false))
		if v.has("event"):
			GameState.n["event"] = v.event
		var e: Array = v.eye
		var a: Array = v.at
		cam.look_at_from_position(Vector3(e[0], e[1], e[2]), Vector3(a[0], a[1], a[2]))
		await get_tree().create_timer(1.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(v.name + ".png"))
		print("saved ", v.name)
	NightClock.hold = -1.0
	get_tree().quit()
