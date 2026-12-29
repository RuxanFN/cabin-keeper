class_name Mining
extends Node3D
## The veins down Glimmer Hollow (crystal_mine.gd): fifteen clusters of crystal, each holding one kind of gem, told by its colour and drawn afresh
## each day (seeded by the night). With a pick in hand hold the button or E, line the crosshair up with the glint, and let go while the pick is
## strong (the tick): glint and timing together break off two of the four chunks, either one breaks one, neither only chips it. The last chunk gives
## up the stone, rough; clean work gives two. The swing is felling.gd's blow from above.

const F := preload("res://scripts/felling.gd")
const PARTS := 4
const REACH := 2.7          ## m from the vein
const ON := 0.17            ## m the crosshair may pass the glint by
const GEODE := 0.24         ## how often a geode rolls out as well
const STAR := """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, shadows_disabled, cull_disabled;
uniform float hot = 0.0;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = TIME * 0.8;
	p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float s = 0.018 / (abs(p.x) * abs(p.y) + 0.018) * smoothstep(1.0, 0.1, length(p)) + smoothstep(0.28, 0.0, length(p));
	ALBEDO = mix(vec3(1.0, 0.95, 0.85), vec3(1.0, 0.74, 0.25), hot) * s * (0.75 + 0.25 * sin(TIME * 6.0) + hot);
}
"""

var mine: Node3D             ## crystal_mine.gd
var veins: Array = []        ## {k, node, left: [part names], use, light, spot, dmg, clean}
var _wind := {}              ## {t, i, by_key, ticked}
var _swing := {}             ## {t, i, hit, on, peak, from, up}
var _t := 0.0
var _day := -1
var _star: MeshInstance3D
var _star_mat: ShaderMaterial
var _shards: CPUParticles3D
var _rng := RandomNumberGenerator.new()


func _init(m: Node3D) -> void:
	mine = m
	name = "Mining"


## `at`: the marks build_mine.py leaves in the works (Vein_k), in this node's space; `gems`: mine_gems.glb.
func setup(at: Array, gems: Node) -> void:
	for i in at.size():
		var V := {"node": Node3D.new(), "left": [], "dmg": 0.0, "clean": 0, "spot": Vector3.ZERO, "k": "quartz", "parts": []}
		var n: Node3D = V.node
		n.transform = at[i]
		n.basis = n.basis.scaled(Vector3.ONE * (0.92 + 0.07 * (i % 4)))
		add_child(n)
		for j in PARTS:
			var m := (gems.get_node("Vein%d_%d" % [i % 4, j]) as MeshInstance3D).duplicate() as MeshInstance3D
			m.set_instance_shader_parameter("hue", Color.from_hsv(0.0, 0.0, 0.88 + 0.12 * (j % 2)))
			n.add_child(m)
			V.parts.append(m)
		var l := OmniLight3D.new()
		l.position = Vector3(0, 0.7, 0.25)
		l.omni_range = 4.2
		l.light_energy = 0.8
		l.light_specular = 0.3
		n.add_child(l)
		V["light"] = l
		var u := Usable.new()
		u.position = Vector3(0, 0.3, 0)
		u.radius = REACH
		u.pick_radius = 0.6
		u.label = _label.bind(i)
		u.used.connect(func(_p): wind_up(i, true))
		n.add_child(u)
		V["use"] = u
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.42
		cy.height = 0.7
		cs.shape = cy
		cs.position.y = 0.3
		body.add_child(cs)
		n.add_child(body)
		V["body"] = cs
		veins.append(V)
	_star = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.30, 0.30)
	_star.mesh = q
	var sh := Shader.new()
	sh.code = STAR
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = sh
	_star_mat.render_priority = 5
	_star.material_override = _star_mat
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.visible = false
	add_child(_star)
	_shards = CPUParticles3D.new()
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 22
	_shards.lifetime = 0.8
	_shards.explosiveness = 1.0
	_shards.direction = Vector3.UP
	_shards.spread = 75.0
	_shards.initial_velocity_min = 1.2
	_shards.initial_velocity_max = 3.4
	_shards.scale_amount_min = 0.5
	_shards.scale_amount_max = 1.4
	_shards.angular_velocity_max = 400.0
	var b := PrismMesh.new()
	b.size = Vector3(0.022, 0.05, 0.022)
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.emission_enabled = true
	bm.emission = Color(0.25, 0.25, 0.25)
	bm.roughness = 0.2
	b.material = bm
	_shards.mesh = b
	add_child(_shards)
	refresh()


# ---------------------------------------------------------------- the day's veins

