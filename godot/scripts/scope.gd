class_name Scope
extends Node3D
## The telescope and Ada's six constellations (port PR 17; 1.0 "The telescope": SCOPE_FOV, SCOPE_SEAT, CONSTS, constSky,
## updateScope, findConst). Upgrade `telescope` (Prop_telescope in the yard, placed by inn_dress.gd). E at it stoops you to the
## eyepiece: the field of view narrows to SCOPE_FOV inside a dark ring, the mouse is slowed to match, and E (or walking) stands you
## up. The constellations ride the turning sky with the stars (same pole and turn as shaders/sky.gdshader): swing one close in
## the eyepiece and it starts to show; hold it centred for 1.1 s and it is found (`g.consts[key]` = the night, saved), its lines
## draw in. Cloud hides them; so does daylight. The notebook's star pages are the notebook PR's.

const AT := Vector3(-3.1, 0, 7.9)
const FOV := 16.0                                 ## SCOPE_FOV
const SEAT := Vector3(-3.1, 0, 7.28)              ## SCOPE_SEAT p: stooped just north of the tube
const SEAT_EYE := 1.02
const POLE := Vector3(0, 0.8, -0.6)               ## SKY_POLE, the same one the sky shader turns about
const D := 90.0
## ra: degrees round the pole, pd: degrees from it, pts: the pattern in degrees, ln: lines between points
const CONSTS := [
	{"key": "kettle", "name": "The Kettle", "ra": 20, "pd": 28, "pts": [[0, 0], [5, 0], [6, 4], [-1, 4], [8, 6], [2, 7]], "ln": [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [3, 5]],
		"story": "Ada said the Kettle is always on, somewhere. When it tips toward the pass, the cold is coming."},
	{"key": "lantern", "name": "Ada's Lantern", "ra": 85, "pd": 42, "pts": [[0, 0], [3, 0], [3, 5], [0, 5], [1.5, 7.5], [1.5, 2.5]], "ln": [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [3, 4]],
		"story": "Linnea named it for Ada, who hung a lantern in the window every night of her life so the road could find her."},
	{"key": "sled", "name": "The Sled", "ra": 150, "pd": 35, "pts": [[0, 0], [9, 0], [11, 2], [1, 3], [8, 3]], "ln": [[0, 1], [1, 2], [0, 3], [3, 4], [4, 2]],
		"story": "Two children slid down the moon on it and never came back up. On clear nights you can hear them laughing on the ridge."},
	{"key": "cat", "name": "The Sleeping Cat", "ra": 210, "pd": 22, "pts": [[0, 0], [4, -1], [7, 1], [8, 4], [6, 3], [2, 3], [-1, 2]], "ln": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 0]],
		"story": "Curled nose to tail round the pole, so the whole sky turns about her and she never has to move. Biscuit approves."},
	{"key": "goose", "name": "The Snow Goose", "ra": 270, "pd": 46, "pts": [[0, 0], [4, 1], [8, 0], [4, 5], [4, -3], [10, 2]], "ln": [[0, 1], [1, 2], [1, 3], [1, 4], [2, 5]],
		"story": "She flies south every spring and comes back with the first snow. The old herders set their calendars by her wings."},
	{"key": "axe", "name": "The Woodcutter's Axe", "ra": 330, "pd": 32, "pts": [[0, 0], [0, 9], [-3, 8], [-3, 11], [0, 11]], "ln": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 1]],
		"story": "Whoever cut the first log for this cabin hung his axe up there when he was done. It points at the woodpile, Ada said, as a hint."},
]

static var inst: Scope
static var _k := 0.0          ## 0 naked eye .. 1 in the eyepiece (eased)

var inn: Node3D
var node: Node3D
var seated := false
var _stand_at := Vector3.ZERO
var _sky: Node3D
var _rows: Array = []         ## per constellation: {C, mid, pts, lines, pts_mat, lines_mat, hold}
var _ring: ColorRect
var _hint := false


