class_name CutBoard
extends Node3D
## Cutting on the board by the hearth, for real (Christian, 2027-01-01, in place of the pixel pad): the clay food lies on the board under your left
## mitten, the knife hangs over it in your right, and where you bring it down the food is cut in two (mesh_cut.gd) and the slice falls away from it.
## Oats and barley are tipped out of their sack instead. Lives in the board's own space while you chop: x along the board to your right, y up, z
## toward you. prep_game.gd owns what is cut and how well (`PrepGame.chop`, in the pixels it always counted in: `px`), this is all you see of it.

const TOUCH := 0.06      ## seconds from the click: the edge meets the skin,
const THROUGH := 0.16    ## is through to the board,
const LIFT := 0.24       ## starts back up,
const UP := 0.42         ## and hangs ready again
const TOP := 0.020       ## the board's face
const MID := 0.045       ## where the food lies, toward you from the board's middle
const GAP := 0.009       ## m a slice stands off from what is still to be cut
const LEAN := 0.95       ## rad a slice leans on the next one
const END := 0.160       ## the slices keep short of the board's end
const ARM := 1.0         ## how large the arms are drawn,
const SHOULDER := Vector3(0.50, -0.52, 0.0)   ## and where they come from: the corners of the view, clear of the food
const LIT := 1 | Fire.SNOW_LAYER   ## what lies on the board shows by the arms' own light too: a dark kitchen hides the cut
const SACK := 0.6        ## how large a sack is drawn: its own size hides the board
const SLANT := 0.68        ## rad: and how far aslant the handle lies in its palm
const TURN := 0.42         ## rad: how far its wrist is turned on the handle, as modelled (build_knife_arm.py)
const GLOW := 0.9
const ROW := Vector2(-0.168, 0.172)   ## what is cut waits along the back from here to here, as large as it was: two foods at most, the last one stays put
const BACK := -0.115     ## and that row's far side
const HEAP := 0.8        ## how large a heap of grain is drawn
const AWAY := Vector3(-0.06, 0.10, 0.44)   ## under the view: where food comes up from
## What each looks like cut: its half length in pixels, how it is laid (rad about z, about x, size), where its body starts and ends along x once laid,
## the flesh, its heart and its skin. In the order of `kind` in cut_flesh.gdshader.
const FOOD := {
	"carrot": [50, 0.0, 0.0, 1.0, -0.067, 0.082, Color("f58a3c"), Color("ffc98a"), Color("b8481a")],
	"potato": [40, 0.0, 0.0, 1.0, -0.059, 0.060, Color("f3dc9c"), Color("fbeec4"), Color("8d6233")],
	"onion": [29, PI / 2.0, 0.0, 1.0, -0.100, 0.0, Color("f7efe2"), Color("dcc4e6"), Color("a55c34")],
	"turnip": [30, PI / 2.0, 0.0, 1.0, -0.096, -0.006, Color("f4ecdf"), Color("fffaf2"), Color("b996ae")],
	"mushroom": [36, 0.0, 0.0, 1.0, -0.040, 0.040, Color("ecdcc0"), Color("f8eeda"), Color("7c5236")],
	"fish": [54, 0.0, PI / 2.0, 0.7, -0.105, 0.105, Color("f0977c"), Color("fbd0bd"), Color("6d8d98")],
	"corn": [48, 0.0, 0.0, 1.0, -0.066, 0.120, Color("f6cf55"), Color("ffe88f"), Color("c98f1c")],
}

