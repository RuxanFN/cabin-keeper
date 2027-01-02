class_name IntroSky
extends Node3D
## What is in the sky over the train in the opening (Kevin, 2026-12-28; Christian, 2027-01-01): hot air balloons far off, and, only while the keeper looks out of the window
## (Arrival.SHOTS' last), a plane with its banner that overtakes the train, and real birds about their own business. Nothing keeps pace with the train: the balloons hang
## where they are, and every bird flies a way laid in the world (FLIGHTS). arrival.gd adds it and calls step() once the camera is set.
## Pictures: `-- --inn --arrival --mute --opening-shots <dir>` with `ARRIVAL_AT`.

const KIND := "Plane_bipe"                 ## the one whose pilot sits out in the weather
const AD := "WELCOME TO MAPLEWOOD FALLS"
const WINDOW := 3                          ## the one of Arrival.SHOTS that looks out of the keeper's window
## All places are metres from the keeper's coach: x to the right, y over the rails, z back along the train. The plane's nose over that view, seen from the coach: its banner
## runs some 75 m back from there.
const PLANE := [Vector3(82, 20, 26), Vector3(82, 21, -124)]
## For each of Arrival.SHOTS, where the balloons are as it begins. They do not come along (Kevin, 2026-12-28): the train goes by them.
const BALLOONS := [[], [], [Vector3(330, -22, -210), Vector3(270, 7, -120), Vector3(150, 12, -150), Vector3(240, -26, -60)],
	[Vector3(210, -18, -150), Vector3(240, -26, -60), Vector3(180, 6, -90), Vector3(120, 0, -180), Vector3(330, -25, 30)]]
## The birds, their ways measured from where the coach is as WINDOW begins: [model, how many, size, m/s, s into the view they start, m they keep apart, the way].
const FLIGHTS := [
	["Prop_crow", 6, 2.2, 10.0, -4.5, 2.6, [Vector3(62, 18, -104), Vector3(44, 14, -92), Vector3(28, 10.5, -82), Vector3(17, 8.6, -73), Vector3(12.5, 7.8, -64), Vector3(16, 8, -56), Vector3(23, 8.6, -56), Vector3(26, 9, -64), Vector3(21, 8.4, -71), Vector3(14.5, 7.6, -66), Vector3(14, 7.4, -56), Vector3(22, 7.2, -49), Vector3(38, 6, -47), Vector3(66, 3, -50), Vector3(100, -2, -58)]],   # in from the hills, once round over the trees, and off over the valley
	["Prop_crow", 2, 2.2, 8.5, 3.0, 2.0, [Vector3(34, 13.5, -96), Vector3(24, 9.5, -86), Vector3(14, 6.1, -77), Vector3(10, 4.9, -68), Vector3(13, 5.1, -60), Vector3(22, 7.5, -60), Vector3(34, 12.5, -68), Vector3(50, 18.5, -80)]],   # two come down for a look at the train, and up and away
	["Prop_bird", 7, 2.5, 7.5, 2.0, 1.1, [Vector3(26, -3, -42), Vector3(16, 0, -46), Vector3(9, 2.2, -52), Vector3(7, 2.9, -59), Vector3(9, 2.4, -66), Vector3(16, 0.5, -70), Vector3(28, -4, -72), Vector3(44, -10, -70)]],   # small ones up over the rail and down again
]
const KINDS := ["Sunrise", "Quilt", "Pines", "Stars", "Sunrise"]   ## of the balloons
const WIND := 0.8                          ## m/s they drift
const BURN := Vector2(7.0, 1.8)            ## s from one blast of a burner to the next, and how long it lasts

var plane: AdPlane
var balloons: Array = []                   ## BalloonField.craft_of()
var birds: Array = []                      ## {b (Birds.Bird), path, speed, from (s into the view), size, small}
var _a: Arrival
var _t := 0.0


func _init(a: Arrival) -> void:
	name = "IntroSky"
	_a = a


func _ready() -> void:
	plane = AdPlane.new(KIND, AD)
	plane.sound.max_distance = 300.0
	plane.sound.volume_db = -14.0          # under Grandma Ada's letter
	add_child(plane)
	plane.visible = false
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
	var r := RandomNumberGenerator.new()
	r.seed = 40
	for f in FLIGHTS:
		for i in int(f[1]):
			var b := Birds.Bird.new()
			var m := Hands.clone_item(f[0])
			b.g = Node3D.new()
			b.g.add_child(m)
			b.g.visible = false
			add_child(b.g)
			b.wl = m.find_child("WingL*", true, false)   # the crow's are WingL_002: three birds share the file
			b.wr = m.find_child("WingR*", true, false)
			(m.find_child("Legs*", true, false) as Node3D).visible = false   # drawn in
			b.fph = r.randf()
			var way := []
			for p: Vector3 in f[6]:   # each its own line of it
				way.append(p + Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 0.5), r.randf_range(-1, 1)) * float(f[5]))
			var path := Curve3D.new()
			for p in Birds.bake(way):
				path.add_point(p)
			birds.append({"b": b, "path": path, "speed": float(f[3]) * r.randf_range(0.94, 1.06), "from": float(f[4]) + i * 0.28, "size": float(f[2]), "small": f[0] == "Prop_bird"})


## Along with the train's line, level: -Z the way it goes. Its heading is taken over 60 m, or everything a hundred metres out would jerk with each bend.
## `back`: as it was when the coach was that many metres short of here.
func _along(back := 0.0) -> Transform3D:
	var tr := _a.train
	var s: float = tr.u - (tr.cars[2].z - tr.front) - back
	var way := tr.point(minf(s + 30.0, tr.track_s[-1])) - tr.point(maxf(s - 30.0, 0.0))
	return tr.global_transform * Transform3D(Basis.looking_at(Vector3(way.x, 0, way.z)), tr.point(s))


