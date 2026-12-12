class_name Driveway
extends Node3D
## 2.0: the lane from the mountain road up to the yard gate, and everything along it (Kevin, 2026-12-11, "do everything").
## The lane itself is in inn_yard.glb (build_inn_yard.py): from z ZA it swings BEND metres west and back to the road, so
## the cabin hides behind the pines on the bend's inside until you round it. `cx(z)` is that curve; the forest, drifts, snow
## dress, the autopilot and this node all follow it. Along it (models from driveway.glb, build_driveway.py):
## - lantern posts every 8 m, alternating sides, lit at dusk like the town's lamps (LAMP_ON_BELOW), and ice luminarias dug
##   into the banks between them;
## - orange-tipped plow markers on both banks every 6 m;
## - the MOUNTAIN INN sign at the road end, its OPEN / CLOSED plank following the door sign (`n.open`);
## - the mailbox (props.gltf Prop_mailbox) across from it: its flag goes up when a letter has come (every other night);
##   E reads it (MAIL), and now and then a guest's thank-you has a tip folded in;
## - a lean-to woodshed beside the wagon's bay, a rowan with red berries at the bend, stepping stones on the bay-to-gate path;
## - guests' cars in the lay-by on busy nights (two or more guests in), swapped only while nobody is looking;
## - a deer's line of hoof prints across the lane each dawn (SnowTrails, seeded by the night);
## - DriveSnow: the lane fills in on snowy nights and the wagon or the shovel clears it.
## Add under the mountain inn's root (world coordinates; the inn sits at the origin).

const DX := 3.0               ## lane centre at the gate and the road (build_inn_yard.py DX)
const DW := 5.5               ## lane width
const Z0 := 12.5              ## the lane runs from the gate...
const Z1 := 52.0              ## ...to the road
const ZA := 20.0              ## the bend starts here...
const ZB := 52.0              ## ...and is straight again here
const BEND := -6.0            ## how far west it swings at its middle
const LAYBY := [40.5, 50.0, 3.2]   ## the guests' pull-off east of the lane: z from, z to, depth
const BAY_OPEN := 26.0        ## the east bank is open from the gate to here (the wagon's bay; build_inn_yard.py BAY + 8.5)
const PATH := [Vector2(7.4, 14.4), Vector2(6.3, 13.3), Vector2(5.1, 12.5), Vector2(3.6, 12.0), Vector2(2.4, 11.75)]   ## bay to gate
## Pines on the bend's inside that screen the cabin from the road end (Forest plants them with its own): [x, z, scale]
## (three stand right on the sightline from the road end to the porch, at the berm's outer foot)
const SCREEN := [[3.6, 31.5, 1.15], [5.2, 35.0, 1.3], [1.85, 33.6, 1.15], [1.9, 36.2, 1.2], [2.1, 38.0, 1.1], [5.4, 27.8, 0.95], [7.0, 32.2, 1.1]]
const LIB := preload("res://assets/models/driveway.glb")
const LAMP_COL := Color(1.0, 0.72, 0.42)
const LAMP_ON_BELOW := 0.12   ## lamp.gd ON_BELOW: the sun's height under which lamps are lit
const MAIL := [   ## [from, lines, coins tucked in]
	["The Tollers", ["Dear keeper, we're home and the kids still talk about the soup.", "Keep that fire going. We'll be back when the snow comes again."], 3],
	["Valley Post", ["THE VALLEY POST: Ridge road plowed through to the pass. Drivers asked to mind the deer at dawn.", "Weather: snow tonight, clearing toward morning. Bring a shovel."], 0],
	["Hob Larkin", ["Keeper, a note from the route.", "Your lane's the prettiest on the mountain with those lanterns. Makes the last climb easy."], 0],
	["A traveler", ["I never got your name, but I slept better in your loft than I have all year.", "Here's a little something for the wood pile."], 4],
	["Maplewood Falls Council", ["To the keeper of the mountain inn: the town thanks you for taking in the stranded on the night of the big storm.", "There is always a place for you down in Maplewood Falls."], 0],
	["Seed & Sundry", ["SEED & SUNDRY, Maplewood Falls. Winter catalogue enclosed: snow shovels, lamp oil, thick wool socks.", "Mention this card for a warm welcome."], 0],
	["Old Mrs. Penn", ["To whoever keeps Ada's cabin now: she'd be glad to see the windows lit.", "I watched them from the valley every winter for forty years."], 2],
	["The Tollers", ["We sent a postcard of the falls. The little one drew the cat on the back.", "Say hello to the cat for us."], 0],
]

