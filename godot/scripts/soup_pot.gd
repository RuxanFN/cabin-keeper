class_name SoupPot
extends Node3D
## The soup in the hearth pot and how it moves (Cooking owns it, StirGame turns the ladle). Three small simulations that push each other:
## - the broth turns in RINGS thin rings: the ladle drags the ones it passes through, they drag their neighbours, the iron holds the
##   outermost back. So it takes a turn or two to get going, spins on when you let go, and resists when you stir the other way.
## - the surface is a CELLS x CELLS sheet of waves: the ladle ploughs it up in front and leaves a wake, pops and plops ring out and
##   come back off the iron. The hollow a spinning liquid makes is added on top (v^2 / r, as in a real pot).
## - what you put in floats: every piece is dragged by the broth under it, rolls down into the hollow, bumps the others, the iron and
##   the ladle, bobs and is ducked by waves.
## The pot always holds plain broth; what is brushed off the board (`drop`) falls in piece by piece and colours it.
## Metres and seconds in the pot's own space. Drawn by shaders/soup.gdshader; pieces, bubble and ladle are kitchen.glb.

const CELLS := 28
const RINGS := 10
const STEP := 1.0 / 60.0
const WAVE := 0.36                 ## m/s a ripple travels
const HOLLOW_MAX := 0.036          ## m from the middle to the rim, however hard you stir
const LEAN := 0.30                 ## the ladle leans out this far; more, and its end meets the bail
const GRIP := Vector3(-0.030, 0.205, 0)   ## the middle of the ladle's round grip, in its own space (build_clay_props.py soup_ladle)
const WALL := [Vector2(0.0, 0.208), Vector2(0.03, 0.2065), Vector2(0.078, 0.194)]   ## height, inner radius (build_kitchen.py INNER)
const NEAR := 5.0                  ## m: past this nobody sees it move, and it stands still
const SPELL := 1.7                 ## s one of the two pattern spells lasts (soup.gdshader)
## how many pieces an ingredient makes, and how big one is across (m). Honey, milk and cream only colour it.
const PIECES := {"potato": [4, 0.0145], "carrot": [5, 0.0165], "onion": [4, 0.0125], "turnip": [5, 0.0135], "mushroom": [4, 0.0145],
	"barley": [13, 0.006], "oats": [13, 0.0075], "corn": [14, 0.0065], "fish": [4, 0.0155], "herb": [7, 0.0085]}
const THICK := {"soup": 1.0, "stew": 1.5, "porridge": 2.8, "chowder": 2.0, "fishstew": 1.2, "mushsoup": 1.8, "carrotsoup": 2.0, "onionsoup": 1.0}   ## how soon its motion dies away
const BROTH := Color(0.80, 0.60, 0.30)   ## before anything is in it
const MILKY := {"porridge": 1.0, "chowder": 0.7, "fishstew": 0.35, "mushsoup": 0.8, "carrotsoup": 0.6}


class Piece:
	var node: MeshInstance3D
	var kind := ""
	var from_board := false
	var r := 0.01
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var yaw := 0.0
	var spin := 0.0
	var up := Vector3.UP
	var turn := Basis()        ## a slice off the board: how it lies now,
	var rest := Basis()        ## and floating, its cut face up
	var mid := Vector3.ZERO    ## its middle in its mesh
	var under := 0.0           ## m its middle floats below the surface


class Bubble:
	var node: MeshInstance3D
	var p := Vector2.ZERO
	var t := 0.0            ## below 0 it waits
	var life := 1.0
	var size := 0.01


