class_name Chopping
extends Node3D
## Wood: the woodpile, the chopping block with its axe pad, and the pines in the yard (port PR 5; 1.0 `case 'woodpile'`,
## `case 'block'`, `axeRaise`/`axeChop`/`doChop`, `CHOP_SPOTS`, `hitTree`, `updateForest`, `dropLogs`). A child of the inn,
## so every position is in the 1.0 cabin coordinates.
## Flow: take a log from the pile (E) -> set it on the block (E) -> hold E over the block and move the mouse to put the blade
## over the sweet spot on the log's end -> let go of E to swing. A perfect or good hit splits it in one blow; otherwise it
## takes `chops_needed()` blows. Splitting gives firewood (`n.wood`, capped by `wood_cap()`), which the hearth burns (fire.gd).
## The yard pines are felling.gd (`Felling`), a child of this; only one of the two swings the axe at a time.
## State: `n.pile`, `n.log` (carried), `n.blockLog`, `n.logKind` (null, "knot", "birch"), `n.chops`, `n.axeStreak`, `n.wood`
## and `n.birchWood`.

const BLOCK := Vector3(0.9, 0.0, 6.6)
const LOG_Y := 0.78                      ## the log on the block: centre height, .45 long, on the stump's top at .555 (_settle)
const PILE_AT := Vector3(-3.1, 0.0, 4.55)
const AXE_GRAIN := [-0.26, -0.13, 0.0]
const AXE_SPOT := [-10.0, -5.0, 5.0, 10.0]
const AXE_START := Vector2(56, 40)       ## the raised blade always starts over the middle of the log (pad units)
const AXE_POSE := {                      ## 1.0 AXE_POSE; hands.gd turns these into the pivot and the hand offset
	"rest": {"x": 0.0, "y": 0.0, "z": 0.0, "rx": 0.35, "rz": 0.0, "w": 0.0},
	"up": {"x": -0.03, "y": 0.09, "z": 0.03, "rx": 0.75, "rz": 0.08, "w": 0.05},
	"cock": {"x": -0.02, "y": 0.14, "z": 0.06, "rx": 1.15, "rz": 0.12, "w": 0.1},
	"hit": {"x": -0.08, "y": -0.09, "z": -0.1, "rx": -0.85, "rz": 0.1, "w": 0.55},
}
const REACH := 2.8                       ## the raised axe drops when you walk this far from the block

var clear_of: Array[Vector3] = []        ## inn-space points to keep pines off (the mountain inn gives its wagon bay)
var yard := true                         ## the yard pines (the mountain inn; the town spike has its street there)
var _pile_use: Usable
var _block_use: Usable
var _log: Node3D                         ## the log on the block
var _log_mats: Array[MeshInstance3D] = []
var felling: Felling                     ## the yard pines (null without a yard)
var _raise := {}                         ## {t, x, y, by_key} while the axe is raised over the log
var _tumbled := false                    ## the split pieces have been heard landing
var _swing := {}                         ## {t, hit, target, from, up, hit_at}
var _lift := 0.0
var _axe_now: Dictionary = AXE_POSE.rest.duplicate()
var _target := {}                        ## the sweet spot on this log's end: {a, x, y, knot}
var _seed := randf() * 6.0
var _t := 0.0
var _pad: AxePad
var _rng := RandomNumberGenerator.new()
var _log_r := 0.06                       ## the block log's radius, from its model
var _pieces: Array = []                  ## the split log's three wedges in flight (1.0 MG.split.pcs)
var _piece_root: Node3D
var _stump: StaticBody3D                 ## what they land on
const SPLIT_LAYER := 1 << 10             ## theirs alone
var _crack: MeshInstance3D               ## the crack that opens in the log's top with each blow that does not split it (1.0 logCrack)
var _kick := 0.0                         ## (felling.gd's blows and falls add to it too) camera shake left from the last blow (1.0 player.shake)


