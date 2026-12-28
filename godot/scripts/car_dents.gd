class_name CarDents
extends Node3D
## Crash damage, a child of drive_car. A hard knock marks the zone that touched (the blend shapes build_car.py makes), and
## more knocks make it worse, level 1 to 3: a bumper hangs from one end, then falls off onto the road; a wrecked nose leaves
## the hood ajar and the engine smoking. The windshield breaks in three stages with the front. Only looks: she always drives the same. The mechanic at
## the gas station puts it all right (garage.gd). Saved in `g.dents`, zone -> level.
## Design: docs/superpowers/specs/2026-12-19-mechanic-garage-design.md.

const ZONES := ["front", "rear", "left", "right", "side_left", "side_right", "rear_left", "rear_right"]
## Scratched paint, projected onto the crumpled surface: zone -> [car-local spot, the way the panel faces, width, tilt, the
## node it rides on ("" the car)]. The first shows from level 1, the next from level 2 and so on.
const SCRATCHES := {
	"front": [[Vector3(-0.05, 1.1, -1.7), Vector3(0, 1, -0.4), 0.55, 0.12, ""], [Vector3(-0.56, 0.62, -1.84), Vector3(0, 0, -1), 0.34, -0.3, ""]],
	"rear": [[Vector3(-0.5, 0.82, 2.42), Vector3(0, 0, 1), 0.42, 0.3, "Gate"], [Vector3(0.45, 1.1, 2.42), Vector3(0, 0, 1), 0.36, -0.2, "Gate"]],
	"left": [[Vector3(-0.92, 0.86, -1.72), Vector3(-1, 0, -0.2), 0.34, 0.18, ""]],
	"right": [[Vector3(0.92, 0.86, -1.72), Vector3(1, 0, -0.2), 0.34, -0.18, ""]],
	"side_left": [[Vector3(-0.94, 0.84, 0.05), Vector3(-1, 0, 0), 0.62, 0.08, "DoorL"], [Vector3(-0.94, 0.74, 0.35), Vector3(-1, 0, 0), 0.5, -0.15, "DoorL"]],
	"side_right": [[Vector3(0.94, 0.84, 0.1), Vector3(1, 0, 0), 0.62, -0.08, "DoorR"], [Vector3(0.94, 0.74, 0.38), Vector3(1, 0, 0), 0.5, 0.15, "DoorR"]],
	"rear_left": [[Vector3(-0.92, 0.84, 2.24), Vector3(-1, 0, 0.2), 0.34, -0.18, ""], [Vector3(-0.92, 1.1, 2.28), Vector3(-1, 0, 0.2), 0.3, 0.12, ""]],
	"rear_right": [[Vector3(0.92, 0.84, 2.24), Vector3(1, 0, 0.2), 0.34, 0.18, ""], [Vector3(0.92, 1.1, 2.28), Vector3(1, 0, 0.2), 0.3, -0.12, ""]],
}
## zone -> [its bumper, the plate lettering on it, the end it hangs from (car-local), rad it hangs]
const BUMPERS := {
	"front": ["BumperF", "PlateTextF", Vector3(0.75, 0.49, -1.95), 0.13],
	"rear": ["BumperR", "PlateTextR", Vector3(0.75, 0.48, 2.45), 0.1],
}
## The middle of each zone's face, car-local.
const SPOTS := {"front": Vector3(0, 0.7, -1.98), "rear": Vector3(0, 0.7, 2.5), "left": Vector3(-0.8, 0.75, -1.88), "right": Vector3(0.8, 0.75, -1.88),
	"side_left": Vector3(-0.96, 0.8, 0.1), "side_right": Vector3(0.96, 0.8, 0.1), "rear_left": Vector3(-0.8, 0.75, 2.42), "rear_right": Vector3(0.8, 0.75, 2.42)}
const LOOSE := ["SnowBrush", "SpareWheel"]   ## what sits close behind the tail: a dented one shoves them forward
const SHOVE := 0.06       ## m a level
const HIT := 6.0          ## m/s lost or gained across the ground within HISTORY ticks of touching something: one level
const HARD := 11.0        ## two levels
const SOFT := 3.0         ## a knock from here to HIT only thumps and shakes snow off
const HISTORY := 6        ## physics ticks (0.1 s): braking changes about 1 m/s in that
const SETTLE := 4         ## ticks after it crosses HIT that the knock is still growing
const COOLDOWN := 2.0     ## s, one crash is one knock
const COST := 4           ## coins a level at the garage
const AJAR := 0.13        ## rad a wrecked nose leaves the hood up; low enough to see over
const LOST := 60.0        ## m from the car that a fallen bumper is cleared away

