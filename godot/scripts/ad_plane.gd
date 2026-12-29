class_name AdPlane
extends Node3D
## One little clay plane, with somebody's cloth banner behind it or without: planes.gd sends them over the keeper, intro_sky.gd flies one along with the train.
## The nose is +Z, and the banner reads from its left; the back is bare cloth (Kevin, 2026-12-28). Whoever flies it calls pose() every frame. Models: clay_planes.glb and clay_banners.glb
## (blender/build_planes.py, build_banners.py); cloth, letters and patches are sewn into one mesh here, and banner.gdshader makes it ripple.

const PLANES := "res://assets/models/clay_planes.glb"
const ENGINE := "res://assets/sfx/guitar/plane.wav"
const BANNERS := "res://assets/models/clay_banners.glb"
const CLOTH := preload("res://shaders/banner.gdshader")
const FAR_LIGHT := preload("res://shaders/far_light.gdshader")
const KINDS := ["Plane_cub", "Plane_bipe", "Plane_ski"]
## the words -> [the patch at each end, the cloth, its trim, the letters]
const LOOKS := {
	"WELCOME TO MAPLEWOOD FALLS": ["Peaks", Color("fbf0d8"), Color("b8322c"), Color("2f5f46")],
	"LOOSE STRINGS MUSIC": ["Guitar", Color("f6dfae"), Color("2f6f78"), Color("8e2f2a")],
	"SUMMIT PIES HOT PIZZA": ["Pizza", Color("fbf0d8"), Color("2f6b4a"), Color("c0362c")],
	"EAT AT BURGER MOOSE": ["Burger", Color("f4c765"), Color("7a3a24"), Color("7a2a20")],
	"FLANNEL + FUR SWEATER SALE": ["Sweater", Color("b23a32"), Color("2c4a3c"), Color("fbf0d8")],
	"TALL PINES PETS": ["Paw", Color("cfe6d6"), Color("2f6b4a"), Color("7a4526")],
	"PIXEL PINES ARCADE": ["Stick", Color("3f4a86"), Color("e8a53a"), Color("fbe6a8")],
	"FRESH SCOOPS TODAY": ["Cone", Color("fbdfe0"), Color("4fa394"), Color("a83c50")],
	"WARM PIE AT MAPLE DINER": ["Pie", Color("fbf0d8"), Color("3f8c98"), Color("a5402c")],
	"RENT A TAPE TONIGHT": ["Tape", Color("cfe2ee"), Color("d9702e"), Color("2d4a72")],
	"COME IN FOR COCOA": ["Cocoa", Color("f8e2bc"), Color("b8322c"), Color("6a3a24")],
	"HI MOM!": ["Daisy", Color("fbf0d8"), Color("5a9fc4"), Color("c0492f")],
	"MARRY ME DEB!": ["Ring", Color("fff4ee"), Color("d0707e"), Color("b03048")],
	"LET IT SNOW!": ["Flake", Color("dcecf6"), Color("3a70a4"), Color("2c5688")]}
## model -> its left wingtip (the biplane's lower one: that hides the upper from below) and just behind its tail (build_planes.py's wing() and fin())
const LAMPS := {"Plane_cub": [Vector3(4.62, 1.14, 0.2), Vector3(0, 0.7, -4.25)], "Plane_bipe": [Vector3(3.64, -0.17, 0.35), Vector3(0, 0.7, -4.1)],
	"Plane_ski": [Vector3(3.93, 0.1, 0.25), Vector3(0, 0.7, -3.75)]}
const BELLY := Vector3(0, -0.62, 0.0)
const BLINK := 1.2                    ## s from one flash of the beacon to the next
const POLE := 10.5                    ## m from the plane's middle back to the banner's pole
const PATCH := 3.2
const GAP := 0.55                     ## m between a patch and the words
const SKIN := 0.15                    ## m from the cloth's middle to a letter's: half its thickness, so it does not come through on the other side