var prep: PrepGame
var px := 0.0015               ## metres a pixel of `PrepGame.chop`, for what lies there now
var pieces: Array = []         ## left to right: {part, node, lo, hi, tall, dots, mid, from, to, t}; `from`/`to`/`now` = {x, y, a}: its middle and how far it has toppled
var _cut := {}                 ## the cut a worker is making: {i: the piece, out: its halves, task}
var _kind := ""
var _food: Node3D              ## what is being cut, its left end at home
var _done: Array = []          ## what is cut already, on the board: {kind, node, pieces}
var _row := ROW.x              ## how far along the back it is full
var _slot = null               ## where at the back this one goes
var _cx := 0.0                 ## where the food's middle lies along the board
var _west := 0.0               ## its body's left end, from its middle
var _high := 0.05              ## how high the food stands
var _marks := PackedFloat32Array()
var _guide: ShaderMaterial     ## on the board: where the knife will land
var _knife: Node3D
var _rest: Transform3D         ## the knife where it lies on the counter
var _knife_home: Transform3D
var _home: Transform3D         ## the board where it lies
var _ground: Transform3D       ## and that in the world
var _arms: WorldArms
var _left: Node3D
var _right: Node3D
var _tip_hand: Node3D          ## your right one on a sack
var _lift_hand: Node3D         ## your left one on the board's handle
var _have := 0.0               ## 0 your right hand is out of view, .4 on the knife as it lies, 1 it has it over the food
var _by := 0.0                 ## 0 your left hand is out of view, 1 it is at the food
var _off := 0.0                ## how far everything has gone again
var _sack: Node3D
var _heap: Node3D
var _pour := 0.0               ## how far the sack is tipped
var _pour_t := 9.0
var _full := 0.0
var _bits: Array = []          ## chips and grain in the air and on the board: {n, v, t}
var _dodge := 0.0              ## the left hand draws back from the knife


func setup(p: PrepGame, knife: Node3D, board: Node3D) -> void:
	prep = p
	name = "CutBoard"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_home = board.transform
	board.add_child(self)
	_knife = knife
	_ground = global_transform
	_rest = _ground.affine_inverse() * knife.global_transform
	_knife_home = knife.transform
	_guide = _overlay()
	for m: MeshInstance3D in _meshes(board):
		if not is_ancestor_of(m):
			m.material_overlay = _guide
			m.layers = LIT
	for m: MeshInstance3D in _meshes(knife):
		m.layers = LIT
	_arms = WorldArms.new(prep.cook._hands(), global_transform * Vector3(-0.55, 1.15, 0.15))
	_arms.size = ARM
	_arms.shoulder = SHOULDER
	_arms.glow.light_energy = 0.0
	add_child(_arms)
	_left = _arms.arm("flat", true)
	_right = _arms.arm("knife", false)
	if _right:
		_right.set_meta("cup", Vector3(0.042 * sin(TURN), -0.0215, 0.040 - 0.042 * cos(TURN)))
	_tip_hand = _arms.arm("flat", false)
	_lift_hand = _arms.arm("clamp", true)
	# the light falls on the counter and all round it, and the hands, the knife, the food and the board throw their shadows in it
	var l := _arms.glow
	l.light_cull_mask = 0xFFFFF
	l.shadow_enabled = Quality.pick("q_shadow") > 0
	l.shadow_caster_mask = Fire.SNOW_LAYER
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.shadow_opacity = 0.8
	l.shadow_bias = 0.02
	l.shadow_normal_bias = 0.6
	for m: MeshInstance3D in _meshes(_arms):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func _meshes(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else [])


func _overlay() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cut_guide.gdshader")
	m.set_shader_parameter("marks", PackedFloat32Array([9.0, 9.0, 9.0, 9.0, 9.0]))
	return m


# ---------------------------------------------------------------- what lies there

