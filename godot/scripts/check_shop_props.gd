class_name CheckShopProps
## `--inn --check` (world.gd, before the town's life): each store's clay props (blender/build_shop_props.py, `Props` in the
## shop's scene) are there in one draw with their map, and what stands on the floor has its hull and is off the walkable
## ground, so nobody's path runs through it. The all-clay stores (CLAY) have every part too. The places people use (doors, counters, clerks) are CheckTownLife.run's.
## Returns "" or why it failed. A hull on the walkable ground means a stale bake: `-- --inn --bake-town-nav`.

const STORES := ["Grocery", "Hardware", "Records", "Post", "Diner", "Cafe", "Bakery", "IceCream", "Gas"]
const EAST := ["Cinema", "Pets", "Police", "Fire", "Burger", "Pizza", "Doctor", "Music"]   ## the eight of the east side (blender/east_shops.py)
const CLAY := STORES + ["Church", "TownHall", "Arcade", "Library", "Clothing"] + EAST
const UNSIGNED := ["Post", "Church", "TownHall", "Library", "Police", "Fire", "Doctor"]   ## no painted sign yet (blender/clay_signs.py)
const NO_GLASS := ["Post", "Church", "Library", "Clothing", "Police", "Fire", "Burger", "Doctor"]   ## nothing of glass in there


static func run(town: Node3D) -> String:
	var nav := town.get_node("Nav") as TownNav
	var hulls := 0
	if ClayLook.dressed < 50:
		return "shop props: only %d clay surfaces have the close-up look (clay_look.gd)" % ClayLook.dressed
	var bad := {}   # every one at once: one fix pass after a rebake
	for s in STORES:
		var props := town.get_node_or_null(s + "/Props") as Node3D
		if props == null:
			return "shop props: none in %s" % s
		var ms := props.find_children("*", "MeshInstance3D", true, false)
		if ms.size() != 1 or ms[0].mesh.get_surface_count() != 1 or not String(ms[0].name).begins_with("NoCol"):
			return "shop props: %s should have one NoCol mesh of one surface, not %d meshes" % [s, ms.size()]
		var mat := ms[0].mesh.surface_get_material(0) as BaseMaterial3D
		if mat == null or mat.albedo_texture == null or mat.normal_texture == null:
			return "shop props: %s's have lost their colour or surface map" % s
	for s in CLAY:
		for body in town.get_node(s).find_children("Block_*", "StaticBody3D", true, false):   # the props' and what stands outside the clay shops
			if String(body.name).begins_with("Block_door"):
				continue
			hulls += 1
			for cs in body.find_children("*", "CollisionShape3D", true, false):
				var pts := Array((cs.shape as ConvexPolygonShape3D).points).map(func(p): return cs.global_transform * p)
				var foot: float = pts.map(func(p): return p.y).min()
				for p in pts:   # at the floor: a table's flat top gets a patch of its own that nothing leads to
					var near := nav.walk_point(Vector3(p.x, foot, p.z))
					if absf(near.y - foot) < 0.3 and Vector2(near.x - p.x, near.z - p.z).length() < 0.05:
						bad["%s's %s" % [s, body.name]] = true
	for s in CLAY:   # all clay: build_<shop>.py's outside (Clay) and build_<shop>_inside.py's room (Inside), over the bare shell's colliders
		var model := town.get_node(s + "/Model")
		var n: String = s.trim_prefix("Town")
		for part in ["Clay/NoCol%sOut", "Clay/ShopDoor/NoColDoor", "Inside/NoCol%sIn", "Inside/NoCol%sInGlow", "Inside/NoCol%sInGlass", "Inside/%sInside"]:
			var path: String = part.replace("%s", n)
			if model.get_node_or_null(path) == null and not (part.ends_with("Glass") and s in NO_GLASS):
				return "shop props: the %s has lost its %s" % [s, path]
		if model.find_child("*" + n + "Outside", true, false) == null or s != "IceCream" and model.get_node("Clay").find_children("NoCol*Glow", "MeshInstance3D").is_empty():   # The Scoop has no lamp of its own outside
			return "shop props: the %s has lost its lights or its walls' colliders" % s
		var sign := model.get_node_or_null("Clay/NoColSign") as MeshInstance3D
		if s not in UNSIGNED and (sign == null or (sign.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture == null):
			return "shop props: the %s has lost its painted sign" % s
	if town.get_node_or_null("Gas/Model/Garage/NoColGarageIn") == null:
		return "shop props: the gas station has lost its garage's inside"
	for bit in ["ClayBridge/NoColBridge", "ClayBridge/NoColBridgeGlow", "ClaySquare/NoColSquare", "ClaySquare/NoColSquareGlow", "ClayWaterside/NoColWaterside",
			"ClayWaterside/NoColWatersideGlow", "ClayYards/NoColYards", "ClayRiver/NoColRiver", "Woods/Litter1", "Woods/Litter2", "Woods/Litter3", "Inn/Model/Clay/NoColInn", "ForSale/Model/NoColForsale", "Welcome/Model/Clay/NoColWelcome"]:
		if town.get_node_or_null(bit) == null:
			return "shop props: the town has lost its %s" % bit
	for bit in ["ClaySquare/NoColSquare", "ClayWaterside/NoColWaterside", "ClayYards/NoColYards", "ClayRiver/NoColRiver"]:   # tools/import_blocks.gd
		if town.get_node(bit) is MeshInstance3D or town.get_node(bit).get_child_count() < 2:
			return "shop props: %s is one mesh again, drawn whole wherever you stand: its .import has lost import_blocks.gd" % bit
	for h in town.get_node("Houses").get_children():   # build_houses.py's, each over its shell, its front door on the hinge that swings
		var key := String(h.name)
		if h.get_node_or_null("NoCol" + key.capitalize().replace(" ", "")) == null and not (key.begins_with("lot") and h.find_child("NoColHouse*", false, false)):
			return "shop props: %s has lost its clay" % key
		if key.begins_with("house") or key.begins_with("lot"):
			var hinge := town.get_node("Buildings").find_child("Bld_" + key, true, false).find_child("HomeDoor*", false, false)
			if hinge.find_children("HomeLeafClay*", "MeshInstance3D", true, false).is_empty():
				return "shop props: %s has no clay front door on its hinge" % key
	if not bad.is_empty():
		return "shop props: on the walkable ground (rebake: --inn --bake-town-nav): " + ", ".join(bad.keys())
	if hulls < STORES.size():
		return "shop props: only %d hulls on the shops' floors" % hulls
	var fences := _fences(town)
	if fences != "":
		return fences
	print("shop props check ok: %d stores, %d things on their floors, all off the walkable ground" % [STORES.size(), hulls])
	return ""


## Every length of the yards' fences and walls (town_map.py HOUSE_YARDS closes them) stops you: a line across it at knee height hits something.
static func _fences(town: Node3D) -> String:
	var props: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layout.json")).props
	var space := town.get_world_3d().direct_space_state
	var n := 0
	for kind in ["picket", "picket3", "picket1", "rail", "drystone"]:
		for p: Array in props["Yard_" + kind]:   # Blender's x, y, z and yaw
			var at := Vector3(p[0], p[2] + 0.4, -p[1])
			var out := Vector3(sin(deg_to_rad(p[3])), 0, cos(deg_to_rad(p[3]))) * 0.4
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(town.to_global(at + out), town.to_global(at - out))).is_empty():
				return "fences: you can walk through the %s at %.1f, %.1f (rebake: --inn --bake-colliders)" % [kind, at.x, at.z]
			n += 1
	if n < 200:
		return "fences: only %d lengths in the town" % n
	return ""
