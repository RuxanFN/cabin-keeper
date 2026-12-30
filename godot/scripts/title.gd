extends Node3D
## The title screen (1.0's #titleScreen): the inn in the snow with the camera drifting slowly in front of it, the
## Biscuit logo, menu music, and New game / Continue / Saves / Settings / Credits / Quit.
## New game asks who keeps the inn (two photos, granddaughter or grandson: it decides the body and hands you see), replaces the save
## and goes on to the opening on the train (arrival.gd). Continue loads it. Both go on to the mountain inn.
## `-- --title --check` plays the splash, then this, then presses New game, watches some of the opening, skips the rest and passes once the inn is up.
## `-- --title --shot <png>` saves a screenshot of the title and quits.

const INN_SCENE := "res://scenes/mountain_inn.tscn"
const YARD := preload("res://assets/models/inn_yard.glb")
const INN := preload("res://scenes/inn.tscn")
const CREAM := Color("#FFF6E8")
const AMBER := Color("#F2C14E")
const INK := Color(0.18, 0.12, 0.1, 0.95)

var _args := OS.get_cmdline_user_args()
var _check := "--check" in OS.get_cmdline_user_args()
var _t := 0.0
var _cam: Camera3D
var _ui: Control
var _views := {}
var _slots: VBoxContainer
var _gap: Control      ## between the logo and the view
var _confirm_text: Label
var _view := "main"
var _music: AudioStreamPlayer
var _songs: Array = Sfx.RECORDS.keys()   ## the menu's music: the whole soundtrack in order, round and round
var _track := -1
var _song: SongSign    ## what is playing, shown as each song starts
var _song_shown := false   ## for the song playing now
var _edge := Vector2(24, 12)   ## the logo's left and top, art pixels
var _keeper := "f"
var _saved := false
var _busy := false
var _fade: ColorRect
var settings_panel: SettingsPanel
var _start_btn: MenuWord
var _new_btn: Button
var _settings_btn: Button
var _menu: Array[MenuWord] = []
var _ver: Label
var _logo: BiscuitLogo   ## over the menu, on the main view only
var _col: VBoxContainer
var _family: CenterContainer   ## the credits' photo
var _going := false   ## Continue pressed: the camera eases toward the door instead of drifting
var far := 0.0        ## how far back the camera still is, flying in out of the splash's snow globe; 0: at the drift (splash.gd)
var _drone: Node      ## title_drone.gd, once there is more than the inn to show
var weather := ""     ## the title's weather this time: "" (steady snow), "blizzard" or "clear" (northern lights)