## The next thing out of the basket. `cuts`: its notches, in pixels from its middle; none for a sack.
func lay(kind: String, cuts: Array) -> void:
	_kind = kind
	_slot = null
	_marks = PackedFloat32Array()
	pieces = []
	_food = Node3D.new()
	_food.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_food)
	_sack = null
	if not FOOD.has(kind):
		_sack = Hands.clone_item(Recipes.ING[kind].model)
		_sack.scale = Vector3.ONE * SACK
		add_child(_sack)
		_heap = Hands.clone_item("Heap_" + kind)
		_heap.visible = false
		_food.add_child(_heap)
		for m: MeshInstance3D in _meshes(_heap):
			m.layers = LIT
		_food.position = Vector3(-0.02, TOP, MID)
		_full = 0.0
		_pour_t = 9.0
		WorldArms.soft(_sack)
		return
	var F: Array = FOOD[kind]
	var model := Hands.clone_item("Fish_trout" if kind == "fish" else Recipes.ING[kind].model)
	var src: MeshInstance3D = _meshes(model)[0]
	var half: float = (F[5] - F[4]) * 0.5
	px = half / F[0]
	_west = -half
	var b := Basis(Vector3.BACK, F[1]) * Basis(Vector3.RIGHT, F[2]) * Basis.from_scale(Vector3.ONE * F[3])
	var part := MeshCut.take(src.mesh, Transform3D(b, Vector3(-(F[4] + F[5]) * 0.5, 0, 0)))
	if kind in ["turnip", "carrot"]:   # the leaves are off already: a turnip's would stand in the board, and nobody wants them in the soup
		part = MeshCut.split(part, -half - 0.014)[1]
	var skin := src.get_active_material(0)
	model.free()
	var low := INF
	for i in part.idx:
		low = minf(low, part.v[i].y)
	for q in [part] + part.caps:
		q.v = Transform3D(Basis(), Vector3(0, -low, 0)) * (q.v as PackedVector3Array)
	var flesh := ShaderMaterial.new()
	flesh.shader = preload("res://shaders/cut_flesh.gdshader")
	flesh.set_shader_parameter("kind", FOOD.keys().find(kind))
	flesh.set_shader_parameter("flesh", F[6])
	flesh.set_shader_parameter("heart", F[7])
	flesh.set_shader_parameter("skin", F[8])
	_food.set_meta("skin", skin)
	_food.set_meta("flesh", flesh)
	_cx = half - minf(0.115, half + 0.045)
	_food.position = Vector3(_cx, TOP, MID)
	for c in cuts:
		_marks.append(c.x * px)
	_high = 0.0
	for i in part.idx:   # the body's: a carrot's greens stand higher
		if part.v[i].x > _west + 0.012:
			_high = maxf(_high, part.v[i].y)
	pieces = [_piece(part)]


## One piece of it, standing where it grew.
func _piece(part: Dictionary) -> Dictionary:
	return _stand(_make(part, _food.get_meta("skin"), _food.get_meta("flesh")))


## Its mesh and its outline from the front, 2 mm fine. No node is touched: this runs on a worker while the knife comes down.
static func _make(part: Dictionary, skin: Material, flesh: Material) -> Dictionary:
	var v: PackedVector3Array = part.v
	var had := PackedByteArray()
	had.resize(v.size())
	var seen := {}
	for i: int in part.idx:
		if had[i] == 0:
			had[i] = 1
			seen[Vector2i(roundi(v[i].x * 500.0), roundi(v[i].y * 500.0))] = true
	var dots := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := -lo
	var near := -INF
	var back := INF
	for i: int in part.idx:
		near = maxf(near, v[i].z)
		back = minf(back, v[i].z)
	for k: Vector2i in seen:
		var at := Vector2(k) / 500.0
		dots.append(at)
		lo = lo.min(at)
		hi = hi.max(at)
	return {"part": part, "mesh": MeshCut.mesh(part, skin, flesh), "lo": lo.x, "hi": hi.x, "tall": hi.y - lo.y, "dots": dots, "mid": (lo + hi) * 0.5, "z": (near + back) * 0.5, "deep": near - back}


func _stand(p: Dictionary) -> Dictionary:
	var node := MeshInstance3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.mesh = p.mesh
	node.layers = LIT
	var o := _overlay()
	o.set_shader_parameter("middle", _high * 0.5)
	node.material_overlay = o
	_food.add_child(node)
	var stand := {"x": p.mid.x, "y": p.mid.y, "a": 0.0}
	p.merge({"node": node, "from": stand, "to": stand, "now": stand, "t": 9.0})
	return p


## Cuts it at `x` pixels from its middle, on a worker thread: it takes up to 25 ms, and the knife is not through for 160 (`fall` needs it then).
func slice(x: float) -> void:
	var at := x * px
	for i in pieces.size():
		if at > pieces[i].lo and at < pieces[i].hi:
			var part: Dictionary = pieces[i].part
			var skin: Material = _food.get_meta("skin")
			var flesh: Material = _food.get_meta("flesh")
			var out := []
			_cut = {"i": i, "out": out, "task": WorkerThreadPool.add_task(func(): out.append_array(MeshCut.split(part, at).map(func(h): return _make(h, skin, flesh))), true)}
			return


## The two halves take the place of the one.
func _part_ways() -> void:
	if _cut.is_empty():
		return
	WorkerThreadPool.wait_for_task_completion(_cut.task)
	var p: Dictionary = pieces.pop_at(_cut.i)
	for k in 2:
		var q := _stand(_cut.out[k])
		q.now = {"x": q.mid.x + p.now.x - p.mid.x, "y": q.mid.y, "a": 0.0}
		q.from = q.now
		q.to = q.now
		pieces.insert(_cut.i + k, q)
	p.node.queue_free()
	_cut = {}


