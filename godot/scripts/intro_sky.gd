class_name IntroSky
extends Node3D
## What flies along with the train in the opening (Kevin, 2026-12-28): a plane with its banner, hot air balloons, a skein of geese and a few small birds,
## in sight in every view of the ride. arrival.gd adds it and calls step() once the camera is set. VIEWS places everything by the coach, so it stays in the window however fast the
## train goes; each view has its own places, and the cuts between them hide the move. Pictures: `-- --inn --arrival --mute --opening-shots <dir>` with `ARRIVAL_AT`.

const GEESE := "res://assets/models/clay_geese.glb"
const KIND := "Plane_bipe"                 ## the one whose pilot sits out in the weather
const ADS := ["WELCOME TO MAPLEWOOD FALLS", "COME IN FOR COCOA"]   ## over the valley, and at dusk over the snowfields
## For each of Arrival.SHOTS: [from, to] over the view, in metres from the keeper's coach: x to the right, y over the rails, z back along the train. The plane's place is
## its nose's, and its banner runs some 75 m back from there. INF: not in that view.
## The balloons do not come along (Kevin, 2026-12-28): each hangs far off, where it was from the coach as the view began, and the train goes by it.
const VIEWS := [
	{"plane": [Vector3(9, 15, 34), Vector3(9, 14, -34)], "balloons": [], "geese": [Vector3(6, 11, -12), Vector3(4, 9, -26)], "birds": INF},
	{"plane": [Vector3(82, 20, -44), Vector3(82, 21, -56)], "balloons": [], "geese": [Vector3(-26, 2, 8), Vector3(-26, 2, 0)], "birds": INF},
	{"plane": [Vector3(100, -6, -26), Vector3(100, -5, -90)], "balloons": [Vector3(330, -22, -210), Vector3(270, 7, -120), Vector3(150, 12, -150), Vector3(240, -26, -60)], "geese": [Vector3(34, -5, -5), Vector3(34, -5, -13)], "birds": INF},
	{"plane": [Vector3(82, 20, -44), Vector3(82, 21, -56)], "balloons": [Vector3(210, -18, -150), Vector3(240, -26, -60), Vector3(180, 6, -90), Vector3(120, 0, -180), Vector3(330, -25, 30)], "geese": [Vector3(27, 1, -20), Vector3(27, 2, -4)], "birds": [Vector3(9, 1.0, -7), Vector3(9, 1.2, -1)]},
	{"plane": [Vector3(82, 20, -44), Vector3(82, 21, -56)], "balloons": [], "geese": [Vector3(-14, 9, -38), Vector3(-14, 11, -46)], "birds": INF},
	{"plane": [Vector3(45, 9.5, -18), Vector3(45, 10, -50)], "balloons": [], "geese": [Vector3(-26, 7, 8), Vector3(-26, 7, 0)], "birds": INF},
	{"plane": [Vector3(45, 9.5, -18), Vector3(45, 10, -50)], "balloons": [Vector3(90, 7, -90)], "geese": [Vector3(26, 1.5, -4), Vector3(26, 1.5, -9)], "birds": INF}]
const ONE_SIDE := [1, 4, 5]               ## the views that look away from the valley: the plane and the balloons keep to its side (Kevin, 2026-12-28), so they are not in these
const KINDS := ["Sunrise", "Quilt", "Pines", "Stars", "Sunrise"]   ## of the balloons
const WIND := 0.8                          ## m/s they drift
const SKEIN := 9                           ## geese
const FLOCK := 6                           ## small birds
const BEAT := 2.1                          ## of a goose's wings, a second
const BURN := Vector2(7.0, 1.8)            ## s from one blast of a burner to the next, and how long it lasts

var plane: AdPlane
var balloons: Array = []                   ## BalloonField.craft_of()
var geese: Array = []                      ## {root, wings: [[wing, tip, side]], off, beat}
var birds: Array = []                      ## Birds.Bird
var _planes: Array[AdPlane] = []           ## one for each of ADS
var _skein := Node3D.new()
var _a: Arrival
var _t := 0.0


func _init(a: Arrival) -> void:
	name = "IntroSky"
	_a = a


