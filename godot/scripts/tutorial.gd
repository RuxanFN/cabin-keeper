class_name Tutorial
extends Node
## The tutorial (1.0 "Tutorial": updateTeaching, TUT, wishSteps, LESSONS, tutSkip, renderTutCard, tutEdgeArrow). The first
## night teaches one thing at a time on a card at the bottom centre, with a bobbing amber marker (Item_marker) over the
## spot and an arrow at the screen edge when it is off screen. Each step watches a real game action. Later nights add a
## lesson only when something new turns up, and a guest's wish is walked through once per kind. T skips one step, holding
## T skips the whole tutorial. The steps are in tutorial_steps.gd; the guide page is guide_screen.gd.
## Built by mountain_inn.gd (a child of the scene next to Guests). Saves nothing of its own: it writes `g.tutStep`,
## `g.learned`, `g.learnTries`, `g.wishTaught` like 1.0.
## shortcut: the "warm glow on the thing to use" is one amber light that rides the marker, not a per-object highlight
## (the port has no hover glow yet); the HUD meters 1.0 pulses (`meter:`) don't exist as meters, so that pulse is dropped.

const D := preload("res://data/tutorial_data.gd")
const WISH_KINDS := ["cold", "cocoa", "company", "cat", "sweet", "music"]
const FEATURES := {"notebook": "notebook.gd", "sauna": "sauna.gd", "potty": "potty.gd"}   ## lessons that wait for a system (see TutorialSteps.NEED)
const HOLD_T := 0.7   ## hold T this long: the whole tutorial

var inn: Node3D
var guests: Guests
var steps: Array
var lessons: Array
var view = null                 ## what the card shows: {head, dots, goal, hint, fresh, skip, ok, lost}
var idx := -1
var t0 := 0.0
var prog := 0.0
var last_hint := ""
var quiet := true
var praise = null               ## {until, view}
var lesson = null               ## {L, t0}
var wish = null                 ## {g, k, i, idx, t0, steps}
var snooze := {}
var lesson_next := 0.0
var reading_until := 0.0        ## Ada's note is up
var note_use: Usable
var marker: Node3D
var _t := 0.0
var _hold := -1.0
var _card: TutorialCard


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "Tutorial"


## What the tutorial put in the inn goes with it: Ada's note answers through a lambda on this node, and a Usable left behind with a freed owner
## makes every prompt scan error ("slot >= slot_max") and leaks the marker.
func _exit_tree() -> void:
	for x in [note_use, marker]:
		if is_instance_valid(x):
			x.queue_free()


func _ready() -> void:
	guests = get_parent().get_node("Guests")
	steps = TutorialSteps.tut(self)
	lessons = TutorialSteps.lessons(self)
	_card = TutorialCard.new()
	add_child(_card)
	_build_marker()
	_build_note()
	add_to_group("tutorial")
	var args := OS.get_cmdline_user_args()
	if "--tutorial-shots" in args:   # dev helper: close-ups of the card, the arrow and the guide
		var shots: Node = load("res://tools/tutorial_shots.gd").new()
		shots.dir = args[args.find("--tutorial-shots") + 1]
		add_child(shots)
	if not GameState.tut_active():
		get_tree().create_timer(4.5).timeout.connect(func(): _toast("There's a note from Ada on the mantel."))


# ---------------------------------------------------------------- what the steps ask the game

func n() -> Dictionary:
	return GameState.n


func g() -> Dictionary:
	return GameState.g


