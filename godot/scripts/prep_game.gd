class_name PrepGame
extends Control
## Getting a basket into the pot by hand, between the pantry and stir_game.gd. Three parts, all on the mouse:
## - `chop`: on the board by the hearth each thing is cut at its notches (cut_board.gd is all you see of it), grain is shaken from its sack;
## - `tip`: at the pot, E held, the board leans on the rim and your mitten sweeps the real pieces off its end into the broth;
## - then what came in a jug or jar: mouse up tips it, and it runs until it is empty.
## Let go of E and the rest stays on the board. Cooking owns the night's state: `put_in` is told as each ingredient is all in.

const POURED := ["honey", "milk", "cream"]
const CUTS := {"carrot": 4, "potato": 3, "onion": 3, "turnip": 3, "mushroom": 2, "fish": 3, "corn": 3}
const CUT_SOUND := {"carrot": "cut_crunchy", "corn": "cut_crunchy", "onion": "cut_crisp", "potato": "cut_dense", "turnip": "cut_dense", "mushroom": "cut_soft", "fish": "cut_soft"}
const SHAKES := 3
const NEAR := Vector2(2.5, 6.0)          ## px from a notch that is a perfect cut, and a good one
const FAR := 15.0                        ## further than this the knife finds nothing to cut
const EDGE := 0.17                       ## the board's end (build_kitchen.py Kitchen_board), its pieces fall past it
const GRIP := Vector3(-0.250, 0.010, 0.0)   ## the middle of its handle
const TOP := 0.020
const LIP := Vector3(0.0, 0.275, 0.085)  ## where a jug's lip is held over the pot, short of the bail
const LEAN := 0.20                       ## the board's slope
const YAW := 0.42                        ## its handle off to your left, so neither arm covers it

var cook: Cooking
var chop := {}              ## {list, at, kind, cuts: [{x, done}], x, down, slide, shaken, wait, res, did, end}; every x in pixels from the food's middle
var board: CutBoard         ## the cutting, as you see it
var tip := {}               ## {k: how far the board or jug has come up} while E is held at the pot
var bits: Array = []        ## on the board: {kind, s, l, r, yaw, node}; s along it toward the pot, l across. The slices you cut (CutBoard.slices) also: {mesh, mid, half, turn, h, w, d, face}
var jug := ""               ## what is being poured
var left := 1.0             ## how much is still in it
var tilt := 0.0
var hand := Vector2(-0.13, 0.0)   ## the mitten on the board, as s, l
var _of := ""               ## the basket `bits` were laid out for
var _lift := 0.0
var _at := Vector3.ZERO     ## where the sweeping mitten is, on the board
var _sweep_wait := 0.0
var _sweeping := false
var _board: Node3D          ## board, pieces and both mittens, in the pot's space
var _arms: WorldArms          ## both arms and their light, in world space
var _hold_arm: Node3D
var _brush: Node3D
var _jug: Node3D
var _pour_arm: Node3D
var _run: MeshInstance3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func at_pot() -> bool:
	return not tip.is_empty()


func _sens() -> float:
	return float(GameState.settings.get("sens", 1.0))


# ---------------------------------------------------------------- the block

func start_chop() -> void:
	var list: Array = cook._basket().filter(func(k): return not k in POURED)
	chop = {"list": list, "at": -1, "kind": "", "cuts": [], "x": 0.0, "down": 9.0, "slide": 1.0, "shaken": 0.0, "wait": 0.0, "res": [], "did": [], "end": 0.0}
	if is_instance_valid(board):
		board.free()
	board = CutBoard.new()
	board.setup(self, cook.block_knife, cook.block_board)
	_next()


func _next() -> void:
	var C := chop
	C.at += 1
	C.wait = 0.0
	C.cuts = []
	if C.at >= C.list.size():
		C.kind = ""
		C.end = 0.001
		Sfx.play("board_scrape")
		return
	var was: String = C.kind
	C.kind = C.list[C.at]
	Sfx.play("basket_pick")
	C.slide = 1.0 if was != "" and CUTS.has(was) == CUTS.has(C.kind) else 1.7   # your hand fetches the knife first, or lays it down
	C.shaken = 0.0
	if CUTS.has(C.kind):
		var n: int = CUTS[C.kind]
		var span: float = CutBoard.FOOD[C.kind][0] * 1.5
		for i in n:
			C.cuts.append({"x": roundf(((i + 0.5) / n - 0.5) * span + randf_range(-3.0, 3.0)), "done": false})
	board.lay(C.kind, C.cuts)


