class_name Frost
extends Node3D
## Frost on the three windows and wiping it clear (port of 1.0 "Wiping the frosted window": `makeFrost`, `drawFrost`,
## `frostTarget`, `updateFrost`, `wipeTarget`, `startWipe`, `wipeMove`, `wipeUnder`, `updateWipe`, `endWipe`). Child of the inn.
## Each pane keeps a 40x40 coverage map, shown by shaders/frost.gdshader. Frost creeps in from the frame (only a rim on
## mild nights, real frost on cold ones), melts a bit quicker, and where you wipe it stays away for 150-190 s. Look at a
## frosty window and hold E or the left button: your view goes to the glass and stays still there, and the mouse moves only your
## hand with the cloth. Let go, step away or wipe it clear, and the arm goes down out of the picture before the view goes back.
## State: `n.frostCheat` (time until which the cheat keeps them frozen), `n.frontFrosted` (guests read it), `n.wiped`
## (window index -> true), `g.learned.frost`. `call_group("frost", "cheat")` freezes every pane (the cheats menu).

const N_CELLS := 40
const WIPE_K := 0.0012         ## metres of glass per pixel of mouse travel
const RANGE := 2.7             ## the look ray (1.0 ray.far) and how far you may stand
const NAMES := ["front", "left", "right"]

var panes: Array = []          ## {m, mat, w, h, f, edge, regrow, img, tex, level, dirty}
var _acc := 0.0
var _next := 0   ## the pane that frosts next: one at a time, all three at once made a slow frame
var _last_time := 0.0
var _wipe := {}                ## {wi, mirror, u, v, rub, from, done}
var _cloth: Node3D
var _view := CloseView.new()
var _at := {}                  ## the hand on the glass while the view is close: {wi, mirror, inside, u, v, now, vel, on, lift, leave}
var _rest := 0.0               ## s left before the view goes back once you stop
var _arms: WorldArms
var _arm: Node3D
var _rng := RandomNumberGenerator.new()
var _half := Vector2(0.09, 0.09)   ## half the cloth's own size, lying on the glass (_lean_in)
var _squeak_at := 0       ## msec of the last squeak: one stroke at a time, never a pile-up
var qa_hold := false           ## tests: stands in for the held left button (scripted presses don't reach is_mouse_button_pressed)


