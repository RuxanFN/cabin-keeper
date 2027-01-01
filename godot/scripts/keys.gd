extends Node
## What the player holds and presses, turned into the keys the game asks for (autoload `Keys`; docs/superpowers/specs/2026-12-28-controller-design.md).
## The game only knows its own keys (E, F, J...). A changed key is swapped for the game's on the window's signal, before any `_input`
## sees it; a controller button is sent in as the key it stands for where the player is (PAD). Poll a key with `Keys.held(KEY_X)`, never
## with Input.is_physical_key_pressed. Key caps follow by themselves (PixelUi.KeyCap); loose words go through `Keys.say`.

signal changed   ## another device, another place or another key: caps repaint

const OWN := 90   ## the device of every event sent from here, so it is never swapped twice
const ACTIONS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "interact": KEY_E, "trip": KEY_F}
const FIXED := [KEY_ESCAPE, KEY_F11, KEY_F9, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]   ## never given to anything else
const MENU_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE, KEY_TAB]   ## work menus whatever they do outside them
const LMB := -1   ## "keys" that are mouse buttons
const RMB := -2
const LT := 100   ## and pad "buttons" that are not buttons
const RT := 101
const LS := 102
const RS := 103

const A := JOY_BUTTON_A
const B := JOY_BUTTON_B
const X := JOY_BUTTON_X
const Y := JOY_BUTTON_Y
const LB := JOY_BUTTON_LEFT_SHOULDER
const RB := JOY_BUTTON_RIGHT_SHOULDER
const L3 := JOY_BUTTON_LEFT_STICK
const R3 := JOY_BUTTON_RIGHT_STICK
const UP := JOY_BUTTON_DPAD_UP
const DOWN := JOY_BUTTON_DPAD_DOWN
const LEFT := JOY_BUTTON_DPAD_LEFT
const RIGHT := JOY_BUTTON_DPAD_RIGHT
const START := JOY_BUTTON_START
const BACK := JOY_BUTTON_BACK

const ARROWS := {UP: KEY_UP, DOWN: KEY_DOWN, LEFT: KEY_LEFT, RIGHT: KEY_RIGHT}
## Where the player is -> button -> key.
const PAD := {
	"foot": {A: KEY_E, B: KEY_G, X: KEY_F, Y: KEY_SPACE, LB: KEY_Q, RB: KEY_X, L3: KEY_SHIFT, R3: KEY_C, UP: KEY_J, RIGHT: KEY_M, LEFT: KEY_B,
		DOWN: KEY_TAB, START: KEY_ESCAPE, BACK: KEY_P, RT: LMB, LT: RMB},
	"car": {A: KEY_E, B: LMB, X: KEY_F, Y: KEY_H, LB: KEY_Z, RB: KEY_C, R3: RMB, L3: KEY_G, UP: KEY_V, DOWN: KEY_Q, LEFT: KEY_R, RIGHT: KEY_L,
		START: KEY_ESCAPE, BACK: KEY_P},
	"menu": {A: KEY_ENTER, B: KEY_ESCAPE, X: KEY_TAB, LB: KEY_PAGEUP, RB: KEY_PAGEDOWN, START: KEY_ESCAPE, RT: LMB, LT: RMB,
		UP: KEY_UP, DOWN: KEY_DOWN, LEFT: KEY_LEFT, RIGHT: KEY_RIGHT},
	"record": {A: KEY_E, B: KEY_ESCAPE, LEFT: KEY_A, RIGHT: KEY_D, LB: KEY_A, RB: KEY_D, START: KEY_ESCAPE},
	"arcade": {A: KEY_SPACE, B: KEY_ESCAPE, START: KEY_ESCAPE, UP: KEY_W, DOWN: KEY_S, LEFT: KEY_A, RIGHT: KEY_D},
	"guitar": {A: KEY_SPACE, B: KEY_ESCAPE, START: KEY_ESCAPE, LB: KEY_Q, RB: KEY_E, UP: KEY_1, RIGHT: KEY_2, DOWN: KEY_3, LEFT: KEY_4,
		X: KEY_5, Y: KEY_6, RT: LMB, LT: RMB, BACK: KEY_TAB},
	"photo": {A: KEY_ENTER, B: KEY_ESCAPE, Y: KEY_H, LB: KEY_CTRL, RB: KEY_SPACE, L3: KEY_SHIFT, START: KEY_ESCAPE, BACK: KEY_P,
		UP: KEY_UP, DOWN: KEY_DOWN, LEFT: KEY_LEFT, RIGHT: KEY_RIGHT}}
