class_name PauseMenu
extends Control
## Esc: freezes the game and shows the settings (1.0's pause menu), every slider reading and writing
## `GameState.settings`, saved to user://settings.cfg when you let go of it or resume. Built by the HUD.

const ROWS := [   ## [key, label, min, max, step]
	["sens", "Mouse sensitivity", 0.3, 2.5, 0.05],
	["fov", "Field of view", 55.0, 100.0, 1.0],
	["bob", "Head bob", 0.0, 1.5, 0.05],
	["music", "Music", 0.0, 1.0, 0.01],
	["amb", "Ambience", 0.0, 1.0, 0.01],
	["sfx", "Sound effects", 0.0, 1.0, 0.01],
]

var sliders := {}
var _values := {}
var is_open := false
var _main: Control
var _settings: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused while it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.055, 0.035, 0.028, 0.74)   # `.gm` wash
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var main := _view()   # `#pauseMain`: Paused, "The fire will wait.", Resume, Settings, Guide, Main menu
	_add(main, "PAUSED", UiStyle.PIXEL, 13, Color("#FFC98A"), 0.2)   # `.gkick`
	_add(main, "THE FIRE WILL WAIT.", UiStyle.PIXEL, 36, UiStyle.CREAM, 0.06).add_theme_constant_override("outline_size", 4)   # `.gtitle`
	var resume := _btn(main, MenuBtn.main("Resume"))
	resume.pressed.connect(close)
	var settings_btn := _btn(main, MenuBtn.quiet("Settings", 17))
	var guide := GuideScreen.new()   # the Guide page (port PR 20)
	var guide_btn := _btn(main, MenuBtn.quiet("Guide", 17))
	guide_btn.pressed.connect(guide.open)
	add_child(guide)
	var quit := _btn(main, MenuBtn.quiet("Main menu", 17))
	quit.pressed.connect(func():
		close()
		GameState.save_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_settings = _view()   # the sliders, one `.trow` each
	_add(_settings, "SETTINGS", UiStyle.PIXEL, 13, Color("#FFC98A"), 0.2)
	for r in ROWS:
		var row := HBoxContainer.new()
		var name_l := UiStyle.label(UiStyle.PIXEL, 12, Color("#E9DAC6"), 0.1, HORIZONTAL_ALIGNMENT_LEFT)   # `.trow`
		name_l.text = r[1].to_upper()
		name_l.custom_minimum_size = Vector2(210, 0)
		row.add_child(name_l)
		var s := HSlider.new()
		s.min_value = r[2]
		s.max_value = r[3]
		s.step = r[4]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.custom_minimum_size = Vector2(150, 16)
		s.value = float(GameState.settings.get(r[0], GameState.SETTINGS_DEF[r[0]]))
		var v := UiStyle.label(UiStyle.PIXEL, 12, Color("#FFC98A"), 0.06, HORIZONTAL_ALIGNMENT_RIGHT)
		v.custom_minimum_size = Vector2(60, 0)
		row.add_child(s)
		row.add_child(v)
		_settings.add_child(row)
		sliders[r[0]] = s
		_values[r[0]] = v
		s.value_changed.connect(_changed.bind(r[0]))
		s.drag_ended.connect(func(_c): GameState.save_settings())
		_changed(s.value, r[0])
	var back := _btn(_settings, MenuBtn.main("Back"))
	back.pressed.connect(func(): _show_settings(false))
	settings_btn.pressed.connect(func(): _show_settings(true))
	_main = main
	_show_settings(false)


func _view() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.custom_minimum_size = Vector2(460, 0)
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	return col


func _add(col: Control, text: String, font: String, size: int, c: Color, sp: float) -> Label:
	var l := UiStyle.label(font, size, c, sp)
	l.text = text
	col.add_child(l)
	return l


func _btn(col: Control, b: MenuBtn) -> MenuBtn:
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER   # `.gm .tbtn` centres
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	return b


func _show_settings(on: bool) -> void:
	_settings.visible = on
	_main.visible = not on
	var first: Control = sliders["sens"] if on else _main.get_child(2)
	first.grab_focus.call_deferred()


func _changed(v: float, key: String) -> void:
	GameState.settings[key] = v
	_values[key].text = "%.2f" % v if v < 10.0 else "%d" % int(v)


func open() -> void:
	if is_open:
		return
	is_open = true
	for k in sliders:   # settings may have changed elsewhere
		sliders[k].set_value_no_signal(float(GameState.settings.get(k, sliders[k].value)))
		_values[k].text = "%.2f" % sliders[k].value if sliders[k].value < 10.0 else "%d" % int(sliders[k].value)
	visible = true
	GameState.ui_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_settings(false)


func close() -> void:
	if not is_open:
		return
	for c in get_children():   # the Guide page goes with the menu
		if c is GuideScreen:
			c.close()
	is_open = false
	visible = false
	GameState.save_settings()
	GameState.ui_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	if is_open and _settings.visible:
		_show_settings(false)
	elif is_open:
		close()
	elif not GameState.ui_open:   # a shop panel or the like takes Esc itself
		open()
	else:
		return
	get_viewport().set_input_as_handled()