func _ready() -> void:
	_rng.randomize()
	_pile_use = _usable(PILE_AT + Vector3(0, 0, 0.9), 1.9, 0.55)
	_pile_use.pick_height = 0.6
	_pile_use.pick_radius = 0.9
	_pile_use.label = _pile_label
	_pile_use.used.connect(func(_p): pile_use())
	_block_use = _usable(BLOCK, 2.2, 0.6)
	_block_use.pick_height = 0.8
	_block_use.pick_radius = 0.7
	_block_use.label = _block_label
	_block_use.used.connect(func(_p): block_use())
	_build_block_log()
	if yard:
		felling = Felling.new(self)
		add_child(felling)
		Boot.pump()   # behind the splash (boot.gd)
	_pad = AxePad.new(self)
	add_child(_pad)
	_pad.gpu = PadSplitGpu.new()
	_pad.add_child(_pad.gpu)
	_pad.art.gpu = _pad.gpu


func _usable(at: Vector3, radius: float, pick_radius: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_radius
	add_child(u)
	return u


# ---------------------------------------------------------------- 1.0 numbers

## 1.0 woodCap(): the most firewood the keeper can hold.
static func wood_cap() -> int:
	return 12 if GameState.has_up("shed") else 9


## 1.0 chopsNeeded(): blows to split a log that is not cleanly hit.
static func chops_needed() -> int:
	var n: Dictionary = GameState.n
	return maxi(1, (2 if GameState.g.get("gifts", {}).get("mittens") else 3) - (1 if GameState.has_up("axe") else 0)) + (1 if n.get("logKind") == "knot" else 0)


## 1.0 axeRadii(): the perfect and the good radius around the sweet spot (pad units), tighter with a streak.
static func axe_radii() -> Array:
	var n: Dictionary = GameState.n
	var st: float = float(n.get("axeStreak", 0))
	var b := 1.6 if n.get("logKind") == "birch" else 1.0
	return [maxf(3.2, 5.0 - st * 0.1) * b, maxf(7.5, 11.0 - st * 0.25) * b]


static func holding_axe() -> bool:
	var n: Dictionary = GameState.n
	return n.get("sel") == "axe" and not n.get("handsFree", false) and GameState.g.get("hasAxe", false)


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _refresh_dress() -> void:
	var inn := get_parent()
	if inn and "dress" in inn and inn.dress:
		inn.dress.refresh()


# ---------------------------------------------------------------- the woodpile

func _pile_label() -> String:
	var n: Dictionary = GameState.n
	if n.get("log", false):
		return "E: stack the log"
	return "E: take a log" if int(n.pile) > 0 else "The woodpile is empty"


func pile_use() -> void:
	var n: Dictionary = GameState.n
	if n.get("log", false):
		n["log"] = false
		n["pile"] = int(n.pile) + 1
	elif int(n.pile) > 0:
		n["pile"] = int(n.pile) - 1
		n["log"] = true
	else:
		return
	Sfx.play("wood")
	_refresh_dress()


# ---------------------------------------------------------------- the block

func _block_label() -> String:
	var n: Dictionary = GameState.n
	if n.get("blockLog", false):
		return "Hold E: chop" if holding_axe() else ""
	if n.get("log", false):
		return "E: set the log on the block"
	return ""   # the axe going back into the block is tool_spots.gd's prompt


## E at the block: set down the carried log (its kind is rolled now), or raise the axe over the one that is there.
func block_use() -> void:
	var n: Dictionary = GameState.n
	if not n.get("blockLog", false):
		if not n.get("log", false):
			return
		_target = {}
		n["log"] = false
		n["blockLog"] = true
		_log.rotation.y = _rng.randf() * 6.0
		if GameState.g.get("hasAxe", false):   # the log is on the block: the axe comes to hand
			n["sel"] = "axe"
			n["handsFree"] = false
		var cold: bool = n.get("event", "") in ["coldsnap", "clear"]
		n["logKind"] = "birch" if _rng.randf() < 0.07 else ("knot" if _rng.randf() < (0.3 if cold else 0.18) else null)
		_tint_log(n.logKind)
		Sfx.play("log_set")
		if n.logKind == "knot":
			_note("A knotty one. The swing will buck: one more good hit, but it splits into extra firewood.")
		elif n.logKind == "birch":
			_note("A birch log! Easy to split, and it burns hot and long.")
		_refresh_dress()
		return
	if holding_axe():
		raise_axe(Input.is_physical_key_pressed(KEY_E))


## 1.0 axeRaise: lift the axe over the log; the blade starts mid-log and drifts as your arms tire.
func raise_axe(by_key: bool) -> void:
	if not _swing.is_empty() or not _raise.is_empty() or (felling and felling.busy()):
		return
	if _target.is_empty():
		_log_setup()
	_raise = {"t": 0.0, "x": AXE_START.x, "y": AXE_START.y, "by_key": by_key}
	_pad.S.split = null
	_pad.S.sw = null


## 1.0 axeLogSetup: where the sweet spot is on this log's end. The next log never repeats the last layout.
func _log_setup() -> void:
	var n: Dictionary = GameState.n
	var gi := 0
	var si := 0
	for tries in 8:
		gi = _rng.randi() % AXE_GRAIN.size()
		si = _rng.randi() % AXE_SPOT.size()
		if int(n.get("axeLayout", -1)) != gi * 10 + si:
			break
	n["axeLayout"] = gi * 10 + si
	var a: float = AXE_GRAIN[gi]
	var off: float = AXE_SPOT[si]
	var ca := cos(a)
	var sa := sin(a)
	var side := -1.0 if off > 0.0 else 1.0
	_target = {"a": a, "x": 56.0 + ca * off, "y": 40.0 + sa * off * 0.85, "knot": null}
	if n.get("logKind") == "knot":
		_target["knot"] = Vector2(56.0 + ca * 11.0 * side - sa * 6.0, 40.0 + (sa * 11.0 * side + ca * 6.0) * 0.85)


## 1.0 axeSway: the blade never sits still, more as the arms tire, a lot more on a knot.
func axe_sway(t: float) -> Vector2:
	var k := (1.9 if GameState.n.get("logKind") == "knot" else 1.0) * (1.2 + t * 1.7)
	var s := _seed
	return Vector2(k * (sin(t * 2.1 + s) + 0.5 * sin(t * 4.7 + s * 2.0)), k * 0.8 * (sin(t * 1.6 + s * 3.0) + 0.5 * sin(t * 5.3 + s)))


## 1.0 axeChop: let go. `force` is the grade for the checks ("perfect", "good", "miss").
func chop_now(force := "") -> void:
	if _raise.is_empty():
		return
	var sw := axe_sway(float(_raise.t))
	var bx: float = _raise.x + sw.x
	var by: float = _raise.y + sw.y
	var d := Vector2(bx - float(_target.x), by - float(_target.y)).length()
	var rr := axe_radii()
	var grade := "perfect" if d <= rr[0] else ("good" if d <= rr[1] else "miss")
	if force != "":
		grade = force
	_raise = {}
	Sfx.play("axe_swing")
	_swing = {"t": 0.0, "hit": false, "target": "block", "grade": grade, "blade": Vector2(bx, by)}
	_pad.S.hold = 0.55   # the pad plays the swing down; the burst comes when the blade lands
	_pad.S.sw = {"t": 0.0, "hitT": null, "x": bx, "y": by, "grade": grade, "T": _target}


## 1.0 doChop: the blow lands.
func do_chop(grade: String) -> void:
	var n: Dictionary = GameState.n
	if not n.get("blockLog", false):
		return
	n["chops"] = int(n.get("chops", 0)) + 1
	var clean := grade == "perfect" or grade == "good"
	Sfx.play("axe_" + (grade if clean else "miss"))   # the split comes when the log gives way (1.0 doChop)
	_kick = maxf(_kick, 2.6 if grade == "perfect" else (1.5 if grade == "good" else 1.3))
	if clean:
		n["chops"] = chops_needed()
		n["cleanSplits"] = int(n.get("cleanSplits", 0)) + 1
		n["axeStreak"] = int(n.get("axeStreak", 0)) + (1 if grade == "perfect" else 0)
		var st: int = n.axeStreak
		Sfx.combo(st, grade == "perfect")
		if grade == "perfect":
			var milestone: int = {3: 2, 5: 3, 8: 5, 12: 8}.get(st, 0)
			if _rng.randf() < 0.1:
				_coins(4)
				Sfx.jackpot()
				_note("HEARTWOOD! A perfect golden grain. +4 coins")
			elif milestone > 0:
				_coins(milestone)
				Sfx.jackpot()
				_note("%s %d perfect splits in a row. +%d coins" % ["LUMBERJACK!" if st >= 8 else ("ON FIRE!" if st >= 5 else "HOT STREAK!"), st, milestone])
			else:
				_note("PERFECT!" + (" x%d" % st if st > 1 else ""))
		else:
			_note("GOOD SPLIT" + (" (streak x%d)" % int(n.axeStreak) if int(n.axeStreak) > 0 else ""))
	elif _swing.get("target", "") == "block" or _swing.is_empty():
		if int(n.get("axeStreak", 0)) > 0:
			_note("MISSED. Streak lost at x%d" % int(n.axeStreak))
		n["axeStreak"] = 0
	var last_t := _target
	_target = {}
	_log.rotation.y += (_rng.randf() - 0.5) * 0.25
	if int(n.chops) < chops_needed():
		var f := float(n.chops) / chops_needed()
		if _rng.randf() < 0.5:   # it holds: the log cracks, or keeps the blade a moment
			Sfx.later(0.1, "log_crack")
		else:
			Sfx.later(0.06, "axe_stuck")
			Sfx.later(0.34, "axe_free")
		_crack.visible = true
		_crack.scale = Vector3(0.5 + 0.5 * f, 0.4 + 0.8 * f, 1.0)
		return
	_crack.visible = false
	n["chops"] = 0
	n["blockLog"] = false
	n["chopped"] = true
	n["splits"] = int(n.get("splits", 0)) + 1
	Quests.event("chop")
	var kind = n.get("logKind")
	n["logKind"] = null
	var add := mini((5 if GameState.has_up("sled") else 3) + (1 if clean else 0) + (2 if kind == "knot" else 0), wood_cap() - int(n.wood))
	add = maxi(add, 0)
	n["wood"] = int(n.wood) + add
	if kind == "knot" and add > 0:
		Sfx.jackpot()
	if kind == "birch":
		n["birchWood"] = mini(int(n.wood), int(n.get("birchWood", 0)) + add)
	Sfx.play("split_" + ("pine" if kind == null else String(kind)))
	Sfx.later(0.2, "chips_snow")
	_start_split()
	_tumbled = false
	if not last_t.is_empty():
		_pad.S.split = {"t": 0.0, "T": last_t, "kind": kind, "fall": null}
		_pad.S.hold = 1.15
		_pad.art.kind = "axe"
	if add > 0:
		_note(("Clean split! %d pieces of firewood in one swing." if clean else "Split into %d pieces of firewood.") % add)
	else:
		_note("Your arms are full. Feed the fire first.")
	_refresh_dress()


# ---------------------------------------------------------------- the log splits (1.0 startSplit / updateSplit)

## One third of the log, cut along two radii: bark round the outside, the log's own end grain on the caps and the fresh
## split faces, centred on its centroid so it tumbles about its middle. Local +X points out of the log.
func _wedge(bark: Material, wood: Material) -> ArrayMesh:
	var r := _log_r
	var h := 0.45
	var cx := 0.551 * r   # the centroid of a 120 degree sector
	var am := ArrayMesh.new()
	var seg := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:   # bark
		var a0 := -PI / 3.0 + i * (TAU / 3.0) / seg
		var a1 := a0 + (TAU / 3.0) / seg
		var p0 := Vector3(r * cos(a0) - cx, 0, r * sin(a0))
		var p1 := Vector3(r * cos(a1) - cx, 0, r * sin(a1))
		var n0 := Vector3(cos(a0), 0, sin(a0))
		var n1 := Vector3(cos(a1), 0, sin(a1))
		for v in [[p0, n0, -1], [p1, n1, -1], [p1, n1, 1], [p0, n0, -1], [p1, n1, 1], [p0, n0, 1]]:
			st.set_normal(v[1])
			st.set_uv(Vector2(float(i) / seg, 0.5 + v[2] * 0.5))
			st.add_vertex(v[0] + Vector3(0, v[2] * h * 0.5, 0))
	st.set_material(bark)
	st.commit(am)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(-cx, 0, 0)
	for side in [-1.0, 1.0]:   # end grain caps
		for i in seg:
			var a0 := -PI / 3.0 + i * (TAU / 3.0) / seg
			var a1 := a0 + (TAU / 3.0) / seg
			for v in [c, Vector3(r * cos(a0) - cx, 0, r * sin(a0)), Vector3(r * cos(a1) - cx, 0, r * sin(a1))]:
				st.set_normal(Vector3(0, side, 0))
				st.set_uv(Vector2(0.5 + (v.x + cx) / (2 * r), 0.5 + v.z / (2 * r)))
				st.add_vertex(v + Vector3(0, side * h * 0.5, 0))
	for a in [-PI / 3.0, PI / 3.0]:   # the two fresh split faces
		var rim := Vector3(r * cos(a) - cx, 0, r * sin(a))
		var nn := Vector3(-sin(a), 0, cos(a)) * signf(a)
		for v in [[c, -1], [rim, -1], [rim, 1], [c, -1], [rim, 1], [c, 1]]:
			st.set_normal(nn)
			st.set_uv(Vector2((v[0] - c).length() / r, 0.5 + v[1] * 0.5))
			st.add_vertex(v[0] + Vector3(0, v[1] * h * 0.5, 0))
	st.set_material(wood)
	st.commit(am)
	return am


func _log_materials() -> Array:
	var bark: Material
	var wood: Material
	for mi in _log_mats:
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			if m == null:
				m = mi.mesh.surface_get_material(i)
			if m == null:
				continue
			if String(mi.mesh.surface_get_material(i).resource_name) == "Bark":
				bark = m
			elif wood == null:
				wood = m
	var out := []
	for m in [bark if bark else wood, wood if wood else bark]:
		var d: BaseMaterial3D = m.duplicate() if m is BaseMaterial3D else StandardMaterial3D.new()
		d.cull_mode = BaseMaterial3D.CULL_DISABLED
		out.append(d)
	return out


func _start_split() -> void:
	for P in _pieces:
		P.body.queue_free()
	_pieces.clear()
	if _stump == null:
		_ground()
	var mats := _log_materials()
	var mesh := _wedge(mats[0], mats[1])
	var hull := ConvexPolygonShape3D.new()
	hull.points = mesh.get_faces()
	var base := _log.rotation.y
	for i in 3:
		var a := base + i / 3.0 * TAU + (_rng.randf() - 0.5) * 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var b := RigidBody3D.new()
		b.mass = 1.6
		b.collision_layer = SPLIT_LAYER
		b.collision_mask = SPLIT_LAYER
		b.angular_damp = 0.7
		b.contact_monitor = true
		b.max_contacts_reported = 2
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.bounce = 0.24
		b.physics_material_override.friction = 0.55
		var cs := CollisionShape3D.new()
		cs.shape = hull
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		b.add_child(mi)
		b.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(0, LOG_Y + 0.004, 0) + out * 0.046)
		_piece_root.add_child(b)
		b.reset_physics_interpolation()
		b.linear_velocity = global_basis * (out * _rng.randf_range(0.8, 1.5) + Vector3.UP * _rng.randf_range(0.9, 1.7))
		b.angular_velocity = global_basis * (Vector3(sin(a), 0, -cos(a)) * -_rng.randf_range(3.0, 6.0) + Vector3.UP * _rng.randf_range(-3.0, 3.0))   # its top goes over outward
		b.body_entered.connect(func(o: Node):
			if o is StaticBody3D and not _tumbled:   # one recording holds all three pieces coming down
				_tumbled = true
				Sfx.play("halves_tumble"))
		_pieces.append({"body": b, "node": mi, "t": 0.0, "rest": 0.0, "fly": -1.0, "from": Vector3.ZERO, "done": false})
	_kick = maxf(_kick, 2.0)