const NAMES := {A: "A", B: "B", X: "X", Y: "Y", LB: "LB", RB: "RB", LT: "LT", RT: "RT", L3: "L3", R3: "R3", LS: "left stick", RS: "right stick",
	UP: "D-pad up", DOWN: "D-pad down", LEFT: "D-pad left", RIGHT: "D-pad right", START: "Menu", BACK: "View"}
const NAMES_PS := {A: "Cross", B: "Circle", X: "Square", Y: "Triangle", LB: "L1", RB: "R1", LT: "L2", RT: "R2", START: "Options", BACK: "Create"}
## The caps the game writes that are not a key's own name.
const CAPS := {"SPACE": KEY_SPACE, "Space": KEY_SPACE, "ESC": KEY_ESCAPE, "Esc": KEY_ESCAPE, "TAB": KEY_TAB, "Tab": KEY_TAB, "ENTER": KEY_ENTER,
	"Enter": KEY_ENTER, "Shift": KEY_SHIFT, "SHIFT": KEY_SHIFT, "Ctrl": KEY_CTRL, "CTRL": KEY_CTRL, "Click": LMB, "CLICK": LMB, "DRAG": LMB, "LMB": LMB, "RMB": RMB, "F11": KEY_F11}

const STICK_DEAD := 0.18
const LOOK := 1250.0   ## mouse pixels a second a stick pushed all the way is worth
const CURSOR := 900.0
const REPEAT := Vector2(0.4, 0.11)   ## s till a held arrow repeats in a menu, and between repeats
## Sound -> [weak motor, strong motor, seconds]. Only sounds of the player's own hands or car, within NEAR of the camera.
const RUMBLE := {"axe_good": [0.4, 0.7, 0.16], "axe_perfect": [0.6, 0.9, 0.2], "axe_stuck": [0.5, 0.2, 0.14], "axe_miss": [0.2, 0.3, 0.1],
	"fell_hit": [0.4, 0.8, 0.16], "fell_deep": [0.5, 1.0, 0.2], "fell_crash": [0.6, 1.0, 0.6, 15.0], "fish_nibble": [0.25, 0.0, 0.1], "fish_snap": [0.6, 0.4, 0.2],
	"crash_light": [0.3, 0.4, 0.16, 15.0], "crash_medium": [0.5, 0.7, 0.25, 15.0], "crash_hard": [0.8, 1.0, 0.45, 15.0], "dash_bump": [0.2, 0.35, 0.12],
	"purr": [0.12, 0.0, 0.5], "sled_land": [0.4, 0.7, 0.18], "ski_land": [0.4, 0.7, 0.18], "shovel_scrape": [0.15, 0.2, 0.09]}   ## a fourth number: how far off it is still felt (m)
const NEAR := 4.0

var pad := false        ## the controller was used last
var place := "foot"     ## a key of PAD
var qa_free := false    ## tests: no menu is up although the mouse is not caught (headless never catches it)
var qa_axis := {}       ## tests: axis -> value, in place of a real controller's
var last_rumble := ""   ## tests: the sound that last shook the pad
var _id := 0            ## the controller in use
var _ps := false
var _down := {}         ## pad button -> the key it went down as
var _raw_down := {}     ## real key -> the game's key it went down as
var _again := {}        ## held arrow button -> s to its next repeat
var _run := false       ## L3 runs until you stop
var _moved := false
var _pedal := false
var _warped := 0
var _listen := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Boot.is_curtain():
		set_process(false)
		return
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	for a in InputMap.get_actions():   # buttons come in as keys: Godot's own would press everything twice
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(a, e)
			elif e is InputEventKey:
				var own: InputEventKey = e.duplicate()
				own.device = OWN
				InputMap.action_add_event(a, own)
	bind_actions()
	get_window().window_input.connect(_window_input)
	get_window().focus_exited.connect(let_go)
	Input.joy_connection_changed.connect(func(id: int, on: bool):
		if not on and id == _id:
			let_go()
			_use(false))


