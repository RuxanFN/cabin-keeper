class_name SyrupMill
extends Node3D
## Birch Hill Syrup, the sugarhouse on the mine's road (data/map_sites.json "syrup"; Christian, 2026-12-26). mountain_road.gd calls `build` in
## prepare_zone (a worker thread) and `open` once the zone is in the tree. The building is clay_syrup.glb, its room clay_syrup_in.glb, the yard's
## things clay_syrup_yard.glb (cabin-keeper/blender/build_syrup.py, build_syrup_inside.py), the people data/syrup_folk.gd.
## It never shuts: Odile boils all night. At the pan you can make a batch yourself (cozy_syrup.gd), twice a night, for bottles to take home; Percy
## sells them too. They are `g.syrupBottles`, and one goes over a batch of the inn's pancakes (treats.gd).
## In here: this node's own space. The front wall is at z 0 facing +Z (the road), the room behind it, y 0 the ground.

const HOUSE := preload("res://assets/models/clay_syrup.glb")
const ROOM := preload("res://assets/models/clay_syrup_in.glb")
const YARD := preload("res://assets/models/clay_syrup_yard.glb")
const MAPLES := preload("res://assets/models/road_maples.glb")
const GROUND := 17.29                  ## the lot's level (build_road.py); check() measures it
const FL := 0.18                       ## the floor (build_syrup.py)
const PAN := Vector3(-1.55, FL, -2.30) ## where you stand at the evaporator's front
const FIRE := Vector3(-1.55, FL + 0.45, -2.62)
const COUNTER := Vector3(1.40, FL, -3.70)
const ODILE_AT := Vector3(-0.52, FL, -3.95)
const PERCY_AT := Vector3(3.02, FL, -3.62)
const PER_NIGHT := 2
const PRICE := 6
const NEAR := 26.0                     ## m: nearer than this they are at work, past FREE they are gone
const FREE := 34.0
const LOOK := 4.0
## the yard: piece, x, z, turn
const PIECES := [["sled", 6.4, 3.4, -0.9], ["logs", -6.3, -3.4, PI / 2], ["block", 7.3, -0.9, 0.4], ["barrels", -5.2, 0.75, 0.15],
	["bench", 2.45, 0.95, 0.0], ["post", 5.6, 13.2, -0.12]]
const TREES := [[1, -9.6, 5.6, 0.4], [3, 10.2, 5.2, 2.1], [2, -10.4, -5.0, 4.0]]   ## Maple_<n>, x, z, turn
const TAP := 1.02                      ## the spouts' height
const SPOTS := {"odile": [ODILE_AT, -PI / 2], "percy": [PERCY_AT, -PI / 2]}

var door: DoorSwing
var pads: TreatPads
var folk := {}                         ## key -> Guest, while the keeper is near
var uses := {}
var _said := {}                        ## key -> how many chats
var _poke := 6.0
var _t := 0.0
var _fire: OmniLight3D


func _init() -> void:
	name = "SyrupMill"
	add_to_group("syrup_mill")


# ---------------------------------------------------------------- building it (off the tree)

func build() -> void:
	var at := MapSites.at("syrup")
	transform = Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, GROUND, at.y + 0.5))
	var house := HOUSE.instantiate() as Node3D
	house.name = "House"
	add_child(house)
	var lid := house.find_child("SyrupCeiling*", true, false)   # NpcPrints.under_ceiling asks the collider's parent: no snow falls in the room
	var over := Node3D.new()
	over.name = "SyrupCeiling"
	house.remove_child(lid)   # before `over` goes in: two of one name, and Godot renames the second
	lid.owner = null
	house.add_child(over)
	over.add_child(lid)
	var room := ROOM.instantiate() as Node3D
	room.name = "Room"
	add_child(room)
	for mi in house.find_children("*Glass*", "MeshInstance3D", true, false) + house.find_child("ShopDoor*", true, false).find_children("*", "MeshInstance3D", true, false):
		_glaze(mi)
	var yard := YARD.instantiate()
	for p in PIECES:
		var n := yard.find_child("Yard_" + p[0], true, false).duplicate() as Node3D
		n.transform = Transform3D(Basis(Vector3.UP, p[3]), Vector3(p[1], 0, p[2]))
		add_child(n)
		_solid(n)
	_trees(yard)
	yard.free()


