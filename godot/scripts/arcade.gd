extends "res://scripts/shop.gd"
## Pixel Pines Arcade, on its court behind the diner (town_map.py, arcade.py; shop_arcade.tscn; Christian 2026-12-13).
## Every cabinet's screen is an ArcScreen_<id> empty in the model. Four of them play (arcade_games.gd): each game draws
## into its own SubViewport, shown on its cabinet's screen in the room (a bot plays it while nobody does) and, while you
## play, big in the middle of yours. E at a cabinet puts in a coin; A/D or the arrows, W/S and Space play; Esc leaves.
## A finished (or abandoned) game pays tickets into GameState.g.tickets, saved; the prize counter at the back (shop.gd
## kind "arcade", hud.gd) trades them for prizes kept in g.prizes. The claw machine (ClawRig): a coin, WASD steers the
## claw for CLAW_TIME, Space drops it; a plush right under it is caught most times, carried to the chute and kept.

const COST := 1                ## coins a play
const RES := Vector2i(320, 240)
const SCREEN := Vector2(0.52, 0.40)
const NEAR := 30.0             ## the screens draw while the keeper is this close (the front door is the node's origin)
const CLAW_TIME := 15.0
const CLAW_SPEED := 0.3        ## m/s, the gantry
const PLUSH_CHANCE := 0.85     ## right over a plush; less the further off
const KEYS := {"cocoa": "{A D} move", "sled": "{SPACE} hop", "pancake": "{SPACE} drop", "star": "{W A S D} fly",
	"claw": "{W A S D} move the claw · {SPACE} drop it"}

const SOUNDS := ["print", "drop"]

var cabs := {}        ## game key -> {"game": ArcadeGames.Game, "vp": SubViewport, "use": Usable}
var playing := ""     ## the game being played, "claw", or ""
var claw := {}        ## the claw's nodes and state (_claw_setup)
var claw_force := -1  ## the check: 1 always catches, 0 never, -1 by chance
var _paid := false
var _won := 0         ## tickets the last game paid
var _a_was := false
var _live := false
var _near_t := 0.0
var _ui: CanvasLayer
var _page: CenterContainer
var _sheet: PanelContainer
var _frame: PanelContainer
var _view: TextureRect
var _info: Label
var _keys: KbdLine
var _keys_text := ""


func _ready() -> void:
	add_to_group("arcade")
	super()
	for e in $Model.find_children("ArcScreen_*", "", true, false):
		_screen(e as Node3D, String(e.name).trim_prefix("ArcScreen_"))
	_claw_setup()
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:   # the town hid (world.gd): stop drawing the screens
		_live = false
		for k in cabs:
			cabs[k].vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## A screen on the cabinet's bezel: a live game, or a still from a made-up one.
func _screen(e: Node3D, id: String) -> void:
	var q := MeshInstance3D.new()
	q.name = "NoColScreen_" + id   # static_collision.gd skips NoCol meshes
	var qm := QuadMesh.new()
	qm.size = SCREEN
	q.mesh = qm
	q.position = Vector3(0, 0, 0.004)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ArcadeGames.NAMES.has(id):
		var vp := SubViewport.new()
		vp.size = RES
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE   # draw the title once, even before the keeper comes near
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		var game := ArcadeGames.make(id)
		game.fx = _beep
		vp.add_child(game)
		add_child(vp)
		m.albedo_texture = vp.get_texture()
		var u := Usable.new()
		u.name = "Play_" + id
		u.radius = 1.6
		u.pick_radius = 0.45
		u.depth = 0.5
		u.label = func() -> String: return "" if playing != "" else "E: play %s (%d coin)" % [String(ArcadeGames.NAMES[id]).capitalize(), COST]
		u.used.connect(func(_p: Node3D) -> void: play(id))
		e.add_child(u)
		cabs[id] = {"game": game, "vp": vp, "use": u}
	else:
		m.albedo_texture = ArcadeGames.attract_art(hash(id))
	q.material_override = m
	e.add_child(q)


var _headless := DisplayServer.get_name() == "headless"
var _turn := 0
var _owed := {}   ## cabinet -> s since its screen was last drawn