## What the split pieces land on and roll over: the stump and the packed snow round it, theirs alone.
func _ground() -> void:
	_stump = StaticBody3D.new()
	_stump.collision_layer = SPLIT_LAYER
	_stump.collision_mask = 0
	for k in [[BoxShape3D.new(), Vector3(0, -0.47, 0)], [CylinderShape3D.new(), Vector3(0, (LOG_Y - 0.225) * 0.5, 0)]]:
		var cs := CollisionShape3D.new()
		cs.shape = k[0]
		cs.position = k[1]
		_stump.add_child(cs)
		if k[0] is BoxShape3D:
			k[0].size = Vector3(12, 1, 12)
		else:
			k[0].radius = 0.3
			k[0].height = LOG_Y - 0.225
	_piece_root.add_child(_stump)


## They tumble off the block and roll until they lie still (or 3.5 s), then are gathered one after the other.
func _update_split(dt: float) -> void:
	if _pieces.is_empty():
		return
	var all_done := true
	for i in _pieces.size():
		var P: Dictionary = _pieces[i]
		var b: RigidBody3D = P.body
		if P.done:
			continue
		all_done = false
		if P.fly >= 0.0:   # a little hop and a pop: collected
			P.fly += dt / 0.3
			var k: float = minf(1.0, P.fly)
			b.position = P.from + Vector3(0, sin(k * PI) * 0.18, 0)
			P.node.scale = Vector3.ONE * (1.0 + k * 0.6 if k < 0.35 else maxf(0.0, 1.21 * (1.0 - (k - 0.35) / 0.65)))
			P.node.rotation.y += dt * 10.0
			if k >= 1.0:
				P.done = true
				b.visible = false
				Sfx.play("tick")
			continue
		P.t += dt
		if b.linear_velocity.length() + b.angular_velocity.length() * 0.05 < 0.12:
			P.rest += dt
		if P.rest > 0.6 + i * 0.14 or P.t > 3.5 + i * 0.14:
			P.fly = 0.0
			P.from = b.position
			b.freeze = true
	if all_done:
		for P in _pieces:
			P.body.queue_free()
		_pieces.clear()