func _glaze(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m and m.resource_name.begins_with("ClearGlass"):   # as shop.gd's panes
			var g := m.duplicate() as BaseMaterial3D
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color.a = 0.14
			g.roughness = 0.05
			g.metallic_specular = 0.9
			mi.set_surface_override_material(i, g)
			if mi.mesh.get_surface_count() == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A box round a yard piece.
func _solid(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		preload("res://scripts/static_collision.gd")._box(mi)


## The maples, a bucket or two on each, the line running from tree to tree and down to the sled's tank.
func _trees(yard: Node) -> void:
	var src := MAPLES.instantiate()
	Pines.maple_leaves(src)
	var tap := yard.find_child("Yard_bucket", true, false) as Node3D
	var heads := []
	for k in TREES.size():
		var q: Array = TREES[k]
		var n := src.find_child("Maple_%d" % q[0], false, false).duplicate() as Node3D
		n.transform = Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[1], -0.06, q[2]))
		add_child(n)
		Pines.tell(self, [n.transform], (src.find_child("Maple_%dMesh" % q[0], true, false) as MeshInstance3D).mesh, Pines.Mini.MAPLE)
		var c := CylinderShape3D.new()
		c.radius = 0.32
		c.height = 3.0
		var cs := CollisionShape3D.new()
		cs.shape = c
		cs.position.y = 1.5
		var body := StaticBody3D.new()
		body.add_child(cs)
		body.position = n.position
		add_child(body)
		var to := (Vector3(0, 0, 3.0) - n.position).normalized()
		for turn in [-0.5, 0.75]:   # two buckets, on the side you see them from
			var out := Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, turn)
			var hit := _bark(n, TAP + turn * 0.12, out)
			var b := tap.duplicate() as Node3D
			b.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), hit)   # its front is +Z
			add_child(b)
		heads.append(_bark(n, 1.75, Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, 1.4 if k == 2 else 0.0)))
	src.free()
	var line := yard.find_child("Yard_line", true, false) as Node3D
	var tank := Transform3D(Basis(Vector3.UP, PIECES[0][3]), Vector3(PIECES[0][1], 0, PIECES[0][2])) * Vector3(0.30, 1.20, -0.35)
	for run in [[heads[2], heads[0]], [heads[1], tank]]:
		var a: Vector3 = run[0]
		var x: Vector3 = run[1] - a
		var z := x.cross(Vector3.UP).normalized()
		var n := line.duplicate() as Node3D
		n.transform = Transform3D(Basis(x, z.cross(x).normalized(), z), a)
		add_child(n)


## The point on `tree`'s trunk at height `y`, looking `out`: the widest vertex of its bark that way in a thin slice.
func _bark(tree: Node3D, y: float, out: Vector3) -> Vector3:
	var best := 0.0
	var mid := Vector3.ZERO
	var pts: Array[Vector3] = []
	for mi in tree.find_children("*", "MeshInstance3D", true, false) + ([tree] if tree is MeshInstance3D else []):
		var xf: Transform3D = Transform3D() if mi == tree else mi.transform
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := tree.basis * (xf * v)
				if absf(p.y - y) < 0.22 and Vector2(p.x, p.z).length() < 0.7:
					pts.append(p)
	for p in pts:
		mid += p / pts.size()
	for p in pts:
		var d := (p - mid) * Vector3(1, 0, 1)
		if d.normalized().dot(out) > 0.8:
			best = maxf(best, d.dot(out))
	return tree.position + Vector3(mid.x, y, mid.z) + out * maxf(best - 0.015, 0.12)


# ---------------------------------------------------------------- open for business (in the tree)