## How far what is at `x` pixels has moved along since it was whole, in pixels.
func shift(x: float) -> float:
	for p in pieces:
		if x * px <= p.hi:
			return (p.now.x - p.mid.x) / px
	return 0.0


## How far down the knife gets at `x` pixels when it only taps: on top of what lies there, in metres over the board; 0 beside it.
func top_at(x: float) -> float:
	var best := 0.0
	for p in pieces:
		for d in _posed(p, p.now):
			if absf(d.x - x * px) < 0.005:
				best = maxf(best, d.y)
	return best


func _posed(p: Dictionary, pose: Dictionary) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(pose.x, pose.y)) * Transform2D(-pose.a, Vector2.ZERO) * Transform2D(0.0, -p.mid) * (p.dots as PackedVector2Array)


## The knife is through: what has no more cuts to come, and nothing to its right that has, falls over onto the next slice.
func fall() -> void:
	_part_ways()
	var left := _marks.duplicate()
	var run := pieces.size()
	for c in prep.chop.get("cuts", []):
		if c.done:
			left.erase(_mark_of(c))
	while run > 1 and not Array(left).any(func(m): return m > pieces[run - 1].lo and m < pieces[run - 1].hi):
		run -= 1
	var plan := []
	for lean in [LEAN, 0.8, 0.65, 0.5, 0.35, 0.2, 0.0]:   # as far over as the board has room for
		plan = _lay_out(run, lean)
		if plan[-1].end + _cx <= END:
			break
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var to: Dictionary = plan[i]
		if absf(to.x - p.to.x) + absf(to.a - p.to.a) + absf(to.w - p.to.get("w", 0.0)) > 0.0005:
			p.from = p.now
			p.to = to
			p.t = -0.05 * (pieces.size() - 1 - i) if to.a > 0.0 else 0.0   # the last one first


func _mark_of(c: Dictionary) -> float:
	return _marks[prep.chop.cuts.find(c)]


## Where every piece ends up with the ones from `run` on leaning by `lean`.
func _lay_out(run: int, lean: float, gap := GAP) -> Array:
	var out := []
	var edge := {}   # the right side of the last one: height -> how far it reaches
	var far := 0.0
	var corner := 0.0   # how much farther the last one reaches for a neighbour that is not turned with it
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var over := 0.0
		if i >= run and p.tall > (p.hi - p.lo) * 1.15:
			over = PI / 2.0 if i == pieces.size() - 1 and lean == LEAN else lean
		var turn := lean * 0.85 if i >= run and i > 0 and over == 0.0 else 0.0   # a chunk too long to tip swings its cut face round to you
		var pts := _posed(p, {"x": 0.0, "y": 0.0, "a": over})
		var low := INF
		for d in pts:
			low = minf(low, d.y)
		var near := {}
		var reach := {}
		var west := INF
		var east := -INF
		for d in pts:
			var h := int((d.y - low) * 250.0)
			near[h] = minf(near.get(h, INF), d.x)
			reach[h] = maxf(reach.get(h, -INF), d.x)
			west = minf(west, d.x)
			east = maxf(east, d.x)
		if turn > 0.0:
			var w: float = (p.hi - p.lo) * 0.5
			var d: float = p.mesh.get_aabb().size.z * 0.5
			var half: float = w * cos(turn) + d * sin(turn)
			var beside: float = minf(w / cos(turn), d / sin(turn))   # next to another turned as far
			corner = maxf(half - beside, 0.0) if i < pieces.size() - 1 else 0.0
			west = -half if out[i - 1].w == 0.0 else -beside
			east = half if i == pieces.size() - 1 else beside
			for h in near:
				near[h] = west
				reach[h] = east
		var x: float = p.mid.x
		if i > 0:
			x = -INF
			for h in near:
				if edge.has(h):
					x = maxf(x, edge[h] - near[h])
			if x == -INF:
				x = far - west
			x += 0.001 if over > 0.0 and i > run else gap
			if turn == 0.0:
				x += corner
				corner = 0.0
		edge = {}
		for h in reach:
			edge[h] = reach[h] + x
		far = east + x
		out.append({"x": x, "y": -low, "a": over, "w": turn, "end": far})
	return out


