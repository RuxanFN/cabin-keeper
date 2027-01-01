class_name MinePeople
extends RoadPeople
## Glimmer Hollow's people, new here (sculpt_guests.py gemtrader, minerold, minergirl, mineryard): Beryl behind the gem shop's counter, Corin
## warming his hands at the brazier, Dunstan at the rock face down below and Tamsin on her lunch by the lift. E talks to them.
## And the Yeti, asleep on the furs in his den beside the lot, bare footprints up to its mouth. On a night he calls at the inn the furs are empty.
## RoadPeople gives the body, the poses and the talk; nothing here walks.

const NEAR_M := 90.0        ## m: built when the keeper comes this near
const FOLK := {
	"beryl": {"name": "Beryl Ashdown", "role": "The gem trader", "tripo": "gemtrader", "say": [
		"Rough stones sell, dear, but a good cut doubles them. The bench is right outside.",
		"I came for one season. That was nineteen winters ago. The hollow keeps you.",
		"Three cut gems and I'll set you a lamp for that cabin of yours. It never needs oil."]},
	"corin": {"name": "Corin Slate", "role": "Yard hand", "tripo": "mineryard", "say": [
		"Picks are on the rack. Bring it back, that's all we ask.",
		"See the big prints by the rocks? Tread soft over there. Somebody's sleeping.",
		"I haul, I stack, I keep this fire going. Best job on the mountain."]},
	"dunstan": {"name": "Old Dunstan", "role": "Miner", "tripo": "minerold", "say": [
		"Watch for the glint. Hit the glint on the tick and she'll come away clean.",
		"I saw it once. The Glimmer. Shone with every lantern out. Nobody believes me.",
		"The far pockets hold the good stuff. Too far for my knees."]},
	"tamsin": {"name": "Tamsin Reed", "role": "Miner", "tripo": "minergirl", "say": [
		"Lunch by the lake. You don't get that in an office.",
		"Colour tells you what's inside. Purple's amethyst, deep green's the one you want.",
		"New crystals every morning. Don't ask me how. Dunstan says the mountain's growing them for company."]},
}

var mine: Node3D
var dig := Transform3D()     ## in the cavern's space
var rest := Transform3D()
var _folk := {}              ## key -> {rig, xf, t, i, use, ...}
var _pick: Node3D
var _yeti: Guest
var _z_t := 1.0
var _printed := false


func _init(m: Node3D, digger: Transform3D, resting: Transform3D) -> void:
	mine = m
	dig = digger
	rest = resting
	name = "MinePeople"


func open() -> void:
	var fire: Array = CrystalMine.GEAR.filter(func(P): return P[0] == "fire")[0]
	_folk = {
		"beryl": {"xf": mine.clerk},
		"corin": {"xf": Transform3D(Basis(Vector3.UP, deg_to_rad(-115.0)), Vector3(fire[1] + 1.15, 0, fire[2] + 0.5))},
		"dunstan": {"xf": mine.cave.transform * dig, "deep": true},
		"tamsin": {"xf": mine.cave.transform * rest, "deep": true},
	}
	for k: String in _folk:
		var F: Dictionary = _folk[k]
		F.merge({"rig": {}, "t": randf() * 9.0, "i": 0})
		var u := Usable.new()
		u.position = (F.xf as Transform3D).origin + Vector3(0, 1.25, 0)
		u.radius = 2.2
		u.pick_radius = 0.45
		u.label = func(): return "" if F.rig.is_empty() or not F.rig.root.visible or GameState.ui_open else "E: talk to %s" % String(FOLK[k].name).trim_prefix("Old ").get_slice(" ", 0)
		u.used.connect(func(_p): _talk(k))
		add_child(u)
	(_folk.beryl as Dictionary)["clerk"] = true
	# Tamsin's bench and her lunch on it, and Dunstan's pick
	var gear := CrystalMine.YARD.instantiate()
	for P in [["seat", Transform3D(rest.basis, rest.origin)], ["lunch", Transform3D(rest.basis, rest.origin + rest.basis * Vector3(0.95, 0.0, 0.1))]]:
		var g := gear.find_child("NoColGear_" + P[0], true, false).duplicate() as MeshInstance3D
		g.transform = P[1]
		mine.cave.add_child(g)
		mine._dress(g, 0)
		if P[0] == "seat":
			CrystalMine.SOLID._box(g)
	gear.free()
	var gems := CrystalMine.GEMS.instantiate()
	_pick = gems.get_node("PickClay").duplicate()
	_pick.scale = Vector3.ONE * 0.95
	gems.free()
	add_child(_pick)
	_pick.visible = false
	var bed := Usable.new()
	bed.position = mine.den.transform * Vector3(0, 0.9, -1.5)
	bed.radius = 3.0
	bed.pick_radius = 1.0
	bed.label = func(): return "Shh. The Yeti is fast asleep" if _yeti and _yeti.visible else "Warm furs, and nobody home"
	add_child(bed)


