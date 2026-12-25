class_name Felling
extends Node3D
## The yard pines and felling them (2.0; docs/superpowers/specs/2026-12-19-tree-felling-design.md). A child of Chopping, in the
## 1.0 cabin coordinates. With the axe in hand hold E (or left click) at a pine to draw the axe back, look where the blade should go
## (a fine mark on the trunk) and let go to swing; every blow carves the trunk where it lands (trunk_cut.gd). Let go at the peak
## (PEAK: the edge glints) a blow does double work, outside the open cut half. Every blow in the cut is a clean fell: a log more.
## The last one breaks it: it creaks, leans and comes down away from the cut, turned aside from anything it
## would hit, and lies in the snow on its boughs. Two chops cut it into three logs to carry to the block.
## A pine is three meshes from Kevin's tree (yard_pines.glb): Foot, the bole the axe carves, and Crown.
## State, one per pine: `n.treeHp` (work left, 0 = felled) and `n.pines` ({w: wounds, lie: chops left to cut it up, dir: [x, z] it
## fell, clean: no blow has missed the cut}); `n.gLogs` the logs lying about, `n.finds` what fell out of the crown ([kind, x, z]),
## `n.fellStreak` clean fells in a row tonight. A new night clears them and the pines stand again (1.0 resetForest).

const SPOTS := [[-6.2, 9.5, 1.1], [6.5, 9.0, 1.3], [-7.5, 5.5, 0.9], [7.6, 4.0, 1.0], [-3.3, 9.9, 0.9], [-0.9, 10.1, 0.85], [6.9, 6.95, 0.95], [-5.6, 7.3, 0.8]]
const KINDS := ["Tree_yard1", "Tree_yard2", "Tree_yard2", "Tree_yard1", "Tree_yard1", "Tree_yard2", "Tree_yard1", "Tree_yard2"]
const BOULDERS := [Vector3(6.0, 0, 10.25), Vector3(-2.1, 0, 10.5)]   ## outside_props.gd's two inside the fence
const MODEL := preload("res://assets/models/yard_pines.glb")
const REACH := Vector2(0.5, 1.0)         ## m up the trunk a cut can start
const THROUGH := 0.8                     ## how much of the trunk is cut when it breaks
const CREAK := 0.6                       ## s it cracks and leans before it goes
const FALL_K := 3.4                      ## how fast the lean feeds itself
const FALL_SOUND := 2.4                  ## s of fell_fall before the landing in it
const LOG := 0.65                        ## m, a yard log (Item_log at 1.4)
const BITE := 0.06                       ## s the axe stops dead in the wood
const STUCK := 0.17                      ## s it stays there before it is pulled free
const PEAK := Vector2(0.42, 0.69)        ## s of drawing back between which the arms are strongest
const TIRED := 3.2                       ## s after which they give out and the axe swings by itself
const FAR := 2.9                         ## m from the pine at which a drawn axe is lowered again
const STREAK := [0, 0, 2, 3, 5]          ## coins for the nth clean fell in a row tonight (the last for every one after)
const FIND_ODDS := 1.0 / 12.0
const FINDS := {"cone": ["Find_cone", "a perfect pinecone", 3], "nest": ["Find_nest", "an old bird's nest", 5]}   ## model, name, coins
const FIND_MODEL := preload("res://assets/models/yard_finds.glb")
## The sideways swing, in view space: the way the handle points (toward the head), the way the edge faces, the hand's shift, and
## how far the shoulders are turned to the right (rad).
## The arms carry the axe (Christian's reference: a two-handed swing across the whole view): the hands go up to the right edge
## ("cock"), sweep across with the head trailing behind them ("pull") and are past the middle when it comes round ("hit").
## "over", "drop" and "down" are the same for a pine on the ground, from above the head.
## Each blow turns in one flat plane (every way the edge faces is that plane's normal x the handle), so the axe never rolls.
const SWING := {
	"cock": [Vector3(0.86, 0.24, 0.45), Vector3(0.432, 0.125, -0.893), Vector3(0.27, 0.19, 0.08), 0.8],
	"pull": [Vector3(0.955, 0.268, 0.10), Vector3(0.095, 0.031, -0.992), Vector3(-0.09, 0.11, 0.01), 0.1],
	"hit": [Vector3(0.93, 0.26, -0.25), Vector3(-0.241, -0.067, -0.966), Vector3(-0.50, 0.04, 0.0), -0.35],   # both arms out straight
	"over": [Vector3(0.0, 0.883, 0.469), Vector3(0.0, 0.469, -0.883), Vector3(-0.19, 0.30, 0.02), 0.0],
	"drop": [Vector3(0.0, 0.996, 0.087), Vector3(0.0, 0.087, -0.996), Vector3(-0.19, 0.22, -0.12), 0.0],
	"down": [Vector3(0.0, 0.719, -0.695), Vector3(0.0, -0.695, -0.719), Vector3(-0.19, -0.15, -0.06), 0.0],
}

var ch: Chopping
var _trees: Array = []
var _glogs: Array[Node3D] = []
var _wind := {}                          ## the axe being drawn back: {t, i, by_key, ticked}
var _swing := {}                         ## {t, i, hit, over, aim, peak, from: the pose it starts in, up: s to get right back}
var _finds: Array[Node3D] = []
var _clean := 0                          ## blows at the peak in a row, for the rising notes
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _chips := WoodChips.new()
var _task := -1                          ## the cut the coming blow will make, worked out off the main thread while the axe swings
var _ready_cut := {}                     ## {i, wounds, arrays, through}: what it worked out
static var _meshes := {}                 ## "Tree_yard1Foot" -> its mesh, on the pine shader


func _init(c: Chopping) -> void:
	ch = c
	name = "Felling"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF   # everything here moves every frame: smoothed between physics steps too, a falling pine stuttered


func _ready() -> void:
	_rng.randomize()
	add_to_group("woods")
	add_child(_chips)
	_build()
	_sync()


func _exit_tree() -> void:
	_drop_task()


