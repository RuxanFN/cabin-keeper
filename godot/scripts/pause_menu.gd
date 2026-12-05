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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused while it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.055, 0.035, 0.028, 0.74)   # `.gm` wash
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.custom_minimum_size = Vector2(460, 0)
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var kick := UiStyle.label(UiStyle.PIXEL, 13, Color("#FFC98A"), 0.2)   # `.gkick`
	kick.text = "CABIN KEEPER"
	col.add_child(kick)
	var head := UiStyle.label(UiStyle.PIXEL, 36, UiStyle.CREAM, 0.06)   # `.gtitle`
	head.text = "PAUSED"
	col.add_child(head)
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
		col.add_child(row)
		sliders[r[0]] = s
		_values[r[0]] = v
		s.value_changed.connect(_changed.bind(r[0]))
		s.drag_ended.connect(func(_c): GameState.save_settings())
		_changed(s.value, r[0])
	var resume := MenuBtn.main("Resume")   # `.tbtn.primary`
	resume.pressed.connect(close)
	col.add_child(resume)
	var guide := GuideScreen.new()   # the Guide page (port PR 20)
	var guide_btn := MenuBtn.quiet("Guide")
	guide_btn.pressed.connect(guide.open)
	col.add_child(guide_btn)
	add_child(guide)
	var quit := MenuBtn.quiet("Quit game")
	quit.pressed.connect(func(): get_tree().quit())
	col.add_child(quit)
	for c in col.get_children():   # `.gm .tbtn` centres
		if c is MenuBtn:
			c.alignment = HORIZONTAL_ALIGNMENT_CENTER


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
	sliders["sens"].grab_focus()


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
	if is_open:
		close()
	elif not GameState.ui_open:   # a shop panel or the like takes Esc itself
		open()
	else:
		return
	get_viewport().set_input_as_handled()