var lamps: Array[Dictionary] = []      ## {light, mats, flame}
var markers := 0
var sign_open: Node3D
var sign_closed: Node3D
var mailbox: Node3D
var guest_cars: Array[Node3D] = []
var drive_snow: DriveSnow
var hoof_prints := 0
var _src: Node
var _props: Node
var _lit := -1
var _t := 0.0


## Where the lane's centre is at z (the bend: a sin² swell, so it leaves the gate and meets the road straight).
static func cx(z: float) -> float:
	var t := clampf((z - ZA) / (ZB - ZA), 0.0, 1.0)
	return DX + BEND * pow(sin(PI * t), 2.0)


## The lane's heading at z, as a yaw (0 runs along +Z).
static func yaw_at(z: float) -> float:
	return atan2(cx(z + 0.5) - cx(z - 0.5), 1.0)


## Is (x, z) on the lane or within `margin` of its centre line? From the gate on out, along the road too (it runs on at DX).
static func on_lane(x: float, z: float, margin: float) -> bool:
	return z > 4.0 and absf(x - cx(clampf(z, Z0, Z1))) < margin


## Is (x, z) in the lay-by (plus `margin`)?
static func in_layby(x: float, z: float, margin := 0.0) -> bool:
	var e := cx(z) + DW / 2.0
	return z > LAYBY[0] - margin and z < LAYBY[1] + margin and x > e - margin and x < e + LAYBY[2] + margin


func _ready() -> void:
	name = "Driveway"
	add_to_group("driveway")
	drive_snow = DriveSnow.new()
	add_child(drive_snow)
	for f in 2:
		await get_tree().physics_frame   # the yard's colliders are in
	_src = LIB.instantiate()
	_props = OutsideProps.LIB.instantiate()
	_lanterns()
	_markers()
	_luminarias()
	_sign()
	_mailbox()
	_leanto()
	_rowans()
	_stones()
	_guest_cars()
	_hoof_line(int(GameState.g.get("night", 1)))
	_process(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for s in [_src, _props]:
			if s:
				s.free()


# ---------------------------------------------------------------- placing

## A copy of a model from driveway.glb (or props.gltf), at lane-relative (x, z), turned ry, seated on the yard's ground.
func _put(prop: String, x: float, z: float, ry := 0.0, sink := 0.03, lib: Node = null) -> Node3D:
	var src_n := (lib if lib else _src).get_node_or_null(prop) as Node3D
	if src_n == null:
		push_error("Driveway: no model " + prop)
		return null
	var n := src_n.duplicate() as Node3D
	n.position = Vector3(x, 0.0, z)
	n.rotation.y = ry
	n.name = prop
	add_child(n, true)
	n.global_position.y = ground_y(x, z) - sink
	return n


## The top of the yard's ground (terrain, lane, banks) at (x, z), by a ray down onto the yard's colliders.
func ground_y(x: float, z: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -3.0, z))
	for i in 8:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return 0.0
		if String(hit.collider.name).begins_with("Yard_"):
			return hit.position.y
		q.exclude = q.exclude + [hit.rid]
	return 0.0


func _post(at: Vector3, r: float, h: float) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	c.shape = s
	b.add_child(c)
	b.name = "DrivePost"
	add_child(b)
	b.global_position = at + Vector3.UP * h / 2.0


func _bank_open(side: float, z: float) -> bool:
	return side > 0 and (z < BAY_OPEN or (z > LAYBY[0] - 1.0 and z < LAYBY[1] + 1.0))


func _lanterns() -> void:
	# about 7 m apart; east only past the bay's swing and, by the lay-by, out past the parked cars so they stand in its light
	for zs in [[16.0, -1.0, 1.9], [27.5, 1.0, 1.9], [34.0, -1.0, 1.9], [41.0, -1.0, 1.9], [45.5, 1.0, LAYBY[2] + 0.7]]:
		var z: float = zs[0]
		var side: float = zs[1]
		var x: float = cx(z) + side * (DW / 2.0 + zs[2])
		var n := _put("Drive_lantern", x, z, yaw_at(z) + (PI if side < 0 else 0.0), 0.05)   # the crook (the model's -X) over the lane
		if n == null:
			continue
		_post(n.global_position, 0.1, 2.0)
		var light := OmniLight3D.new()
		light.light_color = LAMP_COL
		light.light_energy = 1.6
		light.omni_range = 8.0
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		var at := n.find_child("LightAt", true, false) as Node3D
		(at if at else n).add_child(light)
		lamps.append({"light": light, "mats": _glow_mats(n, "LampGlass") + _glow_mats(n, "LuminFlame")})