## The standing pines' crowns, for a snowball (Snowballs._pines).
func crowns() -> Array:
	return _trees.filter(func(T): return not T.has("skip")).map(func(T): return {"foot": to_global(T.at), "tall": T.tall, "wide": T.tall * 0.27, "up": func(): return T.state == "up"})


func busy() -> bool:
	return not _swing.is_empty() or not _wind.is_empty()


## 1.0 treeHp(): the work in a pine, in plain blows.
static func tree_hp() -> int:
	return 4 if GameState.has_up("axe") else 5


# ---------------------------------------------------------------- the pines

static func _part(part: String) -> Variant:
	if _meshes.is_empty():
		var src := MODEL.instantiate()
		for mi in src.find_children("Tree_*", "MeshInstance3D", true, false):
			var m := (mi.mesh as Mesh).duplicate() as Mesh
			m.surface_set_material(0, Pines.look("Tree_pine1" if String(mi.name).begins_with("Tree_yard1") else "Tree_pine3", null).surface_get_material(0).duplicate())
			_meshes[String(mi.name)] = m
			if "Bough" in mi.name:
				_meshes[String(mi.name) + "At"] = mi.position
		src.free()
		for kind in ["Tree_yard1", "Tree_yard2"]:
			var tall: float = _meshes[kind + "Crown"].get_aabb().end.y
			for q in ["Foot", "Crown"] + range(9).map(func(b): return "Bough%d" % b):
				(_meshes[kind + q].surface_get_material(0) as ShaderMaterial).set_shader_parameter("height", tall)
			var bark := ShaderMaterial.new()
			bark.shader = TrunkCut.SHADER
			bark.set_shader_parameter("height", tall)
			_meshes[kind + "Bark"] = bark
	return _meshes[part]


func _build() -> void:
	var fresh := RandomNumberGenerator.new()
	fresh.seed = 7
	for i in SPOTS.size():
		var at := Vector3(SPOTS[i][0], 0, SPOTS[i][1])
		var s: float = SPOTS[i][2]
		if ch.clear_of.any(func(p: Vector3): return Vector2(p.x - at.x, p.z - at.z).length() < 3.0):
			_trees.append({"skip": true})   # a pine in the wagon's bay: not planted, and never counted standing
			continue
		var kind: String = KINDS[i]
		var g := Node3D.new()
		g.name = "Pine%d" % i
		var top := Node3D.new()   # what falls
		top.name = "Top%d" % i
		var T := {"g": g, "top": top, "kind": kind, "grid": TrunkCut.grid(kind), "at": at, "s": s, "state": "up", "t": 0.0, "shake": 0.0,
			"home": Transform3D(Basis(Vector3.UP, fresh.randf() * TAU).scaled(Vector3.ONE * s), at), "ang": 0.0, "vel": 0.0, "dir": Vector3.RIGHT, "held": []}
		_part(kind + "Foot")
		for q in [["foot", g, kind + "Foot"], ["bole", g, ""], ["crown", top, kind + "Crown"], ["butt", top, ""]]:
			var mi := MeshInstance3D.new()
			mi.name = q[0]
			if q[2] != "":
				mi.mesh = _meshes[q[2]]
			else:
				mi.material_override = _meshes[kind + "Bark"]
			q[1].add_child(mi)
			T[q[0]] = mi
		T["tall"] = float(_meshes[kind + "Crown"].get_aabb().end.y) * s
		add_child(g)
		add_child(top)
		var body := StaticBody3D.new()
		var sh := CollisionShape3D.new()
		sh.shape = CylinderShape3D.new()
		body.add_child(sh)
		add_child(body)
		T["body"] = sh
		var u := ch._usable(at, 2.6, 0.9)
		u.label = _label.bind(i)
		u.used.connect(func(_p): wind_up(i, true))
		T["use"] = u
		_trees.append(T)


func _label(i: int) -> String:
	var T: Dictionary = _trees[i]
	if not ch.holding_axe():
		return ""
	match T.state:
		"up": return "Hold E: fell the pine"
		"lie": return "E: cut it into logs"
	return ""


## A new night finds the pines standing again: `n.treeHp` is missing then. Otherwise the yard is put back as `n` has it.
func _sync() -> void:
	var n: Dictionary = GameState.n
	if not n.has("treeHp"):
		n["treeHp"] = []
		n["gLogs"] = []
		_chips.clear()
		n["finds"] = []
		n["fellStreak"] = 0
		n["pines"] = []
		for T in _trees:
			(n.treeHp as Array).append(0 if T.has("skip") else tree_hp())
	if (n.get("pines", []) as Array).size() != _trees.size():
		n["pines"] = []
		for T in _trees:
			(n.pines as Array).append({"w": [], "lie": 0, "dir": [1.0, 0.0], "clean": true})
	_swing = {}
	_wind = {}
	for i in _trees.size():
		_restore(i)
	_relog()
	_refind()
	set_meta("pines", n.pines)


func _restore(i: int) -> void:
	var T: Dictionary = _trees[i]
	if T.has("skip"):
		return
	var R: Dictionary = GameState.n.pines[i]
	for h in T.held:
		h.queue_free()
	T.held = []
	T.g.transform = T.home
	T.top.transform = T.home
	T.top.visible = true
	T.shake = 0.0
	if float(GameState.n.treeHp[i]) > 0.0:
		T.state = "up"
		T.bole.mesh = TrunkCut.mesh(TrunkCut.bole_arrays(T.grid, R.w))
		T.butt.mesh = null
		_body(T, 2.4)
		T.use.position = T.at
		T.use.pick_height = 0.9
		return
	T.dir = Vector3(R.dir[0], 0, R.dir[1])
	_break(i)
	T.state = "lie" if int(R.lie) > 0 else "gone"
	if T.state == "lie":
		_land(i)
	if int(R.lie) == 1:
		_lay_held(i)
	T.top.visible = int(R.lie) == 2


func _body(T: Dictionary, tall: float) -> void:
	var c := T.body.shape as CylinderShape3D
	c.radius = TrunkCut.radius(T.grid, 0.5) * float(T.s) + 0.12
	c.height = tall
	T.body.get_parent().position = T.at + Vector3(0, tall / 2.0, 0)