## Puts every piece where it is now.
func _pose() -> void:
	for p in pieces:
		p.node.transform = Transform3D(Basis(Vector3.UP, p.now.get("w", 0.0)) * Basis(Vector3.BACK, -p.now.a), Vector3(p.now.x, p.now.y, 0)) * Transform3D(Basis(), -Vector3(p.mid.x, p.mid.y, 0))


func _step_pieces(dt: float) -> void:
	for p in pieces:
		if p.t > 1.0:
			continue
		p.t += dt
		var far: bool = absf(p.to.a - p.from.a) > 0.01
		var t := clampf(p.t / (0.26 if far else 0.16), 0.0, 1.0)
		var slide := 1.0 - (1.0 - t) * (1.0 - t)
		var k := t * t if far else slide   # a slice gathers speed as it tips over, and hops once where it lands
		var a := lerpf(p.from.a, p.to.a, k)
		if far and t >= 1.0:
			a -= 0.07 * absf(sin((p.t - 0.26) * 24.0)) * exp(-(p.t - 0.26) * 14.0)
		var w: float = (p.hi - p.lo) * 0.5
		var h: float = p.tall * 0.5
		var box := func(v: float) -> float: return h * absf(cos(v)) + w * absf(sin(v))   # its middle's height standing on a corner
		p.now = {"x": lerpf(p.from.x, p.to.x, slide), "y": box.call(a) + lerpf(p.from.y - box.call(p.from.a), p.to.y - box.call(p.to.a), k), "a": a, "w": lerpf(p.from.get("w", 0.0), p.to.get("w", 0.0), slide)}
		if p.t > 0.9:
			p.now = p.to
			p.t = 9.0
	_pose()


# ---------------------------------------------------------------- bits

## Little pieces off the knife, or grain out of the sack.
func chips(x: float) -> void:
	for i in 5:
		_throw(Vector3(_cx + x * px, TOP + _high * randf_range(0.3, 0.9), MID + randf_range(-0.02, 0.03)),
			Vector3(randf_range(-0.25, 0.25), randf_range(0.25, 0.6), randf_range(-0.1, 0.25)), randf_range(0.14, 0.26))


func spill() -> void:
	_pour_t = 0.0


func _throw(at: Vector3, v: Vector3, size: float) -> void:
	var n := prep.cook.pot.loose(_kind)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.layers = LIT
	n.transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * size), at)
	add_child(n)
	_bits.append({"n": n, "v": v, "t": 0.0})


func _step_bits(dt: float) -> void:
	for q in _bits:
		q.t += dt
		var n: Node3D = q.n
		if q.v != Vector3.ZERO:
			q.v.y -= 5.0 * dt
			n.position += q.v * dt
			n.rotate_x(q.v.z * dt * 30.0)
			n.rotate_z(-q.v.x * dt * 30.0)
			var on: bool = absf(n.position.z) < 0.105 and n.position.x < 0.17
			if n.position.y < (TOP if on else 0.0) + 0.002:
				n.position.y = (TOP if on else 0.0) + 0.002
				q.v = Vector3.ZERO
		if q.t > 1.2:   # it shrinks out of the way
			n.scale *= exp(-dt * 7.0)
			if q.t > 1.9:
				n.queue_free()
	_bits = _bits.filter(func(q): return q.t <= 1.9)


# ---------------------------------------------------------------- each frame

func _process(dt: float) -> void:
	if prep.chop.is_empty():   # done, or you left: the hands go, whatever lay there with them
		_off += dt / 0.4
		if _off >= 1.0:
			queue_free()
			return
		step(dt, {})


func _exit_tree() -> void:
	if not _cut.is_empty():
		WorkerThreadPool.wait_for_task_completion(_cut.task)
	var board := get_parent()
	if board:
		board.transform = _home
		for m: MeshInstance3D in _meshes(board):
			if not is_ancestor_of(m):
				m.material_overlay = null
				m.layers = 1
	if is_instance_valid(_knife):
		_knife.transform = _knife_home
		for m: MeshInstance3D in _meshes(_knife):
			m.layers = 1


static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x)