func _toast(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func outside() -> bool:
	var p := _player()
	if p == null:
		return false
	var q := inn.to_local(p.global_position)
	return Fire.outside_at(q.x, q.z)


## A new game starts at the station in town (arrival.gd): the taxi up to the inn (taxi.gd) while the keeper is far from it, else null.
func taxi() -> Taxi:
	var p := _player()
	if p == null or inn.to_local(p.global_position).length() < 70.0:
		return null
	return get_tree().get_first_node_in_group("taxi")


## Where the station's map stand is, for the marker.
func map_stand() -> Vector3:
	return inn.to_local((get_tree().get_first_node_in_group("station") as Node3D).to_global(Station.MAPS.origin + Vector3.UP * 2.1))


func reading() -> bool:
	return _t < reading_until or convo_on()


func convo_on() -> bool:
	return guests != null and guests.convo.on


func cat_node() -> Node3D:
	return get_tree().get_first_node_in_group("cat")


func cat_name() -> String:
	return str(g().get("catName", "Biscuit"))


func cat_at(dy: float) -> Vector3:
	var c := cat_node()
	return inn.to_local(c.global_position) + Vector3(0, dy, 0) if c else Vector3.ZERO


func cat_carried() -> bool:
	var c := cat_node()
	return c != null and bool(c.carried)


func stirring() -> bool:
	var c := _cooking()
	return c != null and c.stir.active()


func _cooking() -> Cooking:
	for c in inn.get_children():
		if c is Cooking:
			return c
	return null


func any_knocking() -> bool:
	return guests.guests.any(func(x): return x.state == "knocking")


## 1.0 TUT step 8 `start`: the first traveler of the tutorial night waits for the lesson, then knocks four seconds later.
func first_knock() -> void:
	for x in guests.guests:
		if x.state == "none":
			if x.knock_at == INF:
				x.knock_at = guests.now + 4.0
			return


func guest():
	for x in guests.guests:
		if x.state != "none":
			return x
	return guests.guests[0]


func guest_at(x, y := 1.95):
	return inn.to_local(x.global_position) + Vector3(0, y, 0) if x != null and x.is_inside_tree() and x.state != "none" else null


func can_sleep() -> bool:
	var f := get_tree().get_first_node_in_group("night_flow") as NightFlow
	return f != null and f.can_sleep()


func near_pond(r: float) -> bool:
	var q := inn.to_local(_player().global_position)
	return Vector2(q.x, q.z).distance_to(Pond.C) < r


func snowed_in() -> float:
	return guests.snowed_in()


func clear_frac() -> float:
	var ps = inn.get_node_or_null("PorchSnow")
	return float(ps.clear_frac) if ps else 1.0


func have(feature: String) -> bool:
	return FEATURES.has(feature) and ResourceLoader.exists("res://scripts/" + FEATURES[feature])


# ---------------------------------------------------------------- Ada's note on the mantel (1.0 interact 'note')

func _build_note() -> void:
	note_use = Usable.new()
	note_use.position = Vector3(-.75, 1.55, -2.4)
	note_use.radius = 2.4
	note_use.pick_radius = 0.7
	note_use.label = func(): return "E: read Ada's note" if _t >= reading_until else ""
	note_use.used.connect(_read_note)
	inn.add_child(note_use)


## shortcut: the lines go up as notes one after another (the conversation overlay wants a Guest); the story PR gives Ada a voice.
func _read_note(_p) -> void:
	var night := int(g().night)
	var all: Array = D.ADA_NOTES
	var lines: Array = all[all.size() - 1] if night == GameState.FINAL_NIGHT else (all[night - 1] if night < GameState.FINAL_NIGHT else all[[4, 5, 7, 8, 9, 11, 13, 14, 17][night % 9]])
	n().readNote = true
	reading_until = _t + 4.0 * lines.size()
	for i in lines.size():
		get_tree().create_timer(4.0 * i).timeout.connect(func(): _toast("Grandma Ada: " + lines[i]))


# ---------------------------------------------------------------- the marker (1.0 marker, dressMarker, tutPoint)

## The marker's amber gem. Static so the boot can compile its material early (LoadingScreen._warm_shaders).
static func make_gem() -> Node3D:
	var gem := Hands.clone_item("Item_marker")
	if gem:
		for m in gem.find_children("*", "MeshInstance3D", true, false):   # draws over everything, so it can be found through a wall
			var mi := m as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					mat = mat.duplicate()
					mat.no_depth_test = true
					mat.render_priority = 21
					mat.disable_fog = true
					mat.emission_enabled = true
					mat.emission = mat.albedo_color
					mat.emission_energy_multiplier = .22
					mi.set_surface_override_material(s, mat)
	return gem


func _build_marker() -> void:
	marker = Node3D.new()
	marker.visible = false
	inn.add_child(marker)
	var gem := make_gem()
	if gem:
		marker.add_child(gem)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gr.colors = PackedColorArray([Color(1, .77, .47, .55), Color(1, .63, .31, .16), Color(1, .59, .27, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gr
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5, .5)
	tex.fill_to = Vector2(1, .5)
	tex.width = 64
	tex.height = 64
	var glow := Sprite3D.new()
	glow.texture = tex
	glow.pixel_size = .3 / 64.0
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.no_depth_test = true
	glow.shaded = false
	glow.transparent = true
	glow.render_priority = 20
	glow.position.y = .07
	marker.add_child(glow)


## 1.0 tutPoint: the marker bobs over `at` and turns; nothing to point at hides it.
func _point(at) -> void:
	if at == null:
		marker.visible = false
		return
	marker.visible = true
	marker.position = at + Vector3(0, -.03 + sin(_t * 2.6) * .045, 0)
	marker.rotation.y = _t * 1.3
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(marker.global_position) if cam else 3.0
	marker.scale = Vector3.ONE * clampf(d * .55, 1.2, 4.0)


func _clear() -> void:
	view = null
	marker.visible = false


# ---------------------------------------------------------------- the loop (1.0 updateTeaching)

func _process(dt: float) -> void:
	_t += dt
	if _hold >= 0.0:
		_hold -= dt
		if _hold < 0.0:
			_hold = -2.0
			skip_all()
	if not (_update_tutorial() or _update_wish() or _update_lessons()):
		_clear()
	_card.show_view(view if _visible() else null, marker, get_viewport().get_camera_3d(), _t)


func _visible() -> bool:
	var f := get_tree().get_first_node_in_group("night_flow") as NightFlow
	var cab := get_tree().get_first_node_in_group("taxi") as Taxi
	return not GameState.ui_open and not convo_on() and not (cab and cab.talking()) and not (f != null and f.cine) and not bool(GameState.settings.get("hudOff", false))


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.physical_keycode == KEY_T) or e.echo or GameState.ui_open:
		return
	if e.pressed:
		if wish:
			_finish_wish(false, true)
			_toast("Tips hidden.")
		if lesson:
			g().learned[lesson.L.key] = true
			lesson = null
			GameState.save_game()
		if GameState.tut_active():
			_hold = HOLD_T
	elif _hold > 0.0:   # a tap: just this step
		_hold = -1.0
		skip_step()
	else:
		_hold = -1.0


func _call(v):
	return v.call() if v is Callable else v


## 1.0 tutSkip: the whole tutorial, the later lessons and the wish walk-throughs too ("Show me again" brings any back).
func skip_all() -> void:
	var gg := g()
	gg.tutDone = true
	gg.tutReplay = false
	for L in lessons:
		gg.learned[L.key] = true
	lesson = null
	for k in WISH_KINDS:
		gg.wishTaught[k] = true
	gg.wishTutDone = true
	wish = null
	GameState.save_game()
	for x in guests.guests:
		if x.knock_at == INF:
			x.knock_at = guests.now + 25.0
	if float(n().nextDraft) > 9999.0:
		n().nextDraft = float(n().time) + 120.0
	_toast("Tips hidden. You've got this. The pause menu has a guide.")


func skip_step() -> void:
	if praise != null or not GameState.tut_active():   # the step just finished; the next one hasn't been shown yet
		return
	g().tutStep = int(g().tutStep) + 1
	idx = -1
	GameState.save_game()


## 1.0 "Replay the tutorial" / replayTutorial().
func replay() -> void:
	var gg := g()
	gg.tutDone = false
	gg.tutStep = 0
	gg.tutReplay = true
	gg.wishTutDone = false
	gg.wishTaught = {}
	gg.learned = {}
	gg.learnTries = {}
	idx = -1
	quiet = true
	praise = null
	wish = null
	lesson = null
	GameState.save_game()


## 1.0 remindLessons(keys): forget those lessons, so their card walks you through it the next time it comes up.
func remind(keys: Array) -> void:
	var gg := g()
	for k in keys:
		if k == "wishes":
			gg.wishTaught = {}
			gg.wishTutDone = false
			continue
		gg.learned.erase(k)
		gg.learnTries.erase(k)
		snooze.erase(k)
		if TutorialSteps.LESSON_FLAGS.has(k):
			gg.learned.erase(TutorialSteps.LESSON_FLAGS[k])
	GameState.save_game()


func _update_tutorial() -> bool:
	var gg := g()
	if not GameState.tut_active():
		praise = null
		return false
	if int(gg.tutStep) >= steps.size():
		gg.tutDone = true
		gg.tutReplay = false
		GameState.save_game()
		_toast("That is the whole job. Look after the fire, and sleep once everyone is fed.")
		return false
	if praise != null:   # the finished step stays on screen a moment, ticked, with a word about what it was for
		if _t < praise.until:
			view = praise.view
			_point(null)
			return true
		praise = null
	var step: Dictionary = steps[int(gg.tutStep)]
	if idx != int(gg.tutStep):
		idx = int(gg.tutStep)
		t0 = _t
		if step.done.call() and quiet:   # done before the tutorial got here (a reload or a replay): move on quietly
			gg.tutStep = int(gg.tutStep) + 1
			idx = -1
			return _update_tutorial()
		if step.has("start"):
			step.start.call()
	var goal: String = _call(step.goal)
	if step.done.call():
		gg.tutStep = int(gg.tutStep) + 1
		GameState.save_game()
		var pr: String = _call(step.get("praise", ""))
		praise = {"until": _t + (clampf(1.5 + pr.length() * .05, 2.8, 7.0) if pr != "" else 1.1),
			"view": {"head": "First night", "dots": [int(gg.tutStep) - 1, steps.size()], "goal": goal, "hint": pr, "ok": true, "skip": true, "fresh": true}}
		view = praise.view
		return true
	var at = _call(step.get("at"))
	var hint: String = _call(step.hint)
	if hint != last_hint or idx != int(gg.tutStep):   # any progress restarts the clock on the "lost?" nudge
		last_hint = hint
		prog = _t
	var p := _player()
	var q := inn.to_local(p.global_position) if p else Vector3.ZERO
	var far: bool = at != null and Vector2(q.x - at.x, q.z - at.z).length() > 3.2
	view = {"head": "First night", "dots": [int(gg.tutStep), steps.size()], "goal": goal, "hint": hint, "fresh": _t - t0 < .6, "skip": true,
		"lost": far and _t - maxf(t0, prog) > 30.0 and not _player().seated}
	_point(at)
	quiet = false
	return true


func _seated_with_wish(x, k: String) -> bool:
	return (x.state == "sitting" or x.state == "fed") and not x.lying and x.pending().has(k)


## 1.0 updateWishTut: each kind of wish is walked through once, the first time a guest has it.
func _update_wish() -> bool:
	var gg := g()
	if GameState.tut_active():
		return false
	if wish == null:
		var found = null
		var kind := ""
		for x in guests.guests:
			if x.state in ["sitting", "fed"] and not x.lying:
				for k in x.pending():
					if k != "food" and not gg.wishTaught.get(k, false):
						found = x
						kind = k
						break
			if found:
				break
		if found == null:
			return false
		var ws := TutorialSteps.wish(self, found, kind)
		if ws.is_empty():
			gg.wishTaught[kind] = true
			return false
		var intro := []
		if not gg.wishTutDone:
			intro = [{"goal": "Guests have wishes", "hint": "Look at " + found.data.name + " to see what they hope for", "at": func(): return guest_at(found),
				"done": func(): return _looking_at(found)}]
		wish = {"g": found, "k": kind, "i": 0, "idx": -1, "t0": _t, "steps": intro + ws}
	var w = wish
	var step = w.steps[w.i] if w.i < w.steps.size() else null
	if step == null or w.g.state == "asleep" or not w.g.needs.has(w.k) or w.g.needs[w.k].failed:
		_finish_wish(false)
		return false
	if w.idx != w.i:
		w.idx = w.i
		w.t0 = _t
	if step.done.call():
		w.i += 1
		if w.i >= w.steps.size():
			_finish_wish(true)
			return false
		return true
	view = {"head": "Guest wishes", "dots": [w.i, w.steps.size()], "goal": _call(step.goal), "hint": _call(step.hint), "fresh": _t - w.t0 < .6, "skip": false}
	_point(_call(step.get("at")))
	return true


func _looking_at(x) -> bool:
	var p := _player()
	if p == null or not x.is_inside_tree() or x.state == "none":
		return false
	var cam := get_viewport().get_camera_3d()
	var to: Vector3 = x.global_position + Vector3(0, 1.0, 0) - cam.global_position
	return to.length() < 4.0 and (-cam.global_basis.z).dot(to.normalized()) > .96


## ok: granted, so that kind is taught. skip: T, so every kind counts as taught. Otherwise (the guest fell asleep) it tries
## again with the next guest.
func _finish_wish(ok: bool, skip := false) -> void:
	var gg := g()
	if skip:
		for k in WISH_KINDS:
			gg.wishTaught[k] = true
	elif ok and wish:
		gg.wishTaught[wish.k] = true
	if ok or skip:
		gg.wishTutDone = true
	GameState.save_game()
	wish = null
	if ok:
		_toast("WISH GRANTED! Look at any guest to see their wishes")


## 1.0 updateLessons: each waits until it matters, shows once, and is ticked off by doing it, or quietly after `max` seconds
## (it tries again four minutes later, and gives up after three tries).
func _update_lessons() -> bool:
	var gg := g()
	if GameState.tut_active():
		return false
	if lesson == null:
		if _t < lesson_next:
			return false
		var found = null
		for L in lessons:
			if gg.learned.get(L.key, false) or _t < float(snooze.get(L.key, 0.0)):
				continue
			var need: String = TutorialSteps.NEED.get(L.key, "")
			if need != "" and not have(need):
				continue   # its system is not ported yet
			if L.when.call():
				found = L
				break
		if found == null:
			return false
		lesson = {"L": found, "t0": _t}
	var L: Dictionary = lesson.L
	if L.done.call():
		gg.learned[L.key] = true
		GameState.save_game()
		lesson = null
		lesson_next = _t + 20.0
		return false
	if _t - float(lesson.t0) > float(L.max):   # never done: try again later, and give up after three tries
		gg.learnTries[L.key] = int(gg.learnTries.get(L.key, 0)) + 1
		if int(gg.learnTries[L.key]) >= 3:
			gg.learned[L.key] = true
		else:
			snooze[L.key] = _t + 240.0
		GameState.save_game()
		lesson = null
		lesson_next = _t + 20.0
		return false
	view = {"head": "New", "goal": _call(L.goal), "hint": _call(L.hint), "fresh": _t - float(lesson.t0) < .6, "skip": false}
	_point(_call(L.get("at")))
	return true


# ---------------------------------------------------------------- text

## Key caps in the texts: {E} becomes a small bordered cap in the pixel font (1.0 `.tc-hint kbd`).
static func rich(text: String, size := 12) -> String:
	var out := ""
	var rest := text
	while true:
		var a := rest.find("{")
		var b := rest.find("}", a)
		if a < 0 or b < 0:
			break
		out += rest.substr(0, a) + "[bgcolor=#FFF6E82E][font=%s][font_size=%d][color=#FFF6E8] %s [/color][/font_size][/font][/bgcolor]" % [UiStyle.PIXEL, size, rest.substr(a + 1, b - a - 1)]
		rest = rest.substr(b + 1)
	return out + rest