func _markers() -> void:
	var z := Z0 + 2.0
	while z < Z1 - 0.5:
		for side in [-1.0, 1.0]:
			if _bank_open(side, z):
				continue
			var n := _put("Drive_marker", cx(z) + side * (DW / 2.0 + 0.4), z, 0.0, 0.12)
			if n:
				n.rotation = Vector3(sin(z * 1.7) * 0.05, z, cos(z * 2.3) * 0.05)   # knocked a touch out of true
				markers += 1
		z += 6.0


func _luminarias() -> void:
	var side := 1.0
	var z := Z0 + 4.0
	while z < Z1 - 1.0:
		if not _bank_open(side, z):
			var n := _put("Drive_luminaria", cx(z) + side * (DW / 2.0 + 0.32), z, z * 0.7, 0.04)
			if n:
				var light := OmniLight3D.new()
				light.light_color = Color(1.0, 0.68, 0.36)
				light.light_energy = 0.55
				light.omni_range = 1.8
				light.shadow_enabled = false
				light.position = Vector3(0, 0.16, 0)
				n.add_child(light)
				var mats := _glow_mats(n, "LuminFlame")
				for mi in n.find_children("*", "MeshInstance3D", true, false):   # the ice: see-through, the candle glowing through it
					for s in mi.mesh.get_surface_count():
						var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
						if m and m.resource_name == "DrvIce":
							m = m.duplicate()
							m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
							m.albedo_color.a = 0.55
							m.emission_enabled = true
							m.emission = Color(0.9, 0.62, 0.35)
							m.emission_energy_multiplier = 0.0
							mi.set_surface_override_material(s, m)
							mats.append(m)
				lamps.append({"light": light, "mats": mats})
		side = -side
		z += 4.0


## Copies of the named material on n's meshes, so they can glow on their own.
func _glow_mats(n: Node, mat_name: String) -> Array:
	var out := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name == mat_name:
				m = m.duplicate()
				m.emission_enabled = true
				m.emission = Color(1.0, 0.78, 0.5)
				mi.set_surface_override_material(s, m)
				out.append(m)
	return out


func _sign() -> void:
	var z := 50.6
	var n := _put("Drive_sign", cx(z) - DW / 2.0 - 2.1, z, 0.0, 0.1)
	if n == null:
		return
	sign_open = n.find_child("SignOpen", true, false) as Node3D
	sign_closed = n.find_child("SignClosed", true, false) as Node3D
	for sx in [-0.95, 0.95]:
		_post(n.to_global(Vector3(sx, 0, 0)), 0.09, 2.3)


func _mailbox() -> void:
	var z := 51.3
	mailbox = _put("Prop_mailbox", cx(z) + DW / 2.0 + 1.0, z, 0.0, 0.05, _props)
	if mailbox == null:
		return
	_post(mailbox.global_position, 0.07, 1.1)
	var u := Usable.new()
	u.position = Vector3(0, 1.0, 0.1)
	u.radius = 1.8
	u.pick_height = 0.25
	u.pick_radius = 0.35
	u.label = func(): return "E: check the mail" if has_mail() else "E: look in the mailbox"
	u.used.connect(func(_p): read_mail())
	mailbox.add_child(u)


func _leanto() -> void:
	var n := _put("Drive_leanto", 11.6, 17.4, -PI / 2.0, 0.04)   # open side to the bay
	if n == null:
		return
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.3, 1.8, 2.75)
	c.shape = s
	b.add_child(c)
	b.position = Vector3(11.6, n.global_position.y + 0.9, 17.4)
	add_child(b)
	_post(n.to_global(Vector3(1.75, 0, -0.9)), 0.22, 0.5)   # the chopping stump