func _ready() -> void:
	for ad: String in ADS:
		var p := AdPlane.new(KIND, ad)
		p.sound.max_distance = 300.0
		p.sound.volume_db = -14.0          # under Grandma Ada's letter
		add_child(p)
		p.visible = false
		_planes.append(p)
	var lib := BalloonField.MODEL.instantiate()
	Fair.dress(lib)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(0.9, 0.42, 0.10)
	for kind: String in KINDS:
		var b := BalloonField.craft_of(lib, kind)
		add_child(b.craft)
		var flames: Array = b.flame.find_children("*", "MeshInstance3D", true, false)
		if b.flame is MeshInstance3D:
			flames.append(b.flame)
		for mi: MeshInstance3D in flames:
			mi.material_override = fire       # the fair's bulb paint is for the night: by day it was a white glare
		balloons.append(b)
	lib.free()
	add_child(_skein)
	var goose := (load(GEESE) as PackedScene).instantiate()
	for i in SKEIN:                        # a V, one arm longer, nobody quite in line
		var g := goose.find_child("Goose_Body", true, false).duplicate() as Node3D
		g.scale = Vector3.ONE * 1.5
		_skein.add_child(g)
		var row := (i + 1) / 2
		var arm := -1.0 if i % 2 else 1.0
		if i == SKEIN - 1:                 # the last of the short arm has gone over to the long one
			row += 1
			arm = -1.0
		var r := RandomNumberGenerator.new()
		r.seed = 40 + i
		geese.append({"root": g, "off": Vector3(arm * row * 2.5 + r.randf_range(-0.9, 0.9), arm * row * 0.6 + r.randf_range(-1.4, 1.4), row * 3.0 + r.randf_range(-1.3, 1.3)),
			"beat": r.randf(), "rate": r.randf_range(0.88, 1.14), "own": r.randf_range(0.0, 50.0),
			"wings": [[g.find_child("Goose_WingL", true, false), g.find_child("Goose_TipL", true, false), 1.0], [g.find_child("Goose_WingR", true, false), g.find_child("Goose_TipR", true, false), -1.0]]})
	goose.free()
	for i in FLOCK:
		var b := Birds.Bird.new()
		var m := Hands.clone_item("Prop_bird")
		b.g = Node3D.new()
		b.g.add_child(m)
		b.g.scale = Vector3.ONE * 1.4
		add_child(b.g)
		b.wl = m.find_child("WingL", true, false)
		b.wr = m.find_child("WingR", true, false)
		b.fph = i * 1.9
		birds.append(b)


## Along with the train's line, level: -Z the way it goes. Its heading is taken over 60 m, or everything a hundred metres out would jerk with each bend.
## `back`: as it was when the coach was that many metres short of here.
func _along(back := 0.0) -> Transform3D:
	var tr := _a.train
	var s: float = tr.u - (tr.cars[2].z - tr.front) - back
	var way := tr.point(minf(s + 30.0, tr.track_s[-1])) - tr.point(maxf(s - 30.0, 0.0))
	return tr.global_transform * Transform3D(Basis.looking_at(Vector3(way.x, 0, way.z)), tr.point(s))


## [from, to] of `what` in this view, `k` of the way through it; INF when it is not in it.
func place(what: String, i: int, k: float) -> Vector3:
	var v = VIEWS[i][what]
	return (v[0] as Vector3).lerp(v[1], k) if v is Array else Vector3.INF


func step(dt: float) -> void:
	_t += dt
	var riding := _a.t < _a.pull_in()
	visible = riding
	var i := _a.shot()
	plane = _planes[0 if _a.t < Arrival.RIDE else 1]
	for p in _planes:
		p.visible = riding and p == plane
		p.sound.stream_paused = not p.visible
	if not riding:
		return
	var till: float = Arrival.SHOTS[i + 1] if i + 1 < Arrival.SHOTS.size() else _a.pull_in()
	var k := clampf((_a.t - Arrival.SHOTS[i]) / (till - Arrival.SHOTS[i]), 0.0, 1.0)
	var on := _along()
	var ahead := on.basis * Basis(Vector3.UP, PI)   # the models' noses are +Z
	plane.pose(Transform3D(ahead, on * place("plane", i, k)), dt)
	var night := Fair.dusk(NightClock.sky_hour())
	var hung := _along((_a.t - Arrival.SHOTS[i]) * ValleyTrain.SPEED)
	var spots: Array = VIEWS[i].balloons
	for n in balloons.size():
		var b: Dictionary = balloons[n]
		b.craft.visible = n < spots.size()
		if not b.craft.visible:
			continue
		var sway := Vector3(0.012 * sin(_t * 0.6 + n), n * 1.3, 0.012 * sin(_t * 0.45 + n))
		b.craft.global_transform = Transform3D(Basis.from_euler(sway), hung * (spots[n] + Vector3(0, 0, WIND * (_a.t - Arrival.SHOTS[i]))) + Vector3.UP * sin(_t * 0.3 + n) * 1.5)
		var hot := 1.0 - smoothstep(BURN.y - 0.4, BURN.y, fposmod(_t + n * 1.7, BURN.x))
		var flick := hot * (0.9 + 0.1 * sin(_t * 31.0))
		b.flame.visible = hot > 0.03
		b.flame.scale = Vector3(1.0, 0.35 + 0.75 * flick, 1.0)
		b.mat.set_shader_parameter("day", 1.0 - 0.5 * night)
		for mi: MeshInstance3D in b.cloth:
			mi.set_instance_shader_parameter("burn", lerpf(0.25, 1.0, night) * flick + 0.16 * night)
	_skein.global_transform = Transform3D(on.basis, on * place("geese", i, k))
	for g in geese:
		_beat(g)
	var flock := place("birds", i, k)
	for b: Birds.Bird in birds:
		b.g.visible = flock.is_finite()
		if b.g.visible:
			_flit(b, on, flock)