## The wound the pine breaks at: the deepest.
func _main_wound(i: int) -> Array:
	return _deepest(GameState.n.pines[i].w)


static func _deepest(wounds: Array) -> Array:
	var best: Array = [0.0, 0.75, 0.05]
	var deep := 0.0
	for w in wounds:
		if w[2] > deep:
			deep = w[2]
			best = w
	return best


# ---------------------------------------------------------------- a blow

## E or the left button at a pine with the axe in hand: a standing one, the axe starts back; a lying one is chopped at once.
func wind_up(i: int, by_key: bool) -> void:
	var T: Dictionary = _trees[i]
	if not ch.holding_axe() or busy() or not ch._swing.is_empty() or not ch._raise.is_empty() or T.has("skip") or not T.state in ["up", "lie"]:
		return
	if T.state == "lie":
		_swing = {"t": 0.0, "i": i, "hit": false, "over": true, "aim": [], "peak": false, "from": _pose("rest"), "up": 0.16}
		return
	_wind = {"t": 0.0, "i": i, "by_key": by_key, "ticked": false}


## Let go: the blow goes where the mark is. Its cut is worked out off the main thread while the axe is on its way.
func let_go() -> void:
	if _wind.is_empty():
		return
	var i: int = _wind.i
	var t: float = _wind.t
	var T: Dictionary = _trees[i]
	var aim := _aim(i, _sway(t))
	var from := _wind_pose(t)
	_wind = {}
	Sfx.play("axe_swing")
	_swing = {"t": 0.0, "i": i, "hit": false, "over": false, "aim": aim, "peak": at_peak(t), "from": from, "up": 0.02 + 0.16 * (1.0 - _drawn(t))}
	var work := blow(i, aim, _swing.peak)
	var wounds: Array = GameState.n.pines[i].w.duplicate(true)
	TrunkCut.strike(wounds, aim[0], aim[1], _bite(T, aim[1]) * work)
	_drop_task()
	var cut := {"i": i, "wounds": wounds, "through": float(GameState.n.treeHp[i]) <= work}
	_ready_cut = cut
	_task = WorkerThreadPool.add_task(func(): cut["arrays"] = _work_out(T.grid, wounds, cut.through))


## A tap: drawn back and let go in one.
func start_swing(i: int) -> void:
	wind_up(i, true)
	let_go()


static func at_peak(t: float) -> bool:
	return t >= PEAK.x and t <= PEAK.y


## How far back the axe is after `t` s, 0..1.
static func _drawn(t: float) -> float:
	var k := clampf(t / PEAK.x, 0.0, 1.0)
	return 1.0 - (1.0 - k) * (1.0 - k)


## Held still it barely moves; past the peak the arms tire and the blade wanders: [m to the side, m up].
func _sway(t: float) -> Vector2:
	var k := 0.006 + maxf(0.0, t - PEAK.y) * 0.030
	return Vector2(sin(_t * 2.3) + 0.5 * sin(_t * 5.1 + 1.0), sin(_t * 1.9 + 2.0) + 0.5 * sin(_t * 4.3)) * k


## The work a blow at `aim` does: double at the peak, half outside the open cut. The first blow on a pine opens the cut.
func blow(i: int, aim: Array, peak: bool) -> float:
	return 0.5 if not in_cut(i, aim) else (2.0 if peak else 1.0)


func in_cut(i: int, aim: Array) -> bool:
	var w: Array = GameState.n.pines[i].w
	return w.is_empty() or TrunkCut.lands_in(w, aim[0], aim[1]) == 0


## How much deeper one plain blow makes a cut at `y`.
func _bite(T: Dictionary, y: float) -> float:
	return TrunkCut.radius(T.grid, y) * 2.0 * THROUGH / tree_hp()


static func _work_out(g: Dictionary, wounds: Array, through: bool) -> Array:
	return TrunkCut.split_arrays(g, wounds, _deepest(wounds)[1]) if through else TrunkCut.bole_arrays(g, wounds)


## The arrays for pine `i` cut like `wounds`: the ones the swing had made ready, if they are these.
func _worked_out(i: int, wounds: Array, through: bool) -> Array:
	var cut := _ready_cut
	_drop_task()
	if cut.get("i") == i and cut.through == through and cut.wounds == wounds:
		return cut.arrays
	return _work_out(_trees[i].grid, wounds, through)


func _drop_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_ready_cut = {}


## Where the blow lands on pine `i`: [the side it comes from, how high], in the tree's own metres, from where the keeper stands and
## looks, `off` by so many m (_sway).
func _aim(i: int, off := Vector2.ZERO) -> Array:
	var T: Dictionary = _trees[i]
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var from: Vector3 = to_local(p.global_position) if p else T.at + Vector3(0, 0, 2)
	var flat := Vector3(from.x - T.at.x, 0, from.z - T.at.z)
	var d: Vector3 = (T.home.basis.inverse() * (flat if flat.length() > 0.01 else Vector3.BACK)).normalized()
	var y := 0.75
	var across := off.x
	var r: float = TrunkCut.radius(T.grid, 0.75) * float(T.s)
	if p and "cam" in p:
		var cam: Camera3D = p.cam
		var eye := to_local(cam.global_position)
		var look := global_basis.inverse() * -cam.global_basis.z
		var level := Vector2(look.x, look.z)
		var to := Vector2(T.at.x - eye.x, T.at.z - eye.z)
		if level.length() > 0.05 and to.dot(level) > 0.0:
			level = level.normalized()
			across += clampf(to.cross(level), -r, r)   # how far to the right of its middle the look passes
			y = eye.y + look.y / Vector2(look.x, look.z).length() * maxf(0.2, to.dot(level) - sqrt(maxf(0.0, r * r - across * across)))
	var side := asin(clampf(across / r, -0.95, 0.95)) * 0.8   # struck a little toward the middle even at the edge
	return [wrapf(atan2(-d.z, d.x) + side, -PI, PI), clampf(y + off.y, REACH.x, REACH.y) / float(T.s)]