# ---------------------------------------------------------------- changed keys

func _binds() -> Dictionary:
	var b = GameState.settings.get("keys")
	return b if b is Dictionary else {}


## The real key that does `key` now.
func real(key: int) -> int:
	return int(_binds().get(key, key))


## The game's key that the real one `key` does now.
func meant(key: int) -> int:
	var b := _binds()
	for k in b:
		if int(b[k]) == key:
			return int(k)
	return key


## Gives `key`'s job to the real key `to`. Whatever `to` did goes to the old one, so nothing is left without a key.
func bind(key: int, to: int) -> bool:
	if key in FIXED or to in FIXED or to == KEY_NONE:
		return false
	var other := meant(to)
	var was := real(key)
	var b := _binds().duplicate()
	b[key] = to
	b[other] = was if other != key else to
	for k in b.keys():
		if int(b[k]) == int(k):
			b.erase(k)
	GameState.settings["keys"] = b
	let_go()
	bind_actions()
	changed.emit()
	return true


func reset_binds() -> void:
	GameState.settings["keys"] = {}
	bind_actions()
	changed.emit()


## Each action hears its real key (Input.get_vector and the like) and the game's own key once swapped.
func bind_actions() -> void:
	for a in ACTIONS:
		InputMap.action_erase_events(a)
		for at in [[real(ACTIONS[a]), -1], [ACTIONS[a], OWN]]:
			var e := InputEventKey.new()
			e.physical_keycode = at[0]
			if at[1] >= 0:
				e.device = at[1]
			InputMap.action_add_event(a, e)


## The next real key goes to `got` instead of the game (Settings, Keys). Esc gives KEY_NONE.
func listen(got: Callable) -> void:
	_listen = got


## Is the game's key `key` down, on the keyboard or the controller?
func held(key: int) -> bool:
	if key == KEY_SHIFT and GameState.settings.get("tap_run", false) and place == "foot":
		return _run
	return Input.is_physical_key_pressed(real(key) as Key) or key in _down.values() or key == KEY_SHIFT and _run


var _tap := {}   ## setting -> [the button was down, it runs, when last asked]

## A job you hold a button for. With its "Tap to ..." setting on, one press starts it and the next stops it; a job not asked
## about for a moment is a new one, and starts stopped.
func hold_or_tap(setting: String, down: bool) -> bool:
	if not GameState.settings.get(setting, false):
		return down
	var now := Time.get_ticks_msec()
	var t: Array = _tap.get_or_add(setting, [false, false, 0])
	if now - t[2] > 300:
		t[0] = false
		t[1] = false
	if down and not t[0]:
		t[1] = not t[1]
	t[0] = down
	t[2] = now
	return t[1]


func _window_input(e: InputEvent) -> void:
	if e.device == OWN:
		return
	if e is InputEventKey:
		_real_key(e)
	elif e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 2.0 and Time.get_ticks_msec() > _warped + 150:
		_use(false)
	elif e is InputEventJoypadButton:
		_wake(e.device)
		press(e.button_index, e.pressed)


func _real_key(e: InputEventKey) -> void:
	var raw: int = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	if _listen.is_valid():
		if e.pressed and not e.echo:
			var got := _listen
			_listen = Callable()
			got.call(KEY_NONE if raw == KEY_ESCAPE else raw)
		_swap(e, KEY_NONE)
		return
	if e.pressed:
		_use(false)
	var to := meant(raw)
	if e.pressed and not e.echo:
		if _typing() or raw in MENU_KEYS and _in_menu():
			to = raw
		_raw_down[raw] = to
	else:
		to = int(_raw_down.get(raw, to))
		if not e.pressed:
			_raw_down.erase(raw)
	if to == KEY_SHIFT and e.pressed and not e.echo and GameState.settings.get("tap_run", false) and not _typing():
		_run = not _run
	if to != raw:
		_swap(e, to)