## The cabinets nobody plays: one screen a frame, 30 a second each with you at them and 12 from the street. All of them on every frame was over
## 1 ms, all along Main Street.
func _screens(dt: float, inp: Dictionary) -> void:
	for k in cabs:
		_owed[k] = _owed.get(k, 0.0) + dt
	var cam := get_viewport().get_camera_3d()
	var every := 1.0 / 30.0 if cam and cam.global_position.distance_squared_to(global_position) < 144.0 else 1.0 / 12.0
	_turn = (_turn + 1) % cabs.size()
	var id: String = cabs.keys()[_turn]
	if id == playing or _owed[id] < every:
		return
	cabs[id].game.tick(minf(_owed[id], 0.1), inp)
	_owed[id] = 0.0
	(cabs[id].vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.5
		var p := get_tree().get_first_node_in_group("player") as Node3D
		_live = p != null and p.global_position.distance_to(global_position) < NEAR
		for k in cabs:
			var vp: SubViewport = cabs[k].vp
			var want := SubViewport.UPDATE_ALWAYS if playing == k or _live and _headless else SubViewport.UPDATE_DISABLED   # the rest: _screens
			if not (want == SubViewport.UPDATE_DISABLED and vp.render_target_update_mode == SubViewport.UPDATE_ONCE):
				vp.render_target_update_mode = want
	if not _live and playing == "":
		return
	var inp := _input_now()
	for k in cabs:
		if playing == k or _headless:
			cabs[k].game.tick(dt, inp)   # the games not being played ignore it (their bots play)
	if not _headless:
		_screens(dt, inp)
	if playing == "claw":
		_claw_step(dt, inp)
	elif playing != "":
		var g_: ArcadeGames.Game = cabs[playing].game
		if g_.over and not _paid:
			_pay(g_)
		if g_.over and inp.a and g_.over_t > 0.6:
			_again()
		_show_info()


func _input_now() -> Dictionary:
	var k := func(a: Key, b: Key) -> float: return 1.0 if Keys.held(a) or Keys.held(b) else 0.0
	var sp := Keys.held(KEY_SPACE)
	var a := sp and not _a_was
	_a_was = sp
	return {"x": k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), "y": k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP), "a": a}


## E at a cabinet (or the claw): a coin in, and the game is yours.
func play(id: String) -> void:
	if playing != "" or not open_now():
		return
	if int(GameState.g.coins) < COST:
		_say("Not enough coins for a game.")
		return
	GameState.g.coins -= COST
	playing = id
	_paid = false
	_won = 0
	_a_was = true   # the Space still held from anything before does not count as a press
	GameState.ui_open = true
	if id == "claw":
		_claw_start()
	else:
		var g_: ArcadeGames.Game = cabs[id].game
		g_.playing = true
		g_.reset()
		cabs[id].vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_view.texture = cabs[id].vp.get_texture()
		_beep("start")
	_frame.visible = id != "claw"
	var k := maxi(1, floori(_page.get_viewport_rect().size.y * 0.67 / RES.y))   # whole screen pixels to each of the game's
	_view.custom_minimum_size = Vector2(RES * k)
	_sheet.set_meta("title", "Plush grab" if id == "claw" else String(ArcadeGames.NAMES[id]))
	_sheet.queue_redraw()
	_page.anchor_top = 0.72 if id == "claw" else 0.0   # the claw is played on the machine itself: its card keeps to the foot
	_ui.visible = true
	_show_info()


## Game over, Space: another coin, another go.
func _again() -> void:
	var id := playing
	if int(GameState.g.coins) < COST:
		return
	GameState.g.coins -= COST
	_paid = false
	_won = 0
	cabs[id].game.reset()
	_beep("start")


## Esc (or E once it's over): back to the room. A game left half way still pays what it earned.
func leave() -> void:
	if playing == "":
		return
	if playing == "claw":
		_claw_reset()
	else:
		var g_: ArcadeGames.Game = cabs[playing].game
		if not _paid:
			_pay(g_)
		g_.playing = false
		g_.reset()
	playing = ""
	_ui.visible = false
	GameState.ui_open = false


func _unhandled_input(e: InputEvent) -> void:
	if playing == "":
		return
	var done: bool = playing != "claw" and cabs[playing].game.over
	if e.is_action_pressed("ui_cancel") or (done and e.is_action_pressed("interact")):
		leave()
		get_viewport().set_input_as_handled()


func _pay(g_: ArcadeGames.Game) -> void:
	_paid = true
	_won = g_.tickets()
	if _won > 0:
		GameState.g.tickets = int(GameState.g.get("tickets", 0)) + _won
		GameState.save_game()
		Sfx.later(2.1 if g_.over else 0.05, "arc_print")   # as the count on the card ends