## One blow on pine `i`. `aim` as _aim gives it, `peak` if it was let go at the right moment.
func hit_tree(i: int, aim := [], peak := false) -> void:
	var T: Dictionary = _trees[i]
	var hp: Array = GameState.n.treeHp
	if T.has("skip") or T.state != "up" or float(hp[i]) <= 0.0:
		return
	if aim.is_empty():
		aim = _aim(i)
	var R: Dictionary = GameState.n.pines[i]
	var good := in_cut(i, aim)
	var work := blow(i, aim, peak)
	var k := TrunkCut.strike(R.w, aim[0], aim[1], _bite(T, aim[1]) * work)
	hp[i] = maxf(0.0, float(hp[i]) - work)
	if not good:
		R["clean"] = false
	_clean = _clean + 1 if good and peak else 0
	if _clean > 0:
		Sfx.combo(_clean, true)
	var done := 1.0 - float(hp[i]) / tree_hp()
	if float(hp[i]) > 0.0:
		T.bole.mesh = TrunkCut.mesh(_worked_out(i, R.w, false))
	var side: Vector3 = (T.home.basis * TrunkCut.dir_of(R.w[k][0])).normalized()
	var cut: Vector3 = T.at + Vector3.UP * float(R.w[k][1]) * float(T.s) + side * TrunkCut.radius(T.grid, R.w[k][1]) * float(T.s)
	T.shake = 1.0 if good else 0.45
	T["push"] = Vector3(-side.z, 0, side.x)
	_kick((1.6 + done * 1.2) * (1.6 if work > 1.0 else (1.0 if good else 0.5)))
	_chips_from(cut, side, done, good, peak)
	var at := to_global(cut)
	# the blade on top, the hollow of the notch coming up under it as it deepens
	Sfx.play("fell_hit", at, 1.0 - done * 0.35, 1.0, "SFX", 8.0)
	if done > 0.3:
		Sfx.play("fell_deep", at, 0.35 + done * 0.65, 1.0, "SFX", 8.0)
	Sfx.later(0.25, "fell_needles", 0.4 + done * 0.6)
	if float(hp[i]) > 0.0:
		if not good:
			ch._note("Only bark. Aim for the open cut")
		elif peak:
			ch._note("DEEP CUT!" + (" x%d" % _clean if _clean > 1 else ""))
		if done > 0.55:
			Sfx.play("fell_creak", at, 0.4 + done * 0.6, 1.0, "SFX", 9.0)
		return
	var away := Vector3.ZERO
	for w in R.w:
		away -= T.home.basis * TrunkCut.dir_of(w[0]) * float(w[2])
	T.dir = fall_dir(i, away.normalized() if away.length() > 0.02 else -side)
	R["dir"] = [T.dir.x, T.dir.z]
	R["lie"] = 2
	_break(i)
	T.state = "creak"
	T.t = 0.0
	T.ang = 0.0
	_reward(i)
	Sfx.play("fell_crack", at, 1.0, 1.0, "SFX", 14.0)
	_chips.fling(cut - side * 0.1, 12, WoodChips.SPLINTERS, Vector3(0.08, 0.03, 0.08),
		func(): return Vector3(_rng.randf_range(-1.4, 1.4), _rng.randf_range(0.8, 2.4), _rng.randf_range(-1.4, 1.4)))
	get_tree().create_timer(maxf(0.0, CREAK + fall_time() - FALL_SOUND)).timeout.connect(func():   # a real pine coming down, up to its landing
		if T.state in ["creak", "falling"]:
			Sfx.play("fell_fall", at, 1.0, 1.0, "SFX", 14.0))


## The chips a blow knocks out of its cut at `at`: bark first, then pale wood, more the better it was struck. They leave toward both
## sides of the keeper, who stands at `side`, never at their eyes.
func _chips_from(at: Vector3, side: Vector3, done: float, good: bool, peak: bool) -> void:
	var out := func():
		var turn := _rng.randf_range(0.55, 1.35) * (1.0 if _rng.randf() < 0.5 else -1.0)
		return side.rotated(Vector3.UP, turn) * _rng.randf_range(0.8, 2.6) * (1.25 if peak else 1.0) + Vector3.UP * _rng.randf_range(0.5, 2.4)
	var near := Vector3(0.03, 0.025, 0.03)
	if not good:
		_chips.fling(at, 4, WoodChips.BARKED, near, out)
		return
	_chips.fling(at, 5 if done < 0.5 else 2, WoodChips.BARKED, near, out)
	_chips.fling(at, 14 if peak else 8, WoodChips.WOOD, near, out)


## What a fell earns the moment it goes: a clean one a log more (_logs) and, in a row, coins.
func _reward(i: int) -> void:
	var n: Dictionary = GameState.n
	if not GameState.n.pines[i].get("clean", true):
		n["fellStreak"] = 0
		ch._note("TIMBER!")
		return
	n["fellStreak"] = int(n.get("fellStreak", 0)) + 1
	var st: int = n.fellStreak
	var coins: int = STREAK[mini(st, STREAK.size() - 1)]
	if coins > 0:
		ch._coins(coins)
		Sfx.jackpot()
		ch._note("TIMBER! %d clean fells in a row. +%d coins" % [st, coins])
	else:
		ch._note("TIMBER! A clean fell: one extra log")


func _logs(i: int) -> int:
	return 4 if GameState.n.pines[i].get("clean", true) else 3


## The trunk parts at its deepest cut: the stump stays, the rest is free.
func _break(i: int) -> void:
	var T: Dictionary = _trees[i]
	var w := _main_wound(i)
	var ends := _worked_out(i, GameState.n.pines[i].w, true)
	T.bole.mesh = TrunkCut.mesh(ends[0])
	T.butt.mesh = TrunkCut.mesh(ends[1])
	T["cut_y"] = float(w[1])
	_body(T, float(w[1]) * float(T.s))