## The eyepiece narrows the view: the camera asks for its field of view here.
static func fov(base: float) -> float:
	return lerpf(base, FOV, _k * _k * (3.0 - 2.0 * _k))


## ...and the mouse slows to match.
static func sens() -> float:
	return lerpf(1.0, FOV / float(GameState.settings.get("fov", 68.0)), _k)


static func found(key: String) -> bool:
	return GameState.g.get("consts", {}).has(key)


static func found_count() -> int:
	var n := 0
	for C in CONSTS:
		if found(C.key):
			n += 1
	return n


func _ready() -> void:
	inst = self
	name = "Scope"
	process_priority = 100
	inn = get_parent()
	node = inn.get_node("Model").get_node_or_null("Prop_telescope")
	var u := Usable.new()
	u.position = AT
	u.radius = 2.0
	u.pick_height = 0.9
	u.pick_radius = 0.9
	u.label = _prompt
	u.used.connect(func(p): _use(p))
	add_child(u)
	_build_sky()
	var layer := CanvasLayer.new()
	layer.layer = 3
	_ring = ColorRect.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/scope_ring.gdshader")
	_ring.material = m
	layer.add_child(_ring)
	add_child(layer)


func _prompt() -> String:
	if not GameState.has_up("telescope"):
		return ""
	if seated:
		return "E: stand up"
	return "E: use the telescope"


func _use(p: Node3D) -> void:
	if seated:
		stand(p)
		return
	_stand_at = p.global_position
	seated = true
	p.sit(inn.to_global(SEAT), PI, SEAT_EYE)
	p.cam.rotation.x = 0.55
	get_tree().call_group("hud", "note", "You stoop to the eyepiece. Sweep the sky with the mouse; hold a pattern in the middle. E or move to stand up.")


func stand(p: Node3D) -> void:
	seated = false
	p.stand(_stand_at)


## 1.0 scopeDark(): after dark and not clouded over.
static func dark() -> bool:
	var h := NightClock.sky_hour()
	return h > 20.5 and h < 29.6 and NightSky.cloud() < 0.45


# ---------------------------------------------------------------- the constellations

func _build_sky() -> void:
	_sky = Node3D.new()
	_sky.top_level = true   # world directions: it follows the camera, not the inn
	add_child(_sky)
	var pole := POLE.normalized()
	var e1 := pole.cross(Vector3.RIGHT).normalized()
	var e2 := pole.cross(e1)
	var tex := _star_tex()
	for C in CONSTS:
		var ra := deg_to_rad(float(C.ra))
		var pd := deg_to_rad(float(C.pd))
		var c := pole * cos(pd) + e1 * sin(pd) * cos(ra) + e2 * sin(pd) * sin(ra)
		var u := c.cross(pole).normalized()
		var v := u.cross(c)
		var P: Array = []
		for pt in C.pts:   # small enough to fit the eyepiece
			P.append((c + u * deg_to_rad((float(pt[0]) - 3.0) * 0.6) + v * deg_to_rad((float(pt[1]) - 3.0) * 0.6)).normalized() * D)
		var mid := Vector3.ZERO
		for p in P:
			mid += p
		mid = mid.normalized()
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_texture = tex
		pm.albedo_color = Color("fff4dc")
		pm.disable_fog = true
		pm.no_depth_test = false
		pm.render_priority = -5
		var quad := QuadMesh.new()
		quad.size = Vector2(2.2, 2.2)
		quad.material = pm
		var stars := Node3D.new()
		for p in P:
			var q := MeshInstance3D.new()
			q.mesh = quad
			q.position = p
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stars.add_child(q)
		_sky.add_child(stars)
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm.albedo_color = Color("ffe2a8")
		lm.disable_fog = true
		lm.render_priority = -5
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES, lm)
		for l in C.ln:
			im.surface_add_vertex(P[l[0]])
			im.surface_add_vertex(P[l[1]])
		im.surface_end()
		var lines := MeshInstance3D.new()
		lines.mesh = im
		lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sky.add_child(lines)
		_rows.append({"C": C, "mid": mid, "stars": stars, "pm": pm, "lm": lm, "hold": 0.0})


