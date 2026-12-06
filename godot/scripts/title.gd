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
	NightSky.grade(env, sun)   # the same render look as the game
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
	var shade := TextureRect.new()   # a soft dark band behind the menu keeps the cream text readable
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.04, 0.08, 0.7), Color(0.03, 0.04, 0.08, 0.35), Color(0.03, 0.04, 0.08, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 90
	col.offset_right = 560
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_ui.add_child(col)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = Vector2(420, 330)
	col.add_child(logo)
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
	_button(confirm, "Keep my save", func(): _show("main", "start"))
	_button(confirm, "Start over", _ask_keeper)
	# keeper
	var keeper := _view_box(col, "keeper")
	_label(keeper, "Who keeps the inn?", 22)
	_label(keeper, "Grandma Ada left her cabin to her grandchild. That's you.", 14)
	_button(keeper, "Granddaughter", _begin_new.bind("f"))
	_button(keeper, "Grandson", _begin_new.bind("m"))
	# settings
	var set := _view_box(col, "settings")
	_label(set, "Settings", 22)
	for pair in [["music", "Music"], ["amb", "Ambience"], ["sfx", "Effects"]]:
		_slider(set, pair[0], pair[1])
	_button(set, "Back", func():
		GameState.save_settings()
		_show("main", "start"))
	_show("main", "start")


func _view_box(parent: Control, name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.visible = false
	parent.add_child(v)
	_views[name] = v
	return v


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := MenuBtn.quiet(text)   # `.tbtn`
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
	return b


func _label(parent: Control, text: String, size: int) -> Label:
	var head := size >= 20   # `.tconfirm h2` is Silkscreen caps; its `p` is Nunito 700
	var l := UiStyle.label(UiStyle.PIXEL if head else UiStyle.UI_700, 20 if head else size, Color("#FFE7C4") if head else UiStyle.CREAM_2, 0.1 if head else 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text.to_upper() if head else text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _slider(parent: Control, key: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := _label(row, text, 16)
	l.custom_minimum_size.x = 130
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = GameState.settings.get(key, 0.5)
	s.custom_minimum_size = Vector2(240, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v):
		GameState.settings[key] = v
		_apply_volume())
	row.add_child(s)
	parent.add_child(row)


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	for type in ["Label", "Button"]:
		t.set_color("font_color", type, CREAM)
		t.set_color("font_outline_color", type, INK)
		t.set_constant("outline_size", type, 6)
	t.set_color("font_shadow_color", "Label", Color(0.08, 0.04, 0.02, 0.65))
	t.set_constant("shadow_offset_y", "Label", 2)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		t.set_color("font_%s_color" % state, "Button", AMBER)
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
			target = _views.settings.get_child(1).get_child(1)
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