# ---------------------------------------------------------------- the fall

## Seconds from the first lean to the ground.
static func fall_time() -> float:
	var ang := 0.05
	var vel := 0.12
	var t := 0.0
	while ang < PI / 2.0:
		vel += FALL_K * sin(ang) / 120.0
		ang += vel / 120.0
		t += 1.0 / 120.0
	return t


## The way pine `i` falls: `want`, or the nearest way that is clear of the cabin, the wagon, people, the block and the fence.
func fall_dir(i: int, want: Vector3) -> Vector3:
	var best := want
	var least := INF
	for k in 25:
		var d := want.rotated(Vector3.UP, (k + 1) / 2 * (1 if k % 2 else -1) * PI / 12.0)
		var c := fall_cost(i, d) + float((k + 1) / 2) / 12.0 * 3.0
		if c < least - 0.001:
			least = c
			best = d
	return best


## What lies in the way of pine `i` falling toward `d`: 0 is clear, 100 a wall, 50 somebody.
func fall_cost(i: int, d: Vector3) -> float:
	var T: Dictionary = _trees[i]
	var people: Array[Vector3] = []
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	var me: Vector3 = to_local(keeper.global_position) if keeper else Vector3(0, 0, -99)
	for grp in ["guests", "walkers", "cat"]:
		for p in get_tree().get_nodes_in_group(grp):
			if p is Node3D and p.is_inside_tree():
				people.append(to_local(p.global_position))
	var cost := 0.0
	var hit := {}
	var steps := 12
	for q in range(1, steps + 1):
		var far: float = T.tall * q / steps
		var wide := lerpf(1.2 * float(T.s), 0.2, float(q) / steps)   # the crown narrows to its tip
		var at: Vector3 = T.at + d * far
		if absf(at.x) < 4.7 + wide and at.z < 5.3 + wide and at.z > -4.5:
			hit["cabin"] = 100.0
		for c in ch.clear_of:
			if Vector2(at.x - c.x, at.z - c.z).length() < 2.6 + wide:
				hit["wagon"] = 100.0
		for p in people:
			if Vector2(at.x - p.x, at.z - p.z).length() < 0.6 + wide:
				hit["people"] = 50.0
		if Vector2(at.x - me.x, at.z - me.z).length() < 0.35 + wide * 0.75:   # it may come down close beside the keeper, never on them
			hit["people"] = 50.0
		for c in [Chopping.BLOCK, Scope.AT if GameState.has_up("telescope") else Chopping.BLOCK]:
			if Vector2(at.x - c.x, at.z - c.z).length() < 0.4 + wide * 0.8:
				hit["block"] = 20.0
		if absf(at.x) > YardFence.FX - wide * 0.5 or at.z > YardFence.FZ1 - wide * 0.5:
			hit["fence"] = maxf(hit.get("fence", 0.0), 6.0 + 6.0 * (1.0 - float(q) / steps))
		for b in BOULDERS:   # its logs would lie in it
			if far < 3.2 and Vector2(at.x - b.x, at.z - b.z).length() < 0.6:
				hit["boulder"] = 4.0
		for j in _trees.size():
			if j != i and not _trees[j].has("skip") and _trees[j].state == "up" and (_trees[j].at - at).length() < 0.5 + wide * 0.85:
				hit["pine%d" % j] = 12.0
	for k in hit:
		cost += hit[k]
	return cost


## The fallen part at `ang` from upright: it turns on the far edge of its cut, then slides off the stump onto its boughs.
func _tilt(i: int, ang: float) -> void:
	var T: Dictionary = _trees[i]
	var s: float = T.s
	var y: float = T.cut_y * s
	var r: float = TrunkCut.radius(T.grid, T.cut_y) * s
	var hinge: Vector3 = T.at + Vector3.UP * y + T.dir * r * 0.8
	var turn := Transform3D(Basis(Vector3.UP.cross(T.dir).normalized(), ang), Vector3.ZERO)
	var off := smoothstep(0.72, 1.0, ang / (PI / 2.0))
	var rest := 0.42 * s   # the boughs hold the butt this far off the snow
	var slide: Vector3 = T.dir * 0.3 * off + Vector3.DOWN * (y + r * 0.8 - rest) * off
	T.top.transform = Transform3D(Basis.IDENTITY, hinge + slide) * turn * Transform3D(Basis.IDENTITY, -hinge) * (T.home as Transform3D)


## Where it ends: past level, the tip down in the snow.
func _lie_angle(T: Dictionary) -> float:
	return PI / 2.0 + atan(0.30 * float(T.s) / float(T.tall))


func _land(i: int) -> void:
	var T: Dictionary = _trees[i]
	_tilt(i, _lie_angle(T))
	T.use.position = T.at + T.dir * 1.5
	T.use.pick_height = 0.4


func _process(dt: float) -> void:
	_t += dt
	var n: Dictionary = GameState.n
	if not n.has("treeHp") or not is_same(n.get("pines"), get_meta("pines")):
		_sync()   # a new night, or another save
	elif _glogs.size() != (n.gLogs as Array).size():
		_relog()
	for i in _trees.size():
		if not _trees[i].has("skip"):
			_move(i, dt)
	_tick_wind(dt)
	_tick_swing(dt)
	_mark()