func _show_info() -> void:
	var tix := int(GameState.g.get("tickets", 0))
	var coins := int(GameState.g.coins)
	if playing == "":   # the claw just ended and left
		return
	if playing == "claw":
		var left := maxf(CLAW_TIME - float(claw.t), 0.0) if claw.state == "aim" else 0.0
		_info.text = ("%d s left" % ceili(left)) if claw.state == "aim" else ("Caught one!" if claw.won and claw.state != "down" and claw.state != "grab" else "...")
		_set_keys(KEYS.claw + " · {ESC} leave")
		return
	var g_: ArcadeGames.Game = cabs[playing].game
	if g_.over:
		_info.text = "+%d tickets   (%d in all, %d coins)" % [_won, tix, coins]
		_set_keys(("{SPACE} play again · " if coins >= COST else "") + "{E} or {ESC} leave")
	else:
		_info.text = "%d tickets   %d coins" % [tix, coins]
		_set_keys(String(KEYS[playing]) + " · {ESC} leave")


func _set_keys(t: String) -> void:
	if t != _keys_text:   # asked for every frame
		_keys_text = t
		_keys.set_text(t)


func _say(line: String) -> void:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr and mgr.convo and mgr.convo.start_voice("You", "", [{"you": line}]):
		return
	if mgr:
		mgr.toast(line)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 3
	_ui.visible = false
	add_child(_ui)
	_page = PixelUi.on_grid(CenterContainer.new())
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.theme = PixelUi.theme()
	_ui.add_child(_page)
	_sheet = PixelUi.panel("Pancake tower")   # the longest name: every game's sheet is as wide
	_page.add_child(_sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(265, 0), 4)   # the claw's keys on one line
	_sheet.add_child(col)
	_frame = PanelContainer.new()
	_frame.theme_type_variation = "PxPhoto"
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_view = TextureRect.new()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.add_child(_view)
	col.add_child(_frame)
	_info = PixelUi.label("", "PxText", HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_info)
	_keys = KbdLine.new()
	col.add_child(_keys)


## The cabinets' and the claw's sounds: assets/sfx/pads/arc_* (Codex's Sound generator, tools/pad_sounds).
func _beep(s: String) -> void:
	if s in SOUNDS:
		Sfx.play("arc_" + s)


# ---------------------------------------------------------------- the claw machine

func _claw_setup() -> void:
	var rig := $Model.find_child("ClawRig", true, false) as Node3D
	if rig == null:
		push_error("arcade: the model has no ClawRig")
		return
	claw = {"rig": rig, "cart": rig.find_child("NoColClawCart", true, false), "cable": rig.find_child("NoColClawCable", true, false),
		"head": rig.find_child("NoColClawHead", true, false), "plush": rig.find_child("ClawPlush", true, false), "prongs": [], "spots": [],
		"state": "idle", "t": 0.0, "won": false, "grip": 0.0}
	claw.plush.visible = false
	for pr in (claw.head as Node3D).find_children("NoColClawProng*", "", true, false):
		claw.prongs.append([pr, (pr as Node3D).basis])
	for s in rig.find_children("ClawSpot_*", "", true, false):
		claw.spots.append((s as Node3D).position)
	claw.chute = (rig.find_child("ClawChute", true, false) as Node3D).position
	claw.home = (claw.cart as Node3D).position
	claw.head_y = (claw.head as Node3D).position.y
	var u := Usable.new()
	u.name = "PlayClaw"
	u.radius = 1.7
	u.pick_radius = 0.6
	u.position = Vector3(0, 1.1, 0.45)   # the control panel, on the machine's front (rig +Z)
	u.label = func() -> String: return "" if playing != "" else "E: play the claw (%d coin)" % COST
	u.used.connect(func(_p: Node3D) -> void: play("claw"))
	rig.add_child(u)
	claw.use = u


func _claw_start() -> void:
	_claw_reset()
	claw.state = "aim"
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var rig := claw.rig as Node3D
	if p:   # stand at the machine, looking in at the claw
		p.global_position = rig.to_global(Vector3(0, 0.05, 1.0))
		p.rotation.y = rig.global_rotation.y
		if p.get("cam"):
			p.cam.rotation.x = -0.12


func _claw_reset() -> void:
	claw.state = "idle"
	claw.t = 0.0
	claw.won = false
	claw.grip = 0.0
	(claw.cart as Node3D).position = claw.home
	(claw.head as Node3D).position.y = claw.head_y
	claw.plush.visible = false
	Sfx.hold("claw", 0.0)
	_claw_pose()


## The nearest plush under the cart (rig space, across the floor) and how far off it is.
func _claw_under() -> Array:
	var c: Vector3 = (claw.cart as Node3D).position
	var best := INF
	var top := 1.05
	for s in claw.spots:
		var d := Vector2(s.x - c.x, s.z - c.z).length()
		if d < best:
			best = d
			top = s.y
	return [best, top if best < 0.12 else 1.05]