func _star_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.92, 0.94, 1, 0.85), Color(0.78, 0.84, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


var _away := false
func _process(dt: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null:
		return
	var on: bool = seated and player.seated
	if seated and not player.seated:
		seated = false   # something else stood the keeper up
	if on and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO:
		stand(player)
		on = false
	_k = clampf(_k + (1.0 if on else -1.0) * dt * 3.5, 0.0, 1.0)
	if not on and _k == 0.0 and _away:   # nobody at it, and all put away: the stars need not follow you about
		return
	_away = not on and _k == 0.0
	_ring.visible = _k > 0.0
	_ring.material.set_shader_parameter("uOn", _k)
	_ring.material.set_shader_parameter("uSize", Vector2(get_viewport().get_visible_rect().size))
	_sky.visible = _k > 0.0   # only in the eyepiece: by eye they read as blobs in the sky
	_sky.global_position = cam.global_position
	_sky.global_basis = Basis(POLE.normalized(), -(NightClock.sky_hour() / 24.0 * TAU))   # turns with the sky dome's stars
	var hand = player.hands.get("_hand") if player.hands else null
	if hand and on:
		hand.visible = false   # the mittens stay out of the eyepiece (this runs after Hands, which sets it every frame)
	if node:
		for c in node.get_children():
			(c as Node3D).visible = not on   # you are bent to the eyepiece: the tube isn't in your eye
	var d := 1.0 if dark() else 0.0
	var night_k := clampf(1.0 - absf(NightClock.sky_hour() - 25.0) / 5.0, 0.0, 1.0) * 0.5 + 0.5
	var fwd := -cam.global_basis.z
	for R in _rows:
		var C: Dictionary = R.C
		var m: Vector3 = _sky.global_basis * R.mid
		var ang := fwd.angle_to(m)
		var hit := found(C.key)
		var up := m.y > 0.12
		var near := clampf(1.0 - ang / 0.2, 0.0, 1.0) if (on and up) else 0.0   # swing close in the eyepiece and the pattern starts to show
		(R.pm as StandardMaterial3D).albedo_color.a = d * night_k * (0.9 if hit else 0.55 + near * 0.45) * _k   # only in the eyepiece: by eye they read as blobs in the sky
		(R.lm as StandardMaterial3D).albedo_color.a = d * (0.55 if hit else near * near * 0.5) * _k
		if on and d > 0.0 and up and not hit and ang < 0.06:
			R.hold += dt
			if R.hold > 1.1:
				find(C)
		else:
			R.hold = maxf(0.0, R.hold - dt)
	if on and d == 0.0 and not _hint:
		_hint = true
		var h := NightClock.sky_hour()
		get_tree().call_group("hud", "note", "The sky is too bright now. The stars will be back tonight." if h > 29.5 else ("Still too light for stars. Come back after dark." if h < 20.5 else "Nothing but cloud in the eyepiece tonight."))
	elif not on:
		_hint = false


func find(C: Dictionary) -> void:
	var l: Dictionary = GameState.g.get("consts", {})
	l[C.key] = int(GameState.g.get("night", 1))
	GameState.g["consts"] = l
	GameState.save_game()
	var n := found_count()
	get_tree().call_group("hud", "note", "You found %s! (%d of %d) It is in your notebook, under Notes." % [C.name, n, CONSTS.size()])
	if n == CONSTS.size():
		get_tree().create_timer(1.8).timeout.connect(func(): get_tree().call_group("hud", "note", "THE WHOLE SKY: every one of Ada's constellations"))


func _exit_tree() -> void:
	if inst == self:
		inst = null
