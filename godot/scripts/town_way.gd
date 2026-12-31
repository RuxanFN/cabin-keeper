class_name TownWay
extends Node3D
## The way into Maplewood Falls (docs/superpowers/specs/2026-12-28-town-entrance-design.md): the gate over the road, seven homes, the
## lights strung between them, the fire ring's lot and what stands in the yards. build_road.py sets it all down: PropAt_tw<key> is
## way_<key>.glb, PropAt_twy<name> a piece of way_yard.glb (cabin-keeper/blender/build_townway.py), PropAt_twcar<n> a parked car,
## MARKS are spots to keep or to fill. mountain_road.gd calls `build` in prepare_zone (a worker thread) and
## `open` once the zone is in the tree. The clay is ClayLook's: solid, lit and shadowed like the town's, not the far village's vista clay.

const SOLID := preload("res://scripts/static_collision.gd")
const GLOW := preload("res://shaders/village_glow.gdshader")
const CARS := [["pickup", "8C3B2E"], ["wagon", "3E6480"], ["hatch", "D8A23A"], ["sedan", "5E7A64"], ["pickup", "C9C2B2"]]   ## twcar0..4: [npc_car_model.gd kind, paint]
const LATE := {"farm": 22.6, "gold": 23.2, "teal": 24.5, "slate": 23.8, "rose": 25.2, "sage": 22.2, "barn": 21.5}   ## when each home's rooms go dark
const POST := 6.2              ## m from the road's middle to a gate post or a light pole
const LAMP_LEVEL := 2.6
const HOMES := 7
const MARKS := ["twdrive", "twmaple", "twhill"]   ## spots, not things: a drive, a front yard's maple (road_scatter.gd), the sledding hill's lot (road_people.gd)
const FROM := 452.0            ## m along the road: past here, up to TO, the maples stand where they were placed by hand
const TO := 556.0

var homes := {}                    ## key -> Node3D
var fire := Transform3D()
var _models: Node
var _rooms: Array = []             ## [material, how late its people sit up]
var _lamps: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _seat_light: OmniLight3D       ## the pit's own glow, on its pot, stones and log seats only
var _embers: Array[ShaderMaterial] = []
var _fire_light: OmniLight3D
const FIRE_SHADOW := 45.0   ## m: farther off, what stands round the fire is a few pixels wide; from Main Street the woods round it were 2 million triangles in its shadow map
var _hour := -1.0
var _dusk := 0.0
var _t := 0.0


func _init() -> void:
	name = "TownWay"


## How far trees and tufts of grass keep from a spot (road_scatter.gd).
static func room(kind: String) -> float:
	if kind.begins_with("twy"):
		return 1.7 if kind in ["twyfort", "twyfence", "twytable"] else 0.9
	return {"twdrive": 2.4, "twfire": 4.5, "twmaple": 0.5, "twhill": 5.0}.get(kind, 2.4 if kind.begins_with("twcar") else 8.0)


# ---------------------------------------------------------------- building it (off the tree)

func build(props_at: Dictionary, models: Node) -> void:
	_models = models
	var yard := (models.WAY_YARD as PackedScene).instantiate()
	for kind: String in props_at.keys():
		if not kind.begins_with("tw") or kind in MARKS:
			continue
		var key := kind.trim_prefix("tw")
		for xf: Transform3D in props_at[kind]:
			if key.begins_with("car"):
				_car(CARS[int(key.trim_prefix("car"))], xf)
			elif models.WAY.has(key):
				var m := _put(models.WAY[key], xf, LATE.get(key, 24.0))
				if LATE.has(key):
					homes[key] = m
				elif key == "gate":   # its name can be read after dark, coming and going
					for z in [-2.2, 2.2]:
						_light(m, Vector3(0, 4.9, z), 2.2, 5.5)
			else:
				var g := yard.find_child("NoColYard_" + key.trim_prefix("y"), true, false).duplicate() as MeshInstance3D
				g.transform = xf
				add_child(g)
				SOLID._box(g)
	yard.free()
	fire = props_at["twfire"][0]
	props_at["vfirepit"] = props_at.get("vfirepit", []) + [fire]   # road_life.gd: two warming their hands
	var barn: Node3D = homes["barn"]
	props_at["vclerk"] = props_at.get("vclerk", []) + [barn.transform * (barn.find_child("Clerk_0", true, false) as Node3D).transform]   # and somebody minding the stand


