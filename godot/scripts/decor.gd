class_name Decor
extends Node3D
## 1.0 "Decorating the cabin" (port PR 19): the eight finish categories of `DecorData.DECOR` repaint their own copies of
## the inn's materials (the porch and the props keep theirs); a finish with a pattern swaps the copy for the
## decor.gdshader one, which draws it in the inn's space. Bought finishes are kept in `g.decor.own` ("walls.white"),
## the ones in use in `g.decor.sel`; `try_()` previews one without keeping it. Also the movable decor (`DECO_MOVE`: E picks
## up a potted plant, G sets it down on any level spot, saved in `g.decoAt`), the two painted landscapes
## (`paintLandscape`) and the curtains (E draws or opens one, `g.curtains[i]` true = shut). The panel is ui/decor_screen.gd.
## shortcut: a mesh surface is repainted by the first category that claims it, like 1.0's DECOR_OWNER; no per-instance scaling of patterns.

const SHADER := preload("res://shaders/decor.gdshader")
const CURTAIN := "res://shaders/curtain.gdshader"   ## what CurtainStir puts on the panels
const CARRY_AT := Vector3(0.32, -0.62, -0.85)   ## where a carried plant rides on the camera, as 1.0
const PLANTS := {"Decor_plantTall": "the rubber plant", "Decor_plantSmall": "the pothos",
	"Crystal_lamp": "the crystal lamp", "Crystal_geode": "the geode", "Crystal_cluster": "the crystal cluster"}   ## the last three once the gem trader has set them (crystal_mine.gd)
const CRYSTAL_HOME := {"Crystal_lamp": Vector3(-0.3, 0.0, 2.6), "Crystal_geode": Vector3(-0.75, 0.0, 2.6), "Crystal_cluster": Vector3(-0.75, 0.0, 2.15)}   ## m, in the model
const OPEN_K := 0.34   ## a curtain panel's width when drawn back
## The keeper's car, sold by the mechanic (garage.gd) and not in the inn's Decorate: its paint and its cream trim (sides and wheels). Plain colours only, as the
## pattern shader draws in the inn's space. `car: true` marks them; their `view` is car-local (the car faces -Z).
const PAINT_CATS := [
	{"key": "car", "name": "Paint", "car": true, "view": [[2.1, 1.8, 3.0], [0.8, 0.7, -0.5]], "mats": "^CarPaintBlue$", "opts": [
		{"id": "ada", "name": "Valley blue", "cost": 0, "desc": "The colour she came in."},
		{"id": "mustard", "name": "Mustard", "cost": 40, "desc": "Warm yellow, easy to spot in the snow.", "cols": {"CarPaintBlue": 0xC9962E}},
		{"id": "barn", "name": "Barn red", "cost": 40, "desc": "Like the old barns down the valley.", "cols": {"CarPaintBlue": 0xA23B2C}},
		{"id": "spruce", "name": "Spruce green", "cost": 40, "desc": "Deep green, at home under the pines.", "cols": {"CarPaintBlue": 0x3D5E46}},
		{"id": "fjord", "name": "Fjord blue", "cost": 45, "desc": "Deep and cold, like the lake in January.", "cols": {"CarPaintBlue": 0x2F5573}},
		{"id": "cream", "name": "Buttermilk", "cost": 35, "desc": "Soft cream all over.", "cols": {"CarPaintBlue": 0xE4D6B4}},
		{"id": "plum", "name": "Sugarplum", "cost": 50, "desc": "A dusky purple for the brave.", "cols": {"CarPaintBlue": 0x6C3B54}},
	]},
	{"key": "cartrim", "name": "Trim", "car": true, "view": [[2.3, 1.5, 2.3], [0.7, 0.7, -0.7]], "mats": "^(CarBandCream|CarWheelCream)$", "opts": [
		{"id": "ada", "name": "Cream", "cost": 0, "desc": "Cream sides, cream wheels."},
		{"id": "snow", "name": "Snow white", "cost": 20, "desc": "Bright as fresh snow.", "cols": {"CarBandCream": 0xF7F6F0, "CarWheelCream": 0xF2F1EA}},
		{"id": "coal", "name": "Coal black", "cost": 25, "desc": "Smart and dark.", "cols": {"CarBandCream": 0x2C2A2A, "CarWheelCream": 0x34312F}},
		{"id": "rust", "name": "Rust red", "cost": 25, "desc": "Warm red-brown.", "cols": {"CarBandCream": 0x8E4B32, "CarWheelCream": 0x96513A}},
		{"id": "sage", "name": "Sage", "cost": 25, "desc": "A quiet grey-green.", "cols": {"CarBandCream": 0xA9B79A, "CarWheelCream": 0xA2B094}},
	]},
	# a trinket on the dash top (car_trinkets.gd shows it; no materials to repaint), seen from the driver's seat
	{"key": "cardash", "name": "Dash", "car": true, "view": [[-0.36, 1.27, 0.36], [0.16, 1.05, -0.36]], "mats": "^TrinketNone$", "opts": [
		{"id": "ada", "name": "Bare dash", "cost": 0, "desc": "Just the leather and the road ahead."},
		{"id": "moose", "name": "Moose bobblehead", "cost": 30, "desc": "Carved and painted, in a red scarf. Nods at every bump."},
		{"id": "globe", "name": "Snow globe", "cost": 35, "desc": "A tiny cabin in a tiny storm. A pothole stirs the snow."},
		{"id": "owl", "name": "Carved owl", "cost": 25, "desc": "Whittled from pine on a birch-log slice. Keeps watch."},
	]},
]