## What each vein holds tonight, and how much of it is left.
func refresh() -> void:
	_day = int(GameState.g.get("night", 1))
	var M: Dictionary = GameState.g.get("mineDay", {})
	if int(M.get("night", -1)) != _day:
		M = {"night": _day, "left": {}}
		GameState.g["mineDay"] = M
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("glimmer%d" % _day)
	for i in veins.size():
		var V: Dictionary = veins[i]
		V.k = GemData.roll(rng, 0.6 if i >= veins.size() - 4 else 0.0)   # the far pockets hold the better ones
		V.dmg = 0.0
		V.clean = 0
		var mat := CrystalMine.crystal(GemData.TYPES[V.k].col, 0.85 if GemData.TYPES[V.k].rarity == "legendary" else 0.5)
		for m in V.parts:
			m.material_override = mat
		V.light.light_color = (GemData.TYPES[V.k].col as Color).lerp(Color.WHITE, 0.15)
		_show_left(i, int(M.left.get(str(i), PARTS)))


func _show_left(i: int, left: int) -> void:
	var V: Dictionary = veins[i]
	V.left = range(PARTS - left, PARTS)
	for j in PARTS:
		V.parts[j].visible = j in V.left
	V.light.visible = left > 0
	V.body.set_deferred("disabled", left == 0)
	_next_spot(i)


## The glint sits near the top of the chunk that goes next.
func _next_spot(i: int) -> void:
	var V: Dictionary = veins[i]
	if V.left.is_empty():
		return
	var b: AABB = V.parts[V.left[0]].get_aabb()
	V.spot = b.get_center() + Vector3(_rng.randf_range(-0.25, 0.25) * b.size.x, b.size.y * 0.22, _rng.randf_range(0.0, 0.3) * b.size.z)


# ---------------------------------------------------------------- a blow

static func holding() -> bool:
	return GameState.g.get("hasPick", false) and GameState.n.get("sel") == "pick" and not GameState.n.get("handsFree", false)


func busy() -> bool:
	return not _wind.is_empty() or not _swing.is_empty()


func _label(i: int) -> String:
	var V: Dictionary = veins[i]
	if V.left.is_empty() or busy() or GameState.ui_open or not mine.is_down():
		return ""
	if not holding():
		return "Take your pick in hand (scroll or Q)" if GameState.g.get("hasPick", false) else "%s. You need a pick from the rack up top" % GemData.TYPES[V.k].name
	return "Hold E: swing at the glint (%s)" % String(GemData.TYPES[V.k].name).to_lower()


## One plain swing at something that is not a vein (ski_gear.gd); `then` runs as it lands.
func swing(then: Callable) -> void:
	if busy() or not holding():
		return
	_swing = {"t": 0.0, "i": -1, "hit": false, "on": false, "peak": false, "from": _pose_at(0.0), "up": 0.18, "then": then}
	Sfx.play("axe_swing")


func wind_up(i: int, by_key: bool) -> void:
	if busy() or not holding() or veins[i].left.is_empty():
		return
	_wind = {"t": 0.0, "i": i, "by_key": by_key, "ticked": false}


func let_go() -> void:
	if _wind.is_empty():
		return
	var t: float = _wind.t
	_swing = {"t": 0.0, "i": _wind.i, "hit": false, "on": aimed(_wind.i), "peak": F.at_peak(t), "from": _pose_at(t), "up": 0.02 + 0.16 * (1.0 - F._drawn(t))}
	_wind = {}
	Sfx.play("axe_swing")


## Does the crosshair pass the glint closely enough?
func aimed(i: int) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var at: Vector3 = veins[i].node.global_transform * (veins[i].spot as Vector3) - cam.global_position
	var f := -cam.global_basis.z
	return at.dot(f) > 0.0 and (at - f * at.dot(f)).length() < ON


func strike(i: int, on: bool, peak: bool) -> void:
	var V: Dictionary = veins[i]
	if V.left.is_empty():
		return
	V.dmg += 2.0 if on and peak else (1.0 if on or peak else 0.5)
	if on and peak:
		V.clean += 1
	var at: Vector3 = V.node.global_transform * (V.spot as Vector3)
	_shards.global_position = at
	_shards.color = (GemData.TYPES[V.k].col as Color).lightened(0.2)
	_shards.restart()
	_shards.emitting = true
	Sfx.play("nail", at, 1.0 if on else 0.6, 1.15 if on and peak else 0.95)
	if on:
		Sfx.play("windchime%d" % _rng.randi_range(0, 4), at, 0.8 if peak else 0.5, 1.2)
	else:
		Sfx.play("thock", at, 0.7, 0.8)
	var broke := false
	while V.dmg >= 1.0 and not V.left.is_empty():
		V.dmg -= 1.0
		V.parts[V.left.pop_front()].visible = false
		broke = true
	if broke:
		Sfx.play("crash_glass", at, 0.35, 1.5)
		GameState.g.mineDay.left[str(i)] = V.left.size()
	if V.left.is_empty():
		_give(i)
		_show_left(i, 0)
	else:
		_next_spot(i)


