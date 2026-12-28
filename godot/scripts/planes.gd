class_name Planes
extends Node3D
## Little clay planes (Christian, 2026-12-25): on a clear day one putters over wherever the keeper is every minute or two, a yellow Cub, a
## biplane or one on skis, and every other one tows somebody's advertisement in tall clay letters. The keeper is always on the plane's left,
## the side the letters read from. It crosses in a straight line, clear of the hills under it, and is gone. mountain_inn.gd adds this at the
## world root, so they fly over the road and the town too. By night they fly without a banner, under their lights: red on the left
## wingtip, green on the right, white on the tail and a red beacon blinking under the belly. Models: clay_planes.glb (blender/build_planes.py), engine: the propeller loop in assets/sfx/guitar/plane.wav.

const MODEL := "res://assets/models/clay_planes.glb"
const KINDS := ["Plane_cub", "Plane_bipe", "Plane_ski"]
const ADS := ["LOOSE STRINGS MUSIC", "SUMMIT PIES HOT PIZZA", "EAT AT BURGER MOOSE", "FLANNEL + FUR SALE", "TALL PINES PETS", "PIXEL PINES ARCADE",
	"FRESH SCOOPS TODAY", "MAPLE DINER PIE", "RENT A TAPE", "HI MOM!", "MARRY ME DEB!", "LET IT SNOW!"]
const EVERY := Vector2(60.0, 150.0)   ## s from one gone to the next
const SPEED := 26.0                   ## m/s
const REACH := 470.0                  ## m from where it appears to its nearest point, and on to where it goes
const OVER := 42.0                    ## m above the keeper, more where the hills need it
const CLEAR := 24.0                   ## m above the ground under it
const ASIDE := Vector2(36.0, 66.0)    ## m to the side at its nearest
const LETTER := 1.7                   ## times the model's 1.7 m: they are read from far below
const FAR_LIGHT := preload("res://shaders/far_light.gdshader")
## model -> its left wingtip (the biplane's lower one: that hides the upper from below) and just behind its tail (build_planes.py's wing() and fin())
const LAMPS := {"Plane_cub": [Vector3(4.62, 1.14, 0.2), Vector3(0, 0.7, -4.25)], "Plane_bipe": [Vector3(3.64, -0.17, 0.35), Vector3(0, 0.7, -4.1)],
	"Plane_ski": [Vector3(3.93, 0.1, 0.25), Vector3(0, 0.7, -3.75)]}
const BELLY := Vector3(0, -0.62, 0.0)
const BLINK := 1.2                    ## s from one flash of the beacon to the next
const ROPE := 9.0                     ## m from the tail to the first letter

static var _paint: StandardMaterial3D
var flying := {}   ## {plane, prop, tow, letters: [[node, m behind the tail]], lamps, at (m along), from, dir, sound, rope}
var _next := 15.0
var _t := 0.0


func _ready() -> void:
	name = "Planes"


static func weather() -> bool:
	return ShootingStars.clear()


## Light enough to read a banner by.
static func day() -> bool:
	return NightSky.sun_direction(NightClock.sky_hour()).y > 0.06


func _process(dt: float) -> void:
	_t += dt
	if not flying.is_empty():
		_fly(dt)
		return
	_next -= dt
	var cam := get_viewport().get_camera_3d()
	if _next > 0.0 or cam == null or not weather() or not GameState.n.get("live", false):
		return   # one that is due waits for the weather
	_next = randf_range(EVERY.x, EVERY.y)
	send(cam.global_position, ADS.pick_random() if day() and randf() < 0.5 else "")


## One plane past `eye`, towing `ad` ("" for none), coming from `heading` (rad, -1 for the way with the lowest hills).
func send(eye: Vector3, ad := "", kind := "", heading := -1.0) -> void:
	var lib := (load(MODEL) as PackedScene).instantiate()
	if kind == "":
		kind = KINDS.pick_random()
	var plane := lib.find_child(kind, true, false) as Node3D
	plane.get_parent().remove_child(plane)
	plane.owner = null
	_lit(plane)
	_lit(plane.find_child("*_Prop", true, false))
	add_child(plane)
	var aside := randf_range(ASIDE.x, ASIDE.y)
	var dir := Vector3.ZERO
	var from := Vector3.ZERO
	var low := INF
	for i in 6 if heading < 0.0 else 1:
		var d := Vector3.BACK.rotated(Vector3.UP, heading if heading >= 0.0 else randf() * TAU)
		var near := eye - Vector3.UP.cross(d) * aside   # its left is up x forward: the eye is there
		var y := maxf(maxf(eye.y + OVER, _hills(near, d) + CLEAR), BalloonField.aloft + 10.0)   # and over any balloon that is up
		if y < low:
			low = y
			dir = d
			from = Vector3(near.x, y, near.z) - d * REACH
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/sfx/guitar/plane.wav")
	sound.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.stream.loop_end = int(roundf(sound.stream.get_length() * sound.stream.mix_rate))
	sound.bus = "Ambience"
	sound.unit_size = 22.0
	sound.max_distance = REACH
	sound.volume_db = -5.0
	sound.pitch_scale = randf_range(0.92, 1.1)
	sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	plane.add_child(sound)
	flying = {"plane": plane, "prop": plane.find_child("*_Prop", true, false), "tow": plane.find_child("*_Tow", true, false), "letters": [],
		"lamps": _lamps(plane, kind), "at": 0.0, "from": from, "dir": dir, "sound": sound, "rope": null, "text": ad}
	var disc := lib.find_child("PropBlur", true, false) as Node3D
	disc.owner = null
	disc.reparent(plane, false)
	disc.position = flying.prop.position
	if ad != "":
		_letter(lib, ad)
	lib.free()
	_fly(0.0)
	sound.play()


