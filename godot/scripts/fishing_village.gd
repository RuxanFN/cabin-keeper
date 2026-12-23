class_name FishingVillage
extends Node3D
## Lantern Bay, the fishing village on the valley's lake (docs/superpowers/specs/2026-12-22-fishing-village-design.md). build_road.py sets
## it down: PropAt_fv<key> is village_<key>.glb, PropAt_fvg<name> a piece of village_gear.glb (cabin-keeper/blender/build_village.py). The
## harbour carries marks for what stands in it: the bait shop, the boathouse, the moored boats, the launch you can take out.
## mountain_road.gd calls `build` in prepare_zone (a worker thread) and `open` once the zone is in the tree.
## Here: the clay's materials, the rooms and lamps by the hour, the bobbing boats, the bait shop's counter and the rod it lends.
## The fishing is lake_pond.gd, the launch lake_boat.gd, the water lake.gd, the keeper at the hatch a road_life.gd spot (vclerk).

const MODELS := {
	"harbour": preload("res://assets/models/village_harbour.glb"), "bait": preload("res://assets/models/village_bait.glb"),
	"boat": preload("res://assets/models/village_boat.glb"), "netloft": preload("res://assets/models/village_netloft.glb"),
	"smoke": preload("res://assets/models/village_smoke.glb"), "sauna": preload("res://assets/models/village_sauna.glb"),
	"cota": preload("res://assets/models/village_cota.glb"), "cotb": preload("res://assets/models/village_cotb.glb"),
	"cotc": preload("res://assets/models/village_cotc.glb"), "cotd": preload("res://assets/models/village_cotd.glb"),
	"fire": preload("res://assets/models/village_fire.glb"), "trawler": preload("res://assets/models/village_trawler.glb"),
	"skiff": preload("res://assets/models/village_skiff.glb"), "launch": preload("res://assets/models/village_launch.glb"),
}
const GEAR := preload("res://assets/models/village_gear.glb")
const SOLID := preload("res://scripts/static_collision.gd")
const CLAY := preload("res://shaders/clay_vista.gdshader")
const GLOW := preload("res://shaders/village_glow.gdshader")
const PRIORITY := -2           ## after the fog's quad, before the smoke (mountain_road.gd VISTA_PRIORITY)
const LOOKS := ["cat", "gull", "mittens"]     ## gear with no collider
const REACH := 95.0                            ## m from the lake's middle: past it a lent rod goes back
const LAMP_LEVEL := 2.6
const PILES := [Vector2(1.14, -9.2), Vector2(-1.14, -9.2), Vector2(1.14, -12.7), Vector2(-1.2, -12.7), Vector2(-3.5, -12.7), Vector2(-3.5, -10.5),
	Vector2(1.14, -6.9), Vector2(-1.14, -6.9), Vector2(3.35, -7.35), Vector2(5.8, -7.35), Vector2(8.25, -7.35), Vector2(-3.8, -9.2)]   ## build_village.py `piles`, its x and y

var harbour := Transform3D()       ## zone space, like everything here
var hatch := Transform3D()         ## where you stand at the counter, facing it
var stand := Vector3.ZERO          ## on the pier's head (checks, shots)
var steps: Array[Vector3] = []     ## where you can step off a boat
var pond: LakePond
var boat: LakeBoat
var _clay := {}                    ## a clay's own material -> ours
var _rooms: Array = []             ## [material, how late its people sit up]
var _lamps: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _embers: Array = []            ## [material, light]
var _afloat: Array = []            ## [node, transform at rest, half length, half beam]
var _hour := -1.0
var _t := 0.0


func _init() -> void:
	name = "Village"


# ---------------------------------------------------------------- building it (off the tree)