## Down with the whole wing open, up with the hand folding; now and then one glides a moment.
func _beat(g: Dictionary) -> void:
	var p: float = (_t * BEAT * g.rate + g.beat) * TAU
	var push := 1.0 - 0.85 * smoothstep(0.55, 0.85, sin(_t * 0.5 * g.rate + g.own))
	var up := (0.10 + 0.62 * sin(p)) * push + 0.10 * (1.0 - push)
	var fold := -0.10 - 0.42 * maxf(0.0, cos(p)) * push + 0.18 * minf(0.0, cos(p)) * -push
	var at := _wander(g.own + _t)
	var to := _wander(g.own + _t + 0.4) - at   # it leans and turns the way it slides
	var lean := Basis.from_euler(Vector3(-0.35 * to.y, PI - 0.45 * to.x, 0.7 * to.x))
	g.root.transform = Transform3D(lean.scaled(Vector3.ONE * 1.5), g.off + at + Vector3(0, -0.07 * sin(p), 0))
	for w in g.wings:
		w[0].rotation.z = w[2] * up
		w[1].rotation.z = w[2] * fold


## How far one has strayed from its place in the skein.
func _wander(t: float) -> Vector3:
	return Vector3(0.9 * sin(t * 0.43) + 0.4 * sin(t * 0.97 + 1.0), 1.0 * sin(t * 0.55 + 2.0) + 0.3 * sin(t * 1.3), 1.1 * sin(t * 0.37 + 4.0) + 0.4 * sin(t * 0.83))


## The small ones bound along: a few quick beats up, wings shut, down again.
func _flit(b: Birds.Bird, on: Transform3D, mid: Vector3) -> void:
	var at := func(t: float) -> Vector3:
		var p := b.fph
		return mid + Vector3(3.0 * sin(t * 0.7 + p * 1.3), 1.5 * sin(t * 0.9 + p * 2.1) + 0.22 * sin(t * 5.2 + p), 6.0 * sin(t * 0.45 + p))
	var here: Vector3 = at.call(_t)
	var v: Vector3 = (at.call(_t + 0.05) - here) / 0.05 + Vector3(0, 0, -9.0)
	b.g.global_transform = Transform3D((on.basis * Basis.looking_at(-v)).scaled(Vector3.ONE * 1.4), on * here)
	var rising := cos(_t * 5.2 + b.fph) > -0.2
	Birds.wings(b, 1.0 if rising else 0.15, 0.25 + 0.85 * sin(_t * 62.0 + b.fph) if rising else 0.0)


## --title --check: through the whole ride the plane or its banner, a balloon and the geese are in the picture with no hill before them, and nothing flies
## through the ground. What the coach itself hides (its walls, in the views from outside the window) this does not see. Leaves the ride in its last view.
func check() -> String:
	var bad := PackedStringArray()
	for i in Arrival.SHOTS.size():
		var till: float = Arrival.SHOTS[i + 1] if i + 1 < Arrival.SHOTS.size() else _a.pull_in()
		var far_off: bool = VIEWS[i].balloons.is_empty()   # a balloon seen: once a view is enough
		for k: float in [0.15, 0.5, 0.85]:
			_a.t = lerpf(Arrival.SHOTS[i], till, k)
			_a._move(_a.t)
			_a._view()
			step(0.0)
			var hull := [plane.global_position]
			for b in range(12, int(plane.length), 6):
				hull.append(plane.to_global(Vector3(0, 0, -b)))
			var flock := geese.map(func(g): return g.root.global_position)
			var bags := balloons.filter(func(b): return b.craft.visible).map(func(b): return b.craft.global_position + Vector3.UP * 9.0)
			far_off = far_off or bags.any(func(p): return _hides(p) == "")
			for q in [["plane", [] if i in ONE_SIDE else hull, 2.3], ["geese", flock, 0.8], ["balloon", bags, 9.0]]:   # [what, where, m it needs over the ground]
				if q[0] != "balloon" and q[1] and not q[1].any(func(p): return _hides(p) == ""):
					bad.append("%s out of sight at %.1f s (%s)" % [q[0], _a.t, _hides(q[1][0])])
				for p: Vector3 in q[1]:
					var under := _hit(p + Vector3.UP * 300.0, p + Vector3.DOWN * q[2])
					if under and _hides(p) != "outside the picture":
						bad.append("%s at %.1f s, %s from the coach: %s reaches %.1f m over it" % [q[0], _a.t, (_along().affine_inverse() * p).round(), under.collider.name, under.position.y - p.y])
						break
		if not far_off:
			bad.append("no balloon in sight in view %d" % i)
	return ", ".join(bad)


## What keeps the camera from seeing `p`: "" for nothing.
func _hides(p: Vector3) -> String:
	var q := _a.cam.global_transform.affine_inverse() * p   # (is_position_in_frustum asks for where the camera was drawn last)
	var half := -q.z * tan(deg_to_rad(_a.cam.fov / 2.0))
	if half <= 0.0 or absf(q.y) > half or absf(q.x) > half * 16.0 / 9.0:
		return "outside the picture"
	var hit := _hit(_a.cam.global_position, p)
	return "behind %s" % hit.collider.name if hit else ""


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