## Click or E: the knife comes down where it is (or the sack gets a shake).
func cut() -> void:
	var C := chop
	if C.is_empty() or C.kind == "" or C.slide > 0.05 or C.wait > 0.0 or C.down < CutBoard.UP * 0.8:
		return
	C.down = 0.0
	if not CUTS.has(C.kind):
		C.shaken = minf(1.0, C.shaken + 1.0 / SHAKES)
		board.spill()
		Sfx.play("salt")   # barley or oats out of the sack
		if C.shaken > 0.99:
			C.res.append("perfect")
			C.wait = 1.3
		return
	var best := {}
	var off := INF
	for c in C.cuts:
		var d: float = C.x - c.x - board.shift(c.x)
		if not c.done and absf(d) < absf(off):
			best = c
			off = d
	C["stop"] = 0.0
	C["land"] = "tap"
	if best.is_empty() or absf(off) > FAR:
		C.stop = board.top_at(C.x)   # nothing to cut here: it only taps the skin
		return
	C.land = "perfect" if absf(off) <= NEAR.x else ("good" if absf(off) <= NEAR.y else "miss")
	var lo: float = -CutBoard.FOOD[C.kind][0] + 3.0
	var hi := -lo
	for c in C.cuts:   # it is cut where the knife is, not where it should have been
		if c != best:
			if c.x < best.x:
				lo = maxf(lo, c.x + 5.0)
			else:
				hi = minf(hi, c.x - 5.0)
	best.x = clampf(best.x + off, lo, hi)
	best.done = true
	board.slice(best.x)


## The edge meets the board: only now does the slice fall, and you hear and see how good it was.
func _land() -> void:
	var C := chop
	var grade: String = C.land
	C.land = ""
	if grade == "tap":
		Sfx.play("knife_board")
		return
	Sfx.play(CUT_SOUND[C.kind])   # no reward sound for a cut: the knife is enough (Kevin, 2026-12-28)
	C.res.append(grade)
	board.chips(C.x)
	board.fall()
	if C.cuts.all(func(c): return c.done):
		C.wait = 1.3


func _finish_chop() -> void:
	var C := chop
	chop = {}
	var good: int = C.res.count("perfect") * 2 + C.res.count("good")
	var share: float = good / float(maxi(1, C.res.size() * 2))
	GameState.n["cutUp"] = true
	for q in bits:
		if is_instance_valid(q.node):
			q.node.queue_free()
	bits = board.slices()   # what you cut is what you carry, and what goes in
	_of = ",".join(cook._basket())
	left = 1.0
	jug = ""
	GameState.n["prepPts"] = 2 if share >= 0.8 else (1 if share >= 0.45 else 0)   # a head start on the pot's first star
	cook._note("Even pieces!" if share >= 0.8 else "Take the board to the pot.")


func _step_chop(dt: float) -> void:
	var C := chop
	C.down += dt
	C.slide = maxf(0.0, C.slide - dt * 1.9)
	if C.get("land", "") != "" and C.down >= CutBoard.THROUGH:
		_land()
	if C.end > 0.0:
		C.end += dt / 0.95
	board.step(dt, C)
	if C.end >= 1.0:
		_finish_chop()
		return
	if C.wait > 0.0:
		C.wait -= dt
		if C.wait <= 0.0:
			C.did.append(C.kind)
			board.keep()
			_next()
			return
	if not cook.near(Cooking.BLOCK_AT, 2.4):
		chop = {}


## The knife along the board, in pixels.
func aim(by: float) -> void:
	if chop.down >= CutBoard.LIFT:   # until then the stroke is made
		chop.x = clampf(chop.x + by, -70.0, 102.0)


# ---------------------------------------------------------------- the pot

