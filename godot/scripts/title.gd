extends Node3D
## The title screen (1.0's #titleScreen): the inn in the snow with the camera drifting slowly in front of it, the hanging
## sign logo, menu music, and New game / Continue / Watch the intro / Settings / Quit.
## New game asks who keeps the inn (two photos, granddaughter or grandson: it decides the body and hands you see), plays the pixel opening and
## only then replaces the save. Continue loads it. Both go on to the mountain inn.
## `-- --title --check` plays the splash, then this, then presses New game, skips the intro and passes once the inn is up.
## `-- --title --shot <png>` saves a screenshot of the title and quits.

const INN_SCENE := "res://scenes/mountain_inn.tscn"
const YARD := preload("res://assets/models/inn_yard.glb")
const INN := preload("res://scenes/inn.tscn")
const LOGO := preload("res://assets/cabin-logo.svg")
const INTRO := preload("res://scenes/intro.tscn")
const CREAM := Color("#FFF6E8")
const AMBER := Color("#F2C14E")
const INK := Color(0.18, 0.12, 0.1, 0.95)

var _args := OS.get_cmdline_user_args()
var _check := "--check" in OS.get_cmdline_user_args()
var _t := 0.0
var _cam: Camera3D
var _ui: Control
var _views := {}
var _view := "main"
var _music: AudioStreamPlayer
var _keeper := "f"
var _saved := false
var _busy := false
var _intro: Node
var _fade: ColorRect
var settings_panel: SettingsPanel
var _start_btn: Button
var _new_btn: Button
var _settings_btn: Button
var _logo: TextureRect
var _card: Control
var _card_img: TextureRect
var _card_val := {}   ## the card's labels: who, slot, night, coins, played
var _col: VBoxContainer
var _col_y := 0.0     ## where the column starts (`.tcol` top); a taller view moves it up to clear the key hints
var _going := false   ## Continue pressed: the camera eases toward the door instead of drifting
var weather := ""     ## the title's weather this time: "" (steady snow), "blizzard" or "clear" (northern lights)

const CREDITS := [
	["Made by", "Kevin and Christian"],
	["Engine", "Godot Engine, MIT license, (c) the Godot Engine contributors"],
	["Fonts", "Silkscreen by Jason Kottke and Nunito by Vernon Adams, SIL Open Font License"],
	["Models", "Built in Blender"],
	["Thank you", "for playing. Stay warm."],
]