func _talk(k: String) -> void:
	var F: Dictionary = _folk[k]
	var lines: Array = FOLK[k].say
	_say(FOLK[k].name, FOLK[k].role, lines[F.i % lines.size()])
	F.i += 1


func _process(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not Guest.warmed or _folk.is_empty():
		return
	dt = minf(dt, 0.1)
	var at := to_local(p.global_position)
	var near := at.length() < NEAR_M
	for k: String in _folk:
		var F: Dictionary = _folk[k]
		if near and F.rig.is_empty():
			F.rig = _person({"tripo": FOLK[k].tripo}, false)
			return   # one body a frame
		if F.rig.is_empty():
			continue
		var on: bool = near and (F.get("deep", false) == mine.cave.visible or not F.get("deep", false))
		F.rig.root.visible = on
		if on:
			F.t += dt
			call("_tick_" + k, F, at, dt)
	_pick.visible = not _folk.dunstan.rig.is_empty() and _folk.dunstan.rig.root.visible
	_tick_yeti(dt, near, at)


## Turned a little toward the keeper when close, the head more than the body. Returns the yaw used.
func _look(F: Dictionary, at: Vector3, dt: float, reach := 5.0) -> float:
	var fwd: Vector3 = F.xf.basis.z.normalized()
	var to: Vector3 = (at - F.xf.origin) * Vector3(1, 0, 1)
	var want := clampf(fwd.signed_angle_to(to, Vector3.UP), -1.0, 1.0) if to.length() < reach and to.length() > 0.3 else 0.25 * sin(F.t * 0.23)
	F["yaw"] = lerpf(F.get("yaw", 0.0), want, 1.0 - exp(-dt * 4.0))
	(F.rig.head as Node3D).rotation.y = F.yaw * 0.6
	return F.yaw


func _tick_beryl(F: Dictionary, at: Vector3, dt: float) -> void:
	var r: Dictionary = F.rig
	var y := _look(F, at, dt, 6.0)
	_face(r, F.xf.origin, (F.xf.basis.z as Vector3).normalized().rotated(Vector3.UP, y * 0.4))
	var busy := smoothstep(0.5, 0.8, sin(F.t * 0.5))   # now and then she turns a stone over on the counter
	_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.55 - 0.25 * busy, -0.55 + 0.03 * sin(F.t * 1.1)], [-1.0 + 0.25 * busy * sin(F.t * 4.0), -1.0])
	_plant(r, (global_transform * (F.xf.origin as Vector3)).y)


func _tick_corin(F: Dictionary, at: Vector3, dt: float) -> void:
	var r: Dictionary = F.rig
	_look(F, at, dt)
	_face(r, F.xf.origin, (F.xf.basis.z as Vector3).normalized())
	var t: float = F.t
	var rub := maxf(0.0, sin(t * 0.6)) > 0.7
	var stamp := 0.35 * maxf(0.0, sin(t * 2.2)) * float(fmod(t, 9.0) < 1.5)
	_pose(r, [-stamp, 0.0], [stamp * 1.6, 0.0], [-1.05, -1.05], [-0.35 - (0.25 * sin(t * 9.0) if rub else 0.0), -0.35 + (0.25 * sin(t * 9.0) if rub else 0.0)])
	_plant(r, (global_transform * (F.xf.origin as Vector3)).y)