var car: VehicleBody3D
var _marks := {}          ## zone -> its scratch decals
var _keys: Array = []     ## [mesh, blend shape index, zone, the level it is for]
var _broken: Array = []   ## [a broken part, zone, the level it shows at]: Broken_left_2, Grille_front_1, Mount_rear_3, DoorLTrim_3
var _rest := {}           ## node -> its own transform, for the bumpers and plates
var _smoke: ChimneySmoke
var _fallen: Array[RigidBody3D] = []
var _past: Array[Vector3] = []
var _cool := 0.0
var _peak := 0.0          ## the knock now growing, m/s
var _settle := 0
var _zone := ""
var _at := Vector3.ZERO   ## where the knock now growing touched, car-local
var _soft := 0.0          ## s until another soft knock is heard
var fx := CrashFx.new()


func _ready() -> void:
	car = get_parent()
	add_child(fx)
	car.contact_monitor = true
	car.max_contacts_reported = 8
	var model := car.get_node("Model")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for z in ZONES:
			for l in [1, 2, 3]:   # each zone has a shape for each level (build_car.py CREASED)
				var k: int = mi.find_blend_shape_by_name("%s_%d" % [z, l])
				if k >= 0:
					_keys.append([mi, k, z, l])
				if String(mi.name) in ["Broken_%s_%d" % [z, l], "Grille_%s_%d" % [z, l], "Mount_%s_%d" % [z, l], "Door%sTrim_%d" % ["L" if z == "side_left" else "R", l] if z.begins_with("side") else ""]:
					_broken.append([mi, z, l])
	for z in BUMPERS:
		for n in BUMPERS[z].slice(0, 2):
			_rest[n] = (model.find_child(n) as Node3D).transform
	for n in LOOSE:
		_rest[n] = (model.find_child(n) as Node3D).transform
	var tex := scratches()
	for z in SCRATCHES:
		_marks[z] = []
		for m in SCRATCHES[z]:
			var d := Decal.new()
			var out: Vector3 = m[1].normalized()   # a decal projects down its own -Y
			var across := out.cross(Vector3.UP).normalized()
			d.transform = Transform3D(Basis(across, out, across.cross(out)).rotated(out, m[3]), m[0])
			d.size = Vector3(m[2], 0.7 if m[4] == "" else 0.4, m[2] * 0.5)   # deep enough to reach the panel before and after it folds
			d.texture_albedo = tex[_marks[z].size() % 2]
			d.normal_fade = 0.25
			var on: Node3D = model.find_child(m[4]) if m[4] != "" else car
			if on != car:   # the doors and the gate are shut here: car-local to hinge-local
				d.transform = (car.global_transform.affine_inverse() * on.global_transform).affine_inverse() * d.transform
			on.add_child.call_deferred(d)
			_marks[z].append(d)
	_smoke = ChimneySmoke.make_puffs(2.2, 7.0, 0.5, 0.4, 0.34)
	_smoke.name = "HoodSmoke"
	_smoke.position = Vector3(0.25, 1.12, -1.75)
	_smoke.emitting = false
	car.add_child.call_deferred(_smoke)
	_show.call_deferred()


## Zone -> level (1 to 3); only the damaged ones. A save from before levels holds a list of zones: one level each.
func levels() -> Dictionary:
	var d = GameState.g.get_or_add("dents", {})
	if d is Array:
		var l := {}
		for z in d:
			l[z] = 1
		d = l
		GameState.g["dents"] = d
	return d


func level(z: String) -> int:
	return int(levels().get(z, 0))


## What the mechanic asks for putting it all right, in coins.
func cost() -> int:
	return COST * ZONES.reduce(func(sum, z): return sum + level(z), 0)


func mend_all() -> void:
	GameState.g["dents"] = {}
	for b in _fallen:
		if is_instance_valid(b):
			b.queue_free()
	_fallen.clear()
	_show()