func _ready() -> void:
	add_to_group("frost")
	add_child(_view)
	_view.moved.connect(_hold_cloth)
	_rng.randomize()
	for m in get_parent().find_children("Frost", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var q := mi.mesh as QuadMesh
		var F := {"m": mi, "mat": mi.material_override as ShaderMaterial, "w": q.size.x, "h": q.size.y,
			"f": PackedFloat32Array(), "edge": PackedFloat32Array(), "regrow": PackedFloat32Array(),
			"img": Image.create(N_CELLS, N_CELLS, false, Image.FORMAT_R8), "tex": null, "level": 0.0, "dirty": true}
		F.f.resize(N_CELLS * N_CELLS)
		F.edge.resize(N_CELLS * N_CELLS)
		F.regrow.resize(N_CELLS * N_CELLS)
		for j in N_CELLS:
			for i in N_CELLS:   # how far each cell is from the frame, a little ragged
				var u := (i + 0.5) / N_CELLS
				var v := (j + 0.5) / N_CELLS
				var d := minf(minf(u, 1.0 - u), minf(v, 1.0 - v)) * 2.0
				F.edge[j * N_CELLS + i] = clampf(d + sin(i * 1.7 + j * 0.9) * 0.06 + sin(i * 0.4 - j * 1.3) * 0.05, 0.0, 1.0)
		F.tex = ImageTexture.create_from_image(F.img)
		F.mat.set_shader_parameter("cells", F.tex)
		F.mat.set_shader_parameter("use_cells", true)
		F.mat.set_shader_parameter("wide", q.size.x / q.size.y)
		panes.append(F)
		_add_hint(F, panes.size() - 1)
		_draw(F)


## The prompt for a frosty pane (1.0: 'Hold and drag to wipe the frost'); E or left click, held.
func _add_hint(F: Dictionary, wi: int) -> void:
	var u := Usable.new()
	u.radius = 2.4
	u.pick_radius = 0.7
	u.priority = 1   # over the curtains hanging beside the glass, as long as there is frost on it
	u.label = func():
		if not _wipe.is_empty() or float(F.level) <= 0.03:
			return ""
		var hit := pane_under_aim()
		if hit.get("wi", -1) != wi or hit.inside and _curtained(F):   # drawn curtains hide it from indoors
			return ""
		return "Hold E: wipe"
	u.used.connect(func(_p): _begin())
	F.m.add_child(u)


# ---------------------------------------------------------------- the frost itself

func _draw(F: Dictionary) -> void:
	var sum := 0.0
	for j in N_CELLS:
		for i in N_CELLS:
			var c: float = F.f[j * N_CELLS + i]
			sum += c
			F.img.set_pixel(i, N_CELLS - 1 - j, Color(c, 0, 0))   # row 0 of the picture is the top of the glass
	F.level = sum / float(F.f.size())
	F.tex.update(F.img.duplicate())   # a copy: the render thread reads it while this one is painted on
	F.dirty = false


## 1.0 frostTarget: real frost only on very cold nights, otherwise a light rim.
func target() -> float:
	var n: Dictionary = GameState.n
	if n.get("frostCheat") != null and float(n.time) < float(n.frostCheat):
		return 0.95
	var cold: bool = n.get("event", "") in ["coldsnap", "clear"] or Fire.storm() > 0.75
	return clampf((0.55 if cold else 0.12) + ((60.0 - float(n.get("cabin", 62.0))) / 70.0 if cold else 0.0), 0.0, 0.95 if cold else 0.15)


func _process(dt: float) -> void:
	var n: Dictionary = GameState.n
	if float(n.time) < _last_time - 1.0:
		reset()   # a new night: clear glass at dusk
	_last_time = float(n.time)
	if not _wipe.is_empty():
		_update_wipe(dt)
	elif _view.on:
		_rest -= dt
		if _rest <= 0.0 or GameState.ui_open or CloseView.stepped():
			_at.leave = true
	_acc += dt * panes.size()
	if _acc < 0.35:
		return
	var step := _acc
	_acc = 0.0
	var tgt := target()
	_next = (_next + 1) % panes.size()
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_squared_to(global_position) > 60.0 * 60.0
	for F in [panes[_next]]:
		var changed: bool = F.dirty
		for i in F.f.size():
			if F.regrow[i] > 0.0:
				F.regrow[i] -= step
				continue
			var want := clampf((tgt - F.edge[i] * 0.9) * 3.0, 0.0, 1.0)
			var cur: float = F.f[i]
			var nf := cur + clampf(want - cur, -step / 30.0, step / 55.0)   # creeps in slowly, melts a bit quicker
			if absf(nf - cur) > 0.002:
				F.f[i] = nf
				changed = true
		if changed and far:   # nobody sees it from town: drawn on the way back
			F.dirty = true
		elif changed:
			_draw(F)
	if _next == 0:
		n["frontFrosted"] = float(panes[0].level) > 0.45


func reset() -> void:
	for F in panes:
		F.f.fill(0.0)
		F.regrow.fill(0.0)
		_draw(F)


## The cheat: every pane frozen over, and kept so for four minutes of night.
func cheat() -> void:
	GameState.n["frostCheat"] = float(GameState.n.time) + 240.0
	for F in panes:
		F.f.fill(1.0)
		F.regrow.fill(0.0)
		_draw(F)


# ---------------------------------------------------------------- wiping

## The pane under the crosshair: {wi, u, v (up from the bottom), mirror (seen from behind), inside} or {} (1.0 wipeTarget + startWipe's ray).
func pane_under_aim(need_frost := true) -> Dictionary:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return {}
	var cam: Camera3D = p.cam
	var o := cam.global_position
	var d := -cam.global_basis.z
	var best := {}
	var best_t := RANGE
	for wi in panes.size():
		var F: Dictionary = panes[wi]
		if need_frost and float(F.level) <= 0.03:
			continue
		var m: MeshInstance3D = F.m
		var n := m.global_basis.z.normalized()
		var denom := n.dot(d)
		if absf(denom) < 0.001:
			continue
		var t := n.dot(m.global_position - o) / denom
		if t <= 0.0 or t >= best_t:
			continue
		var l := m.to_local(o + d * t)
		if absf(l.x) > float(F.w) * 0.5 or absf(l.y) > float(F.h) * 0.5:
			continue
		best_t = t
		best = {"wi": wi, "u": l.x / float(F.w) + 0.5, "v": l.y / float(F.h) + 0.5, "mirror": denom > 0.0,
			"inside": d.dot(m.global_position - (get_parent() as Node3D).global_position) > 0.0}
	if best and _behind_someone(o, o + d * best_t, _eye(panes[best.wi], best.mirror)):
		return {}
	return best


## Somebody, or Biscuit, stands before the glass at `at` or where your eyes would go: they come first, and nobody is wiped through.
func _behind_someone(from: Vector3, at: Vector3, eye: Vector3) -> bool:
	for g: Node3D in get_tree().get_nodes_in_group("guests") + get_tree().get_nodes_in_group("cat"):
		if not g.is_visible_in_tree():
			continue
		var cat := g is Cat
		var foot := g.global_position
		var top := foot + Vector3.UP * (0.25 if cat else 1.5)
		if not cat and is_instance_valid(g.get("head")):
			top = g.head.global_position
		var r := 0.22 if cat else 0.3
		var near := Geometry3D.get_closest_points_between_segments(from, at, foot, top)
		if near[0].distance_to(near[1]) < r or Geometry3D.get_closest_point_to_segment(eye, foot, top).distance_to(eye) < r:
			return true
	return false


func start_wipe(hit: Dictionary) -> void:
	var F: Dictionary = panes[hit.wi]
	_wipe = {"wi": hit.wi, "mirror": hit.mirror, "u": hit.u, "v": hit.v, "rub": 0.0, "from": F.level, "done": false}
	if _at:
		_at.leave = false
		if _at.on == 1.0:
			_squeak_soft()


func _input(e: InputEvent) -> void:
	if _wipe.is_empty():
		if _view.on and not GameState.ui_open and (e.is_action_pressed("interact") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			if float(panes[_at.wi].level) > 0.03:   # let go for a moment: the cloth goes back on where it was
				start_wipe(_at)
				get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not GameState.ui_open and not Hands.cat_in_arms() \
				and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _busy():
			if _begin():
				get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_move(e.relative)
		get_viewport().set_input_as_handled()   # the view holds still while you rub


## Seen from indoors: is a curtain over this pane, drawn shut or hanging where you look?
func _curtained(F: Dictionary) -> bool:
	var shut: Array = GameState.g.get("curtains", [])
	var cam: Camera3D = get_tree().get_first_node_in_group("player").cam
	for i in shut.size():
		var c := get_parent().find_child("Curtains%d" % i, true, false) as Node3D
		if c == null or c.global_position.distance_to(F.m.global_position) >= 1.5:
			continue
		if shut[i]:
			return true
		for side in ["CurtL", "CurtR"]:
			var panel := c.find_child(side, true, false) as Node3D
			if panel and Decor._local_box(panel).intersects_ray(panel.to_local(cam.global_position), panel.global_basis.inverse() * -cam.global_basis.z) != null:
				return true
	return false


## Puts the cloth to the pane you look at.
func _begin() -> bool:
	if not _wipe.is_empty() or _busy():
		return false
	var hit := pane_under_aim()
	if hit.is_empty() or hit.inside and _curtained(panes[hit.wi]):
		return false
	start_wipe(hit)
	_lean_in(hit)
	return true


func _busy() -> bool:
	var n: Dictionary = GameState.n
	var p := get_tree().get_first_node_in_group("player")
	return p == null or p.seated or n.get("crate") != null and n.get("crate") != false


## 1.0 wipeMove: the mouse moves the cloth across the glass; screen right is the pane's +x seen from the front, -x from behind.
func _move(rel: Vector2) -> void:
	var F: Dictionary = panes[_wipe.wi]
	var k := WIPE_K * float(GameState.settings.get("sens", 1.0))
	var du: float = (-rel.x if _wipe.mirror else rel.x) * k / float(F.w)
	var dv: float = -rel.y * k / float(F.h)
	var edge := _half / Vector2(F.w, F.h)   # the cloth's own edge goes to the frame and no further
	var nu := clampf(_wipe.u + du, edge.x, 1.0 - edge.x)
	var nv := clampf(_wipe.v + dv, edge.y, 1.0 - edge.y)
	_wipe.rub += Vector2((nu - _wipe.u) * float(F.w), (nv - _wipe.v) * float(F.h)).length()
	_wipe.u = nu
	_wipe.v = nv
	if _wipe.rub > 0.45:   # a cloth stroke every ~half a metre of rubbing (the real recording's squeaks: bake_wipe.mjs)
		_wipe.rub = 0.0
		_squeak_soft()


func _squeak_soft() -> void:
	var now := Time.get_ticks_msec()
	if now - _squeak_at < 260:
		return
	_squeak_at = now
	Sfx.play("squeak", null, 0.8, randf_range(0.96, 1.06))


## All the frost under the cloth comes away, its whole size, from `a` to `b` (metres from the pane's middle); it stays away a good while.
func _wipe_band(F: Dictionary, a: Vector2, b: Vector2, turn: float) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / (_half.y * 0.5)))   # a fast stroke still wipes a band
	for s in range(1, steps + 1):
		_wipe_under(F, a.lerp(b, float(s) / steps), turn)


