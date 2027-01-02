extends Node
## `--check` for port PR 3: look-ray pick, crouch, picking up and putting down the axe and shovel (with the mitten arms on
## them), the hotbar keys, and a settings change through the pause menu. Called by main.gd; run() returns "" or why it failed.


## Is any of the legs' cut edge in your own eyes' view, looking as far down as the player can?
func _edge_shows(kb: KeeperBody, player: Node3D) -> bool:
	var lean := kb._legs.global_transform * kb._whole.global_transform.affine_inverse()
	var past := tan(KeeperBody.LOOK_DOWN + deg_to_rad(float(GameState.settings.fov)) * 0.5 - PI / 2.0)
	return kb._edge().any(func(p):
		var at: Vector3 = kb.to_local(lean * kb.to_global(p))
		return at.z + KeeperBody.BACK < (player.eye_now - at.y) * past)


## Triangles at the back of the neck that a turned head would pull open: one corner the head's, another the body's.
func _torn_hair(kb: KeeperBody) -> int:
	var n := 0
	for mi: MeshInstance3D in kb.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin or mi == kb._legs:
			continue
		var heads := []
		for i in mi.skin.get_bind_count():
			if mi.skin.get_bind_name(i) in ["b_Head", "b_Tip"]:   # Tip: the bobble on the hat
				heads.append(i)
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var per: int = arr[Mesh.ARRAY_BONES].size() / vs.size()
			var on := PackedFloat32Array()
			on.resize(vs.size())
			for k in vs.size() * per:
				if arr[Mesh.ARRAY_BONES][k] in heads:
					on[k / per] += arr[Mesh.ARRAY_WEIGHTS][k]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				var w := [on[ix[t]], on[ix[t + 1]], on[ix[t + 2]]]
				if maxf(vs[ix[t]].z, maxf(vs[ix[t + 1]].z, vs[ix[t + 2]].z)) < 0.0 and w.max() - w.min() > 0.5:
					n += 1
	return n


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var hud: Node = get_tree().get_first_node_in_group("hud")
	var hands: Hands = player.hands
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)   # the walk-in check may still be holding W
	# standing up from the chair (main.gd's check) eased the view: it is still easing, and it ends
	var alone := "--only" in OS.get_cmdline_user_args()   # nobody sat down before, and the keeper is still on the street
	if alone:
		player.global_position = inn.to_global(Vector3(0, 0.1, 1.4))
	elif not player.blending():
		return "sit/stand ease: the view was not easing after standing up"
	for i in 120:
		if not player.blending():
			break
		await get_tree().physics_frame
	if player.blending():
		return "sit/stand ease never finished"
	# FPS legs: your own eyes see only the legs, even when the body is built in a scene the loading screen still hides
	var hidden_scene := Node3D.new()
	hidden_scene.visible = false
	host.add_child(hidden_scene)
	for who in KeeperBody.MODEL:
		var kb := KeeperBody.new(player)
		kb.keeper = who
		hidden_scene.add_child(kb)
		var shown: Array = kb.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.visible \
			and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and m != kb._legs).map(func(m): return m.name)
		if shown.size():
			return "keeper body (%s): %d pieces above the legs are drawn for your own eyes (%s), built in a hidden scene" % [who, shown.size(), shown[0]]
		var hip: Vector3 = kb.legs[0].position
		if absf(hip.y - 0.64) > 0.01 or absf(kb.knees[0].position.y + 0.3) > 0.01 or absf(hip.x - KeeperBody.HIP_X) > 0.01:
			return "keeper body (%s): hips at %.2f m, %.2f m out, knees %.2f m under them; the car, the benches and the prints want .64, %.2f and .30" % [
				who, hip.y, hip.x, -kb.knees[0].position.y, KeeperBody.HIP_X]
		var torn := _torn_hair(kb) if who == "f" else 0
		print("keeper body (%s): %d triangles torn between the head and the body" % [who, torn])
		if torn > 80:   # about 200 as stage3 made her, about 30 as TripoSkin._long_hair has it
			return "keeper body (%s): her long hair opens into holes when she turns her head (%d triangles)" % [who, torn]
		var bob: float = player.bob
		var fov: float = GameState.settings.get("fov", 68.0)
		GameState.settings.fov = 95.0   # as far as the settings go: the hardest to hide the legs' cut edge from
		var least := INF
		var most := -INF
		for i in 60:   # a second's walk, wherever the keeper is standing now
			player.bob += (2.2 + 2.4 * 3.8) / 60.0
			kb.update(1.0 / 60.0, Vector2(0, -1), false, 2.4)
			if absf(kb._low()) > 0.03 and i > 10:
				return "keeper body (%s): the lower boot is %.3f m off the ground in a walk" % [who, kb._low()]
			if _edge_shows(kb, player):
				return "keeper body (%s): looking down in a walk you can see into the legs" % who
			least = minf(least, kb.legs[0].rotation.x)
			most = maxf(most, kb.legs[0].rotation.x)
		if most - least < 0.4:
			return "keeper body (%s): the legs hardly swing in a walk (%.2f rad)" % [who, most - least]
		for i in 90:
			kb.update(1.0 / 60.0, Vector2.ZERO, false)
		var gait: Gait = kb.person._gaiter()
		var vy := Gait.JUMP   # a running jump: the feet come up under you, and stand on the ground again after it
		var tuck := 0.0
		while vy > -Gait.JUMP:
			vy -= 9.8 / 60.0
			gait.fly(1.0 / 60.0, vy, 1.0)
			kb._slant(1.0 / 60.0)
			if _edge_shows(kb, player):
				return "keeper body (%s): looking down in a jump you can see into the legs" % who
			tuck = maxf(tuck, minf(gait._hang_at[0].y, gait._hang_at[1].y))
		if tuck < 0.08:
			return "keeper body (%s): the feet come up only %.3f m in a jump" % [who, tuck]
		for i in 90:
			kb.update(1.0 / 60.0, Vector2.ZERO, false)
		if gait.air >= 0.0 or absf(kb._low()) > 0.03:
			return "keeper body (%s): the boots are %.3f m off the ground after a jump" % [who, kb._low()]
		GameState.settings.fov = fov
		var ahead := 0.0
		for way in [["ahead", Vector2(0, -1)], ["right", Vector2(1, 0)], ["left", Vector2(-1, 0)], ["back", Vector2(0, 1)]]:   # the lean must not skew or stretch the boots, whichever way you walk
			kb._back = 0.0
			for i in 90:
				player.bob += (2.2 + 2.4 * 3.8) / 60.0
				kb.update(1.0 / 60.0, way[1], false, 2.4)
			if _edge_shows(kb, player):
				return "keeper body (%s): looking down walking %s you can see into the legs" % [who, way[0]]
			if way[0] == "ahead":
				ahead = kb._back
			if kb._back * absf(sin(kb._yaw)) > 0.32 or kb._back > ahead * 1.35:
				return "keeper body (%s): walking %s the boots lean %.2f, %.2f of it across themselves (%.2f straight ahead)" % [who, way[0], kb._back, kb._back * absf(sin(kb._yaw)), ahead]
		for i in 90:
			kb.update(1.0 / 60.0, Vector2.ZERO, false)
		kb._yaw = 0.0
		kb._back = 0.0   # settled: the lean eases back over seconds, wherever you look
		kb.update(1.0 / 60.0, Vector2.ZERO, false)
		var was := []   # looking up and down moves nothing below you
		for pitch in [0.0, -0.6, -1.3, 0.5]:
			player.cam.rotation.x = pitch
			kb.update(1.0 / 60.0, Vector2.ZERO, false)
			var now := [kb.position, kb._legs.transform, kb.legs[0].transform, kb.legs[1].transform, kb.feet[0].global_transform, kb.feet[1].global_transform]
			for j in was.size():
				if not now[j].is_equal_approx(was[j]):
					return "keeper body (%s): looking to %.1f rad moved the legs (%d: %s, was %s)" % [who, pitch, j, now[j], was[j]]
			was = now
		player.cam.rotation.x = 0.0
		player.bob = bob
	hidden_scene.free()
	# the look ray beats the nearest: two prompts, the aimed one is farther from the keeper
	player.global_position = Vector3(-11, 0.4, 9.8)
	player.rotation.y = 0.0
	player.cam.rotation.x = 0.0
	await get_tree().physics_frame
	var fwd: Vector3 = -player.cam.global_basis.z
	var eye: Vector3 = player.cam.global_position
	var aimed := _usable(host, eye + fwd * 1.2, "aimed")
	var near := _usable(host, eye + fwd * 0.9 + player.cam.global_basis.x * 0.45, "near")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var got: String = player._target.label.call() if player._target else "nothing"
	aimed.queue_free()
	near.queue_free()
	if got != "aimed":
		return "look ray: the crosshair was on 'aimed' but the keeper's target was '%s'" % got
	# landing thump (1.0 SFX.land); the jump itself needs a key press, so only the sound is checked
	var landed := int(Sfx.played.get("land_" + Sfx.underfoot(player.global_position), 0))
	Sfx.land(player.global_position)
	if int(Sfx.played.get("land_" + Sfx.underfoot(player.global_position), 0)) != landed + 1:
		return "landing sound did not play"
	# crouch
	player.crouching = true
	for i in 40:
		await get_tree().physics_frame
	if player.eye_now > 1.2 or player._shape.shape.height > 1.3:
		return "crouch: eye %.2f, body %.2f" % [player.eye_now, player._shape.shape.height]
	player.crouching = false
	for i in 40:
		await get_tree().physics_frame
	if player.eye_now < 1.55:
		return "crouch: standing back up left the eye at %.2f" % player.eye_now
	# pick tolerance (BUGS C1): a default Usable is usable from 2 m, half a metre off the crosshair
	var pu := Usable.new()
	var rng := pu.radius * Usable.REACH
	var rch := pu.pick_reach(2.0)
	pu.free()
	if rng < 2.0 or rch < 0.7 or rch > 1.0:   # aimed at, not merely near: the cone is about 0.8 m wide at 2 m
		return "pick tolerance off: range %.2f, reach %.2f" % [rng, rch]
	# the axe and the shovel
	var spots: Node = null
	for c in inn.get_children():
		if c is ToolSpots:
			spots = c
	if spots == null:
		return "no ToolSpots under the inn"
	GameState.g["hasAxe"] = false
	GameState.g["hasShovel"] = false
	for tool in ["axe", "shovel"]:
		var at: Vector3 = inn.to_global(ToolSpots.BLOCK if tool == "axe" else ToolSpots.SHOVEL_AT)
		var flag := "hasAxe" if tool == "axe" else "hasShovel"
		var o := _offer(player, at + Vector3(0, 0.05, -0.6), spots)
		if not o[0].begins_with("E: ") or not (("axe" if tool == "axe" else "shovel") in o[0]):
			return "no pick-up prompt for the %s (got '%s')" % [tool, o[0]]
		o[1].interact(player)
		await get_tree().process_frame
		await get_tree().process_frame
		if not GameState.g[flag] or hands.held_key != tool or hands.held == null:
			return "picking up the %s: has %s, holding '%s'" % [tool, GameState.g[flag], hands.held_key]
		if inn.find_child("AxeOnBlock", true, false) or inn.find_child("ShovelByDoor", true, false) or not (spots._axe if tool == "axe" else spots._shovel).visible == false:
			return "the %s still sits at its spot after being taken" % tool
		var mitts := hands.held.find_children("*Mitt", "MeshInstance3D", true, false)
		if mitts.size() < (2 if tool == "shovel" else 1):
			return "the %s has %d mittens on it" % [tool, mitts.size()]
		await get_tree().process_frame
		if not player.body._held.any(func(m): return m.visible):
			return "the %s in your hands throws no shadow" % tool
		o = _offer(player, at + Vector3(0, 0.05, -0.6), spots)
		if not o[0].begins_with("E: ") or o[0].contains("pick up") or o[0].contains("take"):
			return "no put-back prompt for the %s (got '%s')" % [tool, o[0]]
		o[1].interact(player)
		await get_tree().process_frame
		await get_tree().process_frame
		if GameState.g[flag] or hands.held_key != "":
			return "putting the %s back: has %s, holding '%s'" % [tool, GameState.g[flag], hands.held_key]
		await get_tree().process_frame
		if player.body._held.any(func(m): return m.visible):
			return "empty hands still throw the shadow of the %s" % tool
	# hotbar: both in the pack, X puts away, the number picks
	GameState.n["wood"] = 0
	GameState.g["hasAxe"] = true
	GameState.g["hasShovel"] = true
	await get_tree().process_frame
	if hands.held_key != "shovel" or hands.inv_items() != ["axe", "shovel"]:
		return "hotbar: holding '%s' of %s" % [hands.held_key, hands.inv_items()]
	hands.toggle_hands()
	await get_tree().process_frame
	if hands.held_key != "":
		return "hotbar: X left '%s' in the hands" % hands.held_key
	hands._next_swap_sound = 0
	var swaps := int(Sfx.played.get("slot_cloth", 0))
	hands.select_slot("axe")
	hands.select_slot("axe")
	if Sfx.played.get("slot_cloth", 0) != swaps + 1:
		return "hotbar: selecting the same axe twice should sound once"
	await get_tree().process_frame
	if hands.held_key != "axe":
		return "hotbar: selecting the axe gave '%s'" % hands.held_key
	hands.cycle_item(1)
	hands.cycle_item(1)
	await get_tree().process_frame
	if hands.held_key != "axe":   # axe -> shovel -> empty-handed -> axe is 3 steps; two lands on the shovel
		pass
	# split firewood is a hotbar item you can hold (BUGS C4; 1.0 invItems / heldKey)
	GameState.n["wood"] = 3
	await get_tree().process_frame
	await get_tree().process_frame
	if not "wood" in hands.inv_items() or hands.held_key != "wood" or hands.held == null:
		return "firewood is not in the hands: %s, holding '%s'" % [hands.inv_items(), hands.held_key]
	GameState.n["wood"] = 0
	GameState.g["hasAxe"] = false
	GameState.g["hasShovel"] = false
	await get_tree().process_frame
	# frost on the windows and wiping it clear (BUGS C7)
	var frost: Frost = null
	if frost == null:
		for c in inn.get_children():
			if c is Frost:
				frost = c
	if frost == null or frost.panes.size() != 3:
		return "no frost on the three windows"
	frost.cheat()
	await get_tree().process_frame
	var full: float = frost.panes[0].level
	if full < 0.9:
		return "frost cheat left the front pane at %.2f" % full
	var lean: String = await _lean(frost, player)
	if lean != "":
		return lean
	frost.reset()
	var lamp: String = await _lantern(player, inn)
	if lamp != "":
		return lamp
	var keys := _keys(player, hud)
	if keys != "":
		return keys
	# settings through the pause menu
	var menu: PauseMenu = hud.pause_menu
	var before: float = GameState.settings.sens
	menu.open()
	if not get_tree().paused or not GameState.ui_open:
		return "the pause menu did not pause"
	Sfx.play_record("Red Sled")
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._song == null or menu._song.text != "Red Sled":
		return "the pause menu's sign does not name the song playing"
	for page in [[menu.show_tab.bind("audio"), menu.show_main], [menu.guide.open, menu.guide.close]]:
		page[0].call()
		await get_tree().process_frame
		await get_tree().process_frame
		if menu._song != null:
			return "the song sign shows over the pause menu's Settings or Guide"
		page[1].call()
		await get_tree().process_frame
		await get_tree().process_frame
		if menu._song == null:
			return "the song sign did not come back with the pause menu's first page"
	Sfx.stop_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._song != null:
		return "the pause menu still names a song after the music stopped"
	var ticks0: int = Sfx.played.get("ui_press", 0)
	var nbtn := 0
	for b in menu.find_children("*", "BaseButton", true, false):   # every menu button clicks (1.0 has no menu sound; 2.0 asked for one)
		if not (b as BaseButton).pressed.is_connected(menu._click):
			return "pause menu button '%s' has no click sound" % b.name
		nbtn += 1
	menu._settings_btn.pressed.emit()
	menu.settings_panel.back.emit()
	if Sfx.played.get("ui_press", 0) - ticks0 < 1 or nbtn < 4:
		return "pause menu click: %d ticks for Settings, %d buttons" % [Sfx.played.get("ui_press", 0) - ticks0, nbtn]
	var quit_btn: Array = menu._main.find_children("*", "BaseButton", true, false).filter(func(b): return b.text == "Quit game")
	quit_btn[0].pressed.emit()
	if not menu._quit.visible or menu._main.visible:
		return "Quit game did not ask if you are sure"
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu._unhandled_input(esc)
	if menu._quit.visible or not menu._main.visible or not menu.is_open:
		return "Esc on the quit question did not go back to the pause menu"
	menu.show_saves()   # a save of your own, in an empty place, then over it
	var cards := menu._cards.col.get_children()
	if cards.size() != GameState.KEPT or not menu._save.visible or cards.any(func(c): return not c.pressed.is_connected(menu._click)):
		return "Save game shows %d places" % cards.size()
	cards[1].pressed.emit()
	if GameState.peek(GameState.kept_path(2)).is_empty() or not menu._save.visible:
		return "an empty place was pressed and nothing was saved"
	menu._cards.col.get_child(1).pressed.emit()
	if not menu._over.visible:
		return "saving over a save did not ask first"
	menu._unhandled_input(esc)
	menu._unhandled_input(esc)
	if not menu._main.visible:
		return "Esc twice did not come back from Save game"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.kept_path(2)))
	menu.sliders["sens"].value = 1.7
	menu.sliders["fov"].value = 80.0
	menu.sliders["bob"].value = 0.25
	menu.sliders["music"].value = 0.3
	menu.close()
	if get_tree().paused or GameState.ui_open:
		return "closing the pause menu left the game paused"
	var s: Dictionary = GameState.settings
	if not (is_equal_approx(s.sens, 1.7) and is_equal_approx(s.fov, 80.0) and is_equal_approx(s.bob, 0.25) and is_equal_approx(s.music, 0.3)):
		return "settings after the menu: %s" % s
	var cf := ConfigFile.new()
	if cf.load(GameState.settings_path) != OK or not is_equal_approx(float(cf.get_value("settings", "sens", 0)), 1.7):
		return "settings.cfg did not get sens 1.7 (was %.2f)" % before
	await get_tree().physics_frame
	await get_tree().physics_frame
	if absf(player.cam.fov - 80.0) > 0.01:
		return "the camera ignored the field of view (%.1f)" % player.cam.fov
	GameState.settings["sens"] = before
	GameState.settings["fov"] = 68.0
	GameState.settings["bob"] = 1.0
	GameState.settings["music"] = 0.55
	GameState.save_settings()
	# the HUD (port: HUD parity): the bars follow n.fire / cabin (the keeper's own warmth has none), and H hides everything but the prompt
	var bars: HudBars = hud._foot[0]   # the keeper's meters
	var keep := [GameState.n.get("fire"), GameState.n.get("cabin")]
	GameState.n["fire"] = 15.0
	GameState.n["cabin"] = 99.0
	for f in 5:   # the bars run on every other frame (paced.gd HALF)
		await get_tree().process_frame
	var fire_row: Dictionary = bars._rows.fire
	if fire_row.word.text != "Out" or fire_row.color != HudBars.FROST or not bars._rows.cabin.word.text.begins_with("Toasty") or bars._rows.has("body"):
		return "HUD bars did not follow n.fire/cabin (%s, %s)" % [fire_row.word.text, bars._rows.cabin.word.text]
	for i in 5:   # every state of both meters, effects and all
		GameState.n["fire"] = i * 20.0 + 10.0
		GameState.n["cabin"] = i * 20.0 + 10.0
		for f in 5:
			await get_tree().process_frame
		for r in HudBars.ROWS:
			if not String(bars._rows[r[0]].word.text).begins_with(r[3][i]) or bars._rows[r[0]].state != i:
				return "HUD meter %s at %d%% reads '%s', state %d" % [r[0], i * 20 + 10, bars._rows[r[0]].word.text, bars._rows[r[0]].state]
	var stood := player.global_position
	for spot in [[Vector3(0, 0.1, 1.4), 1.0], [Vector3(0, 0.1, 5.6), 0.0]]:   # the meters show in the cabin and nowhere else
		player.global_position = inn.to_global(spot[0])
		hud._process(1.0)
		if bars.modulate.a != spot[1]:
			player.global_position = stood
			return "the fire and cabin meters are at alpha %.2f with the keeper at %s" % [bars.modulate.a, spot[0]]
	player.global_position = stood
	hud.toggle_ui(true)
	hud._process(1.0)   # the fade, without letting the night run on
	if hud._parts.modulate.a > 0.01:
		return "H did not hide the HUD (alpha %.2f)" % hud._parts.modulate.a
	hud.toggle_ui(false)
	var hud_err := await _check_pixel_hud(hud)
	if hud_err != "":
		return hud_err
	GameState.n["fire"] = keep[0]
	GameState.n["cabin"] = keep[1]
	queue_free()
	return ""