## The zone of a point touched, in the car's space (-Z is the nose).
static func zone_at(p: Vector3) -> String:
	if p.z > -1.1 and p.z < 1.6:
		return "side_left" if p.x < 0.0 else "side_right"
	var nose := p.z < 0.0
	if absf(p.x) < 0.45:
		return "front" if nose else "rear"
	return ("" if nose else "rear_") + ("left" if p.x < 0.0 else "right")


## A knock on a zone, `n` levels worse, at `at` (car-local) and `speed` m/s.
func hit(z: String, n := 1, at := Vector3.INF, speed := 8.0) -> void:
	_cool = COOLDOWN
	var was := level(z)
	var now := mini(3, was + n)
	var broke := []
	if CrashFx.LAMPS.has(z) and was < 2 and now >= 2:
		broke = [z]
	elif z.begins_with("side") and now > was and now >= 2:
		broke = ["trim"]
	elif z == "front" and now > was and now >= 2:   # at 1 the glass only has a chip
		broke = ["windshield"]
	fx.burst(at if at.is_finite() else SPOTS[z], speed, true, broke)
	if now == was:
		return
	levels()[z] = now
	var said := "Ouch. One for the mechanic, down at Hollis Oil and Gas."
	if BUMPERS.has(z) and now == 3:
		_drop(z)
		said = "There goes the bumper. The mechanic at Hollis Oil and Gas will have another."
	_show()
	GameState.save_game(false)   # the picture would freeze the crash
	get_tree().call_group("hud", "note", said)


## The bumper comes off and tumbles away: a copy of it, bent as it is, on a body of its own.
func _drop(z: String) -> void:
	var src: MeshInstance3D = car.get_node("Model").find_child(BUMPERS[z][0])
	var box: AABB = src.mesh.get_aabb()
	var b := RigidBody3D.new()
	b.mass = 12.0
	var sh := CollisionShape3D.new()
	sh.shape = BoxShape3D.new()
	sh.shape.size = box.size * Vector3(0.95, 0.8, 0.7)
	b.add_child(sh)
	var mi := src.duplicate() as MeshInstance3D
	mi.transform = Transform3D(Basis.IDENTITY, -box.get_center())
	mi.visible = true
	b.add_child(mi)
	car.get_parent().add_child(b)
	b.global_transform = src.global_transform * Transform3D(Basis.IDENTITY, box.get_center())
	b.add_collision_exception_with(car)   # never under her own wheels
	b.linear_velocity = car.linear_velocity * 0.6 + Vector3.UP * 1.5
	b.angular_velocity = car.global_basis * Vector3(1.5, 0.8, 2.0)
	_fallen.append(b)


## Fine tapered scratches, drawn smooth: bare metal with a shadowed lower lip so they read as cut into the paint, a
## couple down to the brown primer.
static var _tex: Array = []

## The two scratch pictures, drawn once: the loading screen draws them on its worker thread (mountain_inn.gd prepare).
static func scratches() -> Array:
	if _tex.is_empty():
		_tex = [_scratches(1), _scratches(2)]
	return _tex