func _wipe_under(F: Dictionary, at: Vector2, turn: float) -> void:
	var size := Vector2(F.w, F.h)
	var cell := size / N_CELLS
	var reach := Vector2.ONE * _half.length() + cell * 2.0
	var lo := ((at - reach + size * 0.5) / cell).floor()
	var hi := ((at + reach + size * 0.5) / cell).ceil()
	for j in range(maxi(0, int(lo.y)), mini(N_CELLS - 1, int(hi.y)) + 1):
		for i in range(maxi(0, int(lo.x)), mini(N_CELLS - 1, int(hi.x)) + 1):
			var off := (((Vector2(i, j) + Vector2(0.5, 0.5)) * cell - size * 0.5 - at).rotated(-turn).abs() - _half) / cell
			var d := maxf(off.x, off.y) - 0.5   # in cells: 0 and under, some of it is under the cloth
			if d >= 1.0:
				continue
			var idx: int = j * N_CELLS + i
			if F.f[idx] > maxf(d, 0.0) + 0.001:   # one soft cell round it
				F.f[idx] = maxf(d, 0.0)
				F.dirty = true
			F.regrow[idx] = maxf(F.regrow[idx], 150.0 + _rng.randf() * 40.0)


const BAR := 0.062        ## m the bars stand out from the frost: the hand rides over them
const PALM := 0.042       ## m from the glass to where `_aim_arm` holds the cradling mitten, over the folded cloth
const OFF := 0.68         ## m from the glass to your eyes: the whole pane is in the picture, so they never have to move
const FOV := 75.0        ## wider on a narrow screen (_hold_cloth), so the widest pane fits
const REST := Vector3(0.30, -0.95, -0.45)   ## from your eyes: the hand below the picture, before and after
const LEAN := 0.25        ## m the hand gets to the side of your shoulder: past that your shoulder goes along, out of the picture