func open() -> void:
	get_parent()._draw_distances(self)   # mountain_road.gd
	for mi in $Room.find_children("*", "GeometryInstance3D", true, false):
		mi.visibility_range_end = 70.0
		mi.visibility_range_end_margin = 8.0   # a margin longer than the range draws it see-through, its parts unsorted
	door = DoorSwing.new($House.find_child("ShopDoor*", true, false))
	door.bell = true
	add_child(door)
	_light(Vector3(1.15, 2.25, -2.1), 1.5, 6.0)
	_light(Vector3(1.15, 2.25, -4.85), 1.5, 6.0)
	_light(Vector3(-3.0, 2.25, -5.0), 0.9, 4.5)
	for g in [-1, 1]:
		_light(Vector3(g * 1.12, 2.1, 0.45), 0.7, 5.0)
	_fire = _light(FIRE + Vector3(0, 0, 0.45), 1.2, 3.6, Color(1.0, 0.52, 0.22))
	for z in [-3.2, -4.3, -5.4]:   # the pan's steam, up under its hood
		var s := Fx.steam(9, 2.0, 0.55, 0.55, 0.20)
		s.position = Vector3(-1.55, FL + 1.0, z)
		(s.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		(s.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.45, 0.02, 0.45)
		s.visibility_range_end = 30.0
		add_child(s)
	for z in [-2.9, -4.9]:   # and out along the ridge
		var v := ChimneySmoke.make_puffs(7.0, 3.2, 0.85, 1.25, 0.50)
		v.position = Vector3(0, 7.15, z)
		v.windy = true
		v.layers = Fire.SNOW_LAYER
		add_child(v)
	var smoke := ChimneySmoke.make_puffs(6.0, 2.5, 0.8, 0.6, 0.55)
	smoke.position = Vector3(-1.55, 7.25, -6.45)
	smoke.windy = true
	smoke.layers = Fire.SNOW_LAYER
	add_child(smoke)
	pads = TreatPads.new()
	pads.host = self
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(pads)
	add_child(layer)
	_use("pan", PAN + Vector3(0, 0.85, -0.5), 1.5, _pan_prompt, _pan)
	_use("counter", COUNTER + Vector3(0.6, 1.0, 0), 1.6, func() -> String: return "E: browse", _counter)
	_use("odile", ODILE_AT + Vector3(0, 1.35, 0), 1.9, func() -> String: return "E: talk to Odile" if folk.has("odile") else "", _talk)


func _light(at: Vector3, energy: float, reach: float, c := Color(1.0, 0.80, 0.55)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = PerfTune.FAR
	l.distance_fade_length = PerfTune.FAR
	add_child(l)
	return l


func _use(key: String, at: Vector3, r: float, says: Callable, act: Callable) -> void:
	var u := Usable.new()
	u.name = "Use_" + key
	u.position = at
	u.radius = r
	u.label = func() -> String: return "" if pads.active() else says.call()
	u.used.connect(func(_p: Node3D) -> void:
		if not pads.active():
			act.call())
	add_child(u)
	uses[key] = u


func _process(dt: float) -> void:
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	var d := keeper.global_position.distance_to(global_position) if keeper else INF
	if d < NEAR and folk.is_empty():
		_staff()
	elif d > FREE and not folk.is_empty():
		for b: Guest in folk.values():
			b.queue_free()
		folk.clear()
	if d > FREE:
		return
	_t += dt
	_fire.light_energy = 1.2 + 0.16 * sin(_t * 9.0) + 0.12 * sin(_t * 5.3 + 1.0)
	for k: String in folk:
		_stand(k, keeper, dt)
	_poke -= dt
	if _poke <= 0.0 and d < 12.0 and not GameState.ui_open and not pads.active():
		_poke = randf_range(14.0, 26.0)
		if inside(keeper.global_position):
			var k: String = ["odile", "percy"].pick_random()
			TownIdle.say(folk[k], folk[k].get_meta("idle"), (SyrupFolk.ODILE_POKE if k == "odile" else SyrupFolk.PERCY_POKE).pick_random(), 3.0)


## Is world point `p` in the room?
func inside(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) < 4.2 and q.z < -0.05 and q.z > -7.4 and q.y > -0.5 and q.y < 3.0


# ---------------------------------------------------------------- Odile and Percy

func _staff() -> void:
	for k: String in SPOTS:
		var b := Guest.new()
		b.data = (SyrupFolk.ODILE if k == "odile" else SyrupFolk.PERCY).duplicate()
		add_child(b)
		b.build(true)
		b.remove_from_group("guests")
		b.add_to_group("townfolk")
		b.position = SPOTS[k][0]
		b.rotation.y = SPOTS[k][1]
		b.stand_still()
		b.set_meta("idle", {"label": null, "say": 0.0})
		folk[k] = b


func _stand(k: String, keeper: Node3D, dt: float) -> void:
	var b: Guest = folk[k]
	var ph := _t + (0.0 if k == "odile" else 2.3)
	b.torso.rotation.z = sin(ph * 0.9) * 0.025
	b.torso.rotation.x = sin(ph * 0.45) * 0.015
	var yaw: float = SPOTS[k][1]
	var to := to_local(keeper.global_position) - b.position
	if to.length() < LOOK and inside(keeper.global_position) and not (k == "odile" and pads.active()):
		yaw = atan2(to.x, to.z)
	b.rotation.y += b._ang_diff(yaw, b.rotation.y) * minf(1.0, dt * 3.0)
	b.stand(dt)
	TownIdle._label(b.get_meta("idle"), dt)


func _say(who: Dictionary, script: Array, done := Callable()) -> void:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr == null or mgr.convo == null or not mgr.convo.start_voice(who.name, who.role, script, done):
		if done.is_valid():
			done.call()


func _talk() -> void:
	var n: int = _said.get("odile", 0)
	_said.odile = n + 1
	_say(SyrupFolk.ODILE, SyrupFolk.ODILE_CHAT[n % SyrupFolk.ODILE_CHAT.size()])


func _counter() -> void:
	var n: int = _said.get("percy", 0)
	_said.percy = n + 1
	_say(SyrupFolk.PERCY, [SyrupFolk.PERCY_HELLO[n % SyrupFolk.PERCY_HELLO.size()]], shop)


func shop() -> void:
	get_tree().call_group("hud", "open_shop", "Birch Hill Syrup", items())


func items() -> Array:
	return [
		{"id": "syrup", "name": "Maple syrup for the cabin's pancakes", "price": PRICE, "does": _bought},
		{"id": "taffy", "name": "Maple taffy on snow", "price": 1, "drink": "taffy", "line": "Hot syrup on cold snow. It stuck to everything, me included."},
		{"id": "leaf", "name": "Try a maple sugar leaf", "price": 0, "drink": "leaf", "line": "Gone before I closed my mouth. I may need another."},
	]


func _bought() -> void:
	give(1)
	Sfx.play("pickup")
	note("One bottle of syrup. You have %d." % bottles())


static func bottles() -> int:
	return int(GameState.g.get("syrupBottles", 0))


static func give(n: int) -> void:
	GameState.g["syrupBottles"] = maxi(0, bottles() + n)
	GameState.save_game()


# ---------------------------------------------------------------- a batch of your own

## Batches made tonight.
static func made() -> int:
	var g := GameState.g
	return int(g.get("syrupBatches", 0)) if int(g.get("syrupBatchNight", -1)) == int(g.get("night", 1)) else 0


func _pan_prompt() -> String:
	return "E: boil syrup" if made() < PER_NIGHT else "Empty until tomorrow"


func _pan() -> void:
	if made() < PER_NIGHT:
		pads.open(CozySyrup.new(), PAN, _boiled)


func _boiled(p: CozyTreat) -> void:
	var r := p.result()
	var g := GameState.g
	g["syrupBatches"] = made() + 1
	g["syrupBatchNight"] = int(g.get("night", 1))
	give(r.n)
	note("%d %s of syrup. You have %d." % [r.n, "bottle" if r.n == 1 else "bottles", bottles()])
	_say(SyrupFolk.ODILE, [SyrupFolk.DONE[r.q]] + ([SyrupFolk.ODILE_BURNT.pick_random()] if r.q == "plain" else []))


## What TreatPads asks of whoever has it.
func near(at: Vector3, r: float) -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and p.global_position.distance_to(to_global(at)) <= r


func note(text: String) -> void:
	get_tree().call_group("hud", "note", text)