## Every category: the inn's eight, then the car's.
static func cats() -> Array:
	return DecorData.DECOR + PAINT_CATS


func car() -> VehicleBody3D:
	return get_tree().get_first_node_in_group("player_car") as VehicleBody3D


## A category's camera view [from, at] in the world: the inn's own, or the car's for the car's categories.
func view_of(cat: String) -> Array:
	var c := category(cat)
	var v: Array = c.view
	var frame: Node3D = car() if c.get("car", false) and car() else inn
	return [frame.to_global(Vector3(v[0][0], v[0][1], v[0][2])), frame.to_global(Vector3(v[1][0], v[1][1], v[1][2]))]

var inn: Node3D
var model: Node3D
var _targets := {}       ## category key -> [{std, sh, cloth, base, name, id, users: [[MeshInstance3D, surface]]}]
var _ours := {}          ## every copy we made, so a second category never takes one
var _curtains: Array = []   ## [{g: group, l, r, k}]
var _plants := {}        ## key -> Node3D
var _carry := ""         ## the plant in the keeper's arms
var _args := OS.get_cmdline_user_args()


func _init(p_inn: Node3D = null) -> void:
	inn = p_inn
	name = "Decor"


func _ready() -> void:
	add_to_group("decor")
	model = inn.get_node("Model")
	_find_curtains()
	show_crystals()
	GameState.dawn.connect(func(): _carry = ""; _place_plants())
	if "--decorated" in _args:   # screenshots: a finished look, not saved
		GameState.g.decor = {"own": {}, "sel": {"walls": "white", "floor": "check", "furn": "sage", "fabric": "plaid", "cab": "blue", "top": "cherry", "soft": "pine", "curt": "saffron"}}
		for i in 3:
			GameState.g.curtains.append(false)
		GameState.g.decoAt["Decor_plantTall"] = [-0.2, 0.0, 1.4, 1.0]   # moved off its corner, for the shot
		_apply_all_owned()
	apply()
	if "--decorated" in _args and "--shots" in _args and "--finishes" not in _args:   # the panel open for the last shot
		get_tree().create_timer(9.0).timeout.connect(func():
			var screen := DecorScreen.new(inn)
			get_parent().get_parent().add_child(screen)
			screen.cat = "floor"
			screen.open(Callable()))