## The view goes to the glass and a mitten with the cloth in it comes up.
func _lean_in(hit: Dictionary) -> void:
	var p := get_tree().get_first_node_in_group("player")
	_drop_hand()
	_at = {"wi": hit.wi, "mirror": hit.mirror, "inside": hit.inside, "u": hit.u, "v": hit.v, "now": null, "vel": Vector2.ZERO, "on": 0.0, "lift": 1.0, "leave": false}
	_arms = WorldArms.new(p.hands, Vector3.ZERO)
	add_child(_arms)
	_arm = _arms.arm("cradle", false)
	_cloth = Hands.clone_item("Item_wipecloth")
	if _cloth:
		_arms.add_child(_cloth)
		WorldArms.soft(_cloth)
		_cloth.visible = false
		var box := AABB()
		for c: MeshInstance3D in _cloth.find_children("*", "MeshInstance3D", true, false) + ([_cloth] if _cloth is MeshInstance3D else []):
			var b := Hands._rel(c, _cloth) * c.get_aabb()
			box = b if not box.has_surface() else box.merge(b)
		_half = Vector2(box.size.x, box.size.z) * 0.5
	_view.begin(p)


func _drop_hand() -> void:
	if _arms:
		_arms.queue_free()
	_arms = null
	_arm = null
	_cloth = null