func _ready() -> void:
	Cheats.install(get_tree())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.ui_open = true
	Sfx.silence()   # back from a game: its music and ambience must not play under the menu
	_saved = GameState.load_game()
	_build_world()
	_build_ui()
	_music = AudioStreamPlayer.new()
	var m = load("res://assets/music/lofi-winter.mp3")
	if m:
		m.loop = true
		_music.stream = m
		add_child(_music)
		_apply_volume()
		_music.play()
	_fade = ColorRect.new()   # the scene comes up out of the dark, like 1.0
	_fade.color = Color(0.04, 0.06, 0.1, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
	if _check:
		Engine.time_scale = 4.0
		_run_check.call_deferred()
	elif "--ui-shots" in _args:   # UI parity pass: tools/ui_ref.mjs's title shots
		_ui_shots.call_deferred(_args[_args.find("--ui-shots") + 1])
	elif "--autocontinue" in _args:   # dev: Continue by itself, to test the real launch path (back the save up first)
		get_tree().create_timer(1.5).timeout.connect(_on_start)
	elif "--shot" in _args:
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
	var inn := INN.instantiate()
	inn.prebuilt = true   # no colliders: nobody walks on the title, and building them held the splash up
	add_child(inn)
	var use := inn.get_node_or_null("Use")
	if use and use.has_method("set_lit"):
		use.set_lit(true)   # a lit hearth: the windows glow
	inn.name = "Inn"
	for node in [Chopping.new(), YardFence.new(), Forest.new(), OutsideProps.new(), Drifts.new(), PorchSnow.new(), Snowfall.new()]:   # the yard as the inn scene builds it
		inn.add_child(node)
	ChimneySmoke.chimney(inn)
	NightClock.hold = 21.5   # 1.0 skyHour() on the title
	_pick_weather()
	var ns := NightSky.new()
	ns.on_title = true
	add_child(ns)
	add_child(SnowLook.new())
	add_child(PerfTune.new())
	_cam = Camera3D.new()
	_cam.fov = 68.0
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


## 1.0's title camera: a slow drift in front of the cabin, aimed left of it so the cabin sits right of the menu.
func _drift(t: float) -> void:
	var a := sin(t) * 0.45
	var r := 12.5
	_cam.global_position = Vector3(sin(a) * r, 3.2 + sin(t * 0.7) * 0.3, 3.0 + cos(a) * r)
	_cam.look_at(Vector3(-cos(a) * 3.4, 2.0, sin(a) * 3.4), Vector3.UP)


func _exit_tree() -> void:
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0


func _process(dt: float) -> void:
	_t += dt * 0.07
	if not _going:
		_drift(_t)
	if _logo:
		_logo.rotation = sin(_t * 9.0) * 0.012   # the hanging sign sways a little on its chains


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = _theme()
	layer.add_child(_ui)
	var u := UiStyle.u()
	var vp := DisplayServer.window_get_size()
	# `.title` background: radial-gradient(ellipse 70% 90% at 0% 60%, rgba(14,9,7,.74), rgba(14,9,7,.26) 55%, transparent 75%), then a
	# linear-gradient(180deg, transparent 55%, rgba(11,8,10,.55))
	var shade := UiStyle.wash(Vector2(0.0, 0.6), Vector2(0.7, 0.9), Color(0.055, 0.035, 0.027, 0.74), Color(0.055, 0.035, 0.027, 0.26), Color(0.055, 0.035, 0.027, 0.0), 0.55, 0.75 / 0.55 * 0.55)
	var sm := shade.material as ShaderMaterial
	sm.set_shader_parameter("s2", 0.75 / 1.0)   # the last stop is at 75% of the radius, then clear
	sm.set_shader_parameter("lin_from", 0.55)
	_ui.add_child(shade)
	var col := VBoxContainer.new()   # `.tcol`: padding-left max(7vw, 32), top max(24, 50vh - 24u): 4u higher than 1.0, at Kevin's request
	col.position = Vector2(maxf(vp.x * 0.07, 32.0), maxf(24.0, vp.y * 0.5 - u * 24.0))
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size.x = minf(640.0, vp.x * 0.52)
	_ui.add_child(col)
	_col = col
	_col_y = col.position.y
	var logo := TextureRect.new()   # `.tname img`: clamp(240, 29u, 540) wide, brightness .85 saturate .92, margin-bottom 3u
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lw := clampf(u * 29.0, 240.0, 540.0)
	logo.custom_minimum_size = Vector2(lw, lw * float(LOGO.get_height()) / float(LOGO.get_width()))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.modulate = Color(0.85, 0.85, 0.85)
	logo.pivot_offset = Vector2(lw * 0.5, 0.0)   # it hangs from its top edge
	col.add_child(logo)
	_logo = logo
	var gap := Control.new()
	gap.custom_minimum_size.y = u * 1.0   # 1.0 has 3u; less, so Continue sits higher
	col.add_child(gap)
	# main
	var main := _view_box(col, "main")
	_start_btn = _primary(main, _start_text(), "", _on_start)
	# the menu runs down the left and the save card sits beside its top; under Continue the card ran the menu into the key hints
	var row := _start_btn.get_parent() as HBoxContainer
	row.add_theme_constant_override("separation", roundi(u * 1.6))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", roundi(u * 0.35))
	row.add_child(list)
	_start_btn.reparent(list)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	main.get_child(-1).reparent(list)   # `_primary`'s gap under the button
	_card = _save_card(row)
	_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_new_btn = _button(list, "New game", _on_new)
	_button(list, "Saves", _on_saves)
	_button(list, "Watch the intro", _on_intro)
	_settings_btn = _button(list, "Settings", func(): _show("settings", "settings"))
	_button(list, "Credits", func(): _show("credits", ""))
	_button(list, "Quit", func(): get_tree().quit())
	_refresh_main()
	# confirm
	var confirm := _view_box(col, "confirm")
	_label(confirm, "Start a new game?", 22)
	_label(confirm, "", 14).name = "ConfirmText"
	var pair := _pair(confirm)
	_button(pair, "Keep my save", func(): _show("main", "start"))
	_button(pair, "Start over", _ask_keeper)
	# keeper
	var keeper := _view_box(col, "keeper")
	_label(keeper, "Who keeps the inn?", 22)
	_label(keeper, "Grandma Ada left her cabin to her grandchild. That's you.", 14)
	var kp := _pair(keeper)
	for k in ["f", "m"]:   # no names: you pick the face (Kevin 2026-12-12)
		kp.add_child(_keeper_pick(k))
	# saves
	var saves := _view_box(col, "saves")
	_label(saves, "Saves", 22)
	saves.add_child(VBoxContainer.new())   # the slot rows, rebuilt by _on_saves
	_button(saves, "Back", func(): _show("main", "start"))
	# credits
	var credits := _view_box(col, "credits")
	_label(credits, "Credits", 22)
	var grid := GridContainer.new()   # a name column in gold pixel caps, the line beside it
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(u * 1.6))
	grid.add_theme_constant_override("v_separation", roundi(u * 0.7))
	credits.add_child(grid)
	var bpx := roundi(clampf(u * 1.06, 14, 18))
	for c in CREDITS:
		var h := UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 0.85, 11, 15)), UiStyle.GOLD, 0.14, HORIZONTAL_ALIGNMENT_LEFT)
		h.text = c[0].to_upper()
		grid.add_child(h)
		var b := UiStyle.label(UiStyle.UI_700, bpx, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		b.text = c[1]
		grid.add_child(b)
	var cg := Control.new()
	cg.custom_minimum_size.y = u * 1.2
	credits.add_child(cg)
	_button(credits, "Back", func(): _show("main", "start"))
	# settings
	var set := _view_box(col, "settings")
	settings_panel = SettingsPanel.new(false)
	settings_panel.back.connect(func():
		GameState.save_settings()
		_show("main", "settings"))
	settings_panel.settings_changed.connect(func(_k): _apply_volume())
	set.add_child(settings_panel)
	_build_footer(vp, u)
	_show("main", "start")
	_fade_in(main)


## `.tpair`: two buttons side by side, gap 4px 2.4u.
func _pair(parent: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", roundi(UiStyle.u() * 2.4))
	parent.add_child(h)
	return h


func _view_box(parent: Control, name: String) -> VBoxContainer:
	var v := VBoxContainer.new()   # `.tview`: gap .35u
	v.add_theme_constant_override("separation", roundi(UiStyle.u() * 0.35))
	v.visible = false
	parent.add_child(v)
	_views[name] = v
	return v


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := MenuBtn.quiet(text)   # `.tbtn` (margin-left -30px, so its text lines up with the column)
	b.flush = true
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # the underline stops at the word, not the column
	b.pressed.connect(func():
		if not _busy:
			on_press.call())
	parent.add_child(b)
	return b


## `.tbtn.primary`: the one big orange button.
func _primary(parent: Control, text: String, sub: String, on_press: Callable) -> Button:
	var b := MenuBtn.main(text, sub)
	b.pressed.connect(func():
		if not _busy:
			on_press.call())
	var row := HBoxContainer.new()   # keeps it from stretching to the column's width
	row.add_child(b)
	parent.add_child(row)
	var gap := Control.new()   # margin-bottom 1.3u
	gap.custom_minimum_size.y = UiStyle.u() * 1.3 - UiStyle.u() * 0.35
	parent.add_child(gap)
	return b


## `.tconfirm h2` (Silkscreen clamp(14, 1.3u, 22), ls .1em, caps, #FFE7C4, margin-bottom .9u) and `.tconfirm p` (Nunito 700
## clamp(14, 1.06u, 18), lh 1.6, #F3E3CC, max 31em, margin-bottom 1.6u).
func _label(parent: Control, text: String, size: int) -> Label:
	var head := size >= 20
	var u := UiStyle.u()
	var px := roundi(clampf(u * 1.3, 14, 22)) if head else roundi(clampf(u * 1.06, 14, 18))
	var l := UiStyle.label(UiStyle.PIXEL if head else UiStyle.UI_700, px, Color("#FFE7C4") if head else UiStyle.CREAM_2, 0.1 if head else 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text.to_upper() if head else text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not head:
		l.custom_minimum_size.x = 31.0 * px
		l.add_theme_constant_override("line_spacing", roundi(px * 0.6))
	parent.add_child(l)
	var gp := Control.new()
	gp.custom_minimum_size.y = u * (0.9 if head else 1.6) - u * 0.35
	parent.add_child(gp)
	return l


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	for type in ["Label", "Button"]:
		t.set_color("font_color", type, CREAM)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		t.set_color("font_%s_color" % state, "Button", CREAM)
	for box in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(box, "Button", StyleBoxEmpty.new())
	return t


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
	_start_btn.text = _start_text()
	_card.visible = _saved
	if _saved:
		var night := int(GameState.g.night)
		_card_val.who.text = "GRANDSON" if GameState.g.get("keeper", "f") == "m" else "GRANDDAUGHTER"
		_card_val.slot.text = "SLOT %d" % int(GameState.settings.slot)
		_card_val.night.text = "%d/%d" % [night, GameState.FINAL_NIGHT] if night <= GameState.FINAL_NIGHT else str(night)
		_card_val.coins.text = str(int(GameState.g.coins))
		_card_val.played.text = _played(float(GameState.g.get("playtime", 0.0)))
		_card_img.texture = _thumb(GameState.save_path)
		_card_img.visible = _card_img.texture != null


func _start_text() -> String:
	return "Continue" if _saved else "New game"


func _unhandled_input(e: InputEvent) -> void:
	if _busy or not (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE):
		return
	match _view:
		"confirm":
			_show("main", "start")
		"keeper", "saves", "credits":
			_show("main", "start")
		"settings":
			GameState.save_settings()
			_show("main", "settings")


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
	_views.confirm.get_node("ConfirmText").text = "Your inn is on night %d%s. A new game starts again from night 1, and replaces that save once it begins." % [int(GameState.g.night), " with %d coins" % int(GameState.g.coins) if int(GameState.g.coins) > 0 else ""]
	_show("confirm", "")


func _ask_keeper() -> void:
	_show("keeper", "")
	_first_button(_views.keeper).grab_focus.call_deferred()


## Plays the opening, then the new run replaces the save and the first night starts at the inn.
func _begin_new(keeper: String) -> void:
	_keeper = keeper
	_play_intro(func():
		GameState.g = GameState.fresh_game()
		GameState.g.keeper = _keeper
		GameState.n = GameState.fresh_night()
		GameState.save_game()
		_go())


func _on_intro() -> void:
	_play_intro(func():
		_music.play()
		_show("main", "start"))


func _play_intro(then: Callable) -> void:
	_busy = true
	_music.stop()
	_intro = INTRO.instantiate()
	add_child(_intro)
	_intro.done.connect(func():
		_intro.queue_free()
		_busy = false
		then.call())
	if _check:
		get_tree().create_timer(1.0, true, false, true).timeout.connect(_intro.skip)


func _go() -> void:
	_busy = true
	GameState.ui_open = false
	GameState.n = GameState.fresh_night()
	NightSky.cloud_hold = -1.0
	var t := create_tween()
	t.tween_property(_music, "volume_db", -60.0, 0.6)
	_going = true   # the camera leans in toward the door while the screen fades
	var inn := get_node_or_null("Inn") as Node3D
	if inn and not _check:
		var door: Vector3 = inn.inside()
		var cam := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		cam.tween_property(_cam, "global_position", _cam.global_position.lerp(door + Vector3(0, 0.6, 0), 0.4), 1.6)
		create_tween().tween_property(_ui, "modulate:a", 0.0, 0.5)
		await get_tree().create_timer(0.55).timeout
	GameState.travel(INN_SCENE)


# --- save card, slots, footer -------------------------------------------------------

## Beside Continue: one card for the run it continues. A picture of where you left off, who keeps the inn, then night,
## coins and time played in three columns.
func _save_card(parent: Control) -> Control:
	var u := UiStyle.u()
	var card := _framed(Color(0.094, 0.059, 0.043, 0.68), Color(UiStyle.AMBER, 0.3), 2, 10, u * 0.8)
	parent.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", roundi(u * 1.3))
	card.add_child(h)
	var print_edge := _framed(Color("#F4E8D4"), Color("#F4E8D4"), 0, 3, 3.0)   # the keeper portrait's cream print
	print_edge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(print_edge)
	_card_img = _thumb_rect(u * 1.4)
	_card_img.modulate = Color.WHITE
	print_edge.add_child(_card_img)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(u * 0.55))
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", roundi(u * 1.6))
	v.add_child(top)
	_card_val.who = _card_label(top, 14, UiStyle.CREAM, 0.08)
	_card_val.who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_val.slot = _card_label(top, 10, UiStyle.AMBER, 0.2)
	var line := ColorRect.new()
	line.color = Color(UiStyle.AMBER, 0.3)
	line.custom_minimum_size.y = 2
	v.add_child(line)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", roundi(u * 1.8))
	v.add_child(stats)
	for k in ["night", "coins", "played"]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		stats.add_child(col)
		_card_label(col, 10, UiStyle.CREAM_DIM, 0.14).text = k.to_upper()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		col.add_child(row)
		if k == "coins":
			var coin := TextureRect.new()
			coin.texture = load("res://assets/px/coin.png")
			coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			coin.custom_minimum_size = Vector2(16, 16)
			coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(coin)
		_card_val[k] = _card_label(row, 14, UiStyle.GOLD_PALE if k == "coins" else UiStyle.CREAM, 0.04)
	return card


func _framed(bg: Color, edge: Color, width: int, radius: int, pad: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _card_label(parent: Control, size: int, col: Color, spacing: float) -> Label:
	var l := UiStyle.label(UiStyle.PIXEL, size, col, spacing, HORIZONTAL_ALIGNMENT_LEFT)
	parent.add_child(l)
	return l


func _thumb_rect(u: float) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(u * 8.0, u * 4.5)
	t.modulate = Color(1, 0.96, 0.9, 0.92)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _thumb(save: String) -> Texture2D:
	var p := GameState.thumb_path(save)
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(p))
	return ImageTexture.create_from_image(img) if img else null


static func _played(sec: float) -> String:
	var m := int(sec / 60.0)
	return "%dH %02dM" % [m / 60, m % 60] if m >= 60 else "%dM" % maxi(1, m)


func _card_line(g: Dictionary, slot: int) -> String:
	return "Slot %d  ·  %s  ·  %s" % [slot, "Grandson" if g.get("keeper", "f") == "m" else "Granddaughter", _played(float(g.get("playtime", 0.0)))]


## Saves: one row per slot. A slot with a run continues it; an empty one starts a new game there.
func _on_saves() -> void:
	var rows: VBoxContainer = _views.saves.get_child(2)
	for c in rows.get_children():
		c.queue_free()
	var u := UiStyle.u()
	var first: Control = null
	var buttons: Array[Button] = []
	for i in range(1, GameState.SLOTS + 1):
		var g := GameState.peek(i)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", roundi(u * 1.0))
		rows.add_child(h)
		var img := _thumb_rect(u)
		img.texture = _thumb(GameState.slot_path(i)) if not g.is_empty() else null
		img.self_modulate.a = 1.0 if img.texture else 0.0   # keeps its width, so the rows line up
		h.add_child(img)
		var here := i == int(GameState.settings.slot)
		var text := ("Slot %d  ·  empty" % i) if g.is_empty() else ("Slot %d  ·  night %d  ·  %d coins  ·  %s" % [i, int(g.night), int(g.coins), _played(float(g.get("playtime", 0.0))).to_lower() + " played"])
		var b := _button(h, text + ("   (in use)" if here else ""), _pick_slot.bind(i, g.is_empty()))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.move_child(img, -1)   # picture after the words, so every row starts at the column's left edge
		buttons.append(b)
		if here:
			first = b
	var w := 0.0
	for b in buttons:
		w = maxf(w, b.get_combined_minimum_size().x)
	for b in buttons:
		b.custom_minimum_size.x = w   # one width, so the pictures line up
	_show("saves", "")
	if first:
		first.grab_focus.call_deferred()


func _pick_slot(i: int, empty: bool) -> void:
	_saved = GameState.use_slot(i)
	_refresh_main()
	if empty:
		_ask_keeper()
	else:
		_show("main", "start")


## The keeper's photo, as if they sat for it: head and shoulders (KeeperBody, so it is the body you play), a warm studio
## light against a dark backdrop, in a cream print border.
func _keeper_portrait(keeper: String) -> Control:
	var u := UiStyle.u()
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#F4E8D4")
	sb.set_corner_radius_all(2)
	sb.content_margin_left = u * 0.6
	sb.content_margin_right = u * 0.6
	sb.content_margin_top = u * 0.6
	sb.content_margin_bottom = u * 1.8   # the print's wider bottom edge
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = roundi(u * 0.8)
	sb.shadow_offset = Vector2(0, u * 0.3)
	frame.add_theme_stylebox_override("panel", sb)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(u * 10.0, u * 12.5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.45, 1.75), Vector3(0, 1.38, 0), Vector3.UP)
	var key := DirectionalLight3D.new()   # warm key from the front left
	key.light_color = Color(1, 0.84, 0.66)
	key.light_energy = 1.25
	key.rotation = Vector3(-0.35, -0.55, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()   # a cool edge from behind, so the hair stands off the backdrop
	rim.light_color = Color(0.6, 0.7, 1.0)
	rim.light_energy = 1.1
	rim.rotation = Vector3(-0.25, 2.5, 0)
	vp.add_child(rim)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#3B2A24")   # the studio's brown backdrop
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.45, 0.38, 0.36)
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(we)
	var body := KeeperBody.new(null)
	body.keeper = keeper
	vp.add_child(body)
	body.rotation.y = PI + (0.28 if keeper == "f" else -0.28)   # three-quarter view, each turned toward the other
	box.ready.connect(func():
		for m in body.person.find_children("*", "MeshInstance3D", true, false):   # the player's own body only throws a shadow above the legs
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.head.rotation.x = -0.06)   # chin up a touch for the camera
	return frame


## A keeper's photo as the button: hover or arrow onto it and it lifts, brightens and gets a warm edge; click or Enter
## picks that keeper. The other photo dims.
func _keeper_pick(keeper: String) -> Button:
	var u := UiStyle.u()
	var frame := _keeper_portrait(keeper)
	var sb := frame.get_theme_stylebox("panel") as StyleBoxFlat
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(u * 11.2, u * 14.9)   # the photo (10 x 12.5) and its border
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(frame)
	frame.resized.connect(func(): frame.pivot_offset = frame.size * 0.5)
	frame.modulate = Color(0.72, 0.72, 0.72)
	var sel := func(on: bool):
		var tw := frame.create_tween().set_parallel().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(frame, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.25)
		tw.tween_property(frame, "modulate", Color.WHITE if on else Color(0.72, 0.72, 0.72), 0.2)
		sb.set_border_width_all(roundi(u * 0.25) if on else 0)
		sb.border_color = Color("#FFC98A")
		sb.shadow_color = Color(1, 0.6, 0.25, 0.45) if on else Color(0, 0, 0, 0.45)
		sb.shadow_size = roundi(u * (1.6 if on else 0.8))
		if on:
			Sfx.play("tick", null, 0.3, 1.25)
	b.focus_entered.connect(sel.bind(true))
	b.focus_exited.connect(sel.bind(false))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func():
		if not _busy:
			_begin_new(keeper))
	return b