func _put(scene: PackedScene, xf: Transform3D, late: float) -> Node3D:
	var m := scene.instantiate() as Node3D
	m.transform = xf
	add_child(m)
	var room_mat: ShaderMaterial
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null or src.resource_name not in ["VillageRoom", "VillageLamp", "VillageEmber"]:
				continue   # the clay: ClayLook dresses it as it enters the tree
			var g := ShaderMaterial.new()
			g.shader = GLOW
			g.render_priority = FishingVillage.PRIORITY
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_surface_override_material(i, g)
			match src.resource_name:
				"VillageRoom":
					_rooms.append([g, late])
				"VillageLamp":
					g.set_shader_parameter("tint", src.emission)
					_lamps.append(g)
				"VillageEmber":
					g.set_shader_parameter("tint", src.emission)
					_embers.append(g)
	for e in m.find_children("Lamp_*", "Node3D", true, false):
		_light(e, Vector3.ZERO, 1.7, 8.0)
	for e in m.find_children("Fire_*", "Node3D", true, false):
		_fire_light = _light(e, Vector3(0, 1.0, 0), 0.0, 12.0)
		_fire_light.light_cull_mask &= ~Fire.FIREBOX_LAYER   # it hangs just over its own pot, flames and smoke, which burned out white...
		_fire_light.shadow_caster_mask &= ~(Fire.FIREBOX_LAYER | Fire.SNOW_LAYER)   # ...and laid a black ring of shadow round the pit. The ground is lit from above and shades nothing here: the valley's floor was 3 million triangles, six ways round
		_seat_light = _light(e, Vector3(0, 0.75, 0), 0.0, 4.0)
		_seat_light.light_cull_mask = Fire.FIREBOX_LAYER
		_seat_light.shadow_enabled = false
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			mi.layers = Fire.FIREBOX_LAYER
	return m


func _light(on: Node3D, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.72, 0.42)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.5
	l.shadow_enabled = energy == 0.0   # the fire throws the shadows of whoever stands round it; the lamps hang too close to their own house
	l.distance_fade_enabled = true
	l.distance_fade_begin = PerfTune.FAR
	l.distance_fade_length = PerfTune.FAR
	l.distance_fade_shadow = 45.0
	l.set_meta("full", energy)
	on.add_child(l)
	if energy > 0.0:
		_lights.append(l)
	return l


func _car(what: Array, xf: Transform3D) -> void:
	var n := (RoadTraffic.CarModel.SCENES[what[0]] as PackedScene).instantiate() as Node3D
	n.transform = xf
	add_child(n)
	RoadTraffic.CarModel.paint(n, Color(what[1]))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, 1.5, 4.1)
	cs.shape = bx
	cs.position.y = 0.8
	body.add_child(cs)
	n.add_child(body)


# ---------------------------------------------------------------- once it is in the tree

func open() -> void:
	for e in find_children("Fire_*", "Node3D", true, false):
		var smoke := ChimneySmoke.make_puffs(4.0, 4.0, 0.6, 0.5, 0.4)   # a texture: on the main thread
		smoke.layers = Fire.FIREBOX_LAYER
		e.add_child(smoke)
		smoke.position.y = 1.0
		var flames := Fx.flames(30, Vector2(0.17, 0.17), 0.75)   # the bonfire's (bonfire.gd)
		flames.position.y = 0.1
		e.add_child(flames)
		var embers := Fx.sparks(20, 2.4, Vector2(0.15, 0.15), 1.3)
		embers.position.y = 0.4
		embers.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
		e.add_child(embers)