func _swap(e: InputEventKey, to: int) -> void:
	e.physical_keycode = to as Key
	e.keycode = to as Key
	e.key_label = to as Key
	e.unicode = 0
	e.device = OWN


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _in_menu() -> bool:
	return GameState.ui_open or get_tree().paused or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not qa_free


# ---------------------------------------------------------------- the controller

func _use(on: bool) -> void:
	if pad == on:
		return
	pad = on
	if not on:
		let_go()
	changed.emit()


func _wake(id: int) -> void:
	if not pad or id != _id:
		_id = id
		var n := Input.get_joy_name(id).to_lower()
		_ps = ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"].any(func(w): return w in n)
	_use(true)


## Where the player is, for PAD.
func _where() -> String:
	var t := get_tree()
	for p in t.get_nodes_in_group("photo_mode"):
		if p.on:
			return "photo"
	for p in t.get_nodes_in_group("guitar"):
		if p.playing and not t.paused:
			return "guitar"
	for p in t.get_nodes_in_group("vinyl"):
		if (p.browsing or p.deck != null and p.deck.open) and not t.paused:
			return "record"
	for p in t.get_nodes_in_group("arcade"):
		if p.playing != "" and not t.paused:
			return "arcade"
	if _in_menu():
		return "menu"
	for c in t.get_nodes_in_group("player_car"):
		if c.driving:
			return "car"
	return "foot"


func _look_round() -> void:
	var w := _where()
	if w != place:
		place = w
		if pad:
			changed.emit()


## T calls the taxi just now (taxi_home.gd).
func _taxi() -> bool:
	var car := get_tree().get_first_node_in_group("player_car")
	return car != null and TaxiCall.looked_at(car)


## A pad button (or trigger) went down or up.
func press(button: int, on: bool) -> void:
	if not on:
		if _down.has(button):
			var k: int = _down[button]
			_down.erase(button)
			_again.erase(button)
			_send(k, false)
		return
	if _down.has(button):
		return
	_look_round()
	var key: int = PAD[place].get(button, KEY_NONE)
	if place == "foot" and button == BACK and (GameState.tut_active() or _taxi()):
		key = KEY_T   # skips a step of the tutorial, held skips it all
	if key == KEY_NONE:
		return
	if key == KEY_SHIFT and place == "foot":
		_run = not _run
		return
	_down[button] = key
	if ARROWS.get(button, 0) == key:
		_again[button] = REPEAT.x
		_first_focus()
	_send(key, true)


## Arrows walk from the focused button to the next: with none focused, the first press picks one.
func _first_focus() -> void:
	var vp := get_viewport()
	if place != "menu" or vp.gui_get_focus_owner() != null:
		return
	var all := get_tree().root.find_children("*", "BaseButton", true, false)
	all.reverse()   # what was added last lies on top
	var top: Node = null
	for b: BaseButton in all:
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
			if top == null:
				top = b
			elif b.get_parent() == top.get_parent():
				top = b   # the first of its row or column
	if top:
		(top as Control).grab_focus()


func _send(key: int, on: bool, echo := false) -> void:
	if key == LMB or key == RMB:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT if key == LMB else MOUSE_BUTTON_RIGHT
		m.pressed = on
		m.position = get_window().get_mouse_position()
		m.global_position = m.position
		m.device = OWN
		Input.parse_input_event(m)   # so that Input.is_mouse_button_pressed knows too
		return
	if not echo:
		for a in ACTIONS:
			if ACTIONS[a] == key:
				if on:
					Input.action_press(a)
				else:
					Input.action_release(a)
	var e := InputEventKey.new()
	_swap(e, key)
	e.pressed = on
	e.echo = echo
	get_window().push_input(e)   # not through Input: there it would count as that real key, which may do something else now


## Everything the controller holds comes up: another device, another window.
func let_go() -> void:
	for b in _down.keys():
		press(b, false)
	_raw_down.clear()
	_again.clear()
	_run = false
	_walk(Vector2.ZERO)
	_drive(0.0, 0.0)


func _axis(a: int) -> float:
	return float(qa_axis[a]) if qa_axis.has(a) else Input.get_joy_axis(_id, a as JoyAxis)


