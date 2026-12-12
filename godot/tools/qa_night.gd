extends Node
## Dev helper: `godot --path godot -- --inn --qa-night <existing dir> [--nights N] [--speed K] [--seed S]` plays whole nights
## the way a player would, unattended: it stands the keeper by a Usable that shows a prompt, aims the crosshair at it (like
## qa_pick.gd) and presses the real E key, then watches what happened. Panels and minigames that open get a few seconds of
## real input (clicks, a circling mouse, Space and E) and then Esc; the morning ledger gets its first button clicked.
## It logs: every error and warning the engine prints (with the step that caused it), a prompt whose E did nothing, a panel
## that Esc can't close, a keeper who fell out of the world, slow frames, and what the night paid. `<dir>/report.md` sums it up
## and `<dir>/*.png` are shots taken every 30 s and at every problem. Exit 1 if anything went wrong.
## Placement is by teleport (no path finding): it tests the prompts, panels and night flow, not walking. Runs on a scratch save.

const STEP_WAIT := 1.2        ## s after E before reading what changed
const MASH_T := 6.0           ## s of input a panel or minigame gets before Esc
const STUCK_T := 12.0         ## s a panel may stay open after Esc before it counts as stuck
const NIGHT_CAP := 900.0      ## real s one night may take before the bot gives up on it
const SHOT_EVERY := 30.0
const SLOW_MS := 100.0        ## a frame slower than this is logged
const SKIP := ["E: drive", "E: get out", "E: name the car", "E: open the hood", "E: look under the hood", "E: change the flat", "E: load the crate"]   ## prompts left alone: leaving for the road is not this bot's job

var dir := ""
var nights := 1
var player: Node3D
var log_lines: PackedStringArray = []
var problems := 0
var step_name := "start"
var used_count := {}          ## usable path -> E presses
var dead_count := {}          ## usable path -> presses that changed nothing
var fired := {}               ## usable path -> `used` signal seen since the last press
var labels := {}              ## usable path -> last prompt text
var slow := 0
var worst_ms := 0.0
var shots := 0
var _shot_t := 0.0
var _logger: ErrorLog
var rng := RandomNumberGenerator.new()


class ErrorLog extends Logger:
	var bot
	var mu := Mutex.new()
	var errors: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		var what := rationale if rationale != "" else code
		mu.lock()
		errors.append(["WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR", "%s (%s:%d %s)" % [what, file.get_file(), line, function]])
		mu.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array:
		mu.lock()
		var e := errors
		errors = []
		mu.unlock()
		return e


func _ready() -> void:
	if Engine.has_meta("qa_night"):   # every inn load adds one: only the first runs
		queue_free()
		return
	Engine.set_meta("qa_night", true)
	var a := OS.get_cmdline_user_args()
	dir = a[a.find("--qa-night") + 1]
	if "--nights" in a:
		nights = maxi(1, a[a.find("--nights") + 1].to_int())
	rng.seed = a[a.find("--seed") + 1].to_int() if "--seed" in a else 7
	Engine.time_scale = a[a.find("--speed") + 1].to_float() if "--speed" in a else 1.0
	_logger = ErrorLog.new()
	_logger.bot = self
	OS.add_logger(_logger)
	reparent.call_deferred(get_tree().root)   # outlive scene changes
	run.call_deferred()


var _seen := {}   ## engine error text -> times seen; repeats are counted, not logged again


func _note(kind: String, text: String) -> void:
	if kind in ["ERROR", "WARNING"]:
		var key := text.left(70)
		_seen[key] = _seen.get(key, 0) + 1
		if _seen[key] > 1:
			return
	var line := "[%7.1f s] %-8s %-28s %s" % [Time.get_ticks_msec() / 1000.0, kind, step_name.left(28), text]
	print("QA NIGHT ", line)
	log_lines.append(line)
	if kind in ["ERROR", "STUCK", "FELL", "DEAD", "CRASH"]:
		problems += 1