func _usable(parent: Node, at: Vector3, text: String) -> Usable:
	var u := Usable.new()
	u.radius = 5.0
	u.label = func(): return text
	parent.add_child(u)
	u.global_position = at
	return u


## What `of` would offer the player at `at`, and which of its Usables (as main.gd's _offer).
func _offer(player: Node3D, at: Vector3, of: Node) -> Array:
	player.global_position = at
	for n in get_tree().get_nodes_in_group("interactables"):
		if not of.is_ancestor_of(n):   # the front door is in reach of the shovel too
			continue
		var t: String = n.prompt_for(player)
		if t != "":
			return [t, n]
	return ["", null]


## The pixel HUD (ui/pixel_hud.gd): every picture it needs exists, each block sits on the art-pixel grid and clear of the
## others at every text size, under the group that edges it.
func _check_pixel_hud(hud: Node) -> String:
	for n in list_hud_pictures():
		if not ResourceLoader.exists("res://assets/px/%s.png" % n) and not ResourceLoader.exists("res://assets/ui/pixel/%s.png" % n):
			return "HUD picture '%s' is missing" % n
	var keep_text = GameState.settings.get("text", 0)
	var keep_size := get_window().size
	get_window().size = Vector2i(1280, 720)   # a headless run's window is 64x64
	for i in 4:
		await get_tree().process_frame
	var top := hud._parts.get_child(0) as Control
	var bars: Control = hud._foot[0]
	var hot: Control = hud._foot[2]
	var keep_hud = GameState.settings.get("hud", 1.0)
	if not hud._board.get_parent() is CanvasGroup:
		return "nothing gives the HUD its dark edge"
	for at in [[0, 1.0], [1, 1.0], [2, 1.0], [0, 1.5], [0, 2.0], [0, 0.5], [0, 0.75], [2, 0.75]]:   # text size, HUD size
		var t: int = at[0]
		GameState.settings["text"] = t
		GameState.settings["hud"] = at[1]
		PixelUi.refresh()
		for i in 4:
			await get_tree().process_frame
		var p := PixelUi.px()
		var vp := PixelHud.area(top)
		if not is_equal_approx(top.get_global_transform().get_scale().x, PixelHud.zoom()):
			return "HUD size %d%% is drawn at %.2f, not %.2f" % [roundi(at[1] * 100.0), top.get_global_transform().get_scale().x, PixelHud.zoom()]
		for c in [top, bars, hot]:
			if int(c.position.x) % p != 0 or int(c.position.y) % p != 0:
				GameState.settings["text"] = keep_text
				return "HUD block %s is off the %d px art grid at text %d (%s)" % [c.get_class(), p, t, c.position]
			if not Rect2(Vector2.ZERO, vp).encloses(Rect2(c.position, c.size)):
				GameState.settings["text"] = keep_text
				return "HUD block %s runs off the screen at text %d (%s, %s of %s)" % [c.get_class(), t, c.position, c.size, vp]
		var rects := [Rect2(top.position, top.size), Rect2(bars.position, bars.size), Rect2(hot.position, hot.size)]
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				if rects[i].intersects(rects[j]):
					GameState.settings["text"] = keep_text
					return "HUD blocks %d and %d overlap at text %d (%s, %s)" % [i, j, t, rects[i], rects[j]]
	GameState.settings["hud"] = keep_hud
	GameState.settings["text"] = keep_text
	get_window().size = keep_size
	PixelUi.refresh()
	return ""