func _move(i: int, dt: float) -> void:
	var T: Dictionary = _trees[i]
	T.t += dt
	match T.state:
		"up":
			if T.shake > 0.0:
				T.shake = maxf(0.0, T.shake - dt * 1.6)
				var k: float = sin((1.0 - T.shake) * 34.0) * T.shake * T.shake * 0.016
				T.g.transform = Transform3D(Basis(T.push, k), Vector3.ZERO) * (T.home as Transform3D)
				T.g.position = T.at
				T.top.transform = T.g.transform
		"creak":   # the last fibres go one by one: two short lurches, then it keeps going
			var k: float = T.t / CREAK
			T.ang = 0.05 * (0.30 * smoothstep(0.0, 0.18, k) + 0.35 * smoothstep(0.32, 0.50, k) + 0.35 * pow(maxf(0.0, (k - 0.6) / 0.4), 2.0))
			_tilt(i, T.ang)
			if k >= 1.0:
				T.state = "falling"
				T.ang = 0.05
				T.vel = 0.12
		"falling":
			T.vel += FALL_K * sin(T.ang) * dt
			T.ang += T.vel * dt
			if T.ang >= PI / 2.0:
				T.state = "down"
				T.t = 0.0
				_crash(i)
			_tilt(i, minf(T.ang, PI / 2.0))
		"down":
			var rest := _lie_angle(T)
			_tilt(i, lerpf(PI / 2.0, rest, smoothstep(0.0, 0.5, T.t)) - absf(sin(T.t * 9.0)) * exp(-T.t * 5.0) * 0.07)
			if T.t > 0.9:
				T.state = "lie"
				_land(i)
				if _rng.randf() < FIND_ODDS:
					_shake_loose(i, "nest" if _rng.randf() < 0.35 else "cone")
				else:
					ch._note("Cut it into logs where it lies")


func _crash(i: int) -> void:
	var T: Dictionary = _trees[i]
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var off := to_local(p.global_position).distance_to(T.at + T.dir * T.tall * 0.4) if p else 4.0
	Sfx.play("fell_crash", to_global(T.at + T.dir * T.tall * 0.4), 1.0, 1.0, "SFX", 16.0)
	_kick(9.0 * clampf(1.4 - off / 9.0, 0.2, 1.0))
	var across: Vector3 = T.dir.cross(Vector3.UP)
	for q in 9:   # the boughs it lands on snap, and throw their ends out to both sides
		var out := across * (1.0 if q % 2 else -1.0)
		_chips.fling(T.at + T.dir * T.tall * (0.28 + 0.075 * q) + Vector3.UP * 0.35 + out * 0.3, 4, WoodChips.TWIGS, Vector3(0.25, 0.15, 0.25),
			func(): return out * _rng.randf_range(0.6, 2.0) + T.dir * _rng.randf_range(-0.3, 0.9) + Vector3.UP * _rng.randf_range(1.0, 2.6))
	_chips.fling(T.at + T.dir * 0.9 + Vector3.UP * 0.3, 8, WoodChips.BARKED, Vector3(0.4, 0.1, 0.2),
		func(): return across * _rng.randf_range(-1.5, 1.5) + Vector3.UP * _rng.randf_range(0.8, 1.8))


# ---------------------------------------------------------------- cutting it up

## A chop on a lying pine: the first strips its boughs and frees one log, the second frees the rest.
func cut_up(i: int) -> void:
	var T: Dictionary = _trees[i]
	var R: Dictionary = GameState.n.pines[i]
	if T.has("skip") or T.state != "lie" or int(R.lie) <= 0:
		return
	R["lie"] = int(R.lie) - 1
	var at: Vector3 = T.at + T.dir * 1.3 + Vector3.UP * 0.3
	Sfx.play("fell_limbs" if int(R.lie) == 1 else "fell_deep", to_global(at), 1.0, 1.0, "SFX", 8.0)
	_chips.fling(at, 10, WoodChips.WOOD + WoodChips.BARKED, Vector3(0.08, 0.04, 0.08),
		func(): return Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(1.2, 2.6), _rng.randf_range(-1.6, 1.6)))
	_kick(2.2)
	var spots := _log_spots(T, _logs(i))
	if int(R.lie) == 1:
		_shed(T)
		_lay_held(i)
		_free_log(spots[0], T, -1.0)
	else:
		for h in T.held:
			h.queue_free()
		T.held = []
		T.state = "gone"
		for k in range(1, spots.size()):
			_free_log(spots[k], T, 1.0 if k % 2 else -1.0)
		ch._note("+%d LOGS. Carry them to the chopping block" % spots.size())


## Something of the pine's falls out beside its crown, on the side with room for it.
func _shake_loose(i: int, kind: String) -> void:
	var T: Dictionary = _trees[i]
	var side: Vector3 = T.dir.cross(Vector3.UP)
	if T.at.dot(side) > 0.0:   # toward the middle of the yard
		side = -side
	var at: Vector3 = T.at + T.dir * float(T.tall) * 0.5 + side * 1.35 * float(T.s)
	for b in BOULDERS:
		if Vector2(at.x - b.x, at.z - b.z).length() < 0.8:
			at -= T.dir * 1.0
	at = Vector3(clampf(at.x, -7.5, 7.5), 0.0, clampf(at.z, 5.6, 10.6))
	(GameState.n.finds as Array).append([kind, at.x, at.z])
	_spawn_find(GameState.n.finds.back())
	var h: Node3D = _finds.back()
	var from := at - side * 0.7 + Vector3.UP * 0.9
	create_tween().tween_method(func(k: float):
		if is_instance_valid(h):
			h.position = from.lerp(at, k) + Vector3.UP * (1.0 - k) * k * 1.2
			h.rotation.x = (1.0 - k) * 5.0, 0.0, 1.0, 0.5)
	ch._note("Something fell out of the branches!")


func _refind() -> void:
	for h in _finds:
		h.queue_free()
	_finds.clear()
	for rec in GameState.n.get("finds", []):
		_spawn_find(rec)


func _spawn_find(rec: Array) -> void:
	var what: Array = FINDS[rec[0]]
	var src := FIND_MODEL.instantiate()
	var h := Node3D.new()
	var mi := src.find_child(what[0], true, false).duplicate() as Node3D
	mi.transform = Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.012)   # settled a little into the snow
	src.free()
	h.add_child(mi)
	h.position = Vector3(rec[1], 0.0, rec[2])
	h.rotation.y = float(rec[1]) * 7.0
	add_child(h)
	_finds.append(h)
	var u := Usable.new()
	u.radius = 1.9
	u.pick_radius = 0.6
	u.priority = 1
	u.label = func(): return "E: pick up %s" % what[1]
	u.used.connect(func(_p):
		(GameState.n.finds as Array).erase(rec)
		_finds.erase(h)
		h.queue_free()
		ch._coins(what[2])
		Sfx.play("coins")
		ch._note("%s! +%d coins" % [(what[1] as String).substr(0, 1).to_upper() + (what[1] as String).substr(1), what[2]]))
	h.add_child(u)