func _rowans() -> void:
	for p in [[cx(36.0) - DW / 2.0 - 3.2, 36.0, 0.4], [cx(25.0) + DW / 2.0 + 3.4, 25.0, 2.1]]:
		var n := _put("Drive_rowan", p[0], p[1], p[2], 0.08)
		if n:
			_post(n.global_position, 0.13, 3.0)


func _stones() -> void:
	var kinds := ["Drive_stone1", "Drive_stone2", "Drive_stone3"]
	var i := 0
	for k in PATH.size() - 1:
		var a: Vector2 = PATH[k]
		var b: Vector2 = PATH[k + 1]
		var steps := maxi(1, roundi(a.distance_to(b) / 0.72))
		for j in steps:
			var p := a.lerp(b, (j + 0.5) / steps)
			var nrm := (b - a).normalized().orthogonal() * (0.09 if i % 2 else -0.09)   # a little left, a little right
			_put(kinds[i % 3], p.x + nrm.x, p.y + nrm.y, i * 1.3, 0.0)
			i += 1


# ---------------------------------------------------------------- guests' cars in the lay-by

func _guest_cars() -> void:
	var car_scene := load("res://scenes/car.tscn") as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411 + int(GameState.g.get("night", 1)) * 7
	for k in 3:
		var z: float = LAYBY[0] + 1.9 + k * 3.0
		var n := car_scene.instantiate() as Node3D
		n.set_script(null)   # parked: car.gd's street driving is not used
		n.name = "GuestCar%d" % k
		add_child(n)
		n.global_position = Vector3(cx(z) + DW / 2.0 + LAYBY[2] * 0.5, ground_y(cx(z) + DW / 2.0 + 1.6, z) + 0.02, z)
		n.rotation.y = yaw_at(z) + (0.0 if k % 2 else PI) + rng.randf_range(-0.06, 0.06)   # nosed in either way, not quite square
		var paint: Color = RoadTraffic.PAINTS[rng.randi() % RoadTraffic.PAINTS.size()]
		var pm: StandardMaterial3D = null
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as StandardMaterial3D
				if m and m.resource_name == "CarPaint":
					if pm == null:
						pm = m.duplicate()
						pm.albedo_color = paint
					mi.set_surface_override_material(i, pm)
		for l in ["HeadlightL", "HeadlightR"]:
			var hl := n.get_node_or_null(l) as Node3D
			if hl:
				hl.visible = false
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED
		guest_cars.append(n)


## How many cars belong in the lay-by: one for each guest past the first (the first walked up from the valley), up to 3.
func cars_wanted() -> int:
	var mgr := get_tree().get_first_node_in_group("guests_mgr")
	var n: int = mgr.guests.size() if mgr else 0
	return clampi(n - 1, 0, 3)


func _update_cars() -> void:
	var want := cars_wanted()
	var shown := guest_cars.filter(func(c): return c.visible).size()
	if want == shown:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:   # swap only while nobody can see the lay-by: far off, or looking away
		var mid := Vector3(cx(45.0) + DW / 2.0 + 1.6, 1.0, 45.0)
		var to := mid - cam.global_position
		if to.length() < 70.0 and (-cam.global_basis.z).dot(to.normalized()) > 0.2:
			return
	for k in guest_cars.size():
		var on := k < want
		guest_cars[k].visible = on
		guest_cars[k].process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


# ---------------------------------------------------------------- the mail

## A letter is waiting: one every other night from the second, until it is read.
func has_mail() -> bool:
	var night := int(GameState.g.get("night", 1))
	return night >= 2 and night % 2 == 0 and int(GameState.g.get("mailRead", 0)) < night


func mail_letter() -> Array:
	return MAIL[(int(GameState.g.get("night", 1)) / 2 - 1) % MAIL.size()]


func read_mail() -> void:
	if not has_mail():
		get_tree().call_group("hud", "note", "Nothing in the mailbox tonight. Hob's sled tracks run on past it.")
		return
	var night := int(GameState.g.get("night", 1))
	GameState.g["mailRead"] = night
	var l := mail_letter()
	Sfx.play("pickup")
	var mgr := get_tree().get_first_node_in_group("guests_mgr")
	var conv: Conversations = mgr.convo if mgr else null
	if conv == null or not conv.start_voice(String(l[0]), "a letter", l[1]):
		for s in l[1]:
			get_tree().call_group("hud", "note", "%s: %s" % [l[0], s])
	if int(l[2]) > 0:
		GameState.g["coins"] = int(GameState.g.coins) + int(l[2])
		GameState.g["earned"] = int(GameState.g.get("earned", 0)) + int(l[2])
		get_tree().call_group("hud", "coin_fly", int(l[2]))
		get_tree().call_group("hud", "note", "A few coins were folded in with the letter. (+%d)" % int(l[2]))


