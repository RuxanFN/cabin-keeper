extends Node
## `--check` for port PR 19: the DECOR table (eight categories), buying a finish takes the coins and is saved, the inn's
## materials change (walls: a patterned copy, porch untouched), a preview changes and then undoes, a plant is picked up
## and set down and saved, a curtain draws shut, the paintings have their pictures. Called by main.gd; run() returns ""
## or why it failed. It puts the keeper's coins, finishes, plants and curtains back as it found them.

const COUNTS := {"walls": 7, "floor": 12, "furn": 5, "fabric": 5, "cab": 5, "top": 6, "soft": 5, "curt": 7}


## The parts of the held tools and the lantern that code looks up by name: grips, glow, the snow on the blade, the notebook's covers.
const TRIPO_PARTS := {
	"Item_axe": ["Wrap", "AxeHead", "AxeHandle"],
	"Item_lantern": ["LanternBail", "LanternBody", "LanternGlobe", "LanternFlameMesh"],
	"Item_shovel": ["ShovelBody", "ShovelFerrule", "ShovelYoke", "ShovelGripBar", "ShovelLoad"],
	"Item_journal": ["JournalL", "JournalR"],
}


func _tripo_items() -> String:
	for id in TRIPO_PARTS:
		var o := Hands.clone_item(id)
		if o == null:
			return "no model %s" % id
		var missing: Array = TRIPO_PARTS[id].filter(func(p: String) -> bool: return o.find_child(p + "*", true, false) == null)
		o.free()
		if missing:
			return "%s lost its parts %s" % [id, missing]
	var lamp := Hands.clone_item("Item_lantern")   # it comes lit, with the flame that moves, and can be put out
	var flame := lamp.find_child("LanternFlameMesh", true, false) as MeshInstance3D
	var lit := flame.visible and flame.material_override is ShaderMaterial
	Hands.glow_lantern(lamp, 0.0)
	var out := not flame.visible
	lamp.free()
	if not (lit and out):
		return "the lantern's flame: lit %s, goes out %s" % [lit, out]
	return ""


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var lost := _tripo_items()
	if lost == "":
		lost = _firebox(inn)
	if lost:
		return lost
	var g: Dictionary = GameState.g
	var was := {"coins": g.coins, "decor": g.decor.duplicate(true), "decoAt": g.decoAt.duplicate(true), "curtains": g.curtains.duplicate(), "learned": g.learned.duplicate(), "up": g.up.duplicate()}
	var mouse := Input.mouse_mode
	var fail: String = await _run(host, player, inn, g)
	g.coins = was.coins
	g.decor = was.decor
	g.decoAt = was.decoAt
	g.curtains = was.curtains
	g.learned = was.learned
	g.up = was.up
	inn.dress.refresh()
	var d: Decor = inn.get_node("Decor")
	d._carry = ""
	d.apply()
	d._place_plants()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	Input.mouse_mode = mouse
	GameState.ui_open = false
	return fail


## The firebox and the pot are lit from the flames, and not by the light that hangs out in the room.
func _firebox(inn: Node3D) -> String:
	var room := inn.get_node("Hearth") as OmniLight3D
	var bed := inn.get_node_or_null("HearthBed") as OmniLight3D
	if bed == null or bed.position.distance_to(Vector3(Fire.LOGS_X, 0.55, -2.68)) > 0.2:
		return "no light stands in the hearth's flames"
	for n in ["Cabin_firebox", "Item_cauldron"]:
		for m in InnDress.meshes(inn.get_node("Model/" + n)):
			if m.layers & room.light_cull_mask or not m.layers & bed.light_cull_mask:
				return "%s is lit from out in the room, not from the fire" % n
	return ""


func _shell_mat(inn: Node3D, mat_name: String) -> Material:
	for m in InnDress.meshes(inn.get_node("Model/Cabin_shell")):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i).resource_name == mat_name:
				return m.get_active_material(i)
	return null


