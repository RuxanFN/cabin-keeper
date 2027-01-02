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
	var road = get_tree().current_scene.get_node("World").road
	for at in [Vector3.ZERO, road.VALLEY, road.lane_path[-1], road.pass_path[-1], road.town_at * Vector3(64, 0, -21)]:   # the pin goes where the sheet says that spot is, and back
		var uv := TouristMap.place(Vector2(at.x, at.z))
		if not Rect2(0.02, 0.04, 0.96, 0.92).has_point(uv) or TouristMap.ground(uv).distance_to(Vector2(at.x, at.z)) > 0.5:
			return "%s in the valley is at %s on the map, and that is at %s" % [at, uv, TouristMap.ground(uv)]
	if m.locate().distance_to(TouristMap.place(Vector2.ZERO)) > 0.05:
		return "the pin is at %s in the yard" % m.locate()
	_press()
	if not await _until(func(): return not m.open and m.k <= 0.0):
		return "M did not fold the map away (open %s, k %.2f)" % [m.open, m.k]
	if GameState.ui_open or m.rig.visible:
		return "the map is down but the game still thinks it is up"
	m.hands.set_shown(false)   # as at the wheel: no mittens to hold it, so it is a picture on the screen and nothing stops
	_press()
	if not await _until(func(): return m.card != null) or m.open or GameState.ui_open:
		return "M with the hands put away did not show the map on the screen (open %s, menu %s)" % [m.open, GameState.ui_open]
	if m.pin_uv.distance_to(TouristMap.place(Vector2.ZERO)) > 0.05:
		return "the map on the screen has its pin at %s in the yard" % m.pin_uv
	_press()
	if not await _until(func(): return m.card == null):
		return "M did not take the map off the screen"
	var lost := _routes(road)
	lost = lost if lost != "" else await _plot(m)
	if lost != "":
		return lost
	m.hands.set_shown(true)
	m.open_map(true)   # off the stand: a look, and it is put away
	if not await _until(func(): return m.k >= 1.0) or not await _until(func(): return not m.open and m.k <= 0.0) or GameState.ui_open:
		return "the first map did not go away by itself (open %s, k %.2f)" % [m.open, m.k]
	return ""


## Every place on the map can be picked, has a way there from home and back, along the roads and no longer than it need be.
func _routes(road: Node3D) -> String:
	var map := DriveMap.of(get_tree())
	if map == null or map.places.size() < 30:
		return "the car's map knows only %d places" % (map.places.size() if map else 0)
	var home := Vector2(road.to_global(Vector3.ZERO).x, road.to_global(Vector3.ZERO).z)
	for i in 400:   # anywhere else on the sheet: a spot in the valley, and a way to it
		var got := map.pick(Vector2((i % 20 + 0.5) / 20.0, (i / 20 + 0.5) / 20.0))
		if not got.at.is_finite() or got.at.length() > 1500.0 or map.way(home, got.at).size() < 2 and got.at.distance_to(home) > 60.0:
			return "a click at %s on the map goes to %s" % [Vector2((i % 20 + 0.5) / 20.0, (i / 20 + 0.5) / 20.0), got]
	var shut := ShaderMaterial.new()   # at 1 AM every shop but the diner is dimmed; at noon none
	var hold := NightClock.hold
	var dim := []
	for h in [25.0, 12.0]:
		NightClock.hold = h
		TouristMap.show_shut(shut)
		dim.append(Array(shut.get_shader_parameter("shut")).count(1.0))
	NightClock.hold = hold
	if dim[0] != TouristMap.data().shops.size() - 1 or dim[1] != 0 or not TouristMap.data().shops.all(func(k): return TownFolk.CLERKS.has(k)) or TownPlaces.hours("diner", 25.0) != "open until 2 AM" or TownPlaces.hours("bakery", 25.0) != "closed until 5 AM" or TownPlaces.hours("gas", 25.0) != "always open" or TownPlaces.hours("church", 12.0) != "":
		return "the map dims %s shops at 1 AM and at noon" % [dim]
	for p in map.places:
		for uv in [p.uv, p.uv if DriveMap.label_of(p.name) == Vector2.INF else DriveMap.label_of(p.name)]:   # its picture, and its printed name
			if map.pick(uv).name != p.name:
				return "a click on %s picks %s" % [p.name, map.pick(uv)]
		for ends in [[home, p.at], [p.at, home]]:
			var way := map.way(ends[0], ends[1])
			if way.size() < 2 and p.name != "Home" or way[-1].distance_to(ends[1]) > 45.0:
				return "the way from %s to %s (%s) ends at %s" % [ends[0], ends[1], p.name, way[-1]]
			for i in range(2, way.size()):
				if way[i].distance_to(way[i - 1]) > DriveMap.REACH:
					return "the way to %s jumps %.0f m off the road" % [p.name, way[i].distance_to(way[i - 1])]
		if "--ways" in OS.get_cmdline_user_args():
			print("  way to %s: %.0f m, its end %.0f m from the door" % [p.name, DriveMap.length(map.way(home, p.at)), map.way(home, p.at)[-1].distance_to(p.at)])
	return ""