## A board cut up before this was loaded: one lane for each thing, in the small pieces that float in a loaded pot.
## shortcut: the save keeps no slices, so quitting between the board and the pot swaps them for these; save the cuts if anyone minds.
func lay_out() -> void:
	var b := cook._basket()
	var key := ",".join(b)
	if _of == key:
		return
	_of = key
	for q in bits:
		if is_instance_valid(q.get("node")):
			q.node.queue_free()
	bits = []
	left = 1.0
	jug = ""
	if not GameState.n.get("cutUp"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var solid := b.filter(func(k): return not k in POURED)
	for i in solid.size():
		var k: String = solid[i]
		var n: int = SoupPot.PIECES[k][0]
		var r: float = SoupPot.PIECES[k][1]
		var wide := 0.18 / solid.size()
		var across := maxi(1, int(wide / (r * 2.1)))
		for j in n:
			bits.append({"kind": k, "s": -0.03 + (j / across - n / across * 0.5) * r * 2.2 + rng.randf_range(-0.2, 0.2) * r,
				"l": -0.09 + wide * (i + (j % across + 0.5) / across) + rng.randf_range(-0.15, 0.15) * r, "r": r, "yaw": rng.randf() * TAU, "node": null})


## E at the pot: up comes the board, or the jug once the board is clear.
func grab() -> void:
	if at_pot() or not GameState.n.get("cutUp"):
		return
	lay_out()
	tip = {"k": 0.0}
	hand = Vector2(-0.19, 0.0)   # behind everything on it
	_sweeping = false
	_sweep_wait = 0.0
	tilt = 0.0
	_build()
	_pick()


func _pick() -> void:
	jug = ""
	if bits.is_empty():
		for k in cook._basket():
			if k in POURED:
				jug = k
				break
	tip["k"] = 0.0
	tilt = 0.0
	if _jug:
		_jug.queue_free()
		_jug = null
	if is_instance_valid(_pour_arm):
		_pour_arm.visible = false
	Sfx.play("board_scrape" if jug == "" else "pick_take")
	if jug != "":
		_jug = _build_jug(jug)
		cook.pot.add_child(_jug)


func release() -> void:
	tip = {}
	for q in [_board, _jug, _run, _arms]:
		if is_instance_valid(q):
			q.queue_free()
	for q in bits:
		q.node = null
	_board = null
	_jug = null
	_run = null
	_arms = null


func _build() -> void:
	_board = Node3D.new()
	_board.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cook.pot.add_child(_board)
	_board.add_child(cook.kitchen_part("Kitchen_board"))
	for q in bits:
		q.node = piece(q)
		_board.add_child(q.node)
	_arms = WorldArms.new(cook._hands(), cook.pot.global_position + Vector3(-0.45, 0.75, 0.55))
	cook.pot.add_child(_arms)
	_hold_arm = _arms.arm("clamp", true)
	_brush = _arms.arm("flat", false)
	_pour_arm = _arms.arm("grip", false, 0.007)
	WorldArms.soft(_board)
	_run = MeshInstance3D.new()   # what runs out of a jug: a thread, thinner as it falls
	var thread := CylinderMesh.new()
	thread.top_radius = 0.0095
	thread.bottom_radius = 0.0055
	thread.height = 1.0
	thread.radial_segments = 8
	thread.material = StandardMaterial3D.new()
	thread.material.roughness = 0.2
	_run.mesh = thread
	_run.visible = false
	_run.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cook.pot.add_child(_run)


## What lies on the board, as a model of its own, where it lies.
func piece(q: Dictionary) -> Node3D:
	var n: Node3D
	if q.has("mesh"):
		n = MeshInstance3D.new()
		n.mesh = q.mesh
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif q.has("heap"):
		n = Hands.clone_item("Heap_" + q.kind)
		n.scale = Vector3.ONE * 0.36
	else:
		n = cook.pot.loose(q.kind)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_put(q, n)
	return n


func _put(q: Dictionary, n: Node3D) -> void:
	var s: float = q.get("x", q.s)
	if q.has("mesh"):
		var b: Basis = Basis(Vector3.UP, q.yaw) * q.turn
		n.transform = Transform3D(b, Vector3(s, q.h, q.l) - b * q.mid)
		return
	n.position = Vector3(s, q.get("h", TOP + q.r * 0.75), q.l)
	n.rotation.y = q.yaw


## From where they come up: out of sight under the view, as the pot sees it.
func _below() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cook.pot.global_basis.inverse() * (cam.global_basis * Vector3(0.0, -0.62, 0.30)) if cam else Vector3.ZERO


## The jug with its handle toward you and your fist round it.
func _build_jug(k: String) -> Node3D:
	var g := Node3D.new()
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var o := Hands.clone_item(Recipes.ING[k].model)
	o.rotation.y = -PI / 2.0   # its handle is at +X
	g.add_child(o)
	WorldArms.soft(g)
	(_run.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.87, 0.55, 0.13) if k == "honey" else Color(0.95, 0.92, 0.85)
	return g


const SIZES := {"milk": Vector2(0.066, 0.150), "cream": Vector2(0.050, 0.112), "honey": Vector2(0.044, 0.090)}   ## out to its handle, and how tall


## The mouse, in pixels: up is away from you.
func move(rel: Vector2) -> void:
	if not at_pot():
		return
	if jug != "":
		tilt = clampf(tilt - rel.y * 0.0035 * _sens(), 0.0, 1.0)
		return
	var was := hand
	hand.x = clampf(hand.x - rel.y * 0.0011 * _sens(), -0.19, EDGE + 0.01)
	hand.y = clampf(hand.y + rel.x * 0.0011 * _sens(), -0.09, 0.09)
	var go := hand.x - was.x
	_lift = 1.0 if go < -0.0003 else (0.0 if go > 0.0003 else _lift)   # drawn back it is lifted over them
	if go < -0.0003:
		_sweeping = false
	if go <= 0.0:
		return
	var off := []
	var pushed := []   # slices push the ones before them along
	bits.sort_custom(func(a, b): return a.s < b.s)
	for q in bits:
		var w: float = q.get("w", q.r)
		var to := -INF
		if absf(q.l - hand.y) <= 0.052 + q.get("d", q.r) * 0.5 and q.s >= was.x - 0.01:
			to = hand.x + 0.030 + w
		if q.has("mesh"):
			for m in pushed:
				if absf(m.l - q.l) < (m.d + q.d) * 0.35:
					to = maxf(to, m.s + (m.w + w) * 0.9)
		if q.s > to:
			continue
		# The first piece touched starts the stroke. Pulling the mitten back is silent.
		if not _sweeping:
			_sweeping = true
			if _sweep_wait <= 0.0:
				Sfx.play("veg_sweep")
				_sweep_wait = 0.30
		q.s = to + (0.0 if q.has("mesh") else randf() * 0.004)
		q.l = clampf(q.l + randf_range(-0.002, 0.002), -0.1, 0.1)
		q.yaw += go * (5.0 if q.has("mesh") else 30.0) * (0.5 if int(q.l * 1000.0) % 2 else -0.5)
		if q.has("mesh"):
			pushed.append(q)
		if q.s > EDGE:
			off.append(q)
	for q in off:
		bits.erase(q)
		var from: Vector3 = cook.pot.global_transform.affine_inverse() * (_board.global_transform * Vector3(EDGE + 0.008, TOP + q.r, q.l)) if _board else Vector3(q.l, 0.2, 0.1)
		if _board and q.has("mesh"):
			from = cook.pot.global_transform.affine_inverse() * (_board.global_transform * Vector3(EDGE + 0.008, q.h, q.l))
			q.turn = (cook.pot.global_basis.inverse() * _board.global_basis).orthonormalized() * Basis(Vector3.UP, q.yaw) * q.turn
		cook.pot.drop(q.kind, from, Vector3(sin(YAW), 0, -cos(YAW)) * (randf_range(0.18, 0.5) if q.has("mesh") else randf_range(0.10, 0.26)) + Vector3(randf_range(-0.04, 0.04), -0.1, 0), q)
		if q.node:
			q.node.queue_free()
		if not bits.any(func(b): return b.kind == q.kind):
			_in(q.kind)


## An ingredient is all in.
func _in(k: String) -> void:
	cook.put_in(k)
	_of = ",".join(cook._basket())   # what is left on the board stays where it lies
	if cook._basket().is_empty():
		get_tree().create_timer(0.35).timeout.connect(release)
	elif bits.is_empty():
		_pick()


func _step_tip(dt: float) -> void:
	tip.k = minf(1.0, tip.k + dt * (2.0 if jug == "" else 3.0))
	_sweep_wait -= dt
	var k: float = tip.k * tip.k * (3.0 - 2.0 * tip.k)
	if _board:
		_board.visible = jug == ""
		var b := Basis(Vector3.UP, PI / 2.0 - YAW) * Basis(Vector3.BACK, -LEAN * k)
		_board.transform = Transform3D(b, Vector3(-0.055, 0.225, 0.085) + _below() * (1.0 - k) - b * Vector3(EDGE, 0, 0))
		for q in bits:
			if q.node:
				q["x"] = lerpf(q.get("x", q.s), q.s, 1.0 - exp(-dt * 30.0))
				_put(q, q.node)
		var g := _board.global_transform
		if jug == "":
			if _hold_arm:
				Hands.hold_board(_hold_arm, g * GRIP, -g.basis.x, g.basis.y)
				_arms.straight(_hold_arm)
			var to := Vector3(hand.x - 0.030, TOP + 0.042 + (_lift + smoothstep(-0.08, -0.15, hand.x)) * 0.030, hand.y + 0.03)
			_at = _at.lerp(to, 1.0 - exp(-dt * 30.0)) if tip.k > 0.05 else to
			_arms.reach(_brush, g * _at, g.basis.x.normalized(), g.basis.z.normalized() * 1.1, g.basis.y)
		else:
			for a in [_hold_arm, _brush]:
				if a:
					a.visible = false
	if jug != "" and _jug:
		_step_pour(dt, k)


## Tipped far enough it runs, faster the further; the emptier the jug, the further it has to go.
func pour(dt: float) -> float:
	var from := lerpf(0.72, 0.38, left)
	var flow := clampf((tilt - from) / 0.24, 0.0, 1.0)
	left -= flow * dt * (0.45 if jug == "honey" else 0.6)
	if left <= 0.0:
		left = 1.0
		cook.pot.land(Vector2(LIP.x, LIP.z))
		_in(jug)
	return flow


func _step_pour(dt: float, k: float) -> void:
	var size: Vector2 = SIZES[jug]
	var node := _jug
	var b := Basis(Vector3.UP, 1.40) * Basis(Vector3.RIGHT, -tilt * 1.75 * k)   # its handle to your right, so you see it run
	node.transform = Transform3D(b, LIP + _below() * (1.0 - k) - b * Vector3(0, size.y, -size.y * 0.27))
	_arms.reach(_pour_arm, node.global_transform * Vector3(0, size.y * 0.32, size.x + 0.020), node.global_basis.y.normalized())
	var flow := pour(dt) if k > 0.95 else 0.0
	if _run == null:
		return
	if _run.visible and flow <= 0.0:
		Sfx.play("pour_drips")
	_run.visible = flow > 0.0
	if flow > 0.0:
		var foot := cook.pot.level - 0.008
		_run.scale = Vector3(0.35 + flow * 0.65, LIP.y - foot, 0.35 + flow * 0.65)
		_run.position = Vector3(LIP.x, (LIP.y + foot) * 0.5, LIP.z - 0.004)
		cook.pot.poke(Vector2(LIP.x, LIP.z), 0.028, -1.6 * flow * dt)
		Sfx.hold("pour", 0.4 + flow * 0.5, 0.8 + (1.0 - left) * 0.4)


func _process(dt: float) -> void:
	if not chop.is_empty():
		if not GameState.ui_open:
			aim(Input.get_axis("left", "right") * 70.0 * dt)
			if Input.is_action_just_pressed("back"):   # you step away: what is not chopped goes back in the basket
				chop = {}
		if not chop.is_empty():
			_step_chop(dt)
	if at_pot():
		if not cook.near_pot(2.8) or GameState.n.get("pot") == "ready":
			release()
		else:
			_step_tip(dt)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if GameState.ui_open:
		return
	var press: bool = (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E) \
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if not chop.is_empty():
		if e is InputEventMouseMotion:
			aim(e.relative.x * 0.16 * _sens())
			get_viewport().set_input_as_handled()   # the view does not turn while you chop
		elif press:
			cut()
			get_viewport().set_input_as_handled()
	elif at_pot():
		if e is InputEventMouseMotion:
			move(e.relative)
			get_viewport().set_input_as_handled()
		elif e is InputEventKey and not e.pressed and e.physical_keycode == KEY_E:
			release()
		elif e is InputEventMouseButton:
			if not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				release()
			get_viewport().set_input_as_handled()   # not the hotbar


func _hint(text: String, wide := 380.0) -> void:
	var vp := get_viewport_rect().size
	PadFrame.label(self, {"o": Vector2(vp.x * 0.5 - wide * 0.5, vp.y * 0.67 - 380.0 * PadFrame.H / PadFrame.W), "k": 1.0, "cw": wide}, text)


func _draw() -> void:
	if GameState.ui_open:
		return
	if at_pot():
		_hint("Mouse up pours the %s" % Recipes.ING[jug].word if jug != "" else "Sweep mouse up into the pot")
	elif not chop.is_empty() and chop.kind != "":
		CozyPad.drawn = Engine.get_process_frames()   # no prompt under the crosshair meanwhile
		_hint(Keys.say("Aim at a dashed line · click or E cuts · press S to leave" if CUTS.has(chop.kind) else "Click or E to add %s · press S to leave" % Recipes.ING[chop.kind].word, true), 560.0)