## `-- --shots <dir> --decorated --all-up`: the finished look from every category's own view, then the panel.
## With `--finishes` instead: every finish there is, one shot each, named category_finish.
static func shots() -> Array:
	var out: Array = []
	var t := 2.5
	if "--finishes" in OS.get_cmdline_user_args():
		for c in DecorData.DECOR:
			for o in c.opts:
				var wear := func(): (Engine.get_main_loop() as SceneTree).get_first_node_in_group("decor").apply({"cat": c.key, "id": o.id})
				out.append(["%s_%s.png" % [c.key, o.id], Vector3(c.view[0][0], c.view[0][1], c.view[0][2]), Vector3(c.view[1][0], c.view[1][1], c.view[1][2]), t, wear])
				t += 0.3
		return out
	for c in DecorData.DECOR:
		out.append(["decor_%s.png" % c.key, Vector3(c.view[0][0], c.view[0][1], c.view[0][2]), Vector3(c.view[1][0], c.view[1][1], c.view[1][2]), t])
		t += 0.4
	out.append(["decor_lake.png", Vector3(1.4, 1.6, 0.3), Vector3(3.95, 1.75, -0.88), t])
	out.append(["decor_plant.png", Vector3(1.6, 1.6, 1.3), Vector3(-0.2, 0.5, 1.4), t + 0.4])
	out.append(["decor_panel.png", Vector3(2.2, 2.35, 2.5), Vector3(-0.6, 0.0, -0.7), 9.8])
	return out


func _apply_all_owned() -> void:
	for c in cats():
		for o in c.opts:
			GameState.g.decor.own[c.key + "." + o.id] = 1


func _process(dt: float) -> void:
	for i in _curtains.size():
		var c: Dictionary = _curtains[i]
		var want := 1.0 if _shut(i) else OPEN_K
		if is_equal_approx(c.k, want):
			continue
		c.k = want if c.k < 0.0 else lerpf(c.k, want, minf(1.0, dt * 3.5))
		if absf(c.k - want) < 0.002:
			c.k = want
		for tie: Node3D in c.ties:
			tie.visible = c.k < OPEN_K + 0.08
		for p in [c.l, c.r]:
			if p:
				p.scale.x = c.k
				p.set_instance_shader_parameter("tied", clampf((1.0 - c.k) / (1.0 - OPEN_K), 0.0, 1.0))


# --- finishes ---------------------------------------------------------------------------------------------------

func category(key: String) -> Dictionary:
	for c in cats():
		if c.key == key:
			return c
	return {}


func option(cat: String, id: String) -> Dictionary:
	var c := category(cat)
	for o in c.get("opts", []):
		if o.id == id:
			return o
	return {}


func state() -> Dictionary:
	var g: Dictionary = GameState.g
	if not g.get("decor") is Dictionary:
		g.decor = {}
	for k in ["own", "sel"]:
		if not g.decor.get(k) is Dictionary:
			g.decor[k] = {}
	var d: Dictionary = g.decor
	if d.sel.has("soft") and not d.sel.has("curt"):   # a save from before curtains had their own category keeps their colour
		d.sel.curt = d.sel.soft
		if d.sel.soft != "ada":
			d.own["curt." + d.sel.soft] = 1
	return d


func selected(cat: String) -> String:
	return state().sel.get(cat, "ada")


func owned(cat: String, id: String) -> bool:
	return id == "ada" or state().own.has(cat + "." + id)


## 1.0 decorPick: take the coins and use the finish, or use one already bought. "" when done, otherwise why not.
func pick(cat: String, id: String) -> String:
	var o := option(cat, id)
	if o.is_empty():
		return "There is no such finish."
	var d: Dictionary = state()
	if not owned(cat, id):
		if int(GameState.g.coins) < int(o.cost):
			return "Not enough coins for " + String(o.name).to_lower() + " yet."
		GameState.g.coins = int(GameState.g.coins) - int(o.cost)
		d.own[cat + "." + id] = 1
	d.sel[cat] = id
	apply()
	GameState.save_game()
	return o.name + " it is."