static var _paint: StandardMaterial3D
static var _kept: Array[Resource] = []   ## the planes and their sound, once warm
static var _pieces := {}              ## name -> mesh, of clay_banners.glb
static var _sewn := {}                ## words -> [mesh, back to the first letter, back to the end of the last, the tail's end]
var text := ""
var body: Node3D
var prop: Node3D
var lamps: Array[MeshInstance3D] = []   ## left, right, tail, beacon
var sound: AudioStreamPlayer3D
var banner: MeshInstance3D            ## null with none
var words := Vector2.ZERO             ## m behind the plane's middle: the first letter's near edge and the last one's far edge
var length := 4.0                     ## m from the plane's middle to the end of it all
var _t := 0.0


## On a thread (planes.gd): reads the models and sews every banner, 220 ms for the first plane of an evening on the main one. The result is for keep().
static func sew_all() -> Array:
	var pieces := _read()
	var all := {}
	for ad: String in LOOKS:
		all[ad] = _sew(ad, pieces)
	return [pieces, all, [load(PLANES), load(ENGINE)] as Array[Resource]]


static func keep(made: Array) -> void:
	_pieces = made[0]
	_sewn = made[1]
	_kept = made[2]


func _init(kind: String, ad := "") -> void:
	text = ad
	var lib := (load(PLANES) as PackedScene).instantiate()
	body = lib.find_child(kind, true, false)
	body.get_parent().remove_child(body)
	body.owner = null
	prop = body.find_child("*_Prop", true, false)
	lit(body)
	lit(prop)
	add_child(body)
	var disc := lib.find_child("PropBlur", true, false) as Node3D
	disc.owner = null
	disc.reparent(body, false)
	disc.position = prop.position
	_hang_lamps(kind)
	sound = AudioStreamPlayer3D.new()
	sound.stream = load(ENGINE)
	sound.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.stream.loop_end = int(roundf(sound.stream.get_length() * sound.stream.mix_rate))
	sound.bus = "Ambience"
	sound.unit_size = 22.0
	sound.volume_db = -5.0
	sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	sound.autoplay = true
	body.add_child(sound)
	if ad != "":
		_tow((body.find_child("*_Tow", true, false) as Node3D).position)
	lib.free()


## The plane's own slow rise and fall, m, `t` s in; the banner follows it (banner.gdshader has the same).
static func bob(t: float) -> float:
	return 1.6 * sin(t * 0.55)


## From below they are all shade against a bright sky, black as crows: their paint shows a little by itself, as if the snow lit it.
static func lit(mi: MeshInstance3D) -> void:
	if _paint == null:
		_paint = mi.mesh.surface_get_material(0).duplicate()
		_paint.emission_enabled = true
		_paint.emission = Color.WHITE
		_paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_paint.emission_texture = _paint.albedo_texture
		_paint.emission_energy_multiplier = 0.55
	mi.material_override = _paint


## Points of light, as wide on the screen however far off.
func _hang_lamps(kind: String) -> void:
	var tip: Vector3 = LAMPS[kind][0]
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
		body.add_child(mi)
		lamps.append(mi)


func _tow(tail: Vector3) -> void:
	if not _sewn.has(text):
		_piece("")   # read
		_sewn[text] = _sew(text, _pieces)
	var s: Array = _sewn[text]
	banner = MeshInstance3D.new()
	banner.mesh = s[0]
	words = Vector2(s[1], s[2])
	length = s[3]
	banner.custom_aabb = AABB(Vector3(-2, -6, -length - 1.0), Vector3(4, 12, length + 1.0))
	var look: Array = LOOKS[text]
	var src := _piece("Ban_Mid").surface_get_material(0) as BaseMaterial3D
	for i in 3:   # the cloth, the letters, the patches
		var m := ShaderMaterial.new()
		m.shader = CLOTH
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("keyed", 0.0 if i == 2 else 1.0)
		m.set_shader_parameter("cloth", look[3] if i == 1 else look[1])
		m.set_shader_parameter("trim", look[1] if i == 1 else look[2])
		banner.set_surface_override_material(i, m)
	add_child(banner)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("a88455")
	for y in [1.75, 0.0, -1.75]:   # the bridle, tail to pole; the pole hardly swings, so these are straight
		var a := tail
		var b := Vector3(0, y, -POLE)
		var c := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = a.distance_to(b)
		cyl.radial_segments = 6
		cyl.rings = 0
		c.mesh = cyl
		c.material_override = cord
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
		banner.add_child(c)


