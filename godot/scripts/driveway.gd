class_name Driveway
extends DriveLane
## 2.0: the lane from the mountain road up to the yard gate, and everything along it (Kevin, 2026-12-11, "do everything").
## The lane itself is in inn_yard.glb (build_inn_yard.py): from z ZA it swings BEND metres west and back to the road, so
## the cabin hides behind the pines on the bend's inside until you round it. `cx(z)` is that curve; the forest, drifts, snow
## dress, the autopilot and this node all follow it. Along it (models from driveway.glb, build_driveway.py):
## - lantern posts about 7 m apart, alternating sides, lit at dusk like the town's lamps (LAMP_ON_BELOW);
## - orange-tipped plow markers on both banks every 6 m;
## - the ADA'S CABIN sign at the road end, its OPEN / CLOSED plank following the door sign (`n.open`), a gooseneck
##   lamp on its crossbar lighting the board at dusk;
## - the mailbox (clay_yard.glb Prop_mailbox) in the yard, by the path between the porch and the gate (MAIL_AT): its flag goes up when a letter has come (every other night);
##   E reads it: letters from guests who stayed (`g.mail`) with their gift, then the post (MAIL), now and then with a tip;
## - two rowans heavy with red berries by the bend (clay_rowan.glb), stepping stones on the bay-to-gate path;
## - the lay-by where guests park: each drives up from the road and noses into a slot (GuestCar, `ride`);
## - a deer's line of hoof prints across the lane each dawn (SnowTrails, seeded by the night);
## - DriveSnow: the lane fills in on snowy nights and the wagon or the shovel clears it.
## Add under the mountain inn's root (world coordinates; the inn sits at the origin).

const LIB := preload("res://assets/models/driveway.glb")
const MAIL_AT := Vector2(0.72, 9.1)   ## left of the path as you leave, between two of its lanterns; its door to the path
const LAMP_COL := Color(1.0, 0.72, 0.42)
const LAMP_ON_BELOW := 0.12   ## lamp.gd ON_BELOW: the sun's height under which lamps are lit
const MAIL := [   ## [from, lines, coins tucked in]
	["The Tollers", ["Dear keeper, we're home and the kids still talk about the soup.", "Keep that fire going. We'll be back when the snow comes again."], 3],
	["Valley Post", ["THE VALLEY POST: Ridge road plowed through to the pass. Drivers asked to mind the deer at dawn.", "Weather: snow tonight, clearing toward morning. Bring a shovel."], 0],
	["Hob Larkin", ["Keeper, a note from the route.", "Your lane's the prettiest on the mountain with those lanterns. Makes the last climb easy."], 0],
	["A traveler", ["I never got your name, but I slept better in your loft than I have all year.", "Here's a little something for the wood pile."], 4],
	["Maplewood Falls Council", ["To the keeper of the mountain cabin: the town thanks you for taking in the stranded on the night of the big storm.", "There is always a place for you down in Maplewood Falls."], 0],
	["Seed & Sundry", ["SEED & SUNDRY, Maplewood Falls. Winter catalogue enclosed: snow shovels, lamp oil, thick wool socks.", "Mention this card for a warm welcome."], 0],
	["Old Mrs. Penn", ["To whoever keeps Ada's cabin now: she'd be glad to see the windows lit.", "I watched them from the valley every winter for forty years."], 2],
	["The Tollers", ["We sent a postcard of the falls. The little one drew the cat on the back.", "Say hello to the cat for us."], 0],
]

var lamps: Array[Dictionary] = []      ## {light, mats, lantern (not the sign's)}
var markers := 0
var sign_open: Node3D
var sign_closed: Node3D
var mailbox: Node3D
var guest_cars: Array = []   ## GuestCar, one per slot in use
var drive_snow: DriveSnow
var hoof_prints := 0
var _src: Node
var _lit := -1