## The boughs come off: the crown in pieces, each dropping away from the trunk to its own side, settling and sinking into the snow.
func _shed(T: Dictionary) -> void:
	T.top.visible = false
	for b in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes["%sBough%d" % [T.kind, b]]
		add_child(mi)
		var from: Transform3D = T.top.transform * Transform3D(Basis.IDENTITY, _meshes["%sBough%dAt" % [T.kind, b]])
		mi.transform = from
		var axis: Vector3 = T.at + T.dir * (from.origin - T.at).dot(T.dir)
		var side: Vector3 = T.dir.cross(Vector3.UP) * (1.0 if (from.origin - axis).dot(T.dir.cross(Vector3.UP)) >= 0.0 else -1.0)
		var roll := Vector3.UP.cross(side).normalized()
		var wait := 0.03 * b
		_chips.fling(from.origin, 3, WoodChips.TWIGS, Vector3(0.3, 0.1, 0.3), func(): return side * _rng.randf_range(0.2, 1.2) + Vector3.UP * _rng.randf_range(0.5, 1.6))
		var go := func(k: float):
			var down := k * k
			var at: Vector3 = from.origin + side * 0.55 * sin(k * PI / 2.0)
			at.y = lerpf(from.origin.y, 0.12, down) + sin(k * PI) * 0.12
			mi.transform = Transform3D(Basis(roll, 0.9 * k) * from.basis, at)
		var sink := func(k: float): mi.position.y = 0.12 - k * 1.5
		var tw := mi.create_tween()
		tw.tween_interval(wait)
		tw.tween_method(go, 0.0, 1.0, 0.55)
		tw.tween_interval(1.6)
		tw.tween_method(sink, 0.0, 1.0, 2.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(mi.queue_free)


## The logs end to end where the trunk lies, drawn back inside the fence.
func _log_spots(T: Dictionary, count: int) -> Array:
	var out := []
	for k in count:
		var at: Vector3 = T.at + T.dir * (0.95 + k * (LOG + 0.02))
		for b in BOULDERS:
			var off := Vector3(at.x - b.x, 0, at.z - b.z)
			if off.length() < 0.75:   # beside a boulder, not in it
				at = b + (off.normalized() if off.length() > 0.05 else Vector3.FORWARD) * 0.75
		out.append(Vector3(clampf(at.x, -7.5, 7.5), 0.15, clampf(at.z, 3.8, 10.6)))
	return out


func _lay_held(i: int) -> void:
	var T: Dictionary = _trees[i]
	for at in _log_spots(T, _logs(i)).slice(1):
		var l := _log_node(at, atan2(-T.dir.z, T.dir.x))
		T.held.append(l)


func _free_log(at: Vector3, T: Dictionary, side: float) -> void:
	var roll: Vector3 = T.dir.cross(Vector3.UP) * side * 0.22
	(GameState.n.gLogs as Array).append([at.x + roll.x, at.z + roll.z, atan2(-T.dir.z, T.dir.x) + side * _rng.randf_range(0.1, 0.3)])
	_spawn_log(GameState.n.gLogs.back())
	var l: Node3D = _glogs.back()
	var to := l.position
	l.position = at
	create_tween().tween_property(l, "position", to, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _log_node(at: Vector3, turn: float) -> Node3D:
	var h := Node3D.new()
	h.position = at
	h.rotation.y = turn
	var m := Hands.clone_item("Item_log")
	if m:
		m.scale = Vector3.ONE * 1.4
		h.add_child(m)
	add_child(h)
	return h


func _relog() -> void:
	for l in _glogs:
		l.queue_free()
	_glogs.clear()
	for rec in GameState.n.gLogs:
		_spawn_log(rec)


func _spawn_log(rec: Array) -> void:
	var h := _log_node(Vector3(rec[0], 0.13, rec[1]), rec[2])
	_glogs.append(h)
	var u := Usable.new()
	u.radius = 1.7
	u.pick_radius = 0.7
	u.label = func(): return "E: pick up the log" if not GameState.n.get("log", false) else ""
	u.used.connect(func(_p):
		if GameState.n.get("log", false):
			return
		GameState.n["log"] = true
		(GameState.n.gLogs as Array).erase(rec)
		_glogs.erase(h)
		h.queue_free())
	h.add_child(u)


func _kick(k: float) -> void:
	ch._kick = maxf(ch._kick, k * float(GameState.settings.get("bob", 1.0)))


# ---------------------------------------------------------------- the swing

static func _turn(p: Array) -> Quaternion:
	var y := (p[0] as Vector3).normalized()
	var z := -((p[1] as Vector3) - y * y.dot(p[1])).normalized()
	return Quaternion(Basis(y.cross(z), y, z))


static func _blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"q": (a.q as Quaternion).slerp(b.q, k), "at": (a.at as Vector3).lerp(b.at, k), "left": lerpf(a.left, b.left, k), "turn": lerpf(a.turn, b.turn, k)}


static func _pose(name_: String) -> Dictionary:
	if name_ == "rest":
		return {"q": Quaternion(Vector3.RIGHT, 0.35), "at": Vector3.ZERO, "left": 0.0, "turn": 0.0}
	return {"q": _turn(SWING[name_]), "at": SWING[name_][2], "left": 1.0, "turn": SWING[name_][3]}


## The blow, `k` 0..1 of the way from `a` to `b`: the hands on a curve out past `mid`, the head lagging, then whipping round.
static func _arc(a: Dictionary, mid: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var h := k * (2.0 - k) * 0.6 + k * 0.4   # the hands go first
	var ctrl: Vector3 = (mid.at as Vector3) * 2.0 - ((a.at as Vector3) + (b.at as Vector3)) * 0.5
	var at := (a.at as Vector3).lerp(ctrl, h).lerp(ctrl.lerp(b.at, h), h)
	var q: Quaternion = (a.q as Quaternion).slerp(mid.q, k / 0.55) if k < 0.55 else (mid.q as Quaternion).slerp(b.q, pow((k - 0.55) / 0.45, 1.3))
	return {"q": q, "at": at, "left": 1.0, "turn": lerpf(a.turn, b.turn, k * (2.0 - k))}   # the shoulders lead


## The axe drawn back for `t` s: up and round to the side, a breath of stillness at the peak, then a tremble that grows.
func _wind_pose(t: float) -> Dictionary:
	var P := _blend(_pose("rest"), _pose("cock"), _drawn(t))
	var shake := clampf((t - PEAK.y) * 0.6, 0.0, 1.0)
	P.q = Quaternion(Vector3.UP, sin(_t * 31.0) * 0.012 * shake) * Quaternion(Vector3.RIGHT, sin(_t * 23.0) * 0.010 * shake + 0.10 * shake) * (P.q as Quaternion)
	return P


func _tick_wind(dt: float) -> void:
	if _wind.is_empty():
		return
	var hands := ch._hands()
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var T: Dictionary = _trees[_wind.i]
	if not ch.holding_axe() or GameState.ui_open or T.state != "up" or p == null or ((to_local(p.global_position) - T.at) * Vector3(1, 0, 1)).length() > FAR:
		_wind = {}   # put away, walked off or a menu opened: the axe comes down again
		if hands:
			hands.axe_pose = {}
		return
	_wind.t += dt
	var t: float = _wind.t
	if t >= PEAK.x and not _wind.ticked:
		_wind.ticked = true
		Sfx.play("tick", null, 0.7, 1.25)
	if hands:
		_show(hands, _wind_pose(t), sin(clampf((t - PEAK.x) / (PEAK.y - PEAK.x), 0.0, 1.0) * PI))
	if (_wind.by_key and not Input.is_physical_key_pressed(KEY_E)) or t > TIRED:
		let_go()


func _show(hands: Hands, P: Dictionary, glint := 0.0) -> void:
	hands.axe_pose = {"x": P.at.x, "y": P.at.y, "z": P.at.z, "rx": 0.35, "rz": 0.0, "w": 0.5, "q": P.q, "left": P.left, "turn": P.turn, "over": not _swing.is_empty() and _swing.over, "glint": glint}


## The left button works like E held: its press draws the axe back, its release swings (the player itself only uses things on release).
func _input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if not e.pressed:
		if not _wind.is_empty() and not _wind.by_key:
			let_go()
		return
	if GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or busy() or not ch.holding_axe():
		return
	var i := _looked_at()
	if i >= 0:
		wind_up(i, false)
		if busy():
			GameState.n["clickUsed"] = true


## The pine whose prompt is up, -1 for none.
func _looked_at() -> int:
	var p := get_tree().get_first_node_in_group("player")
	var on = p._target if p and "_target" in p else null
	if on == null:
		return -1
	return _trees.find_custom(func(T): return T.get("use") == on)


## The mark on the trunk where the blade will land: faint while you only look, clear while the axe is back, gold at the peak, and
## dim where it would miss the open cut.
func _mark() -> void:
	var on: int = _wind.get("i", -1)
	if on < 0 and _swing.is_empty() and ch.holding_axe():
		on = _looked_at()
	for i in _trees.size():
		var T: Dictionary = _trees[i]
		if T.has("skip"):
			continue
		var want := Vector4.ZERO
		if i == on and T.state == "up":
			var t: float = _wind.get("t", 0.0)
			var aim := _aim(i, _sway(t))
			want = Vector4(aim[0], aim[1], (0.45 if _wind.is_empty() else 1.0) * (1.0 if in_cut(i, aim) else 0.4), 1.0 if at_peak(t) else 0.0)
		if T.get("mark", Vector4.ZERO) != want:
			T["mark"] = want
			T.bole.set_instance_shader_parameter("aim", want)


## Back, round into the wood gathering speed, dead still in it, a tremble, wrenched free, and back to rest.
func _tick_swing(dt: float) -> void:
	if _swing.is_empty():
		return
	var hands := ch._hands()
	if not ch.holding_axe():   # put away in mid-swing
		_swing = {}
		if hands:
			hands.axe_pose = {}
		return
	_swing.t += dt
	var t: float = _swing.t
	var cock := _pose("over" if _swing.over else "cock")
	var hit := _pose("down" if _swing.over else "hit")
	var up: float = _swing.up
	var quick := 0.55 if _swing.over else 0.6   # quick (Christian), still long enough to see the arms go round
	var land := up + (0.24 if _swing.peak else 0.27) * quick
	var stuck := maxf(BITE + 0.04, STUCK * quick)
	var pull := 0.12 * quick
	var back := 0.3 * quick
	var P: Dictionary
	if t < up:
		P = _blend(_swing.from, cock, Chopping._smooth(t / up))
	elif t < land:
		var k := (t - up) / (land - up)
		P = _arc(cock, _pose("drop" if _swing.over else "pull"), hit, k * k * 0.65 + k * 0.35)
	elif t < land + BITE:
		P = hit
	elif t < land + stuck:
		P = hit
		var k := (t - land - BITE) / (stuck - BITE)
		P.q = Quaternion(Vector3.UP, sin(k * 22.0) * 0.02 * (1.0 - k)) * (P.q as Quaternion)
	elif t < land + stuck + pull:
		# wrenched free, back along the way it came
		P = _blend(hit, cock, 0.22 * Chopping._smooth((t - land - stuck) / pull))
	else:
		P = _blend(_blend(hit, cock, 0.22), _pose("rest"), Chopping._smooth(minf(1.0, (t - land - stuck - pull) / back)))
	if hands:
		_show(hands, P)
	if not _swing.hit and t >= land:
		_swing.hit = true
		if _swing.over:
			cut_up(_swing.i)
		else:
			hit_tree(_swing.i, _swing.aim, _swing.peak)
	if t > land + stuck + pull + back:
		_swing = {}