func build(props_at: Dictionary) -> void:
	var gear := GEAR.instantiate()
	var n := 0
	for kind: String in props_at.keys():
		if not kind.begins_with("fv"):
			continue
		var key := kind.trim_prefix("fv")
		for xf: Transform3D in props_at[kind]:
			if MODELS.has(key):
				var m := _put(key, xf, n)
				n += 1
				if key == "harbour":
					_harbour(m, xf, props_at)
			else:
				var piece := key.trim_prefix("g")
				var g := gear.find_child("NoColGear_" + piece, true, false).duplicate() as MeshInstance3D
				g.transform = xf
				add_child(g)
				_dress(g, 0)
				if piece not in LOOKS:
					SOLID._box(g)
				if piece == "lamp":
					_light(self, xf * Vector3(0, 2.25, 0.42), 1.5, 7.5)
	gear.free()
	props_at["vfirepit"] = props_at["fvfire"]   # road_life.gd's two warming their hands


func _put(key: String, xf: Transform3D, n: int) -> Node3D:
	var m := (MODELS[key] as PackedScene).instantiate() as Node3D
	m.transform = xf
	add_child(m)
	_dress(m, n)
	for e in m.find_children("Lamp_*", "Node3D", true, false):
		_light(e, Vector3.ZERO, 1.5, 7.0)
	for e in m.find_children("Fire_*", "Node3D", true, false):
		_embers[-1][1] = _light(e, Vector3(0, 0.35, 0), 0.0, 9.0)
	return m


func _harbour(m: Node3D, xf: Transform3D, props_at: Dictionary) -> void:
	harbour = xf
	var at := func(mark: String) -> Transform3D: return xf * (m.find_child(mark, true, false) as Node3D).transform
	var shop: Transform3D = at.call("Bait_0")
	var bait := _put("bait", shop, 90)
	_put("boat", at.call("Boathouse_0"), 91)
	hatch = shop * (bait.find_child("Counter_0", true, false) as Node3D).transform
	props_at["vclerk"] = [shop * (bait.find_child("Clerk_0", true, false) as Node3D).transform]   # road_life.gd puts the keeper there
	stand = (at.call("Stand_0") as Transform3D).origin
	for e in m.find_children("Step_*", "Node3D", true, false):
		steps.append(xf * (e as Node3D).position)
	for b in [["Trawler_0", "trawler", 3.0, 1.0], ["Skiff_0", "skiff", 1.6, 0.6]]:
		var rest: Transform3D = at.call(b[0])
		_afloat.append([_put(b[1], rest, 92), rest, b[2], b[3]])
		var body := StaticBody3D.new()   # still, while the hull bobs a few centimetres: nothing to be pushed by
		body.transform = rest
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(b[3] * 2.0 + 0.1, 1.6, b[2] * 2.0 + 0.3)
		cs.shape = bx
		cs.position.y = 0.6
		body.add_child(cs)
		add_child(body)
	boat = LakeBoat.new(self, at.call("Launch_0"))
	boat.hull = _put("launch", Transform3D(), 93)
	remove_child(boat.hull)
	boat.add_child(boat.hull)
	add_child(boat)


## The piles that stand in the water, for the lake's rings round them.
func posts() -> PackedVector4Array:
	var out := PackedVector4Array()
	for p: Vector2 in PILES:
		var w := harbour * Vector3(p.x, 0, -p.y)
		out.append(Vector4(w.x, w.z, 1.0, 0.0))
	return out


## Our materials in place of the model's: the clay on clay_vista, the rooms and flames on village_glow.
func _dress(root: Node, n: int) -> void:
	var mis: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		mis.append(root)
	var room: ShaderMaterial
	for mi: MeshInstance3D in mis:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var m: ShaderMaterial
			if src.resource_name == "VillageRoom":
				if room == null:
					room = _glow_mat(Color.WHITE)
					_rooms.append([room, [23.0, 25.5, 22.5, 24.0, 40.0, 23.5][n % 6]])   # one window stays lit all night (the lookout's note)
				m = room
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif src.resource_name in ["VillageLamp", "VillageEmber"]:
				m = _glow_mat(src.emission)
				if src.resource_name == "VillageLamp":
					_lamps.append(m)
				else:
					_embers.append([m, null])
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				m = _clay.get(src)
				if m == null:
					m = ShaderMaterial.new()
					m.shader = CLAY
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
					m.set_shader_parameter("normal_tex", src.normal_texture)
					m.set_shader_parameter("rough", src.roughness)
					m.render_priority = PRIORITY
					_clay[src] = m
			mi.set_surface_override_material(i, m)