## The minimap's trees are the ones that stand there (Pines.tell): none more than were drawn, and none on a spot nobody planted. Without a screen
## a MultiMesh does not say where its trees are, so their number has to do.
func _trees() -> String:
	var planted := get_tree().get_nodes_in_group("planted")
	if planted.size() < 4:   # the yard's, the road's, the ski hill's, the sled run's
		return "only %d of the valley's woods are on the minimap" % planted.size()
	for n: Node3D in planted:
		var drawn := n.get_child_count()
		for mm: MultiMeshInstance3D in n.find_children("*", "MultiMeshInstance3D", false, false):
			drawn += mm.multimesh.instance_count
		var told: int = n.get_meta("trees").size()
		if told == 0 or told > drawn:
			return "%s: the minimap has %d trees and the world %d" % [n.name, told, drawn]
	return ""


## The minimap's hills are the valley's: every road lies on them at its own height, and the village's cliffs are there.
func _land(world: MinimapWorld) -> String:
	var road: Node3D = get_tree().current_scene.get_node("World").road
	for P in [road.path, road.lane_path, road.pass_path]:
		for p: Vector3 in P:
			var off := world.high(Vector2(p.x, p.z)) - p.y
			if absf(off) > 1.5:
				return "the minimap's ground is %.1f m off the road at %s: run tools/dump_ground.gd and blender/build_minimap_land.py again" % [off, p]
	var rock := 0
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", false, false):
		if m.material_override.shader.resource_path.ends_with("minimap_rock.gdshader"):
			rock += m.mesh.surface_get_array_index_len(0) / 3
	return "" if rock > 50000 else "only %d faces of rock on the minimap" % rock


## At the wheel: a click plants the flag and the same click takes it down, and the minimap shows, leads the way and ends the route at the door.
func _plot(m: TouristMap) -> String:
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	var map := DriveMap.of(get_tree())
	var diner: Dictionary = map.places.filter(func(p): return p.name == "Diner")[0]
	var mini := HudMinimap.new()
	add_child(mini)
	var was: Dictionary = GameState.g.route
	var at := car.global_transform
	var from := Vector2(at.origin.x, at.origin.z)
	car.driving = true   # no frame passes until it is put back
	m._show_card()
	m._under = map.pick(diner.uv)
	m._click()
	var set_: Dictionary = GameState.g.route
	mini.show_when(true, 0.1)
	var led := mini.way.size() > 50 and mini.words.text.begins_with("Diner  ")
	m._under = map.pick(diner.uv)
	m._click()
	var cleared: bool = GameState.g.route.is_empty()
	m._click()
	car.global_position = Vector3(map.way(from, diner.at)[-1].x, at.origin.y, map.way(from, diner.at)[-1].y)
	mini.show_when(true, 9.0)
	var there: bool = GameState.g.route.is_empty() and mini.words.text == ""
	mini.show_when(false, 0.1)
	var gone := not mini.visible
	car.global_transform = at
	m._drop_card()
	car.driving = false
	DriveMap.route_to("Police Station")
	var called: bool = GameState.g.route.get("name", "") == "Police Station"
	var errands := []   # getting in at home with nothing to cook, with a way of your own set, in town with the shopping done, and back home
	var larder: Dictionary = GameState.g.pantry
	var hour := NightClock.sky_hour()
	NightClock.set_hour(18.0)
	GameState.g.pantry = {}
	for own in ["", "Diner"]:
		GameState.g.route = {}
		if own != "":
			DriveMap.route_to(own)
		DriveMap.errand(car)
		errands.append(GameState.g.route.get("name", ""))
	GameState.g.route = {}
	GameState.n["shopped"] = true
	var shop: Dictionary = map.places.filter(func(p): return p.name == "Grocery")[0]
	car.global_position = Vector3(shop.at.x, at.origin.y, shop.at.y)
	DriveMap.errand(car)
	errands.append(GameState.g.route.get("name", ""))
	GameState.g.route = {}
	GameState.g.pantry = Pantry.FULL.duplicate()
	car.global_transform = at
	DriveMap.errand(car)
	errands.append(GameState.g.route.get("name", ""))
	GameState.g.pantry = larder
	NightClock.set_hour(hour)
	GameState.g.route = was
	mini.queue_free()
	await get_tree().process_frame
	var wrong := _trees()
	if wrong != "":
		return wrong
	var hud: HudMinimap = get_tree().get_first_node_in_group("hud_minimap")
	for i in 600:   # ready without anyone having driven: nothing pops in on the first drive
		if hud._full:
			break
		await get_tree().process_frame
	if not hud._full:
		return "the minimap was not ready before the drive"
	wrong = _land(hud.world)
	if wrong != "":
		return wrong
	var noon := MinimapWorld.light(13.0).get_luminance()
	if MinimapWorld.light(23.0).get_luminance() > noon * 0.5 or MinimapWorld.dark(13.0) > 0.0 or MinimapWorld.dark(23.0) < 1.0:
		return "night on the minimap should be dark with its lamps lit, and noon not"
	if set_.get("name", "") != "Diner" or not cleared:
		return "a click on the Diner set the route to %s, and a second one cleared it: %s" % [set_, cleared]
	if not led or not there or not gone:
		return "the minimap led the way: %s, ended it at the Diner: %s, went away: %s" % [led, there, gone]
	if not called or errands != ["Grocery", "Diner", "Home", ""]:
		return "the police on the map: %s; getting in set the ways %s" % [called, errands]
	return ""