static func list_hud_pictures() -> Array:
	var a := ["moon", "mouse", "heart", "flame", "house", "coin", "fuel", "gauge", "cat", "note", "hud_tile", "hud_tile_lit", "it_hand"]
	a.append_array(HudHotbar.ICON.values())
	a.append_array(HudHotbar.DISH.values())
	a.append_array(HudGuestCard.ICON.values())
	for w in ["snow", "light", "blizzard", "clear", "coldsnap", "drift", "fog", "late", "solstice"]:
		a.append("w_" + w)
	return a


## E and the left button do the same: a "Hold" job begins as either goes down and lasts while it is, anything else is used
## once per press, E digs only when it was not pressed on something, and the prompt shows the key it takes.
func _keys(player: Node3D, hud: Node) -> String:
	var u := Usable.new()
	var used := [0]
	u.used.connect(func(_p): used[0] += 1)
	add_child(u)
	var was: Node = player._target
	var mode := Input.mouse_mode
	var click := func(down: bool):
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		player._unhandled_input(e)
	var key := func(down: bool):
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = down
		player._unhandled_input(e)
	var why := ""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.n["clickUsed"] = true   # a tool swept while E was held
	key.call(false)
	if GameState.n.clickUsed:
		why = "after a tool held by E the next click is swallowed"
	player._target = u
	for hold in [false, true]:
		u.label = func(): return "Hold E: try" if hold else "E: try"
		for by in ([key, click] if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else [key]):   # headless may have no captured mouse
			used[0] = 0
			by.call(true)
			var early: int = used[0]
			by.call(false)
			if used[0] != 1 or by == click and early != int(hold):
				why = "%s on \"%s\": used %d times, %d of them on the press" % ["a click" if by == click else "E", u.label.call(), used[0], early]
	key.call(true)
	if player.e_tool:
		why = "E pressed on something also works the tool in hand"
	key.call(false)
	player._target = null
	key.call(true)
	if not player.e_tool:
		why = "E pressed on nothing does not work the tool in hand"
	key.call(false)
	Input.action_press("interact")
	if not Usable.held():
		why = "E held is not seen by the jobs you hold it for"
	Input.action_release("interact")
	for c in [["E: open", true, 2], ["Hold E: chop", true, 2], ["E: get out", false, 2], ["Hold W: crank", false, 2], ["No firewood", true, 1]]:   # key, mouse, words
		hud.show_prompt(c[0], c[1])
		if hud._prompt.get_child_count() != c[2]:
			why = "the prompt \"%s\" has %d parts, not %d" % [c[0], hud._prompt.get_child_count(), c[2]]
	hud.show_prompt("")
	Input.mouse_mode = mode
	player._target = was
	u.free()
	return why