func _ready() -> void:
	name = "Driveway"
	add_to_group("driveway")
	drive_snow = DriveSnow.new()
	add_child(drive_snow)
	for f in 2:
		await get_tree().physics_frame   # the yard's colliders are in
	_src = LIB.instantiate()
	_lanterns()
	_markers()
	_sign()
	_mailbox()
	_rowans()
	_stones()
	_hoof_line(int(GameState.g.get("night", 1)))
	_process(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _src:
			_src.free()


# ---------------------------------------------------------------- placing

## A copy of a model from driveway.glb (or the clay mailbox), at lane-relative (x, z), turned ry, seated on the yard's ground.
func _put(prop: String, x: float, z: float, ry := 0.0, sink := 0.03) -> Node3D:
	var src_n := _src.get_node_or_null(prop) as Node3D
	var n: Node3D = Hands.clone_item(prop) if Hands.clay_file(prop) != "" else src_n.duplicate() if src_n else null
	if n == null:
		push_error("Driveway: no model " + prop)
		return null
	n.position = Vector3(x, 0.0, z)
	n.rotation.y = ry
	n.name = prop
	add_child(n, true)
	n.global_position.y = ground_y(x, z) - sink
	return n


## Hang the parts of `n` whose names start with one of `names` from a hook at `at`, all as one.
func _hang(n: Node3D, at: Vector3, names: Array, opts: Dictionary) -> void:
	var hook := Node3D.new()
	hook.name = "SwingHook"
	hook.position = at
	n.add_child(hook)
	for c in n.get_children():
		if c != hook and names.any(func(k): return String(c.name).begins_with(k)):
			c.reparent(hook)
	Swing.hang(hook, opts)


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
		Hands.glow_lantern(n, 0.0)   # until _process lights it; its layers are set before a light finds it
		var light := OmniLight3D.new()
		light.light_color = LAMP_COL
		Hands.lamp_light(light)
		light.light_energy = 1.6
		light.omni_range = 8.0
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		var at := n.find_child("LightAt", true, false) as Node3D
		(at if at else n).add_child(light)
		_hang(n, Vector3(-0.56, 1.88, 0), ["Lamp", "LightAt"], {"length": 0.26, "damp": 0.5, "air": 0.22, "free": 0.3})
		lamps.append({"light": light, "mats": [], "lantern": n})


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


## Copies of the named material on n's meshes, so they can glow on their own.
func _glow_mats(n: Node, mat_name: String, col := Color(1.0, 0.78, 0.5)) -> Array:
	var out := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name == mat_name:
				m = m.duplicate()
				m.emission_enabled = true
				m.emission = col
				mi.set_surface_override_material(s, m)
				out.append(m)
	return out


func _sign() -> void:
	var z := 50.6
	var n := _put("Drive_sign", cx(z) - DW / 2.0 - 2.1, z, 0.0, 0.1)
	if n == null:
		return
	var at := n.find_child("SignLightAt", true, false) as Node3D
	if at:   # the gooseneck lamp shines back and down onto the board's front
		var spot := SpotLight3D.new()
		spot.light_color = LAMP_COL
		spot.light_energy = 3.0
		spot.spot_range = 2.6
		spot.spot_angle = 42.0
		spot.shadow_enabled = false
		at.add_child(spot)
		spot.global_basis = Basis.looking_at(n.global_basis * Vector3(0, -cos(deg_to_rad(35.0)), -sin(deg_to_rad(35.0))))
		lamps.append({"light": spot, "mats": _glow_mats(n, "LampGlass")})
	var fixed := ["SPost", "SBarEnd", "SBarSnow", "SBar", "Lamp", "SignLightAt"]
	var chained := n.get_children().map(func(c): return String(c.name)).filter(func(c): return not fixed.any(func(f): return c.begins_with(f)))
	_hang(n, Vector3(0, 2.16, 0), chained, {"length": 0.5, "damp": 0.45, "air": 0.14, "most": 0.35, "axis": Vector3.RIGHT})
	sign_open = n.find_child("SignOpen", true, false) as Node3D
	sign_closed = n.find_child("SignClosed", true, false) as Node3D
	for sx in [-0.95, 0.95]:
		_post(n.to_global(Vector3(sx, 0, 0)), 0.09, 2.3)


func _mailbox() -> void:
	mailbox = _put("Prop_mailbox", MAIL_AT.x, MAIL_AT.y, PI / 2.0, 0.05)
	if mailbox == null:
		return
	_post(mailbox.global_position, 0.07, 1.1)
	var u := Usable.new()
	u.position = Vector3(0, 1.0, 0.1)
	u.radius = 1.8
	u.pick_height = 0.25
	u.pick_radius = 0.35
	u.label = func(): return "E: take mail" if has_mail() else "E: open"
	u.used.connect(func(_p): read_mail())
	mailbox.add_child(u)


func _rowans() -> void:
	for p in [["Drive_rowan1", cx(36.0) - DW / 2.0 - 3.2, 36.0, 0.4], ["Drive_rowan2", cx(25.0) + DW / 2.0 + 3.4, 25.0, 2.1]]:
		var n := _put(p[0], p[1], p[2], p[3], 0.08)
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
			_put(kinds[i % 3], p.x + nrm.x, p.y + nrm.y, i * 1.3, 0.025)   # bedded in, the top a couple of cm proud
			i += 1


# ---------------------------------------------------------------- guests' cars in the lay-by

const SLOT_Z := [43.8, 46.7, 49.6]   ## where each slot meets the lane's east edge (z): three cars nosed in, first nearest the inn
const SLOT_NOSE := 0.2               ## m clear between a parked car's nose and the lay-by's far edge
const GUEST_CAR := preload("res://scenes/car.tscn")


## Slot k: the car's middle (on y 0) facing nose-in, square to the lane. The lay-by's far edge runs with the lane, so its
## depth square to the lane is less than LAYBY[2]: march out until past it, then back off by the nose and half the car.
func slot(k: int) -> Transform3D:
	var zs: float = SLOT_Z[k]
	var t := Vector3(cx(zs + 0.5) - cx(zs - 0.5), 0, 1.0).normalized()   # along the lane, toward the road end
	var n := Vector3(t.z, 0, -t.x)                                        # square to it, east (into the lay-by)
	var e := Vector3(cx(zs) + DW / 2.0, 0, zs)
	var s := 0.0
	while s < 8.0:
		var p := e + n * s
		if p.x > cx(p.z) + DW / 2.0 + LAYBY[2]:
			break
		s += 0.02
	return Transform3D(Basis.looking_at(n, Vector3.UP), e + n * (s - SLOT_NOSE - GuestCar.NOSE))


## A car for guest `g` (guest.gd approach_door): their partner's, if it is just coming up the road with only them in it,
## else a new one into the nearest free slot. `lead`: seconds until they are due to knock. Null for a late traveler on foot, with every slot taken, or off the lane.
func ride(g: Node3D, lead := INF) -> GuestCar:
	if g.get_meta("late", false):
		return null   # the freezing late traveler came up through the snow on foot (night_flow.gd _add_late_guest)
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var mate: Guest = mgr.story.group_mate(g) if mgr and mgr.story else null
	var gr = g.data.get("group")
	if mate and gr and mate.data.get("group") == gr and gr.kind != "rivals" and mate.car and is_instance_valid(mate.car) 			and mate.car.state == "drive" and mate.car.riders.size() == 1:
		mate.car.riders.append(g)
		return mate.car
	var used := guest_cars.map(func(c): return c.slot)
	for k in SLOT_Z.size():
		if not used.has(k):
			var c := GUEST_CAR.instantiate()
			c.set_script(GuestCar)
			c.name = "GuestCar%d" % k
			c.slot = k
			c.riders = [g]
			add_child(c)
			var road: Node3D = null   # the mountain road zone, if world.gd has it streamed in
			for w in get_parent().get_children():
				if w is World:
					road = w.road
			c.setup(self, k, road if lead > GuestCar.ROAD_LEAD else null)   # short of time (the tutorial's first knock): from the lane's mouth
			guest_cars.append(c)
			return c
	return null


## The car of a guest who was here when the game was saved, in its slot already; two who came together share theirs.
func park_guest(g: Guest) -> void:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var mate: Guest = mgr.story.group_mate(g)
	g.car_out = true
	if mate and mate.car and g.data.group.kind != "rivals":
		g.car = mate.car
		return
	g.car = ride(g, 0.0)
	if g.car:
		g.car.arrive_parked()


## A new night: last night's cars are gone (Guests.clear_guests).
func clear_cars() -> void:
	for c in guest_cars:
		if is_instance_valid(c):
			c.queue_free()
	guest_cars.clear()


## A car already standing in slot k, doors shut, nobody in it (shots).
func park(k: int) -> GuestCar:
	var c := GUEST_CAR.instantiate()
	c.set_script(GuestCar)
	c.name = "GuestCar%d" % k
	c.slot = k
	add_child(c)
	c.setup(self, k, null)
	c.d = c.total
	c._fade = 1.0
	c._place(0.0)
	for mi in c._meshes:
		mi.transparency = 0.0
	c.state = "parked"
	guest_cars.append(c)
	return c


# ---------------------------------------------------------------- the mail

## A letter is waiting: from a guest who stayed (`g.mail`, MorningTally._letter), or one of MAIL.
func has_mail() -> bool:
	return not GameState.g.get("mail", []).is_empty() or _post_due()


## One of MAIL every other night from the second, until it is read.
func _post_due() -> bool:
	var night := int(GameState.g.get("night", 1))
	return night >= 2 and night % 2 == 0 and int(GameState.g.get("mailRead", 0)) < night


func mail_letter() -> Array:
	return MAIL[(int(GameState.g.get("night", 1)) / 2 - 1) % MAIL.size()]


## Takes the next letter out of the box, guests' first, with what came in it: [from, lines, coins, a note on the rest].
func take_mail() -> Array:
	var box: Array = GameState.g.get("mail", [])
	if box.is_empty():
		GameState.g["mailRead"] = int(GameState.g.get("night", 1))
		return mail_letter() + [""]
	var m: Dictionary = box.pop_front()
	match m.gift:
		"coins":
			return [m.from, [m.text], 4, ""]
		"stock":
			Pantry.add(2)
			return [m.from, [m.text], 0, "Two more pantry baskets came with it."]
	GameState.g.postcards.append({"from": m.from, "night": int(GameState.g.night)})
	return [m.from, [m.text], 0, "A postcard too. You tuck it in your notebook."]


func read_mail() -> void:
	if not has_mail():
		get_tree().call_group("hud", "note", "No mail tonight.")
		return
	var l := take_mail()
	Sfx.play("pick_paper")
	var mgr := get_tree().get_first_node_in_group("guests_mgr")
	var conv: Conversations = mgr.convo if mgr else null
	if conv == null or not conv.start_voice(String(l[0]), "a letter", l[1]):
		for s in l[1]:
			get_tree().call_group("hud", "note", "%s: %s" % [l[0], s])
	if int(l[2]) > 0:
		GameState.g["coins"] = int(GameState.g.coins) + int(l[2])
		GameState.g["earned"] = int(GameState.g.get("earned", 0)) + int(l[2])
		get_tree().call_group("hud", "coin_fly", int(l[2]))
		get_tree().call_group("hud", "note", "A few coins came with the letter. (+%d)" % int(l[2]))
	if l[3] != "":
		get_tree().call_group("hud", "note", l[3])
	if has_mail():
		get_tree().call_group("hud", "note", "There is more mail in the box.")


# ---------------------------------------------------------------- the deer's crossing

## A deer crossed the lane before dawn: a walking line of paired hoof prints from the woods on one side to the other, a new
## line each night (`night` seeds it). Kept to z 36..42, past the yard's own tracks.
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
		tr.stamp("hoof", NpcPrints.PADS.hoof, at.x, at.y, atan2(-d.x, -d.y), side)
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
				m.emission_energy_multiplier = 2.2 if on == 1 else 0.0
			if l.has("lantern"):
				Hands.glow_lantern(l.lantern, 1.5 * on)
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


## `--inn --check`: the lane's dressing is all there and stands on the ground, off the lane, and the lights follow the sky.
func check() -> String:
	for f in 6:
		await get_tree().physics_frame
	if lamps.size() < 6:
		return "%d lamps (want 6+: five posts and the sign)" % lamps.size()
	if markers < 10:
		return "%d plow markers (want 10+)" % markers
	if sign_open == null or sign_closed == null or mailbox == null:
		return "no sign plank or no mailbox"
	for n in get_children():
		if not (n is Node3D) or n is StaticBody3D or n == drive_snow or n.name.begins_with("GuestCar"):
			continue
		var p := (n as Node3D).global_position
		if n.name.begins_with("Drive_marker"):
			continue   # these stand on the banks' inner edge by design
		if n == mailbox:   # in the yard: by the path, its door to it, clear of the porch steps, the gate's swing and the walk itself
			if p.x < 0.3 or p.x > 1.1 or p.z < 7.0 or p.z > YardFence.FZ1 - 1.7 or (n.global_basis.z).x < 0.95:
				return "the mailbox stands at %s, facing %s" % [p, n.global_basis.z]
		elif on_lane(p.x, p.z, DW / 2.0 - 0.2) and not n.name.begins_with("Drive_stone"):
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
	var bad := _check_mail()
	if bad != "":
		return bad
	if hoof_prints < 20:
		return "the deer's crossing has %d prints (want 20+)" % hoof_prints
	bad = drive_snow.check()
	if bad != "":
		return bad
	bad = check_arrivals()
	if bad != "":
		return "guests' cars: " + bad
	bad = _check_undriven()
	if bad != "":
		return bad
	for k in 3:
		var a := cx(ZA + k * 10.0)
		if not on_lane(a, ZA + k * 10.0, 0.5):
			return "cx() and on_lane() disagree"
	return ""


## Deep snow on all that nobody plowed along the drive, boot prints on the rest (DriveLane.undriven through SnowTrails.wade), and
## a post-hole and a channel pressed into it.
func _check_undriven() -> String:
	if FENCE != Vector2(YardFence.FX, YardFence.FZ1):
		return "DriveLane.FENCE is not where the yard's fence is"
	var tr := SnowTrails.inst
	tr.flush()
	for p in [[10.6, 17.5, 1.0], [7.5, 23.0, 1.0], [-3.0, 14.0, 1.0], [cx(30.0) - 4.5, 30.0, 1.0], [cx(30.0) + 4.5, 30.0, 1.0], [cx(48.0) - 4.5, 48.0, 1.0],
			[cx(30.0), 30.0, 0.0], [cx(45.0) + DW / 2.0 + 2.0, 45.0, 0.0], [TRUCK.x, TRUCK.y, 0.0], [2.46, 11.9, 0.0], [-6.0, 7.0, 0.0], [-12.0, 2.0, 0.0]]:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p[0], 2.5, p[1]), Vector3(p[0], -2.0, p[1]), 0xffffffff, get_tree().get_nodes_in_group("player_car").map(func(c): return c.get_rid())))
		if hit.is_empty():
			return "no ground at %s" % [p]
		if p[2] == 0.0 and p[0] < FENCE.x and p[1] < FENCE.y and SnowTrails.is_deep(String(hit.collider.name)):   # a drift of the yard's own lies here
			continue
		var w := tr.wade(String(hit.collider.name), hit.position)
		if SnowTrails.is_deep(String(hit.collider.name)) and p[2] == 0.0 or absf(w - p[2]) > 0.02:
			return "the snow at (%.1f, %.1f) on %s is %.2f deep to wade, not %.0f" % [p[0], p[1], hit.collider.name, w, p[2]]
		if p[2] == 1.0:
			tr.posthole(p[0], p[1], 0.0)
			tr.plough(Vector2(p[0] + 1.0, p[1]), Vector2(p[0] + 1.4, p[1]))
			tr.plough(Vector2(p[0] + 1.3, p[1]), Vector2(p[0] + 1.7, p[1]))   # and on from there
			var got := [tr.depth_at(p[0], p[1] + 0.11), tr.depth_at(p[0] + 1.1, p[1]), tr.depth_at(p[0] + 1.6, p[1])]
			tr.clear_rect(p[0] - 1.0, p[0] + 3.0, p[1] - 1.0, p[1] + 1.0)
			if got[0] > -SnowTrails.WADE or maxf(got[1], got[2]) > -SnowTrails.WADE_DRAG * 0.9 or is_nan(tr.ground_at(p[0], p[1])):
				return "wading at (%.1f, %.1f) left %s" % [p[0], p[1], got]
	return ""