## Where your eyes are at the glass: before its middle, `mirror` from behind it, and there they stay.
func _eye(F: Dictionary, mirror: bool) -> Vector3:
	var m: MeshInstance3D = F.m
	return m.global_position + m.global_basis.z.normalized() * (-OFF if mirror else OFF) + Vector3.UP * 0.07   # a little high: less of a raised arm is seen


## Each frame the view is close: your eyes are still, the hand follows the mouse. The cloth turns into the stroke and squashes under it, and
## comes off the glass over the bars and when you let go. The arm comes up once the view is nearly there, and is down again before it goes back.
func _hold_cloth(dt: float) -> void:
	if _at.is_empty():
		return
	var F: Dictionary = panes[_at.wi]
	var m: MeshInstance3D = F.m
	_open_sash(F, _view.seen)
	if _view.k == 0.0:
		_drop_hand()
		_at = {}
		return
	var size := Vector2(F.w, F.h)
	var way := -1.0 if _at.mirror else 1.0
	var right := m.global_basis.x.normalized() * way
	var out := m.global_basis.z.normalized() * way
	var eye := _eye(F, _at.mirror)
	var screen := get_viewport().get_visible_rect().size
	_view.aim(eye, eye - out, maxf(FOV, rad_to_deg(2.0 * atan((size.x * 0.5 + 0.03) / OFF * screen.y / screen.x))))
	var aim := Vector2((float(_at.u) - 0.5) * size.x * way, (float(_at.v) - 0.5) * size.y)
	aim = aim.clamp(-size * 0.5 + _half, size * 0.5 - _half)
	var was: Vector2 = _at.now if _at.now != null else aim
	var now := was.lerp(aim, 1.0 - exp(-dt * 20.0))
	_at.now = now
	_at.vel = (_at.vel as Vector2).lerp(((now - was) / maxf(dt, 0.001)).limit_length(1.6), 1.0 - exp(-dt * 10.0))
	var up_was: float = _at.on
	_at.on = move_toward(_at.on, 1.0 if _view.on and not _at.leave and _view.k > 0.9 else 0.0, dt / 0.4)
	if up_was < 1.0 and _at.on == 1.0 and not _wipe.is_empty():
		_squeak_soft()
	if _at.leave and _at.on == 0.0:
		_view.on = false
	_at.lift = lerpf(_at.lift, 0.0 if not _wipe.is_empty() and _at.on == 1.0 else 1.0, 1.0 - exp(-dt * 11.0))
	if _arm == null or _cloth == null:
		return
	_arm.visible = _at.on > 0.0
	_cloth.visible = _at.on > 0.0
	if _at.on == 0.0:
		return
	var over := 0.0
	for b: float in ([-size.x / 6.0, size.x / 6.0] if size.x > 1.65 else [0.0]):
		over = maxf(over, smoothstep(0.125, 0.07, absf(now.x - b)))
	over = maxf(over, smoothstep(0.145, 0.085, absf(now.y + 0.02)))
	var vel: Vector2 = _at.vel
	var turn := clampf(-vel.x * 0.32, -0.42, 0.42) + sin(now.x * 40.0 + now.y * 31.0) * 0.07
	if not _wipe.is_empty() and _at.on == 1.0 and _at.lift < 0.6:
		_wipe_band(F, was * Vector2(way, 1.0), now * Vector2(way, 1.0), turn * way)
	var cam := _view.global_transform
	var there: Vector3 = m.global_position + right * now.x + Vector3.UP * now.y + out * (over * BAR + float(_at.lift) * 0.035)
	var at: Vector3 = (cam * REST).lerp(there, smoothstep(0.0, 1.0, _at.on))
	var up := Vector3.UP.rotated(out, turn)
	var press := minf(vel.length() * 0.10, 0.12) * (1.0 - float(_at.lift))
	_cloth.global_transform = Transform3D(Basis(up.cross(out), out, -up) * Basis.from_scale(Vector3(1.0 + press * 0.5, 1.0 - press * 1.6, 1.0 - press)), at)   # it lies on its back in its file: y is its thickness
	_arms.get_child(0).global_position = cam * Vector3(-0.5, 0.5, 0.5)
	# the palm lies flat on the cloth (tipped to the arm, the fingertips went through cloth and glass) and the wrist gives: the forearm comes from your shoulder
	var side := (cam.affine_inverse() * at).x
	var sh := cam * Vector3(clampf(Hands.SHOULDER.x, side - LEAN, side + LEAN), -0.34, Hands.SHOULDER.z)
	var d := (sh - at).normalized()
	var lie := -up + out * 0.06 + (d - out * d.dot(out)) * 0.25
	_arms._hands._aim_arm(_arm, at + out * (PALM - press * 0.03), lie.normalized(), up.cross(out), false, Hands.ARM_SCALE, out)
	_arms.straight(_arm, sh)