## The camera judders on a blow (1.0 player.shake), through the camera's own offsets so the view itself never turns.
func _shake(dt: float) -> void:
	if _kick <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	_kick *= exp(-dt * 10.0)
	if _kick < 0.03:
		_kick = 0.0
	if cam:
		cam.h_offset = _rng.randf_range(-1.0, 1.0) * _kick * 0.004
		cam.v_offset = _rng.randf_range(-1.0, 1.0) * _kick * 0.004


func _coins(k: int) -> void:
	GameState.g["coins"] = int(GameState.g.coins) + k
	GameState.g["earned"] = int(GameState.g.get("earned", 0)) + k


# ---------------------------------------------------------------- the log on the block

func _build_block_log() -> void:
	var holder := Node3D.new()
	holder.name = "BlockLog"
	holder.position = BLOCK + Vector3(0, LOG_Y, 0)
	holder.visible = false
	add_child(holder)
	var m := Hands.clone_item("Item_log")
	if m:
		var box := _aabb(m)
		var ax := 0 if box.size.x >= box.size.y and box.size.x >= box.size.z else (1 if box.size.y >= box.size.z else 2)
		var longest: float = [box.size.x, box.size.y, box.size.z][ax]
		var s := 0.45 / maxf(longest, 0.001)
		var up := Basis.IDENTITY   # stand the long axis on end
		if ax == 0:
			up = Basis(Vector3.BACK, PI / 2.0)
		elif ax == 2:
			up = Basis(Vector3.RIGHT, PI / 2.0)
		m.basis = up * Basis.from_scale(Vector3.ONE * s)
		var dims := [box.size.x, box.size.y, box.size.z]
		dims.remove_at(ax)
		_log_r = minf(dims[0], dims[1]) * s * 0.5
		m.position = -(up * box.get_center()) * s
		holder.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			_log_mats.append(mi)
	_log = holder
	_crack = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(_log_r * 1.7, 0.1, 0.014)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("2e1c12")
	cmat.roughness = 1.0
	cm.material = cmat
	_crack.mesh = cm
	_crack.position.y = 0.2
	_crack.visible = false
	_log.add_child(_crack)
	_piece_root = Node3D.new()
	_piece_root.position = BLOCK
	add_child(_piece_root)