func _claw_step(dt: float, inp: Dictionary) -> void:
	var cart := claw.cart as Node3D
	var head := claw.head as Node3D
	claw.t += dt
	match claw.state:
		"aim":
			cart.position.x = clampf(cart.position.x + float(inp.x) * CLAW_SPEED * dt, -0.36, 0.36)
			cart.position.z = clampf(cart.position.z + float(inp.y) * CLAW_SPEED * dt, -0.32, 0.32)
			if inp.a or claw.t > CLAW_TIME:
				claw.state = "down"
				claw.t = 0.0
				_beep("drop")
		"down":
			var floor_y: float = float(_claw_under()[1]) + 0.08 - cart.position.y
			head.position.y = move_toward(head.position.y, floor_y, 0.45 * dt)
			if head.position.y <= floor_y + 0.001:
				claw.state = "grab"
				claw.t = 0.0
		"grab":
			claw.grip = minf(claw.t / 0.4, 1.0)
			if claw.t > 0.6:
				var u := _claw_under()
				var chance := clampf(1.0 - float(u[0]) / 0.1, 0.0, 1.0) * PLUSH_CHANCE
				claw.won = claw_force == 1 or (claw_force == -1 and randf() < chance)
				claw.plush.visible = claw.won
				claw.state = "up"
		"up":
			head.position.y = move_toward(head.position.y, claw.head_y, 0.45 * dt)
			if head.position.y >= claw.head_y - 0.001:
				claw.state = "home"
		"home":
			var to := Vector2(claw.chute.x, claw.chute.z)
			var at := Vector2(cart.position.x, cart.position.z).move_toward(to, CLAW_SPEED * dt)
			cart.position.x = at.x
			cart.position.z = at.y
			if at.distance_to(to) < 0.001:
				claw.state = "drop"
				claw.t = 0.0
		"drop":
			claw.grip = maxf(1.0 - claw.t / 0.3, 0.0)
			if claw.t > 0.3 and claw.plush.visible:
				claw.plush.visible = false
				var pz: Dictionary = GameState.g.get("prizes", {})
				pz["plush"] = int(pz.get("plush", 0)) + 1
				GameState.g.prizes = pz
				GameState.save_game()
				_beep("win")
			if claw.t > 1.4:
				var won: bool = claw.won
				leave()
				_say("Got one! A little plush for the inn." if won else "So close. The claw always lets go at the last second.")
	if playing == "claw":   # the motor hums while anything moves
		var steer: bool = claw.state == "aim" and (inp.x != 0.0 or inp.y != 0.0)
		Sfx.hold("claw", 0.5 if steer or claw.state in ["down", "up", "home"] else 0.0, 0.85 if claw.state == "down" else 1.0)
	_claw_pose()
	_show_info()


## The cable down to the head, and the prongs open (grip 0) or shut (1).
func _claw_pose() -> void:
	var head := claw.head as Node3D
	(claw.cable as Node3D).scale.y = maxf(-head.position.y - 0.03, 0.01)
	for pr in claw.prongs:
		(pr[0] as Node3D).basis = (pr[1] as Basis) * Basis(Vector3(0, 0, 1), -0.45 * float(claw.grip))


# ---------------------------------------------------------------- the --check harness (world.gd, the town checks)

## Walk in, play every cabinet (its bot at the controls) and be paid tickets, catch a plush with the claw, trade tickets
## at the prize counter, and the tickets and prizes survive a save. Puts the keeper and the run back. "" when it works.
func check(player: Node3D) -> String:
	var why := await walk_in_check(player)   # shop.gd: in through the door, the prize counter's panel
	if why != "":
		return why
	var g := GameState.g
	var keep := {"coins": g.coins, "tickets": g.get("tickets", 0), "prizes": (g.get("prizes", {}) as Dictionary).duplicate(true)}
	var at := player.global_position
	why = await _check_play(player)
	if why == "":
		why = await _check_claw(player)
	if why == "":
		why = _check_redeem(player)
	g = GameState.g
	if why == "":
		print("arcade ok: %d games and the claw played, %d tickets left after the counter, prizes %s" % [ArcadeGames.NAMES.size(), int(g.tickets), g.prizes])
	g.coins = keep.coins
	g.tickets = keep.tickets
	g.prizes = keep.prizes
	(get_tree().get_first_node_in_group("guests_mgr") as Guests).convo.end()   # its last thought, or the next part's talks can't start
	player.global_position = at
	return why