func _glow_mat(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("tint", tint)
	m.render_priority = PRIORITY
	return m


func _light(on: Node3D, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.70, 0.40)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.6
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 25.0
	l.set_meta("full", energy)
	on.add_child(l)
	if energy > 0.0:
		_lights.append(l)
	return l


# ---------------------------------------------------------------- once it is in the tree

func open() -> void:
	pond = LakePond.new(self)
	add_child(pond)
	var u := Usable.new()
	u.position = hatch.origin + Vector3.UP * 1.1 - hatch.basis.z.normalized() * 0.75
	u.radius = 2.3
	u.pick_radius = 0.9
	u.label = func(): return "" if boat.aboard else "E: Bait & Tackle"
	u.used.connect(func(_p): open_shop())
	add_child(u)
	for e in find_children("Fire_*", "Node3D", true, false):
		e.add_child(ChimneySmoke.make_puffs(5.0, 3.5, 0.5, 0.7))   # a texture: on the main thread


func _process(dt: float) -> void:
	_t += dt
	var h := NightClock.sky_hour()
	if absf(h - _hour) > 0.02:
		_hour = h
		_by_hour(h)
	for e in _embers:
		var f := 1.0 + 0.16 * sin(_t * 7.3) + 0.1 * sin(_t * 17.1)
		e[0].set_shader_parameter("level", 2.2 * f)
		if e[1]:
			e[1].light_energy = 1.9 * f
	if GameState.g.get("rodLoan", false):
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and (to_local(p.global_position) - LakeSink.road_valley()).length() > REACH:
			return_rod()


func _physics_process(_dt: float) -> void:
	if Lake.inst:
		for a in _afloat:
			ride(a[0], a[1], a[2], a[3], Lake.inst)


## Set a hull on the water: its height and tilt from the swell under its bow, stern and sides.
static func ride(node: Node3D, rest: Transform3D, half_l: float, half_b: float, lake: Lake) -> void:
	var f := rest.basis.z.normalized()
	var r := rest.basis.x.normalized()
	var o := rest.origin
	var hb := lake.height(o.x + f.x * half_l, o.z + f.z * half_l)
	var hs := lake.height(o.x - f.x * half_l, o.z - f.z * half_l)
	var hr := lake.height(o.x + r.x * half_b * 1.8, o.z + r.z * half_b * 1.8)
	var hl := lake.height(o.x - r.x * half_b * 1.8, o.z - r.z * half_b * 1.8)
	var up := (f * (half_l * 2.0) + Vector3.UP * (hb - hs)).cross(r * (half_b * 3.6) + Vector3.UP * (hr - hl)).normalized()
	var z := (f - up * f.dot(up)).normalized()
	node.transform = Transform3D(Basis(up.cross(z), up, z), Vector3(o.x, (hb + hs + hr + hl) * 0.25, o.z))


## Lamps from dusk to morning; the rooms warm by evening and dark once their people are in bed.
func _by_hour(h: float) -> void:
	var dusk := smoothstep(15.0, 18.0, h) * (1.0 - smoothstep(30.0, 31.5, h)) + 1.0 - smoothstep(6.5, 8.0, h)
	for m in _lamps:
		m.set_shader_parameter("level", lerpf(0.55, LAMP_LEVEL, dusk))
	for l in _lights:
		l.light_energy = float(l.get_meta("full")) * dusk
		l.visible = dusk > 0.01
	for r in _rooms:
		var up := 1.0 - smoothstep(r[1], r[1] + 0.4, h)
		r[0].set_shader_parameter("level", lerpf(0.4, 1.25, dusk) * lerpf(0.10, 1.0, up))


# ---------------------------------------------------------------- the bait shop

func open_shop() -> void:
	var items: Array = []
	for k in FishData.BAITS:
		var b: Dictionary = FishData.BAITS[k]
		items.append({"id": k, "name": "%s (%d casts)" % [b.name, b.n], "price": b.price, "bait": k})
	items.append({"id": "smoked", "name": "Smoked whitefish for the pantry", "price": 5, "stock": 1})
	if not GameState.g.get("hasRod") and not CarTrunk.away("rod"):
		items.append({"id": "loan", "name": "Borrow a rod (free)", "price": 0, "does": lend_rod})
	var n := Pond.bag().size()
	if n > 0:
		items.append({"id": "sell", "name": "Sell your %d fish for %d coins" % [n, Pond.pail_value(false)], "price": 0, "does": sell_catch})
	get_tree().call_group("hud", "open_shop", "Bait & Tackle", items)


## A rod off the barrel, yours while you are at the lake.
func lend_rod() -> void:
	GameState.g["hasRod"] = true
	GameState.g["rodLoan"] = true
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false
	Sfx.play("pickup")
	get_tree().call_group("hud", "note", "A rod off the barrel, yours for the day. Any open water off the pier will do, or take the boat out.")


func return_rod() -> void:
	GameState.g["rodLoan"] = false
	GameState.g["hasRod"] = false
	CarTrunk.items().erase("rod")
	if GameState.n.get("sel") == "rod":
		GameState.n["sel"] = null
	get_tree().call_group("hud", "note", "You leave the borrowed rod in the barrel on your way out.")


func sell_catch() -> void:
	var n := Pond.bag().size()
	var c := Pond.pail_value(false)
	Pond.bag().clear()
	pond._sold(n, c)
	Sfx.play("gift")
	get_tree().call_group("hud", "note", "Sold %d fish at the hatch for %d coins." % [n, c])


# ---------------------------------------------------------------- --road --village --check (world.gd _village_walk)

## Bait over the counter, a cast off the pier with it, the launch out to the arm and into the shore, ashore again, and a dip.
func check(p: CharacterBody3D) -> String:
	var g := GameState.g
	var tree := get_tree()
	var secs := func(s: float) -> void:
		for _k in int(s * Engine.physics_ticks_per_second / Engine.time_scale):
			await tree.physics_frame
	var put := func(at: Vector3, to: Vector3) -> void:
		p.global_position = global_transform * (at + Vector3.UP * 0.1)
		p.velocity = Vector3.ZERO
		var d := global_transform.basis * (to - at)
		p.rotation.y = atan2(-d.x, -d.z)
		p.cam.rotation.x = -0.75
	if steps.size() < 4 or _rooms.size() < 8 or _lights.size() < 8:
		return "village: %d steps, %d lit rooms, %d lights" % [steps.size(), _rooms.size(), _lights.size()]
	put.call(hatch.origin, hatch.origin - hatch.basis.z)
	await secs.call(1.0)
	var at := to_local(p.global_position)
	if at.distance_to(hatch.origin) > 0.6:
		return "village: the keeper can't stand at the bait hatch (%s, meant %s)" % [at, hatch.origin]
	# over the counter
	g.coins = 50
	g["hasRod"] = false
	open_shop()
	var hud := tree.get_first_node_in_group("hud")
	for id in ["worms", "loan"]:
		var it: Array = hud._items.filter(func(i): return i.id == id)
		if it.is_empty():
			return "village: the bait shop has no %s" % id
		await tree.process_frame
		hud._buy("Bait & Tackle", it[0])
	if g.coins != 48 or FishData.bait(g) != {"kind": "worms", "n": 8} or not g.hasRod or GameState.ui_open:
		return "village: 50 coins, worms and a rod came to %s coins, bait %s, rod %s" % [g.coins, g.get("bait"), g.hasRod]
	# off the pier
	var deep := harbour.basis.z.normalized() * 6.0
	put.call(stand, stand + deep)
	await secs.call(1.5)
	if to_local(p.global_position).y < stand.y - 0.2 or not pond.aimed:
		return "village: no water to cast on from the pier head (keeper at %s, meant %s)" % [to_local(p.global_position), stand]
	var f := pond.fishing
	var had := Pond.bag().size()
	f.find_chance = 0.0
	f.autopilot = true
	f.press_or_cast()
	for _k in 60:
		await secs.call(1.0)
		if Pond.bag().size() > had:
			break
	if Pond.bag().size() != had + 1 or int(g.bait.worms) >= 8:
		return "village: fishing off the pier landed %d fish and left %s worms" % [Pond.bag().size() - had, g.bait.worms]
	# out in the boat: down to the arm, then hard at the shore
	put.call(steps[0], boat.position)
	await secs.call(0.5)
	boat.board(p)
	if not boat.aboard or not p.seated:
		return "village: the keeper never sat down in the launch"
	var top := 0.0
	var arm := Vector3(sin(deg_to_rad(LakeSink.ARM)), 0, cos(deg_to_rad(LakeSink.ARM)))
	var way: Array[Vector3] = [boat.home * Vector3(0, 0, 9.0), LakeSink.road_valley() + Vector3(3, 0, 0), LakeSink.road_valley() + arm * 22.0, LakeSink.road_valley() + arm * 34.0, LakeSink.road_valley() + arm * 48.0]
	for w in way:
		for _k in 60:
			var q := boat.transform.affine_inverse() * (w * Vector3(1, 0, 1) + Vector3.UP * boat.position.y)
			if Vector2(q.x, q.z).length() < 4.0:
				break
			boat.auto = Vector2(clampf(-atan2(q.x, q.z) * 2.0, -1, 1), 1.0 if absf(atan2(q.x, q.z)) < 1.0 else 0.4)
			await secs.call(0.5)
			top = maxf(top, boat.speed)
		if Vector2(boat.position.x - w.x, boat.position.z - w.z).length() > 6.0:
			var hit := boat.get_last_slide_collision()
			return "village: the launch never reached %s (at %s, %.1f m/s, heading %.0f, %.1f m from the ice, against %s)" % [w, boat.position, boat.speed, rad_to_deg(boat.rotation.y), Lake.inst.open(boat.position), hit.get_collider().get_path() if hit else "nothing"]
	if top < 3.5 or to_local(p.global_position).distance_to(boat.position) > 2.5:
		return "village: the launch made %.1f m/s, the keeper %.1f m from her" % [top, to_local(p.global_position).distance_to(boat.position)]
	boat.auto = Vector2.ZERO
	await secs.call(8.0)
	p.rotation.y = boat.global_rotation.y + PI * 0.5
	p.cam.rotation.x = -0.6
	await secs.call(0.5)
	if not boat.still() or not pond.aimed or pond.luck() < 0.4:
		return "village: can't fish from the boat out on the arm (%.1f m/s, aimed %s, luck %.2f)" % [boat.speed, pond.aimed, pond.luck()]
	boat.auto = Vector2(1, 1)
	await secs.call(3.0)
	boat.auto = Vector2(0, 1)
	var worst := INF
	for _k in 40:
		await secs.call(0.5)
		worst = minf(worst, Lake.inst.open(boat.position + boat.basis.z * LakeBoat.HALF.y))
	if worst < -1.5:
		return "village: the launch drove %.1f m up on the ice" % -worst
	boat.leave(steps[1])
	await secs.call(1.0)
	if p.seated or to_local(p.global_position).distance_to(steps[1]) > 0.6:
		return "village: stepping ashore left the keeper at %s, not %s" % [to_local(p.global_position), steps[1]]
	# in for a dip, and out again
	p.global_position = global_transform * (LakeSink.road_valley() + Vector3(0, 0.2, 0))
	await secs.call(4.0)
	if to_local(p.global_position).distance_to(steps[1]) > 1.5:
		return "village: the keeper went in the lake and came out at %s" % to_local(p.global_position)
	boat.go_home()
	print("village ok: bait %s, %s off the pier, %.1f m/s in the launch, nearest %.1f m to the shelf ice" % [g.bait, f.last_catch, top, worst])
	return ""
