class_name PauseMenu
extends Control
## Esc: freezes the game and shows 1.0's pause menu (`#pauseScreen`, `.gm`): the dark radial wash, "Paused · Night N · 10:00 PM",
## "The fire will wait.", the orange Resume and the quiet Settings, Guide and Main menu. Settings is the shared `SettingsPanel`
## (tabs Audio, Graphics, Controls), every value reading and writing `GameState.settings`, saved when you resume. Built by the HUD.
## `.gm`: wash `radial-gradient(ellipse 60% 85% at 50% 48%, rgba(14,9,7,.86), .66 at 55%, .42)`; `.gcol` 600 wide, centred;
## `.gkick` margin-bottom 1.1u, `.gtitle` 2.2u, `.gbtns` margin-top 2.2u gap .35u, the primary's margin-bottom .9u.

var is_open := false
var settings_panel: SettingsPanel
var guide: GuideScreen
var sliders: Dictionary:
	get:
		return settings_panel._sliders
var _main: Control
var _settings: Control
var _kick: Label
var _resume: MenuBtn
var _settings_btn: MenuBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused while it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var u := UiStyle.u()
	add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))
	_main = _view()   # `#pauseMain`
	var col: VBoxContainer = _main.get_child(0)
	var kick := UiStyle.gkick("Paused")
	_kick = kick.get_meta("label")
	col.add_child(kick)
	col.add_child(_gap(u * 1.1))
	col.add_child(UiStyle.gtitle("The fire will wait."))
	col.add_child(_gap(u * 2.2 + u * 2.2))   # `.gtitle` margin-bottom + `.gbtns` margin-top
	_resume = _btn(col, MenuBtn.main("Resume"), false)
	_resume.pressed.connect(close)
	col.add_child(_gap(u * 0.9))
	_settings_btn = _btn(col, MenuBtn.quiet("Settings"))
	guide = GuideScreen.new()   # the Guide page (port PR 20)
	var guide_btn := _btn(col, MenuBtn.quiet("Guide"))
	guide_btn.pressed.connect(guide.open)
	add_child(guide)
	var quit := _btn(col, MenuBtn.quiet("Main menu"))
	quit.pressed.connect(func():
		close()
		GameState.save_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_settings = _view()
	settings_panel = SettingsPanel.new(true)
	_settings.get_child(0).add_child(settings_panel)
	settings_panel.back.connect(show_main)
	settings_panel.settings_changed.connect(func(_k): pass)
	_settings_btn.pressed.connect(func(): show_tab("audio"))
	show_main()
	for b in find_children("*", "BaseButton", true, false):   # every button in the menu, Settings and Guide clicks
		_clicky(b)
	get_tree().node_added.connect(func(n): if n is BaseButton and is_ancestor_of(n): _clicky(n))   # Guide rows built later


var clicks := 0   ## counted for the check


func _clicky(b: BaseButton) -> void:
	if not b.pressed.is_connected(_click):
		b.pressed.connect(_click)


func _click() -> void:
	clicks += 1
	Sfx.play("tick", null, 0.9)


func _gap(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## A centred 600px column over the wash (`.gcol`); the VBox is its only child.
func _view() -> Control:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(600, 0)
	v.add_theme_constant_override("separation", roundi(UiStyle.u() * 0.35))
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(v)
	add_child(c)
	return c


func _btn(col: Control, b: MenuBtn, centred := true) -> MenuBtn:
	b.gm = true
	if centred:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER   # `.gm .tbtn` centres
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	return b


func show_main() -> void:
	_main.visible = true
	_settings.visible = false
	_resume.grab_focus.call_deferred()


func show_tab(name: String) -> void:
	_main.visible = false
	_settings.visible = true
	settings_panel.show_tab(name)
	settings_panel.focus_first()


func open() -> void:
	if is_open:
		return
	is_open = true
	_kick.text = ("PAUSED · NIGHT %d · %s" % [int(GameState.g.get("night", 1)), NightClock.clock_text()]).to_upper()   # `Paused · ` + #clockT
	visible = true
	GameState.ui_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_main()


func close() -> void:
	if not is_open:
		return
	if guide.is_open:   # the Guide page goes with the menu
		guide.close()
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
		show_main()
	elif is_open:
		close()
	elif not GameState.ui_open:   # a shop panel or the like takes Esc itself
		open()
	else:
		return
	get_viewport().set_input_as_handled()