## Every finish of every category, tried on: each colour it names is on a surface, and each surface shows it (colour, pattern
## and the clay's own maps), then the original look is back.
func _every_finish(d: Decor) -> String:
	if d.targets("walls").any(func(t): return t.std.albedo_texture == null):
		return "the log walls have no clay maps"
	for c in DecorData.DECOR:
		var ts := d.targets(c.key)
		if ts.is_empty():
			return "%s paints nothing" % c.key
		for o in c.opts + [c.opts[0]]:
			d.apply({"cat": c.key, "id": o.id})
			var cols: Dictionary = o.get("cols", {})
			for k: String in cols:
				if not ts.any(func(t): return k in [t.name, t.id + ":" + t.name]):
					return "%s.%s colours %s, which no surface wears" % [c.key, o.id, k]
			for t in ts:
				var hex = cols.get(t.id + ":" + t.name, cols.get(t.name))
				var want: Color = t.base if hex == null else Color.hex((int(hex) << 8) | 0xFF)
				var pat := int(DecorData.PATS[o.pat]) if o.has("pat") else 0
				for u in t.users:
					var m: Material = u[0].get_active_material(u[1])
					var sm := m as ShaderMaterial
					var got: Color = sm.get_shader_parameter("base_color" if t.cloth else "albedo") if sm else (m as StandardMaterial3D).albedo_color
					if not got.is_equal_approx(want) or (int(sm.get_shader_parameter("pat")) if sm else 0) != pat:
						return "%s.%s: %s on %s is %s, wanted %s with pattern %d" % [c.key, o.id, t.name, u[0].name, got, want, pat]
					var tone: Texture2D = sm.get_shader_parameter("tone") if sm else (m as StandardMaterial3D).albedo_texture
					if not t.std.uv1_triplanar and tone != t.std.albedo_texture:
						return "%s.%s: %s on %s lost its clay" % [c.key, o.id, t.name, u[0].name]
	d.apply()
	return ""