func _check_play(player: Node3D) -> String:
	for s in SOUNDS:
		if int(Sfx.index.get("arc_" + s, 0)) == 0:
			return "arcade: no sound arc_%s" % s
	GameState.g.coins = 20
	GameState.g.tickets = 0
	for id in ArcadeGames.NAMES:
		if cabs.has(id) and cabs[id].game._tex("logo") == null:
			return "arcade: %s has no art (tools/bake_arcade_art.py)" % id
		if not cabs.has(id):
			return "arcade: no %s cabinet (ArcScreen_%s)" % [id, id]
		var u: Usable = cabs[id].use
		player.global_position = Vector3(0, global_position.y + 0.4, 0) + (u.global_position + u.global_basis.z * 0.8) * Vector3(1, 0, 1)
		await get_tree().physics_frame
		if u.prompt_for(player, Usable.REACH) == "":
			return "arcade: standing at %s, E offered nothing" % id
		var before := int(GameState.g.tickets)
		u.interact(player)
		if playing != id or not GameState.ui_open:
			return "arcade: E at %s did not start it" % id
		var game: ArcadeGames.Game = cabs[id].game
		for _k in 60 * 40:   # forty seconds of play, the bot at the controls
			game.tick(1.0 / 60.0, game._bot())
			if game.over:
				break
		game.end()
		await get_tree().process_frame
		await get_tree().process_frame
		if int(GameState.g.tickets) <= before:
			return "arcade: a game of %s (score %d) paid no tickets" % [id, game.score]
		leave()
		if GameState.ui_open or playing != "":
			return "arcade: leaving %s left the game up" % id
	return ""


func _check_claw(player: Node3D) -> String:
	if claw.is_empty():
		return "arcade: no claw machine"
	player.global_position = (claw.use as Usable).global_position + Vector3(0, -0.6, 0) + (claw.rig as Node3D).global_basis.z * 0.6
	await get_tree().physics_frame
	if (claw.use as Usable).prompt_for(player, Usable.REACH) == "":
		return "arcade: E offered nothing at the claw"
	var plush0 := int((GameState.g.get("prizes", {}) as Dictionary).get("plush", 0))
	claw_force = 1
	play("claw")
	if playing != "claw":
		claw_force = -1
		return "arcade: E did not start the claw"
	var s0: Vector3 = claw.spots[0]
	for s in claw.spots:   # the plush nearest the middle: the cart reaches it
		if Vector2(s.x, s.z).length() < Vector2(s0.x, s0.z).length():
			s0 = s
	for k in 60 * 10:   # steer over a plush, drop, and let it finish
		var c: Vector3 = (claw.cart as Node3D).position
		var to := Vector2(s0.x - c.x, s0.z - c.z)
		var near := to.length() < 0.01
		_claw_step(1.0 / 60.0, {"x": clampf(to.x * 40.0, -1, 1), "y": clampf(to.y * 40.0, -1, 1), "a": near and claw.state == "aim"})
		if playing == "":
			break
	claw_force = -1
	var plush1 := int((GameState.g.get("prizes", {}) as Dictionary).get("plush", 0))
	if playing != "":
		var st: String = claw.state
		leave()
		return "arcade: the claw never finished (stuck in %s)" % st
	if plush1 != plush0 + 1:
		return "arcade: the claw caught a plush but it was not kept (%d -> %d)" % [plush0, plush1]
	return ""


func _check_redeem(player: Node3D) -> String:
	var hud := get_tree().get_first_node_in_group("hud")
	player.global_position = to_global(counter) + Vector3(0, 0.3, 0)
	interact(player)
	if hud == null or not hud._shop.visible:
		return "arcade: E at the prize counter opened no panel"
	var it: Dictionary = STOCK.arcade[0]
	var t0 := int(GameState.g.tickets)
	if t0 < int(it.tickets):
		hud.close_shop()
		return "arcade: only %d tickets after four games, the %s costs %d" % [t0, it.name, it.tickets]
	var n0 := int((GameState.g.prizes as Dictionary).get(it.id, 0))
	hud._buy("Arcade", it)
	hud.close_shop()
	if int(GameState.g.tickets) != t0 - int(it.tickets) or int(GameState.g.prizes.get(it.id, 0)) != n0 + 1:
		return "arcade: trading %d tickets for a %s left %d tickets, %s" % [it.tickets, it.name, GameState.g.tickets, GameState.g.prizes]
	var t1 := int(GameState.g.tickets)
	var pz := (GameState.g.prizes as Dictionary).duplicate(true)
	GameState.save_game()
	GameState.load_game()
	if int(GameState.g.tickets) != t1 or pz.keys().any(func(k): return int(GameState.g.prizes.get(k, -1)) != int(pz[k])):   # JSON reads the counts back as floats
		return "arcade: tickets and prizes did not come back from the save (%s, %s)" % [GameState.g.tickets, GameState.g.prizes]
	return ""