## Dunstan at the face: pick up over his shoulder, down on the rock with a chink, a breather every few blows.
func _tick_dunstan(F: Dictionary, at: Vector3, dt: float) -> void:
	var r: Dictionary = F.rig
	_look(F, at, dt)
	_face(r, F.xf.origin, (F.xf.basis.z as Vector3).normalized())
	var cyc := fmod(F.t, 13.0)
	var swing := cyc < 9.0
	var u := fmod(cyc, 1.8) / 1.8 if swing else 0.0
	var up := smoothstep(0.05, 0.55, u) - smoothstep(0.66, 0.76, u)   # up slowly, down fast
	var bend := 0.10 + 0.22 * smoothstep(0.66, 0.78, u) * (1.0 - smoothstep(0.85, 1.0, u))
	if swing:
		_pose(r, [-0.18, 0.16], [0.16, 0.10], [lerpf(-0.95, -2.35, up), lerpf(-0.95, -2.35, up)], [lerpf(-0.35, -0.9, up), lerpf(-0.35, -0.9, up)])
	else:
		_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.55, -0.55], [-0.75, -0.75])
	for i in 2:   # both hands to the middle, one above the other on the handle
		(r.arms[i] as Node3D).rotation.z = (r.hang - 0.30) * (1.0 if i == 0 else -1.0)
	_torso(r, Vector3(bend if swing else 0.06, 0, 0))
	if swing and u > 0.74 and not F.get("hit", false):
		F["hit"] = true
		Sfx.play("nail", _hand(r, 1), 0.7, 0.9)
	elif u < 0.5:
		F["hit"] = false
	_plant(r, (global_transform * (F.xf.origin as Vector3)).y)
	# the handle runs from the lower hand through the upper; leaning, its head is on the floor before him
	var fwd: Vector3 = r.root.global_basis.z.normalized()
	var mid := (_hand(r, 0) + _hand(r, 1)) * 0.5
	var along: Vector3
	if swing:
		along = (_fore(r, 0) + _fore(r, 1)).normalized().rotated(r.root.global_basis.x.normalized(), lerpf(0.35, -0.75, up))
		_pick.global_transform = Transform3D(_square(along, fwd).scaled(Vector3.ONE * 0.95), mid - along * 0.16)
	else:
		var ground: Vector3 = r.root.global_position + fwd * 0.42
		along = (Vector3(ground.x, r.root.global_position.y, ground.z) - mid).normalized()
		_pick.global_transform = Transform3D(_square(along, fwd).scaled(Vector3.ONE * 0.95), mid - along * 0.08)


## A basis with +Y along `along` and +Z (the pick's long point) as near `front` as it can be.
static func _square(along: Vector3, front: Vector3) -> Basis:
	var x := along.cross(front).normalized()
	return Basis(x, along, x.cross(along))


## Tamsin sits on the bench, a leg swinging, sandwich to her mouth now and then.
func _tick_tamsin(F: Dictionary, at: Vector3, dt: float) -> void:
	var r: Dictionary = F.rig
	_look(F, at, dt)
	_face(r, F.xf.origin, (F.xf.basis.z as Vector3).normalized())
	var bite := smoothstep(0.75, 0.95, sin(F.t * 0.45))
	var kick := 0.12 * sin(F.t * 1.6)
	_pose(r, [-1.45, -1.45], [1.25 + kick, 1.35], [-0.65, lerpf(-0.60, -1.25, bite)], [-0.75, lerpf(-0.80, -1.75, bite)])
	(r.arms[1] as Node3D).rotation.z = 0.25 - r.hang
	r.root.global_position = global_transform * (F.xf.origin as Vector3) + Vector3.UP * (0.50 - r.hip_y + 0.07)