func step(dt: float) -> void:
	_t += dt
	var riding := _a.t < Arrival.RIDE
	visible = riding
	var i := _a.shot()
	var out := riding and i == WINDOW
	plane.visible = out
	plane.sound.stream_paused = not out
	if not riding:
		return
	var on := _along()
	if out:
		var k: float = (_a.t - Arrival.SHOTS[i]) / (Arrival.RIDE - Arrival.SHOTS[i])
		plane.pose(Transform3D(on.basis * Basis(Vector3.UP, PI), on * (PLANE[0] as Vector3).lerp(PLANE[1], k)), dt)   # the models' noses are +Z
	var night := Fair.dusk(NightClock.sky_hour())
	var hung := _along((_a.t - Arrival.SHOTS[i]) * ValleyTrain.SPEED)
	var spots: Array = BALLOONS[i]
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
	for q in birds:
		q.b.g.visible = out and _fly(q, hung, _a.t - Arrival.SHOTS[WINDOW])


## One of them `t` s into the view, on its way in `hung`; false before it starts and once it is gone.
func _fly(q: Dictionary, hung: Transform3D, t: float) -> bool:
	var s: float = (t - q.from) * q.speed
	var path: Curve3D = q.path
	if s <= 0.0 or s >= path.get_baked_length():
		return false
	var b: Birds.Bird = q.b
	var p := path.sample_baked(s)
	var v := path.sample_baked(s + 1.5) - path.sample_baked(s - 1.5)
	var next := path.sample_baked(s + 4.0) - path.sample_baked(s + 1.0)
	var lean := clampf(wrapf(atan2(next.x, next.z) - atan2(v.x, v.z), -PI, PI) * -1.6, -0.8, 0.8)   # into the bend
	var beat := _t + b.fph * 9.0
	if q.small:   # a few quick beats up, wings shut, down again
		p.y += 0.25 * sin(beat * 5.2)
		var rising := cos(beat * 5.2) > -0.2
		Birds.wings(b, 1.0 if rising else 0.15, 0.25 + 0.85 * sin(beat * 62.0) if rising else 0.0)
	elif fposmod(beat, 3.6) > 2.3 or absf(lean) > 0.45:   # round on spread wings
		Birds.wings(b, 1.0, lerpf(b.flap, 0.16 + 0.04 * sin(beat * 2.0), 0.15))
	else:
		Birds.wings(b, 1.0, lerpf(b.flap, 0.2 + 0.75 * sin(beat * 20.0), 0.5))
	b.g.global_transform = hung * Transform3D((Basis.looking_at(-v) * Basis(Vector3.BACK, lean)).scaled(Vector3.ONE * float(q.size)), p)
	return true


## --title --check: the plane and the birds are in the view out of the window and in no other. There the banner is to be read, every flight is seen, none of it
## keeps pace with the train, or flies through the ground; and a balloon is in sight in the views into the valley. Leaves the ride in its last view.
func check() -> String:
	var bad := PackedStringArray()
	if birds.any(func(q): return q.b.wl == null or q.b.wr == null):
		bad.append("a bird has no wings to open")
	for i in Arrival.SHOTS.size():
		var till: float = Arrival.SHOTS[i + 1] if i + 1 < Arrival.SHOTS.size() else Arrival.RIDE
		var far_off: bool = BALLOONS[i].is_empty()
		var seen := {}
		var was := {}   ## where from the coach each was, second by second
		for s in range(1, int(till - Arrival.SHOTS[i]) + 1):
			_a.t = Arrival.SHOTS[i] + s - 0.5
			_a._move(_a.t)
			_a._view()
			step(0.0)
			var back := _along().affine_inverse()
			var flying := {}
			if plane.is_visible_in_tree():
				flying["the plane"] = [plane.global_position, 2.3]
				if plane.ends().all(func(p): return _hides(p) == ""):
					seen["the banner"] = true
			for n in birds.size():
				if birds[n].b.g.is_visible_in_tree():
					flying["bird %d" % n] = [birds[n].b.g.global_position, 0.8]
			for n in balloons.size():
				if balloons[n].craft.visible:
					var p: Vector3 = balloons[n].craft.global_position + Vector3.UP * 9.0
					far_off = far_off or _hides(p) == ""
					_clear_of_ground(bad, "balloon %d" % n, p, 9.0)
			if i != WINDOW and flying:
				bad.append("%s is about in view %d" % [flying.keys()[0], i])
			for k: String in flying:
				var p: Vector3 = flying[k][0]
				if _hides(p) == "":
					seen[k] = true
				_clear_of_ground(bad, k, p, flying[k][1])
				var at: Array = was.get_or_add(k, [])
				if at.size() > 1 and (back * p).distance_to(at[-2]) < 6.0:   # over two seconds: a bird going round goes the train's way for a moment
					bad.append("%s keeps pace with the train at %.1f s" % [k, _a.t])
				at.append(back * p)
		if i == WINDOW:
			if not seen.has("the banner"):
				bad.append("the banner is never whole in the window")
			for n in birds.size():
				if not seen.has("bird %d" % n):
					bad.append("bird %d is never seen" % n)
		if not far_off:
			bad.append("no balloon in sight in view %d" % i)
	return ", ".join(bad)


func _clear_of_ground(bad: PackedStringArray, what: String, p: Vector3, over: float) -> void:
	var under := _hit(p + Vector3.UP * 300.0, p + Vector3.DOWN * over)
	if under and _hides(p) != "outside the picture":
		bad.append("%s at %.1f s, %s from the coach: %s reaches %.1f m over it" % [what, _a.t, (_along().affine_inverse() * p).round(), under.collider.name, under.position.y - p.y])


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