## From below they are all shade against a bright sky, black as crows: their paint shows a little by itself, as if the snow lit it.
static func _lit(n: Node) -> void:
	var mi := n as MeshInstance3D
	if _paint == null:
		_paint = mi.mesh.surface_get_material(0).duplicate()
		_paint.emission_enabled = true
		_paint.emission = Color.WHITE
		_paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_paint.emission_texture = _paint.albedo_texture
		_paint.emission_energy_multiplier = 0.55
	mi.material_override = _paint


## [left, right, tail, beacon]: points of light, as wide on the screen however far off.
func _lamps(plane: Node3D, kind: String) -> Array[MeshInstance3D]:
	var tip: Vector3 = LAMPS[kind][0]
	var out: Array[MeshInstance3D] = []
	for l in [[tip, Color(1.0, 0.10, 0.06)], [tip * Vector3(-1, 1, 1), Color(0.10, 1.0, 0.30)], [LAMPS[kind][1], Color(1.0, 0.95, 0.85)], [BELLY, Color(1.0, 0.12, 0.06)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = QuadMesh.new()
		mi.position = l[0]
		mi.extra_cull_margin = 4.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = FAR_LIGHT
		m.set_shader_parameter("color", l[1])
		m.set_shader_parameter("size_px", 11.0)
		m.set_shader_parameter("halo_m", 5.0)
		m.set_shader_parameter("halo", 0.45)
		mi.material_override = m
		plane.add_child(mi)
		out.append(mi)
	return out


func _letter(lib: Node, ad: String) -> void:
	var back := ROPE
	for c in ad:
		if c == " ":
			back += 0.8 * LETTER
			continue
		var n := (lib.find_child("Let_" + {"+": "AND", "!": "BANG"}.get(c, c), true, false) as Node3D).duplicate() as Node3D
		_lit(n)
		add_child(n)
		n.scale = Vector3.ONE * LETTER
		var box := (n as MeshInstance3D).mesh.get_aabb()
		var w := box.size.z * LETTER
		flying.letters.append([n, back + w / 2.0, box.get_center().z, w])
		back += w + 0.32 * LETTER
	var rope := MeshInstance3D.new()
	rope.mesh = ImmediateMesh.new()
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.13, 0.12)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	rope.material_override = m
	add_child(rope)
	flying.rope = rope


## The highest ground under the way it comes, or -INF where nothing is.
func _hills(near: Vector3, d: Vector3) -> float:
	var top := -INF
	var space := get_world_3d().direct_space_state
	for i in 21:
		var p := near + d * lerpf(-REACH, REACH, i / 20.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, near.y + 400.0, p.z), Vector3(p.x, near.y - 100.0, p.z)))
		if hit:
			top = maxf(top, hit.position.y)
	return top


