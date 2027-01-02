class_name Chopping
extends Node3D
## Wood: the woodpile, the chopping block and splitting a log on it, and the pines in the yard (port PR 5; 1.0 `case 'woodpile'`,
## `case 'block'`, `axeChop`/`doChop`, `hitTree`, `dropLogs`). A child of the inn, so every position is in the 1.0 cabin coordinates.
## Flow: take a log from the pile -> set it on the block -> hold the button over it: the axe goes up over your head and the view glides down
## to the log (split_view.gd). The mouse moves the blade's line over its end; let go and the axe comes down there. On the gold spot or inside
## the ring it splits in one blow; otherwise it cracks, and takes `chops_needed()` blows. Splitting gives firewood (`n.wood`, at most
## `wood_cap()`), which the hearth burns (fire.gd) and the holder beside it keeps (log_rack.gd).
## The yard pines are felling.gd (`Felling`), a child of this; only one of the two swings the axe at a time.
## State: `n.pile`, `n.log` (carried), `n.blockLog`, `n.logKind` (null, "knot", "birch"), `n.chops`, `n.axeStreak`, `n.wood`
## and `n.birchWood`. The logs and the firewood stay from night to night (GameState.keep_logs).

const BLOCK := Vector3(0.9, 0.0, 6.6)
const LOG_Y := 0.78                      ## the log on the block: centre height, .45 long, on the stump's top at .555 (_settle)
const PILE_AT := InnDress.WOODPILE_AT
const AXE_GRAIN := [1.37, PI / 2.0, 1.77]   ## the way the blade's edge lies on the log's end, radians: from you, about straight ahead
const AXE_SPOT := [-0.4, -0.2, 0.2, 0.4]    ## how far along it the sweet spot lies, in the log's radius (all on its end are: split_guide.gdshader)
const STEP_OFF := 0.45                   ## m: walk this far with the axe up and it comes down again
const TIRED := 4.5                       ## s after which your arms give out
const LIFT := 0.30                       ## s for it to go up
const DROP := 0.17                       ## s from over your head into the log
const RISE := Vector3(0, 0.90, -0.40)    ## m the arm and the axe go up and out of the picture: nothing hides the log while you aim
const EDGE := Vector3(0.19, -0.061, -0.84)  ## the middle of the blade's edge in view space in Felling's "down" pose, the hands not shifted (chop_shots.gd prints it)
const EDGE_Z := -0.50                    ## how far before you it lands
const STAY := [0.45, 0.95]               ## s the view stays after a blow: one that only cracks it, one that splits it

var clear_of: Array[Vector3] = []        ## inn-space points to keep pines off (the mountain inn gives its wagon bay)
var yard := true                         ## the yard pines (the mountain inn; the town spike has its street there)
var _pile_use: Usable
var _block_use: Usable
var _log: Node3D                         ## the log on the block
var _log_mats: Array[MeshInstance3D] = []
var felling: Felling                     ## the yard pines (null without a yard)
var _raise := {}                         ## {t, x, y: where the blade is, by_key, let_go, at: where you stood} while the axe is up
var _tumbled := false                    ## the split pieces have been heard landing
var _swing := {}                         ## {t, hit, grade, blade, from, up, hit_at}
var _lift := 0.0
var _axe_now := {}                       ## the axe's pose as last shown (Felling._pose)
var _rise := Vector3.ZERO                         ## m it is up, as last shown (RISE)
var _target := {}                        ## the sweet spot on this log's end: {a, x, y}
var _stay := 0.0                         ## s the view is still over the log
var _give := false                       ## the firewood comes to hand once you have seen the log split
var _teach := false                      ## this go shows its instruction (HowTo)
var _perfects := 0                       ## perfect blows in a row, a good one ends it too
var _seed := randf() * 6.0
var _t := 0.0
var _view: SplitView
var _rng := RandomNumberGenerator.new()
var _kind := ""                          ## the block log's, as last dressed (_tint_log)
var _log_r := 0.06                       ## the block log's radius, from its model
var _pieces: Array = []                  ## the split log's three wedges in flight (1.0 MG.split.pcs)
var _piece_root: Node3D
var _kick := 0.0                         ## (felling.gd's blows and falls add to it too) camera shake left from the last blow (1.0 player.shake)