## Keeps the column above the key hints: a tall view (the menu with a save, credits) starts higher.
func _fit_column() -> void:
	var u := UiStyle.u()
	var floor_y := DisplayServer.window_get_size().y - u * 4.2
	_col.position.y = maxf(16.0, minf(_col_y, floor_y - _col.get_combined_minimum_size().y))


## Bottom of the screen: the keys on the left, the build on the right.
func _build_footer(vp: Vector2, u: float) -> void:
	var hints := KbdLine.new(UiStyle.PIXEL, roundi(clampf(u * 0.8, 10, 13)), Color(UiStyle.CREAM, 0.7), 0.1, 10, Vector4(5, 3, 5, 2))
	hints.alignment = FlowContainer.ALIGNMENT_BEGIN
	hints.set_text("{UP} {DOWN} MOVE   {ENTER} SELECT   {ESC} BACK")
	hints.position = Vector2(maxf(vp.x * 0.07, 32.0), vp.y - u * 3.2)
	hints.size.x = vp.x * 0.5
	_ui.add_child(hints)
	var ver := UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 0.75, 10, 12)), Color(UiStyle.CREAM, 0.45), 0.14, HORIZONTAL_ALIGNMENT_RIGHT)
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "2.0-dev"))
	ver.position = Vector2(vp.x * 0.6, vp.y - u * 2.9)
	ver.size.x = vp.x * 0.4 - u * 2.0
	_ui.add_child(ver)