## A stick with its dead middle taken out.
func _stick(ax: int, ay: int) -> Vector2:
	var v := Vector2(_axis(ax), _axis(ay))
	return v.normalized() * clampf((v.length() - STICK_DEAD) / (0.95 - STICK_DEAD), 0.0, 1.0)


func _process(dt: float) -> void:
	if not pad:
		for id in Input.get_connected_joypads():   # a stick or a trigger alone also takes over
			for a in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				if absf(Input.get_joy_axis(id, a)) > 0.5:
					_wake(id)
		if not pad:
			return
	_look_round()
	var l := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var r := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if l.length() < 0.2:
		_run = false
	var gas := _axis(JOY_AXIS_TRIGGER_RIGHT)
	var brake := _axis(JOY_AXIS_TRIGGER_LEFT)
	if place == "car":
		_walk(Vector2(l.x, 0.0))
		_drive(gas, brake)
	else:
		_drive(0.0, 0.0)
		press(RT, gas > (0.3 if _down.has(RT) else 0.5))
		press(LT, brake > (0.3 if _down.has(LT) else 0.5))
		_walk(l if place != "menu" and place != "record" else Vector2.ZERO)
	if place in ["menu", "record"]:
		_stick_arrows(l)
	_right(r, dt)
	for b in _again.keys():
		_again[b] -= dt
		if _again[b] <= 0.0:
			_again[b] = REPEAT.y
			_send(_down[b], true, true)


func _walk(v: Vector2) -> void:
	if v == Vector2.ZERO and not _moved:
		return
	_moved = v != Vector2.ZERO
	for d in [["right", v.x], ["left", -v.x], ["back", v.y], ["forward", -v.y]]:
		if d[1] > 0.0:
			Input.action_press(d[0], d[1])
		elif not (_pedal and d[0] in ["forward", "back"]):
			Input.action_release(d[0])


func _drive(gas: float, brake: float) -> void:
	var on := gas > 0.05 or brake > 0.05
	if not on and not _pedal:
		return
	_pedal = on
	for d in [["forward", gas], ["back", brake]]:
		if d[1] > 0.05:
			Input.action_press(d[0], d[1])
		else:
			Input.action_release(d[0])


## In menus the left stick is the arrows as well.
func _stick_arrows(v: Vector2) -> void:
	for d in [[UP, -v.y, v.x], [DOWN, v.y, v.x], [LEFT, -v.x, v.y], [RIGHT, v.x, v.y]]:
		var id: int = d[0] + 200
		var on: bool = d[1] > (0.35 if _down.has(id) else 0.6) and d[1] > absf(d[2])
		if on and not _down.has(id):
			var key: int = PAD[place].get(d[0], KEY_NONE)
			if key != KEY_NONE:
				_down[id] = key
				_again[id] = REPEAT.x
				_first_focus()
				_send(key, true)
		elif not on:
			press(id, false)


## The right stick is the mouse: it looks around and moves what a mini-game has you move; in a menu it moves the pointer.
func _right(v: Vector2, dt: float) -> void:
	if v == Vector2.ZERO:
		return
	var move := v * v.length() * dt * float(GameState.settings.get("stick", 1.0))
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := InputEventMouseMotion.new()
		m.relative = move * LOOK / float(GameState.settings.get("sens", 1.0))   # the readers multiply by the mouse's own speed
		m.screen_relative = m.relative
		m.device = OWN
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if LMB in _down.values() else 0
		Input.parse_input_event(m)
	else:
		var w := get_window()
		_warped = Time.get_ticks_msec()
		w.warp_mouse((w.get_mouse_position() + move * CURSOR * w.size.y / 720.0).clamp(Vector2.ZERO, Vector2(w.size) - Vector2.ONE))


## Sfx.play tells every sound: some are felt.
func feel(sound: String, pos) -> void:
	if not pad or not RUMBLE.has(sound) or not GameState.settings.get("rumble", true) or get_tree().paused:
		return
	var r: Array = RUMBLE[sound]
	var cam := get_viewport().get_camera_3d()
	if pos is Vector3 and cam and cam.global_position.distance_to(pos) > (r[3] if r.size() > 3 else NEAR):
		return
	last_rumble = sound
	Input.start_joy_vibration(_id, r[0], r[1], r[2])