func _ready() -> void:
	_rng.randomize()
	_pile_use = _usable(PILE_AT + Vector3(0.7, 0, 0), 1.9, 0.55)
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
	_view = SplitView.new(_log_r)
	_view.position = BLOCK + Vector3.UP * (LOG_Y + 0.225)
	add_child(_view)


func _usable(at: Vector3, radius: float, pick_radius: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_radius
	add_child(u)
	return u


# ---------------------------------------------------------------- 1.0 numbers

## The most logs in the pile, and the most firewood in your arms (Christian, 2027-01-01: a stack is 20 at most).
static func wood_cap() -> int:
	return InnDress.WOODPILE_LOGS


## One piece of firewood less in your arms, a birch one first. Was it a birch?
static func use_one() -> bool:
	var n: Dictionary = GameState.n
	n["wood"] = int(n.wood) - 1
	if int(n.get("birchWood", 0)) <= 0:
		return false
	n["birchWood"] = int(n.birchWood) - 1
	return true


## The firewood the log on the block gives.
static func yields(clean: bool) -> int:
	return (5 if GameState.has_up("sled") else 3) + (1 if clean else 0) + (2 if GameState.n.get("logKind") == "knot" else 0)


## 1.0 chopsNeeded(): blows to split a log that is not cleanly hit.
static func chops_needed() -> int:
	var n: Dictionary = GameState.n
	return maxi(1, (2 if GameState.g.get("gifts", {}).get("mittens") else 3) - (1 if GameState.has_up("axe") else 0)) + (1 if n.get("logKind") == "knot" else 0)


## 1.0 axeRadii(): the perfect and the good radius around the sweet spot, tighter with a streak.
static func axe_radii() -> Array:
	var n: Dictionary = GameState.n
	var st: float = float(n.get("axeStreak", 0))
	var b := 1.6 if n.get("logKind") == "birch" else 1.0
	return [maxf(0.128, 0.2 - st * 0.004) * b, maxf(0.3, 0.44 - st * 0.01) * b]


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
		return "E: stack log" if int(n.pile) < wood_cap() else "The pile is full"
	return "E: take log" if int(n.pile) > 0 else "No firewood"


func pile_use() -> void:
	var n: Dictionary = GameState.n
	if n.get("log", false):
		if int(n.pile) >= wood_cap():
			return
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
	if not _raise.is_empty():
		return "Move the mouse, let go on the gold" if _teach else ""
	if n.get("blockLog", false):
		return "Hold E: chop" if holding_axe() and _swing.is_empty() else ""
	if n.get("log", false):
		return "E: place log"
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
		Sfx.play("log_set")
		if n.logKind == "knot":
			_note("Knotty log: extra hit, extra wood.")
		elif n.logKind == "birch":
			_note("Birch: easy to split, burns long.")
		_refresh_dress()
		return
	if holding_axe():
		raise_axe(Keys.held(KEY_E))


## The axe goes up over the log and the view down to it; the blade's line starts mid-log and drifts as your arms tire.
func raise_axe(by_key: bool) -> void:
	if not _swing.is_empty() or not _raise.is_empty() or (felling and felling.busy()):
		return
	if yields(true) > wood_cap() - int(GameState.n.wood):   # nothing is lost: the log waits
		_note("Your arms are full. Put some firewood by the hearth first.")
		return
	if _target.is_empty():
		_log_setup()
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var at := to_local(p.global_position) if p else BLOCK + Vector3.BACK
	if _view.k == 0.0:
		_view.position = _log.position + Vector3.UP * 0.225
		_view.rotation.y = atan2(at.x - BLOCK.x, at.z - BLOCK.z)
	_teach = HowTo.wanted("split")
	_give = false
	_raise = {"t": 0.0, "x": 0.0, "y": 0.0, "by_key": by_key, "let_go": false, "at": at}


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
	_target = {"a": a, "x": cos(a) * AXE_SPOT[si], "y": sin(a) * AXE_SPOT[si]}


## 1.0 axeSway: the blade never sits still, more as the arms tire, a lot more on a knot.
func axe_sway(t: float) -> Vector2:
	var k := (1.9 if GameState.n.get("logKind") == "knot" else 1.0) * (1.2 + t * 1.7) / 25.0
	var s := _seed
	return Vector2(k * (sin(t * 2.1 + s) + 0.5 * sin(t * 4.7 + s * 2.0)), k * 0.8 * (sin(t * 1.6 + s * 3.0) + 0.5 * sin(t * 5.3 + s)))


## Where the blade would land now.
func _blade() -> Vector2:
	return Vector2(_raise.x, _raise.y) + axe_sway(float(_raise.t))


func _grade(at: Vector2) -> String:
	var d := at.distance_to(Vector2(_target.x, _target.y))
	var rr := axe_radii()
	return "perfect" if d <= rr[0] else ("good" if d <= rr[1] else "miss")


## 1.0 axeChop: let go. `force` is the grade for the checks ("perfect", "good", "miss").
func chop_now(force := "") -> void:
	if _raise.is_empty():
		return
	var at := _blade()
	_raise = {}
	Sfx.play("axe_swing")
	var up := 0.05 + 0.10 * (1.0 - _lift)
	_swing = {"t": 0.0, "hit": false, "grade": force if force != "" else _grade(at), "blade": at, "a": _target.a,
		"from": _axe_now if _axe_now else Felling._pose("rest"), "rise": _rise, "up": up, "hit_at": up + DROP}
	_lift = 0.0


## 1.0 doChop: the blow lands.
func do_chop(grade: String) -> void:
	var n: Dictionary = GameState.n
	if not n.get("blockLog", false):
		return
	n["chops"] = int(n.get("chops", 0)) + 1
	var clean := grade == "perfect" or grade == "good"
	Sfx.play("axe_" + (grade if clean else "miss"))   # the split comes when the log gives way (1.0 doChop)
	_perfects = _perfects + 1 if grade == "perfect" else 0
	if _perfects > 0:   # the chime the pads give a perfect (CozyPad.burst)
		Sfx.play("perfect_run" if _perfects % 3 == 0 else "perfect_hit")
	_kick = maxf(_kick, 2.6 if grade == "perfect" else (1.5 if grade == "good" else 1.3))
	if clean:
		n["chops"] = chops_needed()
		n["cleanSplits"] = int(n.get("cleanSplits", 0)) + 1
		n["axeStreak"] = int(n.get("axeStreak", 0)) + (1 if grade == "perfect" else 0)
		var st: int = n.axeStreak
		if grade == "perfect":
			var milestone: int = {3: 2, 5: 3, 8: 5, 12: 8}.get(st, 0)
			if _rng.randf() < 0.1:
				_coins(4)
				_note("Heartwood! +4 coins")
			elif milestone > 0:
				_coins(milestone)
				_note("%s %d perfect in a row. +%d coins" % ["Lumberjack!" if st >= 8 else ("On fire!" if st >= 5 else "Hot streak!"), st, milestone])
			else:
				_note("Perfect!" + (" x%d" % st if st > 1 else ""))
		else:
			_note("Good split" + (" (streak x%d)" % int(n.axeStreak) if int(n.axeStreak) > 0 else ""))
	else:
		if int(n.get("axeStreak", 0)) > 0:
			_note("Missed. Streak x%d lost." % int(n.axeStreak))
		n["axeStreak"] = 0
	HowTo.played("split", clean)
	_target = {}
	_bite(clean)
	_log.rotation.y += (_rng.randf() - 0.5) * 0.25
	_stay = STAY[1 if int(n.chops) >= chops_needed() else 0]
	if int(n.chops) < chops_needed():
		if _rng.randf() < 0.5:   # it holds: the log cracks, or keeps the blade a moment
			Sfx.later(0.1, "log_crack")
		else:
			Sfx.later(0.06, "axe_stuck")
			Sfx.later(0.34, "axe_free")
		return
	n["chops"] = 0
	n["blockLog"] = false
	n["chopped"] = true
	n["splits"] = int(n.get("splits", 0)) + 1
	Quests.event("chop")
	var kind = n.get("logKind")
	var add := yields(clean)
	n["logKind"] = null
	var hands := _hands()
	_give = hands != null and int(n.wood) == 0 and holding_axe()
	n["wood"] = int(n.wood) + add
	if kind == "birch":
		n["birchWood"] = mini(int(n.wood), int(n.get("birchWood", 0)) + add)
	if _give:
		hands._last_inv = hands.inv_items()   # the axe stays in your hands until you have seen it split
	Sfx.play("split_" + ("pine" if kind == null else String(kind)))
	Sfx.later(0.2, "chips_snow")
	_start_split()
	_tumbled = false
	_note(("Clean split! +%d firewood" if clean else "+%d firewood") % add)
	_refresh_dress()


## What the blow knocks out of the log's end: pale chips to both sides, never at your eyes; only bark when it was a poor one.
func _bite(clean: bool) -> void:
	_view.cracked(float(_swing.get("a", PI / 2.0)))
	if felling == null:
		return
	var side := _view.basis.x
	var b: Vector2 = _swing.get("blade", Vector2.ZERO)
	felling._chips.fling(_view.position + _view.basis * Vector3(b.x, 0, b.y) * _log_r, 9 if clean else 5, WoodChips.WOOD if clean else WoodChips.BARKED, Vector3(0.02, 0.01, 0.02),
		func(): return side * _rng.randf_range(0.5, 1.9) * (1.0 if _rng.randf() < 0.5 else -1.0) - _view.basis.z * _rng.randf_range(0.0, 0.8) + Vector3.UP * _rng.randf_range(0.8, 2.0))


# ---------------------------------------------------------------- the log splits (1.0 startSplit / updateSplit)

func _start_split() -> void:
	for P in _pieces:
		P.node.queue_free()
	_pieces.clear()
	var src := Hands.clone_item("Item_birchsplit" if _kind == "birch" else "Item_split")   # a third of the log, its bark out along +X
	var piece := src.get_child(0) as MeshInstance3D
	var base := _log.rotation.y
	for i in 3:
		var a := base + i / 3.0 * TAU + (_rng.randf() - 0.5) * 0.3
		var sp := 1.0 + _rng.randf() * 0.5
		var mi := MeshInstance3D.new()
		mi.mesh = piece.mesh
		mi.layers = 1 | SplitView.LIT
		mi.set_surface_override_material(0, _log_mats[0].get_surface_override_material(0))
		mi.position = Vector3(cos(a) * 0.04, LOG_Y, sin(a) * 0.04)
		mi.rotation = Vector3(0, -a, 0)
		_piece_root.add_child(mi)
		_pieces.append({"node": mi, "a": a, "v": Vector3(cos(a) * sp, 1.7 + _rng.randf() * 0.8, sin(a) * sp), "tilt": 0.0, "tv": -(6.0 + _rng.randf() * 4.0),
			"spin": (_rng.randf() - 0.5) * 9.0, "rest": 0.0, "done": false, "fly": -1.0, "bounces": 0, "hold": 0.07, "from": Vector3.ZERO})
	src.free()
	_kick = maxf(_kick, 2.0)


func _update_split(dt: float) -> void:
	if _pieces.is_empty():
		return
	var all_done := true
	for i in _pieces.size():
		var P: Dictionary = _pieces[i]
		var p: MeshInstance3D = P.node
		if P.done:
			continue
		all_done = false
		if P.fly >= 0.0:   # a little hop and a pop: collected
			P.fly += dt / 0.3
			var k: float = minf(1.0, P.fly)
			p.position.y = P.from.y + sin(k * PI) * 0.18
			p.scale = Vector3.ONE * (1.0 + k * 0.6 if k < 0.35 else maxf(0.0, 1.21 * (1.0 - (k - 0.35) / 0.65)))
			p.rotation.y += dt * 10.0
			if k >= 1.0:
				P.done = true
				p.visible = false
			continue
		if P.hold > 0.0:   # the pieces ease apart before they fly
			P.hold -= dt
			var k: float = 1.0 - P.hold / 0.07
			p.position.x = cos(P.a) * (0.04 + k * 0.03)
			p.position.z = sin(P.a) * (0.04 + k * 0.03)
			p.rotation.z = -k * 0.12
			continue
		var r: float = Vector2(p.position.x, p.position.z).length()
		var ext: float = absf(cos(P.tilt)) * 0.225 + absf(sin(P.tilt)) * 0.449 * _log_r   # how far its lowest point hangs below its middle
		var floor_y: float = (LOG_Y - 0.225 if r < 0.36 else 0.03) + ext
		if P.rest <= 0.0 or p.position.y > floor_y + 0.001:
			if P.v.length_squared() > 0.01:
				p.rotation.y += P.spin * dt
			P.v.y -= 9.8 * dt
			p.position += P.v * dt
			P.tilt = maxf(-PI / 2.0, P.tilt + P.tv * dt)
			p.rotation.z = P.tilt
			if p.position.y <= floor_y:
				p.position.y = floor_y
				if P.bounces < 2 and absf(P.v.y) > 0.7:
					P.bounces += 1
					P.v.y = absf(P.v.y) * (0.34 if P.bounces == 1 else 0.2)
					P.spin *= 0.4
					P.tv *= -0.5
					P.v.x *= 0.45
					P.v.z *= 0.45
					if not _tumbled:   # one recording holds all three pieces coming down
						_tumbled = true
						Sfx.play("halves_tumble")
				else:
					P.v = Vector3.ZERO
					P.tilt = -PI / 2.0
					p.rotation.z = P.tilt
					P.rest += dt
		else:
			P.rest += dt
		if P.rest > 0.55 + i * 0.12:
			P.fly = 0.0
			P.from = p.position
	if all_done:
		for P in _pieces:
			P.node.queue_free()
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
		cam.h_offset = _rng.randf_range(-1.0, 1.0) * _kick * 0.004 * GameState.sway()
		cam.v_offset = _rng.randf_range(-1.0, 1.0) * _kick * 0.004 * GameState.sway()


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
			Fire.put_on(mi, 1 | SplitView.LIT)
	_log = holder
	_piece_root = Node3D.new()
	_piece_root.position = BLOCK
	add_child(_piece_root)


## The stump sinks with the snow under it on the mountain: the log and its split pieces go down with it.
func _settle() -> void:
	var top := get_parent().find_child("StumpTop", true, false) as MeshInstance3D
	if top and not top.layers & SplitView.LIT:
		for mi: MeshInstance3D in top.get_parent().find_children("*", "MeshInstance3D", false, false):
			Fire.put_on(mi, mi.layers | SplitView.LIT)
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


## 1.0 tintLog: a birch is its own model, a knotty log is darker.
func _tint_log(kind) -> void:
	_kind = str(kind)
	for mi in _log_mats:
		if not mi.has_meta("pine"):
			mi.set_meta("pine", mi.mesh)
			var birch := Hands.clone_item("Item_birchlog")
			mi.set_meta("birch", (birch.get_child(0) as MeshInstance3D).mesh)
			birch.free()
		mi.mesh = mi.get_meta("birch" if kind == "birch" else "pine")
		var src := mi.mesh.surface_get_material(0)
		var m: Material = src.get_meta("clay", src)   # as ClayLook dressed it
		if kind == "knot":
			m = m.duplicate()
			m.set("shader_parameter/tint" if m is ShaderMaterial else "albedo_color", Color(0.72, 0.68, 0.66))
		mi.set_surface_override_material(0, m)


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	var n: Dictionary = GameState.n
	var hands := _hands()
	if n.get("blockLog", false) and not _log.visible:
		_settle()
		_tint_log(n.get("logKind"))
	_log.visible = n.get("blockLog", false)
	var inn := get_parent()
	if inn and "dress" in inn and inn.dress and inn.dress.pile_shown != int(n.pile):   # a new night, a gift, a cheat: what shows is what is there
		inn.dress.refresh()
	_update_split(dt)
	_shake(dt)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if not _raise.is_empty():
		_raise.t += dt
		_raise.let_go = _raise.let_go or (_raise.by_key and not Keys.held(KEY_E))
		if not n.get("blockLog", false) or not holding_axe() or GameState.ui_open or p == null or to_local(p.global_position).distance_to(_raise.at) > STEP_OFF:
			_raise = {}
		elif (_raise.let_go and _view.k >= 1.0) or _raise.t > TIRED:   # a tap still swings, once you can see where
			chop_now()
	var up := not _raise.is_empty()
	_lift = move_toward(_lift, 1.0 if up else 0.0, dt / LIFT)
	_stay = maxf(0.0, _stay - dt)
	if not _swing.is_empty():
		_swing.t += dt
		var s: float = _swing.t
		var k := clampf((s - _swing.up) / DROP, 0.0, 1.0)
		_show_axe(hands, _swing_pose(), (_swing.rise as Vector3).lerp(RISE, _smooth(s / _swing.up)) if s < _swing.up else RISE * (1.0 - (k * k * 0.5 + k * 0.5)))
		if not _swing.hit and _swing.t >= _swing.hit_at:
			_swing.hit = true
			do_chop(_swing.grade)
		if _swing.t > _swing.hit_at + 0.46:
			_swing = {}
			_axe_now = {}
	elif hands and not (felling and felling.busy()):
		if _lift > 0.0:
			_show_axe(hands, Felling._blend(Felling._pose("rest"), Felling._pose("over"), _smooth(_lift)), RISE * smoothstep(0.0, 1.0, _lift))
		else:
			_axe_now = {}
			hands.axe_pose = {}
	_view.mat.set_shader_parameter("show", _view.k if up else 0.0)
	if up:
		_view.mat.set_shader_parameter("blade", _blade())
		_view.mat.set_shader_parameter("spot", Vector2(_target.x, _target.y))
		_view.mat.set_shader_parameter("rings", Vector2(axe_radii()[0], axe_radii()[1]))
		_view.mat.set_shader_parameter("grain", _target.a)
	_view.tick(dt, not GameState.ui_open and (up or not _swing.is_empty() or _stay > 0.0), float(n.get("chops", 0)) / chops_needed() if _log.visible else 0.0)
	if _give and _view.k == 0.0:
		_give = false
		if hands and holding_axe() and not n.get("blockLog", false):
			hands.select_slot("wood")


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


## Down from over your head, gathering speed, dead still in the wood with a tremble, and an unhurried way back.
func _swing_pose() -> Dictionary:
	var s: float = _swing.t
	var up: float = _swing.up
	var hit: float = _swing.hit_at
	var over := Felling._pose("over")
	var down := Felling._pose("down")
	down.at = _land(_swing.blade)
	if s < up:
		return Felling._blend(_swing.from, over, _smooth(s / up))
	if s < hit:
		var k := (s - up) / DROP
		var mid := Felling._pose("drop")
		mid.at = (down.at as Vector3) + Vector3(0, 0.20, 0.0)
		return Felling._arc(over, mid, down, k * k * 0.65 + k * 0.35)
	if s < hit + 0.14:
		var k := (s - hit) / 0.14
		down.q = Quaternion(Vector3.RIGHT, sin(k * 20.0) * 0.02 * (1.0 - k)) * (down.q as Quaternion)
		return down
	return Felling._blend(down, Felling._pose("rest"), _smooth(minf(1.0, (s - hit - 0.14) / 0.32)))


## The hands' shift that brings the edge down on `at` of the log's end, as you see it: the axe is drawn in the hands' own view.
func _land(at: Vector2) -> Vector3:
	var hands := _hands()
	if hands == null or _view._cam == null:
		return Felling._pose("down").at
	var s := _view._cam.global_transform.affine_inverse() * (_view.global_transform * (Vector3(at.x, 0, at.y) * _log_r))
	var wide := tan(deg_to_rad(hands._cam.fov) * 0.5) / tan(deg_to_rad(_view._cam.fov) * 0.5)
	return Vector3(s.x / -s.z * wide * -EDGE_Z, s.y / -s.z * wide * -EDGE_Z, EDGE_Z) - EDGE


func _show_axe(hands: Hands, P: Dictionary, rise: Vector3) -> void:
	_axe_now = P
	_rise = rise
	if hands:
		hands.axe_pose = {"x": P.at.x, "y": P.at.y, "z": P.at.z, "rx": 0.35, "rz": 0.0, "w": 0.5, "q": P.q, "left": P.left, "turn": P.turn, "over": true, "glint": 0.0, "rise": rise}


static func _smooth(x: float) -> float:
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## While the axe is up the mouse moves the blade, not your view (1.0 MG.grab).
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not GameState.ui_open and (not _raise.is_empty() or not _swing.is_empty() or _stay > 0.0):
		if not _raise.is_empty():
			var at: Vector2 = Vector2(_raise.x, _raise.y) + e.relative * 0.0056 * float(GameState.settings.get("sens", 1.0))
			at = at.limit_length(1.0)   # the blade stays over the log's end
			_raise.x = at.x
			_raise.y = at.y
		get_viewport().set_input_as_handled()
		return
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if not e.pressed:
		if not _raise.is_empty() and not _raise.by_key:
			_raise.let_go = true
	elif _raise.is_empty() and _swing.is_empty() and not GameState.ui_open and GameState.n.get("blockLog", false) and holding_axe():
		var p := get_tree().get_first_node_in_group("player")
		if p and "_target" in p and p._target == _block_use:
			raise_axe(false)
			GameState.n["clickUsed"] = true   # 1.0 chopPress: the press raised the axe, so letting go chops instead of using something