## The second sash slides up out of your way, from indoors, and the folded cloth on the front sill is the one in your hand.
func _open_sash(F: Dictionary, e: float) -> void:
	if not _at.inside:
		return
	var sash := (F.m as Node).get_parent().get_node_or_null("Sash") as Node3D
	if sash:
		if not sash.has_meta("y"):
			sash.set_meta("y", sash.position.y)
		sash.position.y = float(sash.get_meta("y")) + e * float(F.h)
	if int(_at.wi) == 0:
		var spare := get_parent().find_child("Deco_clothFolded", true, false) as Node3D
		if spare:
			spare.visible = e < 0.3


func _update_wipe(dt: float) -> void:
	var F: Dictionary = panes[_wipe.wi]
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var wp: Vector3 = F.m.global_position
	if _view.on and _at:
		_at.u = _wipe.u
		_at.v = _wipe.v
	if not (Usable.held() or qa_hold) or GameState.ui_open or p == null or _view.on and CloseView.stepped() \
			or Vector2(p.global_position.x - wp.x, p.global_position.z - wp.z).length() > 2.6:
		_end_wipe()
		if _at and CloseView.stepped():
			_at.leave = true
		return
	if F.dirty:
		_draw(F)
	if _wipe.done:   # clear: a moment to look through it, held or not
		_rest -= dt
		if _rest <= 0.0:
			_end_wipe()
			if _at:
				_at.leave = true
		return
	if not _wipe.done and float(_wipe.from) > 0.1 and float(F.level) < 0.03:
		_wipe.done = true
		_rest = 1.2
		_learn()
		Quests.event("wipe")
		var n: Dictionary = GameState.n
		if not n.has("wiped"):
			n["wiped"] = {}
		var first: bool = not n.wiped.has(int(_wipe.wi))
		n.wiped[int(_wipe.wi)] = true
		get_tree().call_group("hud", "note", "CRYSTAL CLEAR! Not a speck of frost left" + (" (+2 coins)" if first else ""))
		if first:
			GameState.g["coins"] = int(GameState.g.coins) + 2
			GameState.g["earned"] = int(GameState.g.get("earned", 0)) + 2
		if int(_wipe.wi) == 0:
			get_tree().call_group("hud", "note", "The front window is clear. The window seat has its view of the snow again.")


func _end_wipe() -> void:
	if _wipe.is_empty():
		return
	var F: Dictionary = panes[_wipe.wi]
	if float(F.level) < float(_wipe.from) - 0.05:
		_learn()
	_draw(F)
	_wipe = {}
	_rest = 0.5


func _learn() -> void:
	if not GameState.g.has("learned") or not GameState.g.learned is Dictionary:
		GameState.g["learned"] = {}
	GameState.g.learned["frost"] = true


func wiping() -> bool:
	return not _wipe.is_empty()