## The stump sinks with the snow under it on the mountain: the log and its split pieces go down with it.
func _settle() -> void:
	var top := get_parent().find_child("StumpTop", true, false) as MeshInstance3D
	var dy := to_local((top.global_transform * top.get_aabb()).end).y - (LOG_Y - 0.225) if top else 0.0
	_log.position.y = LOG_Y + dy
	_piece_root.position.y = dy


func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		var b := inst.mesh.get_aabb()
		b = (inst.transform if inst != n else Transform3D.IDENTITY) * b
		out = b if first else out.merge(b)
		first = false
	return out


## 1.0 tintLog: from each surface's own colour, darker and gnarled for a knot, pale for birch (bark paler than the wood).
func _tint_log(kind) -> void:
	for mi in _log_mats:
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			if not base is BaseMaterial3D:
				continue
			var c := base.duplicate() as BaseMaterial3D
			var col: Color = base.albedo_color   # the log's real colour, kept from the model: never reset to white
			if kind == "knot":
				col = (col * 0.72).lerp(Color("4a3020"), 0.25)
			elif kind == "birch":
				var bark: bool = String(base.resource_name) == "Bark"
				col = col.lerp(Color("e8e2d6") if bark else Color("f0ddb8"), 0.85 if bark else 0.4)
			c.albedo_color = col
			mi.set_surface_override_material(i, c)


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	var n: Dictionary = GameState.n
	var hands := _hands()
	if n.get("blockLog", false) and not _log.visible:
		_settle()
	_log.visible = n.get("blockLog", false)
	_update_split(dt)
	_shake(dt)
	if not n.get("blockLog", false):
		_crack.visible = false
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if not _raise.is_empty():
		_raise.t += dt
		var far := p == null or Vector2(to_local(p.global_position).x - BLOCK.x, to_local(p.global_position).z - BLOCK.z).length() > REACH
		if not n.get("blockLog", false) or far or not holding_axe():
			_raise = {}
		elif (_raise.by_key and not Input.is_physical_key_pressed(KEY_E)) or _raise.t > 4.5:   # hold it too long and your arms give out
			chop_now()
	var up := not _raise.is_empty()
	_lift = lerpf(_lift, 1.0 if up else 0.0, 1.0 - exp(-dt * (7.0 if up else 5.0)))
	if not _swing.is_empty():
		_swing.t += dt
		var P := _swing_pose()
		_axe_now = P
		if hands:
			hands.axe_pose = P
		if not _swing.hit and _swing.t >= _swing.hit_at:
			_swing.hit = true
			do_chop(_swing.grade)
		if _swing.t > _swing.hit_at + 0.36:
			_swing = {}
	elif hands and not (felling and felling.busy()):
		if _lift > 0.01:
			var P := _mix(AXE_POSE.rest, AXE_POSE.up, _smooth(_lift))
			if up:
				var sw := axe_sway(float(_raise.t))
				P.x += sw.x * 0.0012
				P.y -= sw.y * 0.0009
				P.rz += sw.x * 0.004
			_axe_now = P
			hands.axe_pose = P
		else:
			hands.axe_pose = {}
	_pad.tick(dt)


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