## The menu comes up one piece at a time: the sign, then each button 80 ms apart.
func _fade_in(main: Control) -> void:
	var pieces: Array = [_logo]
	pieces.append_array(main.get_child(0).get_child(0).get_children())   # the menu's buttons, one by one
	pieces.insert(2, _card)
	var i := 0
	for p in pieces:
		if not (p is CanvasItem):
			continue
		var c := p as CanvasItem
		var to := c.modulate.a
		c.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.5 + i * 0.08)
		tw.tween_property(c, "modulate:a", to, 0.45)
		i += 1


# --- checks and screenshots ---------------------------------------------------------------------

## Presses New game > Granddaughter, lets the intro load and skip, and passes once the inn scene is up with a fresh save.
func _run_check() -> void:
	await get_tree().process_frame
	if not (_start_btn.visible and _start_btn.text == "New game"):   # --check uses its own scratch save, so there is none
		return _fail("expected the New game button on a fresh save, got '%s'" % _start_btn.text)
	_start_btn.pressed.emit()
	await get_tree().process_frame
	if not _views.keeper.visible:
		return _fail("New game did not ask who keeps the inn")
	_begin_new("m")
	var watch := Node.new()   # outlives this scene
	watch.set_script(load("res://scripts/title_check.gd"))
	get_tree().root.add_child(watch)


func _fail(why: String) -> void:
	push_error("CHECK FAILED: " + why)
	get_tree().quit(1)


func _shoot(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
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
	await get_tree().create_timer(3.0).timeout
	await _snap_to(dir, "title")
	_show("settings", "settings")
	for t in ["audio", "graphics", "controls"]:
		settings_panel.show_tab(t)
		await _snap_to(dir, "title_settings_" + t)
	_show("keeper", "")
	await _snap_to(dir, "title_keeper")
	_show("credits", "")
	await _snap_to(dir, "title_credits")
	_on_saves()
	await _snap_to(dir, "title_saves")
	get_tree().quit()
