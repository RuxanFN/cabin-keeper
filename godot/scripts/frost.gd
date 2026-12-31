class_name Frost
extends Node3D
## Frost on the three windows and wiping it clear (port of 1.0 "Wiping the frosted window": `makeFrost`, `drawFrost`,
## `frostTarget`, `updateFrost`, `wipeTarget`, `startWipe`, `wipeMove`, `wipeUnder`, `updateWipe`, `endWipe`). Child of the inn.
## Each pane keeps a 40x40 coverage map, shown by shaders/frost.gdshader. Frost creeps in from the frame (only a rim on
## mild nights, real frost on cold ones), melts a bit quicker, and where you wipe it stays away for 150-190 s. Look at a
## frosty window, hold the left mouse button and drag: the mouse moves the cloth (Item_clothBunch), not your view.
## State: `n.frostCheat` (time until which the cheat keeps them frozen), `n.frontFrosted` (guests read it), `n.wiped`
## (window index -> true), `g.learned.frost`. `call_group("frost", "cheat")` freezes every pane (the cheats menu).

const N_CELLS := 40
const WIPE_R := 0.09           ## the cloth's reach on the glass (metres)
const WIPE_K := 0.0012         ## metres of glass per pixel of mouse travel
const RANGE := 2.7             ## the look ray (1.0 ray.far) and how far you may stand
const NAMES := ["front", "left", "right"]

var panes: Array = []          ## {m, mat, w, h, f, edge, regrow, img, tex, level, dirty}
var _acc := 0.0
var _next := 0   ## the pane that frosts next: one at a time, all three at once made a slow frame
var _last_time := 0.0
var _wipe := {}                ## {wi, mirror, u, v, rub, from, done}
var _cloth: Node3D
var _rng := RandomNumberGenerator.new()
var _squeak_at := 0       ## msec of the last squeak: one stroke at a time, never a pile-up
var qa_hold := false           ## tests: stands in for the held left button (scripted presses don't reach is_mouse_button_pressed)


func _ready() -> void:
	add_to_group("frost")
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
		if hit.get("wi", -1) != wi or hit.mirror and _curtained(F):   # drawn curtains hide it from indoors
			return ""
		return "Hold E: wipe the frost"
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
		_update_wipe()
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

## The pane under the crosshair: {wi, u, v (up from the bottom), mirror} or {} (1.0 wipeTarget + startWipe's ray).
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
		best = {"wi": wi, "u": l.x / float(F.w) + 0.5, "v": l.y / float(F.h) + 0.5, "mirror": denom > 0.0}
	return best


func start_wipe(hit: Dictionary) -> void:
	var F: Dictionary = panes[hit.wi]
	_wipe = {"wi": hit.wi, "mirror": hit.mirror, "u": hit.u, "v": hit.v, "rub": 0.0, "from": F.level, "done": false}
	if _cloth == null:
		_cloth = Hands.clone_item("Item_clothBunch", true)
		if _cloth == null:
			_cloth = Node3D.new()   # the cloth's model is missing: wipe without it
	F.m.add_child(_cloth)
	_wipe_under(F, _wipe.u, _wipe.v)
	_place_cloth()
	_squeak_soft()   # 1.0 squeak()


func _input(e: InputEvent) -> void:
	if _wipe.is_empty():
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
	if hit.is_empty() or hit.mirror and _curtained(panes[hit.wi]):
		return false
	start_wipe(hit)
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
	var steps := maxi(1, ceili(Vector2(du * float(F.w), dv * float(F.h)).length() / (WIPE_R * 0.35)))   # a fast stroke still wipes a band
	for s in range(1, steps + 1):
		_wipe_under(F, clampf(_wipe.u + du * s / steps, 0.0, 1.0), clampf(_wipe.v + dv * s / steps, 0.0, 1.0))
	var nu := clampf(_wipe.u + du, 0.0, 1.0)
	var nv := clampf(_wipe.v + dv, 0.0, 1.0)
	_wipe.rub += Vector2((nu - _wipe.u) * float(F.w), (nv - _wipe.v) * float(F.h)).length()
	_wipe.u = nu
	_wipe.v = nv
	if _wipe.rub > 0.45:   # a cloth stroke every ~half a metre of rubbing (the real recording's squeaks: bake_wipe.mjs)
		_wipe.rub = 0.0
		_squeak_soft()
	_place_cloth()


func _squeak_soft() -> void:
	var now := Time.get_ticks_msec()
	if now - _squeak_at < 260:
		return
	_squeak_at = now
	Sfx.play("squeak", null, 0.8, randf_range(0.96, 1.06))


## The frost under the cloth comes away: clean in the middle, feathered at its edge; it stays away a good while.
func _wipe_under(F: Dictionary, u: float, v: float) -> void:
	var ri := ceili(WIPE_R / float(F.w) * N_CELLS) + 1
	var rj := ceili(WIPE_R / float(F.h) * N_CELLS) + 1
	var ci := floori(u * N_CELLS)
	var cj := floori(v * N_CELLS)
	for j in range(maxi(0, cj - rj), mini(N_CELLS - 1, cj + rj) + 1):
		for i in range(maxi(0, ci - ri), mini(N_CELLS - 1, ci + ri) + 1):
			var d := Vector2(((i + 0.5) / N_CELLS - u) * float(F.w), ((j + 0.5) / N_CELLS - v) * float(F.h)).length() / WIPE_R
			if d >= 1.0:
				continue
			var idx: int = j * N_CELLS + i
			var nf: float = F.f[idx] * clampf((d - 0.6) / 0.4, 0.0, 1.0)
			if nf < F.f[idx] - 0.001:
				F.f[idx] = nf
				F.dirty = true
			F.regrow[idx] = maxf(F.regrow[idx], 150.0 + _rng.randf() * 40.0)


## The cloth on the glass, its flat face against the pane and the bunch toward you, scrubbing in little turns.
func _place_cloth() -> void:
	var F: Dictionary = panes[_wipe.wi]
	var mirror: bool = _wipe.mirror
	_cloth.position = Vector3((float(_wipe.u) - 0.5) * float(F.w), (float(_wipe.v) - 0.5) * float(F.h), -0.014 if mirror else 0.014)
	_cloth.rotation = Vector3(0.0, PI if mirror else 0.0, sin(float(_wipe.u) * 40.0 + float(_wipe.v) * 31.0) * 0.25)


func _update_wipe() -> void:
	var F: Dictionary = panes[_wipe.wi]
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var wp: Vector3 = F.m.global_position
	if not (Usable.held() or qa_hold) or GameState.ui_open or p == null \
			or Vector2(p.global_position.x - wp.x, p.global_position.z - wp.z).length() > 2.6:
		_end_wipe()
		return
	if F.dirty:
		_draw(F)
	if not _wipe.done and float(_wipe.from) > 0.1 and float(F.level) < 0.03:
		_wipe.done = true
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
	if _cloth and _cloth.get_parent():
		_cloth.get_parent().remove_child(_cloth)
	_draw(F)
	_wipe = {}


func _learn() -> void:
	if not GameState.g.has("learned") or not GameState.g.learned is Dictionary:
		GameState.g["learned"] = {}
	GameState.g.learned["frost"] = true


func wiping() -> bool:
	return not _wipe.is_empty()