## Paint the cabin: the chosen finish of each category, or `preview` ({cat, id}) to look at one without keeping it.
func apply(preview := {}) -> void:
	var sel: Dictionary = state().sel
	for c in cats():
		var id: String = preview.id if preview.get("cat", "") == c.key else sel.get(c.key, "ada")
		var o := option(c.key, id)
		if o.is_empty():
			o = c.opts[0]
		for t in targets(c.key):
			var cols: Dictionary = o.get("cols", {})
			var key: String = t.id + ":" + t.name
			var hex = cols.get(key, cols.get(t.name))
			var col: Color = t.base if hex == null else Color.hex((int(hex) << 8) | 0xFF)
			if t.cloth:   # a curtain panel keeps the shader it sways with, and wears the finish in it
				t.cloth.set_shader_parameter("base_color", col)
				t.cloth.set_shader_parameter("pat", int(DecorData.PATS[o.pat]) if o.has("pat") else 0)
				t.cloth.set_shader_parameter("amt", float(o.get("amt", 0.0)))
				t.cloth.set_shader_parameter("sec", Color.hex((int(o.get("sec", 0)) << 8) | 0xFF))
				continue
			t.std.albedo_color = col
			if o.has("pat"):
				var sh: ShaderMaterial = t.sh
				sh.set_shader_parameter("albedo", col)
				sh.set_shader_parameter("pat", int(DecorData.PATS[o.pat]))
				sh.set_shader_parameter("amt", float(o.get("amt", 0.0)))
				sh.set_shader_parameter("sec", Color.hex((int(o.get("sec", 0)) << 8) | 0xFF))
				sh.set_shader_parameter("is_floor", 1.0 if c.key == "floor" else 0.0)
				sh.set_shader_parameter("origin", inn.global_position)
			for u in t.users:
				u[0].set_surface_override_material(u[1], t.sh if o.has("pat") else t.std)
		if c.key == "cardash":
			get_tree().call_group("car_trinkets", "show_id", o.id)
	if is_inside_tree():
		get_tree().call_group("static_batch", "look_all")   # a pattern is another material: those pieces go back to their own meshes now


## A paint chip for the panel: the finish's main colours.
func chip(cat: String, o: Dictionary) -> Array[Color]:
	var seen := {}
	var out: Array[Color] = []
	for t in targets(cat):
		var cols: Dictionary = o.get("cols", {})
		var hex = cols.get(t.id + ":" + t.name, cols.get(t.name))
		var col: Color = t.base if hex == null else Color.hex((int(hex) << 8) | 0xFF)
		if not seen.has(col):
			seen[col] = true
			out.append(col)
	if o.has("sec") and o.get("pat", "") != "grain":
		out.append(Color.hex((int(o.sec) << 8) | 0xFF))
	if out.is_empty():
		out.append(Color("8A5A36"))
	return out.slice(0, 4)


## 1.0 decorTargets: this category's own copies of the materials it repaints, found once.
func targets(key: String) -> Array:
	if _targets.has(key) and _targets[key].all(func(t): return t.users.all(func(u): return is_instance_valid(u[0]))):
		return _targets[key]
	_targets.erase(key)   # a car that drove off (or was freed) leaves its category to be found again
	if category(key).get("car", false) and car() == null:
		return []   # not cached: the car may come into its group after the inn (CarParts asks for apply() again)
	var list: Array = []
	_targets[key] = list
	var rx := RegEx.create_from_string(category(key).mats)
	var copies := {}
	var grab := func(root: Node, only := "") -> void:
		for m in InnDress.meshes(root):
			for i in m.mesh.get_surface_count():
				var cloth := m.get_active_material(i) as ShaderMaterial
				if cloth and cloth.shader.resource_path != CURTAIN:
					cloth = null
				var base := (m.mesh.surface_get_material(i) if cloth else m.get_active_material(i)) as StandardMaterial3D
				if base == null or _ours.has(base) or not rx.search(base.resource_name):
					continue
				if only != "" and base.resource_name != only:
					continue
				if not copies.has(base):
					var std := base.duplicate() as StandardMaterial3D
					var sh := ShaderMaterial.new()
					sh.shader = SHADER
					sh.set_shader_parameter("rough", base.roughness)
					sh.set_shader_parameter("metal", base.metallic)
					if not base.uv1_triplanar:   # the clay's own maps
						sh.set_shader_parameter("tone", base.albedo_texture)
						sh.set_shader_parameter("relief", base.normal_texture)
					_ours[std] = true
					_ours[sh] = true
					var id := "seat_arm" if m.get_parent() == model.get_node_or_null("Item_armchair") or _under(m, "Item_armchair") else ""
					copies[base] = {"std": std, "sh": sh, "cloth": cloth, "base": base.albedo_color, "name": base.resource_name, "id": id, "users": []}
					list.append(copies[base])
				copies[base].users.append([m, i])
	var shell := model.get_node("Cabin_shell")
	var furn: Array[Node] = []
	for n in model.get_children():
		var nm := String(n.name)
		if nm.begins_with("Item_bed") or nm.begins_with("Item_cot") or nm.begins_with("Item_chair") or nm.begins_with("Item_bench") \
				or nm.begins_with("Item_armchair") or nm.begins_with("Item_rocker"):
			furn.append(n)
	match key:
		"walls", "floor":
			grab.call(shell)
		"furn":
			for n in furn:
				grab.call(n)
			grab.call(model.get_node("Item_table"), "WoodDark")
		"fabric":
			for n in furn:
				grab.call(n)
		"cab":
			grab.call(model.get_node("Item_shelf"))
			grab.call(model.get_node("In_counter"))
		"top":
			grab.call(model.get_node("Item_shelf"))
			grab.call(model.get_node("In_counter"))
			grab.call(model.get_node("Item_table"))
		"car", "cartrim":
			grab.call(car().get_node("Model"))
		"soft", "curt":
			for n in model.get_children():
				if n != shell:
					grab.call(n)
	return list