const CREDITS := [   ## picture, what, who
	["lantern", "Engine", "Godot Engine, MIT license\n(c) the Godot Engine contributors"],
	["letter", "Fonts", "Silkscreen by Jason Kottke\nSIL Open Font License"],
	["axe", "Models", "Built in Blender"],
]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.ui_open = true
	Sfx.silence()   # back from a game: its music and ambience must not play under the menu
	_saved = GameState.load_game()
	_build_world()
	Boot.pump()
	_build_ui()
	Boot.pump()
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_apply_volume()
	_music.finished.connect(_next_song)
	_next_song()
	_fade = ColorRect.new()   # the scene comes up out of the dark, like 1.0
	_fade.color = Color(0.04, 0.06, 0.1, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
	Boot.start_curtain(true)   # back from a game: the last one ended when that began
	if DisplayServer.get_name() != "headless" and Boot.curtain == null:   # (its renderer crashes when two threads make meshes at once)
		get_tree().create_timer(1.0).timeout.connect(func(): load("res://scripts/loading_train.gd").warm())
	get_tree().create_timer(1.3).timeout.connect(GameState.load_ahead)   # the fade is over
	if _check:
		for heavy in ["world", "driveway", "wake", "crystal_mine", "cooking", "cheats"]:
			if ResourceLoader.has_cached("res://scripts/%s.gd" % heavy):
				push_error("CHECK FAILED: something the title uses names %s.gd, which compiles most of the game before the menu (boot.gd)" % heavy)
				get_tree().quit(1)
				return
		load("res://scripts/loading_view.gd")   # what the curtain's process loads: none of the zones' heavy models with it (road_models.gd)
		if ResourceLoader.has_cached("res://assets/models/village_cliffs.glb"):
			push_error("CHECK FAILED: the loading screen's scripts bring in the road's models, which cost the card 2 GB (road_models.gd)")
			get_tree().quit(1)
			return
		Engine.time_scale = 4.0
		_run_check.call_deferred()
	elif "--ui-shots" in _args:   # UI parity pass: tools/ui_ref.mjs's title shots
		_ui_shots.call_deferred(_args[_args.find("--ui-shots") + 1])
	elif "--autocontinue" in _args:   # dev: Continue by itself, to test the real launch path (back the save up first)
		get_tree().create_timer(1.5).timeout.connect(_on_start)
	if "--shot" in _args and not _check:
		_shoot.call_deferred(_args[_args.find("--shot") + 1])


## The inn from the yard model, the cabin, pines, dusk sky, a drifting camera and a little snow.
func _build_world() -> void:
	var we := WorldEnvironment.new()   # NightSky (added below) gives it 1.0's sky, light, tonemap and fog
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # as the inn scene (PERF.md): 2 cascades to 45 m, the title drew 8,000 calls at 40 fps
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	add_child(YARD.instantiate())
	Boot.pump()   # the splash moves on between the pieces (boot.gd)
	var inn := INN.instantiate()
	Boot.pump()
	inn.outside_only = true
	inn.prebuilt = true   # no colliders: nobody walks on the title, and building them held the splash up
	add_child(inn)
	Boot.pump()
	var use := inn.get_node_or_null("Use")
	if use and use.has_method("set_lit"):
		use.set_lit(true)   # a lit hearth: the windows glow
	inn.name = "Inn"
	for part in [Chopping, YardFence, Forest, OutsideProps, Drifts, PorchSnow, Snowfall]:   # the yard as the inn scene builds it
		Boot.pump()
		inn.add_child(part.new())
	ChimneySmoke.chimney(inn)
	NightClock.hold = 21.5   # 1.0 skyHour() on the title
	_pick_weather()
	var ns := NightSky.new()
	ns.on_title = true
	add_child(ns)
	we.environment.tonemap_exposure = 1.35   # brighter than play: moonlit snow reads behind the menu
	add_child(SnowLook.new())
	var tune := PerfTune.new()
	tune.batching = false   # the menu is quick enough, and merging would make it stutter
	add_child(tune)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it moves every frame, not every physics tick
	add_child(_cam)
	_cam.make_current()
	_drift(0.0)
	# the Snowfall node added to the inn above is 1.0's snow; the spike's square billboard flakes drew screen-sized squares when one drifted past the camera


## A different night each time the menu opens: steady snow, a blizzard, or a clear night with the northern lights.
## `--weather <name>` picks one for shots. GameState.n is rebuilt before any night starts, so this never leaks into play.
func _pick_weather() -> void:
	var i := _args.find("--weather")
	weather = _args[i + 1] if i >= 0 and i + 1 < _args.size() else ["", "", "blizzard", "clear"].pick_random()
	if weather == "steady":
		weather = ""
	GameState.n.event = weather
	NightSky.cloud_hold = 0.0 if weather == "clear" else -1.0


## A slow drift in front of the cabin, between the pines beside the gate, aimed left of it so the cabin sits right of the menu.
const LOOK := Vector3(-4.5, 4.2, 0.0)
func _drift(t: float) -> void:
	_cam.global_position = Vector3(3.8 + sin(t) * 1.6, 3.3 + sin(t * 0.7) * 0.25, 16.6 - sin(t * 1.3) * 0.9)
	_cam.look_at(LOOK, Vector3.UP)
	_cam.fov = 52.0


## Flying in from the splash: straight on toward the cabin, slowing down into the drift (splash.gd).
func _fly_in() -> void:
	_cam.global_position += Vector3(0.0, 1.5, 13.0) * far
	_cam.look_at(LOOK, Vector3.UP)
	_cam.fov = 52.0 + 10.0 * far


## The road and the town have been read (GameState.load_ahead). Headless reads them here (world.gd), and only for the check.
func _loaded() -> bool:
	if DisplayServer.get_name() == "headless":
		return _check
	return GameState.ahead


## The game is loading over this (loading_screen.gd).
func leave() -> void:
	if _drone:
		_drone.leave()


func _start_drone() -> void:
	var dark := ColorRect.new()   # the dip between two shots, under the menu
	dark.color = Color(0.02, 0.03, 0.06, 0.0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(dark)
	_ui.move_child(dark, 0)
	_drone = load("res://scripts/title_drone.gd").new(self, _cam, dark)
	add_child(_drone)
	if "--drone-shots" in _args:
		_drone.shoot(_args[_args.find("--drone-shots") + 1])


func _exit_tree() -> void:
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0


func _process(dt: float) -> void:
	_t += minf(dt, 0.034) * 0.07   # no jump after a slow frame, while the road and town come in (title_drone.gd)
	if _drone == null and far <= 0.0 and not _busy and _ui.visible and _loaded():
		_start_drone()
	if not _going and (_drone == null or _drone.at == 0):
		_drift(_t)
		if far > 0.0:
			_fly_in()
	if not _song_shown and far <= 0.0 and _ui.visible and _music.playing and _music.volume_db > -80.0 and not _busy:   # the splash has landed, and there is music to hear
		_song_shown = true
		if is_instance_valid(_song):
			_song.queue_free()
		_song = SongSign.new(_songs[_track])
		_song.margin = _edge
		_song.visible = _view == "main"
		_ui.add_child(_song)
		_ui.move_child(_song, _col.get_index())   # a page opens over it


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = PixelUi.theme()
	layer.add_child(_ui)
	Boot.pump()
	var u := UiStyle.u()
	var vp := DisplayServer.window_get_size()
	# `.title` background: radial-gradient(ellipse 70% 90% at 0% 60%, rgba(14,9,7,.74), rgba(14,9,7,.26) 55%, transparent 75%), then a
	# linear-gradient(180deg, transparent 55%, rgba(11,8,10,.55))
	var shade := UiStyle.wash(Vector2(0.0, 0.6), Vector2(0.7, 0.9), Color(0.055, 0.035, 0.027, 0.74), Color(0.055, 0.035, 0.027, 0.26), Color(0.055, 0.035, 0.027, 0.0), 0.55, 0.75 / 0.55 * 0.55)
	var sm := shade.material as ShaderMaterial
	sm.set_shader_parameter("s2", 0.75 / 1.0)   # the last stop is at 75% of the radius, then clear
	sm.set_shader_parameter("lin_from", 0.55)
	_ui.add_child(shade)
	var col := VBoxContainer.new()   # placed by _fit_column
	col.add_theme_constant_override("separation", 0)
	_ui.add_child(col)
	_col = col
	_logo = BiscuitLogo.new()
	col.add_child(_logo)
	Boot.pump()
	_gap = Control.new()
	col.add_child(_gap)
	# main
	var main := _view_box(col, "main")
	PixelUi.fit(main, Vector2.ZERO, 0)   # the words keep their own distance (MenuWord.step)
	for e in [["Continue", _on_start], ["New game", _on_new], ["Saves", _on_saves], ["Settings", func(): _show("settings", "settings")], ["Credits", _on_credits], ["Quit", func(): _show("quit", "")]]:
		var b := MenuWord.new(e[0])
		_menu.append(b)
		b.pressed.connect(func():
			if not _busy:
				match b.text:
					"Continue": Sfx.play("ui_wood")
					"New game": Sfx.play("ui_no" if _saved else "ui_book")
					"Settings": Sfx.play("ui_press")
					_: Sfx.play("ui_card")
				e[1].call())
		main.add_child(b)
		Boot.pump()
		match e[0]:
			"Continue":
				_start_btn = b
			"New game":
				_new_btn = b
			"Settings":
				_settings_btn = b
	_refresh_main()
	# confirm
	var confirm := _paper_box(col, "confirm", "Start a new game?")
	_confirm_text = _words(confirm, "")
	confirm.add_child(PixelUi.gap(4))
	var pair := _pair(confirm)
	_button(pair, "Keep my save", func(): _show("main", "start"))
	_button(pair, "Start over", _ask_keeper)
	# quit
	var quit := _paper_box(col, "quit", "")
	_words(quit, "Are you sure you want to quit?")
	quit.add_child(PixelUi.gap(4))
	_button(quit, "Quit", func(): get_tree().quit())
	# keeper
	var keeper := _paper_box(col, "keeper", "Who keeps the inn?")
	_words(keeper, "Grandma Ada left her cabin to her grandchild. That's you.")
	keeper.add_child(PixelUi.gap(2))
	var kp := _pair(keeper)
	for k in ["f", "m"]:   # no names: you pick the face (Kevin 2026-12-12)
		Boot.pump()
		kp.add_child(_keeper_pick(k))
	keeper.add_child(PixelUi.gap(3))
	_button(keeper, "Back", func(): _show("main", "start"))
	# saves
	var saves := _paper_box(col, "saves", "Saves")
	_slots = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 4)   # the slot rows, rebuilt by _on_saves
	saves.add_child(_slots)
	saves.add_child(PixelUi.gap(4))
	_button(saves, "Back", func(): _show("main", "start"))
	# credits
	var credits := _paper_box(col, "credits", "Credits")
	var page := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 12) as HBoxContainer   # a photo, and who made what beside it
	credits.add_child(page)
	_family = CenterContainer.new()   # the photo is taken the first time the page opens (_on_credits)
	page.add_child(_family)
	var who := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 5) as VBoxContainer
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(who)
	var names := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
	names.add_child(PixelUi.label("Made with love by", "PxHead"))
	names.add_child(PixelUi.label("Kevin & Christian", "PxBig"))
	who.add_child(names)
	who.add_child(PixelUi.stitches())
	for c in CREDITS:
		var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 7) as HBoxContainer
		var pic := PixelUi.icon_rect(c[0])
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pic)
		var words := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
		words.add_child(PixelUi.label(c[1], "PxText"))
		words.add_child(PixelUi.label(c[2], "PxBody"))   # all of this page in the pixel font (Kevin, 2026-12-24)
		row.add_child(words)
		who.add_child(row)
	credits.add_child(PixelUi.gap(1))
	var bye := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 5) as HBoxContainer
	bye.alignment = BoxContainer.ALIGNMENT_CENTER
	bye.add_child(PixelUi.icon_rect("cocoa"))
	bye.add_child(PixelUi.label("Thank you for playing. Stay warm.", "PxText"))
	credits.add_child(bye)
	credits.add_child(PixelUi.gap(1))
	_button(credits, "Back", func(): _show("main", "start"))
	# settings
	var set := _paper_box(col, "settings", "Settings")
	Boot.pump()
	settings_panel = SettingsPanel.new()
	Boot.pump()
	settings_panel.back.connect(func():
		GameState.save_settings()
		_show("main", "settings"))
	settings_panel.settings_changed.connect(func(_k): _apply_volume())
	set.add_child(settings_panel)
	Boot.pump()
	_build_footer()
	_show("main", "start")
	get_tree().root.size_changed.connect(_fit_column)
	col.minimum_size_changed.connect(_fit_column)   # a settings tab or a bigger text size changes the view's height
	_fade_in(main)