## `C`: PrepGame.chop, {} once it is over.
func step(dt: float, C: Dictionary) -> void:
	var live := not C.is_empty()
	var end: float = C.get("end", 0.0)
	var grain := _sack != null
	_have = move_toward(_have, 1.0 if live and not grain and end == 0.0 else 0.0, dt / 0.75)
	_by = move_toward(_by, 1.0 if live and end == 0.0 else 0.0, dt / 0.35)
	_arms.glow.light_energy = move_toward(_arms.glow.light_energy, GLOW if live else 0.0, dt * GLOW / 0.4)
	_step_pieces(dt)
	_step_bits(dt)
	var slide := _ease(clampf(C.get("slide", 1.0), 0.0, 1.0)) if live else _ease(_off)
	var swept := _ease(clampf(1.0 - C.get("wait", 0.0) / 0.55, 0.0, 1.0)) if live and C.get("wait", 0.0) > 0.0 else 0.0
	var gone: bool = live and C.get("kind", "") == ""
	var aside := swept if live and C.at < C.list.size() - 1 else 0.0   # the last one stays where it was cut
	if aside > 0.0 and _slot == null:
		_tuck(C.list.slice(C.at + 1, -1))
	if _food and not gone:
		_step_food(slide, aside)
	if not live:
		for q in _done:
			q.node.position = q.node.get_meta("at") + AWAY * slide
	if grain:
		_step_sack(dt, slide, swept, C)
	_step_knife(C, live)
	_step_left(dt, slide, aside, C)
	_step_end(end)


func _step_food(slide: float, aside: float) -> void:
	var at := Vector3(-0.02 if _sack else _cx, TOP, MID)
	if aside > 0.0:
		at = at.lerp(_slot, aside)
	if _sack == null or prep.chop.is_empty():
		at += AWAY * slide
	_food.position = at


static func _length(kind: String) -> float:
	return (FOOD[kind][5] - FOOD[kind][4] + (0.014 if kind == "carrot" else 0.0)) if FOOD.has(kind) else 0.1


## Its place at the back, full size: the slices close up, leaning as far as leaves room for `rest`, what has yet to go there.
func _tuck(rest: Array) -> void:
	var left := -0.05
	var wide := 0.1
	var deep := 0.1
	if not pieces.is_empty():
		var to_come := 0.0
		for k in rest:
			to_come += _length(k)
		var room := (ROW.y - _row) * _length(_kind) / (_length(_kind) + to_come)
		var plan := []
		for lean in [0.6, 0.45, 0.3, 0.15, 0.0]:
			plan = _lay_out(1, lean, 0.002)
			left = plan[0].x - pieces[0].mid.x + pieces[0].lo
			wide = plan[-1].end - left
			if wide <= room:
				break
		deep = 0.0
		for i in pieces.size():
			var p: Dictionary = pieces[i]
			deep = maxf(deep, p.deep)
			p.from = p.now
			p.to = plan[i]
			p.t = 0.0
	_slot = Vector3(_row - left, TOP, BACK + deep * 0.5)
	_row += wide + 0.004


## It is done with, and stays where it lies.
func keep() -> void:
	if _food:
		if _slot != null:
			_food.position = _slot
		_food.set_meta("at", _food.position)
		for p in pieces:
			p.node.material_overlay = null
		_done.append({"kind": _kind, "node": _food, "pieces": pieces})
		_food = null
	if _sack:
		_sack.queue_free()
		_sack = null
	pieces = []
	_marks = PackedFloat32Array()