# ---------------------------------------------------------------- what to call them

## The pad button for the game's key `key` at `at` (a key of PAD), or -1. A menu's yes is also written E.
func button(key: int, at := "") -> int:
	at = at if at != "" else place
	if key in [KEY_W, KEY_A, KEY_S, KEY_D] and at not in ["menu", "record"]:
		return RT if at == "car" and key == KEY_W else LT if at == "car" and key == KEY_S else LS
	var m: Dictionary = PAD[at]
	if at == "foot" and key == KEY_T:
		return BACK
	for b in m:
		if m[b] == key:
			return b
	return A if at == "menu" and key in [KEY_E, KEY_SPACE] or at == "record" and key == LMB else -1   # E does what you drag on the record player


## A button's name, as this controller has it printed.
func button_name(b: int) -> String:
	return NAMES_PS[b] if _ps and NAMES_PS.has(b) else String(NAMES.get(b, ""))


## The picture of a button (assets/ui/pixel/pad_*.png), "" for one written on a cap (LB, RT...).
func button_art(b: int) -> String:
	match b:
		A: return "pad_cross" if _ps else "pad_a"
		B: return "pad_circle" if _ps else "pad_b"
		X: return "pad_square" if _ps else "pad_x"
		Y: return "pad_triangle" if _ps else "pad_y"
		UP: return "pad_up"
		DOWN: return "pad_down"
		LEFT: return "pad_left"
		RIGHT: return "pad_right"
		LS: return "pad_ls"
		RS: return "pad_rs"
		START: return "pad_start"
		BACK: return "pad_back"
	return ""


## The game's key a cap's word stands for: KEY_NONE for words that are no key ("Mouse").
func from_cap(cap: String) -> int:
	return CAPS[cap] if CAPS.has(cap) else OS.find_keycode_from_string(cap) if cap.length() == 1 else KEY_NONE


## What is printed on the real key that does `key`.
func key_name(key: int) -> String:
	var k := real(key)
	if k == key and k < KEY_SPECIAL and k != KEY_SPACE:
		return OS.get_keycode_string(k)
	var there := DisplayServer.keyboard_get_keycode_from_physical(k as Key) if DisplayServer.get_name() != "headless" else KEY_NONE
	return OS.get_keycode_string(there if there != KEY_NONE else k)


## `text` with the keys and the mouse in it called what the player has in hand. `hand`: a mini-game's line, where "the mouse" is never the cat's toy.
func say(text: String, hand := false) -> String:
	for w in ["E or left click", "E or click", "click or E", "Click or E"]:   # work: both do it, the click is what is shown (Usable.cap)
		text = text.replace(w, button_name(RT) if pad else w.replace("E or ", "").replace(" or E", ""))
	var out := ""
	var at := 0
	for m in _words().search_all(text):   # "press F", "Hold E"
		var key := from_cap(m.get_string(2))
		var b := button(key, "foot") if key != KEY_W else RT
		out += text.substr(at, m.get_start(2) - at) + (button_name(b) if pad and b >= 0 else key_name(key))
		at = m.get_end(2)
	text = out + text.substr(at)
	if not pad:
		return text
	var rt := button_name(RT)
	text = text.replace("Click to sip while you drive", "Press %s to sip while you drive" % button_name(B))
	text = text.replace("wheel or right click", button_name(LT)).replace("left click", rt).replace("Left click", "Press " + rt).replace("with the mouse", "with the right stick")
	if hand:
		text = text.replace("Hold click", "Hold " + rt).replace("Click ", "Press %s " % rt).replace("click ", "press %s " % rt) \
			.replace("the mouse", "the right stick").replace("mouse ", "stick ")
	return text


var _word_re: RegEx
func _words() -> RegEx:
	if _word_re == null:
		_word_re = RegEx.create_from_string("\\b([Pp]ress|[Hh]old) ([A-Z])\\b(?! or)")
	return _word_re