## Two buttons side by side.
func _pair(parent: Control) -> HBoxContainer:
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(h)
	return h


func _view_box(parent: Control, name: String) -> VBoxContainer:
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	v.visible = false
	parent.add_child(v)
	_views[name] = v
	return v


## A view on a paper panel, under its heading. `_views[name]` is the panel; returns the column inside it.
func _paper_box(parent: Control, name: String, head: String) -> VBoxContainer:
	var p := PixelUi.panel(head)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.visible = false
	parent.add_child(p)
	_views[name] = p
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer
	p.add_child(v)
	Boot.pump()
	return v


## A short paragraph on the paper.
func _words(parent: Control, text: String) -> Label:
	var l := PixelUi.label(text, "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelUi.fit(l, Vector2(220, 0))
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := MenuBtn.quiet(text)
	b.pressed.connect(func():
		if not _busy:
			Sfx.play("ui_book" if text == "Start over" else "ui_back")
			on_press.call())
	parent.add_child(b)
	return b


## Which view shows; `focus` is the button the keyboard starts on.
func _show(view: String, focus: String) -> void:
	_view = view
	for k in _views:
		_views[k].visible = k == view
	_fit_column.call_deferred()
	var target: Control = null
	match focus:
		"start":
			target = _start_btn
		"new":
			target = _new_btn
		"settings":
			if view == "settings":
				settings_panel.show_tab(settings_panel.tab)
				settings_panel.focus_first()
				return
			target = _settings_btn
	if target == null:
		target = _first_button(_views[view])
	if target:
		target.grab_focus.call_deferred()


func _first_button(n: Node) -> Control:
	for c in n.get_children():
		if c is Button:
			return c
		var f := _first_button(c)
		if f:
			return f
	return null


func _refresh_main() -> void:
	_new_btn.visible = _saved
	_start_btn.text = "Continue" if _saved else "New game"
	_start_btn.note = "Night %d" % int(GameState.g.night) if _saved else ""
	_start_btn.coins = int(GameState.g.coins)
	_start_btn.fit()
	_start_btn.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if _busy or not (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE):
		return
	if _view != "main":
		Sfx.play("ui_back")
	match _view:
		"confirm":
			_show("main", "start")
		"keeper", "saves", "credits", "quit":
			_show("main", "start")
		"settings":
			GameState.save_settings()
			_show("main", "settings")


## The next song of the soundtrack, the first again after the last; `_process` hangs its sign.
func _next_song() -> void:
	_track = (_track + 1) % _songs.size()
	_music.stream = load(Sfx.record_path(_songs[_track]))
	_music.play()
	_song_shown = false


func _apply_volume() -> void:
	var v: float = GameState.settings.get("music", 0.55)
	_music.volume_db = -80.0 if v <= 0.0 else linear_to_db(v)


# --- the menu's actions -------------------------------------------------------------------------

func _on_start() -> void:
	if _saved:
		_go()
	else:
		_ask_keeper()


func _on_new() -> void:
	_confirm_text.text = "Your inn is on night %d%s. A new game starts again from night 1, and replaces that save once it begins." % [int(GameState.g.night), " with %d coins" % int(GameState.g.coins) if int(GameState.g.coins) > 0 else ""]
	_show("confirm", "")


func _ask_keeper() -> void:
	_show("keeper", "")
	_first_button(_views.keeper).grab_focus.call_deferred()


## The new run replaces the save, and the first night starts on the train into town (arrival.gd).
func _begin_new(keeper: String) -> void:
	_keeper = keeper
	GameState.g = GameState.fresh_game()
	GameState.g.keeper = _keeper
	GameState.n = GameState.fresh_night()
	GameState.save_game()
	GameState.arriving = true
	_go()


func _go() -> void:
	_busy = true
	GameState.ui_open = false
	GameState.n = GameState.fresh_night()
	NightSky.cloud_hold = -1.0
	var t := create_tween()
	t.tween_property(_music, "volume_db", -60.0, 0.6)
	_going = true   # the camera leans in toward the door while the screen fades
	var inn := get_node_or_null("Inn") as Node3D
	if inn and not _check and (_drone == null or _drone.at == 0):   # not from the far end of the valley
		var door: Vector3 = inn.inside()
		var cam := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		cam.tween_property(_cam, "global_position", _cam.global_position.lerp(door + Vector3(0, 0.6, 0), 0.4), 1.6)
		create_tween().tween_property(_ui, "modulate:a", 0.0, 0.5)
		await get_tree().create_timer(0.55).timeout
	GameState.travel(INN_SCENE)


# --- save pictures, slots, footer -------------------------------------------------------

## A save's picture. A save with none (made before pictures, or within 20 s of the last one) gets the title's own view of
## the inn, saved beside it, so every saved slot shows one; the next save in the game replaces it with where you are.
func _thumb(save: String) -> Texture2D:
	var p := GameState.thumb_path(save)
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(p)) if FileAccess.file_exists(p) else null
	if img == null or img.is_empty():
		img = _view_shot()
		if img == null:
			return null
		img.save_png(p)
	var size := Vector2(48, 27) * PixelUi.px()   # a photo, not pixel art: one picture pixel per screen pixel (Kevin, 2026-12-24)
	var k := maxf(size.x / img.get_width(), size.y / img.get_height())
	img.resize(ceili(img.get_width() * k), ceili(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


## The title's 3D view without the menu over it, at the size GameState saves pictures.
func _view_shot() -> Image:
	var layer := _ui.get_parent() as CanvasLayer
	layer.visible = false
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	layer.visible = true
	if img == null or img.is_empty():
		return null
	img.resize(320, roundi(320.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	return img


## Saves: one card per slot, the picture on the left and two short lines beside it: SLOT N (and PLAYING on the one in use)
## over night and coins. An empty slot shows the inn pencilled in and starts a new game there.
func _on_saves() -> void:
	var rows := _slots
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	var first: Control = null
	for i in range(1, GameState.SLOTS + 1):
		var g := GameState.peek(i)
		var here := i == int(GameState.settings.slot)
		var b := _slot_card(i, g, here)
		b.pressed.connect(func():
			if not _busy:
				Sfx.play("ui_card")
				_pick_slot(i, g.is_empty()))
		rows.add_child(b)
		if here or first == null:   # the slot in use, else the first
			first = b
	_show("saves", "")
	first.grab_focus.call_deferred()


func _on_credits() -> void:
	if _family.get_child_count() == 0:
		_family.add_child(KeeperPhoto.family(Vector2(112, 124)))
	_show("credits", "")


func _slot_card(i: int, g: Dictionary, here: bool) -> Button:
	var b := Button.new()
	b.theme_type_variation = "PxCard"
	PixelUi.fit(b, Vector2(216, 54), -1, true)   # a Button doesn't size to its children
	PixelUi.wire(b)
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5 * PixelUi.px())
	b.add_child(h)
	var frame := PanelContainer.new()   # the picture in a little wooden frame; an empty slot gets a sketch
	frame.theme_type_variation = "PxPhoto"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(pic, Vector2(48, 27))
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if g.is_empty() else CanvasItem.TEXTURE_FILTER_LINEAR   # the sketch is pixel art
	pic.texture = _thumb(GameState.slot_path(i)) if not g.is_empty() else load(PixelUi.ART % "empty")
	frame.add_child(pic)
	h.add_child(frame)
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var playing := here and not g.is_empty()
	var top := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(PixelUi.label("Slot %d" % i, "PxText"))
	if playing:
		var tag := PanelContainer.new()
		tag.theme_type_variation = "PxTag"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var word := PixelUi.label("Playing", "PxText")
		word.add_theme_color_override("font_color", PixelUi.CREAM)
		tag.add_child(word)
		top.add_child(tag)
	v.add_child(top)
	v.add_child(PixelUi.label("Empty, start here" if g.is_empty() else "Night %d  ·  %d coins" % [int(g.night), int(g.coins)], "PxBody"))
	return b


func _pick_slot(i: int, empty: bool) -> void:
	_saved = GameState.use_slot(i)
	_refresh_main()
	if empty:
		_ask_keeper()
	else:
		_show("main", "start")


## A keeper's photo as the button: hover or arrow onto it and it lifts and brightens on a lit card; click or Enter picks that
## keeper. The other photo dims.
func _keeper_pick(keeper: String) -> Button:
	var b := Button.new()
	b.theme_type_variation = "PxCard"
	PixelUi.wire(b)
	var frame := KeeperPhoto.make(keeper)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(frame)
	b.add_child(mid)
	PixelUi.fit(b, Vector2(105, 123))   # the photo, its frame, and card enough to clear the folded corner
	frame.modulate = Color(0.72, 0.72, 0.72)
	b.focus_entered.connect(func(): frame.modulate = Color.WHITE)
	b.focus_exited.connect(func(): frame.modulate = Color(0.72, 0.72, 0.72))
	b.pressed.connect(func():
		if not _busy:
			Sfx.play("ui_wood", null, 1.0, 0.92)
			_begin_new(keeper))
	return b


## Places the column. The main menu is the logo and the words under it, on one art grid, at the left; every other page has
## no logo and stands in the middle of the screen, its heading board counted in (Kevin, 2026-12-25).
func _fit_column() -> void:
	var vp := Vector2(get_tree().root.size)
	var main := _view == "main"
	var k := PixelUi.px()
	var zoom := PixelUi.title_zoom() if main else 1.0
	var t := k * zoom   # screen pixels per art pixel of this view
	_col.scale = Vector2(zoom, zoom)
	_col.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.visible = main
	_logo.custom_minimum_size = BiscuitLogo.SIZE * k
	for b in _menu:
		b.fit()
	_gap.custom_minimum_size.y = (MenuWord.step(MenuWord.screen().y) / 2.0 - 5.0 if main else 8.0) * k
	_gap.custom_minimum_size.y = roundf(_gap.custom_minimum_size.y / k) * k
	var s := _col.get_combined_minimum_size() * zoom
	var spare := vp.y - s.y
	var at := Vector2(maxf(vp.x * 0.058, 24.0 * t), clampf(spare * 0.5, minf(46.0 * t, spare * 0.6), spare)) if main else (vp - s - Vector2(0, 8.0 * k)) * 0.5   # the 8 are the gap's, over the heading
	_col.position = (at / t).floor() * t   # 46: room for the chimney's smoke
	_col.size = Vector2.ZERO   # shrink to the view that shows
	if is_instance_valid(_song):   # it frees itself after a while
		_song.visible = main   # a page in the middle would cut across it
	if main:   # the song and the version keep the logo's margins (its picture has 2 empty pixels round it)
		_edge = Vector2(roundf(_col.position.x / k + 2.0), 14.0)
		if is_instance_valid(_song):
			_song.margin = _edge
		_ver.add_theme_font_size_override("font_size", roundi(8 * t))
		_ver.reset_size()
		_ver.position = (Vector2(vp.x - _edge.x * k - _ver.size.x, vp.y - 14.0 * k - _ver.size.y) / t).floor() * t


## Bottom of the screen: the build on the right. No key hints (Kevin, 2026-12-12).
func _build_footer() -> void:
	var ver := Label.new()
	ver.add_theme_font_override("font", PixelUi.pixel_font())
	ver.add_theme_color_override("font_color", Color(PixelUi.CREAM, 0.55))
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "2.0-dev"))
	_ui.add_child(ver)
	_ver = ver


## The menu comes up as the splash's camera lands (splash.gd hid it).
func show_menu() -> void:
	_ui.visible = true
	_ui.modulate.a = 0.0
	create_tween().tween_property(_ui, "modulate:a", 1.0, 0.5)
	_fade_in(_views.main, 0.0)


## The menu comes up one piece at a time: the logo, then each button 80 ms apart.
func _fade_in(main: Control, wait := 0.5) -> void:
	var pieces: Array = [_logo]
	pieces.append_array(main.get_children())   # the menu's buttons, one by one
	var i := 0
	for p in pieces:
		if not (p is CanvasItem):
			continue
		var c := p as CanvasItem
		var to := c.modulate.a
		c.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(wait + i * 0.08)
		tw.tween_property(c, "modulate:a", to, 0.45)
		i += 1


# --- checks and screenshots ---------------------------------------------------------------------

## Presses New game > Granddaughter, and passes once the inn scene is up with a fresh save.
func _run_check() -> void:
	await get_tree().process_frame
	var till := Time.get_ticks_msec() + 20000
	while not _song_shown and Time.get_ticks_msec() < till:
		await get_tree().process_frame
	if not _song_shown:
		return _fail("nothing named the song as the menu's music started")
	var at := _song.position / PixelUi.px()
	if _song.text != _songs[0] or not at.is_equal_approx(at.round()) or _song.size.x > 300 * PixelUi.px() or _song.position.x + _song.size.x > get_tree().root.size.x:
		return _fail("the song sign is off the art grid or the screen: %s, %s wide, reading '%s'" % [at, _song.size.x, _song.text])
	for i in range(1, _songs.size() + 1):   # every song in turn, each with its own sign, then the first again
		_music.finished.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var want: String = _songs[i % _songs.size()]
		if not _music.playing or _music.stream.loop or _music.stream.resource_path != Sfx.record_path(want) or not _song_shown or _song.text != want:
			return _fail("song %d of the menu should be '%s': playing %s, the sign reads '%s'" % [i, want, _music.stream.resource_path, _song.text])
	if not (_start_btn.visible and _start_btn.text == "New game" and _start_btn.note == "" and not _new_btn.visible):   # --check uses its own scratch save, so there is none
		return _fail("expected the first word to be New game, with no run beside it, on a fresh save; got '%s'" % _start_btn.text)
	for b in _menu:
		if not PixelUi.spells(b.text) or PixelUi.width(b.text) * 2 + 24 > MenuWord.PLANK:
			return _fail("'%s' has a letter the logo's alphabet lacks, or does not fit on its plank" % b.text)
	var win := get_tree().root
	var was := win.size   # headless: 64x64
	for screen in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		win.size = screen
		_start_btn.note = "Night 12"   # the tallest it gets: a run to continue, and all six words
		_new_btn.visible = true
		_fit_column()
		var grid := _col.position / PixelUi.title_step(screen)
		var foot := _col.position.y + _col.get_combined_minimum_size().y * _col.scale.y
		if not grid.is_equal_approx(grid.round()) or _col.position.y < 0.0 or foot > screen.y:
			return _fail("the title's menu is off the art grid or the screen at %s: from %s, down to %d" % [screen, grid, foot])
		for page in ["settings", "saves", "credits", "keeper", "confirm", "quit"]:
			_show(page, "")
			_fit_column()
			var box := Rect2(_col.position, _col.get_combined_minimum_size()).grow_individual(0, -8.0 * PixelUi.px(), 0, 0)   # its heading board to its foot
			if (box.get_center() - Vector2(screen) * 0.5).abs().x > PixelUi.px() or (box.get_center() - Vector2(screen) * 0.5).abs().y > PixelUi.px() or box.position.y < 0.0:
				return _fail("the title's %s page is not in the middle of the screen at %s: %s" % [page, screen, box])
		_show("main", "start")
	win.size = was
	_refresh_main()
	_fit_column()
	_settings_btn.button_down.emit()
	_settings_btn.button_up.emit()
	if not _settings_btn.get_theme_stylebox("focus") is StyleBoxEmpty:
		return _fail("a menu word shows Godot's focus outline after a click")
	_menu[-1].pressed.emit()
	if _menu[-1].text != "Quit" or not _views.quit.visible:
		return _fail("Quit did not ask if you are sure")
	_on_credits()
	await get_tree().process_frame
	var page: Vector2 = _views.credits.get_combined_minimum_size() / PixelUi.px()
	if _family.get_child_count() != 1 or page.x > 640 or page.y > 360:
		return _fail("the credits have no photo, or do not fit 640x360 art pixels: %s" % page)
	_start_btn.pressed.emit()
	await get_tree().process_frame
	if not _views.keeper.visible:
		return _fail("New game did not ask who keeps the inn")
	await get_tree().process_frame
	if _logo.visible:
		return _fail("the logo shows over a page; only the main menu has it")
	while _drone == null:
		await get_tree().process_frame
	var bad: String = await _drone.check()
	if bad != "":
		return _fail(bad)
	_begin_new("m")
	var watch := Node.new()   # outlives this scene
	watch.set_script(load("res://scripts/title_check.gd"))
	get_tree().root.add_child(watch)


func _fail(why: String) -> void:
	push_error("CHECK FAILED: " + why)
	get_tree().quit(1)


func _shoot(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	if "--saves" in _args:   # `--shot <png> --saves`: the Saves list instead
		_on_saves()
		await get_tree().create_timer(0.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("title screenshot saved to ", path)
	get_tree().quit()


func _snap_to(dir: String, n: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
	print("saved ", n)


## `godot --path godot res://scenes/title.tscn -- --ui-shots <dir>`: the title and its settings and keeper views, then quits.
func _ui_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	if "--text" in _args:   # a text size: 0 Normal, 1 Large, 2 Largest
		GameState.settings["text"] = int(_args[_args.find("--text") + 1])
		PixelUi.refresh()
	await get_tree().create_timer(7.0).timeout
	_settings_btn.button_down.emit()
	_settings_btn.button_up.emit()
	_settings_btn.grab_focus()   # a picked word, after a click
	await get_tree().create_timer(0.6).timeout
	await _snap_to(dir, "title_picked")
	_start_btn.grab_focus()
	await get_tree().create_timer(0.6).timeout
	await _snap_to(dir, "title")
	_show("settings", "settings")
	for t in ["audio", "display", "graphics", "controls"]:
		settings_panel.show_tab(t)
		await _snap_to(dir, "title_settings_" + t)
	_show("keeper", "")
	await _snap_to(dir, "title_keeper")
	_show("quit", "")
	await _snap_to(dir, "title_quit")
	_on_credits()
	await _snap_to(dir, "title_credits")
	GameState.save_game()   # slot 1 (scratch) with a picture
	_on_saves()
	await _snap_to(dir, "title_saves")
	_saved = true   # the menu with a run to continue (a scratch save)
	GameState.g.night = 12
	GameState.g.coins = 1340
	_refresh_main()
	_show("main", "start")
	await _snap_to(dir, "title_continue")
	_new_btn.grab_focus()
	await _snap_to(dir, "title_continue_picked")
	get_tree().quit()