## Everything cut, as it lies on the board, for `PrepGame.bits`: the very slices, and a heap of grain as handfuls.
func slices() -> Array:
	var out := []
	for q in _done:
		var at: Vector3 = q.node.get_meta("at")
		if q.pieces.is_empty():
			var n: int = SoupPot.PIECES[q.kind][0]
			for i in n:
				var far := sqrt(float(i) / n) * 0.036
				var way := Vector2.from_angle(i * 2.4) * far
				out.append({"kind": q.kind, "s": at.x + way.x, "l": at.z + way.y, "h": TOP + (1.0 - far / 0.036) * 0.011, "r": SoupPot.PIECES[q.kind][1], "w": 0.012, "d": 0.024, "yaw": i * 1.7, "node": null, "heap": true})
			continue
		for i in q.pieces.size():
			var p: Dictionary = q.pieces[i]
			var half := Vector3(p.hi - p.lo, p.tall, p.deep) * 0.5
			var mid := Vector3(p.mid.x, p.mid.y, p.z)
			var lies: Vector3 = at + p.node.transform * mid
			out.append({"kind": q.kind, "s": lies.x, "l": lies.z, "h": lies.y, "w": half.x, "d": p.deep, "yaw": 0.0, "node": null,
				"mesh": p.mesh, "mid": mid, "half": half, "turn": p.node.transform.basis, "face": -1.0 if i == q.pieces.size() - 1 else 1.0,
				"r": 0.85 * ((half.y + half.z) if half.x < minf(half.y, half.z) else (half.x + half.z)) * 0.5})
	return out


func _step_sack(dt: float, slide: float, swept: float, C: Dictionary) -> void:
	_pour_t += dt
	var want := 1.0 if _pour_t < 0.42 else 0.0
	_pour = lerpf(_pour, want, 1.0 - exp(-dt * (11.0 if want > 0.0 else 7.0)))
	var tall := (0.20 if _kind == "barley" else 0.25) * SACK
	var turn := lerpf(0.35, 1.95, _pour)
	var b := Basis(Vector3.BACK, turn)
	var mid := Vector3(0.085, 0.150, MID) + AWAY * maxf(slide, swept)
	_sack.transform = Transform3D(b.scaled(Vector3.ONE * SACK), mid - b * Vector3(0, tall * 0.5, 0))
	if _pour > 0.75 and _pour_t < 0.50 and not C.is_empty():
		var mouth := mid + b * Vector3(0.0, tall * 0.5, 0.0)
		for i in ceili(dt * 190.0):
			_throw(mouth + Vector3(randf_range(-0.01, 0.01), randf_range(-0.02, 0.0), randf_range(-0.02, 0.02)), Vector3(randf_range(-0.30, -0.08), -0.3, randf_range(-0.06, 0.06)), randf_range(0.32, 0.5))
	if not C.is_empty():
		_full = lerpf(_full, C.shaken, 1.0 - exp(-dt * (5.0 if _pour_t > 0.18 else 0.0)))
	_heap.visible = _full > 0.02
	_heap.scale = Vector3.ONE * maxf(0.05, pow(_full, 0.4)) * HEAP


## The knife: on the counter, up over the food, and down through it, the tip first.
func _step_knife(C: Dictionary, live: bool) -> void:
	var x: float = C.get("x", 0.0) * px + _cx
	var down: float = C.get("down", 9.0)
	var hover := _high + 0.016
	var stop: float = C.get("stop", 0.0)
	var h := hover
	var tip := -0.16   # rad: hanging, its tip is a little low
	if down < TOUCH:
		h = lerpf(hover, maxf(_high, stop), down / TOUCH)
	elif down < THROUGH:
		var k := (down - TOUCH) / (THROUGH - TOUCH)
		h = lerpf(maxf(_high, stop), stop, k * k)
		tip = lerpf(-0.16, 0.0, k)
	elif down < UP:
		var k := _ease(clampf((down - LIFT) / (UP - LIFT), 0.0, 1.0))
		h = lerpf(stop, hover, k)
		tip = lerpf(0.0, -0.16, k)
	var b := Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0))
	b = Basis(Vector3.RIGHT, tip) * b
	var over := Transform3D(b, Vector3(x, TOP + h, MID) - b * Vector3(0.100, 0.0075, 0.021))
	var k := _ease(clampf((_have - 0.4) / 0.6, 0.0, 1.0))
	var at := _rest.interpolate_with(over, k)
	at.origin.y += sin(k * PI) * 0.06
	_knife.global_transform = _ground * at
	# the guides: where the knife will land, on the food and on the board
	var show := live and _have >= 1.0 and not pieces.is_empty() and float(C.get("wait", 0.0)) <= 0.0
	_guide.set_shader_parameter("knife", x if show and down > LIFT else 9.0)
	var marks := PackedFloat32Array([9.0, 9.0, 9.0, 9.0, 9.0])
	var lit := -1
	for i in _marks.size():
		if live and not C.cuts[i].done:
			marks[i] = _marks[i]
			if show and down > LIFT and absf(C.cuts[i].x + shift(C.cuts[i].x) - C.x) <= PrepGame.NEAR.x:
				lit = i
	for p in pieces:
		var m: ShaderMaterial = p.node.material_overlay
		if m:
			m.set_shader_parameter("marks", marks)
			m.set_shader_parameter("lit", lit)
			m.set_shader_parameter("knife", x - _cx - p.now.x + p.mid.x if show and down > LIFT and p.now.a == 0.0 else 9.0)
	# your right fist goes with it, over the handle
	if _right == null:
		return
	_right.visible = _have > 0.0
	if _have <= 0.0:
		return
	var g := _knife.global_transform.orthonormalized()
	var wait := 1.0 - _ease(clampf(_have / 0.4, 0.0, 1.0))
	var grip := g * Vector3(-0.078, 0.0064, -0.001) + global_basis.orthonormalized() * Vector3(0.05, -0.02, 0.30) * wait
	# the palm faces in, so seen from above hand, wrist and arm are one straight line with the knife and the wrist only bends down to it (Christian, 2027-01-01)
	_fist(grip, -g.basis.x, g.basis.y)