var surface: MeshInstance3D
var ladle: Node3D                  ## the ladle's pivot at the pot's middle: rotation.y is where on its circle it is
var reach := 0.075                 ## how far out the cup goes round
var _cue := 0.0                    ## the arrow on the broth that shows the pace: how far round it is, and how clearly it is seen
var _cue_on := 0.0
var _gold := 9.0                   ## s since the golden swirl began
var level := 0.0                   ## m, the soup's height at rest
var radius := 0.2                  ## m, the pot's inside there
var omega := PackedFloat32Array()  ## rad/s of each ring, the way rotation.y counts
var pieces: Array[Piece] = []
var splashes := 0                  ## drops thrown so far (the check reads it)
var _splash_wait := 0.0
var _model: Node3D
var _spoon: Node3D
var _mat: ShaderMaterial
var _bit_mat: ShaderMaterial
var _tex: ImageTexture
var _h := PackedFloat32Array()     ## the waves, m
var _v := PackedFloat32Array()     ## and how fast they rise
var _inside := PackedInt32Array()
var _around := PackedInt32Array()  ## four neighbours for each of _inside; past the iron it is the cell itself, so waves come back
var _cell_r := PackedFloat32Array()
var _hollow := PackedFloat32Array()
var _turned := [PackedFloat32Array(), PackedFloat32Array()]
var _turn := 0.0
var _age := 0.0
var _bubbles: Array[Bubble] = []
var _steam: GPUParticles3D
var _drops: GPUParticles3D
var _drop_wait := 0.0
var _last_yaw := 0.0
var _ladle_w := 0.0
var _left := 0.0                   ## time not simulated yet
var _in: Array = []                ## the ingredients whose pieces are in
var _dish := ""
var _tint := Color(0, 0, 0, 0)
var _milky := 0.0
var _thick := 1.0
var _seasoned := 0
var _bowls := 0
var _rng := RandomNumberGenerator.new()


func _init(model: Node3D) -> void:
	name = "PotSoup"
	_model = model
	_rng.seed = 7
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every drawn frame
	omega.resize(RINGS)
	_hollow.resize(RINGS)
	for t in _turned:
		t.resize(RINGS)
	_h.resize(CELLS * CELLS)
	_v.resize(CELLS * CELLS)
	_cell_r.resize(CELLS * CELLS)
	for i in CELLS * CELLS:
		_cell_r[i] = _cell_at(i).length()
		if _cell_r[i] <= 1.0:
			_inside.append(i)
	for i in _inside:
		for d in [-1, 1, -CELLS, CELLS]:   # the disc never touches the sheet's edge cells' far side: |x| = 1 is outside it
			_around.append(i + d if i + d >= 0 and i + d < CELLS * CELLS and _cell_r[i + d] <= 1.0 else i)