func _run(host: Node, player: Node3D, inn: Node3D, g: Dictionary) -> String:
	var d: Decor = inn.get_node("Decor")
	if DecorData.DECOR.size() != 8:
		return "the decor table has %d categories" % DecorData.DECOR.size()
	for c in DecorData.DECOR:
		if c.opts.size() != COUNTS[c.key] or c.opts[0].id != "ada" or int(c.opts[0].cost) != 0:
			return "category %s has %d finishes, or its first is not the free original" % [c.key, c.opts.size()]
	g.decor = {"own": {}, "sel": {}}
	g.decoAt = {}
	g.curtains = []
	g.coins = 0
	g.up["plants"] = 1   # the potted plants are a shop upgrade
	inn.dress.refresh()
	d.apply()
	var every := _every_finish(d)
	if every:
		return every
	var plain := _shell_mat(inn, "LogA")
	if plain == null or plain is ShaderMaterial:
		return "the log walls are not plain at the start (%s)" % plain
	var plain_col: Color = (plain as StandardMaterial3D).albedo_color
	# too dear: refused, nothing changes
	if d.pick("walls", "white") == "Whitewashed logs it is." or int(g.coins) != 0 or d.owned("walls", "white"):
		return "bought whitewash with no coins"
	# a preview shows the finish, and clearing it brings the original back
	d.apply({"cat": "walls", "id": "white"})
	var w := _shell_mat(inn, "LogA")
	if not (w is ShaderMaterial) or int(w.get_shader_parameter("pat")) != DecorData.PATS.wash:
		return "previewing whitewash did not put the wash shader on the logs (%s)" % w
	if g.decor.sel.has("walls"):
		return "a preview was kept"
	d.apply()
	if _shell_mat(inn, "LogA") is ShaderMaterial:
		return "the preview stayed after it was cleared"
	# buy it
	g.coins = 100
	if d.pick("walls", "white") != "Whitewashed logs it is." or int(g.coins) != 55 or not d.owned("walls", "white") or d.selected("walls") != "white":
		return "buying whitewash left %d coins, owned %s, selected %s" % [g.coins, d.owned("walls", "white"), d.selected("walls")]
	w = _shell_mat(inn, "LogA")
	if not (w is ShaderMaterial) or (w.get_shader_parameter("albedo") as Color).is_equal_approx(plain_col):
		return "the walls do not wear the whitewash"
	var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	if saved == null or saved.g.decor.sel.get("walls") != "white" or not saved.g.decor.own.has("walls.white") or int(saved.g.coins) != 55:
		return "the finish was not saved"
	# a plain colour finish (no pattern) tints the ordinary material; the porch keeps its own
	g.coins = 100
	d.pick("curt", "pine")
	for t in d.targets("curt"):
		if t.cloth and (t.cloth.get_shader_parameter("base_color") as Color).is_equal_approx(t.base):
			return "the curtains did not turn green (%s)" % t.name
	for m in InnDress.meshes(inn.get_node("Model/Cabin_porch")):
		for i in m.mesh.get_surface_count():
			if m.get_active_material(i) is ShaderMaterial:
				return "the porch was repainted too"
	# the floor: a flat tile pattern lies over every face
	g.coins = 100
	d.pick("floor", "tile")
	var fl := _shell_mat(inn, "Floor1")
	if not (fl is ShaderMaterial) or int(fl.get_shader_parameter("pat")) != DecorData.PATS.slab or fl.get_shader_parameter("is_floor") != 1.0:
		return "the floor is not the tile finish"
	# back to the original is free
	var coins := int(g.coins)
	d.pick("walls", "ada")
	if int(g.coins) != coins or _shell_mat(inn, "LogA") is ShaderMaterial:
		return "going back to the original cost coins or left the shader on"
	# the panel: opening it, choosing through it, closing it
	var screen := DecorScreen.new(inn)
	host.add_child(screen)
	var closed := [false]
	screen.open(func(): closed[0] = true)
	await get_tree().process_frame
	screen.set_tab("floor")
	screen.try_finish("birch")
	if int((_shell_mat(inn, "Floor1") as Material).get_shader_parameter("pat") if _shell_mat(inn, "Floor1") is ShaderMaterial else -1) != DecorData.PATS.grain:
		return "trying birch in the panel did not show it"
	screen.close()
	await get_tree().process_frame
	if not closed[0] or int(_shell_mat(inn, "Floor1").get_shader_parameter("pat")) != DecorData.PATS.slab or not g.learned.get("decorated", false):
		return "closing the panel did not drop the preview (or the lesson flag is not set)"
	GameState.ui_open = false   # the upgrade board that normally holds it open is not here
	# a plant moves and is saved
	g.learned["decoMoved"] = false
	var plant: Node3D = d.plant("Decor_plantTall")
	player.global_position = inn.to_global(Vector3(0.5, 0.1, 1.3))
	player.rotation.y = 0.0
	d.pick_up("Decor_plantTall")
	if d.carrying() != "Decor_plantTall" or plant.get_parent() != player.cam:
		return "the plant was not picked up (%s)" % d.carrying()
	var spot := inn.to_global(Vector3(-0.2, 0.0, 1.4))
	if not d.set_down_at(spot, 1.0) or d.carrying() != "":
		return "the plant was not set down"
	var at: Array = g.decoAt.get("Decor_plantTall", [])
	if at.size() != 4 or plant.get_parent() != inn.get_node("Model") or plant.global_position.distance_to(spot) > 0.01 or not g.learned.get("decoMoved", false):
		return "the plant stands at %s, saved %s" % [plant.global_position, at]
	saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	if saved == null or not saved.g.decoAt.has("Decor_plantTall"):
		return "the plant's place was not saved"
	d._place_plants()   # as a loaded game does
	if plant.global_position.distance_to(spot) > 0.01:
		return "the plant came back somewhere else after a reload"
	# a curtain draws shut and opens again
	if absf(d.curtain_scale(0) - Decor.OPEN_K) > 0.01:
		return "the curtains start at %.2f, not drawn back" % d.curtain_scale(0)
	d.toggle_curtain(0)
	await get_tree().create_timer(2.0).timeout
	if not g.curtains[0] or d.curtain_scale(0) < 0.9:
		return "the curtain did not draw shut (%.2f)" % d.curtain_scale(0)
	d.toggle_curtain(0)
	await get_tree().create_timer(2.0).timeout
	# looking at a curtain panel itself (not the glass between) offers it, and E draws it, then opens it again
	var panel: Node3D = d._curtains[0].l
	var aim: Vector3 = panel.to_global(Decor._local_box(panel).get_center())
	var mid: Vector3 = d._curtains[0].g.global_position
	var room: Vector3 = inn.global_position - mid
	room.y = 0.0
	var eye: Vector3 = aim + room.normalized() * 1.3
	var pc: Camera3D = player.cam
	player.global_position = eye - Vector3(0, pc.position.y, 0)
	player.rotation = Vector3(0, atan2(-(aim.x - eye.x), -(aim.z - eye.z)), 0)
	pc.rotation.x = 0.0
	pc.make_current()
	await get_tree().physics_frame
	player.global_position = eye - Vector3(0, pc.position.y, 0)
	for k in 2:
		player._pick_target()
		var tgt: Node = player._target
		var want := "E: open" if k == 1 else "E: close"
		if tgt == null or tgt.get_parent() != panel or tgt.label.call() != want:
			return "looking at the curtain panel offered %s ('%s'), not the panel's '%s'" % [tgt.get_path() if tgt else "nothing", tgt.label.call() if tgt else "", want]
		tgt.interact(player)
		if bool(g.curtains[0]) != (k == 0):
			return "E on the curtain panel left it %s" % g.curtains[0]
		await get_tree().create_timer(1.5).timeout
	# the paintings
	var painted := 0
	for n in inn.get_node("Model").get_children():
		if String(n.name).begins_with("Decor_frame"):
			var cv := n.find_child("DecorCanvas*", true, false) as MeshInstance3D
			if cv and cv.mesh.surface_get_material(0).albedo_texture:
				painted += 1
	if painted != 2:
		return "%d of the two paintings have a picture" % painted
	return await _car_paint(inn.get_node("Decor"), g)