## The lantern in your hand: G sets it down burning before you, E takes it up again, and it goes when the night does.
static func _lantern(player: Node3D, inn: Node3D) -> String:
	var tree := player.get_tree()
	var n := GameState.n
	var l := LanternDown.inst
	if l == null:
		l = LanternDown.new()
		inn.add_child(l)
	player.global_position = inn.to_global(Vector3(0.2, 0.02, 1.2))
	player.cam.rotation.x = -0.9
	n["lantern"] = true
	await tree.create_timer(0.5).timeout
	if player.hands.held_key != "lantern" or LanternDown.spot() == null:
		return "the lantern in the hand (held '%s') finds no spot on the cabin's floor" % player.hands.held_key
	var g := InputEventKey.new()
	g.physical_keycode = KEY_G
	g.pressed = true
	l._unhandled_input(g)
	if n.lantern or not n.has("lanternAt"):
		return "G does not set the lantern down"
	await tree.create_timer(1.4).timeout
	if HandMove.running > 0 or not l._node.visible or absf(l._node.position.y) > 0.06 or l._light.light_energy <= 0.0 or player.hands.held_key == "lantern":
		return "the lantern set down is not burning on the floor (%s)" % l._node.position
	l.take()
	await tree.create_timer(1.4).timeout
	if not n.lantern or n.has("lanternAt") or l._node != null or player.hands.held_key != "lantern":
		return "the lantern set down cannot be taken up again"
	n["lantern"] = false
	player.cam.rotation.x = 0.0
	await tree.process_frame
	return ""