## 1.0's swing: up and back (cock), gathering speed into the log (hit), a judder on the bite, an unhurried return.
func _swing_pose() -> Dictionary:
	if not _swing.has("from"):
		_swing["from"] = _axe_now.duplicate()
		_swing["up"] = 0.06 + 0.06 * (1.0 - clampf(_lift, 0.0, 1.0))
		_swing["hit_at"] = _swing.up + 0.08
		_lift = 0.0
	var s: float = _swing.t
	var u: float = _swing.up
	var h: float = _swing.hit_at
	var P: Dictionary
	if s < u:
		P = _mix(_swing.from, AXE_POSE.cock, _smooth(s / u))
	elif s < h:
		var k := (s - u) / (h - u)
		P = _mix(AXE_POSE.cock, AXE_POSE.hit, k * k)
	elif s < h + 0.08:
		var f := 1.0 - (s - h) / 0.08
		P = AXE_POSE.hit.duplicate()
		P.rx += sin((s - h) * 95.0) * 0.035 * f
		P.y += 0.01 * f
	else:
		P = _mix(AXE_POSE.hit, AXE_POSE.rest, _smooth(minf(1.0, (s - h - 0.08) / 0.28)))
	return P


static func _smooth(x: float) -> float:
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var o := {}
	for key in a:
		o[key] = lerpf(float(a[key]), float(b[key]), k)
	return o