func _fly(dt: float) -> void:
	var f := flying
	f.at += SPEED * dt
	if f.at > REACH * 2.0 + 60.0 or not f.plane.is_inside_tree():
		for n in [f.plane, f.rope] + f.letters.map(func(l: Array) -> Node: return l[0]):
			if n:
				n.queue_free()
		flying = {}
		return
	var turn := Basis(Vector3.UP, atan2(f.dir.x, f.dir.z))
	f.plane.global_transform = Transform3D(turn * Basis.from_euler(Vector3(sin(_t * 0.9) * 0.02, 0, sin(_t * 0.7) * 0.05)), _way(0.0))
	f.prop.rotate_z(dt * TAU * 6.3)
	var sun := smoothstep(-0.15, 0.15, NightSky.sun_direction(NightClock.sky_hour()).y)
	_paint.emission_energy_multiplier = lerpf(0.03, 0.55, sun)   # lit by the snow by day only
	var flash := exp(-fposmod(_t, BLINK) * 9.0)
	for i in f.lamps.size():
		f.lamps[i].visible = sun < 1.0
		f.lamps[i].material_override.set_shader_parameter("energy", (1.0 - sun) * (5.0 * flash if i == 3 else 2.2))
	f.sound.bus = "Muffled" if not Sfx._outside() or Sfx._roofed else "Ambience"
	if f.rope == null:
		return
	var rope: ImmediateMesh = f.rope.mesh
	rope.clear_surfaces()
	var tail: Vector3 = f.tow.global_position
	var off: float = -f.tow.position.z
	var ends := [[], []]   # two lines, over and under the letters
	for l in f.letters:
		var d: float = off + l[1]
		var at := _way(d)
		var on: Vector3 = _way(d - 0.6) - _way(d + 0.6)
		var b := Basis.looking_at(-on.normalized(), Vector3.UP) * Basis(Vector3.BACK, sin(_t * 1.7 - d * 0.16) * 0.10)
		l[0].global_transform = Transform3D(b.scaled_local(Vector3.ONE * LETTER), at - b * Vector3(0, 0.85 * LETTER, l[2] * LETTER))
		for i in 2:
			for s in [0.5, -0.5]:
				ends[i].append(at + b * Vector3(0, (0.84 - 1.68 * i) * LETTER, l[3] * s))
	for line in ends:
		rope.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p: Vector3 in [tail] + line:
			rope.surface_add_vertex(p + Vector3.UP * 0.035)
			rope.surface_add_vertex(p - Vector3.UP * 0.035)
		rope.surface_end()


## `back` m behind the plane's middle on its way: a slow rise and fall that runs down the banner, and the banner's own ripple.
func _way(back: float) -> Vector3:
	var f := flying
	var loose := smoothstep(6.0, 40.0, back)
	var s: float = f.at - back
	return f.from + f.dir * s + Vector3.UP * (sin(s * 0.021) * 1.6 + sin(_t * 2.6 - back * 0.22) * 0.35 * loose - loose * 1.2) \
		+ Vector3.UP.cross(f.dir) * sin(_t * 1.9 - back * 0.15) * 0.45 * loose


## --inn --check: every ad can be spelled; the banner reads from where the keeper stands; it passes over them, clear of the ground; one that is
## due in fog waits, and by night flies with its lights and no banner; it clears up after itself.
func check() -> String:
	var hour := NightClock.hold
	var event = GameState.n.get("event", "")
	var live = GameState.n.get("live", false)
	var bad := _check()
	NightClock.hold = hour
	GameState.n.event = event
	GameState.n.live = live
	return bad


func _check() -> String:
	if not flying.is_empty():
		flying.at = INF
		_fly(0.0)
	var kids := get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
	GameState.n.live = true
	GameState.n.event = "fog"
	NightClock.hold = 24.0
	_next = 0.0
	_process(0.0)
	if not flying.is_empty() or _next > 0.0:
		return "one that is due does not wait for the fog to lift"
	GameState.n.event = "clear"
	_process(0.0)
	if flying.is_empty() or _next <= 0.0:
		return "none on a clear midnight, with one due"
	_fly(0.0)
	if not flying.letters.is_empty() or flying.lamps.any(func(l: Node3D) -> bool: return not l.visible):
		return "by night it tows a banner, or its lights are off"
	if flying.lamps[0].global_position.distance_to(get_viewport().get_camera_3d().global_position) > flying.lamps[1].global_position.distance_to(get_viewport().get_camera_3d().global_position):
		return "the red light is not on its left, the keeper's side"
	NightClock.hold = 12.0
	_fly(0.0)
	if flying.lamps[0].visible or not day():
		return "its lights are on at noon"
	var eye := get_viewport().get_camera_3d().global_position
	for i in ADS.size():
		if not flying.is_empty():
			flying.at = INF
			_fly(0.0)
		send(eye, ADS[i], KINDS[i % 3], i * 0.7)
		if flying.letters.size() != ADS[i].replace(" ", "").length():
			return "'%s' lost a letter" % ADS[i]
		flying.at = REACH
		_fly(0.0)
		var p: Vector3 = flying.plane.global_position
		if p.y - eye.y < OVER - 4.0 or Vector2(p.x - eye.x, p.z - eye.z).length() > ASIDE.y + 6.0:
			return "it does not pass over the keeper: %s from %s" % [p, eye]
		var first: Vector3 = flying.letters[0][0].global_position
		var last: Vector3 = flying.letters[-1][0].global_position
		var look := first.lerp(last, 0.5) - eye
		if look.cross(Vector3.UP).dot(last - first) <= 0.0:
			return "'%s' reads backwards from the ground" % ADS[i]
	flying.at = INF
	_fly(0.0)
	if not flying.is_empty() or get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size() != kids:
		return "a plane that has gone left something behind"
	return ""