static func _piece(n: String) -> Mesh:
	if _pieces.is_empty():
		_pieces = _read()
	return _pieces.get(n)


static func _read() -> Dictionary:
	var all := {}
	var lib := (load(BANNERS) as PackedScene).instantiate()
	for mi: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		all[String(mi.name)] = mi.mesh
	lib.free()
	return all


## null when nobody has cut that letter.
static func glyph(c: String) -> Mesh:
	return _piece(_cut(c))


static func _cut(c: String) -> String:
	return "Let_" + {"+": "AND", "!": "BANG"}.get(c, c)


static func _sew(ad: String, pieces: Dictionary) -> Array:
	var on := []   ## [mesh, m behind the first patch's near edge, surface]
	var x := PATCH + GAP
	var first := x
	for c in ad:
		if c == " ":
			x += 1.35
			continue
		var g: Mesh = pieces[_cut(c)]
		on.append([g, x + g.get_aabb().size.z / 2.0, 1])
		x += g.get_aabb().size.z + 0.30
	var last := x - 0.30
	x = last + GAP
	var pic: Mesh = pieces["Pic_" + LOOKS[ad][0]]
	on.append([pic, PATCH / 2.0, 2])
	on.append([pic, x + PATCH / 2.0, 2])
	x += PATCH
	var mids := ceili(x / 2.0 - 0.2)          # the head and the tail have a metre of cloth each
	var from := POLE + 1.0 + mids - x / 2.0   # everything sewn on, in the middle of the cloth
	var tools := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for s: SurfaceTool in tools:
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
	tools[0].append_from(pieces["Ban_Head"], 0, Transform3D(Basis(), Vector3(0, 0, -POLE)))
	for i in mids:
		tools[0].append_from(pieces["Ban_Mid"], 0, Transform3D(Basis(), Vector3(0, 0, -POLE - 2.0 - 2.0 * i)))
	var end := POLE + 1.0 + 2.0 * mids
	tools[0].append_from(pieces["Ban_Tail"], 0, Transform3D(Basis(), Vector3(0, 0, -end)))
	for o in on:
		var at := Transform3D(Basis(), Vector3(SKIN, 0, -(from + o[1]) - (o[0] as Mesh).get_aabb().get_center().z))
		tools[o[2]].append_from(o[0], 0, at)
	var mesh := ArrayMesh.new()
	for s: SurfaceTool in tools:
		s.commit(mesh)
	return [mesh, from + first, from + last, end + 3.6]


## Fly it: `at` where its way is now, +Z the way it goes. The rise and fall are its own.
func pose(at: Transform3D, dt: float) -> void:
	_t += dt
	global_transform = Transform3D(at.basis, at.origin + Vector3.UP * bob(_t))
	body.rotation = Vector3(-cos(_t * 0.55) * 0.034, 0, sin(_t * 0.7) * 0.05)
	prop.rotate_z(dt * TAU * 6.3)
	var sun := smoothstep(-0.15, 0.15, NightSky.sun_direction(NightClock.sky_hour()).y)
	_paint.emission_energy_multiplier = lerpf(0.03, 0.55, sun)   # lit by the snow by day only
	var flash := exp(-fposmod(_t, BLINK) * 9.0)
	for i in lamps.size():
		lamps[i].visible = sun < 1.0
		lamps[i].material_override.set_shader_parameter("energy", (1.0 - sun) * (5.0 * flash if i == 3 else 2.2))
	sound.bus = "Muffled" if not Sfx._outside() or Sfx._roofed else "Ambience"
	if banner:
		for i in 3:
			var m := banner.get_surface_override_material(i) as ShaderMaterial
			m.set_shader_parameter("clock", _t)
			m.set_shader_parameter("lit", lerpf(0.05, 0.6, sun))
			m.set_shader_parameter("glow", 1.0 - sun)


## The near end of the first letter and the far end of the last, in the world, as read from the plane's left.
func ends() -> Array[Vector3]:
	return [to_global(Vector3(0, 0, -words.x)), to_global(Vector3(0, 0, -words.y))]