## PR 147: the car's paint is one of Decor's categories (sold at the garage); picking a colour repaints the body's own copy of its material.
func _car_paint(d: Decor, g: Dictionary) -> String:
	var parked: Node3D = null
	if d.car() == null:   # the street's inn has no keeper's car: park one by it for this
		parked = load("res://scenes/drive_car.tscn").instantiate()
		d.inn.get_parent().add_child(parked)
		parked.global_position = d.inn.global_position + Vector3(6, 0.5, 6)
		await get_tree().process_frame
	var why := _car_paint_on(d, g)
	if parked:
		parked.free()
	return why


func _car_paint_on(d: Decor, g: Dictionary) -> String:
	for garage in [false, true]:   # the car's tabs are the mechanic's, not the inn's
		var screen := DecorScreen.new(d.inn)
		screen.garage = garage
		add_child(screen)
		screen.open(Callable())
		var tabs := screen._tabs.keys()
		screen.close()
		if tabs.has("car") != garage or tabs.has("walls") == garage:
			return "the %s panel has tabs %s" % ["garage" if garage else "Decorate", tabs]
	g.coins = 500
	var said := d.pick("car", "barn")
	if said != "Barn red it is.":
		return "picking the barn-red car paint said '%s'" % said
	var want := Color.hex((0xA23B2C << 8) | 0xFF)
	var hits := 0
	for mi in InnDress.meshes(d.car().get_node("Model")):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m and mi.mesh.surface_get_material(i) and mi.mesh.surface_get_material(i).resource_name == "CarPaintBlue":
				hits += 1 if m.albedo_color.is_equal_approx(want) else 0
	if hits < 3:   # the body, the hood and both doors
		return "barn-red paint reached only %d of the car's painted surfaces" % hits
	if d.view_of("car")[0].distance_to(d.car().global_position) > 8.0:
		return "the car paint's camera view is not by the car"
	d.pick("car", "ada")
	var tk := d.car().find_child("CarTrinkets", false, false) as CarTrinkets   # the dash trinket (car_trinkets.gd)
	if tk == null:
		return "the keeper's car has no dash trinkets node"
	for id in ["moose", "globe", "owl"]:
		said = d.pick("cardash", id)
		if tk.shown != id or not tk._items[id].visible:
			return "picking the %s for the dash said '%s' and shows '%s'" % [id, said, tk.shown]
	d.pick("cardash", "ada")
	if tk.shown != "ada" or tk._items.values().any(func(o): return o.visible):
		return "the bare dash still shows a trinket"
	return ""