## Guests' letters come out of the box first, each with its gift, then the post; an empty box has its flag down.
func _check_mail() -> String:
	var g: Dictionary = GameState.g
	var keep := g.duplicate(true)
	g.night = 4
	g["mailRead"] = 0
	g.mail = []
	for gift in MorningTally.LETTER_GIFTS:
		g.mail.append({"from": "Hollis", "text": gift, "gift": gift})
	var stock := Pantry.of("potato")
	var cards: int = g.postcards.size()
	var got: Array = []
	while has_mail() and got.size() < 9:
		got.append(take_mail())
	var bad := ""
	if got.size() != 4 or got[0][1] != ["coins"] or got[0][2] != 4 or got[3][0] != MAIL[1][0]:
		bad = "the mailbox gave %s" % [got]
	elif Pantry.of("potato") != stock + 2 or g.postcards.size() != cards + 1:
		bad = "a letter's parcel or postcard went missing"
	g.clear()
	g.merge(keep)
	return bad


## `--inn --check` (guest_car.gd): stepped by hand in one frame, so nothing else runs between steps.
## - the slots lie inside the lay-by, a door's swing apart, noses short of its far edge;
## - with slots 1 and 2 taken, a lone guest's car comes up the lane past their tails and into slot 0 without touching
##   them, its wheels on the ground; they stay hidden until the door is open, climb out, the door shuts behind them,
##   they walk up the lane clear of every car and knock;
## - a couple shares one car, both get out by their own doors and both doors shut;
## - a car stops short of someone standing in its way, and goes on once they step aside.
func check_arrivals() -> String:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr == null:
		return "no Guests"
	for k in SLOT_Z.size():
		var xf := slot(k)
		for cx_ in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				var p := xf * Vector3(cx_ * 0.95, 0, cz * GuestCar.NOSE)
				if cz < 0.0 and (p.z < LAYBY[0] or p.z > LAYBY[1] or p.x > cx(p.z) + DW / 2.0 + LAYBY[2]):
					return "slot %d's nose sticks out of the lay-by at %s" % [k, p]
				if p.x < cx(p.z) + DW / 2.0 - 0.6:
					return "slot %d's tail reaches %.2f m into the lane" % [k, cx(p.z) + DW / 2.0 - p.x]
		if k > 0 and xf.origin.distance_to(slot(k - 1).origin) < 3.1:
			return "slots %d and %d are too close for a door (%.2f m)" % [k - 1, k, xf.origin.distance_to(slot(k - 1).origin)]
	mgr.clear_guests()
	park(1)
	park(2)
	var dt := 1.0 / 30.0
	var g := mgr.add_guest(mgr.generic_guest(), 0)
	g.knock_at = mgr.now + 56.0
	g.approach_door(0.0)
	var car: GuestCar = g.car
	if car == null or car.slot != 0:
		return "the lone guest got no car into slot 0 (%s)" % car
	car.manual = true
	car.ignore = get_tree().get_nodes_in_group("player_car")
	var seen_early := false
	var lock := 0.0   # its front wheels, of their full turn
	var steps := 0
	while g.state == "none" and steps < 30 * 150:
		steps += 1
		var was := car.global_transform
		car.step(dt)
		lock = maxf(lock, absf(car._steer.wheel))
		if CarSteer.slid(was, car.global_transform, GuestCar.AXLE):
			return "the car slid sideways at %s" % car.global_position
		g.approach_door(dt)
		if g.visible and not g.car_out:
			seen_early = true
		for c in guest_cars:
			if c != car and _overlap(car, c, 0.15):
				return "the arriving car touched %s at %s" % [c.name, car.global_position]
			if g.visible and g.car_out and (c != car or car.state == "parked") and _inside(c, g.global_position, 0.12):
				return "%s walked through %s at %s" % [g.data.name, c.name, g.global_position]
		if car.state == "drive" and car.d > 2.0 and car.d < car.total - 2.0:
			var gy := car.ground(car.global_position).y
			if absf(car.global_position.y - gy) > 0.12:
				return "the car floats or sinks (%.2f over the ground) at %s" % [car.global_position.y - gy, car.global_position]
	if seen_early:
		return "the guest showed before the car door was open"
	if g.state != "knocking":
		return "the guest never knocked (state %s, car %s, at %s after %.0f s)" % [g.state, car.state, g.global_position, steps * dt]
	if lock < 0.6 or absf(car._steer.wheel) > 0.15:
		return "turning in, the car's front wheels went to %.2f of their lock, and it stands with them at %.2f" % [lock, car._steer.wheel]
	if car.state != "parked" or car._door[0] > 0.0:
		return "the door was not shut behind them (car %s, door %.2f)" % [car.state, car._door[0]]
	if car.global_position.distance_to(slot(0).origin) > 0.2:
		return "the car stopped %.2f m from its slot" % car.global_position.distance_to(slot(0).origin)
	if steps * dt > GuestCar.SPAWN_S / GuestCar.SPEED + 65.0:
		return "the arrival took %.0f s" % (steps * dt)
	print("guest cars: parked and knocked in %.0f s" % (steps * dt))
	# a couple in one car
	mgr.clear_guests()
	var a := mgr.generic_guest()
	var b := mgr.generic_guest()
	a.group = {"kind": "couple", "a": a.key, "b": b.key}
	b.group = a.group
	var ga := mgr.add_guest(a, 0)
	var gb := mgr.add_guest(b, 1)
	for x in [ga, gb]:
		x.knock_at = mgr.now + 20.0
		x.approach_door(0.0)
	if ga.car == null or ga.car != gb.car or guest_cars.size() != 1:
		return "the couple did not share a car"
	car = ga.car
	car.manual = true
	car.ignore = get_tree().get_nodes_in_group("player_car")
	steps = 0
	while (ga.state == "none" or gb.state == "none") and steps < 30 * 120:
		steps += 1
		car.step(dt)
		ga.approach_door(dt)
		gb.approach_door(dt)
	if ga.state != "knocking" or gb.state != "knocking" or car._door[0] > 0.0 or car._door[1] > 0.0:
		return "the couple: %s / %s, doors %.2f %.2f" % [ga.state, gb.state, car._door[0], car._door[1]]
	if ga.global_position.distance_to(gb.global_position) < 0.5:
		return "the couple stand in one spot at the door"
	# someone in the way
	mgr.clear_guests()
	var gc := mgr.add_guest(mgr.generic_guest(), 0)
	gc.knock_at = mgr.now + 20.0
	gc.approach_door(0.0)
	car = gc.car
	if guest_cars.size() != 1:
		return "one guest, %d cars" % guest_cars.size()
	car.manual = true
	car.ignore = get_tree().get_nodes_in_group("player_car")
	for i in 60:
		car.step(dt)
	var stand := car.at(car.d + GuestCar.NOSE + 6.0)
	var walker := mgr.add_guest(mgr.generic_guest(), 1)   # someone on foot standing in its way
	walker.visible = true
	walker.global_position = stand
	for i in 30 * 6:
		car.step(dt)
	var nose := car.at(car.d + GuestCar.NOSE)
	var gap := Vector2(nose.x - stand.x, nose.z - stand.z).length()
	if car.v > 0.05 or gap < 1.0:
		return "it did not stop for someone in its way (speed %.2f, %.2f m off)" % [car.v, gap]
	walker.global_position = Vector3(0, 0, 0)   # steps aside (indoors)
	var d0 := car.d
	for i in 30 * 3:
		car.step(dt)
	if car.d - d0 < 1.0:
		return "it did not go on once the way was clear (state %s, v %.2f, blocked %.1f, at %s, d %.1f/%.1f)" % [car.state, car.v, car.blocked(), car.global_position, car.d, car.total]
	mgr.clear_guests()
	return ""


## Would car `a` (its body, plus `m`) touch car `b`?
func _overlap(a: Node3D, b: Node3D, m: float) -> bool:
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if _inside(b, a.global_transform * Vector3(sx * 0.95, 0, sz * GuestCar.NOSE), m):
				return true
	return false


func _inside(c: Node3D, p: Vector3, m: float) -> bool:
	var l := c.to_local(p)
	return absf(l.x) < 0.95 + m and absf(l.z) < GuestCar.NOSE + m