func _ready() -> void:
	surface = MeshInstance3D.new()
	surface.mesh = _disc(40, 18)
	surface.custom_aabb = AABB(Vector3(-0.22, -0.06, -0.22), Vector3(0.44, 0.12, 0.44))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/soup.gdshader")
	_mat.render_priority = -1   # under its own steam and bubbles
	_mat.set_shader_parameter("noise", Fx.noise())
	_mat.set_shader_parameter("cells", float(CELLS))
	surface.material_override = _mat
	surface.visible = false
	add_child(surface)
	_bit_mat = ShaderMaterial.new()
	_bit_mat.shader = load("res://shaders/soup_bit.gdshader")
	var film := StandardMaterial3D.new()
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.roughness = 0.06
	film.rim_enabled = true
	film.rim_tint = 0.4
	for i in 12:
		var b := Bubble.new()
		b.node = _part("Bit_bubble", film)
		b.t = -_rng.randf() * 1.5
		_bubbles.append(b)
	ladle = Node3D.new()
	ladle.name = "LadlePivot"
	add_child(ladle)
	_spoon = Hands.clone_item("Kitchen_ladle")
	ladle.add_child(_spoon)
	_steam = Fx.steam(6, 2.6, 0.13, 0.17, 0.055)
	(_steam.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	(_steam.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.12
	Fx.vapor_mat(_steam).set_shader_parameter("near", 0.35)
	Fx.vapor_mat(_steam).set_shader_parameter("soft", 0.12)
	_steam.position.y = 0.17
	_steam.emitting = false
	add_child(_steam)
	var wet := StandardMaterial3D.new()
	wet.roughness = 0.15
	_drops = Fx.crumbs(9, 0.42, 0.0036, wet, 1.7)
	(_drops.process_material as ParticleProcessMaterial).initial_velocity_min = 0.5
	(_drops.process_material as ParticleProcessMaterial).initial_velocity_max = 1.15
	(_drops.process_material as ParticleProcessMaterial).spread = 32.0
	_drops.emitting = false
	add_child(_drops)
	_seat_ladle(0.0)
	_upload()


func _part(model: String, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = (_model.find_child(model, true, false) as MeshInstance3D).mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m


static func _cell_at(i: int) -> Vector2:   ## in disc radii
	return (Vector2(i % CELLS, i / CELLS) + Vector2(0.5, 0.5)) * 2.0 / CELLS - Vector2.ONE


static func _disc(seg: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3.ZERO)
	for i in range(1, rings + 1):
		for k in seg:
			var a := (k + 0.5 * (i % 2)) / float(seg) * TAU
			st.add_vertex(Vector3(cos(a), 0, sin(a)) * i / float(rings))
	for k in seg:
		for n in [0, 1 + k, 1 + (k + 1) % seg]:
			st.add_index(n)
	for i in range(1, rings):
		var a := 1 + (i - 1) * seg
		var b := a + seg
		var o := i % 2   # every other ring sits half a step round
		for k in seg:
			var n := (k + 1) % seg
			for v in ([a + k, b + k, b + n, a + k, b + n, a + n] if o == 0 else [a + k, b + k, a + n, a + n, b + k, b + n]):
				st.add_index(v)
	return st.commit()


# ---------------------------------------------------------------- what is in the pot

## While you stir too slow or too fast (`off`), a pale arrow runs round the broth at `turns` a second, your way round (`way`).
func pace(turns: float, off: bool, way: float, dt: float) -> void:
	if _cue_on <= 0.0:   # it sets out just ahead of the ladle
		_cue = -ladle.rotation.y + 0.9 * way
	_cue += turns * TAU * way * dt
	_cue_on = move_toward(_cue_on, 1.0 if off else 0.0, dt * 2.5)
	_mat.set_shader_parameter("cue", Vector3(fposmod(_cue, TAU), _cue_on, way))


## Five perfect circles in a row: gold ribbons wind through the broth.
func golden() -> void:
	_gold = 0.0


## Once a frame. n: the night (GameState.n); idle: nobody has the ladle.
func look(n: Dictionary, dt: float, grip: float, watched: bool) -> void:
	var count := int(n.get("potCount", 0))
	_fill(n, count)
	_colour(n, dt)
	surface.visible = true
	for q in pieces:
		q.node.visible = true
	var lit := float(n.get("fire", 100.0)) >= 25.0
	var hot := 0.0
	if n.get("pot") == "ready":
		hot = 0.45 if float(n.get("readyT", 0.0)) < Cooking.COOL else 0.0
	elif lit:
		hot = 1.0 if n.get("pot") == "cooking" else 0.45
	_steam.emitting = hot > 0.3
	if hot > 0.3:
		Sfx.bed("soup", global_position, 0.3 + 0.25 * hot, 1.2)
	reach = lerpf(reach, 0.075 if grip < 0.0 else 0.052 + 0.045 * grip, 1.0 - exp(-dt * 7.0))
	_mat.set_shader_parameter("hot", hot)
	if _gold < 3.0:
		_gold += dt
		_mat.set_shader_parameter("gold", smoothstep(0.0, 0.5, _gold) * (1.0 - smoothstep(1.9, 2.9, _gold)))
	_mat.set_shader_parameter("rich", clampf(float(n.get("goodStirs", 0)) / CozyStir.RICH, 0.0, 1.0))
	var want := _full(count)
	if n.get("pot") == "ready":
		want -= 0.045 * (1.0 - clampf(float(n.get("bowls", 0)) / (4.0 if GameState.has_up("bigpot") else 2.0), 0.0, 1.0))   # each bowl leaves less
	level = lerpf(level, want, 1.0 - exp(-dt * 3.0)) if level > 0.0 else want
	radius = _wall(level)
	surface.position.y = level
	_mat.set_shader_parameter("radius", radius + 0.004)   # a hair into the iron, so no gap shows
	if watched:
		_left = minf(_left + dt, STEP * 3.0)
		if _left >= STEP:
			var yaw := ladle.rotation.y
			var steps := int(_left / STEP)
			var w := clampf(wrapf(yaw - _last_yaw, -PI, PI) / (steps * STEP), -20.0, 20.0)
			_last_yaw = yaw
			_left -= steps * STEP
			for i in steps:
				step(w, hot, float(n.get("boilT", 0.0)) > 0.0)
			_upload()
			_place()
	_seat_ladle(dt)


static func _wall(y: float) -> float:
	for i in range(1, WALL.size()):
		if y <= WALL[i].x:
			return lerpf(WALL[i - 1].y, WALL[i].y, clampf(inverse_lerp(WALL[i - 1].x, WALL[i].x, y), 0.0, 1.0))
	return WALL[-1].y


static func _full(count: int) -> float:   ## m: plain broth, and higher with each thing that goes in
	return 0.037 + mini(count, 3) * 0.011


## The last of a jug goes in.
func land(at: Vector2) -> void:
	poke(at, 0.03, -0.25)


## A piece mesh for the board, in the pot's own paint.
func loose(kind: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = (_model.find_child("Bit_" + kind, true, false) as MeshInstance3D).mesh
	m.material_override = _bit_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## One piece let go of at `at`, in the pot's space. `of`: what it was on the board (PrepGame.bits); a slice goes in as the slice it is.
func drop(kind: String, at: Vector3, v: Vector3, of := {}) -> void:
	var q := Piece.new()
	q.kind = kind
	q.r = float(PIECES[kind][1])
	q.under = q.r * 0.10
	if of.has("mesh"):
		q.node = MeshInstance3D.new()
		q.node.mesh = of.mesh
		q.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q.node)
		for i in range(1, of.mesh.get_surface_count()):   # its cut faces take on the broth, as the small pieces do
			var wet: ShaderMaterial = of.mesh.surface_get_material(i).duplicate()
			wet.set_shader_parameter("broth", Color(Recipes.color(GameState.n.get("veg")), 0.45))
			q.node.set_surface_override_material(i, wet)
		q.r = of.r
		q.mid = of.mid
		q.turn = of.turn
		var half: Vector3 = of.half
		var flat := half.x < minf(half.y, half.z)
		q.rest = Basis(Vector3.BACK, PI / 2.0 * of.face) if flat else Basis()
		q.under = (half.x if flat else half.y) * 0.35
	else:
		q.node = _part("Bit_" + kind, _bit_mat)
	q.p = at
	q.v = v
	q.from_board = true
	q.yaw = 0.0 if of.has("mesh") else _rng.randf() * TAU
	q.spin = _rng.randf_range(-6, 6) * (0.3 if of.has("mesh") else 1.0)
	pieces.append(q)


## All of `kind` is in already (`drop`, or poured): `_fill` adds nothing for it.
func took(kind: String) -> void:
	_in.append(kind)


## Pieces for what is in the pot and was not dropped in by hand: a loaded night's, or a cheat's.
func _fill(n: Dictionary, count: int) -> void:
	var ings: Array = n.get("potIngs", []) if count > 0 else []
	if count > 0 and ings.is_empty():   # a cheat's pot, or an old save's
		ings = Recipes.RECIPE_PARTS.get(n.get("potDish"), Recipes.RECIPE_PARTS.soup).core
	var dish := (str(n.get("potDish")) if n.get("potDish") else "soup") if count > 0 else ""
	if (dish != _dish and _dish != "" and not _in.is_empty()) or ings.slice(0, _in.size()) != _in:
		for q in pieces:
			q.node.queue_free()
		pieces.clear()
		_in = []
		_seasoned = 0
		_bowls = 0
	_dish = dish
	_thick = THICK.get(dish, 1.0)
	for ing in ings.slice(_in.size()):
		_in.append(ing)
		_add(ing, false)
	if count <= 0:
		return
	var seasoned := int(n.get("seasonN", 0))
	if seasoned > _seasoned:
		if _seasoned < 1:   # the salt patters on the surface
			for i in 9:
				poke(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * 0.09, 0.016, -0.05)
		if seasoned > 1:
			_add("herb", n.get("pot") == "cooking")
		_seasoned = seasoned
	var bowls := int(n.get("bowls", 0)) if n.get("pot") == "ready" else 0
	if bowls < _bowls:   # a bowl ladled out
		poke(_ladle_at(), 0.05, -0.30)
	_bowls = bowls


## Plain broth takes on the dish's colour as things go in.
func _colour(n: Dictionary, dt: float) -> void:
	var k := 0.0 if _dish == "" else (_in.size() / 3.0 if n.get("pot") == "empty" else 1.0)
	var to := BROTH.lerp(Recipes.color(n.get("potDish")), k)
	var ease := 1.0 - exp(-dt * 2.0) if _tint.a > 0.0 else 1.0
	_tint = _tint.lerp(to, ease)
	_milky = lerpf(_milky, float(MILKY.get(_dish, 0.0)) * k, ease)
	_mat.set_shader_parameter("tint", _tint)
	_mat.set_shader_parameter("milky", _milky)
	_bit_mat.set_shader_parameter("tint", _tint)
	(_bubbles[0].node.material_override as StandardMaterial3D).albedo_color = Color(_tint.lightened(0.25), 0.5)
	(_drops.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = _tint


func _add(kind: String, falling: bool) -> void:
	if not PIECES.has(kind):
		return
	for i in int(PIECES[kind][0]):
		var q := Piece.new()
		q.kind = kind
		q.node = _part("Bit_" + kind, _bit_mat)
		var k := _rng.randf_range(0.85, 1.18)
		q.node.scale = Vector3.ONE * k
		q.r = float(PIECES[kind][1]) * k
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * (0.10 if falling else radius - 0.03)
		q.under = q.r * 0.10
		q.p = Vector3(at.x, level + (_rng.randf_range(0.10, 0.42) if falling else 0.0), at.y)
		q.yaw = _rng.randf() * TAU
		q.up = Vector3(_rng.randf_range(-1, 1), 1.2, _rng.randf_range(-1, 1)).normalized() if falling else Vector3.UP
		pieces.append(q)


# ---------------------------------------------------------------- the moving

## The pot's rotation.y convention: a point at angle a is (cos a, -sin a), and turning at w it moves at w (z, -x).
func _ladle_at() -> Vector2:
	return Vector2(cos(ladle.rotation.y), -sin(ladle.rotation.y)) * reach


func spin_at(r: float) -> float:
	var x := clampf(r / radius * RINGS - 0.5, 0.0, RINGS - 1.0)
	var i := mini(int(x), RINGS - 2)
	return lerpf(omega[i], omega[i + 1], x - i)


func _hollow_at(k: float) -> float:   ## k in disc radii
	var x := clampf(k * RINGS - 0.5, 0.0, RINGS - 1.0)
	var i := mini(int(x), RINGS - 2)
	return lerpf(_hollow[i], _hollow[i + 1], x - i)


## The surface over its rest height at p (m from the middle).
func height_at(p: Vector2) -> float:
	var g := (p / radius + Vector2.ONE) * 0.5 * CELLS - Vector2(0.5, 0.5)
	g = g.clamp(Vector2.ZERO, Vector2.ONE * (CELLS - 1.001))
	var i := int(g.y) * CELLS + int(g.x)
	var f := g - g.floor()
	return lerpf(lerpf(_h[i], _h[i + 1], f.x), lerpf(_h[i + CELLS], _h[i + CELLS + 1], f.x), f.y) + _hollow_at(p.length() / radius)


## Push the surface at p: `speed` m/s up (or down, below 0) in the middle of a spot `r` wide.
func poke(p: Vector2, r: float, speed: float) -> void:
	var c := p / radius
	var k := maxf(r / radius, 2.0 / CELLS)
	for i in _inside:
		var d := (_cell_at(i) - c).length() / k
		if d < 1.6:
			_v[i] += speed * exp(-d * d * 2.0)


func step(ladle_w: float, hot: float, boil: bool) -> void:
	_ladle_w = lerpf(_ladle_w, ladle_w, 0.35)
	_step_rings()
	_step_waves()
	_step_pieces()
	_step_bubbles(hot, boil)


func _step_rings() -> void:
	var was := omega.duplicate()
	var k := 2.6 * _thick * STEP
	for i in RINGS:
		var r := (i + 0.5) / RINGS
		var out := (was[i + 1] - was[i]) * pow((i + 1.0) / RINGS, 3) if i < RINGS - 1 else 0.0
		var inn := (was[i] - was[i - 1]) * pow(float(i) / RINGS, 3) if i > 0 else 0.0
		omega[i] = was[i] + clampf(k * (out - inn) / (r * r * r), -4.0, 4.0)
		var far := absf(r * radius - reach) / 0.045
		omega[i] += (_ladle_w - omega[i]) * (1.0 - exp(-3.4 * STEP * exp(-far * far)))   # the cup and handle pull
	omega[RINGS - 1] *= exp(-5.0 * _thick * STEP)                                         # the iron holds
	var fade := exp(-0.16 * _thick * STEP)
	var h := 0.0
	var mean := 0.0
	for i in RINGS:
		omega[i] *= fade
		var r := (i + 0.5) / RINGS * radius
		h += omega[i] * omega[i] * r / 9.8 * radius / RINGS
		_hollow[i] = h
		mean += h * (2.0 * i + 1.0) / (RINGS * RINGS)
	var squash := HOLLOW_MAX / (HOLLOW_MAX + h)   # like the real thing at an easy pace, never over the rim
	for i in RINGS:
		_hollow[i] = (_hollow[i] - mean) * squash   # as much soup as before: down in the middle is up at the rim
	# the pattern the broth carries
	_turn = fmod(_turn + omega[RINGS / 2] * STEP, TAU * 64.0)
	_age += STEP
	for s in 2:
		var t: PackedFloat32Array = _turned[s]
		var at := fmod(_age + s * SPELL, SPELL * 2.0)
		if at < STEP:
			t.fill(0.0)
		for i in RINGS:
			t[i] += (omega[i] - omega[RINGS / 2]) * STEP
		_turned[s] = t


func _step_waves() -> void:
	var dx := 2.0 * radius / CELLS
	var c2 := WAVE * WAVE / (dx * dx) * STEP
	var damp := exp(-2.6 * _thick * STEP)
	var at := _ladle_at() / radius
	var rel := _ladle_w - spin_at(reach)                 # how fast it cuts through the broth
	var go := Vector2(at.y, -at.x).normalized() * signf(rel)
	var push := minf(absf(rel) * reach, 0.9) * 13.0 * STEP
	var j := 0
	for i in _inside:
		var h := _h[i]
		_v[i] = (_v[i] + (_h[_around[j]] + _h[_around[j + 1]] + _h[_around[j + 2]] + _h[_around[j + 3]] - 4.0 * h) * c2) * damp
		j += 4
	if push > 0.0005:
		for i in _inside:
			var d := (_cell_at(i) - at) / 0.17
			var l := d.length_squared()
			if l < 4.0:
				_v[i] += push * d.dot(go) * exp(-l)      # heaped up before it, a trough behind
	var sum := 0.0
	for i in _inside:
		_h[i] = clampf(_h[i] + _v[i] * STEP, -0.018, 0.018)
		sum += _h[i]
	sum /= _inside.size()
	for i in _inside:
		_h[i] -= sum
	_drop_wait -= STEP
	if absf(rel) * reach > 0.62 and _drop_wait <= 0.0:   # too fast: it slops
		_drop_wait = 0.28
		splashes += 1
		_drops.position = Vector3(at.x * radius, level + 0.012, at.y * radius)
		(_drops.process_material as ParticleProcessMaterial).direction = Vector3(go.x * 0.6, 1.0, go.y * 0.6)
		_drops.restart()


func _step_pieces() -> void:
	_splash_wait -= STEP
	var L := _ladle_at()
	var Lv := Vector2(L.y, -L.x) * _ladle_w
	for q in pieces:
		var at := Vector2(q.p.x, q.p.z)
		var top := level + height_at(at)
		q.turn = q.turn.slerp(q.rest, 0.10).orthonormalized()
		# One landing per handful, including pieces that enter below the rising surface.
		if q.from_board and q.p.y <= top + q.r * 0.6:
			q.from_board = false
			if _splash_wait <= 0.0:
				Sfx.play("soup_heavy" if q.kind in ["potato", "turnip", "fish"] else "soup_light")
				_splash_wait = 0.18
		if q.p.y > top + q.r * 0.6:                      # still falling in
			q.v.y -= 9.8 * STEP
			q.p += q.v * STEP
			if q.p.y <= top + q.r * 0.6:                 # plop
				poke(at, q.r * 1.5, clampf(q.v.y * q.r * 22.0, -0.5, 0.0))
				q.v *= 0.35
			continue
		var e := 0.008
		var slope := Vector2(height_at(at + Vector2(e, 0)) - height_at(at - Vector2(e, 0)), height_at(at + Vector2(0, e)) - height_at(at - Vector2(0, e))) / (2.0 * e)
		var w := spin_at(at.length())
		var v := Vector2(q.v.x, q.v.z)
		var flow := Vector2(at.y, -at.x) * w
		v += (flow - v) * (1.0 - exp(-STEP * 0.075 / q.r))   # small things follow the broth, big ones lag
		v -= at * minf(w * w, 60.0) * 0.8 * STEP             # and it holds them on their circle, down the hollow's side
		v -= slope.limit_length(0.5) * 1.6 * STEP
		var away := at - L
		var near := q.r + 0.012
		if away.length() < near and L != at:                 # the ladle shoves it along
			away = away.normalized()
			at = L + away * near
			var into := (Lv - v).dot(away)
			if into > 0.0:
				v += away * into * 1.2
			q.v.y -= absf(_ladle_w) * 0.006
			q.spin += _ladle_w * 0.10
		at += v * STEP
		var lim := radius - q.r * 0.9
		if at.length() > lim:
			var n := at.normalized()
			at = n * lim
			v -= n * maxf(0.0, v.dot(n)) * 1.4
		q.spin += (w - q.spin) * 2.0 * STEP
		q.yaw += q.spin * STEP
		var y := level + height_at(at) - q.under          # mostly under, the top of it out
		q.v.y += ((y - q.p.y) * 260.0 - q.v.y * 11.0) * STEP
		q.p = Vector3(at.x, q.p.y + q.v.y * STEP, at.y)
		q.v = Vector3(v.x, q.v.y, v.y)
		q.up = q.up.lerp(Vector3(-slope.x * 1.6 + (v.x - flow.x) * 0.8, 1.0, -slope.y * 1.6 + (v.y - flow.y) * 0.8).normalized(), 0.12).normalized()
	for i in pieces.size():
		var a := pieces[i]
		for j in i:
			var b := pieces[j]
			var dx := a.p.x - b.p.x
			var dz := a.p.z - b.p.z
			var gap := (a.r + b.r) * 0.92
			var d2 := dx * dx + dz * dz
			if d2 >= gap * gap or d2 < 1e-9 or absf(a.p.y - b.p.y) > gap:
				continue
			var d := sqrt(d2)
			var n := Vector3(dx / d, 0, dz / d)
			var share := b.r * b.r / (a.r * a.r + b.r * b.r)
			a.p += n * (gap - d) * 0.5 * share
			b.p -= n * (gap - d) * 0.5 * (1.0 - share)
			var hit := (a.v - b.v).dot(n)
			if hit < 0.0:
				a.v -= n * hit * share
				b.v += n * hit * (1.0 - share)


func _step_bubbles(hot: float, boil: bool) -> void:
	for b in _bubbles:
		if hot < 0.3:
			b.t = minf(b.t, -0.2)
			continue
		var was := b.t
		b.t += STEP * (3.2 if boil else 1.0) * (1.0 if was < 0.0 else 1.0 / b.life)
		if was < 0.0 and b.t >= 0.0:
			b.t = 0.0
			b.p = Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * radius * 0.86
			b.size = _rng.randf_range(0.0035, 0.0085) * (1.7 if boil else 1.0)
			b.life = _rng.randf_range(0.35, 0.9)
		elif b.t >= 0.0:
			b.p += Vector2(b.p.y, -b.p.x) * spin_at(b.p.length()) * STEP
			if b.t >= 1.0:   # it bursts: the surface rings, and what floats by is nudged off
				poke(b.p, b.size * 1.6, -b.size * (34.0 if boil else 13.0))
				for q in pieces:
					var d := Vector2(q.p.x, q.p.z) - b.p
					if d.length() < 0.035:
						d = d.normalized() * 0.03
						q.v += Vector3(d.x, 0.02, d.y)
				b.t = -_rng.randf() * (0.25 if boil else 2.2 - 1.4 * hot)


# ---------------------------------------------------------------- drawing it

func _upload() -> void:
	var data := PackedFloat32Array()
	data.resize(CELLS * CELLS * 4)
	var a: PackedFloat32Array = _turned[0]
	var b: PackedFloat32Array = _turned[1]
	var j := 0
	for i in CELLS * CELLS:
		var x := clampf(_cell_r[i] * RINGS - 0.5, 0.0, RINGS - 1.0)
		var k := mini(int(x), RINGS - 2)
		var f := x - k
		var h := _h[i]
		if _cell_r[i] > 1.0:   # past the rim: as high as the nearest cell inside, or the smooth read would dip at the iron
			h = _h[_rim_cell(i)]
		data[j] = h + lerpf(_hollow[k], _hollow[k + 1], f)
		data[j + 1] = lerpf(omega[k], omega[k + 1], f)
		data[j + 2] = lerpf(a[k], a[k + 1], f)
		data[j + 3] = lerpf(b[k], b[k + 1], f)
		j += 4
	var im := Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RGBAF, data.to_byte_array())
	im.convert(Image.FORMAT_RGBAH)   # Apple's chips can't smooth 32-bit floats
	if _tex:
		_tex.update(im)
	else:
		_tex = ImageTexture.create_from_image(im)
		_mat.set_shader_parameter("field", _tex)
	_mat.set_shader_parameter("turn", fmod(_turn, TAU))
	_mat.set_shader_parameter("blend", 0.5 + 0.5 * cos(_age / SPELL * PI))   # the first spell starts at age 0, and must not be seen then


static var _rims := {}


static func _rim_cell(i: int) -> int:
	if not _rims.has(i):
		var p := (_cell_at(i).normalized() * (1.0 - 1.6 / CELLS) + Vector2.ONE) * 0.5 * CELLS
		_rims[i] = int(p.y) * CELLS + int(p.x)
	return _rims[i]


func _place() -> void:
	for q in pieces:
		var k := 1.0 if q.mid != Vector3.ZERO else q.node.scale.x
		var x := Vector3(cos(q.yaw), 0, -sin(q.yaw))
		var z := x.cross(q.up).normalized()
		var b := Basis(q.up.cross(z), q.up, z).scaled(Vector3.ONE * k) * q.turn
		q.node.transform = Transform3D(b, q.p - b * q.mid)
	for b in _bubbles:
		b.node.visible = b.t > 0.0
		if b.node.visible:
			var s := b.size * smoothstep(0.0, 0.8, b.t)
			b.node.scale = Vector3.ONE * maxf(s, 0.0005)
			b.node.position = Vector3(b.p.x, level + height_at(b.p) + s * (0.40 - 0.5 * (1.0 - b.t)), b.p.y)


## The cup hangs under the surface; pulled through the broth, the handle tips over ahead of it.
## The ladle as it stands, in the world.
func spoon_at() -> Transform3D:
	return _spoon.global_transform


func _seat_ladle(dt: float) -> void:
	var tip := clampf((_ladle_w - spin_at(reach)) * 0.022, -0.16, 0.16)
	var was: float = _spoon.get_meta("tip", 0.0)
	tip = lerpf(was, tip, 1.0 - exp(-dt * 9.0))
	_spoon.set_meta("tip", tip)
	_spoon.transform = Transform3D(Basis(Vector3.RIGHT, -tip) * Basis(Vector3.BACK, -LEAN), Vector3(reach + 0.015, -0.03, 0))