func _process(dt: float) -> void:
	_t += dt
	var h := NightClock.sky_hour()
	if absf(h - _hour) > 0.02:
		_hour = h
		_by_hour(h)
	var f := 1.0 + 0.16 * sin(_t * 7.3) + 0.1 * sin(_t * 17.1)
	for m in _embers:
		m.set_shader_parameter("level", 2.2 * f)
	if _fire_light:
		_fire_light.light_energy = lerpf(2.0, 5.0, _dusk) * f
		var cam := get_viewport().get_camera_3d()   # faded out by then (distance_fade_shadow), its shadow map was drawn all the same: 180 draw calls from Main Street
		_fire_light.shadow_enabled = cam != null and cam.global_position.distance_to(_fire_light.global_position) < FIRE_SHADOW
		if _fire_light.shadow_enabled:
			_fire_light.shadow_opacity = smoothstep(FIRE_SHADOW, FIRE_SHADOW * 0.7, cam.global_position.distance_to(_fire_light.global_position))
		_seat_light.light_energy = lerpf(0.3, 0.9, _dusk) * f


## Lamps from dusk to morning; the rooms warm by evening and dark once their people are in bed.
func _by_hour(h: float) -> void:
	var dusk := smoothstep(15.0, 18.0, h) * (1.0 - smoothstep(30.0, 31.5, h)) + 1.0 - smoothstep(6.5, 8.0, h)
	_dusk = dusk
	for m in _lamps:
		m.set_shader_parameter("level", lerpf(0.55, LAMP_LEVEL, dusk))
	for l in _lights:
		l.light_energy = float(l.get_meta("full")) * dusk
		l.visible = dusk > 0.01
	for r in _rooms:
		r[0].set_shader_parameter("level", lerpf(0.4, 1.25, dusk) * lerpf(0.10, 1.0, 1.0 - smoothstep(r[1], r[1] + 0.4, h)))


# ---------------------------------------------------------------- --road --check --only way (world.gd)

## Everything is there and lit, nothing solid hangs into the road, and the drives are open to walk up.
func check(road: Node3D) -> String:
	if homes.size() != HOMES or _rooms.size() < HOMES or _lights.size() < 14 or _fire_light == null:
		return "way: %d homes, %d lit rooms, %d lamps" % [homes.size(), _rooms.size(), _lights.size()]
	var space := get_world_3d().direct_space_state
	var clear := func(from: Vector3, to: Vector3, r: float, what: String) -> String:   # a ball as wide as what comes through, all the way along
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = r
		q.shape = ball
		q.transform = Transform3D(Basis(), road.global_transform * from)
		q.motion = road.global_transform.basis * (to - from)
		q.collision_mask = 1
		if space.cast_motion(q)[0] < 1.0:
			q.transform.origin += q.motion * space.cast_motion(q)[1]
			var hit := space.intersect_shape(q, 1)
			return "way: %s is blocked by %s" % [what, hit[0].collider.get_path() if hit else "something"]
		return ""
	for i in road.path.size() - 1:
		if road.path_s[i] < 446.0 or road.path_s[i] > 556.0:
			continue
		for lat in [-1.7, 1.7]:
			var side: Vector3 = (road.tangent(road.path_s[i]) as Vector3).cross(Vector3.UP) * lat
			for up in [1.2, 3.2]:
				var why: String = clear.call(road.path[i] + side + Vector3.UP * up, road.path[i + 1] + side + Vector3.UP * up, 0.9, "the road at %.0f m" % road.path_s[i])
				if why != "":
					return why
	for d: Transform3D in road.props_at["twdrive"]:
		var out := d.basis.z.normalized()
		var why: String = clear.call(d.origin + Vector3.UP * 0.95 + out * 3.0, d.origin + Vector3.UP * 0.95 - out * 1.2, 0.4, "the drive at %s" % d.origin)
		if why != "":
			return why
	return ""