func _under(n: Node, parent_name: String) -> bool:
	var p := n.get_parent()
	while p and p != model:
		if String(p.name) == parent_name:
			return true
		p = p.get_parent()
	return false


# --- curtains ---------------------------------------------------------------------------------------------------

func _shut(i: int) -> bool:
	var a: Array = GameState.g.get("curtains", [])
	return i < a.size() and bool(a[i])


func _find_curtains() -> void:
	for i in 3:
		var g := model.get_node_or_null("Curtains%d" % i) as Node3D
		if g == null:
			continue
		_curtains.append({"g": g, "l": g.find_child("CurtL", true, false), "r": g.find_child("CurtR", true, false), "ties": [g.find_child("TieL", true, false), g.find_child("TieR", true, false)], "k": -1.0})
		var u := Usable.new()
		u.position = Vector3(0, -0.7, 0.0)
		u.radius = 2.6
		u.pick_radius = 0.8
		u.label = func(): return ("E: open the curtains" if _shut(i) else "E: draw the curtains") if _aimed(u) else ""
		u.used.connect(func(_p): toggle_curtain(i))
		g.add_child(u)
		for side in [_curtains[-1].l, _curtains[-1].r]:   # and on each panel itself: looking at the cloth works, not only the glass
			if side == null:
				continue
			var su := Usable.new()
			su.position = _local_box(side).get_center()   # a child of the panel, so it follows it as it gathers and spreads
			su.radius = 2.6
			su.pick_radius = 0.5
			su.label = func(): return ("E: open the curtains" if _shut(i) else "E: draw the curtains") if _ray_on(side) else ""
			su.used.connect(func(_p): toggle_curtain(i))
			side.add_child(su)


