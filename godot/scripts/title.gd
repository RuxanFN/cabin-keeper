extends Node3D
## The title screen (1.0's #titleScreen): the inn in the snow with the camera drifting slowly in front of it, the hanging
## sign logo, menu music, and New game / Continue / Watch the intro / Settings / Quit.
## New game asks who keeps the inn (Granddaughter or Grandson: it decides the hands you see), plays the pixel opening and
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


func _ready() -> void:
	Cheats.install(get_tree())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.ui_open = true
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
	elif "--shot" in _args:
		_shoot.call_deferred(_args[_args.find("--shot") + 1])


## The inn from the yard model, the cabin, pines, dusk sky, a drifting camera and a little snow.
func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.13, 0.17, 0.32)
	mat.sky_horizon_color = Color(0.78, 0.55, 0.5)
	mat.ground_bottom_color = Color(0.12, 0.12, 0.16)
	mat.ground_horizon_color = Color(0.6, 0.5, 0.52)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.52, 0.66)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis(Vector3(0.77, -0.17, 0.62), Vector3(0, 0.96, 0.25), Vector3(-0.64, -0.19, 0.74)), Vector3.ZERO)
	sun.light_color = Color(1, 0.72, 0.5)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	add_child(YARD.instantiate())
	var inn := INN.instantiate()
	add_child(inn)
	var use := inn.get_node_or_null("Use")
	if use and use.has_method("set_lit"):
		use.set_lit(true)   # a lit hearth: the windows glow
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots := {1: [], 2: [], 3: [], 4: []}
	var placed: Array[Vector2] = []
	for i in 600:
		if placed.size() >= 110:
			break
		var p := Vector2(rng.randf_range(-45, 45), rng.randf_range(-35, 40))
		if absf(p.x) < 15 and p.y > -12 and p.y < 22 or absf(p.x - 3.0) < 6.5 and p.y > 4 or placed.any(func(q): return q.distance_to(p) < 4.0):
			continue
		placed.append(p)
		spots[rng.randi_range(1, 4)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(p.x, -0.05, p.y)))
	var trees := Node3D.new()
	add_child(trees)
	Pines.plant(trees, spots)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	add_child(_cam)
	_cam.make_current()
	_drift(0.0)
	var snow := CPUParticles3D.new()
	snow.amount = 700
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(18, 0.5, 18)
	snow.direction = Vector3.DOWN
	snow.spread = 8.0
	snow.gravity = Vector3(0.3, -0.6, 0.1)
	snow.initial_velocity_min = 0.2
	snow.initial_velocity_max = 0.6
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.albedo_color = Color(1, 0.97, 0.93, 0.85)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = qm
	snow.mesh = quad
	snow.position = Vector3(0, 9, 0)
	_cam.add_child(snow)
	snow.position = Vector3(0, 7, -6)


## 1.0's title camera: a slow drift in front of the cabin, aimed left of it so the cabin sits right of the menu.
func _drift(t: float) -> void:
	var a := sin(t) * 0.45
	var r := 12.5
	_cam.global_position = Vector3(sin(a) * r, 3.2 + sin(t * 0.7) * 0.3, 3.0 + cos(a) * r)
	_cam.look_at(Vector3(-cos(a) * 3.4, 2.0, sin(a) * 3.4), Vector3.UP)


func _process(dt: float) -> void:
	_t += dt * 0.07
	_drift(_t)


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
	var col := VBoxContainer.new()   # `.tcol`: padding-left max(7vw, 32), top max(24, 50vh - 20u)
	col.position = Vector2(maxf(vp.x * 0.07, 32.0), maxf(24.0, vp.y * 0.5 - u * 20.0))
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size.x = minf(640.0, vp.x * 0.52)
	_ui.add_child(col)
	var logo := TextureRect.new()   # `.tname img`: clamp(240, 29u, 540) wide, brightness .85 saturate .92, margin-bottom 3u
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lw := clampf(u * 29.0, 240.0, 540.0)
	logo.custom_minimum_size = Vector2(lw, lw * float(LOGO.get_height()) / float(LOGO.get_width()))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.modulate = Color(0.85, 0.85, 0.85)
	col.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = u * 3.0
	col.add_child(gap)
	# main
	var main := _view_box(col, "main")
	_start_btn = _primary(main, _start_text(), _start_sub(), _on_start)
	_new_btn = _button(main, "New game", _on_new)
	_button(main, "Watch the intro", _on_intro)
	_button(main, "Settings", func(): _show("settings", "settings"))
	_button(main, "Quit", func(): get_tree().quit())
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
	_button(kp, "Granddaughter", _begin_new.bind("f"))
	_button(kp, "Grandson", _begin_new.bind("m"))
	# settings
	var set := _view_box(col, "settings")
	settings_panel = SettingsPanel.new(false)
	settings_panel.back.connect(func():
		GameState.save_settings()
		_show("main", "settings"))
	settings_panel.settings_changed.connect(func(_k): _apply_volume())
	set.add_child(settings_panel)
	_show("main", "start")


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
			target = _views.main.get_child(_views.main.get_child_count() - 2)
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


func _start_text() -> String:
	return "Continue" if _saved else "New game"


func _start_sub() -> String:
	if not _saved:
		return ""
	var night := int(GameState.g.night)
	var coins := int(GameState.g.coins)
	return "Night %d%s%s" % [night, " of %d" % GameState.FINAL_NIGHT if night <= GameState.FINAL_NIGHT else "", " · %d coins" % coins if coins > 0 else ""]


func _unhandled_input(e: InputEvent) -> void:
	if _busy or not (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE):
		return
	match _view:
		"confirm":
			_show("main", "start")
		"keeper":
			_show("main", "start")
		"settings":
			GameState.save_settings()
			_show("main", "settings")
		"keeper":
			_show("main", "start")
		"settings":
			GameState.save_settings()
			_show("main", "start")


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
	(_views.keeper.get_child(2) as Control).grab_focus.call_deferred()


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
	var t := create_tween()
	t.tween_property(_music, "volume_db", -60.0, 0.6)
	GameState.travel(INN_SCENE, "title")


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
	get_tree().quit()