static func _scratches(seed_: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	for i in 13:
		var from := Vector2(rng.randf_range(30, 250), 128.0 + rng.randfn(0.0, 38.0))
		var to := from + Vector2(rng.randf_range(90, 230), rng.randf_range(-14, 14))
		var bend := rng.randf_range(-9, 9)
		var wide := rng.randf_range(1.2, 4.2)
		var metal := Color("7a5236") if i % 5 == 4 else Color("e4e6e8").darkened(rng.randf() * 0.2)
		for k in 400:
			var t := k / 399.0
			var p := from.lerp(to, t) + Vector2(0, sin(t * PI) * bend)
			var r := wide * pow(sin(t * PI), 0.6)
			for y in range(int(p.y - r - 3), int(p.y + r + 4)):
				for x in range(int(p.x - 2), int(p.x + 3)):
					if x < 0 or y < 0 or x >= 512 or y >= 256:
						continue
					var off := Vector2(x, y) - p
					var core := clampf(r - absf(off.y) + 0.5, 0.0, 1.0) * clampf(1.5 - absf(off.x), 0.0, 1.0)
					var lip := clampf(r * 0.7 - absf(off.y - r - 0.6) + 0.5, 0.0, 1.0) * clampf(1.5 - absf(off.x), 0.0, 1.0) * 0.6
					var c := metal if core >= lip else Color("2b1a0e")
					var alpha := maxf(core, lip)
					if alpha > img.get_pixel(x, y).a:
						img.set_pixel(x, y, Color(c, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _show() -> void:
	var model := car.get_node("Model")
	for k in _keys:   # every mesh a zone reaches has a blend shape of its name
		k[0].set_blend_shape_value(k[1], float(level(k[2]) == k[3]))
	for b in _broken:
		b[0].visible = level(b[1]) == b[2]
	model.find_child("Grille").visible = level("front") == 0
	for z in _marks:
		for i in _marks[z].size():
			_marks[z][i].visible = level(z) > i
	for side in {"left": "L", "right": "R"}:   # what the broken parts take the place of
		var s := "L" if side == "left" else "R"
		model.find_child("HeadLens" + s).visible = level(side) < 2
		model.find_child("HeadRing" + s).visible = level(side) < 3
		model.find_child("TailLens" + s).visible = level("rear_" + side) < 3
		model.find_child("Door%sTrim" % s).visible = level("side_" + side) < 2
	var tail: int = ["rear", "rear_left", "rear_right"].map(level).max()
	for n in LOOSE:
		model.find_child(n).transform = _rest[n].translated(Vector3(0, 0, -SHOVE * tail))
	for z in BUMPERS:
		var bumper: Node3D = model.find_child(BUMPERS[z][0])
		var plate: Node3D = model.find_child(BUMPERS[z][1])
		bumper.visible = level(z) < 3
		plate.visible = level(z) < 3
		var hang := Transform3D.IDENTITY
		if level(z) == 2:
			var at: Vector3 = BUMPERS[z][2]
			hang = Transform3D(Basis(Vector3.BACK, BUMPERS[z][3]), at) * Transform3D(Basis.IDENTITY, -at)
		bumper.transform = hang * _rest[BUMPERS[z][0]]
		var t: Transform3D = _rest[BUMPERS[z][1]]   # the lettering goes where its plate is pushed
		var slid := t.origin
		for end in ["", "left", "right"]:
			var zone: String = z if end == "" else ("" if z == "front" else "rear_") + end
			if level(zone) > 0:
				slid += (model.find_child("PlateDent_%s_%s_%d" % [BUMPERS[z][0][-1], zone, level(zone)]) as Node3D).position - t.origin
		plate.transform = hang * Transform3D(t.basis, slid)
	if car.parts:
		car.parts.rest_hood(AJAR if level("front") == 3 else 0.0)
		car.parts.crack(level("front"))


## The average spot where something other than the ground touches the car (car-local), or null.
func _touched() -> Variant:
	var st := PhysicsServer3D.body_get_direct_state(car.get_rid())
	var sum := Vector3.ZERO
	var n := 0
	for i in st.get_contact_count():
		if absf(st.get_contact_local_normal(i).y) < 0.7:
			sum += car.to_local(st.get_contact_local_position(i))
			n += 1
	return sum / n if n > 0 else null


func _physics_process(dt: float) -> void:
	_cool -= dt
	_soft -= dt
	_smoke.emitting = level("front") == 3 and car._engine_on > 0.1
	for b in _fallen.duplicate():
		if not is_instance_valid(b) or b.global_position.distance_to(car.global_position) > LOST:
			_fallen.erase(b)
			if is_instance_valid(b):
				b.queue_free()
	var v := car.linear_velocity
	_past.append(Vector3(v.x, 0.0, v.z))   # across the ground only: a bump in the road never dents
	if _past.size() > HISTORY:
		_past.pop_front()
	if not car.driving or _cool > 0.0:
		_settle = 0
		return
	var dv := _past[-1] - _past[0]
	if _settle > 0:
		_settle -= 1
		if dv.length() > _peak + 0.2:   # still growing
			_peak = dv.length()
			_settle = SETTLE
		if _settle == 0:
			if _peak > HIT:
				hit(_zone, 2 if _peak > HARD else 1, _at, _peak)
			elif _soft <= 0.0:
				_soft = 1.0
				fx.burst(_at, _peak, false)
	elif dv.length() > SOFT and car.get_contact_count() > 0:   # a teleport changes speed without touching anything
		var at: Variant = _touched()
		if at == null and dv.length() < HIT:
			return   # only the ground: a landing or a kerb
		_at = at if at != null else car.global_basis.inverse() * -dv.normalized() * 1.9   # run into a slope: the way she was going
		_zone = zone_at(_at)
		_peak = dv.length()
		_settle = SETTLE
