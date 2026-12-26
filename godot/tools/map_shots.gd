extends Node
## Dev helper: `godot --path godot -- --inn --map-shots <dir>` records the tourist map unfolding and folding away (frames/, 30 a
## second), then saves it open on the porch, facing the hearth, with its back to the hearth and out in the yard, and with the pin
## up the road and in town. mountain_inn.gd adds it. Needs `dir` set before it enters the tree.

var dir := ""
var _n := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir + "/frames")
	get_tree().create_timer(4.0).timeout.connect(_go)


func _snap(name: String, w := 0) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if w > 0:
		im.resize(w, w * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
	im.save_png("%s/%s.png" % [dir, name])


## One frame of the film with the map at `k`: time stands still, so a slow picture skips nothing.
func _frame(m: TouristMap, k: float) -> void:
	m.k = k
	m._t += 1.0 / 30.0
	await get_tree().process_frame
	await _snap("frames/f%04d" % _n, 1120)
	_n += 1


## The first opening as it is played, no pictures: what pressing M costs, and the slowest frames against the usual one.
func _time(m: TouristMap) -> void:
	var idle := []
	for i in 60:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		idle.append((Time.get_ticks_usec() - t) / 1000.0)
	idle.sort()
	var t0 := Time.get_ticks_usec()
	m.open_map()
	var press := (Time.get_ticks_usec() - t0) / 1000.0
	var ms := []
	while m.k < 1.0:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		ms.append((Time.get_ticks_usec() - t) / 1000.0)
	var worst := ms.duplicate()
	worst.sort()
	worst.reverse()
	print("map timing: M took %.1f ms; usual frame %.1f ms; opening %d frames, first %.1f ms, slowest %s" % [press, idle[30], ms.size(), ms[0], worst.slice(0, 5).map(func(x): return snappedf(x, 0.1))])
	m.close()
	while m.k > 0.0:
		await get_tree().process_frame


func _go() -> void:
	var inn := get_parent().get_node("Inn") as Node3D
	var m := inn.get_node("TouristMap") as TouristMap
	var w = get_parent().get_node("World")
	while w.road == null or w.road.path.is_empty():
		await get_tree().process_frame
	GameState.g.hasMap = true
	await _time(m)
	await _time(m)   # and again, to tell a first-time cost from a busy machine
	m.open_map()
	Engine.time_scale = 0.0
	var secs := TouristMap.OPEN_SECS
	for i in int(secs * 30) + 1:
		await _frame(m, minf(1.0, i / (secs * 30.0)))
	for i in 45:
		await _frame(m, 1.0)
	m.open = false
	for i in int(TouristMap.SHUT_SECS * 30) + 1:
		await _frame(m, maxf(0.001, 1.0 - i / (TouristMap.SHUT_SECS * 30.0)))
	m.open = true
	m.k = 1.0
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.5).timeout
	await _snap("map_porch")
	var A := m.anchors()
	for at in [["lookout", w.road.to_global(w.road.lane_path[0])], ["town", w.road.global_transform * w.road.town_at * Vector3(64, 0, -21)]]:
		m.pin_uv = TouristMap.place(at[1], A)
		await get_tree().create_timer(0.2).timeout
		await _snap("map_pin_" + at[0])
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var fire := get_tree().current_scene.find_child("Hearth", true, false) as Node3D
	var mid := inn.global_position
	var away := Vector3(mid.x - fire.global_position.x, 0, mid.z - fire.global_position.z).normalized()
	for s in [["fire", fire.global_position + away * 2.2, -away], ["back_to_fire", fire.global_position + away * 2.2, away], ["yard", inn.to_global(Vector3(-2, 0, 14)), Vector3(0, 0, -1)]]:
		p.global_position = Vector3(s[1].x, p.global_position.y + 0.1, s[1].z)
		p.rotation.y = atan2(-s[2].x, -s[2].z)
		await get_tree().create_timer(1.5).timeout
		await _snap("map_" + s[0])
	get_tree().quit()
