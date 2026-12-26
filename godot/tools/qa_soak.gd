extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-soak <cycles>` plays inn -> Main menu -> Continue <cycles> times and prints the
## node, object, orphan, draw and memory counts after each trip, so growth between trips (leaks) shows. Added by MountainInn with the flag.
## It saves the game each trip: run it on a copy of your save. `--qa-new`: a New game each time instead of Continue, once the road and town are in.

var cycles := 5


func _ready() -> void:
	if Engine.has_meta("qa_soak"):   # every inn load adds one: only the first runs
		queue_free()
		return
	Engine.set_meta("qa_soak", true)
	var a := OS.get_cmdline_user_args()
	cycles = int(a[a.find("--qa-soak") + 1]) if a.find("--qa-soak") + 1 < a.size() else 5
	reparent.call_deferred(get_tree().root)   # outlive the scene changes
	run.call_deferred()


func _row(tag: String) -> void:
	print("SOAK %s %s nodes=%d objects=%d orphans=%d res=%d mem=%.0fMB vram=%.0fMB draws=%d fps=%d" % [Time.get_time_string_from_system(), tag,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_FPS)])


func _wait_scene(name_part: String, secs := 40.0) -> bool:
	var t := 0.0
	while t < secs:
		var cs := get_tree().current_scene
		if cs != null and String(cs.scene_file_path).contains(name_part) and cs.is_node_ready():
			return true
		await get_tree().create_timer(0.25, true, false, true).timeout
		t += 0.25
	return false


func _world_in() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000 and (LoadingScreen.covering or not get_tree().current_scene.get_node("World").settled()):
		await get_tree().process_frame


func run() -> void:
	await get_tree().create_timer(4.0).timeout
	await _world_in()
	_row("start")
	if cycles == 0:   # `--qa-soak 0`: stay in the inn at 4x speed for 150 s, guests and cars coming, counts every 15 s
		Engine.time_scale = 4.0
		for i in 10:
			await get_tree().create_timer(15.0, true, false, true).timeout
			_row("idle%d" % i)
		print("SOAK DONE")
		get_tree().quit()
		return
	for i in cycles:
		GameState.save_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		if not await _wait_scene("title"):
			print("SOAK FAIL: no title after trip ", i)
			get_tree().quit(1)
			return
		await get_tree().create_timer(2.0).timeout
		_row("title%d" % i)
		if OS.get_environment("SOAK_ORPHANS") != "":
			print("SOAK ORPHANS BEGIN %d" % i)
			print_orphan_nodes()
			print("SOAK ORPHANS END")
		if "--qa-new" in OS.get_cmdline_user_args():
			get_tree().current_scene._begin_new("f")
		else:
			get_tree().current_scene._on_start()
		if not await _wait_scene("mountain_inn", 60.0):
			print("SOAK FAIL: no inn after trip ", i)
			get_tree().quit(1)
			return
		await _world_in()
		await get_tree().create_timer(4.0).timeout
		_row("inn%d" % i)
	print("SOAK DONE")
	get_tree().quit()