## Your right hand closed round the handle whose butt points along `butt`, the back of the hand toward `back`.
func _fist(at: Vector3, butt: Vector3, back: Vector3) -> void:
	var b := Basis(back, TURN + SLANT) * Basis(butt, back, butt.cross(back)) * Basis.from_scale(Vector3.ONE * ARM)
	_right.global_transform = Transform3D(b, at - b * (_right.get_meta("cup") as Vector3))
	_arms.straight(_right, at + b.z.normalized() * 0.9)   # the sleeve straight on out of the hand: the wrist never bends (Christian, 2027-01-01)


## Your left mitten: it brings the food, holds its end flat under the palm, clear of the knife, and sweeps the slices to the back.
func _step_left(dt: float, slide: float, swept: float, C: Dictionary) -> void:
	if _left == null:
		return
	var w := global_transform
	var b := w.basis.orthonormalized()
	_tip_hand.visible = false
	_left.visible = false
	var out := Vector3(-0.10, -0.02, 0.34) * (1.0 - _ease(_by))
	if _sack:
		var s := _sack.global_transform.orthonormalized()
		var tall := (0.20 if _kind == "barley" else 0.25) * SACK
		_arms.reach(_tip_hand, s * Vector3(0.080 * SACK, tall * 0.42, 0.01), s.basis.y, Vector3.ZERO, s.basis.x)
		_arms.reach(_left, s * Vector3(-0.080 * SACK, tall * 0.34, 0.02), s.basis.y, Vector3.ZERO, -s.basis.x)
		return
	if _food == null or pieces.is_empty() or _by <= 0.0:
		return
	var near := 0.0
	if not C.is_empty() and _have > 0.9:
		near = smoothstep(0.085, 0.045, C.x * px - _west)   # the knife is coming: the fingers draw back along it
	_dodge = lerpf(_dodge, near, 1.0 - exp(-dt * 14.0))
	var hold := Vector3(_west - 0.006 - _dodge * 0.022, _high * 0.92, 0.012)
	var sweep := Vector3(_west + 0.06, _high * 0.7 + 0.012, 0.03)
	var at := _food.position + hold.lerp(sweep, _ease(clampf(swept * 3.0, 0.0, 1.0))) * _food.scale.x + out
	_arms.reach(_left, w * at, b.x, Vector3.ZERO, b.y)


## All cut: the knife goes down, and your left hand lifts the board away to carry it.
func _step_end(end: float) -> void:
	if _lift_hand == null:
		return
	var board := get_parent() as Node3D
	var up := _ease(clampf((end - 0.45) / 0.55, 0.0, 1.0))
	board.transform = _home.translated_local(Vector3(-0.16, 0.10, 0.46) * up)
	_lift_hand.visible = end > 0.12
	if end <= 0.12:
		return
	var g := global_transform.orthonormalized()
	var come := 1.0 - _ease(clampf((end - 0.12) / 0.33, 0.0, 1.0))
	Hands.hold_board(_lift_hand, g * (PrepGame.GRIP + Vector3(-0.05, -0.05, 0.34) * come), -g.basis.x, g.basis.y)
	_arms.straight(_lift_hand)