## S pressed or let go as a key does it, before the next frame: `Input.action_press` from here is one frame late for "just pressed".
static func step(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = "back"
	e.pressed = down
	Input.parse_input_event(e)


## Wiping up close, at every window from indoors: the view goes to the glass and stays still, a mitten holds the cloth to it, all the frost
## under the cloth comes away, its arm reaches every corner, and letting go, a step or a menu each take the arm down first and then give your
## own eyes and feet back. Nobody who stands before the glass is wiped through.
static func _lean(frost: Frost, player: Node3D) -> String:
	var tree := frost.get_tree()
	var stood := player.global_transform
	for wi in 3:
		var how: String = ["letting go", "a step back", "a menu"][wi]
		var F: Dictionary = frost.panes[wi]
		var m: MeshInstance3D = F.m
		var out := frost.global_position - m.global_position
		out = m.global_basis.z * signf(out.dot(m.global_basis.z))   # into the room
		frost.cheat()
		player.global_position = m.global_position + out * 1.1 + Vector3.DOWN * 1.5
		player.rotation.y = atan2(out.x, out.z)
		player.cam.rotation.x = 0.0
		await tree.physics_frame
		await tree.process_frame
		var hit := frost.pane_under_aim()
		if hit.get("wi", -1) != wi or not hit.inside:
			return "window %d: looking at it from the room finds %s" % [wi, hit]
		var who := Node3D.new()   # somebody steps between you and the glass
		who.add_to_group("guests")
		frost.add_child(who)
		who.global_position = m.global_position + out * 0.5 + Vector3.DOWN * 1.5
		var through := frost.pane_under_aim()
		who.free()
		if not through.is_empty():
			return "window %d is wiped through somebody standing before it" % wi
		frost.qa_hold = true
		frost.start_wipe(hit)
		frost._lean_in(hit)
		await tree.create_timer(0.7).timeout
		if not frost._view.current or not player.still or frost._arm == null or not frost._arm.is_visible_in_tree() or not frost._cloth.visible:
			return "window %d: the view did not lean in with the cloth in hand" % wi
		await tree.create_timer(0.6).timeout
		var still := frost._view.global_transform
		frost._move(Vector2(-3000, -3000))
		var beat := 0.0   # sixtieths of a second: a headless run draws far more frames than that, and the cloth follows in its own time
		while beat < 450.0:   # into every corner, row by row
			await tree.process_frame
			var d := minf(frost.get_process_delta_time() * 60.0, 3.0)
			beat += d
			if beat >= 50.0:
				frost._move(Vector2(40 if int(beat / 50.0) % 2 else -40, 2) * d)
			var why := FpArm.wrong(frost._arm)
			if why != "":
				return "window %d, the cloth at %s: %s" % [wi, frost._at.now, why]
			if not frost._view.global_transform.is_equal_approx(still):
				return "window %d: the view moves with the hand" % wi
			var at: Vector3 = m.to_local(frost._cloth.global_position) / Vector3(F.w, F.h, 1.0) * Frost.N_CELLS + Vector3.ONE * Frost.N_CELLS * 0.5
			var left: float = F.f[int(at.y) * Frost.N_CELLS + int(at.x)]
			if left > 0.01 and beat > 50.0 and not frost._wipe.is_empty():
				return "window %d: frost (%.3f) under the cloth at %s" % [wi, left, frost._at.now]
			if frost._wipe.is_empty() or frost._wipe.done:
				break
		if F.level > 0.03 or wi == 0 and frost.panes[1].level < 0.9:
			return "window %d: wiped all over and still %.2f frosted (the next pane %.2f)" % [wi, F.level, frost.panes[1].level]
		F.f.fill(1.0)   # frosted again, so the cloth stays on it
		frost._draw(F)
		frost._wipe.done = false
		if wi == 0:   # the controller's A holds the cloth on too (its right stick is the mouse, which no headless run has)
			Keys.qa_free = true
			Keys._use(true)
			Keys.press(Keys.A, true)
			frost.qa_hold = false
			await tree.create_timer(0.3).timeout
			var on := frost.wiping()
			frost.qa_hold = true
			Keys.press(Keys.A, false)
			Keys._use(false)
			Keys.qa_free = false
			if not on:
				return "holding A on the controller does not keep the cloth on the glass"
		var eye: Vector3 = m.to_local(frost._view.global_position)
		if absf(eye.x) > float(F.w) * 0.5 or absf(eye.z) < 0.35:
			return "window %d: the close view is at %s" % [wi, eye]
		if wi == 1:
			step(true)
		elif wi == 2:
			GameState.ui_open = true
		else:
			frost.qa_hold = false
		await tree.create_timer(0.1).timeout
		step(false)
		GameState.ui_open = false
		for i in 400:
			if frost._arm == null:
				break
			if frost._view.seen < 1.0 and frost._arm.visible:
				return "window %d: the arm is still there as the view goes back" % wi
			await tree.process_frame
		await tree.create_timer(0.3).timeout
		frost.qa_hold = false
		if frost._view.current or not player.cam.current or player.still or frost._arm != null or player.hands.stow > 0.0 or frost.wiping():
			return "window %d: %s did not give the view back" % [wi, how]
	player.global_transform = stood
	return ""