# ---------------------------------------------------------------- the Yeti

## At the inn tonight, or on his way: then the den is empty.
func _out_tonight() -> bool:
	var pv := get_tree().get_first_node_in_group("porch_visitors")
	return pv != null and ((pv.v != null and pv.v.kind == "yeti") or (pv.due != null and pv.due.kind == "yeti"))


func _tick_yeti(dt: float, near: bool, at: Vector3) -> void:
	var bed: Vector3 = mine.den.transform * (mine.den.find_child("Bed_0", true, false) as Node3D).position
	if _yeti == null:
		if not near:
			return
		_yeti = Guest.new()
		_yeti.data = {"look": {"costume": "yeti", "coat": 0x3F5E4A}, "key": "yeti", "name": "yeti"}
		add_child(_yeti)
		_yeti.build(true)
		_yeti.remove_from_group("guests")
	_yeti.visible = near and not _out_tonight()
	if near and not _printed and at.distance_to(bed) < 45.0:
		_printed = true
		_prints()
	elif at.distance_to(bed) > 70.0:
		_printed = false
	if not _yeti.visible:
		return
	_z_t -= dt
	_t_yeti += dt
	var br := sin(_t_yeti * 1.15)
	_yeti.lid_want = 1.0
	_yeti.torso.scale = Vector3(1.0 + 0.012 * br, 1.0, 1.0 + 0.045 * br)
	# on his back along the furs, his head on the pillows
	_yeti.basis = mine.den.basis * Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
	_yeti.position = bed + mine.den.basis * Vector3(0.15, 0.13, 0.0)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		(_yeti.legs[i] as Node3D).rotation = Vector3(-0.12 - 0.18 * i, 0, 0)
		(_yeti.knees[i] as Node3D).rotation.x = 0.30 + 0.25 * i
		(_yeti.arms[i] as Node3D).rotation = Vector3(-0.25 if i == 0 else 0.0, 0, s * (_yeti.arm_hang + (0.0 if i == 0 else 0.45)))
		(_yeti.elbows[i] as Node3D).rotation.x = -0.9 if i == 0 else -0.2   # one paw on his belly, one flung out
	_yeti.head.rotation = Vector3(0.22 + 0.03 * br, 0.25, 0.0)
	if _z_t <= 0.0:
		_z_t = 2.7
		if at.distance_to(bed) < 25.0:
			SleepZ.spawn(self, _yeti.head.global_position + Vector3(0, 0.55, 0), 1.7)
			Sfx.play("purr", _yeti.head.global_position, 0.9, 0.42)   # a snore: the cat's purr, slowed to a rumble


var _t_yeti := 0.0


## Great bare prints in the snow from the trees round to the den's mouth.
func _prints() -> void:
	if SnowTrails.inst == null:
		return
	var mouth: Vector3 = mine.den.transform * (mine.den.find_child("Mouth_0", true, false) as Node3D).position
	var way := Curve3D.new()
	way.add_point(mouth + Vector3(9.5, 0, -15.0))
	way.add_point(mouth + Vector3(8.5, 0, -5.0), Vector3(-0.5, 0, -4.0), Vector3(0.5, 0, 3.0))
	way.add_point(mouth + Vector3(-1.4, 0, 0), Vector3(4.5, 0, 0.2))
	var s := 0.0
	var side := 1.0
	while s < way.get_baked_length():
		var xf := way.sample_baked_with_rotation(s)
		var f := -xf.basis.z
		var w := global_transform * (xf.origin + f.cross(Vector3.UP).normalized() * side * 0.24)
		var wf := global_basis * f
		SnowTrails.inst.stamp("yeti", NpcPrints.PADS.yeti, w.x, w.z, atan2(-wf.x, -wf.z), side, Vector2(1.9, 1.9), 0.02)
		side = -side
		s += 0.85