# ---------------------------------------------------------------- the deer's crossing

## A deer crossed the lane before dawn: a walking line of paired hoof prints from the woods on one side to the other, a new
## line each night (`night` seeds it). Kept to z 36..42 so its trail texels (25.6 m tiles) land past the yard's own tracks.
func _hoof_line(night: int) -> void:
	var tr := SnowTrails.inst
	if tr == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + night * 13
	var z0 := rng.randf_range(36.0, 42.0)
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var p := Vector2(cx(z0) - dir * 11.0, z0)
	var head := (0.0 if dir > 0 else PI) + rng.randf_range(-0.35, 0.35)
	var side := 1.0
	tr.ahead = SnowTrails.FILL * 1.2
	while absf(p.x - cx(p.y)) < 11.5:
		head += rng.randf_range(-0.1, 0.1)
		var d := Vector2(cos(head), sin(head))
		p += d * 0.42
		side = -side
		var at := p + Vector2(-d.y, d.x) * 0.09 * side
		tr.stamp("hoof", NpcPrints.PADS.hoof, at.x, at.y, atan2(-d.x, -d.y), side, 1.0)
		hoof_prints += 1
	tr.ahead = 0.0


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	var on := int(NightSky.sun_direction(NightClock.sky_hour()).y < LAMP_ON_BELOW)
	if on != _lit:
		_lit = on
		for l in lamps:
			l.light.visible = on == 1
			for m in l.mats:
				m.emission_energy_multiplier = (2.2 if m.resource_name != "DrvIce" else 0.6) if on == 1 else 0.0
	if sign_open and sign_closed:
		var open := bool(GameState.n.get("open", false))
		sign_open.visible = open
		sign_closed.visible = not open
	if mailbox:
		var mail := has_mail()
		var flag := mailbox.find_child("Flag", true, false) as Node3D
		if flag:
			flag.rotation.x = lerpf(flag.rotation.x, -PI / 2.0 if mail else 0.0, minf(1.0, dt * 4.0))
		var env := mailbox.find_child("Envelope", true, false) as Node3D
		if env:
			env.visible = mail
	_t += dt
	if _t > 2.0:
		_t = 0.0
		_update_cars()


## `--inn --check`: the lane's dressing is all there and stands on the ground, off the lane, and the lights follow the sky.
func check() -> String:
	for f in 6:
		await get_tree().physics_frame
	if lamps.size() < 10:
		return "%d lamps and luminarias (want 10+)" % lamps.size()
	if markers < 10:
		return "%d plow markers (want 10+)" % markers
	if sign_open == null or sign_closed == null or mailbox == null:
		return "no sign plank or no mailbox"
	for n in get_children():
		if not (n is Node3D) or n is StaticBody3D or n == drive_snow or n.name.begins_with("GuestCar"):
			continue
		var p := (n as Node3D).global_position
		if n.name.begins_with("Drive_marker") or n.name.begins_with("Drive_luminaria"):
			continue   # these stand on the banks' inner edge by design
		if on_lane(p.x, p.z, DW / 2.0 - 0.2) and not n.name.begins_with("Drive_stone"):
			return "%s stands on the lane at %s" % [n.name, p]
		var g := ground_y(p.x, p.z)
		if absf(p.y - g) > 0.25:
			return "%s floats or sinks at %s (ground %.2f)" % [n.name, p, g]
	GameState.n["open"] = true
	_process(0.0)
	if not sign_open.visible or sign_closed.visible:
		return "the road sign does not follow the door sign"
	GameState.n["open"] = false
	_process(0.0)
	if hoof_prints < 20:
		return "the deer's crossing has %d prints (want 20+)" % hoof_prints
	var bad: String = drive_snow.check()
	if bad != "":
		return bad
	for k in 3:
		var a := cx(ZA + k * 10.0)
		if not on_lane(a, ZA + k * 10.0, 0.5):
			return "cx() and on_lane() disagree"
	return ""
