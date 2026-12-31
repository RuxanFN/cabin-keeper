extends Node
## --inn --check (--only inn): M raises the map and unfolds it flat with both mittens on its edges, the pin stands on Home in the
## yard and on the right spots down the road and in town, and M folds it away again. run() returns "" or why it failed.


func run(host: Node, inn: Node3D) -> String:
	host.add_child(self)
	var had: bool = GameState.g.hasMap
	var keep := {"n": GameState.n, "open": GameState.ui_open, "mouse": Input.mouse_mode}
	GameState.n = GameState.fresh_night()
	GameState.ui_open = false
	var why := await _run(inn.get_node("TouristMap") as TouristMap)
	GameState.g.hasMap = had
	GameState.n = keep.n
	GameState.ui_open = keep.open
	Input.mouse_mode = keep.mouse
	queue_free()
	return why


func _press() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_M
	e.pressed = true
	Input.parse_input_event(e)


func _until(cond: Callable) -> bool:
	for i in 600:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _run(m: TouristMap) -> String:
	GameState.g.hasMap = false
	m.open_map()
	if m.open:
		return "the map opens before the keeper has taken one from the station"
	GameState.g.hasMap = true
	_press()
	if not await _until(func(): return m.open and m.k >= 1.0):
		return "M did not raise and unfold the map (open %s, k %.2f)" % [m.open, m.k]
	if not GameState.ui_open or not m.rig.visible or m._arms.size() != 2 or not m.pin.visible or m.hands.drop < 0.49:
		return "the map is up without its two mittens (%d), its pin (%s) or empty hands (%.2f)" % [m._arms.size(), m.pin.visible, m.hands.drop]
	var A := m.anchors()
	for a in A:   # standing on a known place, the pin is on it, unless another known place is as near
		var got := TouristMap.place(Vector3(a[0].x, 0, a[0].y), A)
		if got.distance_to(a[1]) > 0.03:
			return "standing at %s the pin is at %s on the map, not %s" % [a[0], got, a[1]]
	if A.size() < 60:
		return "only %d places are known on the map: the road and town are missing" % A.size()
	var road = get_tree().current_scene.get_node("World").road
	var last := -1.0
	for i in range(road.path.size() * 7 / 10, road.path.size(), 6):   # the last of the drive only ever goes toward town
		var x := TouristMap.place(road.to_global(road.path[i]), A).x
		if x < last - 0.01:
			return "driving to town the pin goes backward at road point %d (%.3f after %.3f)" % [i, x, last]
		last = x
	for k in m._data.lots:   # and at the mine, the carnival, the balloons and the syrup mill it stands on their pictures
		var at := MapSites.at(k)
		var uv := TouristMap.place(road.to_global(Vector3(at.x, 0, at.y)), A)
		if uv.distance_to(TouristMap._uv(m._data.lots[k])) > 0.03:
			return "at the %s the pin is at %s on the map" % [k, uv]
	_press()
	if not await _until(func(): return not m.open and m.k <= 0.0):
		return "M did not fold the map away (open %s, k %.2f)" % [m.open, m.k]
	if GameState.ui_open or m.rig.visible:
		return "the map is down but the game still thinks it is up"
	m.hands.set_shown(false)   # as at the wheel: no mittens to hold it, so it is a picture on the screen and nothing stops
	_press()
	if not await _until(func(): return m.card != null) or m.open or GameState.ui_open:
		return "M with the hands put away did not show the map on the screen (open %s, menu %s)" % [m.open, GameState.ui_open]
	if m.pin_uv.distance_to(TouristMap._uv(m._data.home)) > 0.1:
		return "the map on the screen has its pin at %s in the yard" % m.pin_uv
	_press()
	if not await _until(func(): return m.card == null):
		return "M did not take the map off the screen"
	m.hands.set_shown(true)
	m.open_map(true)   # off the stand: a look, and it is put away
	if not await _until(func(): return m.k >= 1.0) or not await _until(func(): return not m.open and m.k <= 0.0) or GameState.ui_open:
		return "the first map did not go away by itself (open %s, k %.2f)" % [m.open, m.k]
	return ""