## While the axe is raised the mouse moves the blade, not your view (1.0 MG.grab).
func _input(e: InputEvent) -> void:
	if _raise.is_empty():
		var n: Dictionary = GameState.n
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not GameState.ui_open \
				and n.get("blockLog", false) and holding_axe() and _swing.is_empty() and _near_block():
			raise_axe(false)
			n["clickUsed"] = true   # 1.0 chopPress: the press raised the axe, so letting go chops instead of using something
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.07 * float(GameState.settings.get("sens", 1.0)) * 2.0
		var nx: float = _raise.x + e.relative.x * k
		var ny: float = _raise.y + e.relative.y * k
		var ex := (nx - 56.0) / 25.0
		var ey := (ny - 40.0) / 22.0
		var d := Vector2(ex, ey).length()
		if d > 1.0:   # the blade stays over the log's end
			nx = 56.0 + (nx - 56.0) / d
			ny = 40.0 + (ny - 40.0) / d
		_raise.x = nx
		_raise.y = ny
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not _raise.by_key:
		chop_now()


func _near_block() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var q := to_local(p.global_position)
	return Vector2(q.x - BLOCK.x, q.z - BLOCK.z).length() <= REACH


# ---------------------------------------------------------------- the pad

## 1.0's axe pad (drawAxePad): the log standing on the block, the sweet spot on its end grain, the axe hovering (faint while you
## only look at the block), swaying while raised, the swing down, a glance on a miss, and the split into two half-logs.
class AxePad extends CanvasLayer:
	var ch: Chopping
	var art := PadArt.new()      ## runs the pad (swing, grades, bursts, the GPU split)
	var cozy := CozyAxe.new()    ## and this paints it (art revamp)
	var gpu: PadSplitGpu
	var S := {"split": null, "hold": 0.0, "sw": null, "draw": null}   ## MG.padSplit, MG.padHold, MG.axeSw, MG.axeDraw
	var _c: Control
	var _lh := 19.0   ## the label under the pad, as last drawn
	var _dt := 0.0

	func _init(c: Chopping) -> void:
		ch = c
		layer = 3
		cozy.warm()   # the split's paintings, done now so the split never hitches
		_c = Control.new()
		_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.theme = load("res://ui/theme.tres")
		_c.draw.connect(_draw_pad)
		add_child(_c)

	func tick(dt: float) -> void:
		_dt = dt
		S.hold = maxf(0.0, S.hold - dt)
		_c.queue_redraw()

	func _wanted() -> bool:
		if GameState.ui_open:
			return false
		if not ch._raise.is_empty() or (S.hold > 0.0 and art.kind == "axe"):
			return true
		var p := ch.get_tree().get_first_node_in_group("player")
		return p != null and p._target != null and p._target == ch._block_use and GameState.n.get("blockLog", false) and ch.holding_axe() and ch._swing.is_empty()

	func _draw_pad() -> void:
		if not _wanted():
			art.hide()
			cozy.hide()
			return
		var n: Dictionary = GameState.n
		var A: Dictionary = ch._raise
		if ch._target.is_empty():
			ch._log_setup()
		var sway := ch.axe_sway(float(A.t)) if not A.is_empty() else Vector2.ZERO
		art.draw_axe(_dt, S, A, ch._target, sway, ch._swing, n.get("logKind"), int(n.get("axeStreak", 0)), Chopping.axe_radii(), float(n.get("time", 0.0)))
		var lk = n.get("logKind")
		var text := "Split!" if S.split != null else ("Steady the blade on the gold · %s to swing down" % ("let go of E" if A.by_key else "let go of the mouse") if not A.is_empty()
			else ("A knotty log: the blade will buck · " if lk == "knot" else ("Birch: a big sweet spot · " if lk == "birch" else "")) + "Hold E to raise the axe over the log")
		if S.split != null:
			_lh = cozy.present_split(_c, _dt, art, S.split, int(n.get("axeStreak", 0)), float(n.get("time", 0.0)), text, _lh)
		else:
			cozy.paint(_dt, art, S, A, ch._target, lk, Chopping.axe_radii(), int(n.get("axeStreak", 0)), float(n.get("time", 0.0)))
			_lh = cozy.present(_c, _dt, text, _lh)