## The vein gives up its stone.
func _give(i: int) -> void:
	var V: Dictionary = veins[i]
	var T: Dictionary = GemData.TYPES[V.k]
	var two: bool = V.clean >= 2 and T.rarity != "legendary"
	var first := GemData.find(V.k)
	if two:
		GemData.find(V.k)
	var said := "Two rough stones: %s." % T.name.to_lower() if two else "%s, still rough." % (T.word[0].to_upper() + T.word.substr(1))
	if first:
		said += " New in your collection."
	if _rng.randf() < GEODE:
		GameState.g["geodes"] = int(GameState.g.get("geodes", 0)) + 1
		said += " A geode rolled out too."
	Sfx.play("gift" if T.rarity in ["rare", "legendary"] else "pickup")
	get_tree().call_group("hud", "note", said)
	GameState.save_game()


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	if int(GameState.g.get("night", 1)) != _day or not GameState.g.has("mineDay"):   # a new day, or a new game
		refresh()
	if not mine.is_down():
		_wind = {}
		_swing = {}
		_star.visible = false
		return
	_tick_wind(dt)
	_tick_swing(dt)
	_glint()


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func _looked_at() -> int:
	var p := get_tree().get_first_node_in_group("player")
	var on = p._target if p and "_target" in p else null
	return -1 if on == null else veins.find_custom(func(V): return V.use == on)


## The glint on the vein you look at; gold while the pick is at its strongest and on it.
func _glint() -> void:
	var i: int = _wind.get("i", -1)
	if i < 0 and _swing.is_empty() and holding():
		i = _looked_at()
	_star.visible = i >= 0 and not veins[i].left.is_empty()
	for j in veins.size():
		var V: Dictionary = veins[j]
		if V.left.is_empty():
			continue
		V.parts[V.left[0]].set_instance_shader_parameter("lit", (0.5 + 0.3 * sin(_t * 5.0)) if j == i else 0.0)
	if _star.visible:
		_star.global_position = veins[i].node.global_transform * (veins[i].spot as Vector3)
		_star_mat.set_shader_parameter("hot", 1.0 if not _wind.is_empty() and F.at_peak(_wind.t) and aimed(i) else 0.0)


func _pose_at(t: float) -> Dictionary:
	return F._blend(F._pose("rest"), F._pose("over"), F._drawn(t))


func _show(P: Dictionary) -> void:
	var h := _hands()
	if h:
		h.axe_pose = {"x": P.at.x, "y": P.at.y, "z": P.at.z, "rx": 0.35, "rz": 0.0, "w": 0.5, "q": P.q, "left": P.left, "turn": P.turn, "over": true, "glint": 0.0}


func _rest() -> void:
	var h := _hands()
	if h:
		h.axe_pose = {}


func _tick_wind(dt: float) -> void:
	if _wind.is_empty():
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if not holding() or GameState.ui_open or p == null or p.global_position.distance_to(veins[_wind.i].node.global_position) > REACH + 0.6:
		_wind = {}
		_rest()
		return
	_wind.t += dt
	if _wind.t >= F.PEAK.x and not _wind.ticked:
		_wind.ticked = true
		Sfx.play("tick", null, 0.7, 1.25)
	_show(_pose_at(_wind.t))
	if (_wind.by_key and not Input.is_physical_key_pressed(KEY_E)) or _wind.t > F.TIRED:
		let_go()


func _tick_swing(dt: float) -> void:
	if _swing.is_empty():
		return
	if not holding():
		_swing = {}
		_rest()
		return
	_swing.t += dt
	var t: float = _swing.t
	var over := F._pose("over")
	var down := F._pose("down")
	var land: float = _swing.up + 0.15
	if t < _swing.up:
		_show(F._blend(_swing.from, over, Chopping._smooth(t / _swing.up)))
	elif t < land:
		var k: float = (t - _swing.up) / (land - _swing.up)
		_show(F._arc(over, F._pose("drop"), down, k * k * 0.65 + k * 0.35))
	elif t < land + 0.12:
		_show(down)
	else:
		_show(F._blend(down, F._pose("rest"), Chopping._smooth(minf(1.0, (t - land - 0.12) / 0.3))))
	if t >= land and not _swing.hit:
		_swing.hit = true
		var p := get_tree().get_first_node_in_group("player")
		if p and "_dip_v" in p:
			p._dip_v = 0.35 * float(GameState.settings.get("bob", 1.0))
		if _swing.has("then"):
			_swing.then.call()
		else:
			strike(_swing.i, _swing.on, _swing.peak)
	if t > land + 0.42:
		_swing = {}
		_rest()


## The left button works like E held, as with the axe (felling.gd).
func _input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if not e.pressed:
		if not _wind.is_empty() and not _wind.by_key:
			let_go()
		return
	if GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or busy() or not holding() or not mine.is_down():
		return
	var i := _looked_at()
	if i >= 0:
		wind_up(i, false)
		if busy():
			GameState.n["clickUsed"] = true