## Like 1.0's look ray: only offered while the crosshair is on it, so a curtain never outbids the chair beside you.
func _aimed(u: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or GameState.ui_open:
		return false
	var rel: Vector3 = u.global_position - cam.global_position
	return rel.normalized().dot(-cam.global_basis.z) > 0.975


## The panel's mesh bounds in its own space.
static func _local_box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for mi in meshes:
		var rel := Transform3D.IDENTITY if mi == n else Hands._rel(mi as Node3D, n)
		var bb: AABB = rel * (mi as MeshInstance3D).get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## Is the crosshair on this panel (the look ray through its bounds)?
func _ray_on(n: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or GameState.ui_open or not n.is_visible_in_tree():
		return false
	var inv := n.global_transform.affine_inverse()
	var from: Vector3 = inv * cam.global_position
	var to: Vector3 = inv * (cam.global_position - cam.global_basis.z * 3.0)
	if not _boxes.has(n):
		_boxes[n] = _local_box(n).grow(0.03)
	return (_boxes[n] as AABB).intersects_segment(from, to) != null


var _boxes := {}   ## panel -> its bounds, measured once


func toggle_curtain(i: int) -> void:
	var a: Array = GameState.g.get("curtains", [])
	while a.size() <= i:
		a.append(false)
	a[i] = not bool(a[i])
	Sfx.play("page_up")   # 1.0 SFX.page: the curtain rustles
	GameState.g.curtains = a
	GameState.save_game()


func curtain_scale(i: int) -> float:
	return _curtains[i].l.scale.x


# --- movable plants ---------------------------------------------------------------------------------------------

## What the gem trader has set for you joins the plants (GemData.DECOR); called again when one is made.
func show_crystals() -> void:
	for k: String in GemData.DECOR:
		if not GameState.g.get("crystalDecor", {}).get(k, false) or model.has_node(k):
			continue
		var n := load("res://scripts/crystal_look.gd").trinket(k) as Node3D
		n.name = k
		n.position = CRYSTAL_HOME[k]
		model.add_child(n)
	_find_plants()


func _find_plants() -> void:
	for n in PLANTS:
		if _plants.has(n):
			continue
		var p := model.get_node_or_null(n) as Node3D
		if p == null:
			continue
		_plants[n] = p
		p.set_meta("home", p.transform)
		var u := Usable.new()
		u.position = Vector3(0, 0.5, 0)
		u.radius = 2.2
		u.pick_radius = 0.6
		u.pick_height = 0.3
		u.label = func(): return _plant_label(n) if _aimed(u) else ""
		u.used.connect(func(_pl): pick_up(n))
		p.add_child(u)
	_place_plants()


func _plant_label(key: String) -> String:
	var p: Node3D = _plants[key]
	if not p.visible or _carry != "" or GameState.ui_open:
		return ""
	if GameState.n.get("log", false) or GameState.n.get("crate", false):
		return "Your arms are full"
	return "E: pick up %s" % PLANTS[key]


## Every plant at its saved spot (or its 1.0 home); the one in your arms stays there.
func _place_plants() -> void:
	var at: Dictionary = GameState.g.get("decoAt", {})
	for k in _plants:
		if k == _carry:
			continue
		var p: Node3D = _plants[k]
		if p.get_parent() != model:
			p.reparent(model, false)
		var a = at.get(k)
		if a is Array and a.size() >= 4:
			p.transform = Transform3D(Basis(Vector3.UP, float(a[3])), Vector3(a[0], a[1], a[2]))
		else:
			p.transform = p.get_meta("home")


func carrying() -> String:
	return _carry


func pick_up(key: String) -> void:
	if _carry != "" or not _plants.has(key) or _plant_label(key) != "E: pick up %s" % PLANTS[key]:
		return
	var cam: Camera3D = get_tree().get_first_node_in_group("player").cam
	_carry = key
	Sfx.play("pickup")
	var p: Node3D = _plants[key]
	p.reparent(cam, false)
	p.transform = Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3.ONE * 0.7), CARRY_AT)   # low in front of you, clear of the crosshair
	GameState.g.learned["decoMoved"] = GameState.g.learned.get("decoMoved", false)


## 1.0 lanternSpot, for plants: a level spot under the look ray, or on the floor beneath where it meets something.
func spot() -> Variant:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var cam: Camera3D = player.cam
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 3.2)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var at: Vector3
	if not hit.is_empty() and hit.normal.y > 0.85:
		at = hit.position
	else:
		var start: Vector3 = (hit.position + hit.normal * 0.15) if not hit.is_empty() else (from + fwd * 2.2)
		var d := PhysicsRayQueryParameters3D.create(start + Vector3.UP * 0.3, start + Vector3.DOWN * 2.5)
		d.exclude = [player.get_rid()]
		var down := space.intersect_ray(d)
		if down.is_empty() or down.normal.y < 0.85:
			return null
		at = down.position
	var l := model.to_local(at)
	if absf(l.x) > 3.85 or l.z < -2.85 or l.z > 2.95:
		return null   # inside the cabin only
	return at


func set_down() -> bool:
	if _carry == "":
		return false
	var at = spot()
	if at == null:
		get_tree().call_group("hud", "note", "There is nowhere level to set %s down there." % PLANTS[_carry])
		return false
	return set_down_at(at, get_tree().get_first_node_in_group("player").rotation.y + PI)


## Put the plant in your arms at `at` (world), facing `yaw`, saved in `g.decoAt` in the inn's space.
func set_down_at(at: Vector3, yaw: float) -> bool:
	if _carry == "":
		return false
	var l := model.to_local(at)
	var a: Array = [snappedf(l.x, 0.001), snappedf(l.y, 0.001), snappedf(l.z, 0.001), snappedf(yaw, 0.01)]
	GameState.g.decoAt[_carry] = a
	GameState.g.learned["decoMoved"] = true
	Sfx.play("thud")
	Sfx.play("chair_drag", null, 0.21)
	_carry = ""
	_place_plants()
	GameState.save_game()
	return true


func plant(key: String) -> Node3D:
	return _plants[key]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_G and _carry != "" and not GameState.ui_open:
		set_down()
		get_viewport().set_input_as_handled()