func _process(dt: float) -> void:
	var ms := dt / maxf(Engine.time_scale, 0.01) * 1000.0
	if ms > SLOW_MS and Time.get_ticks_msec() > 20000:
		slow += 1
		worst_ms = maxf(worst_ms, ms)
	for e in _logger.take() if _logger else []:
		_note(e[0], e[1])
	_shot_t += dt / maxf(Engine.time_scale, 0.01)


# --- input, the real way ----------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout   # real seconds, whatever the time scale


func _tap(code: Key, hold := 0.08) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		if down:
			await _secs(hold)
	await _frames(2)


func _mouse(down: bool, at := Vector2(-1, -1)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at if at.x >= 0 else get_viewport().get_visible_rect().size / 2.0
	e.global_position = e.position
	Input.parse_input_event(e)


func _move(rel: Vector2, at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = rel
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


func _click_at(p: Vector2) -> void:
	_move(Vector2.ZERO, p)
	await _frames(1)
	_mouse(true, p)
	await _frames(2)
	_mouse(false, p)
	await _frames(2)


func _snap(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	shots += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("%03d_%s.png" % [shots, name.validate_filename()]))


# --- the world ---------------------------------------------------------------------------------------------------------

func _floor_y(x: float, z: float, y0: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 2.5, z), Vector3(x, y0 - 3.0, z), 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider is RigidBody3D:
		return INF   # the car's roof or a crate is no floor: standing the keeper in a body's hull pushes them through the ground
	return hit.position.y if hit else INF


## Stands the keeper 1-1.8 m from `u` and aims at it, as qa_pick.gd does. True once the look ray picks it.
func _face(u: Usable) -> bool:
	if not (is_instance_valid(u) and is_instance_valid(player) and u.is_inside_tree()):
		return false
	var p := u.pick_point()
	for d: float in [1.2, 1.6, 1.0, 1.8]:
		for k in 8:
			var a := k * TAU / 8.0
			var x: float = u.global_position.x + cos(a) * d
			var z: float = u.global_position.z + sin(a) * d
			var fy := _floor_y(x, z, u.global_position.y)
			if fy == INF or fy > u.global_position.y + 0.3 and absf(fy - (u.global_position.y - u.pick_height)) > 1.6:
				continue
			player.global_position = Vector3(x, fy + 0.05, z)
			if player.test_move(Transform3D(Basis(), player.global_position), Vector3.ZERO):
				continue
			var eye := Vector3(x, fy + 1.62, z)
			player.rotation = Vector3(0, atan2(-(p.x - x), -(p.z - z)), 0)
			player.cam.rotation = Vector3(atan2(p.y - eye.y, Vector2(p.x - x, p.z - z).length()), 0, 0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if not (is_instance_valid(u) and is_instance_valid(player)):
				return false
			if player.global_position.distance_to(Vector3(x, fy + 0.05, z)) > 0.3:
				continue
			if player._target == u:
				return true
	return false


## What the keeper holds (cooking.gd carrying()): bowl, cup, log, dough, blanket, crate, basket, cookies.
func _held() -> String:
	var n := GameState.n
	var h := []
	for k in ["bowl", "cup", "log", "dough", "blanket", "crate", "veg", "cookies"]:
		if n.get(k):
			h.append(k)
	return ",".join(h)


## What a press could change: the prompt, the hands, the purse, the held tool, a panel, the fire and the guests' state.
func _sig(u: Usable) -> String:
	var n := GameState.n
	var gs := []
	var mgr := get_tree().root.find_child("Guests", true, false) as Guests
	for g in mgr.guests if mgr else []:
		var done := []
		for k in g.needs:
			done.append("%s%s" % [k, g.needs[k].get("done", false)])
		gs.append(g.state + ",".join(done))
	return "%s|%s|%s|%s|%s|%s|%s" % [u.label.call() if u.label.is_valid() else "", _held(), GameState.g.get("coins"),
		n.get("sel"), GameState.ui_open, player.seated, gs]


func _usables() -> Array:
	var list := []
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Usable and n.is_inside_tree() and n.label.is_valid()):
			continue
		var path := str(n.get_path())
		if dead_count.get(path, 0) >= 3:   # pressed three times for nothing: reported, left alone
			continue
		if not n.used.is_connected(_on_used.bind(path)):
			n.used.connect(_on_used.bind(path))
		var t: String = n.label.call()
		if t == "" or SKIP.any(func(s): return t.begins_with(s)):
			continue
		if t.begins_with("Your hands are full"):
			_full += 1
		if not t.begins_with("E:"):
			if not labels.has(path) and not _info.has(t):
				_note("INFO", "prompt '%s' is not an E action, not pressed" % t)
			labels[path] = t
			_info[t] = true
			continue
		var late := float(GameState.n.get("time", 0.0)) / GameState.NIGHT_LEN
		if t.contains("sleep") and (late < 0.92 if t.contains("early") else late < 0.5):
			continue   # the bed: once everyone is settled after half the night, or early only near dawn
		list.append(n)
	return list


func _on_used(_p: Node3D, path: String) -> void:
	fired[path] = true


## What a keeper does first: a guest at the door, then serving what is in hand, cooking, the fire; idle things last.
## Each recent press of the same prompt costs it, so every prompt still gets its turn. First match wins.
const WANT := [["E: let ", 100], ["E: flip the sign", 100], ["E: give", 95], ["E: tuck the quilt", 90], ["E: ladle", 85], ["E: pour", 85],
	["E: stir", 80], ["E: take out the cookies", 80], ["E: tip the basket", 70], ["E: add firewood", 70], ["E: add ", 55],
	["E: put the kettle", 50], ["E: make cookie", 45], ["E: take a quilt", 45], ["E: take a log", 40], ["E: light", 40], ["E: stack", 35],
	["E: unpack", 30], ["E: talk to", 25], ["E: take", 20], ["E: pick up", 20], ["E: sleep", 15]]
var _recent := {}
var _info := {}
var _full := 0
var _full_now := false      ## "Your hands are full" prompts seen since the hands were last emptied     ## info-only prompt texts already logged   ## usable path -> real s of its last press


func _score(u: Usable) -> float:
	var t: String = u.label.call()
	var s := 10.0
	for w in WANT:
		if t.begins_with(w[0]):
			s = w[1]
			break
	var path := str(u.get_path())
	var ago := Time.get_ticks_msec() / 1000.0 - float(_recent.get(path, -999.0))
	if _full_now and (t.begins_with("E: put") or t.begins_with("E: clip") or t.begins_with("E: give")):
		s += 80.0   # full hands: put back or hand over what is held
	if not t.begins_with("E: stir"):   # stirring wants pressing again and again
		s -= 60.0 * exp(-ago / 40.0)
	return s + rng.randf() * 8.0


func _pick(list: Array) -> Usable:
	var best: Usable = null
	var bs := -INF
	for u in list:
		var s := _score(u)
		if s > bs:
			bs = s
			best = u
	if best:
		_recent[str(best.get_path())] = Time.get_ticks_msec() / 1000.0
	return best


# --- panels and minigames ----------------------------------------------------------------------------------------------

## A panel or minigame is up: play at it for a few seconds, then Esc; if it stays, click its buttons; then call it stuck.
func _handle_ui(why: String) -> void:
	var t0 := Time.get_ticks_msec()
	var c := get_viewport().get_visible_rect().size / 2.0
	_mouse(true, c)
	if GameState.n.get("morningDone", false) or GameState.n.get("over", false):
		return   # the end of the night: run() handles the ledger
	var t := 0.0
	while t < MASH_T and GameState.ui_open:
		var p := c + Vector2(cos(t * 3.0), sin(t * 3.0)) * 120.0
		_move(Vector2(cos(t * 3.0), sin(t * 3.0)) * 12.0, p)
		if int(t * 4.0) % 6 == 0:
			_tap(KEY_SPACE, 0.03)
		await _secs(0.1)
		t += 0.1
	_mouse(false, c)
	if not GameState.ui_open:
		_note("PLAYED", "%s closed by itself after %.1f s of input" % [why, (Time.get_ticks_msec() - t0) / 1000.0])
		return
	await _snap("ui_" + step_name)
	var esc := 0.0
	while GameState.ui_open and esc < STUCK_T:
		await _tap(KEY_ESCAPE)
		await _secs(1.0)
		esc += 1.0
		if GameState.ui_open and esc >= 4.0:
			await _click_button()
	if GameState.ui_open:
		_note("STUCK", "%s: still open after Esc and its buttons (%s)" % [why, _top_ui()])
		await _snap("stuck_" + step_name)
		GameState.ui_open = false   # free the keeper so the night goes on
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_note("UI", "%s closed with Esc" % why)


func _top_ui() -> String:
	var names := []
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if cl.visible and cl.get_child_count() > 0:
			for ch in cl.get_children():
				if ch is Control and ch.visible and ch.mouse_filter != Control.MOUSE_FILTER_IGNORE:
					names.append(str(ch.name))
	return ", ".join(names.slice(0, 6))


## Clicks the first visible, enabled button on screen with a real mouse event (the morning ledger's "next night" is first).
func _click_button(prefer := "") -> bool:
	var best: BaseButton = null
	for b in get_tree().root.find_children("*", "BaseButton", true, false):
		if not (b.is_visible_in_tree() and not b.disabled and b.get_global_rect().size.x > 4):
			continue
		var txt := str(b.get("text")).to_lower()
		if prefer != "" and txt.contains(prefer):
			best = b
			break
		if best == null:
			best = b
	if best == null:
		return false
	_note("CLICK", "button '%s' (%s)" % [best.get("text"), best.get_path()])
	await _click_at(best.get_global_rect().get_center())
	await _secs(0.6)
	return true


# --- the night ---------------------------------------------------------------------------------------------------------

func run() -> void:
	await _secs(2.0)
	GameState.travel("res://scenes/mountain_inn.tscn")   # arrive the way Continue does, not in the wagon seat --inn starts in
	await _secs(8.0)
	var done := 0
	var start_coins := int(GameState.g.get("coins", 0))
	while done < nights:
		var night_no := int(GameState.g.get("night", 1))
		_note("NIGHT", "night %d starts (coins %d)" % [night_no, GameState.g.get("coins", 0)])
		var t0 := Time.get_ticks_msec()
		await _play_night()
		var real := (Time.get_ticks_msec() - t0) / 1000.0
		var w := 0.0
		while GameState.n.get("over", false) and not GameState.n.get("morningDone", false) and w < 60.0:
			await _secs(1.0)   # the cinematic into the morning
			w += 1.0
		if not GameState.n.get("morningDone", false):
			_note("STUCK", "night %d never reached the morning in %.0f real s (clock %s)" % [night_no, real, NightClock.clock_text()])
			break
		_note("MORNING", "night %d done in %.0f real s: served %s, coins %d" % [night_no, real, GameState.g.get("served"), GameState.g.get("coins", 0)])
		await _snap("morning_%d" % night_no)
		step_name = "morning ledger"
		var tries := 0
		while GameState.n.get("morningDone", false) and int(GameState.g.get("night", 1)) == night_no and tries < 6:
			await _click_button("light the fire")
			await _secs(3.0)
			tries += 1
		done += 1
		if int(GameState.g.get("night", 1)) == night_no and done < nights:
			_note("STUCK", "the morning ledger did not start night %d" % (night_no + 1))
			break
		await _secs(4.0)
	_report(done, start_coins)


func _play_night() -> void:
	var t0 := Time.get_ticks_msec()
	while not GameState.n.get("morningDone", false) and (Time.get_ticks_msec() - t0) / 1000.0 < NIGHT_CAP:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			await _secs(1.0)
			continue
		if _shot_t >= SHOT_EVERY:
			_shot_t = 0.0
			await _snap("t_%s" % NightClock.clock_text())
		if player.global_position.y < -20.0:
			_note("FELL", "keeper at %s" % player.global_position)
			player.global_position = get_tree().get_first_node_in_group("inn").to_global(Vector3(0, 1, 0)) if get_tree().get_first_node_in_group("inn") else Vector3(0, 1, 0)
			player.velocity = Vector3.ZERO
		if GameState.n.get("over", false):   # the cinematic runs into the morning
			await _secs(1.0)
			continue
		if GameState.ui_open:
			step_name = "panel open"
			await _handle_ui("a panel left open")
			continue
		_full = 0
		var cand := _usables()
		_full_now = _full >= 2
		var h := _held()
		if _full_now and (h.contains("cup") or h.contains("cookies")) and not h.contains("bowl") and rng.randf() < 0.3:   # the pot or pantry wants free hands: put down what is held, as a player would (F eats or drinks it, X puts a tool away)
			step_name = "free the hands"
			_note("DROP", "hands full (%s): F to eat or drink it, then X" % _held())
			await _tap(KEY_F)
			await _tap(KEY_X)
			await _secs(0.5)
			continue
		var u := _pick(cand)
		if u == null:
			step_name = "nothing to do"
			await _secs(1.0)
			continue
		await _press(u)


func _press(u: Usable) -> void:
	var path := str(u.get_path())
	var label: String = u.label.call()
	step_name = label
	if player.seated:   # E on a chair seats the keeper; stand before walking off
		await _tap(KEY_E)
		await _secs(0.5)
	if not await _face(u):
		used_count[path] = used_count.get(path, 0) + 1
		dead_count[path] = dead_count.get(path, 0) + 1
		if dead_count[path] == 3:
			_note("DEAD", "'%s' could not be aimed at from anywhere near (%s)" % [label, path])
		return
	var before := _sig(u)
	fired.erase(path)
	used_count[path] = used_count.get(path, 0) + 1
	await _tap(KEY_E)
	await _secs(STEP_WAIT)
	var after := _sig(u) if is_instance_valid(u) and u.is_inside_tree() else "gone"
	var got := fired.has(path)
	if GameState.n.get("over", false) or GameState.n.get("morningDone", false):
		_note("USED", "'%s' ended the night" % label)
	elif GameState.ui_open:
		_note("OPEN", "'%s' opened a panel or minigame" % label)
		await _handle_ui("'%s'" % label)
	elif before == after and not got:
		dead_count[path] = dead_count.get(path, 0) + 1
		if dead_count[path] == 3:
			_note("DEAD", "'%s' did nothing three times: E not taken (%s)" % [label, path])
	else:
		dead_count[path] = 0
		_note("USED", "'%s'%s" % [label, "" if got else " (changed state without its used signal)"])
	labels[path] = label


func _report(done: int, coins0: int) -> void:
	var errs := 0
	var warns := 0
	for l in log_lines:
		errs += int(l.contains(" ERROR "))
		warns += int(l.contains(" WARNING "))
	var r := PackedStringArray([
		"# qa_night report", "",
		"- Nights played: %d of %d" % [done, nights],
		"- Coins: %d -> %s, served %s" % [coins0, GameState.g.get("coins"), GameState.g.get("served")],
		"- Engine errors: %d, warnings: %d" % [errs, warns],
		"- Problems (errors, stuck panels, dead prompts, falls): %d" % problems,
		"- Frames over %d ms: %d (worst %.0f ms)" % [int(SLOW_MS), slow, worst_ms],
		"- Prompts pressed: %d different, %d presses" % [used_count.size(), used_count.values().reduce(func(a, b): return a + b, 0)],
		"", "## Dead prompts", ""])
	for p in dead_count:
		if dead_count[p] >= 3:
			r.append("- '%s' %s" % [labels.get(p, "?"), p])
	r.append_array(PackedStringArray(["", "## Engine messages seen more than once", ""]))
	for k in _seen:
		if _seen[k] > 1:
			r.append("- x%d %s" % [_seen[k], k])
	r.append_array(PackedStringArray(["", "## Log", "", "```"]))
	r.append_array(log_lines)
	r.append("```")
	var f := FileAccess.open(dir.path_join("report.md"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(r))
	print("QA NIGHT DONE: %d nights, %d problems, report in %s" % [done, problems, dir.path_join("report.md")])
	Engine.time_scale = 1.0
	get_tree().quit(1 if problems > 0 or done < nights else 0)
